import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hit_the_deck_manager/app/app_routes.dart';
import 'package:hit_the_deck_manager/app/app_shell.dart';
import 'package:hit_the_deck_manager/features/payments/application/payment_catalog.dart';
import 'package:hit_the_deck_manager/features/authentication/domain/models/app_permissions.dart';
import 'package:hit_the_deck_manager/features/authentication/presentation/providers/app_permissions_provider.dart';

void main() {
  testWidgets('workflow routes use contextual header back buttons', (
    tester,
  ) async {
    final router = await _pump(tester);

    router.go(AppRoutes.buyInventory);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('inventoryWorkflowHeaderBackButton')),
      findsOneWidget,
    );

    router.go('/transactions/sale-1');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('transactionDetailHeaderBackButton')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('globalSearchHeaderButton')), findsNothing);
    expect(find.byKey(const Key('globalPaymentHeaderButton')), findsNothing);
    expect(find.byKey(const Key('globalSettingsHeaderButton')), findsNothing);

    await tester.tap(
      find.byKey(const Key('transactionDetailHeaderBackButton')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Transactions destination'), findsOneWidget);
  });

  testWidgets('secondary routes use centered contextual header', (
    tester,
  ) async {
    final router = await _pump(tester);

    for (final route in <String>[
      '/inventory/item-1/repairs/new',
      '/inventory/item-1/dispose',
      '/inventory/item-1/consignment/new',
      '/repairs/repair-1/edit',
      '/disposals/disposal-1/warranty-replacement',
      AppRoutes.createContact,
      '/contacts/contact-1',
      '/contacts/contact-1/edit',
      AppRoutes.inventoryLocations,
      AppRoutes.userAccess,
      AppRoutes.search,
      AppRoutes.inventoryScanner,
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('contextualHeaderBackButton')),
        findsOneWidget,
        reason: 'Expected contextual Back button for $route',
      );
      expect(find.byKey(const Key('globalSearchHeaderButton')), findsNothing);
      expect(find.byKey(const Key('globalSettingsHeaderButton')), findsNothing);
    }
  });

  testWidgets('pushed search returns to originating screen', (tester) async {
    final router = await _pump(tester);
    router.go(AppRoutes.contacts);
    await tester.pumpAndSettle();

    router.push(AppRoutes.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contextualHeaderBackButton')));
    await tester.pumpAndSettle();

    expect(find.text('Contacts destination'), findsOneWidget);
  });

  testWidgets('inventory edit returns to the existing detail screen', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.go(AppRoutes.inventory);
    await tester.pumpAndSettle();

    router.pushNamed(
      AppRouteNames.inventoryDetail,
      pathParameters: const {'itemId': 'item-1'},
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('inventoryDetailHeaderEditButton')));
    await tester.pumpAndSettle();
    expect(find.text('Edit destination'), findsOneWidget);

    await tester.tap(find.byKey(const Key('inventoryEditHeaderBackButton')));
    await tester.pumpAndSettle();
    expect(find.text('Detail destination'), findsOneWidget);
  });

  testWidgets('transaction-family details keep Transactions selected', (
    tester,
  ) async {
    final router = await _pump(tester);

    for (final route in <String>[
      '/deals/deal-1',
      '/trades/trade-1',
      '/repairs/repair-1',
      '/disposals/disposal-1',
      '/consignments/consignment-1',
    ]) {
      router.go(route);
      await tester.pumpAndSettle();

      final navigationBar = tester.widget<NavigationBar>(
        find.byType(NavigationBar),
      );
      expect(
        navigationBar.selectedIndex,
        2,
        reason: 'Expected Transactions to remain selected for $route',
      );
    }
  });

  testWidgets('horizontal swipes move between main destinations with bounds', (
    tester,
  ) async {
    await _pump(tester);

    final swipeArea = find.byKey(const Key('mainNavigationSwipeArea'));
    expect(find.text('Dashboard destination'), findsOneWidget);

    await tester.drag(swipeArea, const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard destination'), findsOneWidget);

    for (final destination in const [
      'Inventory destination',
      'Transactions destination',
      'Contacts destination',
      'Reports destination',
    ]) {
      await tester.drag(swipeArea, const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.text(destination), findsOneWidget);
    }

    await tester.drag(swipeArea, const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Reports destination'), findsOneWidget);

    await tester.drag(swipeArea, const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Contacts destination'), findsOneWidget);
  });

  testWidgets('system back gestures step toward Dashboard without exiting', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.go(AppRoutes.inventory);
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard destination'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard destination'), findsOneWidget);
  });

  testWidgets('payment header opens selector and returns to original screen', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.go(AppRoutes.inventory);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('globalPaymentHeaderButton')));
    await tester.pumpAndSettle();
    expect(find.text('Payment QR codes'), findsOneWidget);

    for (final method in ['zelle', 'cash_app', 'venmo']) {
      await tester.tap(find.byKey(Key('paymentMethod_$method')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('paymentQrDialog_$method')), findsOneWidget);
      expect(find.byKey(Key('paymentQrImage_$method')), findsOneWidget);
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Payment QR codes'), findsOneWidget);
    }

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Inventory destination'), findsOneWidget);
  });

  testWidgets('unverified payment settings never display cached QR codes', (
    tester,
  ) async {
    await _pump(
      tester,
      catalog: PaymentCatalog(overrides: const [], verified: false),
    );
    await tester.tap(find.byKey(const Key('globalPaymentHeaderButton')));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be verified'), findsOneWidget);
    expect(find.byKey(const Key('paymentMethod_zelle')), findsNothing);
  });

  testWidgets('payment selector includes new methods and omits disabled ones', (
    tester,
  ) async {
    await _pump(
      tester,
      catalog: PaymentCatalog(
        verified: true,
        overrides: [
          const PaymentMethod(
            id: 'zelle',
            name: 'Zelle',
            order: 0,
            enabled: false,
          ),
          PaymentMethod(
            id: 'paypal',
            name: 'PayPal',
            order: 3,
            qrBytes: Uint8List.fromList([1, 2, 3]),
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const Key('globalPaymentHeaderButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('paymentMethod_zelle')), findsNothing);
    expect(find.byKey(const Key('paymentMethod_paypal')), findsOneWidget);
  });

  testWidgets('header accommodates payment action on a narrow phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(tester);
    expect(find.byKey(const Key('globalPaymentHeaderButton')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('standard shell retains core navigation', (tester) async {
    await _pump(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byKey(const Key('globalSearchHeaderButton')), findsOneWidget);
    expect(find.byKey(const Key('globalSettingsHeaderButton')), findsOneWidget);
  });
}

Future<GoRouter> _pump(WidgetTester tester, {PaymentCatalog? catalog}) async {
  final router = GoRouter(
    initialLocation: AppRoutes.dashboard,
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          _r(AppRoutes.dashboard, 'Dashboard destination'),
          _r(AppRoutes.inventory, 'Inventory destination'),
          _r(AppRoutes.inventoryScanner, 'Scanner destination'),
          _r(AppRoutes.buyInventory, 'Buy destination'),
          _r(AppRoutes.sellInventory, 'Sell destination'),
          GoRoute(
            path: AppRoutes.inventoryDetail,
            name: AppRouteNames.inventoryDetail,
            builder: (c, s) => const Center(child: Text('Detail destination')),
          ),
          GoRoute(
            path: AppRoutes.inventoryEdit,
            name: AppRouteNames.inventoryEdit,
            builder: (c, s) => const Center(child: Text('Edit destination')),
          ),
          _r(AppRoutes.addRepair, 'Add repair destination'),
          _r(AppRoutes.disposeInventory, 'Dispose destination'),
          _r(AppRoutes.recordConsignment, 'Consignment destination'),
          _r(AppRoutes.warrantyReplacement, 'Warranty destination'),
          _r(AppRoutes.repairDetail, 'Repair detail destination'),
          _r(AppRoutes.editRepair, 'Edit repair destination'),
          _r(AppRoutes.tradeDetail, 'Trade detail destination'),
          _r(AppRoutes.disposalDetail, 'Disposal detail destination'),
          _r(AppRoutes.consignmentDetail, 'Consignment detail destination'),
          _r(AppRoutes.dealDetail, 'Deal detail destination'),
          GoRoute(
            path: AppRoutes.transactionDetail,
            name: AppRouteNames.transactionDetail,
            builder: (c, s) =>
                const Center(child: Text('Transaction detail destination')),
          ),
          _r(AppRoutes.transactions, 'Transactions destination'),
          _r(AppRoutes.contacts, 'Contacts destination'),
          _r(AppRoutes.createContact, 'Create contact destination'),
          _r(AppRoutes.contactDetail, 'Contact detail destination'),
          _r(AppRoutes.editContact, 'Edit contact destination'),
          _r(AppRoutes.reports, 'Reports destination'),
          _r(AppRoutes.search, 'Search destination'),
          _r(AppRoutes.settings, 'Settings destination'),
          _r(AppRoutes.inventoryLocations, 'Locations destination'),
          _r(AppRoutes.userAccess, 'User access destination'),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentAppPermissionsProvider.overrideWithValue(
          const AppPermissions.ownerOrAdmin(),
        ),
        paymentCatalogProvider.overrideWith(
          (ref) => Stream.value(
            catalog ?? PaymentCatalog(overrides: const [], verified: true),
          ),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

GoRoute _r(String path, String label) => GoRoute(
  path: path,
  builder: (c, s) => Center(child: Text(label)),
);
