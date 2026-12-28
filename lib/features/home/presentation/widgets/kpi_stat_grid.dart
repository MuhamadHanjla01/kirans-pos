import 'package:flutter/material.dart';

import '../../../../core/theme/pos_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class KpiStatGrid extends StatelessWidget {
  const KpiStatGrid({
    super.key,
    required this.monthlyBills,
    required this.totalProducts,
    required this.totalEarning,
    required this.totalDues,
    this.onBillsTap,
    this.onProductsTap,
    this.onEarningTap,
    this.onDuesTap,
  });

  final int monthlyBills;
  final int totalProducts;
  final double totalEarning;
  final double totalDues;
  final VoidCallback? onBillsTap;
  final VoidCallback? onProductsTap;
  final VoidCallback? onEarningTap;
  final VoidCallback? onDuesTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Monthly Bills',
                value: CurrencyFormatter.count(monthlyBills),
                icon: Icons.receipt_long_outlined,
                badgeColor: p.accentSoft,
                iconColor: p.accentSoftText,
                onTap: onBillsTap,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: 'Total Products',
                value: CurrencyFormatter.count(totalProducts),
                icon: Icons.inventory_2_outlined,
                badgeColor: p.slateSoft,
                iconColor: p.slateIcon,
                onTap: onProductsTap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: 'Total Earning',
                value: CurrencyFormatter.inr(totalEarning),
                icon: Icons.account_balance_wallet_outlined,
                badgeColor: p.accentSoft,
                iconColor: p.accentSoftText,
                onTap: onEarningTap,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: 'Total Dues',
                value: CurrencyFormatter.inr(totalDues),
                icon: Icons.assignment_late_outlined,
                badgeColor: p.amberSoft,
                iconColor: p.amberIcon,
                onTap: onDuesTap,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.badgeColor,
    required this.iconColor,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color badgeColor;
  final Color iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(icon, size: 17, color: iconColor),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w500,
                          color: p.textSecondary,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: PosTypography.number(
                      context,
                      size: 21.5,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
