import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../theme/pos_theme.dart';
import '../utils/currency_formatter.dart';

/// Builds a standard NPCI UPI deep-link URI compatible with GPay, PhonePe,
/// Paytm, BHIM, and all Indian UPI apps (uses `%20` instead of `+` for spaces).
String buildUpiPaymentUri({
  required String upiId,
  required String payeeName,
  required double amount,
  String note = 'Bill Payment',
}) {
  final pa = Uri.encodeComponent(upiId.trim());
  final pn = Uri.encodeComponent(payeeName.trim().isEmpty ? 'Store' : payeeName.trim());
  final am = amount.toStringAsFixed(2);
  final tn = Uri.encodeComponent(note.trim());
  return 'upi://pay?pa=$pa&pn=$pn&am=$am&cu=INR&tn=$tn';
}

/// Crisp scannable dynamic UPI QR code card with white quiet zone.
class UpiQrCard extends StatelessWidget {
  const UpiQrCard({
    super.key,
    required this.upiId,
    required this.payeeName,
    required this.amount,
    this.note = 'POS Bill Payment',
    this.compact = false,
  });

  final String upiId;
  final String payeeName;
  final double amount;
  final String note;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;
    final cleanUpi = upiId.trim();
    final isValidUpi = cleanUpi.contains('@') && !cleanUpi.contains(' ');
    final upiUri = buildUpiPaymentUri(
      upiId: cleanUpi,
      payeeName: payeeName,
      amount: amount,
      note: note,
    );
    final qrSize = compact ? 132.0 : 172.0;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.qr_code_2_rounded, size: 20, color: accentText),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  compact ? 'Scan to Pay Partial UPI' : 'Scan & Pay via UPI',
                  style: TextStyle(
                    fontSize: compact ? 12.8 : 13.8,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  CurrencyFormatter.inr(amount, decimals: 2),
                  style: PosTypography.number(
                    context,
                    size: compact ? 12 : 13,
                    weight: FontWeight.w800,
                    color: p.accentSoftText,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 10 : 14),
          if (!isValidUpi)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.amberSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Set a valid UPI ID (example: shop@okaxis) in Profile to generate a scannable QR code.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w600,
                  color: p.amberIcon,
                ),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: QrImageView(
                data: upiUri,
                version: QrVersions.auto,
                size: qrSize,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Color(0xFF0F172A),
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Color(0xFF0F172A),
                ),
                gapless: true,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              cleanUpi,
              style: TextStyle(
                fontSize: 12.6,
                fontWeight: FontWeight.w700,
                color: accentText,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'GPay · PhonePe · Paytm · BHIM',
              style: TextStyle(
                fontSize: 11.2,
                color: p.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
