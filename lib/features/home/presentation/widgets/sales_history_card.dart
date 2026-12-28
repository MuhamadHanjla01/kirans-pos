import 'package:flutter/material.dart';

import '../../../../core/models/pos_models.dart';
import '../../../../core/theme/pos_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class SalesHistoryCard extends StatelessWidget {
  const SalesHistoryCard({
    super.key,
    required this.records,
    required this.onViewAllTap,
    this.onRecordTap,
    this.maxVisible = 4,
  });

  final List<SaleRecord> records;
  final VoidCallback onViewAllTap;
  final ValueChanged<SaleRecord>? onRecordTap;
  final int maxVisible;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final visibleRecords = records.take(maxVisible).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Sales History',
                  style: PosTypography.title(context, size: 16.5),
                ),
              ),
              TextButton(
                onPressed: onViewAllTap,
                style: TextButton.styleFrom(
                  foregroundColor: p.isDark ? p.primaryBright : p.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'View All',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
            boxShadow: p.cardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: visibleRecords.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'No sales recorded yet. Tap + to create your first bill.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < visibleRecords.length; i++) ...[
                      SaleHistoryTile(
                        record: visibleRecords[i],
                        onTap: onRecordTap == null
                            ? null
                            : () => onRecordTap!(visibleRecords[i]),
                      ),
                      if (i < visibleRecords.length - 1)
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
  }
}

class SaleHistoryTile extends StatelessWidget {
  const SaleHistoryTile({
    super.key,
    required this.record,
    this.onTap,
  });

  final SaleRecord record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final badgeBg = p.isDark
        ? record.iconColor.withValues(alpha: 0.18)
        : record.badgeColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  record.icon,
                  size: 20,
                  color: record.iconColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.2,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      record.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                CurrencyFormatter.inr(record.amount, decimals: 2),
                style: PosTypography.number(
                  context,
                  size: 13.8,
                  weight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
