const SUPABASE_URL =
  process.env.SUPABASE_URL || 'https://ijbagjfkodzwvwfvvqpj.supabase.co';
const SUPABASE_KEY =
  process.env.SUPABASE_ANON_KEY ||
  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImlqYmFnamZrb2R6d3Z3ZnZ2cXBqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTg0NTgwNDUsImV4cCI6MjExNDAzNDA0NX0.mhdy53SufDj15RCGGRgaqnk1EAX9gBZn3T3dXsbbJDA';

async function sbFetch(path, options = {}) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...options,
    headers: {
      apikey: SUPABASE_KEY,
      Authorization: `Bearer ${SUPABASE_KEY}`,
      'Content-Type': 'application/json',
      ...(options.headers || {}),
    },
  });
  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { status: res.status, json };
}

function sendJson(res, status, data) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  res.end(JSON.stringify(data));
}

function pruneExpiredTickets(tickets) {
  const now = Date.now();
  return tickets.filter((t) => {
    if (!t || typeof t !== 'object') return false;
    const ts = t.lastUserMessageAt || t.createdAt;
    if (!ts) return true;
    const ms = Date.parse(ts);
    if (Number.isNaN(ms)) return true;
    return now - ms <= 86400 * 1000;
  });
}

function computeAlerts(stores) {
  const now = Date.now();
  const alerts = [];
  for (const s of stores) {
    if (!s || !s.expiryDate) continue;
    const exp = Date.parse(s.expiryDate);
    if (Number.isNaN(exp)) continue;
    const daysLeft = Math.floor((exp - now) / (86400 * 1000));
    if (daysLeft <= 7) {
      alerts.push({
        storeId: s.id,
        storeName: s.storeName || 'Store',
        daysLeft,
        expiryDate: s.expiryDate,
      });
    }
  }
  return alerts;
}

module.exports = async (req, res) => {
  if (req.method === 'OPTIONS') {
    res.statusCode = 204;
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    return res.end();
  }

  const urlObj = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const path = urlObj.pathname;

  try {
    if (req.method === 'GET') {
      if (path === '/api/health') {
        return sendJson(res, 200, { ok: true, backend: 'supabase' });
      }
      if (path === '/api/stores') {
        const { json } = await sbFetch('pos_stores?select=data');
        const stores = Array.isArray(json) ? json.map((r) => r.data) : [];
        return sendJson(res, 200, { stores });
      }
      if (path === '/api/alerts') {
        const { json } = await sbFetch('pos_stores?select=data');
        const stores = Array.isArray(json) ? json.map((r) => r.data) : [];
        return sendJson(res, 200, { alerts: computeAlerts(stores) });
      }
      if (path === '/api/support') {
        const { json } = await sbFetch('pos_support_tickets?select=data');
        const tickets = pruneExpiredTickets(
          Array.isArray(json) ? json.map((r) => r.data) : []
        );
        return sendJson(res, 200, { tickets });
      }
      if (path.startsWith('/api/store-rev/')) {
        const storeId = decodeURIComponent(path.slice('/api/store-rev/'.length)).trim();
        const { json } = await sbFetch(
          `pos_store_data?store_id=eq.${encodeURIComponent(storeId)}&select=rev`
        );
        const rev = Array.isArray(json) && json[0] ? Number(json[0].rev || 0) : 0;
        return sendJson(res, 200, { storeId, rev });
      }
      if (path.startsWith('/api/store-data/')) {
        const storeId = decodeURIComponent(path.slice('/api/store-data/'.length)).trim();
        const { json } = await sbFetch(
          `pos_store_data?store_id=eq.${encodeURIComponent(storeId)}&select=data`
        );
        const data = Array.isArray(json) && json[0] ? json[0].data : null;
        return sendJson(res, 200, { storeId, data });
      }
      return sendJson(res, 404, { error: 'Not found' });
    }

    const body = req.body || {};

    if (req.method === 'POST') {
      if (path === '/api/support') {
        const sender = String(body.senderName || '').trim();
        const contact = String(body.contact || '').trim();
        const message = String(body.message || '').trim();
        if (!sender || !contact || !message) {
          return sendJson(res, 400, { error: 'All fields are required' });
        }
        const nowIso = new Date().toISOString();
        const ticket = {
          id: body.id || `t_${Date.now()}`,
          senderName: sender,
          contact,
          message,
          createdAt: body.createdAt || nowIso,
          lastUserMessageAt: nowIso,
          isResolved: false,
          replies: [],
        };
        await sbFetch('pos_support_tickets', {
          method: 'POST',
          headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
          body: JSON.stringify([{ id: ticket.id, data: ticket, last_user_message_at: nowIso }]),
        });
        return sendJson(res, 201, { ticket });
      }

      if (path === '/api/support/reply') {
        const ticketId = String(body.ticketId || '').trim();
        const text = String(body.text || '').trim();
        const sender = String(body.sender || 'Customer').trim() || 'Customer';
        const isAdmin = Boolean(body.isAdmin);
        if (!ticketId || !text) {
          return sendJson(res, 400, { error: 'ticketId and text are required' });
        }
        const { json } = await sbFetch(
          `pos_support_tickets?id=eq.${encodeURIComponent(ticketId)}&select=data`
        );
        if (!Array.isArray(json) || !json[0]) {
          return sendJson(res, 404, { error: 'Ticket not found' });
        }
        const nowIso = new Date().toISOString();
        const ticket = json[0].data;
        const replies = Array.isArray(ticket.replies) ? ticket.replies : [];
        replies.push({
          id: `r_${Date.now()}`,
          sender,
          text,
          createdAt: nowIso,
          isAdmin,
        });
        ticket.replies = replies;
        if (!isAdmin) {
          ticket.lastUserMessageAt = nowIso;
        }
        await sbFetch('pos_support_tickets', {
          method: 'POST',
          headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
          body: JSON.stringify([
            {
              id: ticket.id,
              data: ticket,
              last_user_message_at: ticket.lastUserMessageAt || nowIso,
            },
          ]),
        });
        return sendJson(res, 200, { ticket });
      }
      return sendJson(res, 404, { error: 'Not found' });
    }

    if (req.method === 'PUT') {
      if (path === '/api/stores') {
        const stores = Array.isArray(body.stores) ? body.stores : [];
        const rows = stores.map((s) => ({ id: s.id, data: s }));
        if (rows.length) {
          await sbFetch('pos_stores', {
            method: 'POST',
            headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
            body: JSON.stringify(rows),
          });
        }
        return sendJson(res, 200, { ok: true });
      }

      if (path === '/api/support') {
        const tickets = Array.isArray(body.tickets) ? body.tickets : [];
        const rows = tickets.map((t) => ({
          id: t.id,
          data: t,
          last_user_message_at: t.lastUserMessageAt || t.createdAt || new Date().toISOString(),
        }));
        if (rows.length) {
          await sbFetch('pos_support_tickets', {
            method: 'POST',
            headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
            body: JSON.stringify(rows),
          });
        }
        return sendJson(res, 200, { ok: true });
      }

      if (path.startsWith('/api/store-data/')) {
        const storeId = decodeURIComponent(path.slice('/api/store-data/'.length)).trim();
        const { json } = await sbFetch(
          `pos_store_data?store_id=eq.${encodeURIComponent(storeId)}&select=rev,data`
        );
        const existing = Array.isArray(json) && json[0] ? json[0].data : {};
        const prevRev = Array.isArray(json) && json[0] ? Number(json[0].rev || 0) : 0;
        const newRev = prevRev + 1;

        const merged = {
          ...(existing || {}),
          ...(body.data || body || {}),
          rev: newRev,
        };
        await sbFetch('pos_store_data', {
          method: 'POST',
          headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
          body: JSON.stringify([{ store_id: storeId, rev: newRev, data: merged }]),
        });
        return sendJson(res, 200, { ok: true, rev: newRev, data: merged });
      }
      return sendJson(res, 404, { error: 'Not found' });
    }

    return sendJson(res, 405, { error: 'Method not allowed' });
  } catch (err) {
    return sendJson(res, 500, { error: String(err) });
  }
};
