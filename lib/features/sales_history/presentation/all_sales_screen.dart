import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../home/presentation/widgets/sales_history_card.dart';

class AllSalesScreen extends StatefulWidget {
  const AllSalesScreen({
    super.key,
    required this.controller,
  });

  final PosController controller;

  @override
  State<AllSalesScreen> createState() => _AllSalesScreenState();
}

class _AllSalesScreenState extends State<AllSalesScreen> {
  PaymentMethod? _methodFilter;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Scaffold(
      backgroundColor: p.canvas,
      appBar: AppBar(
        title: const Text('All Sales History'),
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final records = widget.controller.salesHistory.where((r) {
            return _methodFilter == null || r.paymentMethod == _methodFilter;
          }).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _FilterPill(
                      label: 'All',
                      selected: _methodFilter == null,
                      onTap: () => setState(() => _methodFilter = null),
                    ),
                    const SizedBox(width: 8),
                    for (final method in PaymentMethod.values) ...[
                      _FilterPill(
                        label: method.label,
                        selected: _methodFilter == method,
                        onTap: () => setState(() => _methodFilter = method),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                  boxShadow: p.cardShadow,
                ),
                clipBehavior: Clip.antiAlias,
                child: records.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(28),
                        child: Center(
                          child: Text(
                            'No sales match this filter.',
                            style: TextStyle(color: p.textSecondary),
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < records.length; i++) ...[
                            SaleHistoryTile(record: records[i]),
                            if (i < records.length - 1)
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
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onTap(),
      selectedColor: p.primary,
      backgroundColor: p.surface,
      side: BorderSide(color: selected ? p.primary : p.border),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: selected ? p.activePillTextColor : p.textSecondary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }
}
