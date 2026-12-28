import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/bill_printer.dart';
import '../../../core/utils/currency_formatter.dart';

/// Opens a bottom sheet to edit a Khata customer's name and phone number.
Future<void> showEditKhataCustomerSheet(
  BuildContext context, {
  required PosController controller,
  required KhataAccount account,
}) async {
  final p = context.posTheme;
  final nameController = TextEditingController(text: account.name);
  final phoneController = TextEditingController(text: account.phone);

  await showModalBottomSheet<void>(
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
                'Edit Khata Customer',
                style: PosTypography.title(context, size: 17),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Customer Name',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone / WhatsApp Number',
                  prefixIcon: Icon(Icons.phone_outlined, size: 19),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final newName = nameController.text.trim();
                    if (newName.isEmpty) return;
                    controller.updateKhataCustomer(
                      accountId: account.id,
                      name: newName,
                      phone: phoneController.text.trim(),
                    );
                    Navigator.pop(sheetContext);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('Updated $newName details'),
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
                    'Save Changes',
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

/// Confirms removal of a Khata customer, deletes them, and offers Undo.
Future<bool> confirmAndDeleteKhataCustomer(
  BuildContext context, {
  required PosController controller,
  required KhataAccount account,
  bool popOnDelete = false,
}) async {
  final p = context.posTheme;
  final messenger = ScaffoldMessenger.of(context);
  final hasDue = account.dueAmount > 0;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Remove Customer?',
        style: PosTypography.title(dialogContext, size: 17),
      ),
      content: Text(
        hasDue
            ? 'Remove "${account.name}" from Khata? Pending due of ${CurrencyFormatter.inr(account.dueAmount, decimals: 2)} will also be removed.'
            : 'Remove "${account.name}" from your Khata ledger?',
        style: TextStyle(color: p.textSecondary, fontSize: 13.8),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text('Cancel', style: TextStyle(color: p.textSecondary)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Remove'),
        ),
      ],
    ),
  );

  if (confirmed != true) return false;
  final removed = controller.deleteKhataCustomer(account.id);
  if (removed == null) return false;
  if (popOnDelete && context.mounted) {
    Navigator.of(context).pop();
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Removed ${removed.account.name} from Khata'),
        action: SnackBarAction(
          label: 'Undo',
          textColor: p.isDark ? p.primaryBright : Colors.white,
          onPressed: () {
            controller.restoreKhataCustomer(removed.account, removed.index);
          },
        ),
      ),
    );
  return true;
}

/// Displays a particular customer's full date-wise Khata ledger (exact products
/// sold, split/partial payments, collections) with direct WhatsApp sharing.
class KhataDetailScreen extends StatelessWidget {
  const KhataDetailScreen({
    super.key,
    required this.controller,
    required this.accountId,
  });

  final PosController controller;
  final String accountId;

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} · $hour12:$min $period';
  }

  void _showCollectSheet(BuildContext context, KhataAccount account) {
    final p = context.posTheme;
    final amountController =
        TextEditingController(text: account.dueAmount.toStringAsFixed(0));
    var mode = PaymentMethod.upi;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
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
                      '${account.name} · Pending ${CurrencyFormatter.inr(account.dueAmount, decimals: 2)}',
                      style: TextStyle(fontSize: 13, color: p.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Received Amount (₹)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [PaymentMethod.upi, PaymentMethod.cash]
                          .map((m) => Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: m == PaymentMethod.upi ? 8 : 0,
                                  ),
                                  child: ChoiceChip(
                                    label: Center(child: Text(m.label)),
                                    selected: mode == m,
                                    showCheckmark: false,
                                    onSelected: (_) =>
                                        setModalState(() => mode = m),
                                    selectedColor: p.primary,
                                    backgroundColor: p.surfaceSubtle,
                                    labelStyle: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: mode == m
                                          ? p.activePillTextColor
                                          : p.textPrimary,
                                    ),
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          final amount =
                              double.tryParse(amountController.text.trim());
                          if (amount == null || amount <= 0) return;
                          controller.recordKhataPayment(
                            account.id,
                            amount,
                            mode: mode,
                          );
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Received ${CurrencyFormatter.inr(amount, decimals: 2)} (${mode.label}) from ${account.name}',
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final p = context.posTheme;
        final accentText = p.isDark ? p.primaryBright : p.primary;
        KhataAccount? found;
        for (final a in controller.khataAccounts) {
          if (a.id == accountId) {
            found = a;
            break;
          }
        }
        if (found == null) {
          return Scaffold(
            backgroundColor: p.canvas,
            appBar: AppBar(title: const Text('Khata')),
            body: Center(
              child: Text(
                'Customer removed.',
                style: TextStyle(color: p.textSecondary),
              ),
            ),
          );
        }
        final account = found;
        final isSettled = account.dueAmount <= 0;

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            title: Text(account.name),
            actions: [
              IconButton(
                tooltip: 'Edit customer',
                onPressed: () => showEditKhataCustomerSheet(
                  context,
                  controller: controller,
                  account: account,
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Remove customer',
                onPressed: () => confirmAndDeleteKhataCustomer(
                  context,
                  controller: controller,
                  account: account,
                  popOnDelete: true,
                ),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: p.isDark
                      ? const Color(0xFFFCA5A5)
                      : const Color(0xFFB91C1C),
                ),
              ),
              IconButton(
                tooltip: 'Send Khata on WhatsApp',
                onPressed: () async {
                  await shareKhataLedgerOnWhatsApp(
                    storeName: controller.storeName,
                    upiId: controller.upiId,
                    account: account,
                  );
                },
                icon: const Icon(
                  Icons.chat_rounded,
                  color: Color(0xFF16A34A),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            physics: const BouncingScrollPhysics(),
            children: [
              // Customer Summary Hero Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: p.heroGradient,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: p.heroShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: p.heroOverlay,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Center(
                            child: Text(
                              account.initials,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: p.heroForeground,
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
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: p.heroForeground,
                                ),
                              ),
                              Text(
                                account.phone,
                                style: TextStyle(
                                  fontSize: 12.2,
                                  color: p.heroMutedForeground,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(height: 1, color: p.heroOverlay),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isSettled ? 'Account Status' : 'Pending Due',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.heroMutedForeground,
                                ),
                              ),
                              Text(
                                isSettled
                                    ? 'Settled'
                                    : CurrencyFormatter.inr(
                                        account.dueAmount,
                                        decimals: 2,
                                      ),
                                style: PosTypography.number(
                                  context,
                                  size: 23,
                                  color: p.heroForeground,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isSettled)
                          FilledButton.icon(
                            onPressed: () =>
                                _showCollectSheet(context, account),
                            icon: const Icon(
                              Icons.payments_outlined,
                              size: 16,
                            ),
                            label: const Text(
                              'Collect',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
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
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Primary WhatsApp Statement Share button
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    final ok = await shareKhataLedgerOnWhatsApp(
                      storeName: controller.storeName,
                      upiId: controller.upiId,
                      account: account,
                    );
                    if (!context.mounted) return;
                    if (!ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Add a valid 10-digit customer phone to share on WhatsApp.',
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.chat_rounded, size: 19),
                  label: Text(
                    'Send Statement on WhatsApp (${account.phone})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: 13,
                      horizontal: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 18),
              Text(
                'Date-wise Products & Payments (${account.entries.length})',
                style: PosTypography.title(context, size: 15.8),
              ),
              const SizedBox(height: 10),

              if (account.entries.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.border),
                  ),
                  child: Center(
                    child: Text(
                      'No transactions recorded for this customer yet.',
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                  ),
                )
              else
                for (final entry in account.entries) ...[
                  _KhataEntryCard(
                    entry: entry,
                    dateLabel: _formatDate(entry.dateTime),
                    accentText: accentText,
                    onShareSingle: () async {
                      await shareKhataLedgerOnWhatsApp(
                        storeName: controller.storeName,
                        upiId: controller.upiId,
                        account: account,
                        singleEntry: entry,
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _KhataEntryCard extends StatelessWidget {
  const _KhataEntryCard({
    required this.entry,
    required this.dateLabel,
    required this.accentText,
    required this.onShareSingle,
  });

  final KhataEntry entry;
  final String dateLabel;
  final Color accentText;
  final VoidCallback onShareSingle;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final isSale = entry.type == KhataEntryType.sale;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isSale ? p.amberSoft : p.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isSale
                      ? Icons.shopping_bag_outlined
                      : Icons.payments_outlined,
                  size: 18,
                  color: isSale ? p.amberIcon : p.accentSoftText,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSale
                          ? (entry.billNumber != null
                              ? 'Sale · ${entry.billNumber}'
                              : 'Khata Sale')
                          : 'Payment Received (${entry.paidMode?.label ?? "UPI"})',
                      style: TextStyle(
                        fontSize: 13.8,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      dateLabel,
                      style: TextStyle(fontSize: 11.4, color: p.textTertiary),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Share this entry on WhatsApp',
                visualDensity: VisualDensity.compact,
                onPressed: onShareSingle,
                icon: const Icon(
                  Icons.chat_outlined,
                  size: 19,
                  color: Color(0xFF16A34A),
                ),
              ),
            ],
          ),
          if (isSale && entry.items.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.divider),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < entry.items.length; i++) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${entry.items[i].name} × ${entry.items[i].quantity}',
                            style: TextStyle(
                              fontSize: 12.4,
                              color: p.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          CurrencyFormatter.inr(
                            entry.items[i].lineTotal,
                            decimals: 2,
                          ),
                          style: PosTypography.number(
                            context,
                            size: 12.4,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (i < entry.items.length - 1) const SizedBox(height: 5),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              if (isSale) ...[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bill: ${CurrencyFormatter.inr(entry.billTotal, decimals: 2)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      if (entry.paidNow > 0)
                        Text(
                          'Paid Now (${entry.paidMode?.label ?? "Cash"}): ${CurrencyFormatter.inr(entry.paidNow, decimals: 2)}',
                          style: TextStyle(
                            fontSize: 11.8,
                            fontWeight: FontWeight.w600,
                            color: accentText,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.amberSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '+${CurrencyFormatter.inr(entry.dueDelta, decimals: 2)} due',
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w800,
                      color: p.amberIcon,
                      fontFeatures: PosTypography.tabular,
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: Text(
                    entry.note ?? 'Due balance settled',
                    style: TextStyle(fontSize: 12.2, color: p.textSecondary),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '−${CurrencyFormatter.inr(entry.paidNow, decimals: 2)} paid',
                    style: TextStyle(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w800,
                      color: p.accentSoftText,
                      fontFeatures: PosTypography.tabular,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
