import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'smart_barcode_view.dart';

Widget buildPlatformBarcodeView({
  required ValueChanged<String> onBarcodeDetected,
  ValueChanged<String>? onStatusChanged,
  SmartBarcodeController? controller,
  Widget Function(BuildContext context, String message)? errorBuilder,
}) {
  return _NativeSmartBarcodeView(
    onBarcodeDetected: onBarcodeDetected,
    onStatusChanged: onStatusChanged,
    controller: controller,
    errorBuilder: errorBuilder,
  );
}

class _NativeSmartBarcodeView extends StatefulWidget {
  const _NativeSmartBarcodeView({
    required this.onBarcodeDetected,
    this.onStatusChanged,
    this.controller,
    this.errorBuilder,
  });

  final ValueChanged<String> onBarcodeDetected;
  final ValueChanged<String>? onStatusChanged;
  final SmartBarcodeController? controller;
  final Widget Function(BuildContext context, String message)? errorBuilder;

  @override
  State<_NativeSmartBarcodeView> createState() =>
      _NativeSmartBarcodeViewState();
}

class _NativeSmartBarcodeViewState extends State<_NativeSmartBarcodeView> {
  final MobileScannerController _scannerController = MobileScannerController(
    autoStart: true,
    facing: CameraFacing.back,
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 100,
    cameraResolution: const Size(1280, 720),
    returnImage: false,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.itf,
    ],
  );

  bool _torchOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onStatusChanged?.call('Fast Scan Ready');
    });
    widget.controller?.bind(
      onStop: () => _scannerController.stop(),
      onStart: () => _scannerController.start(),
      onSwitchCamera: () => _scannerController.switchCamera(),
      onToggleTorch: () async {
        await _scannerController.toggleTorch();
        _torchOn = !_torchOn;
        return _torchOn;
      },
      onSetZoom: (zoom) {
        final normalized = ((zoom - 1.0) / 2.0).clamp(0.0, 1.0);
        _scannerController.setZoomScale(normalized);
      },
      onSnapAndRead: () async => null,
      onRefocus: () {},
    );
  }

  @override
  void dispose() {
    widget.controller?.unbind();
    _scannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      controller: _scannerController,
      onDetect: (capture) {
        for (final barcode in capture.barcodes) {
          final value = barcode.rawValue;
          if (value != null && value.trim().isNotEmpty) {
            HapticFeedback.mediumImpact();
            widget.onBarcodeDetected(value.trim());
            return;
          }
        }
      },
      errorBuilder: (context, error, _) {
        final msg = error.errorDetails?.message ??
            'Camera unavailable or permission denied.';
        return widget.errorBuilder?.call(context, msg) ??
            Center(
              child: Text(
                msg,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            );
      },
    );
  }
}
