import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/pos_theme.dart';

/// Displays a product image from in-memory captured bytes or a network URL
/// with automatic retry through [fallbackUrls] and clean loading/error states.
class ProductImage extends StatefulWidget {
  const ProductImage({
    super.key,
    this.imageBytes,
    this.imageUrl,
    this.fallbackUrls = const [],
    this.fit = BoxFit.cover,
    required this.placeholder,
  });

  final Uint8List? imageBytes;
  final String? imageUrl;
  final List<String> fallbackUrls;
  final BoxFit fit;
  final Widget placeholder;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  int _urlIndex = 0;

  List<String> get _candidateUrls => [
        if (widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty)
          widget.imageUrl!.trim(),
        ...widget.fallbackUrls.where((u) => u.trim().isNotEmpty),
      ];

  @override
  void didUpdateWidget(covariant ProductImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.imageBytes != widget.imageBytes) {
      _urlIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.posTheme;

    if (widget.imageBytes != null && widget.imageBytes!.isNotEmpty) {
      return Image.memory(
        widget.imageBytes!,
        fit: widget.fit,
        errorBuilder: (_, __, ___) => widget.placeholder,
      );
    }

    final urls = _candidateUrls;
    if (urls.isEmpty || _urlIndex >= urls.length) {
      return widget.placeholder;
    }

    final activeUrl = urls[_urlIndex];
    return Image.network(
      activeUrl,
      key: ValueKey(activeUrl),
      fit: widget.fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return ColoredBox(
          color: p.surfaceSubtle,
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
      errorBuilder: (_, __, ___) {
        if (_urlIndex + 1 < urls.length) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _urlIndex++);
          });
          return ColoredBox(
            color: p.surfaceSubtle,
            child: const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return widget.placeholder;
      },
    );
  }
}
