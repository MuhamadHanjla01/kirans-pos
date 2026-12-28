import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kiran_pos_app/app/admin_app.dart';
import 'package:kiran_pos_app/app/app.dart';
import 'package:kiran_pos_app/core/models/pos_models.dart';
import 'package:kiran_pos_app/core/services/saas_sync_service.dart';
import 'package:kiran_pos_app/core/state/pos_controller.dart';
import 'package:kiran_pos_app/core/theme/pos_theme.dart';
import 'package:kiran_pos_app/core/widgets/upi_qr_card.dart';
import 'package:kiran_pos_app/features/admin/presentation/super_admin_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSyncService extends SaasSyncService {
  int rev = 1;
  Map<String, dynamic> storeData = {};

  @override
  Future<int?> fetchStoreRevision(String storeId) async => rev;

  @override
  Future<StoreDataFetchResult> fetchStoreDataDetailed(String storeId) async {
    return StoreDataFetchResult(
      reachable: true,
      data: {...storeData, 'rev': rev},
    );
  }
}

Future<void> _addSampleProduct(
  WidgetTester tester, {
  required String name,
  required String price,
}) async {
  await tester.tap(find.text('Products').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add').first);
  await tester.pumpAndSettle();

  await tester.enterText(
    find.widgetWithText(TextField, 'Selling Price (₹) *'),
    price,
  );
  await tester.enterText(
    find.widgetWithText(TextField, 'Product Name *'),
    name,
  );
  await tester.tap(find.text('Add Product').last);
  await tester.pumpAndSettle();
  // Dismiss SnackBar so it doesn't cover the bottom nav / + FAB
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Store login hides demo creds, no Admin, has Help & Support',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(autoLoadPersistence: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Store Login'), findsOneWidget);
    expect(find.text('Login to Store'), findsOneWidget);
    expect(find.text('Super Admin'), findsNothing);
    expect(find.text('admin@kiransaas.in'), findsNothing);
    expect(find.text('Demo Store Account'), findsNothing);
    expect(find.text('kiran@pos.in'), findsNothing);
    expect(find.text('Help & Support'), findsOneWidget);

    await tester.tap(find.text('Help & Support'));
    await tester.pumpAndSettle();
    expect(find.text('Send to Support'), findsOneWidget);
  });

  testWidgets('Catalog starts completely clean with zero default products',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Products'));
    await tester.pumpAndSettle();

    expect(find.text('No products found'), findsOneWidget);
    expect(find.text('Aashirvaad Atta 5kg'), findsNothing);
  });

  testWidgets('Sidebar shows live plan expiry countdown timer', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Pro Plan Expires In'), findsOneWidget);
    expect(find.text('Themes'), findsOneWidget);
    expect(find.text('See all (20)'), findsOneWidget);
  });

  testWidgets('Checkout hides WhatsApp button when number is blank',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await _addSampleProduct(tester, name: 'Tata Salt 1kg', price: '28');

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tata Salt 1kg').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pay & Complete Bill'));
    await tester.pumpAndSettle();

    expect(find.text('Print Bill'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.textContaining('Share on WhatsApp'), findsNothing);
  });

  testWidgets('Checkout shows WhatsApp share button when number is provided',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await _addSampleProduct(tester, name: 'Sugar 1kg', price: '45');

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sugar 1kg').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Customer WhatsApp Number (optional)'),
      '9820451234',
    );
    await tester.tap(find.text('Pay & Complete Bill'));
    await tester.pumpAndSettle();

    expect(find.text('Share on WhatsApp (9820451234)'), findsOneWidget);
    expect(find.text('Print Bill'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('Separate Admin Website shows expiry alerts, creds & products',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranAdminApp(autoLoadPersistence: false),
    );
    await tester.pumpAndSettle();

    expect(find.text("Kiran's POS Admin"), findsOneWidget);
    await tester.tap(find.text('Login to Admin Portal'));
    await tester.pumpAndSettle();

    expect(find.text('Super Admin Panel'), findsOneWidget);
    expect(find.textContaining('Expiry Alert'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Gupta General Store'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Gupta General Store'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Balaji Super Mart'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Balaji Super Mart'), findsOneWidget);
    expect(find.text('Extend'), findsWidgets);
    expect(find.textContaining('Products ('), findsWidgets);
  });

  testWidgets('Products added appear in cards with Edit, Delete, and Undo',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await _addSampleProduct(tester, name: 'Maggi Pack', price: '14');
    expect(find.text('Maggi Pack'), findsOneWidget);
    expect(find.text('₹14'), findsOneWidget);

    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '14'), '15');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('₹15'), findsOneWidget);

    await tester.tap(find.text('Delete').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Maggi Pack'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Maggi Pack'), findsOneWidget);
  });

  testWidgets('Split half payment in Khata updates receipt & customer ledger',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await _addSampleProduct(tester, name: 'Rice 5kg', price: '245');
    await _addSampleProduct(tester, name: 'Oil 1L', price: '145');

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rice 5kg').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oil 1L').first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Khata'));
    await tester.pumpAndSettle();

    expect(find.text('Half / Partial Payment Now (optional)'), findsOneWidget);
    await tester.tap(find.text('Half (₹195)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pay & Complete Bill'));
    await tester.pumpAndSettle();

    expect(find.text('Paid Now (Cash)'), findsOneWidget);
    expect(find.text('Added to Khata Due'), findsOneWidget);
    expect(find.text('₹195.00'), findsNWidgets(2));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Khata'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ramesh Verma'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Send Statement on WhatsApp'), findsOneWidget);
    expect(find.textContaining('Date-wise Products & Payments'), findsOneWidget);
    expect(find.textContaining('Sale · KP-1285'), findsOneWidget);
  });

  test('Added products persist strictly with no default products restored',
      () async {
    final first = PosController(autoLoadPersistence: false);
    expect(first.products, isEmpty);

    first.addProduct(
      name: 'Tata Salt 1kg',
      category: ProductCategory.staples,
      price: 28,
      stock: 50,
      unitLabel: 'pack',
      barcode: '8904043901015',
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final second = PosController(autoLoadPersistence: false);
    await second.loadPersistedState();

    expect(second.products.length, 1);
    expect(second.products.first.name, 'Tata Salt 1kg');
    expect(second.totalProducts, 1);
  });

  test('Auth session persists across PosController refresh until logout',
      () async {
    final first = PosController(autoLoadPersistence: false);
    final err = first.loginStore(emailOrPhone: 'kiran@pos.in', password: '1234');
    expect(err, isNull);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final refreshed = PosController(autoLoadPersistence: false);
    await refreshed.loadPersistedState();
    expect(refreshed.currentRole, UserRole.storeOwner);
    expect(refreshed.activeStoreId, 'store_kiran');

    refreshed.logout();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final afterLogout = PosController(autoLoadPersistence: false);
    await afterLogout.loadPersistedState();
    expect(afterLogout.currentRole, isNull);
  });

  test('Products remain visible after logout and logging back in', () async {
    final controller = PosController(autoLoadPersistence: false);
    expect(
      controller.loginStore(emailOrPhone: 'kiran@pos.in', password: '1234'),
      isNull,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    controller.addProduct(
      name: 'Notebook',
      category: ProductCategory.staples,
      price: 65,
      stock: 10,
      unitLabel: 'pc',
      barcode: '8902442242814',
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));

    controller.logout();
    expect(controller.currentRole, isNull);

    expect(
      controller.loginStore(emailOrPhone: 'kiran@pos.in', password: '1234'),
      isNull,
    );
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(controller.products.length, 1);
    expect(controller.products.first.name, 'Notebook');
    expect(controller.totalProducts, 1);
  });

  testWidgets('Khata supports editing customer number/name and removing with Undo',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Khata'));
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Verma'), findsOneWidget);

    // Edit via 3-dot menu on list tile
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Customer'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Customer Name'),
      'Ramesh Kumar',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Phone / WhatsApp Number'),
      '9876543210',
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Ramesh Kumar'), findsOneWidget);
    expect(find.textContaining('9876543210'), findsOneWidget);

    // Remove via Detail screen with confirmation + Undo
    await tester.tap(find.text('Ramesh Kumar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(find.text('Ramesh Kumar'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Kumar'), findsOneWidget);
  });

  test('Realtime sync automatically updates Khata when server rev advances',
      () async {
    final fakeSync = _FakeSyncService()
      ..rev = 2
      ..storeData = {
        'products': <Map<String, dynamic>>[],
        'khataAccounts': [
          {
            'id': 'k_live',
            'name': 'Live Customer',
            'phone': '9998887776',
            'dueAmount': 750,
            'lastUpdated': 'Just now',
            'entries': <Map<String, dynamic>>[],
          },
        ],
      };

    final controller = PosController(
      syncService: fakeSync,
      initialRole: UserRole.storeOwner,
      autoLoadPersistence: false,
    );

    final updated = await controller.checkForRemoteUpdate();
    expect(updated, isTrue);
    expect(controller.khataAccounts.length, 1);
    expect(controller.khataAccounts.first.name, 'Live Customer');
    expect(controller.totalDues, 750);

    // Same rev should skip redundant fetch
    expect(await controller.checkForRemoteUpdate(), isFalse);

    // Server rev advances (e.g. another phone edits number & collects payment)
    fakeSync
      ..rev = 3
      ..storeData = {
        'products': <Map<String, dynamic>>[],
        'khataAccounts': [
          {
            'id': 'k_live',
            'name': 'Live Customer Updated',
            'phone': '9112233445',
            'dueAmount': 250,
            'lastUpdated': 'Just now',
            'entries': <Map<String, dynamic>>[],
          },
        ],
      };

    expect(await controller.checkForRemoteUpdate(), isTrue);
    expect(controller.khataAccounts.first.name, 'Live Customer Updated');
    expect(controller.khataAccounts.first.phone, '9112233445');
    expect(controller.totalDues, 250);
  });

  testWidgets('Khata checkout auto-fills WhatsApp and allows New Customer',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    await _addSampleProduct(tester, name: 'Tea 250g', price: '120');

    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tea 250g').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Khata'));
    await tester.pumpAndSettle();

    // Existing customer's saved phone auto-fills immediately
    expect(find.text('+91 98112 34098'), findsOneWidget);
    expect(find.text('Auto-filled from Khata (editable)'), findsOneWidget);

    // Switch to New Customer inline and complete bill
    await tester.tap(find.text('New Customer'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'New Customer Name *'),
      'Sohan Lal',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Customer WhatsApp / Phone Number'),
      '9876501234',
    );
    await tester.tap(find.text('Pay & Complete Bill'));
    await tester.pumpAndSettle();

    expect(find.text('Share on WhatsApp (9876501234)'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Khata'));
    await tester.pumpAndSettle();
    expect(find.text('Sohan Lal'), findsOneWidget);
    expect(find.textContaining('9876501234'), findsOneWidget);
  });

  testWidgets('Custom UPI ID in Profile updates dynamic UPI QR in Checkout',
      (tester) async {
    final uri = buildUpiPaymentUri(
      upiId: 'mykirana@okaxis',
      payeeName: "Kiran's POS",
      amount: 245.5,
      note: 'Bill 101',
    );
    expect(
      uri,
      "upi://pay?pa=mykirana%40okaxis&pn=Kiran's%20POS&am=245.50&cu=INR&tn=Bill%20101",
    );

    await tester.binding.setSurfaceSize(const Size(390, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const KiranPosApp(
        initialRole: UserRole.storeOwner,
        autoLoadPersistence: false,
      ),
    );
    await tester.pumpAndSettle();

    // Update UPI ID inside Profile
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UPI ID'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'UPI ID'),
      'sharma@ybl',
    );
    await tester.tap(find.text('Save UPI ID'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sharma@ybl'), findsWidgets);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Add product & open Checkout -> dynamic UPI QR shows sharma@ybl
    await _addSampleProduct(tester, name: 'Dal 1kg', price: '160');
    await tester.tap(find.byIcon(Icons.add_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dal 1kg').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();

    expect(find.text('Scan & Pay via UPI'), findsOneWidget);
    expect(find.text('sharma@ybl'), findsOneWidget);
    expect(find.text('₹160.00'), findsWidgets);
  });

  testWidgets('Admin dashboard opens store details, support chat, and 20 themes',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = PosController(
      initialRole: UserRole.superAdmin,
      autoLoadPersistence: false,
    );
    await controller.submitSupportTicket(
      senderName: 'Kiran Sharma',
      contact: 'kiran@pos.in',
      message: 'Printer is not connecting today.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosThemeData(controller.theme),
        home: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Theme(
            data: buildPosThemeData(controller.theme),
            child: SuperAdminScreen(controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Support message card appears directly on dashboard
    expect(find.text('Help & Support Messages'), findsOneWidget);
    expect(find.text('Kiran Sharma'), findsWidgets);
    expect(find.text('New'), findsOneWidget);

    // Click support card -> opens chat box -> send reply -> resolve
    await tester.tap(find.text('Open Chat →'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Write a reply to customer...'),
      'Checking your printer setup now.',
    );
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Checking your printer setup now.'), findsOneWidget);
    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    // Click store card -> opens Store Detail dialog with Products & Support tabs
    await tester.tap(find.text("Kiran's POS").last);
    await tester.pumpAndSettle();
    expect(find.text('Overview & Plan'), findsOneWidget);
    expect(find.text('Store Login Credentials'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    // Open Themes (20) section in sidebar
    await tester.tap(find.text('Themes (20)'));
    await tester.pumpAndSettle();
    expect(find.text('Emerald Sage'), findsOneWidget);
    await tester.tap(find.text('Emerald Sage'));
    await tester.pumpAndSettle();
    expect(controller.theme.id, PosThemeId.emeraldSage);
  });
}
