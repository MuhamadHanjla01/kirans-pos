#!/usr/bin/env python3
"""Multi-store SaaS backend + static host for Kiran's POS.

Every port exposes the same `/api/*` endpoints on the same origin so:
  - http://localhost:8090                  -> Store POS App + /api/*
  - http://localhost:8095                  -> Super Admin Portal + /api/*
  - https://*.trycloudflare.com            -> Mobile Store App + /api/* (no mixed-content!)
  - http://localhost:8091                  -> Standalone API alias
"""
import datetime as dt
import gzip
import hashlib
import http.server
import json
import mimetypes
import threading
import time
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parent
DATA_DIR = ROOT / "data"
DB_FILE = DATA_DIR / "pos_saas_db.json"
STORE_DIR = ROOT / "build" / "web"
ADMIN_DIR = ROOT / "build" / "admin"
DB_LOCK = threading.Lock()

# In-memory cache of (mtime_ns, size) -> (etag, gzip_bytes) for fast serving
_STATIC_CACHE: dict[str, tuple[int, int, str, bytes, bytes | None]] = {}
_STATIC_CACHE_LOCK = threading.Lock()
_COMPRESSIBLE_EXTS = {
    ".js",
    ".mjs",
    ".html",
    ".css",
    ".json",
    ".wasm",
    ".svg",
    ".frag",
    ".otf",
    ".ttf",
    ".txt",
}
_IMMUTABLE_PREFIXES = (
    "/assets/fonts/",
    "/assets/packages/",
    "/assets/shaders/",
    "/canvaskit/",
    "/icons/",
)


def default_stores():
    now = dt.datetime.now(dt.timezone.utc)
    return [
        {
            "id": "store_kiran",
            "storeName": "Kiran's POS",
            "ownerName": "Kiran Sharma",
            "phone": "+91 98204 51234",
            "email": "kiran@pos.in",
            "password": "1234",
            "address": "Shop 12, Main Market, Sector 4",
            "upiId": "kiranspos@upi",
            "plan": "pro",
            "isActive": True,
            "expiresAt": (now + dt.timedelta(days=42)).isoformat(),
            "totalSales": 0.0,
            "totalBills": 0,
            "productCount": 0,
        },
        {
            "id": "store_gupta",
            "storeName": "Gupta General Store",
            "ownerName": "Rajesh Gupta",
            "phone": "+91 98110 77821",
            "email": "gupta@pos.in",
            "password": "1234",
            "address": "Near Bus Stand, Civil Lines",
            "upiId": "guptastore@upi",
            "plan": "growth",
            "isActive": True,
            "expiresAt": (now + dt.timedelta(days=5)).isoformat(),
            "totalSales": 0.0,
            "totalBills": 0,
            "productCount": 0,
        },
        {
            "id": "store_balaji",
            "storeName": "Balaji Super Mart",
            "ownerName": "Suresh Patel",
            "phone": "+91 97254 30119",
            "email": "balaji@pos.in",
            "password": "1234",
            "address": "MG Road, Station Chowk",
            "upiId": "balajimart@upi",
            "plan": "starter",
            "isActive": True,
            "expiresAt": (now + dt.timedelta(days=19)).isoformat(),
            "totalSales": 0.0,
            "totalBills": 0,
            "productCount": 0,
        },
    ]


def load_db():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    if not DB_FILE.exists():
        data = {"stores": default_stores(), "supportTickets": [], "storeData": {}}
        DB_FILE.write_text(json.dumps(data, indent=2), encoding="utf-8")
        return data
    try:
        data = json.loads(DB_FILE.read_text(encoding="utf-8"))
        if "stores" not in data or not isinstance(data["stores"], list):
            data["stores"] = default_stores()
        if "supportTickets" not in data or not isinstance(data["supportTickets"], list):
            data["supportTickets"] = []
        if "storeData" not in data or not isinstance(data["storeData"], dict):
            data["storeData"] = {}
        return data
    except Exception:
        data = {"stores": default_stores(), "supportTickets": [], "storeData": {}}
        DB_FILE.write_text(json.dumps(data, indent=2), encoding="utf-8")
        return data


def save_db(data):
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    if DB_FILE.exists():
        try:
            bak = DB_FILE.with_suffix(".bak.json")
            bak.write_bytes(DB_FILE.read_bytes())
        except Exception:
            pass
    tmp = DB_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2), encoding="utf-8")
    tmp.replace(DB_FILE)


def merge_by_id(existing_items, incoming_items, deleted_ids=None):
    """Merge lists of dicts by 'id', keeping server items not explicitly deleted."""
    deleted = set(deleted_ids or [])
    merged = []
    seen = set()
    for item in incoming_items:
        if not isinstance(item, dict):
            continue
        item_id = item.get("id")
        if item_id is not None and item_id in deleted:
            continue
        if item_id is not None:
            if item_id in seen:
                continue
            seen.add(item_id)
        merged.append(item)
    for item in existing_items:
        if not isinstance(item, dict):
            continue
        item_id = item.get("id")
        if item_id is not None and (item_id in deleted or item_id in seen):
            continue
        if item_id is not None:
            seen.add(item_id)
        merged.append(item)
    return merged


def merge_store_payload(existing, incoming):
    """Protect server data from stale tabs / unhydrated mobile clients wiping products."""
    meta_keys = (
        "baseRev",
        "allowEmptyProducts",
        "deletedProductIds",
        "allowEmptyKhata",
        "deletedKhataIds",
    )
    clean_incoming = {k: v for k, v in incoming.items() if k not in meta_keys}

    if not isinstance(existing, dict):
        clean_incoming["rev"] = 1
        return clean_incoming, False

    existing_rev = int(existing.get("rev", 0) or 0)
    raw_base_rev = incoming.get("baseRev")
    base_rev = int(raw_base_rev) if isinstance(raw_base_rev, (int, float)) else None
    allow_empty = bool(incoming.get("allowEmptyProducts", False))
    allow_empty_khata = bool(incoming.get("allowEmptyKhata", False))
    deleted_ids = incoming.get("deletedProductIds")
    if not isinstance(deleted_ids, list):
        deleted_ids = []
    deleted_khata_ids = incoming.get("deletedKhataIds")
    if not isinstance(deleted_khata_ids, list):
        deleted_khata_ids = []

    existing_products = existing.get("products") if isinstance(existing.get("products"), list) else []
    incoming_products = clean_incoming.get("products") if isinstance(clean_incoming.get("products"), list) else None

    stale_client = base_rev is None or base_rev < existing_rev
    accidental_wipe = (
        incoming_products is not None
        and len(incoming_products) == 0
        and len(existing_products) > 0
        and not allow_empty
    )

    merged = dict(existing)
    merged.update(clean_incoming)
    did_merge = False

    if incoming_products is None:
        merged["products"] = existing_products
        did_merge = True
    elif accidental_wipe:
        merged["products"] = existing_products
        did_merge = True
    elif stale_client and len(existing_products) > 0:
        merged["products"] = merge_by_id(existing_products, incoming_products, deleted_ids)
        did_merge = True

    if stale_client:
        existing_khata = existing.get("khataAccounts") if isinstance(existing.get("khataAccounts"), list) else []
        incoming_khata = clean_incoming.get("khataAccounts") if isinstance(clean_incoming.get("khataAccounts"), list) else []
        if existing_khata and not (len(incoming_khata) == 0 and allow_empty_khata):
            merged["khataAccounts"] = merge_by_id(existing_khata, incoming_khata, deleted_khata_ids)
            did_merge = True

        existing_sales = existing.get("salesHistory") if isinstance(existing.get("salesHistory"), list) else []
        incoming_sales = clean_incoming.get("salesHistory") if isinstance(clean_incoming.get("salesHistory"), list) else []
        if existing_sales:
            merged["salesHistory"] = merge_by_id(existing_sales, incoming_sales)
            did_merge = True

    merged["rev"] = existing_rev + 1
    return merged, did_merge


def prune_expired_tickets(tickets):
    now = datetime.now(timezone.utc)
    kept = []
    changed = False
    for t in tickets:
        if not isinstance(t, dict):
            continue
        ts_str = t.get("lastUserMessageAt") or t.get("createdAt") or ""
        try:
            dt = datetime.fromisoformat(ts_str.replace("Z", "+00:00"))
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            if (now - dt).total_seconds() > 86400:
                changed = True
                continue
        except Exception:
            pass
        kept.append(t)
    return kept, changed


def compute_alerts(stores):
    now = dt.datetime.now(dt.timezone.utc)
    alerts = []
    for s in stores:
        try:
            raw_exp = str(s.get("expiresAt", "")).replace("Z", "+00:00")
            exp = dt.datetime.fromisoformat(raw_exp)
            if exp.tzinfo is None:
                exp = exp.replace(tzinfo=dt.timezone.utc)
            days_left = (exp - now).days
            if days_left <= 7 or not s.get("isActive", True):
                alerts.append(
                    {
                        "storeId": s.get("id"),
                        "storeName": s.get("storeName"),
                        "daysRemaining": days_left,
                        "isExpired": days_left < 0,
                        "isActive": s.get("isActive", True),
                    }
                )
        except Exception:
            continue
    return alerts


def handle_api(handler, method: str, path: str) -> bool:
    """Returns True if the request matched an `/api/*` endpoint."""
    if not path.startswith("/api/"):
        return False

    if method == "OPTIONS":
        handler.send_response(204)
        handler._send_cors()
        handler.end_headers()
        return True

    if method == "GET":
        with DB_LOCK:
            db = load_db()
        if path == "/api/stores":
            handler._send_json(200, {"stores": db.get("stores", [])})
        elif path == "/api/alerts":
            handler._send_json(200, {"alerts": compute_alerts(db.get("stores", []))})
        elif path == "/api/support":
            with DB_LOCK:
                tickets, changed = prune_expired_tickets(
                    db.get("supportTickets", [])
                )
                if changed:
                    db["supportTickets"] = tickets
                    save_db(db)
            handler._send_json(200, {"tickets": tickets})
        elif path.startswith("/api/store-rev/"):
            store_id = unquote(path[len("/api/store-rev/") :]).strip()
            store_data = db.get("storeData", {}).get(store_id)
            rev = int(store_data.get("rev", 0) or 0) if isinstance(store_data, dict) else 0
            handler._send_json(200, {"storeId": store_id, "rev": rev})
        elif path.startswith("/api/store-data/"):
            store_id = unquote(path[len("/api/store-data/") :]).strip()
            store_data = db.get("storeData", {}).get(store_id)
            handler._send_json(200, {"storeId": store_id, "data": store_data})
        elif path == "/api/health":
            handler._send_json(200, {"ok": True})
        else:
            handler._send_json(404, {"error": "Not found"})
        return True

    if method == "POST":
        if path == "/api/support/reply":
            try:
                payload = handler._read_json()
                ticket_id = str(payload.get("ticketId", "")).strip()
                text = str(payload.get("text", "")).strip()
                sender = str(payload.get("sender", "Customer")).strip() or "Customer"
                is_admin = bool(payload.get("isAdmin", False))
                if not ticket_id or not text:
                    handler._send_json(400, {"error": "ticketId and text are required"})
                    return True
                now_iso = datetime.now(timezone.utc).isoformat()
                reply = {
                    "id": f"r_{int(time.time() * 1000)}",
                    "sender": sender,
                    "text": text,
                    "createdAt": now_iso,
                    "isAdmin": is_admin,
                }
                with DB_LOCK:
                    db = load_db()
                    tickets = db.get("supportTickets", [])
                    updated = None
                    for t in tickets:
                        if t.get("id") == ticket_id:
                            replies = t.get("replies") or []
                            replies.append(reply)
                            t["replies"] = replies
                            if not is_admin:
                                t["lastUserMessageAt"] = now_iso
                            updated = t
                            break
                    if updated is None:
                        handler._send_json(404, {"error": "Ticket not found"})
                        return True
                    db["supportTickets"] = tickets
                    save_db(db)
                handler._send_json(200, {"ticket": updated})
            except Exception as exc:
                handler._send_json(500, {"error": str(exc)})
            return True
        if path != "/api/support":
            handler._send_json(404, {"error": "Not found"})
            return True
        try:
            payload = handler._read_json()
            sender = str(payload.get("senderName", "")).strip()
            contact = str(payload.get("contact", "")).strip()
            message = str(payload.get("message", "")).strip()
            if not sender or not contact or not message:
                handler._send_json(400, {"error": "All fields are required"})
                return True
            ticket = {
                "id": str(payload.get("id") or f"t_{int(time.time() * 1000)}"),
                "senderName": sender,
                "contact": contact,
                "message": message,
                "createdAt": str(
                    payload.get("createdAt")
                    or dt.datetime.now(dt.timezone.utc).isoformat()
                ),
                "isResolved": bool(payload.get("isResolved", False)),
            }
            with DB_LOCK:
                db = load_db()
                tickets = db.get("supportTickets", [])
                tickets.insert(0, ticket)
                db["supportTickets"] = tickets
                save_db(db)
            handler._send_json(201, {"ok": True, "ticket": ticket})
        except Exception as exc:
            handler._send_json(500, {"error": str(exc)})
        return True

    if method == "PUT":
        try:
            payload = handler._read_json()
            if path == "/api/stores":
                stores = payload.get("stores")
                if not isinstance(stores, list):
                    handler._send_json(400, {"error": "stores must be a list"})
                    return True
                with DB_LOCK:
                    db = load_db()
                    db["stores"] = stores
                    save_db(db)
                handler._send_json(200, {"ok": True, "count": len(stores)})
            elif path == "/api/support":
                tickets = payload.get("tickets")
                if not isinstance(tickets, list):
                    handler._send_json(400, {"error": "tickets must be a list"})
                    return True
                with DB_LOCK:
                    db = load_db()
                    db["supportTickets"] = tickets
                    save_db(db)
                handler._send_json(200, {"ok": True, "count": len(tickets)})
            elif path.startswith("/api/store-data/"):
                store_id = unquote(path[len("/api/store-data/") :]).strip()
                if not store_id:
                    handler._send_json(400, {"error": "Missing storeId"})
                    return True
                with DB_LOCK:
                    db = load_db()
                    store_data_map = db.get("storeData", {})
                    existing = store_data_map.get(store_id)
                    merged_payload, did_merge = merge_store_payload(existing, payload)
                    store_data_map[store_id] = merged_payload
                    db["storeData"] = store_data_map

                    # Also keep store summary counters synced automatically!
                    products = merged_payload.get("products")
                    if isinstance(products, list):
                        for s in db.get("stores", []):
                            if s.get("id") == store_id:
                                s["productCount"] = len(products)
                                if "totalEarning" in merged_payload:
                                    s["totalSales"] = merged_payload["totalEarning"]
                                if "monthlyBills" in merged_payload:
                                    s["totalBills"] = merged_payload["monthlyBills"]
                                break
                    save_db(db)
                handler._send_json(
                    200,
                    {
                        "ok": True,
                        "storeId": store_id,
                        "rev": merged_payload.get("rev", 1),
                        "merged": did_merge,
                        "data": merged_payload if did_merge else None,
                    },
                )
            else:
                handler._send_json(404, {"error": "Not found"})
        except Exception as exc:
            handler._send_json(500, {"error": str(exc)})
        return True

    handler._send_json(405, {"error": "Method not allowed"})
    return True


def make_handler(static_dir: Path | None):
    class UnifiedHandler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kwargs):
            if static_dir is not None:
                super().__init__(*args, directory=str(static_dir), **kwargs)
            else:
                super().__init__(*args, **kwargs)

        def _send_cors(self):
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, PUT, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type")

        def _accepts_gzip(self):
            return "gzip" in (self.headers.get("Accept-Encoding") or "").lower()

        def _send_json(self, status, payload):
            raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
            use_gzip = len(raw) >= 512 and self._accepts_gzip()
            body = gzip.compress(raw, compresslevel=5) if use_gzip else raw
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Vary", "Accept-Encoding")
            if use_gzip:
                self.send_header("Content-Encoding", "gzip")
            self.send_header("Content-Length", str(len(body)))
            self._send_cors()
            self.end_headers()
            self.wfile.write(body)

        def _serve_static_fast(self, req_path: str) -> bool:
            if static_dir is None:
                return False
            rel = "index.html" if req_path in ("", "/") else unquote(req_path).lstrip("/")
            try:
                resolved_root = static_dir.resolve()
                target = (resolved_root / rel).resolve()
                if not str(target).startswith(str(resolved_root)) or not target.is_file():
                    return False
            except Exception:
                return False

            st = target.stat()
            cache_key = str(target)
            with _STATIC_CACHE_LOCK:
                entry = _STATIC_CACHE.get(cache_key)
            if entry is not None and entry[0] == st.st_mtime_ns and entry[1] == st.st_size:
                _, _, etag, raw_bytes, gz_bytes = entry
            else:
                raw_bytes = target.read_bytes()
                etag = f'"{hashlib.sha1(raw_bytes[:65536] + str(st.st_size).encode()).hexdigest()[:16]}"'
                gz_bytes = None
                if target.suffix.lower() in _COMPRESSIBLE_EXTS and len(raw_bytes) >= 512:
                    gz_bytes = gzip.compress(raw_bytes, compresslevel=6)
                with _STATIC_CACHE_LOCK:
                    _STATIC_CACHE[cache_key] = (
                        st.st_mtime_ns,
                        st.st_size,
                        etag,
                        raw_bytes,
                        gz_bytes,
                    )

            # Inject absolute Open Graph URLs + Admin Portal title dynamically
            if rel == "index.html":
                host = self.headers.get("Host") or f"localhost:{self.server.server_port}"
                proto = (
                    self.headers.get("X-Forwarded-Proto")
                    or ("https" if "trycloudflare.com" in host else "http")
                )
                origin = f"{proto}://{host}"
                html = raw_bytes.decode("utf-8", errors="replace")
                html = html.replace("__OG_IMAGE_URL__", f"{origin}/og-preview.png")
                html = html.replace("__OG_PAGE_URL__", f"{origin}/")
                if self.server.server_port == 8095:
                    html = html.replace(
                        "Kiran's POS — Smart Billing & Khata",
                        "Super Admin Panel — Kiran's POS",
                    )
                    html = html.replace(
                        "Kiran's POS — Smart Barcode Billing & Live Khata",
                        "Super Admin Panel — Kiran's POS Multi-Store SaaS",
                    )
                html_bytes = html.encode("utf-8")
                html_etag = f'"{hashlib.sha1(html_bytes).hexdigest()[:16]}"'
                if html_etag in (self.headers.get("If-None-Match") or ""):
                    self.send_response(304)
                    self.send_header("ETag", html_etag)
                    self.send_header("Cache-Control", "no-cache, must-revalidate")
                    self.end_headers()
                    return True
                use_gz = self._accepts_gzip()
                body = gzip.compress(html_bytes, compresslevel=6) if use_gz else html_bytes
                self.send_response(200)
                self.send_header("Content-Type", "text/html; charset=utf-8")
                self.send_header("Cache-Control", "no-cache, must-revalidate")
                self.send_header("ETag", html_etag)
                self.send_header("Vary", "Accept-Encoding")
                if use_gz:
                    self.send_header("Content-Encoding", "gzip")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                if self.command != "HEAD":
                    self.wfile.write(body)
                return True

            normalized_path = "/" + rel
            is_immutable = normalized_path.startswith(_IMMUTABLE_PREFIXES) or normalized_path == "/favicon.png"
            cache_header = (
                "public, max-age=31536000, immutable"
                if is_immutable
                else "no-cache, must-revalidate"
            )

            inm = self.headers.get("If-None-Match") or ""
            if etag in inm:
                self.send_response(304)
                self.send_header("ETag", etag)
                self.send_header("Cache-Control", cache_header)
                self.end_headers()
                return True

            content_type, _ = mimetypes.guess_type(str(target))
            if not content_type:
                if target.suffix.lower() == ".wasm":
                    content_type = "application/wasm"
                else:
                    content_type = "application/octet-stream"
            elif content_type.startswith("text/") or content_type == "application/javascript":
                content_type = f"{content_type}; charset=utf-8"

            use_gzip = gz_bytes is not None and self._accepts_gzip()
            body = gz_bytes if use_gzip else raw_bytes
            self.send_response(200)
            self.send_header("Content-Type", content_type)
            self.send_header("Cache-Control", cache_header)
            self.send_header("ETag", etag)
            self.send_header("Vary", "Accept-Encoding")
            if use_gzip:
                self.send_header("Content-Encoding", "gzip")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)
            return True

        def _read_json(self):
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
            return json.loads(raw)

        def do_OPTIONS(self):
            path = urlparse(self.path).path
            if handle_api(self, "OPTIONS", path):
                return
            self.send_response(204)
            self._send_cors()
            self.end_headers()

        def do_HEAD(self):
            path = urlparse(self.path).path
            if self._serve_static_fast(path):
                return
            super().do_HEAD()

        def do_GET(self):
            path = urlparse(self.path).path
            if handle_api(self, "GET", path):
                return
            if static_dir is None:
                self._send_json(404, {"error": "Not found"})
                return
            if self._serve_static_fast(path):
                return
            super().do_GET()

        def do_POST(self):
            path = urlparse(self.path).path
            if handle_api(self, "POST", path):
                return
            self._send_json(404, {"error": "Not found"})

        def do_PUT(self):
            path = urlparse(self.path).path
            if handle_api(self, "PUT", path):
                return
            self._send_json(404, {"error": "Not found"})

        def end_headers(self):
            super().end_headers()

        def log_message(self, format, *args):
            msg = format % args
            if '/api/' in msg or 'main.dart.js' in msg or 'index.html' in msg:
                print(f'[HTTP:{self.server.server_port}] {msg}', flush=True)

    return UnifiedHandler


def start_server(port: int, static_dir: Path | None, label: str):
    class ReusableServer(http.server.ThreadingHTTPServer):
        allow_reuse_address = True

    server = ReusableServer(("0.0.0.0", port), make_handler(static_dir))
    target = str(static_dir) if static_dir else "API only"
    print(f"[{label}] {target} -> http://localhost:{port}", flush=True)
    server.serve_forever()


def main():
    load_db()
    threads = [
        threading.Thread(
            target=start_server, args=(8090, STORE_DIR, "STORE APP"), daemon=True
        ),
        threading.Thread(
            target=start_server, args=(8095, ADMIN_DIR, "ADMIN PANEL"), daemon=True
        ),
    ]
    for t in threads:
        t.start()

    try:
        start_server(8091, None, "API")
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
