import 'package:flutter/material.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/product_image.dart';
import '../../home/presentation/widgets/top_header_bar.dart';
import 'add_edit_product_sheet.dart';
import 'barcode_scanner_sheet.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({
    super.key,
    required this.controller,
    required this.onOpenDrawer,
    required this.onOpenNotifications,
  });

  final PosController controller;
  final VoidCallback onOpenDrawer;
  final VoidCallback onOpenNotifications;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  String _query = '';
  ProductCategory _selectedCategory = ProductCategory.all;

  Future<void> _scanToAdd() async {
    final code = await showBarcodeScannerSheet(context);
    if (!mounted || code == null || code.trim().isEmpty) return;
    await showAddEditProductSheet(
      context,
      controller: widget.controller,
      initialBarcode: code.trim(),
    );
  }

  Future<void> _confirmDelete(ProductItem item) async {
    final p = context.posTheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete Product?',
          style: PosTypography.title(dialogContext, size: 17),
        ),
        content: Text(
          'Remove "${item.name}" from your products catalog?',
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final removed = widget.controller.deleteProduct(item.id);
    if (removed == null || !mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted ${removed.item.name}'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: p.isDark ? p.primaryBright : Colors.white,
            onPressed: () {
              widget.controller.restoreProduct(removed.item, removed.index);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.posTheme;
        final accentText = p.isDark ? p.primaryBright : p.primary;
        final filtered = widget.controller.products.where((item) {
          final matchesCategory = _selectedCategory == ProductCategory.all ||
              item.category == _selectedCategory;
          final q = _query.trim().toLowerCase();
          final matchesQuery = q.isEmpty ||
              item.name.toLowerCase().contains(q) ||
              (item.barcode?.toLowerCase().contains(q) ?? false);
          return matchesCategory && matchesQuery;
        }).toList();

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TopHeaderBar(
                      title: 'Products',
                      unreadCount: widget.controller.unreadNotificationCount,
                      onMenuTap: widget.onOpenDrawer,
                      onNotificationTap: widget.onOpenNotifications,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: (value) => setState(() => _query = value),
                            decoration: InputDecoration(
                              hintText: 'Search atta, oil, tea, milk...',
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: p.textSecondary,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Scan barcode to add',
                                onPressed: _scanToAdd,
                                icon: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: accentText,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: () => showAddEditProductSheet(
                              context,
                              controller: widget.controller,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 19),
                            label: const Text(
                              'Add',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primary,
                              foregroundColor: p.activePillTextColor,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: ProductCategory.values.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final category = ProductCategory.values[index];
                          final active = category == _selectedCategory;
                          return ChoiceChip(
                            label: Text(category.label),
                            selected: active,
                            showCheckmark: false,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = category),
                            selectedColor: p.primary,
                            backgroundColor: p.surface,
                            side: BorderSide(color: active ? p.primary : p.border),
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color:
                                  active ? p.activePillTextColor : p.textSecondary,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${filtered.length} product${filtered.length == 1 ? '' : 's'}',
                                style: TextStyle(
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => widget.controller
                                    .refreshActiveStoreFromServer(),
                                child: Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: Icon(
                                    Icons.refresh_rounded,
                                    size: 16,
                                    color: accentText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _scanToAdd,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 14,
                                    color: accentText,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Add via Barcode',
                                    style: TextStyle(
                                      fontSize: 12.2,
                                      fontWeight: FontWeight.w700,
                                      color: accentText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
                  child: Center(
                    child: !widget.controller.isHydrated &&
                            widget.controller.products.isEmpty &&
                            _query.trim().isEmpty
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: accentText),
                              const SizedBox(height: 12),
                              Text(
                                'Loading your products...',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 46,
                                color: p.textTertiary,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No products found',
                                style: PosTypography.title(context, size: 16),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap "Add" or scan a barcode to add your first item.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 122),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.67,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final item = filtered[index];
                      return _ProductGridCard(
                        item: item,
                        onEdit: () => showAddEditProductSheet(
                          context,
                          controller: widget.controller,
                          existingProduct: item,
                        ),
                        onDelete: () => _confirmDelete(item),
                      );
                    },
                    childCount: filtered.length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ProductGridCard extends StatelessWidget {
  const _ProductGridCard({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final ProductItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product image section
          Expanded(
            flex: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildCardImage(p),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: (item.isLowStock ? p.amberSoft : p.surface)
                          .withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item.isLowStock ? 'Low: ${item.stock}' : '${item.stock} left',
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w700,
                        color: item.isLowStock ? p.amberIcon : p.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (item.barcode != null && item.barcode!.isNotEmpty)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: p.surface.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Icon(
                        Icons.qr_code_2_rounded,
                        size: 14,
                        color: accentText,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Name, Price & Action buttons
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.2,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    CurrencyFormatter.inr(item.price, decimals: 0),
                    style: PosTypography.number(
                      context,
                      size: 16.5,
                      weight: FontWeight.w800,
                      color: accentText,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(
                        child: _CardActionButton(
                          icon: Icons.edit_outlined,
                          label: 'Edit',
                          color: accentText,
                          bgColor: p.accentSoft,
                          onTap: onEdit,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _CardActionButton(
                          icon: Icons.delete_outline_rounded,
                          label: 'Delete',
                          color: p.isDark
                              ? const Color(0xFFFCA5A5)
                              : const Color(0xFFB91C1C),
                          bgColor: p.isDark
                              ? const Color(0xFF3A1A1A)
                              : const Color(0xFFFEE2E2),
                          onTap: onDelete,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardImage(PosThemePalette p) {
    return ProductImage(
      imageBytes: item.imageBytes,
      imageUrl: item.imageUrl,
      placeholder: _placeholder(p),
    );
  }

  Widget _placeholder(PosThemePalette p) {
    final bg = p.isDark ? item.iconColor.withValues(alpha: 0.16) : item.badgeColor;
    return ColoredBox(
      color: bg,
      child: Center(
        child: Icon(item.icon, size: 36, color: item.iconColor),
      ),
    );
  }
}

class _CardActionButton extends StatelessWidget {
  const _CardActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13.5, color: color),
                const SizedBox(width: 3),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: color,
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
