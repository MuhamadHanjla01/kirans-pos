import 'dart:convert';

import 'package:web/web.dart' as web;

const String _storageKey = 'kiran_pos_persistent_auth_v2';

Map<String, dynamic>? readPlatformAuthSessionSync() {
  try {
    final raw = web.window.localStorage.getItem(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return null;

    final expiresRaw = decoded['expiresAt'] as String?;
    if (expiresRaw != null) {
      final expiresAt = DateTime.tryParse(expiresRaw);
      if (expiresAt != null && DateTime.now().isAfter(expiresAt)) {
        web.window.localStorage.removeItem(_storageKey);
        return null;
      }
    }
    return decoded;
  } catch (_) {
    return null;
  }
}

void writePlatformAuthSessionSync({
  required String role,
  String? storeId,
  required String email,
}) {
  try {
    final now = DateTime.now();
    final payload = {
      'role': role,
      'storeId': storeId,
      'email': email,
      'token': 'kp_${now.millisecondsSinceEpoch}_${role.hashCode.abs()}',
      'issuedAt': now.toIso8601String(),
      'expiresAt': now.add(const Duration(days: 30)).toIso8601String(),
    };
    web.window.localStorage.setItem(_storageKey, jsonEncode(payload));
  } catch (_) {}
}

void clearPlatformAuthSessionSync() {
  try {
    web.window.localStorage.removeItem(_storageKey);
  } catch (_) {}
}
