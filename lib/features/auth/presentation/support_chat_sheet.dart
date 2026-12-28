import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';

/// Opens the persistent 24-hour Help & Support chat window.
/// If no active ticket exists, shows the new ticket form and transitions
/// into the live chat window once submitted.
Future<void> showSupportChatSheet(
  BuildContext context, {
  required PosController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SupportChatSheet(controller: controller),
  );
}

class _SupportChatSheet extends StatefulWidget {
  const _SupportChatSheet({required this.controller});

  final PosController controller;

  @override
  State<_SupportChatSheet> createState() => _SupportChatSheetState();
}

class _SupportChatSheetState extends State<_SupportChatSheet> {
  final _nameCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _replyCtrl = TextEditingController();
  Timer? _pollTimer;
  bool _sending = false;
  bool _forceNewForm = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final store = widget.controller.activeStore;
    if (store != null) {
      _nameCtrl.text = store.storeName;
      _contactCtrl.text = store.phone.isNotEmpty ? store.phone : store.email;
    }
    unawaited(widget.controller.refreshSupportTickets());
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) {
        unawaited(widget.controller.refreshSupportTickets());
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _nameCtrl.dispose();
    _contactCtrl.dispose();
    _messageCtrl.dispose();
    _replyCtrl.dispose();
    super.dispose();
  }

  SupportTicket? _resolveActiveTicket() {
    if (_forceNewForm) return null;
    final direct = widget.controller.activeSupportTicket;
    if (direct != null && !direct.isExpired) return direct;

    // Fallback: latest non-expired ticket for logged-in store
    final store = widget.controller.activeStore;
    if (store != null) {
      for (final t in widget.controller.supportTickets) {
        if (!t.isExpired && widget.controller.ticketMatchesStore(t, store)) {
          return t;
        }
      }
    } else {
      for (final t in widget.controller.supportTickets) {
        if (!t.isExpired) return t;
      }
    }
    return null;
  }

  String _formatRemaining(Duration d) {
    if (d.isNegative) return 'Expired';
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60);
    return '${hours}h ${mins}m left';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ticket = _resolveActiveTicket();
        final bottomInset = MediaQuery.of(context).viewInsets.bottom;

        return Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.84,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: p.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: p.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.support_agent_rounded,
                          color: accentText,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Help & Support (24h Chat)',
                              style: PosTypography.title(context, size: 17),
                            ),
                            Text(
                              ticket != null
                                  ? '${_formatRemaining(ticket.expiresAt.difference(DateTime.now()))} • Reply extends 24h'
                                  : 'Open 24h chat window with Admin',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (ticket != null)
                        TextButton(
                          onPressed: () {
                            setState(() => _forceNewForm = true);
                          },
                          child: const Text('New'),
                        ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.border),
                if (ticket == null)
                  _buildNewTicketForm(p)
                else
                  _buildChatWindow(p, ticket),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildNewTicketForm(dynamic p) {
    return Flexible(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Store Name / Your Name *',
                prefixIcon: Icon(Icons.storefront_outlined, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contactCtrl,
              decoration: const InputDecoration(
                labelText: 'Phone or Email *',
                hintText: '+91 98XXXXXXXX',
                prefixIcon: Icon(Icons.phone_outlined, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _messageCtrl,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Describe your issue *',
                hintText: 'Login issue, plan renewal, billing help...',
                alignLabelWithHint: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDC2626),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _sending
                    ? null
                    : () async {
                        if (_nameCtrl.text.trim().isEmpty ||
                            _contactCtrl.text.trim().isEmpty ||
                            _messageCtrl.text.trim().isEmpty) {
                          setState(() => _error = 'Please fill all fields.');
                          return;
                        }
                        setState(() {
                          _sending = true;
                          _error = null;
                        });
                        await widget.controller.submitSupportTicket(
                          senderName: _nameCtrl.text,
                          contact: _contactCtrl.text,
                          message: _messageCtrl.text,
                        );
                        if (!mounted) return;
                        _messageCtrl.clear();
                        setState(() {
                          _sending = false;
                          _forceNewForm = false;
                        });
                      },
                icon: _sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: const Text(
                  'Start 24h Support Chat',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatWindow(dynamic p, SupportTicket ticket) {
    final messages = <_ChatBubbleData>[
      _ChatBubbleData(
        sender: ticket.senderName,
        text: ticket.message,
        isAdmin: false,
        time: ticket.createdAt,
      ),
      ...ticket.replies.map(
        (r) => _ChatBubbleData(
          sender: r.sender,
          text: r.text,
          isAdmin: r.isAdmin,
          time: r.createdAt,
        ),
      ),
    ];

    return Flexible(
      child: Container(
        color: p.surface,
        child: Column(
          children: [
            Expanded(
              child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              itemCount: messages.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final m = messages[index];
                final align =
                    m.isAdmin ? Alignment.centerLeft : Alignment.centerRight;
                final bg = m.isAdmin ? p.background : p.primary;
                final fg = m.isAdmin ? p.textPrimary : Colors.white;
                return Align(
                  alignment: align,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 290),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(14),
                      border: m.isAdmin ? Border.all(color: p.border) : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.isAdmin ? 'Super Admin' : 'You',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: fg.withValues(alpha: 0.78),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          m.text,
                          style: TextStyle(fontSize: 13.2, color: fg),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Divider(height: 1, color: p.border),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _replyCtrl,
                    minLines: 1,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Write a message (extends 24h)...',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () async {
                    final text = _replyCtrl.text.trim();
                    if (text.isEmpty) return;
                    _replyCtrl.clear();
                    await widget.controller.replyAsUserToSupportTicket(
                      ticketId: ticket.id,
                      text: text,
                    );
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.send_rounded, size: 19),
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _ChatBubbleData {
  const _ChatBubbleData({
    required this.sender,
    required this.text,
    required this.isAdmin,
    required this.time,
  });

  final String sender;
  final String text;
  final bool isAdmin;
  final DateTime time;
}
