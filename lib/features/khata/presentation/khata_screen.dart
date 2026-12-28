import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../home/presentation/widgets/top_header_bar.dart';
import 'khata_detail_screen.dart';

class KhataScreen extends StatelessWidget {
  const KhataScreen({
    super.key,
    required this.controller,
    required this.onOpenDrawer,
    required this.onOpenNotifications,
  });

  final PosController controller;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final p = context.posTheme;
        final accounts = controller.khataAccounts;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
          physics: const BouncingScrollPhysics(),
          children: [
            TopHeaderBar(
              title: 'Khata Ledger',
              unreadCount: controller.unreadNotificationCount,
              onMenuTap: onOpenDrawer,
              onNotificationTap: onOpenNotifications,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: p.heroGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: p.heroShadow,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Pending Dues',
                          style: TextStyle(
                            color: p.heroMutedForeground,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          CurrencyFormatter.inr(controller.totalDues),
                          style: PosTypography.number(
                            context,
                            size: 26,
                            color: p.heroForeground,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${accounts.where((a) => a.dueAmount > 0).length} active accounts',
                          style: TextStyle(
                            color: p.heroMutedForeground,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _showAddCustomerSheet(context),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                    label: const Text('Add'),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.heroOverlay,
                      foregroundColor: p.heroForeground,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Customer Balances',
                    overflow: TextOverflow.ellipsis,
                    style: PosTypography.title(context, size: 16.5),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: controller.isRealtimeLive
                              ? const Color(0xFF16A34A)
                              : p.amberIcon,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        controller.isRealtimeLive ? 'Live' : 'Syncing',
                        style: TextStyle(
                          fontSize: 11.2,
                          fontWeight: FontWeight.w700,
                          color: controller.isRealtimeLive
                              ? const Color(0xFF15803D)
                              : p.amberIcon,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (accounts.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                  boxShadow: p.cardShadow,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 40,
                      color: p.textTertiary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No Khata customers yet',
                      style: PosTypography.title(context, size: 15),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap "Add" above to create a customer ledger.',
                      style: TextStyle(fontSize: 12.6, color: p.textSecondary),
                    ),
                  ],
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                  boxShadow: p.cardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (var i = 0; i < accounts.length; i++) ...[
                      _KhataAccountTile(
                        account: accounts[i],
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => KhataDetailScreen(
                                controller: controller,
                                accountId: accounts[i].id,
                              ),
                            ),
                          );
                        },
                        onCollect: () => _showCollectSheet(context, accounts[i]),
                        onEdit: () => showEditKhataCustomerSheet(
                          context,
                          controller: controller,
                          account: accounts[i],
                        ),
                        onDelete: () => confirmAndDeleteKhataCustomer(
                          context,
                          controller: controller,
                          account: accounts[i],
                        ),
                      ),
                      if (i < accounts.length - 1)
                        Divider(
                          height: 1,
                          indent: 14,
                          endIndent: 14,
                          color: p.divider,
                        ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  void _showCollectSheet(BuildContext context, KhataAccount account) {
    final p = context.posTheme;
    final amountController =
        TextEditingController(text: account.dueAmount.toStringAsFixed(0));

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final inset = MediaQuery.of(sheetContext).viewInsets.bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + inset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Collect Payment',
                  style: PosTypography.title(context, size: 17),
                ),
                const SizedBox(height: 4),
                Text(
                  '${account.name} · Pending ${CurrencyFormatter.inr(account.dueAmount)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Received Amount (₹)',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final amount = double.tryParse(amountController.text.trim());
                      if (amount == null || amount <= 0) return;
                      controller.recordKhataPayment(account.id, amount);
                      Navigator.pop(sheetContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Received ${CurrencyFormatter.inr(amount)} from ${account.name}',
                          ),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.activePillTextColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Confirm Payment',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddCustomerSheet(BuildContext context) {
    final p = context.posTheme;
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final dueController = TextEditingController(text: '0');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final inset = MediaQuery.of(sheetContext).viewInsets.bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + inset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New Khata Customer',
                  style: PosTypography.title(context, size: 17),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(hintText: 'Customer name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Phone number'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dueController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(hintText: 'Opening due (₹)'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (nameController.text.trim().isEmpty) return;
                      controller.addKhataCustomer(
                        name: nameController.text,
                        phone: phoneController.text,
                        openingDue: double.tryParse(dueController.text.trim()) ?? 0,
                      );
                      Navigator.pop(sheetContext);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.activePillTextColor,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Add Customer',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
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

class _KhataAccountTile extends StatelessWidget {
  const _KhataAccountTile({
    required this.account,
    required this.onTap,
    required this.onCollect,
    required this.onEdit,
    required this.onDelete,
  });

  final KhataAccount account;
  final VoidCallback onTap;
  final VoidCallback onCollect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final isSettled = account.dueAmount <= 0;
    final phonePart = account.phone.trim().isNotEmpty ? '${account.phone.trim()} · ' : '';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 6, 13),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isSettled ? p.accentSoft : p.amberSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    account.initials,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isSettled ? p.accentSoftText : p.amberIcon,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.3,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$phonePart${account.entries.length} entr${account.entries.length == 1 ? 'y' : 'ies'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.6,
                        color: p.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    isSettled
                        ? 'Settled'
                        : CurrencyFormatter.inr(account.dueAmount),
                    style: PosTypography.number(
                      context,
                      size: 14.2,
                      weight: FontWeight.w800,
                      color: isSettled ? p.accentSoftText : p.amberIcon,
                    ),
                  ),
                  if (!isSettled)
                    InkWell(
                      onTap: onCollect,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'Collect',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.isDark ? p.primaryBright : p.primary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              PopupMenuButton<String>(
                tooltip: 'More actions',
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
                color: p.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                onSelected: (value) {
                  if (value == 'edit') {
                    onEdit();
                  } else if (value == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (menuContext) => [
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(
                          Icons.edit_outlined,
                          size: 18,
                          color: p.isDark ? p.primaryBright : p.primary,
                        ),
                        const SizedBox(width: 10),
                        const Flexible(
                          child: Text(
                            'Edit Customer',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: p.isDark
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFB91C1C),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Remove Customer',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.isDark
                                  ? const Color(0xFFFCA5A5)
                                  : const Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
