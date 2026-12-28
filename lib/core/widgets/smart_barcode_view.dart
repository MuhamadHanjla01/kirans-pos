import 'package:flutter/material.dart';

import 'smart_barcode_view_native.dart'
    if (dart.library.js_interop) 'smart_barcode_view_web.dart';

/// Controls a [SmartBarcodeView] across Web (Native BarcodeDetector + ZBar WASM
/// + Fixed ZXing + Printed-Digits OCR) and Android/iOS (ML Kit mobile_scanner).
class SmartBarcodeController {
  VoidCallback? _onStop;
  VoidCallback? _onStart;
  VoidCallback? _onSwitchCamera;
  Future<bool> Function()? _onToggleTorch;
  ValueChanged<double>? _onSetZoom;
  Future<String?> Function()? _onSnapAndRead;
  VoidCallback? _onRefocus;

  void bind({
    required VoidCallback onStop,
    required VoidCallback onStart,
    required VoidCallback onSwitchCamera,
    required Future<bool> Function() onToggleTorch,
    required ValueChanged<double> onSetZoom,
    required Future<String?> Function() onSnapAndRead,
    required VoidCallback onRefocus,
  }) {
    _onStop = onStop;
    _onStart = onStart;
    _onSwitchCamera = onSwitchCamera;
    _onToggleTorch = onToggleTorch;
    _onSetZoom = onSetZoom;
    _onSnapAndRead = onSnapAndRead;
    _onRefocus = onRefocus;
  }

  void unbind() {
    _onStop = null;
    _onStart = null;
    _onSwitchCamera = null;
    _onToggleTorch = null;
    _onSetZoom = null;
    _onSnapAndRead = null;
    _onRefocus = null;
  }

  void stop() => _onStop?.call();
  void start() => _onStart?.call();
  void switchCamera() => _onSwitchCamera?.call();
  Future<bool> toggleTorch() async => (await _onToggleTorch?.call()) ?? false;
  void setZoom(double zoom) => _onSetZoom?.call(zoom);
  Future<String?> snapAndRead() async => await _onSnapAndRead?.call();
  void refocus() => _onRefocus?.call();
}

class SmartBarcodeView extends StatelessWidget {
  const SmartBarcodeView({
    super.key,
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
  Widget build(BuildContext context) {
    return buildPlatformBarcodeView(
      onBarcodeDetected: onBarcodeDetected,
      onStatusChanged: onStatusChanged,
      controller: controller,
      errorBuilder: errorBuilder,
    );
  }
}
