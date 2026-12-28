import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/product_image.dart';
import '../../../core/widgets/smart_barcode_view.dart';
import '../../../core/widgets/upi_qr_card.dart';
import '../../products/presentation/add_edit_product_sheet.dart';
import 'bill_receipt_dialog.dart';

class PosBillingScreen extends StatefulWidget {
  const PosBillingScreen({
    super.key,
    required this.controller,
  });

  final PosController controller;

  @override
  State<PosBillingScreen> createState() => _PosBillingScreenState();
}

class _PosBillingScreenState extends State<PosBillingScreen> {
  final SmartBarcodeController _scannerController = SmartBarcodeController();

  final TextEditingController _barcodeInputController = TextEditingController();
  final List<CartItem> _cart = [];

  bool _scannerOpen = true;
  bool _torchOn = false;
  bool _scanFlash = false;
  bool _isSnapReading = false;
  bool _handlingUnknownBarcode = false;
  double _zoom = 1.0;

  String? _lastScannedCode;
  DateTime? _lastScannedAt;
  String? _lastScanBanner;
  String _engineStatus = 'Starting fast scanner...';
  Timer? _flashTimer;
  Timer? _bannerTimer;

  double get _billTotal =>
      _cart.fold<double>(0, (sum, item) => sum + item.lineTotal);
  int get _totalUnits =>
      _cart.fold<int>(0, (sum, item) => sum + item.quantity);

  @override
  void dispose() {
    _flashTimer?.cancel();
    _bannerTimer?.cancel();
    _barcodeInputController.dispose();
    super.dispose();
  }

  void _addProductToCart(ProductItem product, {bool showBanner = true}) {
    setState(() {
      final index = _cart.indexWhere((c) => c.product.id == product.id);
      if (index == -1) {
        _cart.insert(0, CartItem(product: product, quantity: 1));
      } else {
        final current = _cart[index];
        _cart[index] = current.copyWith(quantity: current.quantity + 1);
      }
      if (showBanner) {
        _lastScanBanner = 'Added ${product.name}';
      }
    });

    if (showBanner) {
      _bannerTimer?.cancel();
      _bannerTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _lastScanBanner = null);
      });
    }
  }

  void _updateCartQty(String productId, int delta) {
    setState(() {
      final index = _cart.indexWhere((c) => c.product.id == productId);
      if (index == -1) return;
      final nextQty = _cart[index].quantity + delta;
      if (nextQty <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index] = _cart[index].copyWith(quantity: nextQty);
      }
    });
  }

  void _removeFromCart(String productId) {
    setState(() => _cart.removeWhere((c) => c.product.id == productId));
  }

  void _triggerScanFlash() {
    HapticFeedback.mediumImpact();
    setState(() => _scanFlash = true);
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _scanFlash = false);
    });
  }

  Future<void> _handleBarcode(String rawCode, {bool fromCamera = false}) async {
    final code = rawCode.trim();
    if (code.isEmpty || _handlingUnknownBarcode) return;

    // Prevent accidental rapid double-scans of the exact same item held in view
    final now = DateTime.now();
    if (fromCamera &&
        _lastScannedCode == code &&
        _lastScannedAt != null &&
        now.difference(_lastScannedAt!) < const Duration(milliseconds: 1200)) {
      return;
    }
    _lastScannedCode = code;
    _lastScannedAt = now;

    // 1. Instant match against store catalog by barcode or exact name
    final normalized = code.toLowerCase();
    ProductItem? matched;
    for (final product in widget.controller.products) {
      if (product.barcode?.trim() == code ||
          product.name.toLowerCase() == normalized) {
        matched = product;
        break;
      }
    }

    if (matched != null) {
      _triggerScanFlash();
      _addProductToCart(matched);
      if (!fromCamera) _barcodeInputController.clear();
      return;
    }

    // 2. If not from camera, allow quick partial-name match
    if (!fromCamera) {
      final partial = widget.controller.products
          .where((p) => p.name.toLowerCase().contains(normalized))
          .toList();
      if (partial.length == 1) {
        _triggerScanFlash();
        _addProductToCart(partial.first);
        _barcodeInputController.clear();
        return;
      }
    }

    // 3. Unknown barcode -> pause scanner so camera isn't busy, open Add sheet, then add to cart
    _handlingUnknownBarcode = true;
    _triggerScanFlash();
    _scannerController.stop();
    final beforeIds = widget.controller.products.map((p) => p.id).toSet();

    await showAddEditProductSheet(
      context,
      controller: widget.controller,
      initialBarcode: code,
    );

    if (!mounted) return;
    _handlingUnknownBarcode = false;
    _barcodeInputController.clear();
    if (_scannerOpen) _scannerController.start();

    // If user saved the new product, immediately add it to the active bill cart
    for (final p in widget.controller.products) {
      if (!beforeIds.contains(p.id)) {
        _addProductToCart(p);
        break;
      }
    }
  }

  Future<void> _openCheckoutSheet() async {
    if (_cart.isEmpty) return;

    final result = await showModalBottomSheet<
        ({
          PaymentMethod method,
          String? customerId,
          double total,
          double? cashReceived,
          String? customerWhatsapp,
          double? khataPaidNow,
          PaymentMethod? khataPaidNowMethod,
        })>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.posTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => _CheckoutPaymentSheet(
        controller: widget.controller,
        cart: List.unmodifiable(_cart),
        totalAmount: _billTotal,
      ),
    );

    if (result == null || !mounted) return;

    final receipt = widget.controller.recordBill(
      items: List.unmodifiable(_cart),
      paymentMethod: result.method,
      khataCustomerId: result.customerId,
      cashReceived: result.cashReceived,
      customerWhatsapp: result.customerWhatsapp,
      khataPaidNow: result.khataPaidNow,
      khataPaidNowMethod: result.khataPaidNowMethod,
    );

    final startNew = await showBillReceiptDialog(context, receipt: receipt);

    if (!mounted) return;
    if (startNew == true) {
      setState(() {
        _cart.clear();
        _lastScannedCode = null;
        _lastScanBanner = null;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  void _toggleScanner() {
    setState(() => _scannerOpen = !_scannerOpen);
    if (_scannerOpen) {
      _scannerController.start();
    } else {
      _scannerController.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final p = context.posTheme;
        final accentText = p.isDark ? p.primaryBright : p.primary;
        final products = widget.controller.products;

        return Scaffold(
          backgroundColor: p.canvas,
          appBar: AppBar(
            title: const Text('POS Billing'),
            actions: [
              IconButton(
                tooltip: _scannerOpen ? 'Hide scanner' : 'Show scanner',
                onPressed: _toggleScanner,
                icon: Icon(
                  _scannerOpen
                      ? Icons.videocam_outlined
                      : Icons.qr_code_scanner_rounded,
                  color: accentText,
                ),
              ),
              if (_cart.isNotEmpty)
                IconButton(
                  tooltip: 'Clear cart',
                  onPressed: () => setState(() => _cart.clear()),
                  icon: Icon(
                    Icons.delete_sweep_outlined,
                    color: p.textSecondary,
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              // 1. Live continuous barcode scanner strip
              if (_scannerOpen)
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                  height: 212,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _scanFlash ? const Color(0xFF22C55E) : p.border,
                      width: _scanFlash ? 3 : 1,
                    ),
                    boxShadow: p.cardShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      SmartBarcodeView(
                        controller: _scannerController,
                        onBarcodeDetected: (value) =>
                            _handleBarcode(value, fromCamera: true),
                        onStatusChanged: (status) {
                          if (mounted) setState(() => _engineStatus = status);
                        },
                        errorBuilder: (_, message) => Container(
                          color: const Color(0xFF151B22),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.qr_code_scanner_rounded,
                                color: Colors.white60,
                                size: 32,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                message,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.8,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Enter barcode below or tap any product chip to add.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 11.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Center laser guide strip
                      IgnorePointer(
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 244,
                            height: 108,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _scanFlash
                                    ? const Color(0xFF22C55E)
                                    : Colors.white.withValues(alpha: 0.85),
                                width: 2.2,
                              ),
                            ),
                            child: Center(
                              child: Container(
                                height: 2,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                color: _scanFlash
                                    ? const Color(0xFF4ADE80)
                                    : const Color(0xCC22C55E),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Top-left live status pill
                      Positioned(
                        left: 10,
                        top: 10,
                        right: 92,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.56),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _lastScanBanner ?? _engineStatus,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _lastScanBanner != null
                                    ? const Color(0xFF86EFAC)
                                    : Colors.white,
                                fontSize: 11.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Bottom-left zoom selector + bottom-right Read Code button
                      Positioned(
                        left: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.60),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final z in const [1.0, 1.5, 2.0])
                                GestureDetector(
                                  onTap: () {
                                    setState(() => _zoom = z);
                                    _scannerController.setZoom(z);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _zoom == z
                                          ? const Color(0xFF22C55E)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Text(
                                      '${z == z.roundToDouble() ? z.toInt() : z}×',
                                      style: TextStyle(
                                        color: _zoom == z
                                            ? Colors.black
                                            : Colors.white,
                                        fontSize: 10.6,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: _isSnapReading
                              ? null
                              : () async {
                                  setState(() => _isSnapReading = true);
                                  final code =
                                      await _scannerController.snapAndRead();
                                  if (!mounted) return;
                                  setState(() => _isSnapReading = false);
                                  if (code != null && code.isNotEmpty) {
                                    _handleBarcode(code, fromCamera: true);
                                  }
                                },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16A34A),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isSnapReading)
                                  const SizedBox(
                                    width: 11,
                                    height: 11,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.8,
                                      color: Colors.white,
                                    ),
                                  )
                                else
                                  const Icon(
                                    Icons.document_scanner_outlined,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                const SizedBox(width: 4),
                                const Text(
                                  'Read Code',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.8,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Top-right camera controls
                      Positioned(
                        right: 6,
                        top: 4,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Torch',
                              onPressed: () async {
                                final next =
                                    await _scannerController.toggleTorch();
                                if (mounted) setState(() => _torchOn = next);
                              },
                              icon: Icon(
                                _torchOn
                                    ? Icons.flash_on_rounded
                                    : Icons.flash_off_rounded,
                                color: _torchOn ? Colors.amber : Colors.white,
                                size: 20,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Switch camera',
                              onPressed: () =>
                                  _scannerController.switchCamera(),
                              icon: const Icon(
                                Icons.cameraswitch_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // 2. Manual / USB barcode gun input bar
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _barcodeInputController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (v) => _handleBarcode(v),
                        decoration: InputDecoration(
                          hintText: 'Scan USB barcode or type product name',
                          isDense: true,
                          prefixIcon: Icon(
                            Icons.qr_code_2_rounded,
                            size: 20,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 44,
                      child: FilledButton(
                        onPressed: () =>
                            _handleBarcode(_barcodeInputController.text),
                        style: FilledButton.styleFrom(
                          backgroundColor: p.primary,
                          foregroundColor: p.activePillTextColor,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Add',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Quick-add product strip
              if (products.isNotEmpty)
                SizedBox(
                  height: 62,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                    itemCount: products.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final product = products[index];
                      final qtyInCart = _cart
                          .where((c) => c.product.id == product.id)
                          .fold<int>(0, (s, c) => s + c.quantity);
                      return _QuickAddProductChip(
                        product: product,
                        qtyInCart: qtyInCart,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _addProductToCart(product, showBanner: false);
                        },
                      );
                    },
                  ),
                ),

              // 4. Multi-item cart list
              Expanded(
                child: _cart.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 62,
                                height: 62,
                                decoration: BoxDecoration(
                                  color: p.accentSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.shopping_cart_outlined,
                                  size: 30,
                                  color: accentText,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Cart is empty',
                                style: PosTypography.title(context, size: 16),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Scan product barcodes above or tap any quick product to add multiple items.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.8,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
                        itemCount: _cart.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 9),
                        itemBuilder: (context, index) {
                          final item = _cart[index];
                          return _CartItemCard(
                            item: item,
                            onIncrement: () => _updateCartQty(item.product.id, 1),
                            onDecrement: () => _updateCartQty(item.product.id, -1),
                            onRemove: () => _removeFromCart(item.product.id),
                          );
                        },
                      ),
              ),

              // 5. Sticky Checkout bar
              Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  12 + MediaQuery.of(context).padding.bottom,
                ),
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.border)),
                  boxShadow: p.cardShadow,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _cart.isEmpty
                                ? '0 items'
                                : '${_cart.length} item${_cart.length == 1 ? '' : 's'} · $_totalUnits pcs',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            CurrencyFormatter.inr(_billTotal, decimals: 2),
                            style: PosTypography.number(
                              context,
                              size: 21,
                              color: accentText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _cart.isEmpty ? null : _openCheckoutSheet,
                      icon: const Icon(Icons.payment_rounded, size: 19),
                      label: const Text(
                        'Checkout',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: p.activePillTextColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickAddProductChip extends StatelessWidget {
  const _QuickAddProductChip({
    required this.product,
    required this.qtyInCart,
    required this.onTap,
  });

  final ProductItem product;
  final int qtyInCart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;
    final active = qtyInCart > 0;

    return Material(
      color: active ? p.accentSoft : p.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? p.primary : p.border,
              width: active ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: _ProductThumb(product: product),
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    CurrencyFormatter.inr(product.price),
                    style: TextStyle(
                      fontSize: 11.4,
                      fontWeight: FontWeight.w700,
                      color: accentText,
                      fontFeatures: PosTypography.tabular,
                    ),
                  ),
                ],
              ),
              if (active) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: p.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '×$qtyInCart',
                    style: TextStyle(
                      fontSize: 10.6,
                      fontWeight: FontWeight.w800,
                      color: p.activePillTextColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.item,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
  });

  final CartItem item;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: SizedBox(
              width: 50,
              height: 50,
              child: _ProductThumb(product: item.product),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.8,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${CurrencyFormatter.inr(item.product.price)} / ${item.product.unitLabel}',
                  style: TextStyle(
                    fontSize: 12,
                    color: p.textSecondary,
                    fontFeatures: PosTypography.tabular,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _QtyStepButton(icon: Icons.remove_rounded, onTap: onDecrement),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${item.quantity}',
                        textAlign: TextAlign.center,
                        style: PosTypography.number(context, size: 14.5),
                      ),
                    ),
                    _QtyStepButton(icon: Icons.add_rounded, onTap: onIncrement),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              InkWell(
                onTap: onRemove,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: p.textTertiary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                CurrencyFormatter.inr(item.lineTotal, decimals: 2),
                style: PosTypography.number(
                  context,
                  size: 14.5,
                  color: accentText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QtyStepButton extends StatelessWidget {
  const _QtyStepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return Material(
      color: p.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.border),
          ),
          child: Icon(icon, size: 16, color: p.textPrimary),
        ),
      ),
    );
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.product});

  final ProductItem product;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return ProductImage(
      imageBytes: product.imageBytes,
      imageUrl: product.imageUrl,
      placeholder: _placeholder(p),
    );
  }

  Widget _placeholder(PosThemePalette p) {
    final bg = p.isDark
        ? product.iconColor.withValues(alpha: 0.18)
        : product.badgeColor;
    return ColoredBox(
      color: bg,
      child: Center(
        child: Icon(product.icon, size: 20, color: product.iconColor),
      ),
    );
  }
}

class _CheckoutPaymentSheet extends StatefulWidget {
  const _CheckoutPaymentSheet({
    required this.controller,
    required this.cart,
    required this.totalAmount,
  });

  final PosController controller;
  final List<CartItem> cart;
  final double totalAmount;

  @override
  State<_CheckoutPaymentSheet> createState() => _CheckoutPaymentSheetState();
}

class _CheckoutPaymentSheetState extends State<_CheckoutPaymentSheet> {
  PaymentMethod _method = PaymentMethod.upi;
  PaymentMethod _khataPaidMode = PaymentMethod.cash;
  String? _selectedKhataId;
  bool _addingNewKhataCustomer = false;
  bool _whatsappAutoFilled = false;
  final TextEditingController _cashReceivedController = TextEditingController();
  final TextEditingController _khataPaidNowController =
      TextEditingController(text: '0');
  final TextEditingController _whatsappController = TextEditingController();
  final TextEditingController _newCustomerNameController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.controller.khataAccounts.isNotEmpty) {
      _selectedKhataId = widget.controller.khataAccounts.first.id;
    } else {
      _addingNewKhataCustomer = true;
    }
    _cashReceivedController.text = widget.totalAmount.toStringAsFixed(0);
  }

  @override
  void dispose() {
    _cashReceivedController.dispose();
    _khataPaidNowController.dispose();
    _whatsappController.dispose();
    _newCustomerNameController.dispose();
    super.dispose();
  }

  KhataAccount? _findSelectedKhata() {
    if (_selectedKhataId == null) return null;
    for (final acc in widget.controller.khataAccounts) {
      if (acc.id == _selectedKhataId) return acc;
    }
    return null;
  }

  void _syncWhatsappForSelectedKhata({bool clearIfEmpty = true}) {
    final acc = _findSelectedKhata();
    final savedPhone = acc?.phone.trim() ?? '';
    if (savedPhone.isNotEmpty) {
      _whatsappController.text = savedPhone;
      _whatsappAutoFilled = true;
    } else if (clearIfEmpty && _whatsappAutoFilled) {
      _whatsappController.clear();
      _whatsappAutoFilled = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final cashReceived = double.tryParse(_cashReceivedController.text.trim()) ?? 0;
    final change = (cashReceived - widget.totalAmount).clamp(0.0, double.infinity);

    return SafeArea(
      child: SingleChildScrollView(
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
            Text(
              'Checkout & Payment',
              style: PosTypography.title(context, size: 18),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.cart.length} item${widget.cart.length == 1 ? '' : 's'} ready to bill',
              style: TextStyle(fontSize: 12.8, color: p.textSecondary),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: p.accentSoft.withValues(alpha: p.isDark ? 0.9 : 0.7),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total Payable',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.isDark ? p.textPrimary : p.primaryDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        CurrencyFormatter.inr(widget.totalAmount, decimals: 2),
                        style: PosTypography.number(
                          context,
                          size: 22,
                          color: p.isDark ? p.primaryBright : p.primaryDeep,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Select Payment Method',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: PaymentMethod.values.map((method) {
                final selected = _method == method;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: method == PaymentMethod.khata ? 0 : 8,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() {
                        _method = method;
                        if (method == PaymentMethod.khata) {
                          if (!_addingNewKhataCustomer) {
                            _syncWhatsappForSelectedKhata();
                          }
                        } else if (_whatsappAutoFilled) {
                          _whatsappController.clear();
                          _whatsappAutoFilled = false;
                        }
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: selected ? p.primary : p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? p.primary : p.border,
                          ),
                        ),
                        child: Text(
                          method.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: selected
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
            const SizedBox(height: 14),
            if (_method == PaymentMethod.upi)
              UpiQrCard(
                upiId: widget.controller.upiId,
                payeeName: widget.controller.storeName,
                amount: widget.totalAmount,
                note: 'Bill ${widget.controller.monthlyBills + 1}',
              )
            else if (_method == PaymentMethod.cash)
              Column(
                children: [
                  TextField(
                    controller: _cashReceivedController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Cash Received (₹)',
                      prefixIcon: Icon(Icons.currency_rupee_rounded, size: 19),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Change to Return',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        CurrencyFormatter.inr(change, decimals: 2),
                        style: PosTypography.number(
                          context,
                          size: 16,
                          color: accentText,
                        ),
                      ),
                    ],
                  ),
                ],
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _addingNewKhataCustomer
                          ? 'New Khata Customer'
                          : 'Select Khata Customer',
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  if (widget.controller.khataAccounts.isNotEmpty)
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: () => setState(() {
                        _addingNewKhataCustomer = !_addingNewKhataCustomer;
                        if (_addingNewKhataCustomer) {
                          if (_whatsappAutoFilled) {
                            _whatsappController.clear();
                            _whatsappAutoFilled = false;
                          }
                        } else {
                          _syncWhatsappForSelectedKhata();
                        }
                      }),
                      icon: Icon(
                        _addingNewKhataCustomer
                            ? Icons.people_outline_rounded
                            : Icons.person_add_alt_1_rounded,
                        size: 16,
                      ),
                      label: Text(
                        _addingNewKhataCustomer ? 'Existing' : 'New Customer',
                        style: const TextStyle(
                          fontSize: 12.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (_addingNewKhataCustomer ||
                  widget.controller.khataAccounts.isEmpty) ...[
                TextField(
                  controller: _newCustomerNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'New Customer Name *',
                    hintText: 'Enter customer name',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Enter their WhatsApp/phone number below — account will be saved automatically.',
                  style: TextStyle(fontSize: 11.4, color: p.textTertiary),
                ),
              ] else
                DropdownButtonFormField<String>(
                  value: _findSelectedKhata()?.id ??
                      widget.controller.khataAccounts.first.id,
                  isExpanded: true,
                  dropdownColor: p.surface,
                  decoration:
                      const InputDecoration(labelText: 'Customer Account'),
                  items: widget.controller.khataAccounts.map((acc) {
                    return DropdownMenuItem<String>(
                      value: acc.id,
                      child: Text(
                        '${acc.name} (Due ${CurrencyFormatter.inr(acc.dueAmount)})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: p.textPrimary),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() {
                    _selectedKhataId = value;
                    _syncWhatsappForSelectedKhata();
                  }),
                ),
              const SizedBox(height: 12),
              Text(
                'Half / Partial Payment Now (optional)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Full Due'),
                    selected:
                        (double.tryParse(_khataPaidNowController.text) ?? 0) ==
                            0,
                    showCheckmark: false,
                    onSelected: (_) => setState(
                      () => _khataPaidNowController.text = '0',
                    ),
                  ),
                  ChoiceChip(
                    label: Text(
                      'Half (${CurrencyFormatter.inr(widget.totalAmount / 2)})',
                    ),
                    selected: false,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _khataPaidNowController.text =
                          (widget.totalAmount / 2).toStringAsFixed(0);
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _khataPaidNowController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Paid Now (₹)',
                        prefixIcon: Icon(Icons.currency_rupee_rounded, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<PaymentMethod>(
                      value: _khataPaidMode,
                      dropdownColor: p.surface,
                      decoration: const InputDecoration(labelText: 'Mode'),
                      items: const [PaymentMethod.cash, PaymentMethod.upi]
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(m.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _khataPaidMode = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final paidNow = (double.tryParse(
                            _khataPaidNowController.text.trim(),
                          ) ??
                          0)
                      .clamp(0.0, widget.totalAmount);
                  final remainingDue =
                      (widget.totalAmount - paidNow).clamp(0.0, widget.totalAmount);
                  return Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: p.amberSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                paidNow > 0
                                    ? 'Paid (${_khataPaidMode.label}): ${CurrencyFormatter.inr(paidNow)}'
                                    : 'No upfront payment',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              'Due: ${CurrencyFormatter.inr(remainingDue, decimals: 2)}',
                              style: PosTypography.number(
                                context,
                                size: 13.5,
                                color: p.amberIcon,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (paidNow > 0 && _khataPaidMode == PaymentMethod.upi) ...[
                        const SizedBox(height: 10),
                        UpiQrCard(
                          upiId: widget.controller.upiId,
                          payeeName: widget.controller.storeName,
                          amount: paidNow,
                          note: 'Khata Partial Payment',
                          compact: true,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _whatsappController,
              keyboardType: TextInputType.phone,
              onChanged: (_) {
                if (_whatsappAutoFilled) {
                  setState(() => _whatsappAutoFilled = false);
                }
              },
              decoration: InputDecoration(
                labelText: _method == PaymentMethod.khata &&
                        _addingNewKhataCustomer
                    ? 'Customer WhatsApp / Phone Number'
                    : 'Customer WhatsApp Number (optional)',
                hintText: _method == PaymentMethod.khata &&
                        _addingNewKhataCustomer
                    ? 'Add number to save & share bill'
                    : 'Add 10-digit number to share bill',
                prefixIcon: const Icon(Icons.chat_outlined, size: 19),
                helperText: _method == PaymentMethod.khata &&
                        !_addingNewKhataCustomer &&
                        _whatsappAutoFilled
                    ? 'Auto-filled from Khata (editable)'
                    : null,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  final rawPhone = _whatsappController.text.trim();
                  String? effectiveKhataId = _selectedKhataId;
                  if (_method == PaymentMethod.khata) {
                    if (_addingNewKhataCustomer ||
                        widget.controller.khataAccounts.isEmpty) {
                      final newName = _newCustomerNameController.text.trim();
                      if (newName.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please enter new customer name.'),
                          ),
                        );
                        return;
                      }
                      final created = widget.controller.addKhataCustomer(
                        name: newName,
                        phone: rawPhone,
                      );
                      effectiveKhataId = created.id;
                    } else if (rawPhone.isNotEmpty) {
                      final existing = _findSelectedKhata();
                      if (existing != null && existing.phone.trim().isEmpty) {
                        widget.controller.updateKhataCustomer(
                          accountId: existing.id,
                          name: existing.name,
                          phone: rawPhone,
                        );
                      }
                    }
                  }
                  final khataPaid = _method == PaymentMethod.khata
                      ? (double.tryParse(_khataPaidNowController.text.trim()) ??
                              0)
                          .clamp(0.0, widget.totalAmount)
                      : null;
                  Navigator.pop(context, (
                    method: _method,
                    customerId: effectiveKhataId,
                    total: widget.totalAmount,
                    cashReceived:
                        _method == PaymentMethod.cash ? cashReceived : null,
                    customerWhatsapp: rawPhone.isEmpty ? null : rawPhone,
                    khataPaidNow: khataPaid,
                    khataPaidNowMethod:
                        _method == PaymentMethod.khata && (khataPaid ?? 0) > 0
                            ? _khataPaidMode
                            : null,
                  ));
                },
                icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                label: const Text(
                  'Pay & Complete Bill',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.activePillTextColor,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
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
