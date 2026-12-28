import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/bill_printer.dart';
import '../../../core/utils/currency_formatter.dart';

/// Shows a printable thermal-style bill preview after checkout with
/// `Print Bill`, `New Bill`, and `Done` actions.
Future<bool?> showBillReceiptDialog(
  BuildContext context, {
  required BillReceipt receipt,
}) {
  final p = context.posTheme;
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final dt = receipt.issuedAt;
      final dateStr =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      final hour12 = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
      final timeStr =
          '$hour12:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}';

      return Dialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.receipt_long_rounded,
                    size: 28,
                    color: p.isDark ? p.primaryBright : p.primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Bill Paid!',
                  style: PosTypography.title(dialogContext, size: 18),
                ),
                const SizedBox(height: 12),

                // Thermal receipt paper preview
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        receipt.storeName,
                        textAlign: TextAlign.center,
                        style: PosTypography.title(dialogContext, size: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        receipt.storeAddress,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.2, color: p.textSecondary),
                      ),
                      Text(
                        receipt.storePhone,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.2, color: p.textSecondary),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Divider(color: p.divider, height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Bill: ${receipt.billNumber}',
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            receipt.paymentMethod.label,
                            style: TextStyle(
                              fontSize: 11.8,
                              fontWeight: FontWeight.w700,
                              color: p.isDark ? p.primaryBright : p.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$dateStr · $timeStr',
                        style: TextStyle(fontSize: 11.2, color: p.textTertiary),
                      ),
                      if (receipt.customerName != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Customer: ${receipt.customerName}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Divider(color: p.divider, height: 1),
                      ),
                      for (final item in receipt.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${item.product.name} × ${item.quantity}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.2,
                                    color: p.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                CurrencyFormatter.inr(
                                  item.lineTotal,
                                  decimals: 2,
                                ),
                                style: PosTypography.number(
                                  dialogContext,
                                  size: 12.4,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Divider(color: p.divider, height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'GRAND TOTAL',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.inr(
                              receipt.grandTotal,
                              decimals: 2,
                            ),
                            style: PosTypography.number(
                              dialogContext,
                              size: 17,
                              color: p.isDark ? p.primaryBright : p.primary,
                            ),
                          ),
                        ],
                      ),
                      if (receipt.isSplitKhata) ...[
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Paid Now (${receipt.paidNowMethod?.label ?? "Cash"})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.6,
                                  fontWeight: FontWeight.w600,
                                  color: p.accentSoftText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              CurrencyFormatter.inr(
                                receipt.paidNow ?? 0,
                                decimals: 2,
                              ),
                              style: PosTypography.number(
                                dialogContext,
                                size: 12,
                                color: p.accentSoftText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Added to Khata Due',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.6,
                                  fontWeight: FontWeight.w700,
                                  color: p.amberIcon,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              CurrencyFormatter.inr(
                                receipt.khataDueAdded ?? 0,
                                decimals: 2,
                              ),
                              style: PosTypography.number(
                                dialogContext,
                                size: 12.2,
                                color: p.amberIcon,
                              ),
                            ),
                          ],
                        ),
                      ] else if (receipt.cashReceived != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Cash: ${CurrencyFormatter.inr(receipt.cashReceived!)}',
                              style: TextStyle(
                                fontSize: 11.4,
                                color: p.textSecondary,
                              ),
                            ),
                            Text(
                              'Change: ${CurrencyFormatter.inr(receipt.changeAmount ?? 0, decimals: 2)}',
                              style: TextStyle(
                                fontSize: 11.4,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Primary action: Print Bill
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final printed = await printBillReceipt(receipt);
                      if (!dialogContext.mounted) return;
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            printed
                                ? 'Opening print dialog for ${receipt.billNumber}'
                                : 'Print preview ready (use browser print on desktop/mobile).',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.print_rounded, size: 19),
                    label: const Text(
                      'Print Bill',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.activePillTextColor,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
                // Conditional WhatsApp share — ONLY shown if customer phone was entered!
                if (receipt.hasWhatsappNumber) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        await shareBillOnWhatsApp(receipt);
                      },
                      icon: const Icon(Icons.chat_rounded, size: 18),
                      label: Text(
                        'Share on WhatsApp (${receipt.customerWhatsapp})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),

                // Secondary actions: Done / New Bill
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.textPrimary,
                          side: BorderSide(color: p.border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        child: const Text(
                          'Done',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.isDark ? p.primaryBright : p.primary,
                          side: BorderSide(color: p.border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        child: const Text(
                          'New Bill',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
