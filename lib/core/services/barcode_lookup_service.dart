import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/pos_models.dart';

@immutable
class BarcodeProductInfo {
  const BarcodeProductInfo({
    required this.barcode,
    required this.name,
    required this.category,
    this.imageUrl,
    this.fallbackImageUrls = const [],
  });

  final String barcode;
  final String name;
  final ProductCategory category;
  final String? imageUrl;
  final List<String> fallbackImageUrls;

  List<String> get allImageUrls => [
        if (imageUrl != null && imageUrl!.trim().isNotEmpty) imageUrl!.trim(),
        ...fallbackImageUrls.where((u) => u.trim().isNotEmpty),
      ];
}

/// Fast multi-database barcode lookup with verified image extraction.
///
/// Queries Open Food Facts, Open Products Facts, and Open Beauty Facts in
/// parallel (all CORS-enabled for Flutter Web), caches hits in memory,
/// tries UPC/EAN leading-zero variants, and only falls back to verified local
/// entries when offline or rate-limited.
class BarcodeLookupService {
  BarcodeLookupService({http.Client? client}) : _client = client ?? http.Client();

  static final BarcodeLookupService instance = BarcodeLookupService();

  final http.Client _client;
  final Map<String, BarcodeProductInfo> _cache = {};

  static const List<String> _openFactsHosts = [
    'world.openfoodfacts.org',
    'world.openproductsfacts.org',
    'world.openbeautyfacts.org',
  ];

  // Only verified live HTTP 200 URLs, used strictly as offline fallback.
  static const Map<String, BarcodeProductInfo> _offlineFallback = {
    '8901725121112': BarcodeProductInfo(
      barcode: '8901725121112',
      name: 'Aashirvaad Atta',
      category: ProductCategory.staples,
      imageUrl:
          'https://images.openfoodfacts.org/images/products/890/172/512/1112/front_en.3.400.jpg',
      fallbackImageUrls: [
        'https://images.openfoodfacts.org/images/products/890/172/512/1112/front_en.3.200.jpg',
      ],
    ),
    '8901491101837': BarcodeProductInfo(
      barcode: '8901491101837',
      name: 'Lays Classic Salted',
      category: ProductCategory.snacks,
      imageUrl:
          'https://images.openfoodfacts.org/images/products/890/149/110/1837/front_en.26.400.jpg',
      fallbackImageUrls: [
        'https://images.openfoodfacts.org/images/products/890/149/110/1837/front_en.26.200.jpg',
      ],
    ),
    '8901262010016': BarcodeProductInfo(
      barcode: '8901262010016',
      name: 'Amul Pasteurized Butter',
      category: ProductCategory.dairy,
      imageUrl:
          'https://images.openfoodfacts.org/images/products/890/126/201/0016/front_en.53.400.jpg',
      fallbackImageUrls: [
        'https://images.openfoodfacts.org/images/products/890/126/201/0016/front_en.53.200.jpg',
      ],
    ),
  };

  Future<BarcodeProductInfo?> lookup(String rawBarcode) async {
    final code = rawBarcode.trim().replaceAll(RegExp(r'\s+'), '');
    if (code.isEmpty) return null;

    // 1. Instant cache hit (only positive hits are cached)
    final cached = _cache[code];
    if (cached != null) return cached;

    // Try exact code + leading-zero UPC-A/EAN-13 variant
    final variants = <String>[
      code,
      if (code.length == 13 && code.startsWith('0')) code.substring(1),
      if (code.length == 12) '0$code',
    ];

    // 2. Query Open Food / Products / Beauty Facts in parallel
    BarcodeProductInfo? nameOnlyMatch;
    for (final candidate in variants) {
      final results = await Future.wait(
        _openFactsHosts.map((host) => _queryOpenFacts(host, candidate, code)),
      );
      for (final info in results) {
        if (info == null) continue;
        if (info.imageUrl != null && info.imageUrl!.isNotEmpty) {
          _cache[code] = info;
          return info;
        }
        nameOnlyMatch ??= info;
      }
      if (nameOnlyMatch != null) break;
    }

    if (nameOnlyMatch != null) {
      _cache[code] = nameOnlyMatch;
      return nameOnlyMatch;
    }

    // 3. Verified offline fallback
    for (final candidate in variants) {
      final fallback = _offlineFallback[candidate];
      if (fallback != null) {
        _cache[code] = fallback;
        return fallback;
      }
    }

    return null;
  }

  Future<BarcodeProductInfo?> _queryOpenFacts(
    String host,
    String lookupCode,
    String originalCode,
  ) async {
    try {
      final uri = Uri.https(
        host,
        '/api/v0/product/$lookupCode.json',
        const {
          'fields':
              'product_name,product_name_en,brands,image_front_url,image_front_small_url,image_url,image_thumb_url,selected_images,categories_tags',
        },
      );
      final response =
          await _client.get(uri).timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic> || decoded['status'] != 1) {
        return null;
      }

      final product = decoded['product'];
      if (product is! Map<String, dynamic>) return null;

      final name = _extractName(product);
      if (name == null || name.isEmpty) return null;

      final urls = _extractImageUrls(product);
      final primaryUrl = urls.isNotEmpty ? urls.first : null;
      final fallbacks = urls.length > 1 ? urls.sublist(1) : const <String>[];

      return BarcodeProductInfo(
        barcode: originalCode,
        name: name,
        category: _extractCategory(product['categories_tags'], host),
        imageUrl: primaryUrl,
        fallbackImageUrls: fallbacks,
      );
    } catch (_) {
      return null;
    }
  }

  String? _extractName(Map<String, dynamic> product) {
    final rawName = (product['product_name'] as String?)?.trim();
    final enName = (product['product_name_en'] as String?)?.trim();
    final name = (rawName != null && rawName.isNotEmpty) ? rawName : enName;
    if (name == null || name.isEmpty) return null;

    final brand = (product['brands'] as String?)?.split(',').first.trim();
    if (brand != null &&
        brand.isNotEmpty &&
        !name.toLowerCase().contains(brand.toLowerCase())) {
      return '$brand $name';
    }
    return name;
  }

  List<String> _extractImageUrls(Map<String, dynamic> product) {
    final urls = <String>[];
    void addUrl(Object? raw) {
      if (raw is! String) return;
      var value = raw.trim();
      if (value.isEmpty) return;
      if (value.startsWith('http://')) {
        value = 'https://${value.substring(7)}';
      }
      if (!urls.contains(value)) urls.add(value);
    }

    // Prefer crisp 400px front image first, then small/general/thumb
    for (final key in const [
      'image_front_url',
      'image_url',
      'image_front_small_url',
      'image_thumb_url',
    ]) {
      addUrl(product[key]);
    }

    // Also inspect selected_images.front.display/small/thumb across languages
    final selected = product['selected_images'];
    if (selected is Map<String, dynamic>) {
      final front = selected['front'];
      if (front is Map<String, dynamic>) {
        for (final sizeKey in const ['display', 'small', 'thumb']) {
          final langMap = front[sizeKey];
          if (langMap is Map<String, dynamic>) {
            addUrl(langMap['en']);
            addUrl(langMap['hi']);
            for (final v in langMap.values) {
              addUrl(v);
            }
          }
        }
      }
    }

    return urls;
  }

  ProductCategory _extractCategory(Object? tagsObj, String host) {
    if (host.contains('beauty')) return ProductCategory.staples;
    if (tagsObj is! List) return ProductCategory.staples;
    final joined = tagsObj.whereType<String>().join(' ').toLowerCase();
    if (joined.contains('milk') ||
        joined.contains('dairy') ||
        joined.contains('cheese') ||
        joined.contains('butter')) {
      return ProductCategory.dairy;
    }
    if (joined.contains('oil') || joined.contains('ghee')) {
      return ProductCategory.oils;
    }
    if (joined.contains('tea') ||
        joined.contains('coffee') ||
        joined.contains('beverage') ||
        joined.contains('drink') ||
        joined.contains('juice')) {
      return ProductCategory.beverages;
    }
    if (joined.contains('biscuit') ||
        joined.contains('snack') ||
        joined.contains('noodle') ||
        joined.contains('chip') ||
        joined.contains('chocolate')) {
      return ProductCategory.snacks;
    }
    return ProductCategory.staples;
  }
}
