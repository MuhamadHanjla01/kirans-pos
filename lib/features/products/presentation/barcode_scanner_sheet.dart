import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/pos_theme.dart';
import '../../../core/widgets/smart_barcode_view.dart';

/// Opens a turbo multi-engine barcode & printed-digits scanner modal.
Future<String?> showBarcodeScannerSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.black,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => const _BarcodeScannerSheetBody(),
  );
}

class _BarcodeScannerSheetBody extends StatefulWidget {
  const _BarcodeScannerSheetBody();

  @override
  State<_BarcodeScannerSheetBody> createState() =>
      _BarcodeScannerSheetBodyState();
}

class _BarcodeScannerSheetBodyState extends State<_BarcodeScannerSheetBody> {
  final SmartBarcodeController _scannerController = SmartBarcodeController();
  final TextEditingController _manualController = TextEditingController();
  bool _hasReturned = false;
  bool _torchOn = false;
  bool _isSnapReading = false;
  double _zoom = 1.0;
  String _statusText = 'Starting turbo scanner...';

  @override
  void dispose() {
    _manualController.dispose();
    super.dispose();
  }

  void _submitBarcode(String rawCode) {
    final code = rawCode.trim();
    if (_hasReturned || code.isEmpty) return;
    _hasReturned = true;
    HapticFeedback.mediumImpact();
    _scannerController.stop();
    if (mounted) {
      Navigator.of(context).pop(code);
    }
  }

  void _setZoom(double zoom) {
    setState(() => _zoom = zoom);
    _scannerController.setZoom(zoom);
  }

  Future<void> _snapAndRead() async {
    if (_isSnapReading) return;
    setState(() {
      _isSnapReading = true;
      _statusText = 'Reading bars & code digits...';
    });
    final found = await _scannerController.snapAndRead();
    if (!mounted) return;
    setState(() => _isSnapReading = false);
    if (found != null && found.isNotEmpty) {
      _submitBarcode(found);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.84,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Scan Barcode / Code',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Flashlight',
                  onPressed: () async {
                    final next = await _scannerController.toggleTorch();
                    if (mounted) setState(() => _torchOn = next);
                  },
                  icon: Icon(
                    _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                    color: _torchOn ? Colors.amber : Colors.white70,
                  ),
                ),
                IconButton(
                  tooltip: 'Switch camera',
                  onPressed: () => _scannerController.switchCamera(),
                  icon: const Icon(
                    Icons.cameraswitch_outlined,
                    color: Colors.white70,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SmartBarcodeView(
                  controller: _scannerController,
                  onBarcodeDetected: _submitBarcode,
                  onStatusChanged: (status) {
                    if (mounted) setState(() => _statusText = status);
                  },
                  errorBuilder: (context, message) {
                    return Container(
                      color: const Color(0xFF14191F),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.videocam_off_outlined,
                            color: Colors.white54,
                            size: 46,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            message,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Enter the product barcode manually below.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 12.8,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                // Top live status pill
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _statusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF86EFAC),
                          fontSize: 11.8,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                // Viewfinder covering both bars & printed digits underneath
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 280,
                      height: 152,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _hasReturned
                              ? const Color(0xFF22C55E)
                              : Colors.white.withValues(alpha: 0.92),
                          width: 2.5,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Spacer(flex: 2),
                          Container(
                            height: 2,
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            color: const Color(0xCC22C55E),
                          ),
                          const Spacer(flex: 1),
                          Text(
                            'Bars + digits below auto-capture',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 10.6,
                              fontWeight: FontWeight.w600,
                              shadows: const [
                                Shadow(color: Colors.black, blurRadius: 4),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
                // Bottom quick zoom + Snap & Read Code button
                Positioned(
                  bottom: 14,
                  left: 14,
                  right: 14,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Zoom pills
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final z in const [1.0, 1.5, 2.0])
                              GestureDetector(
                                onTap: () => _setZoom(z),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _zoom == z
                                        ? const Color(0xFF22C55E)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Text(
                                    '${z == z.roundToDouble() ? z.toInt() : z}×',
                                    style: TextStyle(
                                      color: _zoom == z
                                          ? Colors.black
                                          : Colors.white,
                                      fontSize: 11.4,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      // Manual Snap & Read Code (bars + OCR digits)
                      FilledButton.icon(
                        onPressed: _isSnapReading ? null : _snapAndRead,
                        icon: _isSnapReading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.document_scanner_outlined, size: 17),
                        label: const Text(
                          'Read Code',
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 9,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            color: p.surface,
            padding: EdgeInsets.fromLTRB(16, 12, 16, 14 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Or enter barcode manually',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        onSubmitted: _submitBarcode,
                        decoration: const InputDecoration(
                          hintText: 'e.g. 8901058852295',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => _submitBarcode(_manualController.text),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.primary,
                        foregroundColor: p.activePillTextColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Use',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
