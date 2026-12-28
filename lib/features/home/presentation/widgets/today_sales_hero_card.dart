import 'package:flutter/material.dart';

import '../../../../core/theme/pos_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class TodaySalesHeroCard extends StatelessWidget {
  const TodaySalesHeroCard({
    super.key,
    required this.totalSales,
    required this.productsSold,
    required this.upiSales,
    required this.cashSales,
    this.onTap,
  });

  final double totalSales;
  final int productsSold;
  final double upiSales;
  final double cashSales;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: p.heroShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              gradient: p.heroGradient,
            ),
            child: InkWell(
              onTap: onTap,
              splashColor: p.heroForeground.withValues(alpha: 0.12),
              highlightColor: p.heroForeground.withValues(alpha: 0.06),
              child: Stack(
                children: [
                  Positioned(
                    right: -36,
                    top: -42,
                    child: IgnorePointer(
                      child: Container(
                        width: 148,
                        height: 148,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.heroArcOverlay,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 26,
                    bottom: -64,
                    child: IgnorePointer(
                      child: Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.heroForeground.withValues(alpha: 0.05),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 17, 18, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: p.heroOverlay,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: p.heroForeground.withValues(alpha: 0.14),
                                ),
                              ),
                              child: Icon(
                                Icons.payments_outlined,
                                color: p.heroForeground,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                "Today's Sales",
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: p.heroForeground.withValues(alpha: 0.94),
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  CurrencyFormatter.inr(totalSales, decimals: 2),
                                  style: PosTypography.number(
                                    context,
                                    size: 25,
                                    weight: FontWeight.w800,
                                    color: p.heroForeground,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Container(
                          height: 1,
                          color: p.heroOverlay,
                        ),
                        const SizedBox(height: 11),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _HeroMetaStat(
                              label: 'Products: ',
                              value: CurrencyFormatter.count(productsSold),
                            ),
                            _HeroMetaStat(
                              label: 'UPI: ',
                              value: CurrencyFormatter.inr(upiSales),
                            ),
                            _HeroMetaStat(
                              label: 'Cash: ',
                              value: CurrencyFormatter.inr(cashSales),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroMetaStat extends StatelessWidget {
  const _HeroMetaStat({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Flexible(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: label,
                style: TextStyle(
                  color: p.heroMutedForeground,
                  fontWeight: FontWeight.w400,
                ),
              ),
              TextSpan(
                text: value,
                style: TextStyle(
                  color: p.heroForeground,
                  fontWeight: FontWeight.w700,
                  fontFeatures: PosTypography.tabular,
                ),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 12.2, letterSpacing: -0.1),
        ),
      ),
    );
  }
}
