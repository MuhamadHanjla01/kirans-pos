import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/pos_models.dart';

/// Persists products, sales, khata ledger, themes, auth session, and multi-store
/// SaaS registry cleanly across Web (localStorage) and Android/iOS.
class PosStorageService {
  static const String _keyThemeId = 'kiran_pos_theme_id';
  static const String _keyStores = 'kiran_pos_stores_v1';
  static const String _keyAuthRole = 'kiran_pos_auth_role';
  static const String _keyAuthStoreId = 'kiran_pos_auth_store_id';
  static const String _keyStoreDataPrefix = 'kiran_pos_store_data_';
  static const String _keySupportTickets = 'kiran_pos_support_tickets_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<void> saveThemeId(String themeId) async {
    final prefs = await _prefs;
    await prefs.setString(_keyThemeId, themeId);
  }

  Future<String?> loadThemeId() async {
    final prefs = await _prefs;
    return prefs.getString(_keyThemeId);
  }

  Future<void> saveAuthSession({
    required UserRole? role,
    required String? storeId,
  }) async {
    final prefs = await _prefs;
    if (role == null) {
      await prefs.remove(_keyAuthRole);
      await prefs.remove(_keyAuthStoreId);
      return;
    }
    await prefs.setString(_keyAuthRole, role.storageValue);
    if (storeId != null && storeId.isNotEmpty) {
      await prefs.setString(_keyAuthStoreId, storeId);
    } else {
      await prefs.remove(_keyAuthStoreId);
    }
  }

  Future<({UserRole? role, String? storeId})> loadAuthSession() async {
    final prefs = await _prefs;
    final role = UserRole.fromStorage(prefs.getString(_keyAuthRole));
    final storeId = prefs.getString(_keyAuthStoreId);
    return (role: role, storeId: storeId);
  }

  Future<void> saveStores(List<KiranaStore> stores) async {
    final prefs = await _prefs;
    final encoded = jsonEncode(stores.map((s) => s.toJson()).toList());
    await prefs.setString(_keyStores, encoded);
  }

  Future<List<KiranaStore>?> loadStores() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keyStores);
    if (raw == null || raw.isEmpty) return null;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(KiranaStore.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveStoreData({
    required String storeId,
    required List<ProductItem> products,
    required List<SaleRecord> salesHistory,
    required List<KhataAccount> khataAccounts,
    required double todaySales,
    required int todayProductsSold,
    required double todayUpiSales,
    required double todayCashSales,
    required int monthlyBills,
    required double totalEarning,
    required double monthWeek4Extra,
    required bool gstEnabled,
    required bool autoPrintReceipt,
  }) async {
    final prefs = await _prefs;
    final payload = {
      'products': products.map((p) => p.toJson()).toList(),
      'salesHistory': salesHistory.map((s) => s.toJson()).toList(),
      'khataAccounts': khataAccounts.map((k) => k.toJson()).toList(),
      'todaySales': todaySales,
      'todayProductsSold': todayProductsSold,
      'todayUpiSales': todayUpiSales,
      'todayCashSales': todayCashSales,
      'monthlyBills': monthlyBills,
      'totalEarning': totalEarning,
      'monthWeek4Extra': monthWeek4Extra,
      'gstEnabled': gstEnabled,
      'autoPrintReceipt': autoPrintReceipt,
    };
    try {
      await prefs.setString('$_keyStoreDataPrefix$storeId', jsonEncode(payload));
    } catch (_) {
      // Browser localStorage quota safety: strip oversized base64 images so
      // product names, barcodes, prices, stocks & imageUrls are NEVER lost!
      try {
        final compactProducts = products
            .map((p) => p.toJson()..remove('imageBase64'))
            .toList();
        payload['products'] = compactProducts;
        await prefs.setString(
          '$_keyStoreDataPrefix$storeId',
          jsonEncode(payload),
        );
      } catch (_) {}
    }
  }

  Future<void> saveSupportTickets(List<SupportTicket> tickets) async {
    final prefs = await _prefs;
    final encoded = jsonEncode(tickets.map((t) => t.toJson()).toList());
    await prefs.setString(_keySupportTickets, encoded);
  }

  Future<List<SupportTicket>?> loadSupportTickets() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_keySupportTickets);
    if (raw == null || raw.isEmpty) return null;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(SupportTicket.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> loadStoreData(String storeId) async {
    final prefs = await _prefs;
    final raw = prefs.getString('$_keyStoreDataPrefix$storeId');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
