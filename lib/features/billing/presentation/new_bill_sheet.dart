import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/currency_formatter.dart';

Future<void> showNewBillSheet(BuildContext context, PosController controller) {
  final p = context.posTheme;
  if (controller.products.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Add at least one product before creating a bill.'),
      ),
    );
    return Future<void>.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) => _NewBillSheetBody(controller: controller),
  );
}

class _NewBillSheetBody extends StatefulWidget {
  const _NewBillSheetBody({required this.controller});

  final PosController controller;

  @override
  State<_NewBillSheetBody> createState() => _NewBillSheetBodyState();
}

class _NewBillSheetBodyState extends State<_NewBillSheetBody> {
  late ProductItem _selectedProduct;
  int _quantity = 1;
  PaymentMethod _paymentMethod = PaymentMethod.upi;
  String? _selectedKhataId;

  @override
  void initState() {
    super.initState();
    _selectedProduct = widget.controller.products.first;
    if (widget.controller.khataAccounts.isNotEmpty) {
      _selectedKhataId = widget.controller.khataAccounts.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;
    final total = _selectedProduct.price * _quantity;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.point_of_sale_rounded,
                    color: accentText,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    'Quick Sale / New Bill',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosTypography.title(context, size: 17.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'Select Product',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _selectedProduct.id,
              isExpanded: true,
              dropdownColor: p.surface,
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              items: widget.controller.products.map((product) {
                return DropdownMenuItem<String>(
                  value: product.id,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          product.name,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        CurrencyFormatter.inr(product.price),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: accentText,
                          fontFeatures: PosTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (id) {
                if (id == null) return;
                setState(() {
                  _selectedProduct =
                      widget.controller.products.firstWhere((item) => item.id == id);
                });
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Quantity',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: _quantity > 1
                            ? () => setState(() => _quantity--)
                            : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                      SizedBox(
                        width: 34,
                        child: Text(
                          '$_quantity',
                          textAlign: TextAlign.center,
                          style: PosTypography.number(context, size: 16),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _quantity++),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Payment Method',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: PaymentMethod.values.map((method) {
                final isSelected = _paymentMethod == method;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: method == PaymentMethod.khata ? 0 : 8,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _paymentMethod = method),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: isSelected ? p.primary : p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? p.primary : p.border,
                          ),
                        ),
                        child: Text(
                          method.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? p.activePillTextColor
                                : p.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_paymentMethod == PaymentMethod.khata &&
                widget.controller.khataAccounts.isNotEmpty) ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _selectedKhataId,
                dropdownColor: p.surface,
                decoration: const InputDecoration(
                  labelText: 'Customer Account',
                  contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: widget.controller.khataAccounts.map((acc) {
                  return DropdownMenuItem<String>(
                    value: acc.id,
                    child: Text(
                      '${acc.name} (Due ${CurrencyFormatter.inr(acc.dueAmount)})',
                      style: TextStyle(fontSize: 13.5, color: p.textPrimary),
                    ),
                  );
                }).toList(),
                onChanged: (value) => setState(() => _selectedKhataId = value),
              ),
            ],
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: p.accentSoft.withValues(alpha: p.isDark ? 0.9 : 0.65),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Bill Amount',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.isDark ? p.textPrimary : p.primaryDeep,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.inr(total, decimals: 2),
                    style: PosTypography.number(
                      context,
                      size: 20,
                      color: p.isDark ? p.primaryBright : p.primaryDeep,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  widget.controller.recordSale(
                    product: _selectedProduct,
                    quantity: _quantity,
                    paymentMethod: _paymentMethod,
                    khataCustomerId: _selectedKhataId,
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Bill saved · ${CurrencyFormatter.inr(total, decimals: 2)} via ${_paymentMethod.label}',
                      ),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.activePillTextColor,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text(
                  'Complete Sale',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
