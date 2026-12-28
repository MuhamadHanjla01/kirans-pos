import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/pos_models.dart';

/// Distinguishes between a reachable server with data, a reachable server with
/// no record yet (new store), and a transient network error/timeout.
class StoreDataFetchResult {
  const StoreDataFetchResult({
    required this.reachable,
    this.data,
  });

  final bool reachable;
  final Map<String, dynamic>? data;
}

class StoreDataPushResult {
  const StoreDataPushResult({
    required this.ok,
    this.rev,
    this.merged = false,
    this.data,
  });

  final bool ok;
  final int? rev;
  final bool merged;
  final Map<String, dynamic>? data;
}

/// Same-origin sync service connecting the Store App (`8090` / HTTPS tunnel),
/// the separate Super Admin Portal (`8095`), and the shared JSON backend.
class SaasSyncService {
  SaasSyncService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? _defaultBaseUrl();

  final http.Client _client;
  final String _baseUrl;

  static String _defaultBaseUrl() {
    if (kIsWeb) return '';
    return 'http://127.0.0.1:8091';
  }

  Uri _uri(String path) {
    if (_baseUrl.isEmpty && kIsWeb) {
      return Uri.base.resolve(path);
    }
    return Uri.parse('$_baseUrl$path');
  }

  Future<List<KiranaStore>?> fetchStores() async {
    try {
      final res = await _client
          .get(_uri('/api/stores'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;
      final rawList = decoded['stores'];
      if (rawList is! List) return null;
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(KiranaStore.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> pushStores(List<KiranaStore> stores) async {
    try {
      await _client
          .put(
            _uri('/api/stores'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'stores': stores.map((s) => s.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  Future<int?> fetchStoreRevision(String storeId) async {
    try {
      final res = await _client
          .get(_uri('/api/store-rev/${Uri.encodeComponent(storeId)}'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map) return null;
      return (decoded['rev'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }

  Future<StoreDataFetchResult> fetchStoreDataDetailed(String storeId) async {
    try {
      final res = await _client
          .get(_uri('/api/store-data/${Uri.encodeComponent(storeId)}'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        return const StoreDataFetchResult(reachable: false);
      }
      final decoded = jsonDecode(res.body);
      if (decoded is! Map) {
        return const StoreDataFetchResult(reachable: false);
      }
      final data = decoded['data'];
      if (data is Map) {
        return StoreDataFetchResult(
          reachable: true,
          data: Map<String, dynamic>.from(data),
        );
      }
      return const StoreDataFetchResult(reachable: true, data: null);
    } catch (_) {
      return const StoreDataFetchResult(reachable: false);
    }
  }

  Future<Map<String, dynamic>?> fetchStoreData(String storeId) async {
    final res = await fetchStoreDataDetailed(storeId);
    return res.data;
  }

  Future<StoreDataPushResult> pushStoreData(
    String storeId,
    Map<String, dynamic> payload,
  ) async {
    try {
      final res = await _client
          .put(
            _uri('/api/store-data/${Uri.encodeComponent(storeId)}'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        return const StoreDataPushResult(ok: false);
      }
      final decoded = jsonDecode(res.body);
      if (decoded is Map) {
        final mergedData = decoded['data'];
        return StoreDataPushResult(
          ok: true,
          rev: (decoded['rev'] as num?)?.toInt(),
          merged: decoded['merged'] == true,
          data: mergedData is Map ? Map<String, dynamic>.from(mergedData) : null,
        );
      }
      return const StoreDataPushResult(ok: true);
    } catch (_) {
      return const StoreDataPushResult(ok: false);
    }
  }

  Future<List<SupportTicket>?> fetchSupportTickets() async {
    try {
      final res = await _client
          .get(_uri('/api/support'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return null;
      final rawList = decoded['tickets'];
      if (rawList is! List) return null;
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(SupportTicket.fromJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<bool> submitSupportTicket(SupportTicket ticket) async {
    try {
      final res = await _client
          .post(
            _uri('/api/support'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(ticket.toJson()),
          )
          .timeout(const Duration(seconds: 6));
      return res.statusCode == 201 || res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<SupportTicket?> replyToSupportTicketApi({
    required String ticketId,
    required String sender,
    required String text,
    bool isAdmin = false,
  }) async {
    try {
      final res = await _client
          .post(
            _uri('/api/support/reply'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'ticketId': ticketId,
              'sender': sender,
              'text': text,
              'isAdmin': isAdmin,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = decoded['ticket'];
        if (raw is Map<String, dynamic>) {
          return SupportTicket.fromJson(raw);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> pushSupportTickets(List<SupportTicket> tickets) async {
    try {
      await _client
          .put(
            _uri('/api/support'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'tickets': tickets.map((t) => t.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
  }
}
