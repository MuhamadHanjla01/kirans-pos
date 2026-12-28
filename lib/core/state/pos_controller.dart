import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/pos_models.dart';
import '../services/auth_session_store.dart';
import '../services/pos_storage_service.dart';
import '../services/saas_sync_service.dart';
import '../theme/pos_theme.dart';

/// Central reactive POS + Multi-Store SaaS controller backed by SharedPreferences.
class PosController extends ChangeNotifier {
  PosController({
    PosStorageService? storage,
    SaasSyncService? syncService,
    UserRole? initialRole,
    String? initialStoreId,
    bool autoLoadPersistence = true,
  })  : _storage = storage ?? PosStorageService(),
        _sync = syncService ?? SaasSyncService(),
        _currentRole = initialRole,
        _activeStoreId = initialStoreId ?? 'store_kiran' {
    _seedStores();
    _seedDefaultStoreData();

    // Synchronously restore web localStorage session before frame 0
    // so browser refresh never flashes Login or logs out.
    if (autoLoadPersistence && _currentRole == null) {
      final syncSession = AuthSessionStore.readSync();
      if (syncSession != null) {
        final restoredRole = UserRole.fromStorage(syncSession['role'] as String?);
        final restoredStoreId = syncSession['storeId'] as String?;
        if (restoredRole != null) {
          _currentRole = restoredRole;
          if (restoredStoreId != null && restoredStoreId.isNotEmpty) {
            _activeStoreId = restoredStoreId;
          }
        }
      }
    }

    _syncActiveStoreProfile();
    if (autoLoadPersistence) {
      unawaited(loadPersistedState());
      _startRealtimeSync();
    } else {
      _isHydrated = true;
    }
  }

  static const String superAdminEmail = 'admin@kiransaas.in';
  static const String superAdminPassword = 'admin123';

  final PosStorageService _storage;
  final SaasSyncService _sync;

  // Auth & SaaS state
  bool _isHydrated = false;
  bool get isHydrated => _isHydrated;

  int? _storeRevision;
  bool _remoteStoreSynced = false;
  String? _loadedStoreId;
  Timer? _realtimeTimer;
  bool _realtimeCheckInFlight = false;
  int _pushInFlightCount = 0;

  bool get isRealtimeLive => _remoteStoreSynced;

  void _startRealtimeSync() {
    _realtimeTimer?.cancel();
    _realtimeTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(checkForRemoteUpdate()),
    );
  }

  /// Checks the lightweight `/api/store-rev/<storeId>` endpoint (~30 bytes)
  /// and automatically refreshes Khata, products, and sales when another
  /// device or tab saves an update.
  Future<bool> checkForRemoteUpdate() async {
    if (_realtimeCheckInFlight ||
        _pushInFlightCount > 0 ||
        _currentRole != UserRole.storeOwner) {
      return false;
    }
    final targetStoreId = _activeStoreId;
    _realtimeCheckInFlight = true;
    try {
      final serverRev = await _sync.fetchStoreRevision(targetStoreId);
      if (serverRev == null ||
          _activeStoreId != targetStoreId ||
          _pushInFlightCount > 0) {
        return false;
      }
      if (_storeRevision != null && serverRev <= _storeRevision!) {
        return false;
      }
      if (serverRev == 0 && _storeRevision == null && _remoteStoreSynced) {
        return false;
      }
      final remoteResult = await _sync.fetchStoreDataDetailed(targetStoreId);
      if (_activeStoreId != targetStoreId || _pushInFlightCount > 0) {
        return false;
      }
      if (remoteResult.reachable && remoteResult.data != null) {
        _remoteStoreSynced = true;
        _loadedStoreId = targetStoreId;
        _applyStoreDataPayload(remoteResult.data!, mirrorToLocal: true);
        _updateStoreSummaryInRegistry();
        notifyListeners();
        return true;
      }
      return false;
    } finally {
      _realtimeCheckInFlight = false;
    }
  }

  @override
  void dispose() {
    _realtimeTimer?.cancel();
    _realtimeTimer = null;
    super.dispose();
  }

  UserRole? _currentRole;
  UserRole? get currentRole => _currentRole;
  bool get isAuthenticated => _currentRole != null;
  bool get isSuperAdmin => _currentRole == UserRole.superAdmin;

  String _activeStoreId = 'store_kiran';
  String get activeStoreId => _activeStoreId;

  bool _impersonatingStore = false;
  bool get isImpersonatingStore => _impersonatingStore;

  late List<KiranaStore> _stores;
  List<KiranaStore> get stores => List.unmodifiable(_stores);

  List<SupportTicket> _supportTickets = [];
  List<SupportTicket> get supportTickets => List.unmodifiable(_supportTickets);
  int get unresolvedTicketsCount =>
      _supportTickets.where((t) => !t.isResolved).length;

  KiranaStore? get activeStore {
    for (final s in _stores) {
      if (s.id == _activeStoreId) return s;
    }
    return _stores.isNotEmpty ? _stores.first : null;
  }

  // Super Admin platform KPIs
  int get totalStoresCount => _stores.length;
  int get activeStoresCount => _stores.where((s) => s.isActive && !s.isExpired).length;
  int get expiringSoonCount => _stores.where((s) => s.isExpiringSoon).length;
  double get platformMrr => _stores
      .where((s) => s.isActive && !s.isExpired)
      .fold<double>(0, (sum, s) => sum + s.plan.monthlyPrice);

  // Store profile (synced with active store)
  String storeName = "Kiran's POS";
  String ownerName = 'Kiran Sharma';
  String storePhone = '+91 98204 51234';
  String upiId = 'kiranspos@upi';
  String storeAddress = 'Shop 12, Main Market, Sector 4';
  bool gstEnabled = true;
  bool autoPrintReceipt = false;

  // Navigation, theme & dashboard state
  PosThemePalette _theme = kDefaultPosTheme;
  PosThemePalette get theme => _theme;

  int _selectedTabIndex = 0;
  int get selectedTabIndex => _selectedTabIndex;

  SalesPeriod _salesPeriod = SalesPeriod.months;
  SalesPeriod get salesPeriod => _salesPeriod;

  // KPI metrics (seeded with design figures for default store)
  double _todaySales = 4820.00;
  double get todaySales => _todaySales;

  int _todayProductsSold = 42;
  int get todayProductsSold => _todayProductsSold;

  double _todayUpiSales = 2900.00;
  double get todayUpiSales => _todayUpiSales;

  double _todayCashSales = 1920.00;
  double get todayCashSales => _todayCashSales;

  int _monthlyBills = 1284;
  int get monthlyBills => _monthlyBills;

  int get totalProducts => _products.length;

  double _totalEarning = 142500;
  double get totalEarning => _totalEarning;

  double _monthWeek4Extra = 0;

  late List<ProductItem> _products;
  List<ProductItem> get products => List.unmodifiable(_products);

  late List<SaleRecord> _salesHistory;
  List<SaleRecord> get salesHistory => List.unmodifiable(_salesHistory);

  late List<KhataAccount> _khataAccounts;
  List<KhataAccount> get khataAccounts => List.unmodifiable(_khataAccounts);

  late List<PosNotification> _notifications;
  List<PosNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadNotificationCount =>
      _notifications.where((item) => !item.isRead).length;

  double get totalDues =>
      _khataAccounts.fold<double>(0, (sum, acc) => sum + acc.dueAmount);

  ChartSeries get activeChartSeries {
    if (_salesPeriod == SalesPeriod.months) {
      final wk4 = 39600 + _monthWeek4Extra;
      final dynamicMax =
          wk4 > 40000 ? ((wk4 / 10000).ceil() * 10000).toDouble() : 40000.0;
      return ChartSeries(
        points: [
          const ChartPoint(label: 'Wk 1', value: 11200),
          const ChartPoint(label: 'Wk 2', value: 19600),
          const ChartPoint(label: 'Wk 3', value: 28400),
          ChartPoint(label: 'Wk 4', value: wk4),
        ],
        maxValue: dynamicMax,
        yTicks: [0, dynamicMax / 2, dynamicMax],
      );
    }

    final y2026 = 460000 + _monthWeek4Extra;
    const maxYear = 500000.0;
    return ChartSeries(
      points: [
        const ChartPoint(label: '2023', value: 215000),
        const ChartPoint(label: '2024', value: 298000),
        const ChartPoint(label: '2025', value: 382000),
        ChartPoint(label: '2026', value: y2026),
      ],
      maxValue: maxYear,
      yTicks: const [0, 250000, 500000],
    );
  }

  // --- Persistence ---
  Future<void> loadPersistedState() async {
    Map<String, dynamic>? localStoreData;
    try {
      // 1. Restore instant local values first (0ms) so UI never flashes empty.
      // Each local read is isolated so a corrupt key can NEVER block server sync!
      try {
        final savedThemeId = await _storage.loadThemeId();
        if (savedThemeId != null) {
          final match = kPosThemes.where((t) => t.id.name == savedThemeId);
          if (match.isNotEmpty) _theme = match.first;
        }
      } catch (e) {
        debugPrint('[KiranPOS] theme read skipped: $e');
      }

      try {
        final savedStores = await _storage.loadStores();
        if (savedStores != null && savedStores.isNotEmpty) {
          _stores = savedStores;
        }
      } catch (e) {
        debugPrint('[KiranPOS] stores read skipped: $e');
      }

      try {
        final savedTickets = await _storage.loadSupportTickets();
        if (savedTickets != null) {
          _supportTickets = savedTickets;
        }
      } catch (e) {
        debugPrint('[KiranPOS] tickets read skipped: $e');
      }

      try {
        final session = await _storage.loadAuthSession();
        final syncSession = AuthSessionStore.readSync();
        final effectiveRole = _currentRole ??
            UserRole.fromStorage(syncSession?['role'] as String?) ??
            session.role;
        final effectiveStoreId = (syncSession?['storeId'] as String?) ??
            session.storeId ??
            _activeStoreId;

        if (effectiveRole != null) {
          _currentRole = effectiveRole;
          _activeStoreId = effectiveStoreId;
        }
      } catch (e) {
        debugPrint('[KiranPOS] auth read skipped: $e');
      }

      try {
        localStoreData = await _storage.loadStoreData(_activeStoreId);
        if (localStoreData != null) {
          _applyStoreDataPayload(localStoreData, mirrorToLocal: false);
          _loadedStoreId = _activeStoreId;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('[KiranPOS] local storeData read skipped: $e');
      }

      // 2. ALWAYS fetch stores, support tickets, and active store products from server!
      final requestedStoreId = _activeStoreId;
      final results = await Future.wait<Object?>([
        _sync.fetchStores(),
        _sync.fetchSupportTickets(),
        _sync.fetchStoreDataDetailed(requestedStoreId),
      ]);

      final remoteStores = results[0] as List<KiranaStore>?;
      if (remoteStores != null && remoteStores.isNotEmpty) {
        _stores = remoteStores;
        unawaited(_storage.saveStores(_stores));
      }

      final remoteTickets = results[1] as List<SupportTicket>?;
      if (remoteTickets != null) {
        _supportTickets = remoteTickets;
        unawaited(_storage.saveSupportTickets(_supportTickets));
      }

      if (_currentRole != null) {
        if (!_stores.any((s) => s.id == _activeStoreId) && _stores.isNotEmpty) {
          _activeStoreId = _stores.first.id;
        }
        AuthSessionStore.writeSync(
          role: _currentRole!.storageValue,
          storeId: _currentRole == UserRole.storeOwner ? _activeStoreId : null,
          email: activeStore?.email ?? superAdminEmail,
        );
      }

      final remoteResult = results[2] as StoreDataFetchResult;
      if (_activeStoreId != requestedStoreId) {
        await _loadStoreData(_activeStoreId);
      } else if (remoteResult.reachable) {
        _remoteStoreSynced = true;
        _loadedStoreId = _activeStoreId;
        if (remoteResult.data != null) {
          _applyStoreDataPayload(remoteResult.data!, mirrorToLocal: true);
        } else if (localStoreData == null) {
          if (_activeStoreId == 'store_kiran') {
            _seedDefaultStoreData();
          } else {
            _seedEmptyStoreData();
          }
        }
      } else if (localStoreData == null) {
        if (_activeStoreId == 'store_kiran') {
          _seedDefaultStoreData();
        } else {
          _seedEmptyStoreData();
        }
      }

      _syncActiveStoreProfile();
    } catch (e) {
      debugPrint('[KiranPOS] loadPersistedState error: $e');
    } finally {
      _isHydrated = true;
      notifyListeners();
    }
  }

  Future<void> refreshActiveStoreFromServer() async {
    await _loadStoreData(_activeStoreId);
  }

  Future<void> _loadStoreData(String storeId) async {
    final switchingStore = _loadedStoreId != null && _loadedStoreId != storeId;
    _activeStoreId = storeId;
    _syncActiveStoreProfile();

    if (switchingStore) {
      _remoteStoreSynced = false;
      _storeRevision = null;
      _products = [];
      _salesHistory = [];
      _khataAccounts = [];
      _isHydrated = false;
      notifyListeners();
    } else if (!_remoteStoreSynced && _products.isEmpty) {
      _isHydrated = false;
      notifyListeners();
    }

    Map<String, dynamic>? localRaw;
    try {
      // Instant local load first (isolated so corrupt localStorage cannot block server sync)
      try {
        localRaw = await _storage.loadStoreData(storeId);
        if (_activeStoreId != storeId) return;
        if (localRaw != null) {
          _applyStoreDataPayload(localRaw, mirrorToLocal: false);
          _loadedStoreId = storeId;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('[KiranPOS] local loadStoreData skipped: $e');
      }

      // Then pull fresh server copy (never wipe loaded products on null/timeout)
      final remoteResult = await _sync.fetchStoreDataDetailed(storeId);
      if (_activeStoreId != storeId) return;
      if (remoteResult.reachable) {
        _remoteStoreSynced = true;
        _loadedStoreId = storeId;
        if (remoteResult.data != null) {
          _applyStoreDataPayload(remoteResult.data!, mirrorToLocal: true);
          return;
        }
      }

      if (localRaw == null && _products.isEmpty) {
        if (storeId == 'store_kiran') {
          _seedDefaultStoreData();
        } else {
          _seedEmptyStoreData();
        }
        _loadedStoreId = storeId;
      }
    } catch (e) {
      debugPrint('[KiranPOS] _loadStoreData error: $e');
    } finally {
      if (_activeStoreId == storeId) {
        _isHydrated = true;
        notifyListeners();
      }
    }
  }

  void _applyStoreDataPayload(
    Map<String, dynamic> raw, {
    required bool mirrorToLocal,
  }) {
    final incomingRev = (raw['rev'] as num?)?.toInt();
    if (incomingRev != null) {
      _storeRevision = incomingRev;
    }

    // Parse each section independently so one malformed item never wipes products!
    try {
      final prodList = raw['products'];
      if (prodList is List) {
        final parsed = <ProductItem>[];
        for (final entry in prodList) {
          if (entry is Map) {
            try {
              parsed.add(ProductItem.fromJson(Map<String, dynamic>.from(entry)));
            } catch (_) {}
          }
        }
        _products = parsed;
      }
    } catch (_) {}

    try {
      final salesList = raw['salesHistory'];
      if (salesList is List) {
        final parsed = <SaleRecord>[];
        for (final entry in salesList) {
          if (entry is Map) {
            try {
              parsed.add(SaleRecord.fromJson(Map<String, dynamic>.from(entry)));
            } catch (_) {}
          }
        }
        _salesHistory = parsed;
      }
    } catch (_) {}

    try {
      final khataList = raw['khataAccounts'];
      if (khataList is List) {
        final parsed = <KhataAccount>[];
        for (final entry in khataList) {
          if (entry is Map) {
            try {
              parsed.add(KhataAccount.fromJson(Map<String, dynamic>.from(entry)));
            } catch (_) {}
          }
        }
        _khataAccounts = parsed;
      }
    } catch (_) {}

    _todaySales = (raw['todaySales'] as num?)?.toDouble() ?? _todaySales;
    _todayProductsSold =
        (raw['todayProductsSold'] as num?)?.toInt() ?? _todayProductsSold;
    _todayUpiSales =
        (raw['todayUpiSales'] as num?)?.toDouble() ?? _todayUpiSales;
    _todayCashSales =
        (raw['todayCashSales'] as num?)?.toDouble() ?? _todayCashSales;
    _monthlyBills = (raw['monthlyBills'] as num?)?.toInt() ?? _monthlyBills;
    _totalEarning =
        (raw['totalEarning'] as num?)?.toDouble() ?? _totalEarning;
    _monthWeek4Extra =
        (raw['monthWeek4Extra'] as num?)?.toDouble() ?? _monthWeek4Extra;
    gstEnabled = raw['gstEnabled'] as bool? ?? gstEnabled;
    autoPrintReceipt = raw['autoPrintReceipt'] as bool? ?? autoPrintReceipt;

    if (mirrorToLocal) {
      unawaited(
        _storage.saveStoreData(
          storeId: _activeStoreId,
          products: _products,
          salesHistory: _salesHistory,
          khataAccounts: _khataAccounts,
          todaySales: _todaySales,
          todayProductsSold: _todayProductsSold,
          todayUpiSales: _todayUpiSales,
          todayCashSales: _todayCashSales,
          monthlyBills: _monthlyBills,
          totalEarning: _totalEarning,
          monthWeek4Extra: _monthWeek4Extra,
          gstEnabled: gstEnabled,
          autoPrintReceipt: autoPrintReceipt,
        ),
      );
    }
  }

  /// Fetches a specific store's live product list for the Super Admin Panel.
  Future<List<ProductItem>> fetchProductsForStore(String storeId) async {
    final remote = await _sync.fetchStoreData(storeId);
    final raw = remote ?? await _storage.loadStoreData(storeId);
    if (raw == null) return const [];
    final prodList = raw['products'];
    if (prodList is! List) return const [];
    final parsed = <ProductItem>[];
    for (final entry in prodList) {
      if (entry is Map) {
        try {
          parsed.add(ProductItem.fromJson(Map<String, dynamic>.from(entry)));
        } catch (_) {}
      }
    }
    return parsed;
  }

  Future<void> refreshStoresFromServer() async {
    final remoteStores = await _sync.fetchStores();
    if (remoteStores != null && remoteStores.isNotEmpty) {
      _stores = remoteStores;
      _syncActiveStoreProfile();
      unawaited(_storage.saveStores(_stores));
    }
    final remoteTickets = await _sync.fetchSupportTickets();
    if (remoteTickets != null) {
      _supportTickets = remoteTickets;
      unawaited(_storage.saveSupportTickets(_supportTickets));
    }
    notifyListeners();
  }

  String? _activeSupportTicketId;

  SupportTicket? get activeSupportTicket {
    if (_activeSupportTicketId == null) return null;
    for (final t in _supportTickets) {
      if (t.id == _activeSupportTicketId) {
        if (t.isExpired) return null;
        return t;
      }
    }
    return null;
  }

  void clearActiveSupportTicket() {
    _activeSupportTicketId = null;
    notifyListeners();
  }

  Future<void> refreshSupportTickets() async {
    final serverTickets = await _sync.fetchSupportTickets();
    if (serverTickets == null) return;
    _supportTickets = serverTickets.where((t) => !t.isExpired).toList();
    if (_activeSupportTicketId != null &&
        !_supportTickets.any((t) => t.id == _activeSupportTicketId)) {
      _activeSupportTicketId = null;
    }
    unawaited(_storage.saveSupportTickets(_supportTickets));
    notifyListeners();
  }

  Future<bool> submitSupportTicket({
    required String senderName,
    required String contact,
    required String message,
  }) async {
    final now = DateTime.now();
    final ticket = SupportTicket(
      id: 't_${now.millisecondsSinceEpoch}',
      senderName: senderName.trim(),
      contact: contact.trim(),
      message: message.trim(),
      createdAt: now,
      lastUserMessageAt: now,
    );
    _activeSupportTicketId = ticket.id;
    _supportTickets = [ticket, ..._supportTickets];
    unawaited(_storage.saveSupportTickets(_supportTickets));
    final sentToServer = await _sync.submitSupportTicket(ticket);
    notifyListeners();
    return sentToServer;
  }

  Future<void> replyAsUserToSupportTicket({
    required String ticketId,
    required String text,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    final now = DateTime.now();
    final senderName = activeStore?.ownerName ??
        activeStore?.storeName ??
        'Customer';
    final reply = SupportReply(
      id: 'r_${now.millisecondsSinceEpoch}',
      sender: senderName,
      text: cleaned,
      createdAt: now,
      isAdmin: false,
    );
    _supportTickets = _supportTickets.map((t) {
      if (t.id != ticketId) return t;
      return t.copyWith(
        replies: [...t.replies, reply],
        lastUserMessageAt: now,
        isResolved: false,
      );
    }).toList();
    unawaited(_storage.saveSupportTickets(_supportTickets));
    notifyListeners();

    final updated = await _sync.replyToSupportTicketApi(
      ticketId: ticketId,
      sender: senderName,
      text: cleaned,
      isAdmin: false,
    );
    if (updated != null) {
      _supportTickets = _supportTickets.map((t) {
        return t.id == ticketId ? updated : t;
      }).toList();
      unawaited(_storage.saveSupportTickets(_supportTickets));
      notifyListeners();
    }
  }

  void toggleResolveTicket(String ticketId) {
    _supportTickets = _supportTickets.map((t) {
      if (t.id != ticketId) return t;
      return t.copyWith(isResolved: !t.isResolved);
    }).toList();
    unawaited(_storage.saveSupportTickets(_supportTickets));
    unawaited(_sync.pushSupportTickets(_supportTickets));
    notifyListeners();
  }

  void deleteSupportTicket(String ticketId) {
    _supportTickets = _supportTickets.where((t) => t.id != ticketId).toList();
    unawaited(_storage.saveSupportTickets(_supportTickets));
    unawaited(_sync.pushSupportTickets(_supportTickets));
    notifyListeners();
  }

  void replyToSupportTicket({
    required String ticketId,
    required String text,
  }) {
    final cleaned = text.trim();
    if (cleaned.isEmpty) return;
    final reply = SupportReply(
      id: 'r_${DateTime.now().millisecondsSinceEpoch}',
      sender: 'Super Admin',
      text: cleaned,
      createdAt: DateTime.now(),
      isAdmin: true,
    );
    _supportTickets = _supportTickets.map((t) {
      if (t.id != ticketId) return t;
      return t.copyWith(replies: [...t.replies, reply]);
    }).toList();
    unawaited(_storage.saveSupportTickets(_supportTickets));
    unawaited(_sync.pushSupportTickets(_supportTickets));
    notifyListeners();
  }

  /// Checks whether a Help & Support ticket belongs to a given store/customer.
  bool ticketMatchesStore(SupportTicket ticket, KiranaStore store) {
    final contactLower = ticket.contact.trim().toLowerCase();
    final contactDigits = ticket.contact.replaceAll(RegExp(r'\D'), '');
    final storeDigits = store.phone.replaceAll(RegExp(r'\D'), '');
    final senderLower = ticket.senderName.trim().toLowerCase();
    final emailMatch =
        contactLower.isNotEmpty && contactLower == store.email.toLowerCase();
    final storeTail = storeDigits.length > 10
        ? storeDigits.substring(storeDigits.length - 10)
        : storeDigits;
    final phoneMatch = contactDigits.length >= 6 &&
        storeTail.length >= 6 &&
        (storeDigits.endsWith(contactDigits) ||
            contactDigits.endsWith(storeTail));
    final nameMatch = senderLower.isNotEmpty &&
        (senderLower.contains(store.storeName.toLowerCase()) ||
            senderLower.contains(store.ownerName.toLowerCase()));
    return emailMatch || phoneMatch || nameMatch;
  }

  List<SupportTicket> ticketsForStore(KiranaStore store) {
    return _supportTickets.where((t) => ticketMatchesStore(t, store)).toList();
  }

  void _saveAndSyncStores() {
    unawaited(_storage.saveStores(_stores));
    unawaited(_sync.pushStores(_stores));
  }

  void _persistActiveStore({
    bool allowEmptyProducts = false,
    List<String> deletedProductIds = const [],
    bool allowEmptyKhata = false,
    List<String> deletedKhataIds = const [],
  }) {
    _updateStoreSummaryInRegistry();
    _saveAndSyncStores();
    final targetStoreId = _activeStoreId;
    final payload = <String, dynamic>{
      'products': _products.map((p) => p.toJson()).toList(),
      'salesHistory': _salesHistory.map((s) => s.toJson()).toList(),
      'khataAccounts': _khataAccounts.map((k) => k.toJson()).toList(),
      'todaySales': _todaySales,
      'todayProductsSold': _todayProductsSold,
      'todayUpiSales': _todayUpiSales,
      'todayCashSales': _todayCashSales,
      'monthlyBills': _monthlyBills,
      'totalEarning': _totalEarning,
      'monthWeek4Extra': _monthWeek4Extra,
      'gstEnabled': gstEnabled,
      'autoPrintReceipt': autoPrintReceipt,
      if (_storeRevision != null && _remoteStoreSynced) 'baseRev': _storeRevision,
      if (allowEmptyProducts) 'allowEmptyProducts': true,
      if (deletedProductIds.isNotEmpty) 'deletedProductIds': deletedProductIds,
      if (allowEmptyKhata) 'allowEmptyKhata': true,
      if (deletedKhataIds.isNotEmpty) 'deletedKhataIds': deletedKhataIds,
    };
    // Save to server disk (merge-safe so stale clients never wipe products!)
    _pushInFlightCount += 1;
    unawaited(
      _sync.pushStoreData(targetStoreId, payload).then((res) {
        if (!res.ok || _activeStoreId != targetStoreId) return;
        _remoteStoreSynced = true;
        if (res.rev != null) _storeRevision = res.rev;
        if (res.merged && res.data != null) {
          _applyStoreDataPayload(res.data!, mirrorToLocal: true);
          _updateStoreSummaryInRegistry();
          notifyListeners();
        }
      }).whenComplete(() {
        if (_pushInFlightCount > 0) _pushInFlightCount -= 1;
      }),
    );
    // Also save local copy for instant offline fallback
    unawaited(
      _storage.saveStoreData(
        storeId: targetStoreId,
        products: _products,
        salesHistory: _salesHistory,
        khataAccounts: _khataAccounts,
        todaySales: _todaySales,
        todayProductsSold: _todayProductsSold,
        todayUpiSales: _todayUpiSales,
        todayCashSales: _todayCashSales,
        monthlyBills: _monthlyBills,
        totalEarning: _totalEarning,
        monthWeek4Extra: _monthWeek4Extra,
        gstEnabled: gstEnabled,
        autoPrintReceipt: autoPrintReceipt,
      ),
    );
  }

  void _syncActiveStoreProfile() {
    final store = activeStore;
    if (store == null) return;
    storeName = store.storeName;
    ownerName = store.ownerName;
    storePhone = store.phone;
    upiId = store.upiId;
    storeAddress = store.address;
  }

  void _updateStoreSummaryInRegistry() {
    _stores = _stores.map((s) {
      if (s.id != _activeStoreId) return s;
      return s.copyWith(
        totalSales: _totalEarning,
        totalBills: _monthlyBills,
        productCount: totalProducts,
      );
    }).toList();
  }

  // --- Auth Actions ---
  String? loginStore({
    required String emailOrPhone,
    required String password,
  }) {
    final input = emailOrPhone.trim().toLowerCase();
    final pwd = password.trim();
    if (input.isEmpty || pwd.isEmpty) {
      return 'Please enter email/phone and password.';
    }

    KiranaStore? found;
    for (final s in _stores) {
      final emailMatch = s.email.toLowerCase() == input;
      final phoneMatch =
          s.phone.replaceAll(RegExp(r'\D'), '') == input.replaceAll(RegExp(r'\D'), '') &&
              input.replaceAll(RegExp(r'\D'), '').isNotEmpty;
      if (emailMatch || phoneMatch) {
        found = s;
        break;
      }
    }

    if (found == null || found.password != pwd) {
      return 'Invalid email/phone or password.';
    }
    if (!found.isActive) {
      return 'This store is suspended. Contact Super Admin.';
    }
    if (found.isExpired) {
      return 'Subscription expired. Contact Super Admin to extend.';
    }

    _currentRole = UserRole.storeOwner;
    _impersonatingStore = false;
    _selectedTabIndex = 0;
    AuthSessionStore.writeSync(
      role: UserRole.storeOwner.storageValue,
      storeId: found.id,
      email: found.email,
    );
    unawaited(_loadStoreData(found.id).then((_) => notifyListeners()));
    unawaited(_storage.saveAuthSession(role: _currentRole, storeId: found.id));
    notifyListeners();
    return null;
  }

  String? loginSuperAdmin({
    required String email,
    required String password,
  }) {
    if (email.trim().toLowerCase() != superAdminEmail ||
        password.trim() != superAdminPassword) {
      return 'Invalid admin credentials. Try admin@kiransaas.in / admin123.';
    }
    _currentRole = UserRole.superAdmin;
    _impersonatingStore = false;
    AuthSessionStore.writeSync(
      role: UserRole.superAdmin.storageValue,
      email: superAdminEmail,
    );
    unawaited(_storage.saveAuthSession(role: _currentRole, storeId: null));
    notifyListeners();
    return null;
  }

  String? registerStore({
    required String storeName,
    required String ownerName,
    required String phone,
    required String email,
    required String password,
    StorePlan plan = StorePlan.starter,
  }) {
    if (storeName.trim().isEmpty ||
        ownerName.trim().isEmpty ||
        email.trim().isEmpty ||
        password.trim().length < 4) {
      return 'Fill all fields (password min 4 characters).';
    }
    if (_stores.any((s) => s.email.toLowerCase() == email.trim().toLowerCase())) {
      return 'A store with this email already exists.';
    }

    final store = addStore(
      storeName: storeName,
      ownerName: ownerName,
      phone: phone,
      email: email,
      password: password,
      address: 'New Store Location',
      upiId: '${storeName.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}@upi',
      plan: plan,
      months: 1,
    );

    _currentRole = UserRole.storeOwner;
    _impersonatingStore = false;
    _selectedTabIndex = 0;
    AuthSessionStore.writeSync(
      role: UserRole.storeOwner.storageValue,
      storeId: store.id,
      email: store.email,
    );
    unawaited(_loadStoreData(store.id).then((_) => notifyListeners()));
    unawaited(_storage.saveAuthSession(role: _currentRole, storeId: store.id));
    notifyListeners();
    return null;
  }

  void logout() {
    _currentRole = null;
    _impersonatingStore = false;
    AuthSessionStore.clearSync();
    unawaited(_storage.saveAuthSession(role: null, storeId: null));
    notifyListeners();
  }

  void openStoreAsSuperAdmin(String storeId) {
    if (_currentRole != UserRole.superAdmin) return;
    _impersonatingStore = true;
    _selectedTabIndex = 0;
    unawaited(_loadStoreData(storeId).then((_) => notifyListeners()));
    notifyListeners();
  }

  void returnToSuperAdmin() {
    _impersonatingStore = false;
    notifyListeners();
  }

  // --- Super Admin Multi-Store Management ---
  KiranaStore addStore({
    required String storeName,
    required String ownerName,
    required String phone,
    required String email,
    required String password,
    required String address,
    required String upiId,
    required StorePlan plan,
    required int months,
  }) {
    final store = KiranaStore(
      id: 'store_${DateTime.now().millisecondsSinceEpoch}',
      storeName: storeName.trim(),
      ownerName: ownerName.trim(),
      phone: phone.trim(),
      email: email.trim().toLowerCase(),
      password: password.trim(),
      address: address.trim().isEmpty ? 'Main Market' : address.trim(),
      upiId: upiId.trim().isEmpty ? 'store@upi' : upiId.trim(),
      plan: plan,
      isActive: true,
      expiresAt: DateTime.now().add(Duration(days: 30 * months)),
      totalSales: 0,
      totalBills: 0,
      productCount: 0,
    );
    _stores = [store, ..._stores];
    _saveAndSyncStores();
    notifyListeners();
    return store;
  }

  void extendStoreSubscription({
    required String storeId,
    required int additionalMonths,
    StorePlan? newPlan,
  }) {
    _stores = _stores.map((s) {
      if (s.id != storeId) return s;
      final baseDate = s.isExpired ? DateTime.now() : s.expiresAt;
      return s.copyWith(
        plan: newPlan ?? s.plan,
        isActive: true,
        expiresAt: baseDate.add(Duration(days: 30 * additionalMonths)),
      );
    }).toList();
    _saveAndSyncStores();
    notifyListeners();
  }

  void toggleStoreActive(String storeId) {
    _stores = _stores.map((s) {
      if (s.id != storeId) return s;
      return s.copyWith(isActive: !s.isActive);
    }).toList();
    _saveAndSyncStores();
    notifyListeners();
  }

  void deleteStore(String storeId) {
    if (_stores.length <= 1) return;
    _stores = _stores.where((s) => s.id != storeId).toList();
    _saveAndSyncStores();
    notifyListeners();
  }

  // --- Theme & Dashboard Controls ---
  void setTheme(PosThemeId id) {
    if (_theme.id == id) return;
    _theme = findPosTheme(id);
    unawaited(_storage.saveThemeId(id.name));
    notifyListeners();
  }

  void setTab(int index) {
    if (_selectedTabIndex == index) return;
    _selectedTabIndex = index;
    notifyListeners();
  }

  void setSalesPeriod(SalesPeriod period) {
    if (_salesPeriod == period) return;
    _salesPeriod = period;
    notifyListeners();
  }

  void markAllNotificationsRead() {
    _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
  }

  void toggleGst(bool value) {
    gstEnabled = value;
    _persistActiveStore();
    notifyListeners();
  }

  void toggleAutoPrint(bool value) {
    autoPrintReceipt = value;
    _persistActiveStore();
    notifyListeners();
  }

  String? updateStoreUpiId(String rawUpiId) {
    final cleaned = rawUpiId.trim();
    if (cleaned.isEmpty ||
        !cleaned.contains('@') ||
        cleaned.contains(' ') ||
        cleaned.length < 5) {
      return 'Enter a valid UPI ID (example: myshop@okaxis).';
    }
    upiId = cleaned;
    _stores = _stores.map((s) {
      if (s.id != _activeStoreId) return s;
      return s.copyWith(upiId: cleaned);
    }).toList();
    _saveAndSyncStores();
    notifyListeners();
    return null;
  }

  // --- Product CRUD (auto-persisted!) ---
  void addProduct({
    required String name,
    required ProductCategory category,
    required double price,
    required int stock,
    required String unitLabel,
    String? barcode,
    String? imageUrl,
    Uint8List? imageBytes,
  }) {
    final style = categoryVisualFor(category);
    final newItem = ProductItem(
      id: 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      category: category,
      price: price,
      stock: stock,
      unitLabel: unitLabel.trim().isEmpty ? 'pc' : unitLabel.trim(),
      icon: style.icon,
      badgeColor: style.bg,
      iconColor: style.fg,
      barcode: barcode?.trim().isEmpty ?? true ? null : barcode!.trim(),
      imageUrl: imageUrl?.trim().isEmpty ?? true ? null : imageUrl!.trim(),
      imageBytes: imageBytes,
    );
    _products = [newItem, ..._products];
    _persistActiveStore();
    notifyListeners();
  }

  void updateProduct({
    required String productId,
    required String name,
    required ProductCategory category,
    required double price,
    required int stock,
    String? barcode,
    String? imageUrl,
    Uint8List? imageBytes,
    bool clearImage = false,
  }) {
    final style = categoryVisualFor(category);
    _products = _products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(
        name: name.trim(),
        category: category,
        price: price,
        stock: stock,
        icon: style.icon,
        badgeColor: style.bg,
        iconColor: style.fg,
        barcode: barcode?.trim().isEmpty ?? true ? null : barcode!.trim(),
        clearBarcode: barcode == null || barcode.trim().isEmpty,
        imageUrl: clearImage ? null : imageUrl,
        clearImageUrl: clearImage || imageUrl == null || imageUrl.trim().isEmpty,
        imageBytes: clearImage ? null : imageBytes,
        clearImageBytes: clearImage || imageBytes == null,
      );
    }).toList();
    _persistActiveStore();
    notifyListeners();
  }

  ({ProductItem item, int index})? deleteProduct(String productId) {
    final index = _products.indexWhere((p) => p.id == productId);
    if (index == -1) return null;
    final removed = _products[index];
    final next = [..._products]..removeAt(index);
    _products = next;
    _persistActiveStore(
      allowEmptyProducts: next.isEmpty,
      deletedProductIds: [productId],
    );
    notifyListeners();
    return (item: removed, index: index);
  }

  void restoreProduct(ProductItem item, int index) {
    final next = [..._products];
    final safeIndex = index.clamp(0, next.length);
    next.insert(safeIndex, item);
    _products = next;
    _persistActiveStore();
    notifyListeners();
  }

  void restockProduct(String productId, int delta) {
    _products = _products.map((p) {
      if (p.id != productId) return p;
      return p.copyWith(stock: (p.stock + delta).clamp(0, 99999));
    }).toList();
    _persistActiveStore();
    notifyListeners();
  }

  // --- Billing & Khata ---
  BillReceipt recordBill({
    required List<CartItem> items,
    required PaymentMethod paymentMethod,
    String? khataCustomerId,
    double? cashReceived,
    String? customerWhatsapp,
    double? khataPaidNow,
    PaymentMethod? khataPaidNowMethod,
  }) {
    final now = DateTime.now();
    final nowLabel = _formatTime(now);
    final subtotal = items.fold<double>(0, (sum, item) => sum + item.lineTotal);
    const gstAmount = 0.0; // Prices shown inclusive on retail Kirana bills
    final grandTotal = subtotal + gstAmount;
    final totalQty = items.fold<int>(0, (sum, item) => sum + item.quantity);
    final billNo = 'KP-${_monthlyBills + 1}';

    final clampedPaidNow = paymentMethod == PaymentMethod.khata
        ? (khataPaidNow ?? 0).clamp(0.0, grandTotal)
        : 0.0;
    final effectivePaidNowMethod =
        paymentMethod == PaymentMethod.khata && clampedPaidNow > 0
            ? (khataPaidNowMethod == PaymentMethod.upi
                ? PaymentMethod.upi
                : PaymentMethod.cash)
            : null;
    final khataDueAdded = paymentMethod == PaymentMethod.khata
        ? (grandTotal - clampedPaidNow).clamp(0.0, grandTotal)
        : 0.0;

    String? customerName;
    if (paymentMethod == PaymentMethod.khata && khataCustomerId != null) {
      final entry = KhataEntry(
        id: 'ke_${now.millisecondsSinceEpoch}',
        type: KhataEntryType.sale,
        dateTime: now,
        billNumber: billNo,
        items: items
            .map(
              (c) => KhataLineItem(
                name: c.product.name,
                quantity: c.quantity,
                lineTotal: c.lineTotal,
              ),
            )
            .toList(),
        billTotal: grandTotal,
        paidNow: clampedPaidNow,
        paidMode: effectivePaidNowMethod,
        dueDelta: khataDueAdded,
      );

      _khataAccounts = _khataAccounts.map((acc) {
        if (acc.id != khataCustomerId) return acc;
        customerName = acc.name;
        return acc.copyWith(
          dueAmount: acc.dueAmount + khataDueAdded,
          lastUpdated: 'Just now',
          entries: [entry, ...acc.entries],
        );
      }).toList();
    }

    final timestamp = now.millisecondsSinceEpoch;
    final newSales = [
      for (var i = 0; i < items.length; i++)
        SaleRecord(
          id: 's_${timestamp}_$i',
          title: items[i].product.name,
          quantity: items[i].quantity,
          paymentMethod: paymentMethod,
          timeLabel: nowLabel,
          amount: items[i].lineTotal,
          icon: items[i].product.icon,
          badgeColor: items[i].product.badgeColor,
          iconColor: items[i].product.iconColor,
          customerName: customerName,
        ),
    ];
    _salesHistory = [...newSales, ..._salesHistory];

    final qtyByProductId = <String, int>{};
    for (final item in items) {
      qtyByProductId[item.product.id] =
          (qtyByProductId[item.product.id] ?? 0) + item.quantity;
    }

    _products = _products.map((p) {
      final sold = qtyByProductId[p.id];
      if (sold == null) return p;
      return p.copyWith(stock: (p.stock - sold).clamp(0, 99999));
    }).toList();

    _todaySales += grandTotal;
    _todayProductsSold += totalQty;
    _monthlyBills += 1;

    if (paymentMethod == PaymentMethod.upi) {
      _todayUpiSales += grandTotal;
      _totalEarning += grandTotal;
      _monthWeek4Extra += grandTotal;
    } else if (paymentMethod == PaymentMethod.cash) {
      _todayCashSales += grandTotal;
      _totalEarning += grandTotal;
      _monthWeek4Extra += grandTotal;
    } else if (clampedPaidNow > 0) {
      // Split / half payment collected now goes straight to cash/UPI & earnings!
      if (effectivePaidNowMethod == PaymentMethod.upi) {
        _todayUpiSales += clampedPaidNow;
      } else {
        _todayCashSales += clampedPaidNow;
      }
      _totalEarning += clampedPaidNow;
      _monthWeek4Extra += clampedPaidNow;
    }

    final receipt = BillReceipt(
      billNumber: billNo,
      storeName: storeName,
      storeAddress: storeAddress,
      storePhone: storePhone,
      upiId: upiId,
      issuedAt: now,
      items: List.unmodifiable(items),
      subtotal: subtotal,
      gstAmount: gstAmount,
      grandTotal: grandTotal,
      paymentMethod: paymentMethod,
      cashReceived: paymentMethod == PaymentMethod.cash ? cashReceived : null,
      changeAmount: paymentMethod == PaymentMethod.cash && cashReceived != null
          ? (cashReceived - grandTotal).clamp(0.0, double.infinity)
          : null,
      customerName: customerName,
      customerWhatsapp: customerWhatsapp?.trim().isEmpty ?? true
          ? null
          : customerWhatsapp!.trim(),
      paidNow: paymentMethod == PaymentMethod.khata && clampedPaidNow > 0
          ? clampedPaidNow
          : null,
      paidNowMethod: effectivePaidNowMethod,
      khataDueAdded: paymentMethod == PaymentMethod.khata ? khataDueAdded : null,
    );

    _persistActiveStore();
    notifyListeners();
    return receipt;
  }

  void recordSale({
    required ProductItem product,
    required int quantity,
    required PaymentMethod paymentMethod,
    String? khataCustomerId,
  }) {
    recordBill(
      items: [CartItem(product: product, quantity: quantity)],
      paymentMethod: paymentMethod,
      khataCustomerId: khataCustomerId,
    );
  }

  void recordKhataPayment(
    String accountId,
    double amount, {
    PaymentMethod mode = PaymentMethod.upi,
  }) {
    if (amount <= 0) return;
    final now = DateTime.now();
    final paymentEntry = KhataEntry(
      id: 'ke_${now.millisecondsSinceEpoch}',
      type: KhataEntryType.payment,
      dateTime: now,
      billTotal: 0,
      paidNow: amount,
      paidMode: mode == PaymentMethod.cash ? PaymentMethod.cash : PaymentMethod.upi,
      dueDelta: -amount,
      note: 'Payment received',
    );
    _khataAccounts = _khataAccounts.map((acc) {
      if (acc.id != accountId) return acc;
      final remaining = (acc.dueAmount - amount).clamp(0.0, double.infinity);
      return acc.copyWith(
        dueAmount: remaining,
        lastUpdated: 'Paid just now',
        entries: [paymentEntry, ...acc.entries],
      );
    }).toList();
    _todaySales += amount;
    if (mode == PaymentMethod.cash) {
      _todayCashSales += amount;
    } else {
      _todayUpiSales += amount;
    }
    _totalEarning += amount;
    _monthWeek4Extra += amount;
    _persistActiveStore();
    notifyListeners();
  }

  KhataAccount addKhataCustomer({
    required String name,
    required String phone,
    double openingDue = 0,
  }) {
    final account = KhataAccount(
      id: 'k_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      phone: phone.trim(),
      dueAmount: openingDue,
      lastUpdated: 'Added today',
    );
    _khataAccounts = [account, ..._khataAccounts];
    _persistActiveStore();
    notifyListeners();
    return account;
  }

  void updateKhataCustomer({
    required String accountId,
    required String name,
    required String phone,
  }) {
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    if (trimmedName.isEmpty) return;
    _khataAccounts = _khataAccounts.map((acc) {
      if (acc.id != accountId) return acc;
      return acc.copyWith(name: trimmedName, phone: trimmedPhone);
    }).toList();
    _persistActiveStore();
    notifyListeners();
  }

  ({KhataAccount account, int index})? deleteKhataCustomer(String accountId) {
    final index = _khataAccounts.indexWhere((a) => a.id == accountId);
    if (index == -1) return null;
    final removed = _khataAccounts[index];
    final next = [..._khataAccounts]..removeAt(index);
    _khataAccounts = next;
    _persistActiveStore(
      allowEmptyKhata: next.isEmpty,
      deletedKhataIds: [accountId],
    );
    notifyListeners();
    return (account: removed, index: index);
  }

  void restoreKhataCustomer(KhataAccount account, int index) {
    final next = [..._khataAccounts];
    final safeIndex = index.clamp(0, next.length);
    next.insert(safeIndex, account);
    _khataAccounts = next;
    _persistActiveStore();
    notifyListeners();
  }

  String _formatTime(DateTime dt) {
    final hour24 = dt.hour;
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = hour24 >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  void _seedStores() {
    final now = DateTime.now();
    _stores = [
      KiranaStore(
        id: 'store_kiran',
        storeName: "Kiran's POS",
        ownerName: 'Kiran Sharma',
        phone: '+91 98204 51234',
        email: 'kiran@pos.in',
        password: '1234',
        address: 'Shop 12, Main Market, Sector 4',
        upiId: 'kiranspos@upi',
        plan: StorePlan.pro,
        isActive: true,
        expiresAt: now.add(const Duration(days: 42)),
        totalSales: 142500,
        totalBills: 1284,
        productCount: 640,
      ),
      KiranaStore(
        id: 'store_gupta',
        storeName: 'Gupta General Store',
        ownerName: 'Rajesh Gupta',
        phone: '+91 98110 77821',
        email: 'gupta@pos.in',
        password: '1234',
        address: 'Near Bus Stand, Civil Lines',
        upiId: 'guptastore@upi',
        plan: StorePlan.growth,
        isActive: true,
        expiresAt: now.add(const Duration(days: 5)),
        totalSales: 68400,
        totalBills: 592,
        productCount: 280,
      ),
      KiranaStore(
        id: 'store_balaji',
        storeName: 'Balaji Super Mart',
        ownerName: 'Suresh Patel',
        phone: '+91 97254 30119',
        email: 'balaji@pos.in',
        password: '1234',
        address: 'MG Road, Station Chowk',
        upiId: 'balajimart@upi',
        plan: StorePlan.starter,
        isActive: true,
        expiresAt: now.add(const Duration(days: 19)),
        totalSales: 39200,
        totalBills: 318,
        productCount: 145,
      ),
    ];
  }

  void _seedEmptyStoreData() {
    _todaySales = 0;
    _todayProductsSold = 0;
    _todayUpiSales = 0;
    _todayCashSales = 0;
    _monthlyBills = 0;
    _totalEarning = 0;
    _monthWeek4Extra = 0;
    _products = [];
    _salesHistory = [];
    _khataAccounts = [];
    _notifications = const [];
  }

  void _seedDefaultStoreData() {
    _todaySales = 4820.00;
    _todayProductsSold = 42;
    _todayUpiSales = 2900.00;
    _todayCashSales = 1920.00;
    _monthlyBills = 1284;
    _totalEarning = 142500;
    _monthWeek4Extra = 0;

    // Clean catalog: zero hardcoded dummy products — only user-added products show!
    _products = [];

    _salesHistory = const [
      SaleRecord(
        id: 's1',
        title: 'Aashirvaad Atta 5kg',
        quantity: 2,
        paymentMethod: PaymentMethod.upi,
        timeLabel: '10:42 AM',
        amount: 490.00,
        icon: Icons.shopping_bag_outlined,
        badgeColor: Color(0xFFDCF5EA),
        iconColor: Color(0xFF0A7854),
      ),
      SaleRecord(
        id: 's2',
        title: 'Fortune Sunlite Oil 1L',
        quantity: 3,
        paymentMethod: PaymentMethod.cash,
        timeLabel: '10:18 AM',
        amount: 435.00,
        icon: Icons.water_drop_outlined,
        badgeColor: Color(0xFFE6F2FE),
        iconColor: Color(0xFF1E70B8),
      ),
      SaleRecord(
        id: 's3',
        title: 'Tata Tea Gold 500g',
        quantity: 1,
        paymentMethod: PaymentMethod.upi,
        timeLabel: '09:55 AM',
        amount: 285.00,
        icon: Icons.local_cafe_outlined,
        badgeColor: Color(0xFFDCF5EA),
        iconColor: Color(0xFF0A7854),
      ),
      SaleRecord(
        id: 's4',
        title: 'Amul Taaza Milk 1L',
        quantity: 4,
        paymentMethod: PaymentMethod.cash,
        timeLabel: '09:20 AM',
        amount: 268.00,
        icon: Icons.local_drink_outlined,
        badgeColor: Color(0xFFFDF1E1),
        iconColor: Color(0xFFC07820),
      ),
      SaleRecord(
        id: 's5',
        title: 'India Gate Basmati 1kg',
        quantity: 2,
        paymentMethod: PaymentMethod.upi,
        timeLabel: '08:50 AM',
        amount: 236.00,
        icon: Icons.shopping_bag_outlined,
        badgeColor: Color(0xFFDCF5EA),
        iconColor: Color(0xFF0A7854),
      ),
    ];

    final now = DateTime.now();
    _khataAccounts = [
      KhataAccount(
        id: 'k1',
        name: 'Ramesh Verma',
        phone: '+91 98112 34098',
        dueAmount: 3200,
        lastUpdated: '2 days ago',
        entries: [
          KhataEntry(
            id: 'ke_r1',
            type: KhataEntryType.sale,
            dateTime: now.subtract(const Duration(days: 2, hours: 3)),
            billNumber: 'KP-1271',
            items: const [
              KhataLineItem(
                name: 'Aashirvaad Atta 5kg',
                quantity: 4,
                lineTotal: 980,
              ),
              KhataLineItem(
                name: 'Fortune Sunlite Oil 1L',
                quantity: 6,
                lineTotal: 870,
              ),
              KhataLineItem(
                name: 'India Gate Basmati 1kg',
                quantity: 5,
                lineTotal: 590,
              ),
            ],
            billTotal: 2440,
            paidNow: 1000,
            paidMode: PaymentMethod.cash,
            dueDelta: 1440,
          ),
          KhataEntry(
            id: 'ke_r2',
            type: KhataEntryType.sale,
            dateTime: now.subtract(const Duration(days: 6, hours: 5)),
            billNumber: 'KP-1244',
            items: const [
              KhataLineItem(
                name: 'Tata Tea Gold 500g',
                quantity: 4,
                lineTotal: 1140,
              ),
              KhataLineItem(
                name: 'Amul Taaza Milk 1L',
                quantity: 9,
                lineTotal: 620,
              ),
            ],
            billTotal: 1760,
            paidNow: 0,
            dueDelta: 1760,
          ),
        ],
      ),
      KhataAccount(
        id: 'k2',
        name: 'Sunita Devi',
        phone: '+91 97165 44120',
        dueAmount: 2450,
        lastUpdated: 'Yesterday',
        entries: [
          KhataEntry(
            id: 'ke_s1',
            type: KhataEntryType.sale,
            dateTime: now.subtract(const Duration(days: 1, hours: 4)),
            billNumber: 'KP-1279',
            items: const [
              KhataLineItem(
                name: 'Aashirvaad Atta 5kg',
                quantity: 4,
                lineTotal: 980,
              ),
              KhataLineItem(
                name: 'Tata Tea Gold 500g',
                quantity: 3,
                lineTotal: 855,
              ),
              KhataLineItem(
                name: 'Parle-G Family Pack',
                quantity: 3,
                lineTotal: 135,
              ),
            ],
            billTotal: 1970,
            paidNow: 500,
            paidMode: PaymentMethod.upi,
            dueDelta: 1470,
          ),
          KhataEntry(
            id: 'ke_s2',
            type: KhataEntryType.sale,
            dateTime: now.subtract(const Duration(days: 5, hours: 2)),
            billNumber: 'KP-1251',
            items: const [
              KhataLineItem(
                name: 'Fortune Sunlite Oil 1L',
                quantity: 4,
                lineTotal: 580,
              ),
              KhataLineItem(
                name: 'Amul Taaza Milk 1L',
                quantity: 6,
                lineTotal: 400,
              ),
            ],
            billTotal: 980,
            paidNow: 0,
            dueDelta: 980,
          ),
        ],
      ),
      KhataAccount(
        id: 'k3',
        name: 'Mohan Gupta',
        phone: '+91 98990 12786',
        dueAmount: 1850,
        lastUpdated: '4 days ago',
        entries: [
          KhataEntry(
            id: 'ke_m1',
            type: KhataEntryType.sale,
            dateTime: now.subtract(const Duration(days: 4, hours: 2)),
            billNumber: 'KP-1260',
            items: const [
              KhataLineItem(
                name: 'India Gate Basmati 1kg',
                quantity: 10,
                lineTotal: 1180,
              ),
              KhataLineItem(
                name: 'Amul Taaza Milk 1L',
                quantity: 10,
                lineTotal: 670,
              ),
            ],
            billTotal: 1850,
            paidNow: 0,
            dueDelta: 1850,
          ),
        ],
      ),
      KhataAccount(
        id: 'k4',
        name: 'Anita Joshi',
        phone: '+91 99581 77213',
        dueAmount: 950,
        lastUpdated: 'Today, 09:10 AM',
        entries: [
          KhataEntry(
            id: 'ke_a1',
            type: KhataEntryType.sale,
            dateTime: now.subtract(const Duration(hours: 4)),
            billNumber: 'KP-1283',
            items: const [
              KhataLineItem(
                name: 'Aashirvaad Atta 5kg',
                quantity: 2,
                lineTotal: 490,
              ),
              KhataLineItem(
                name: 'Fortune Sunlite Oil 1L',
                quantity: 4,
                lineTotal: 580,
              ),
              KhataLineItem(
                name: 'Parle-G Family Pack',
                quantity: 4,
                lineTotal: 180,
              ),
            ],
            billTotal: 1250,
            paidNow: 300,
            paidMode: PaymentMethod.upi,
            dueDelta: 950,
          ),
        ],
      ),
    ];

    _notifications = const [
      PosNotification(
        id: 'n1',
        title: 'Low stock alert',
        body: 'Fortune Sunlite Oil 1L has only 9 pouches left.',
        timeAgo: '14m ago',
        icon: Icons.warning_amber_rounded,
        badgeColor: Color(0xFFFDF1E1),
        iconColor: Color(0xFFC07820),
      ),
      PosNotification(
        id: 'n2',
        title: 'Khata payment due',
        body: 'Ramesh Verma has a pending balance of ₹3,200.',
        timeAgo: '2h ago',
        icon: Icons.menu_book_outlined,
        badgeColor: Color(0xFFE6F2FE),
        iconColor: Color(0xFF1E70B8),
      ),
      PosNotification(
        id: 'n3',
        title: 'Daily sales milestone',
        body: "Today's UPI collection crossed ₹2,900.",
        timeAgo: '3h ago',
        icon: Icons.trending_up_rounded,
        badgeColor: Color(0xFFDCF5EA),
        iconColor: Color(0xFF0A7854),
        isRead: true,
      ),
    ];
  }
}
