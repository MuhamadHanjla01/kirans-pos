import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/product_image.dart';

String formatShortDateTime(DateTime dt) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
  final min = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '${dt.day} ${months[dt.month - 1]}, $hour12:$min $period';
}

/// Opens the rich Store Detail dialog (Overview & Plan, Live Products, Support Chat).
Future<void> showStoreDetailDialog(
  BuildContext context, {
  required PosController controller,
  required KiranaStore store,
  int initialTab = 0,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _StoreDetailDialog(
      controller: controller,
      storeId: store.id,
      initialTab: initialTab,
    ),
  );
}

class _StoreDetailDialog extends StatefulWidget {
  const _StoreDetailDialog({
    required this.controller,
    required this.storeId,
    this.initialTab = 0,
  });

  final PosController controller;
  final String storeId;
  final int initialTab;

  @override
  State<_StoreDetailDialog> createState() => _StoreDetailDialogState();
}

class _StoreDetailDialogState extends State<_StoreDetailDialog> {
  late int _tabIndex = widget.initialTab;
  late Future<List<ProductItem>> _productsFuture;

  @override
  void initState() {
    super.initState();
    _productsFuture = widget.controller.fetchProductsForStore(widget.storeId);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.posTheme;
        final accentText = p.isDark ? p.primaryBright : p.primary;
        KiranaStore? found;
        for (final s in widget.controller.stores) {
          if (s.id == widget.storeId) {
            found = s;
            break;
          }
        }
        if (found == null) {
          return const SizedBox.shrink();
        }
        final store = found;
        final storeTickets = widget.controller.ticketsForStore(store);
        final openCount = storeTickets.where((t) => !t.isResolved).length;

        return Dialog(
          backgroundColor: p.surface,
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: p.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760, maxHeight: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 18, 14, 18),
                  decoration: BoxDecoration(
                    gradient: p.heroGradient,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(23),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: p.heroOverlay,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            store.storeName.isNotEmpty
                                ? store.storeName.substring(0, 1).toUpperCase()
                                : 'S',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: p.heroForeground,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              store.storeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: p.heroForeground,
                              ),
                            ),
                            Text(
                              '${store.ownerName} · ${store.plan.label} Plan · ${store.isExpired ? "Expired" : "${store.daysRemaining}d left"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.2,
                                color: p.heroMutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(Icons.close_rounded, color: p.heroForeground),
                      ),
                    ],
                  ),
                ),

                // Tabs
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: p.divider)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _DetailTabButton(
                          label: 'Overview & Plan',
                          icon: Icons.storefront_outlined,
                          selected: _tabIndex == 0,
                          onTap: () => setState(() => _tabIndex = 0),
                        ),
                        const SizedBox(width: 8),
                        _DetailTabButton(
                          label: 'Products (${store.productCount})',
                          icon: Icons.inventory_2_outlined,
                          selected: _tabIndex == 1,
                          onTap: () => setState(() {
                            _tabIndex = 1;
                            _productsFuture = widget.controller
                                .fetchProductsForStore(widget.storeId);
                          }),
                        ),
                        const SizedBox(width: 8),
                        _DetailTabButton(
                          label: openCount > 0
                              ? 'Support ($openCount new)'
                              : 'Support (${storeTickets.length})',
                          icon: Icons.chat_bubble_outline_rounded,
                          selected: _tabIndex == 2,
                          hasBadge: openCount > 0,
                          onTap: () => setState(() => _tabIndex = 2),
                        ),
                      ],
                    ),
                  ),
                ),

                // Tab Body
                Expanded(
                  child: IndexedStack(
                    index: _tabIndex,
                    children: [
                      _buildOverviewTab(context, store, accentText),
                      _buildProductsTab(context, store, accentText),
                      _buildStoreSupportTab(context, store, storeTickets),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverviewTab(
    BuildContext context,
    KiranaStore store,
    Color accentText,
  ) {
    final p = context.posTheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MiniMetricCard(
              label: 'Total Sales',
              value: CurrencyFormatter.inr(store.totalSales),
              icon: Icons.payments_outlined,
            ),
            _MiniMetricCard(
              label: 'Total Bills',
              value: '${store.totalBills}',
              icon: Icons.receipt_long_outlined,
            ),
            _MiniMetricCard(
              label: 'Products',
              value: '${store.productCount}',
              icon: Icons.inventory_2_outlined,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surfaceSubtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Store Login Credentials',
                      style: PosTypography.title(context, size: 14.5),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text:
                              'Email: ${store.email}\nPassword: ${store.password}',
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Credentials copied to clipboard'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copy'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _InfoLine(label: 'Email', value: store.email),
              _InfoLine(label: 'Password', value: store.password),
              _InfoLine(label: 'Phone', value: store.phone),
              _InfoLine(label: 'UPI ID', value: store.upiId),
              _InfoLine(label: 'Address', value: store.address),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () =>
                  showExtendPlanDialog(context, widget.controller, store),
              icon: const Icon(Icons.update_rounded, size: 18),
              label: const Text('Extend Plan'),
              style: FilledButton.styleFrom(
                backgroundColor: p.primary,
                foregroundColor: p.activePillTextColor,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => widget.controller.toggleStoreActive(store.id),
              icon: Icon(
                store.isActive
                    ? Icons.pause_circle_outline_rounded
                    : Icons.play_circle_outline_rounded,
                size: 18,
              ),
              label: Text(store.isActive ? 'Suspend Store' : 'Activate Store'),
            ),
            if (widget.controller.stores.length > 1)
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await confirmDeleteStoreDialog(
                    context,
                    widget.controller,
                    store,
                  );
                  if (ok && context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626),
                  side: const BorderSide(color: Color(0xFFFCA5A5)),
                ),
                label: const Text('Delete Store'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildProductsTab(
    BuildContext context,
    KiranaStore store,
    Color accentText,
  ) {
    final p = context.posTheme;
    return FutureBuilder<List<ProductItem>>(
      future: _productsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 42,
                  color: p.textTertiary,
                ),
                const SizedBox(height: 8),
                Text(
                  'No products added by ${store.storeName} yet.',
                  style: TextStyle(color: p.textSecondary),
                ),
              ],
            ),
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return Container(
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: SizedBox.expand(
                      child: ProductImage(
                        imageBytes: item.imageBytes,
                        imageUrl: item.imageUrl,
                        placeholder: ColoredBox(
                          color: item.badgeColor,
                          child: Icon(
                            item.icon,
                            size: 30,
                            color: item.iconColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.6,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                CurrencyFormatter.inr(item.price, decimals: 0),
                                style: PosTypography.number(
                                  context,
                                  size: 14,
                                  color: accentText,
                                ),
                              ),
                              Text(
                                '${item.stock} left',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStoreSupportTab(
    BuildContext context,
    KiranaStore store,
    List<SupportTicket> tickets,
  ) {
    final p = context.posTheme;
    if (tickets.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.mark_chat_read_outlined,
              size: 42,
              color: p.textTertiary,
            ),
            const SizedBox(height: 8),
            Text(
              'No support issues reported by ${store.storeName}.',
              style: TextStyle(color: p.textSecondary),
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: tickets.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final t = tickets[index];
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => showSupportChatDialog(
            context,
            controller: widget.controller,
            ticketId: t.id,
          ),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.isResolved ? p.surfaceSubtle : p.blueSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: t.isResolved
                    ? p.border
                    : p.blueIcon.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  t.isResolved
                      ? Icons.check_circle_rounded
                      : Icons.mark_chat_unread_rounded,
                  color: t.isResolved ? const Color(0xFF16A34A) : p.blueIcon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.2,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatShortDateTime(t.createdAt)} · ${t.replies.length} repl${t.replies.length == 1 ? 'y' : 'ies'}',
                        style: TextStyle(fontSize: 11.4, color: p.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: p.textSecondary),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Interactive Help & Support Chat Box dialog.
Future<void> showSupportChatDialog(
  BuildContext context, {
  required PosController controller,
  required String ticketId,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _SupportChatDialog(
      controller: controller,
      ticketId: ticketId,
    ),
  );
}

class _SupportChatDialog extends StatefulWidget {
  const _SupportChatDialog({
    required this.controller,
    required this.ticketId,
  });

  final PosController controller;
  final String ticketId;

  @override
  State<_SupportChatDialog> createState() => _SupportChatDialogState();
}

class _SupportChatDialogState extends State<_SupportChatDialog> {
  final TextEditingController _replyController = TextEditingController();

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _sendReply() {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;
    widget.controller.replyToSupportTicket(
      ticketId: widget.ticketId,
      text: text,
    );
    _replyController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.posTheme;
        SupportTicket? found;
        for (final t in widget.controller.supportTickets) {
          if (t.id == widget.ticketId) {
            found = t;
            break;
          }
        }
        if (found == null) return const SizedBox.shrink();
        final ticket = found;

        return Dialog(
          backgroundColor: p.surface,
          insetPadding: const EdgeInsets.all(20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: p.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540, maxHeight: 620),
            child: Column(
              children: [
                // Chat header
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(23),
                    ),
                    border: Border(bottom: BorderSide(color: p.divider)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: p.primary,
                        foregroundColor: p.activePillTextColor,
                        child: Text(
                          ticket.senderName.isNotEmpty
                              ? ticket.senderName.substring(0, 1).toUpperCase()
                              : 'C',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ticket.senderName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PosTypography.title(context, size: 15.5),
                            ),
                            Text(
                              ticket.contact,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            widget.controller.toggleResolveTicket(ticket.id),
                        icon: Icon(
                          ticket.isResolved
                              ? Icons.undo_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 16,
                        ),
                        label: Text(ticket.isResolved ? 'Reopen' : 'Resolve'),
                      ),
                      IconButton(
                        tooltip: 'Delete ticket',
                        onPressed: () {
                          widget.controller.deleteSupportTicket(ticket.id);
                          Navigator.pop(context);
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFDC2626),
                          size: 20,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),

                // Chat thread
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      _ChatBubble(
                        sender: ticket.senderName,
                        text: ticket.message,
                        timeLabel: formatShortDateTime(ticket.createdAt),
                        isAdmin: false,
                      ),
                      for (final reply in ticket.replies) ...[
                        const SizedBox(height: 12),
                        _ChatBubble(
                          sender: reply.sender,
                          text: reply.text,
                          timeLabel: formatShortDateTime(reply.createdAt),
                          isAdmin: reply.isAdmin,
                        ),
                      ],
                    ],
                  ),
                ),

                // Composer
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(23),
                    ),
                    border: Border(top: BorderSide(color: p.divider)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendReply(),
                          decoration: const InputDecoration(
                            hintText: 'Write a reply to customer...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _sendReply,
                        icon: const Icon(Icons.send_rounded, size: 17),
                        label: const Text('Send'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.primary,
                          foregroundColor: p.activePillTextColor,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.sender,
    required this.text,
    required this.timeLabel,
    required this.isAdmin,
  });

  final String sender;
  final String text;
  final String timeLabel;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Align(
      alignment: isAdmin ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: isAdmin ? p.primary : p.surfaceSubtle,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isAdmin ? 16 : 4),
              bottomRight: Radius.circular(isAdmin ? 4 : 16),
            ),
            border: isAdmin ? null : Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment:
                isAdmin ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                sender,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isAdmin
                      ? p.activePillTextColor.withValues(alpha: 0.78)
                      : p.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                text,
                style: TextStyle(
                  fontSize: 13.5,
                  color: isAdmin ? p.activePillTextColor : p.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                timeLabel,
                style: TextStyle(
                  fontSize: 10.2,
                  color: isAdmin
                      ? p.activePillTextColor.withValues(alpha: 0.7)
                      : p.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showExtendPlanDialog(
  BuildContext context,
  PosController controller,
  KiranaStore store,
) async {
  final p = context.posTheme;
  var selectedPlan = store.plan;
  var selectedMonths = 3;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setModalState) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Extend Plan — ${store.storeName}',
          style: PosTypography.title(context, size: 17),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Plan Tier',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: StorePlan.values.map((plan) {
                  final active = plan == selectedPlan;
                  return ChoiceChip(
                    label: Text('${plan.label} (₹${plan.monthlyPrice.toInt()})'),
                    selected: active,
                    showCheckmark: false,
                    onSelected: (_) => setModalState(() => selectedPlan = plan),
                    selectedColor: p.primary,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: active ? p.activePillTextColor : p.textPrimary,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Text(
                'Extend Duration',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [1, 3, 6, 12].map((mo) {
                  final active = mo == selectedMonths;
                  return ChoiceChip(
                    label: Text('+$mo mo'),
                    selected: active,
                    showCheckmark: false,
                    onSelected: (_) => setModalState(() => selectedMonths = mo),
                    selectedColor: p.primary,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: active ? p.activePillTextColor : p.textPrimary,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              controller.extendStoreSubscription(
                storeId: store.id,
                additionalMonths: selectedMonths,
                newPlan: selectedPlan,
              );
              Navigator.pop(dialogContext);
            },
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.activePillTextColor,
            ),
            child: Text('Extend +$selectedMonths mo'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmDeleteStoreDialog(
  BuildContext context,
  PosController controller,
  KiranaStore store,
) async {
  final p = context.posTheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Delete Store?',
        style: PosTypography.title(dialogContext, size: 17),
      ),
      content: Text(
        'Remove "${store.storeName}" from your SaaS platform?',
        style: TextStyle(color: p.textSecondary),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true) {
    controller.deleteStore(store.id);
    return true;
  }
  return false;
}

Future<void> showAddStoreDialog(
  BuildContext context,
  PosController controller,
) async {
  final p = context.posTheme;
  final storeNameC = TextEditingController();
  final ownerC = TextEditingController();
  final phoneC = TextEditingController();
  final emailC = TextEditingController();
  final passC = TextEditingController(text: '1234');
  final upiC = TextEditingController();
  final addressC = TextEditingController();
  var plan = StorePlan.growth;
  var months = 1;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setModalState) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Add New Kirana Store',
          style: PosTypography.title(context, size: 17.5),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: storeNameC,
                  decoration: const InputDecoration(labelText: 'Store Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ownerC,
                  decoration: const InputDecoration(labelText: 'Owner Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneC,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailC,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Login Email *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passC,
                  decoration: const InputDecoration(labelText: 'Login Password *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: upiC,
                  decoration: const InputDecoration(labelText: 'UPI ID'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressC,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<StorePlan>(
                        value: plan,
                        decoration: const InputDecoration(labelText: 'Plan'),
                        items: StorePlan.values
                            .map((pl) => DropdownMenuItem(
                                  value: pl,
                                  child: Text(pl.label),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => plan = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: months,
                        decoration: const InputDecoration(labelText: 'Months'),
                        items: [1, 3, 6, 12]
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text('$m mo'),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => months = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (storeNameC.text.trim().isEmpty ||
                  ownerC.text.trim().isEmpty ||
                  emailC.text.trim().isEmpty ||
                  passC.text.trim().isEmpty) {
                return;
              }
              controller.addStore(
                storeName: storeNameC.text,
                ownerName: ownerC.text,
                phone: phoneC.text,
                email: emailC.text,
                password: passC.text,
                address: addressC.text,
                upiId: upiC.text,
                plan: plan,
                months: months,
              );
              Navigator.pop(dialogContext);
            },
            style: FilledButton.styleFrom(
              backgroundColor: p.primary,
              foregroundColor: p.activePillTextColor,
            ),
            child: const Text('Create Store'),
          ),
        ],
      ),
    ),
  );
}

/// Embedded 20-Theme Gallery grid matching the exact app themes.
class AdminThemesGrid extends StatelessWidget {
  const AdminThemesGrid({super.key, required this.controller});

  final PosController controller;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 210,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.15,
      ),
      itemCount: kPosThemes.length,
      itemBuilder: (context, index) {
        final theme = kPosThemes[index];
        final active = controller.theme.id == theme.id;
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => controller.setTheme(theme.id),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: active ? p.primary : theme.border,
                width: active ? 2.5 : 1,
              ),
              boxShadow: theme.cardShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: theme.heroGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: active
                          ? Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: theme.primary,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        theme.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.2,
                          fontWeight: FontWeight.w700,
                          color: theme.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      theme.isDark ? 'Dark' : 'Light',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DetailTabButton extends StatelessWidget {
  const _DetailTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.hasBadge = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool hasBadge;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final color = selected
        ? (p.isDark ? p.primaryBright : p.primary)
        : p.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? color : Colors.transparent,
              width: 2.5,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.2,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: color,
              ),
            ),
            if (hasBadge) ...[
              const SizedBox(width: 6),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF2563EB),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniMetricCard extends StatelessWidget {
  const _MiniMetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Container(
      width: 196,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: p.isDark ? p.primaryBright : p.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11.4, color: p.textSecondary),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PosTypography.number(context, size: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.2, color: p.textSecondary),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(
                fontSize: 12.8,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
