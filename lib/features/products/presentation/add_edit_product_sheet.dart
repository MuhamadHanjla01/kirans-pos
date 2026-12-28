import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/models/pos_models.dart';
import '../../../core/services/barcode_lookup_service.dart';
import '../../../core/state/pos_controller.dart';
import '../../../core/theme/pos_theme.dart';
import '../../../core/widgets/product_image.dart';
import 'barcode_scanner_sheet.dart';

Future<void> showAddEditProductSheet(
  BuildContext context, {
  required PosController controller,
  ProductItem? existingProduct,
  String? initialBarcode,
  BarcodeLookupService? lookupService,
}) {
  final p = context.posTheme;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (context) => _AddEditProductSheetBody(
      controller: controller,
      existingProduct: existingProduct,
      initialBarcode: initialBarcode,
      lookupService: lookupService ?? BarcodeLookupService.instance,
    ),
  );
}

class _AddEditProductSheetBody extends StatefulWidget {
  const _AddEditProductSheetBody({
    required this.controller,
    required this.lookupService,
    this.existingProduct,
    this.initialBarcode,
  });

  final PosController controller;
  final BarcodeLookupService lookupService;
  final ProductItem? existingProduct;
  final String? initialBarcode;

  @override
  State<_AddEditProductSheetBody> createState() =>
      _AddEditProductSheetBodyState();
}

class _AddEditProductSheetBodyState extends State<_AddEditProductSheetBody> {
  final ImagePicker _picker = ImagePicker();
  late final TextEditingController _barcodeController;
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;
  final FocusNode _priceFocusNode = FocusNode();

  late ProductCategory _category;
  String? _imageUrl;
  List<String> _fallbackImageUrls = const [];
  Uint8List? _imageBytes;
  bool _clearImage = false;
  bool _isLookingUp = false;
  bool _barcodeMatched = false;
  bool _barcodeMatchedWithImage = false;
  bool _barcodeNotFound = false;
  String? _errorText;

  bool get _isEditing => widget.existingProduct != null;
  bool get _hasAnyImage =>
      (!_clearImage && _imageBytes != null && _imageBytes!.isNotEmpty) ||
      (!_clearImage && _imageUrl != null && _imageUrl!.trim().isNotEmpty);

  @override
  void initState() {
    super.initState();
    final existing = widget.existingProduct;
    _barcodeController = TextEditingController(
      text: existing?.barcode ?? widget.initialBarcode ?? '',
    );
    _nameController = TextEditingController(text: existing?.name ?? '');
    _priceController = TextEditingController(
      text: existing == null ? '' : _formatInitialPrice(existing.price),
    );
    _stockController = TextEditingController(
      text: existing == null ? '20' : existing.stock.toString(),
    );
    _category = existing?.category ?? ProductCategory.staples;
    _imageUrl = existing?.imageUrl;
    _imageBytes = existing?.imageBytes;

    if (!_isEditing &&
        widget.initialBarcode != null &&
        widget.initialBarcode!.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _lookupBarcode(widget.initialBarcode!);
      });
    }
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _nameController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _priceFocusNode.dispose();
    super.dispose();
  }

  String _formatInitialPrice(double price) {
    return price == price.roundToDouble()
        ? price.toInt().toString()
        : price.toStringAsFixed(2);
  }

  Future<void> _openScanner() async {
    final scannedCode = await showBarcodeScannerSheet(context);
    if (!mounted || scannedCode == null || scannedCode.trim().isEmpty) return;
    _barcodeController.text = scannedCode.trim();
    await _lookupBarcode(scannedCode);
  }

  Future<void> _lookupBarcode(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    setState(() {
      _isLookingUp = true;
      _barcodeMatched = false;
      _barcodeMatchedWithImage = false;
      _barcodeNotFound = false;
      _errorText = null;
    });

    final result = await widget.lookupService.lookup(code);
    if (!mounted) return;

    if (result != null) {
      final hasImage = result.imageUrl != null && result.imageUrl!.isNotEmpty;
      setState(() {
        _isLookingUp = false;
        _barcodeMatched = true;
        _barcodeMatchedWithImage = hasImage;
        _barcodeNotFound = false;
        _nameController.text = result.name;
        _category = result.category;
        if (hasImage) {
          _imageUrl = result.imageUrl;
          _fallbackImageUrls = result.fallbackImageUrls;
          _imageBytes = null;
          _clearImage = false;
        } else {
          _fallbackImageUrls = const [];
        }
      });
      // Jump straight to price so the user only sets their price!
      _priceFocusNode.requestFocus();
    } else {
      setState(() {
        _isLookingUp = false;
        _barcodeMatched = false;
        _barcodeMatchedWithImage = false;
        _barcodeNotFound = true;
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 72,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _imageUrl = null;
        _clearImage = false;
        _errorText = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open camera/photo picker on this device.'),
        ),
      );
    }
  }

  void _saveProduct() {
    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim());
    final stock = int.tryParse(_stockController.text.trim()) ?? 0;
    final barcode = _barcodeController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorText = 'Please enter a product name or scan a barcode.');
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _errorText = 'Please enter a valid selling price.');
      _priceFocusNode.requestFocus();
      return;
    }

    if (_isEditing) {
      widget.controller.updateProduct(
        productId: widget.existingProduct!.id,
        name: name,
        category: _category,
        price: price,
        stock: stock.clamp(0, 99999),
        barcode: barcode.isEmpty ? null : barcode,
        imageUrl: _clearImage ? null : _imageUrl,
        imageBytes: _clearImage ? null : _imageBytes,
        clearImage: _clearImage,
      );
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated $name')),
      );
    } else {
      widget.controller.addProduct(
        name: name,
        category: _category,
        price: price,
        stock: stock.clamp(0, 99999),
        unitLabel: 'pc',
        barcode: barcode.isEmpty ? null : barcode,
        imageUrl: _clearImage ? null : _imageUrl,
        imageBytes: _clearImage ? null : _imageBytes,
      );
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added $name to products')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final accentText = p.isDark ? p.primaryBright : p.primary;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
            const SizedBox(height: 14),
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
                    _isEditing ? Icons.edit_outlined : Icons.qr_code_scanner_rounded,
                    color: accentText,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    _isEditing ? 'Edit Product' : 'Add Product',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PosTypography.title(context, size: 17.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. Barcode input + Scan + Lookup
            Text(
              'Barcode (optional — auto-fills name & image)',
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _barcodeController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _lookupBarcode,
                    decoration: InputDecoration(
                      hintText: 'Scan or enter barcode',
                      prefixIcon: Icon(
                        Icons.qr_code_2_rounded,
                        size: 20,
                        color: p.textSecondary,
                      ),
                      suffixIcon: _isLookingUp
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(
                              tooltip: 'Lookup barcode',
                              onPressed: () =>
                                  _lookupBarcode(_barcodeController.text),
                              icon: Icon(Icons.search_rounded, color: accentText),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _openScanner,
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                    label: const Text(
                      'Scan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.primary,
                      foregroundColor: p.activePillTextColor,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (_barcodeMatched) ...[
              const SizedBox(height: 10),
              _StatusBanner(
                icon: _barcodeMatchedWithImage
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                color: _barcodeMatchedWithImage ? p.accentSoftText : p.amberIcon,
                bgColor: _barcodeMatchedWithImage ? p.accentSoft : p.amberSoft,
                text: _barcodeMatchedWithImage
                    ? 'Product & image found — just set your selling price.'
                    : 'Product found (no photo online) — tap Capture Photo.',
              ),
            ] else if (_barcodeNotFound) ...[
              const SizedBox(height: 10),
              _StatusBanner(
                icon: Icons.info_outline_rounded,
                color: p.amberIcon,
                bgColor: p.amberSoft,
                text: 'Barcode not found — enter product name & capture a photo.',
              ),
            ],

            const SizedBox(height: 14),

            // 2. Product Image Preview + Camera Capture when no barcode image
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 82,
                      height: 82,
                      color: p.surface,
                      child: _buildPreviewImage(p),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _hasAnyImage
                              ? (_imageBytes != null
                                  ? 'Captured photo ready'
                                  : 'Barcode image loaded')
                              : 'No product photo yet',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _hasAnyImage
                              ? 'Retake or remove anytime.'
                              : 'Capture a photo or upload from gallery.',
                          style: TextStyle(
                            fontSize: 11.8,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _SmallActionButton(
                              icon: Icons.camera_alt_outlined,
                              label: _hasAnyImage ? 'Retake' : 'Capture Photo',
                              onTap: () => _pickPhoto(ImageSource.camera),
                              isPrimary: !_hasAnyImage,
                            ),
                            _SmallActionButton(
                              icon: Icons.photo_library_outlined,
                              label: 'Gallery',
                              onTap: () => _pickPhoto(ImageSource.gallery),
                            ),
                            if (_hasAnyImage)
                              _SmallActionButton(
                                icon: Icons.delete_outline_rounded,
                                label: 'Clear',
                                onTap: () => setState(() {
                                  _imageBytes = null;
                                  _imageUrl = null;
                                  _clearImage = true;
                                }),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 3. Selling Price (primary input when barcode resolves!)
            TextField(
              controller: _priceController,
              focusNode: _priceFocusNode,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Selling Price (₹) *',
                hintText: 'Set your price',
                prefixIcon: Icon(
                  Icons.currency_rupee_rounded,
                  size: 19,
                  color: accentText,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // 4. Product Name
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Product Name *',
                hintText: 'e.g. Aashirvaad Atta 5kg',
              ),
            ),
            const SizedBox(height: 10),

            // 5. Category + Stock
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<ProductCategory>(
                    value: _category,
                    dropdownColor: p.surface,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: ProductCategory.values
                        .where((c) => c != ProductCategory.all)
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(c.label),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _category = value);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _stockController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Stock qty',
                    ),
                  ),
                ),
              ],
            ),

            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: const TextStyle(
                  fontSize: 12.4,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDC2626),
                ),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saveProduct,
                icon: Icon(
                  _isEditing ? Icons.check_rounded : Icons.add_rounded,
                  size: 19,
                ),
                label: Text(
                  _isEditing ? 'Save Changes' : 'Add Product',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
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

  Widget _buildPreviewImage(PosThemePalette p) {
    return ProductImage(
      imageBytes: _clearImage ? null : _imageBytes,
      imageUrl: _clearImage ? null : _imageUrl,
      fallbackUrls: _clearImage ? const [] : _fallbackImageUrls,
      placeholder: Center(
        child: Icon(
          Icons.add_a_photo_outlined,
          color: p.textTertiary,
          size: 28,
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color bgColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.2,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5.5),
        decoration: BoxDecoration(
          color: isPrimary ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isPrimary ? p.primary : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isPrimary ? p.activePillTextColor : p.textPrimary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.4,
                fontWeight: FontWeight.w700,
                color: isPrimary ? p.activePillTextColor : p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
