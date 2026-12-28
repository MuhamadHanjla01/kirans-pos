import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

import 'smart_barcode_view.dart';

@JS('KiranBarcodeScanner')
external _KiranBarcodeScannerInterop? get _jsScanner;

extension type _KiranBarcodeScannerInterop(JSObject _) implements JSObject {
  external JSPromise<JSAny?> start(
    JSString id,
    web.HTMLVideoElement videoEl,
    JSString facingMode,
    JSFunction onDetect,
    JSFunction onError,
    JSFunction onStatus,
  );
  external void stop(JSString id);
  external void setPaused(JSString id, JSBoolean paused);
  external JSPromise<JSBoolean> toggleTorch(JSString id);
  external JSPromise<JSAny?> setZoom(JSString id, JSNumber zoomLevel);
  external JSPromise<JSString?> snapAndRead(JSString id);
  external JSPromise<JSAny?> switchCamera(JSString id);
  external JSPromise<JSAny?> refocus(JSString id);
}

int _nextViewSeq = 1;

Widget buildPlatformBarcodeView({
  required ValueChanged<String> onBarcodeDetected,
  ValueChanged<String>? onStatusChanged,
  SmartBarcodeController? controller,
  Widget Function(BuildContext context, String message)? errorBuilder,
}) {
  return _WebSmartBarcodeView(
    onBarcodeDetected: onBarcodeDetected,
    onStatusChanged: onStatusChanged,
    controller: controller,
    errorBuilder: errorBuilder,
  );
}

class _WebSmartBarcodeView extends StatefulWidget {
  const _WebSmartBarcodeView({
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
  State<_WebSmartBarcodeView> createState() => _WebSmartBarcodeViewState();
}

class _WebSmartBarcodeViewState extends State<_WebSmartBarcodeView> {
  late final String _sessionId;
  late final String _viewType;
  late final web.HTMLVideoElement _videoEl;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final seq = _nextViewSeq++;
    _sessionId = 'kiran_bc_$seq';
    _viewType = 'kiran-barcode-video-$seq';

    _videoEl = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.backgroundColor = '#000'
      ..addEventListener(
        'click',
        ((web.Event _) {
          _jsScanner?.refocus(_sessionId.toJS);
        }).toJS,
      );

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _videoEl,
    );

    widget.controller?.bind(
      onStop: () => _jsScanner?.setPaused(_sessionId.toJS, true.toJS),
      onStart: () => _jsScanner?.setPaused(_sessionId.toJS, false.toJS),
      onSwitchCamera: () {
        _jsScanner?.switchCamera(_sessionId.toJS);
      },
      onToggleTorch: () async {
        final scanner = _jsScanner;
        if (scanner == null) return false;
        final res = await scanner.toggleTorch(_sessionId.toJS).toDart;
        return res.toDart;
      },
      onSetZoom: (zoom) {
        _jsScanner?.setZoom(_sessionId.toJS, zoom.toJS);
      },
      onSnapAndRead: () async {
        final scanner = _jsScanner;
        if (scanner == null) return null;
        final res = await scanner.snapAndRead(_sessionId.toJS).toDart;
        return res?.toDart;
      },
      onRefocus: () {
        _jsScanner?.refocus(_sessionId.toJS);
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _startScanner());
  }

  void _startScanner() {
    final scanner = _jsScanner;
    if (scanner == null) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Scanner script failed to load. Please refresh page.';
        });
      }
      return;
    }

    scanner.start(
      _sessionId.toJS,
      _videoEl,
      'environment'.toJS,
      ((JSString rawCode) {
        if (!mounted) return;
        widget.onBarcodeDetected(rawCode.toDart);
      }).toJS,
      ((JSString message) {
        if (!mounted) return;
        setState(() => _errorMessage = message.toDart);
      }).toJS,
      ((JSString status) {
        if (!mounted) return;
        widget.onStatusChanged?.call(status.toDart);
      }).toJS,
    );
  }

  @override
  void dispose() {
    widget.controller?.unbind();
    _jsScanner?.stop(_sessionId.toJS);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_errorMessage != null) {
      return widget.errorBuilder?.call(context, _errorMessage!) ??
          Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          );
    }

    return HtmlElementView(viewType: _viewType);
  }
}
