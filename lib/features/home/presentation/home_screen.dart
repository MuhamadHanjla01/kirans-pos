import 'package:flutter/material.dart';

import '../../../../core/models/pos_models.dart';
import '../../../../core/state/pos_controller.dart';
import '../../../../core/theme/pos_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import 'widgets/kpi_stat_grid.dart';
import 'widgets/sales_history_card.dart';
import 'widgets/sales_overview_chart_card.dart';
import 'widgets/today_sales_hero_card.dart';
import 'widgets/top_header_bar.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenDrawer,
    required this.onOpenNotifications,
    required this.onViewAllSales,
    required this.onOpenNewBill,
  });

  final PosController controller;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenNotifications;
  final VoidCallback onViewAllSales;
  final VoidCallback onOpenNewBill;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 118),
          physics: const BouncingScrollPhysics(),
          children: [
            TopHeaderBar(
              title: controller.storeName,
              unreadCount: controller.unreadNotificationCount,
              onMenuTap: onOpenDrawer,
              onNotificationTap: onOpenNotifications,
            ),
            const SizedBox(height: 14),
            TodaySalesHeroCard(
              totalSales: controller.todaySales,
              productsSold: controller.todayProductsSold,
              upiSales: controller.todayUpiSales,
              cashSales: controller.todayCashSales,
              onTap: onViewAllSales,
            ),
            const SizedBox(height: 16),
            KpiStatGrid(
              monthlyBills: controller.monthlyBills,
              totalProducts: controller.totalProducts,
              totalEarning: controller.totalEarning,
              totalDues: controller.totalDues,
              onBillsTap: onViewAllSales,
              onProductsTap: () => controller.setTab(1),
              onEarningTap: onViewAllSales,
              onDuesTap: () => controller.setTab(2),
            ),
            const SizedBox(height: 16),
            SalesOverviewChartCard(
              series: controller.activeChartSeries,
              selectedPeriod: controller.salesPeriod,
              onPeriodChanged: controller.setSalesPeriod,
            ),
            const SizedBox(height: 20),
            SalesHistoryCard(
              records: controller.salesHistory,
              onViewAllTap: onViewAllSales,
              onRecordTap: (record) => _showReceiptSheet(context, record),
            ),
          ],
        );
      },
    );
  }

  void _showReceiptSheet(BuildContext context, SaleRecord record) {
    final p = context.posTheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: p.isDark
                        ? record.iconColor.withValues(alpha: 0.18)
                        : record.badgeColor,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(record.icon, color: record.iconColor, size: 26),
                ),
                const SizedBox(height: 12),
                Text(
                  record.title,
                  style: PosTypography.title(context, size: 17),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  record.subtitle,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (record.customerName != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Customer: ${record.customerName}',
                    style: TextStyle(
                      color: p.isDark ? p.primaryBright : p.primary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Paid',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.textSecondary,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.inr(record.amount, decimals: 2),
                        style: PosTypography.number(
                          context,
                          size: 20,
                          color: p.isDark ? p.primaryBright : p.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Receipt shared for ${record.title}'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Share'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.isDark ? p.primaryBright : p.primary,
                          side: BorderSide(color: p.border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          onOpenNewBill();
                        },
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('New Bill'),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.primary,
                          foregroundColor: p.activePillTextColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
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
