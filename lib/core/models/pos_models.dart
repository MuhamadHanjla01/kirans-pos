import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

enum UserRole {
  storeOwner('store_owner'),
  superAdmin('super_admin');

  const UserRole(this.storageValue);
  final String storageValue;

  static UserRole? fromStorage(String? value) {
    for (final role in UserRole.values) {
      if (role.storageValue == value) return role;
    }
    return null;
  }
}

enum StorePlan {
  starter('Starter', 299),
  growth('Growth', 599),
  pro('Pro', 999);

  const StorePlan(this.label, this.monthlyPrice);
  final String label;
  final double monthlyPrice;

  static StorePlan fromName(String? value) {
    return StorePlan.values.firstWhere(
      (p) => p.name == value,
      orElse: () => StorePlan.starter,
    );
  }
}

enum PaymentMethod {
  upi('UPI'),
  cash('Cash'),
  khata('Khata');

  const PaymentMethod(this.label);
  final String label;

  static PaymentMethod fromName(String? value) {
    return PaymentMethod.values.firstWhere(
      (m) => m.name == value,
      orElse: () => PaymentMethod.upi,
    );
  }
}

enum SalesPeriod {
  months('Months'),
  years('Years');

  const SalesPeriod(this.label);
  final String label;
}

enum ProductCategory {
  all('All'),
  staples('Staples'),
  oils('Oils'),
  beverages('Beverages'),
  dairy('Dairy'),
  snacks('Snacks');

  const ProductCategory(this.label);
  final String label;

  static ProductCategory fromName(String? value) {
    return ProductCategory.values.firstWhere(
      (c) => c.name == value,
      orElse: () => ProductCategory.staples,
    );
  }
}

({IconData icon, Color bg, Color fg}) categoryVisualFor(ProductCategory category) {
  return switch (category) {
    ProductCategory.staples => (
        icon: Icons.shopping_bag_outlined,
        bg: const Color(0xFFDCF5EA),
        fg: const Color(0xFF0A7854),
      ),
    ProductCategory.oils => (
        icon: Icons.water_drop_outlined,
        bg: const Color(0xFFE6F2FE),
        fg: const Color(0xFF1E70B8),
      ),
    ProductCategory.beverages => (
        icon: Icons.local_cafe_outlined,
        bg: const Color(0xFFDCF5EA),
        fg: const Color(0xFF0A7854),
      ),
    ProductCategory.dairy => (
        icon: Icons.local_drink_outlined,
        bg: const Color(0xFFFDF1E1),
        fg: const Color(0xFFC07820),
      ),
    _ => (
        icon: Icons.inventory_2_outlined,
        bg: const Color(0xFFEEF3F7),
        fg: const Color(0xFF3A4D56),
      ),
  };
}

@immutable
class KiranaStore {
  const KiranaStore({
    required this.id,
    required this.storeName,
    required this.ownerName,
    required this.phone,
    required this.email,
    required this.password,
    required this.address,
    required this.upiId,
    required this.plan,
    required this.isActive,
    required this.expiresAt,
    this.totalSales = 0,
    this.totalBills = 0,
    this.productCount = 0,
  });

  final String id;
  final String storeName;
  final String ownerName;
  final String phone;
  final String email;
  final String password;
  final String address;
  final String upiId;
  final StorePlan plan;
  final bool isActive;
  final DateTime expiresAt;
  final double totalSales;
  final int totalBills;
  final int productCount;

  int get daysRemaining =>
      expiresAt.difference(DateTime.now()).inDays.clamp(-999, 9999);
  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isExpiringSoon => isActive && !isExpired && daysRemaining <= 7;

  KiranaStore copyWith({
    String? storeName,
    String? ownerName,
    String? phone,
    String? email,
    String? password,
    String? address,
    String? upiId,
    StorePlan? plan,
    bool? isActive,
    DateTime? expiresAt,
    double? totalSales,
    int? totalBills,
    int? productCount,
  }) {
    return KiranaStore(
      id: id,
      storeName: storeName ?? this.storeName,
      ownerName: ownerName ?? this.ownerName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      password: password ?? this.password,
      address: address ?? this.address,
      upiId: upiId ?? this.upiId,
      plan: plan ?? this.plan,
      isActive: isActive ?? this.isActive,
      expiresAt: expiresAt ?? this.expiresAt,
      totalSales: totalSales ?? this.totalSales,
      totalBills: totalBills ?? this.totalBills,
      productCount: productCount ?? this.productCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'storeName': storeName,
        'ownerName': ownerName,
        'phone': phone,
        'email': email,
        'password': password,
        'address': address,
        'upiId': upiId,
        'plan': plan.name,
        'isActive': isActive,
        'expiresAt': expiresAt.toIso8601String(),
        'totalSales': totalSales,
        'totalBills': totalBills,
        'productCount': productCount,
      };

  factory KiranaStore.fromJson(Map<String, dynamic> json) => KiranaStore(
        id: json['id'] as String? ?? 'store_default',
        storeName: json['storeName'] as String? ?? "Kiran's POS",
        ownerName: json['ownerName'] as String? ?? 'Owner',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        password: json['password'] as String? ?? '1234',
        address: json['address'] as String? ?? '',
        upiId: json['upiId'] as String? ?? '',
        plan: StorePlan.fromName(json['plan'] as String?),
        isActive: json['isActive'] as bool? ?? true,
        expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? '') ??
            DateTime.now().add(const Duration(days: 30)),
        totalSales: (json['totalSales'] as num?)?.toDouble() ?? 0,
        totalBills: (json['totalBills'] as num?)?.toInt() ?? 0,
        productCount: (json['productCount'] as num?)?.toInt() ?? 0,
      );
}

@immutable
class ProductItem {
  const ProductItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    required this.unitLabel,
    required this.icon,
    required this.badgeColor,
    required this.iconColor,
    this.barcode,
    this.imageUrl,
    this.imageBytes,
  });

  final String id;
  final String name;
  final ProductCategory category;
  final double price;
  final int stock;
  final String unitLabel;
  final IconData icon;
  final Color badgeColor;
  final Color iconColor;
  final String? barcode;
  final String? imageUrl;
  final Uint8List? imageBytes;

  bool get isLowStock => stock <= 12;
  bool get hasImage =>
      (imageBytes != null && imageBytes!.isNotEmpty) ||
      (imageUrl != null && imageUrl!.trim().isNotEmpty);

  ProductItem copyWith({
    String? name,
    ProductCategory? category,
    double? price,
    int? stock,
    String? unitLabel,
    IconData? icon,
    Color? badgeColor,
    Color? iconColor,
    String? barcode,
    bool clearBarcode = false,
    String? imageUrl,
    bool clearImageUrl = false,
    Uint8List? imageBytes,
    bool clearImageBytes = false,
  }) {
    return ProductItem(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      unitLabel: unitLabel ?? this.unitLabel,
      icon: icon ?? this.icon,
      badgeColor: badgeColor ?? this.badgeColor,
      iconColor: iconColor ?? this.iconColor,
      barcode: clearBarcode ? null : (barcode ?? this.barcode),
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      imageBytes: clearImageBytes ? null : (imageBytes ?? this.imageBytes),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'price': price,
        'stock': stock,
        'unitLabel': unitLabel,
        'barcode': barcode,
        'imageUrl': imageUrl,
        'imageBase64':
            imageBytes != null && imageBytes!.isNotEmpty ? base64Encode(imageBytes!) : null,
      };

  factory ProductItem.fromJson(Map<String, dynamic> json) {
    final category = ProductCategory.fromName(json['category'] as String?);
    final style = categoryVisualFor(category);
    Uint8List? bytes;
    final b64 = json['imageBase64'] as String?;
    if (b64 != null && b64.isNotEmpty) {
      try {
        bytes = base64Decode(b64);
      } catch (_) {}
    }
    return ProductItem(
      id: json['id'] as String? ?? 'p_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Product',
      category: category,
      price: (json['price'] as num?)?.toDouble() ?? 0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      unitLabel: json['unitLabel'] as String? ?? 'pc',
      icon: style.icon,
      badgeColor: style.bg,
      iconColor: style.fg,
      barcode: json['barcode'] as String?,
      imageUrl: json['imageUrl'] as String?,
      imageBytes: bytes,
    );
  }
}

@immutable
class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
  });

  final ProductItem product;
  final int quantity;

  double get lineTotal => product.price * quantity;

  CartItem copyWith({int? quantity}) {
    return CartItem(
      product: product,
      quantity: quantity ?? this.quantity,
    );
  }
}

@immutable
class BillReceipt {
  const BillReceipt({
    required this.billNumber,
    required this.storeName,
    required this.storeAddress,
    required this.storePhone,
    required this.upiId,
    required this.issuedAt,
    required this.items,
    required this.subtotal,
    required this.gstAmount,
    required this.grandTotal,
    required this.paymentMethod,
    this.cashReceived,
    this.changeAmount,
    this.customerName,
    this.customerWhatsapp,
    this.paidNow,
    this.paidNowMethod,
    this.khataDueAdded,
  });

  final String billNumber;
  final String storeName;
  final String storeAddress;
  final String storePhone;
  final String upiId;
  final DateTime issuedAt;
  final List<CartItem> items;
  final double subtotal;
  final double gstAmount;
  final double grandTotal;
  final PaymentMethod paymentMethod;
  final double? cashReceived;
  final double? changeAmount;
  final String? customerName;
  final String? customerWhatsapp;
  final double? paidNow;
  final PaymentMethod? paidNowMethod;
  final double? khataDueAdded;

  bool get isSplitKhata =>
      paymentMethod == PaymentMethod.khata && (paidNow ?? 0) > 0;

  bool get hasWhatsappNumber {
    final digits = (customerWhatsapp ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10;
  }
}

@immutable
class SaleRecord {
  const SaleRecord({
    required this.id,
    required this.title,
    required this.quantity,
    required this.paymentMethod,
    required this.timeLabel,
    required this.amount,
    required this.icon,
    required this.badgeColor,
    required this.iconColor,
    this.customerName,
  });

  final String id;
  final String title;
  final int quantity;
  final PaymentMethod paymentMethod;
  final String timeLabel;
  final double amount;
  final IconData icon;
  final Color badgeColor;
  final Color iconColor;
  final String? customerName;

  String get quantityLabel => quantity == 1 ? '1 pc' : '$quantity pcs';

  String get subtitle => '$quantityLabel · ${paymentMethod.label} · $timeLabel';

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'quantity': quantity,
        'paymentMethod': paymentMethod.name,
        'timeLabel': timeLabel,
        'amount': amount,
        'customerName': customerName,
      };

  factory SaleRecord.fromJson(Map<String, dynamic> json) {
    final style = categoryVisualFor(ProductCategory.staples);
    return SaleRecord(
      id: json['id'] as String? ?? 's_${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Sale',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      paymentMethod: PaymentMethod.fromName(json['paymentMethod'] as String?),
      timeLabel: json['timeLabel'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      icon: style.icon,
      badgeColor: style.bg,
      iconColor: style.fg,
      customerName: json['customerName'] as String?,
    );
  }
}

enum KhataEntryType {
  sale,
  payment;

  static KhataEntryType fromName(String? value) {
    return KhataEntryType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => KhataEntryType.sale,
    );
  }
}

@immutable
class KhataLineItem {
  const KhataLineItem({
    required this.name,
    required this.quantity,
    required this.lineTotal,
  });

  final String name;
  final int quantity;
  final double lineTotal;

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantity': quantity,
        'lineTotal': lineTotal,
      };

  factory KhataLineItem.fromJson(Map<String, dynamic> json) => KhataLineItem(
        name: json['name'] as String? ?? 'Item',
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        lineTotal: (json['lineTotal'] as num?)?.toDouble() ?? 0,
      );
}

@immutable
class KhataEntry {
  const KhataEntry({
    required this.id,
    required this.type,
    required this.dateTime,
    required this.billTotal,
    required this.paidNow,
    required this.dueDelta,
    this.items = const [],
    this.paidMode,
    this.billNumber,
    this.note,
  });

  final String id;
  final KhataEntryType type;
  final DateTime dateTime;
  final List<KhataLineItem> items;
  final double billTotal;
  final double paidNow;
  final PaymentMethod? paidMode;
  final double dueDelta;
  final String? billNumber;
  final String? note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'dateTime': dateTime.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'billTotal': billTotal,
        'paidNow': paidNow,
        'paidMode': paidMode?.name,
        'dueDelta': dueDelta,
        'billNumber': billNumber,
        'note': note,
      };

  factory KhataEntry.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    final modeRaw = json['paidMode'] as String?;
    return KhataEntry(
      id: json['id'] as String? ?? 'ke_${DateTime.now().millisecondsSinceEpoch}',
      type: KhataEntryType.fromName(json['type'] as String?),
      dateTime: DateTime.tryParse(json['dateTime'] as String? ?? '') ??
          DateTime.now(),
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(KhataLineItem.fromJson)
          .toList(),
      billTotal: (json['billTotal'] as num?)?.toDouble() ?? 0,
      paidNow: (json['paidNow'] as num?)?.toDouble() ?? 0,
      paidMode: modeRaw == null ? null : PaymentMethod.fromName(modeRaw),
      dueDelta: (json['dueDelta'] as num?)?.toDouble() ?? 0,
      billNumber: json['billNumber'] as String?,
      note: json['note'] as String?,
    );
  }
}

@immutable
class KhataAccount {
  const KhataAccount({
    required this.id,
    required this.name,
    required this.phone,
    required this.dueAmount,
    required this.lastUpdated,
    this.entries = const [],
  });

  final String id;
  final String name;
  final String phone;
  final double dueAmount;
  final String lastUpdated;
  final List<KhataEntry> entries;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  KhataAccount copyWith({
    String? name,
    String? phone,
    double? dueAmount,
    String? lastUpdated,
    List<KhataEntry>? entries,
  }) {
    return KhataAccount(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      dueAmount: dueAmount ?? this.dueAmount,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      entries: entries ?? this.entries,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'phone': phone,
        'dueAmount': dueAmount,
        'lastUpdated': lastUpdated,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  factory KhataAccount.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'] as List<dynamic>? ?? const [];
    return KhataAccount(
      id: json['id'] as String? ?? 'k_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Customer',
      phone: json['phone'] as String? ?? '',
      dueAmount: (json['dueAmount'] as num?)?.toDouble() ?? 0,
      lastUpdated: json['lastUpdated'] as String? ?? '',
      entries: rawEntries
          .whereType<Map<String, dynamic>>()
          .map(KhataEntry.fromJson)
          .toList(),
    );
  }
}

@immutable
class ChartPoint {
  const ChartPoint({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;
}

@immutable
class ChartSeries {
  const ChartSeries({
    required this.points,
    required this.maxValue,
    required this.yTicks,
  });

  final List<ChartPoint> points;
  final double maxValue;
  final List<double> yTicks;
}

@immutable
class SupportReply {
  const SupportReply({
    required this.id,
    required this.sender,
    required this.text,
    required this.createdAt,
    this.isAdmin = true,
  });

  final String id;
  final String sender;
  final String text;
  final DateTime createdAt;
  final bool isAdmin;

  Map<String, dynamic> toJson() => {
        'id': id,
        'sender': sender,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'isAdmin': isAdmin,
      };

  factory SupportReply.fromJson(Map<String, dynamic> json) => SupportReply(
        id: json['id'] as String? ?? 'r_${DateTime.now().millisecondsSinceEpoch}',
        sender: json['sender'] as String? ?? 'Admin',
        text: json['text'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
        isAdmin: json['isAdmin'] as bool? ?? true,
      );
}

@immutable
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.senderName,
    required this.contact,
    required this.message,
    required this.createdAt,
    this.isResolved = false,
    this.replies = const [],
    this.lastUserMessageAt,
  });

  final String id;
  final String senderName;
  final String contact;
  final String message;
  final DateTime createdAt;
  final bool isResolved;
  final List<SupportReply> replies;
  final DateTime? lastUserMessageAt;

  DateTime get effectiveLastUserMessageAt => lastUserMessageAt ?? createdAt;
  DateTime get expiresAt =>
      effectiveLastUserMessageAt.add(const Duration(hours: 24));
  bool get isExpired => DateTime.now().isAfter(expiresAt);

  SupportTicket copyWith({
    bool? isResolved,
    List<SupportReply>? replies,
    DateTime? lastUserMessageAt,
  }) {
    return SupportTicket(
      id: id,
      senderName: senderName,
      contact: contact,
      message: message,
      createdAt: createdAt,
      isResolved: isResolved ?? this.isResolved,
      replies: replies ?? this.replies,
      lastUserMessageAt: lastUserMessageAt ?? this.lastUserMessageAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'contact': contact,
        'message': message,
        'createdAt': createdAt.toIso8601String(),
        'isResolved': isResolved,
        'replies': replies.map((r) => r.toJson()).toList(),
        'lastUserMessageAt': effectiveLastUserMessageAt.toIso8601String(),
      };

  factory SupportTicket.fromJson(Map<String, dynamic> json) {
    final rawReplies = json['replies'] as List<dynamic>? ?? const [];
    final created = DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.now();
    return SupportTicket(
      id: json['id'] as String? ?? 't_${DateTime.now().millisecondsSinceEpoch}',
      senderName: json['senderName'] as String? ?? 'Customer',
      contact: json['contact'] as String? ?? '',
      message: json['message'] as String? ?? '',
      createdAt: created,
      isResolved: json['isResolved'] as bool? ?? false,
      replies: rawReplies
          .whereType<Map>()
          .map((e) => SupportReply.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      lastUserMessageAt:
          DateTime.tryParse(json['lastUserMessageAt'] as String? ?? '') ??
              created,
    );
  }
}

@immutable
class PosNotification {
  const PosNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timeAgo,
    required this.icon,
    required this.badgeColor,
    required this.iconColor,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final String timeAgo;
  final IconData icon;
  final Color badgeColor;
  final Color iconColor;
  final bool isRead;

  PosNotification copyWith({bool? isRead}) {
    return PosNotification(
      id: id,
      title: title,
      body: body,
      timeAgo: timeAgo,
      icon: icon,
      badgeColor: badgeColor,
      iconColor: iconColor,
      isRead: isRead ?? this.isRead,
    );
  }
}
