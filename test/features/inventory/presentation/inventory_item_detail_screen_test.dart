import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hit_the_deck_manager/features/authentication/domain/models/app_permissions.dart';
import 'package:hit_the_deck_manager/features/authentication/presentation/providers/app_permissions_provider.dart';
import 'package:hit_the_deck_manager/app/app_routes.dart';
import 'package:hit_the_deck_manager/app/app_shell.dart';
import 'package:hit_the_deck_manager/features/inventory/data/repositories/in_memory_inventory_repository.dart';
import 'package:hit_the_deck_manager/features/inventory/domain/models/inventory_enums.dart';
import 'package:hit_the_deck_manager/features/inventory/domain/models/inventory_item.dart';
import 'package:hit_the_deck_manager/features/inventory/presentation/edit_inventory_screen.dart';
import 'package:hit_the_deck_manager/features/inventory/presentation/inventory_item_detail_screen.dart';
import 'package:hit_the_deck_manager/features/inventory/presentation/providers/inventory_providers.dart';
import 'package:hit_the_deck_manager/features/transactions/data/repositories/in_memory_transaction_repository.dart';
import 'package:hit_the_deck_manager/features/transactions/domain/models/sale_transaction.dart';
import 'package:hit_the_deck_manager/features/transactions/domain/models/transaction_enums.dart';
import 'package:hit_the_deck_manager/features/transactions/presentation/providers/transaction_providers.dart';
import 'package:hit_the_deck_manager/features/transactions/presentation/transaction_detail_screen.dart';
import 'package:hit_the_deck_manager/features/contacts/data/repositories/in_memory_contact_repository.dart';
import 'package:hit_the_deck_manager/features/contacts/domain/models/contact.dart';
import 'package:hit_the_deck_manager/features/contacts/presentation/contact_detail_screen.dart';
import 'package:hit_the_deck_manager/features/contacts/presentation/providers/contact_providers.dart';
import 'package:hit_the_deck_manager/features/transactions/presentation/add_repair_screen.dart';
import 'package:hit_the_deck_manager/features/transactions/domain/models/repair_transaction.dart';

void main() {
  Widget createTestApp({
    required InMemoryInventoryRepository repository,
    required String itemId,
  }) {
    final transactionRepository = InMemoryTransactionRepository();

    return ProviderScope(
      overrides: [
        inventoryRepositoryProvider.overrideWithValue(repository),
        transactionRepositoryProvider.overrideWithValue(transactionRepository),
      ],
      child: MaterialApp(
        home: Scaffold(body: InventoryItemDetailScreen(itemId: itemId)),
      ),
    );
  }

  testWidgets('displays all saved bat inventory details', (
    WidgetTester tester,
  ) async {
    final item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      condition: InventoryCondition.likeNew,
      status: InventoryStatus.available,
      purchaseDate: DateTime(2026, 8, 2),
      newValueCents: 49999,
      askingPriceCents: 32500,
      minimumPriceCents: 27500,
      lengthInches: 32,
      weightOunces: 29,
      drop: -3,
      certification: 'BBCOR',
      notes: 'Limited-edition bat.',
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'item-1'),
    );

    await tester.pumpAndSettle();

    expect(find.text('Combat Spec H1'), findsAtLeastNWidgets(1));
    expect(find.text('BAT-2608-0001'), findsAtLeastNWidgets(1));

    expect(find.byKey(const Key('inventoryItemQuickInfoGrid')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inventoryQuickInfoLabel-Category')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventoryQuickInfoValue-Category')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventoryQuickInfoLabel-Location')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventoryQuickInfoValue-Location')),
      findsOneWidget,
    );
    expect(find.text('Bat'), findsOneWidget);
    expect(find.text('Purchased'), findsAtLeastNWidgets(1));
    expect(
      find.byKey(const ValueKey('inventoryQuickInfoLabel-Acquired')),
      findsOneWidget,
    );
    expect(find.text('Like New'), findsAtLeastNWidgets(1));
    expect(find.text('Available'), findsAtLeastNWidgets(1));
    expect(find.text('08/02/2026'), findsOneWidget);

    expect(find.text('Additional Pricing'), findsOneWidget);
    expect(find.text(r'$200.00'), findsAtLeastNWidgets(1));
    final pricingSection = find.byKey(
      const Key('inventoryAdditionalPricingSection'),
    );
    await tester.ensureVisible(pricingSection);
    await tester.pumpAndSettle();
    await tester.tap(pricingSection);
    await tester.pumpAndSettle();
    expect(find.text(r'$499.99'), findsOneWidget);
    expect(find.text(r'$325'), findsOneWidget);
    expect(find.text('Asking Price'), findsAtLeastNWidgets(1));
    expect(find.text(r'$275.00'), findsOneWidget);
    expect(find.byKey(const Key('inventoryItemSummaryCard')), findsOneWidget);

    expect(
      find.byKey(const Key('inventoryItemEstimatedProfitMetric')),
      findsOneWidget,
    );
    expect(find.text(r'+$125'), findsOneWidget);
    expect(
      find.byKey(const Key('inventoryPrimaryPhotoPlaceholder')),
      findsOneWidget,
    );

    expect(find.textContaining('32"'), findsAtLeastNWidgets(1));
    expect(find.textContaining('29 oz'), findsAtLeastNWidgets(1));
    expect(find.textContaining('-3'), findsAtLeastNWidgets(1));
    expect(find.textContaining('BBCOR'), findsAtLeastNWidgets(1));
    expect(find.text('Limited-edition bat.'), findsOneWidget);
  });

  testWidgets('empty lower detail sections use compact presentation', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'compact-item',
      inventoryNumber: 'BAT-2608-0101',
      category: InventoryCategory.bat,
      brand: 'Easton',
      model: 'Hype Fire',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
    );
    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'compact-item'),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('inventoryAdditionalPricingSection')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('inventorySellerEmpty')), findsOneWidget);
    expect(
      find.byKey(const Key('inventoryRepairHistoryEmpty')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('inventoryDisposalHistoryEmpty')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('inventoryTradeHistoryEmpty')), findsOneWidget);
  });
  testWidgets('collapsed lower section titles remain visible', (
    WidgetTester tester,
  ) async {
    final item = InventoryItem(
      id: 'title-test-item',
      inventoryNumber: 'BAT-2608-0999',
      category: InventoryCategory.bat,
      brand: 'Rawlings',
      model: 'Icon',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
      newValueCents: 49900,
      askingPriceCents: 30000,
      minimumPriceCents: 18000,
      notes: 'Title visibility test note.',
    );
    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'title-test-item'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Additional Pricing'), findsOneWidget);
    expect(find.text('Seller'), findsOneWidget);
    expect(find.text('Repair History'), findsNothing);

    expect(
      find.byKey(const ValueKey('inventoryCollapsibleTitle-Notes')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey('inventoryCollapsibleTitle-Additional Pricing'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventoryStaticTitle-Seller')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventoryStaticTitle-Repair History')),
      findsNothing,
    );
  });
  testWidgets('expanded pricing labels remain visibly styled', (
    WidgetTester tester,
  ) async {
    final item = InventoryItem(
      id: 'pricing-label-test',
      inventoryNumber: 'BAT-2608-0998',
      category: InventoryCategory.bat,
      brand: 'Rawlings',
      model: 'Icon',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
      newValueCents: 49900,
      askingPriceCents: 30000,
      minimumPriceCents: 18000,
    );
    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'pricing-label-test'),
    );
    await tester.pumpAndSettle();

    final pricingSection = find.byKey(
      const Key('inventoryAdditionalPricingSection'),
    );
    await tester.ensureVisible(pricingSection);
    await tester.tap(pricingSection);
    await tester.pumpAndSettle();

    for (final label in const ['Price New', 'Asking Price', 'Min Price']) {
      final finder = find.byKey(ValueKey('inventoryExpandedFieldLabel-$label'));
      expect(finder, findsOneWidget);
      final text = tester.widget<Text>(finder);
      expect(text.style?.color, const Color(0xFF082A4A));
    }
  });

  testWidgets('primary actions remain fixed in one visible row', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'fixed-action-test',
      inventoryNumber: 'BAT-2608-0997',
      category: InventoryCategory.bat,
      brand: 'Rawlings',
      model: 'Icon',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
      status: InventoryStatus.available,
    );
    final repository = InMemoryInventoryRepository(initialItems: const [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'fixed-action-test'),
    );
    await tester.pumpAndSettle();

    final row = find.byKey(const Key('inventoryItemPrimaryActionRow'));
    final sell = find.byKey(const Key('inventoryItemSellButton'));
    final repair = find.byKey(const Key('inventoryItemAddRepairButton'));
    final status = find.byKey(const Key('inventoryItemStatusButton'));

    expect(row, findsOneWidget);
    expect(sell, findsOneWidget);
    expect(repair, findsOneWidget);
    expect(status, findsOneWidget);

    final sellRect = tester.getRect(sell);
    final repairRect = tester.getRect(repair);
    final statusRect = tester.getRect(status);

    expect((sellRect.center.dy - repairRect.center.dy).abs(), lessThan(2));
    expect((repairRect.center.dy - statusRect.center.dy).abs(), lessThan(2));

    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(sellRect.bottom, lessThanOrEqualTo(screenHeight));
    expect(repairRect.bottom, lessThanOrEqualTo(screenHeight));
    expect(statusRect.bottom, lessThanOrEqualTo(screenHeight));
  });
  testWidgets('quick-info QR action opens QR dialog', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'qr-item',
      inventoryNumber: 'BAT-2608-0099',
      category: InventoryCategory.bat,
      brand: 'Easton',
      model: 'Hype Fire',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
    );
    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'qr-item'),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('inventoryQuickInfoAction-QR Code')),
      findsOneWidget,
    );

    final qrAction = find.byKey(
      const ValueKey('inventoryQuickInfoAction-QR Code'),
    );
    await tester.ensureVisible(qrAction);
    await tester.pumpAndSettle();
    await tester.tap(qrAction);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('BAT-2608-0099'), findsAtLeastNWidgets(1));
  });
  testWidgets('displays saved helmet size', (WidgetTester tester) async {
    const item = InventoryItem(
      id: 'helmet-1',
      inventoryNumber: 'HLM-2608-0001',
      category: InventoryCategory.helmet,
      brand: 'Easton',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 8000,
      helmetSize: 'L/XL',
    );
    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'helmet-1'),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('L/XL'), findsAtLeastNWidgets(1));
  });

  testWidgets('ordinary User does not see inventory cost or profit', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'ordinary-user-item',
      inventoryNumber: 'BAT-2608-0200',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      askingPriceCents: 32500,
    );
    final repository = InMemoryInventoryRepository(initialItems: const [item]);
    final transactionRepository = InMemoryTransactionRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentAppPermissionsProvider.overrideWithValue(
            const AppPermissions.none(),
          ),
          inventoryRepositoryProvider.overrideWithValue(repository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: InventoryItemDetailScreen(itemId: 'ordinary-user-item'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(r'$325'), findsAtLeastNWidgets(1));
    expect(find.text('Acquisition Value'), findsNothing);
    expect(find.text('Total Cost'), findsNothing);
    expect(find.text('Est. Profit'), findsNothing);
    expect(find.text('True Cost'), findsNothing);
    expect(find.byKey(const Key('inventoryItemTotalCostMetric')), findsNothing);
    expect(
      find.byKey(const Key('inventoryItemEstimatedProfitMetric')),
      findsNothing,
    );
  });

  testWidgets('saved inventory photos open and swipe in the photo viewer', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-with-photos',
      inventoryNumber: 'BAT-2608-0099',
      category: InventoryCategory.bat,
      brand: 'Easton',
      model: 'Hype Fire',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
      photoUrls: [
        'https://example.invalid/primary.jpg',
        'https://example.invalid/secondary.jpg',
      ],
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'item-with-photos'),
    );

    await tester.pump();

    expect(find.text('Photos'), findsNothing);
    expect(find.byKey(const Key('inventoryPrimaryPhoto')), findsOneWidget);
    expect(find.byKey(const Key('inventoryPhotoThumbnail-1')), findsOneWidget);
    expect(find.byKey(const Key('inventoryPhotoCountLabel')), findsOneWidget);
    expect(find.text('2'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('inventoryItemStatusBadge')), findsOneWidget);
    expect(find.byKey(const Key('inventoryPhotoViewer')), findsNothing);
    final fullBleed = find.byKey(const Key('inventoryPrimaryPhotoFullBleed'));
    expect(fullBleed, findsOneWidget);
    final screenWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(tester.getSize(fullBleed).width, closeTo(screenWidth, 0.5));
    final thumbnailStrip = find.byKey(
      const Key('inventoryPhotoThumbnailStrip'),
    );
    expect(thumbnailStrip, findsOneWidget);
    expect(tester.getSize(thumbnailStrip).width, closeTo(screenWidth, 0.5));
    expect(tester.getTopLeft(thumbnailStrip).dx, closeTo(0, 0.5));
    final primaryBottom = tester.getBottomLeft(fullBleed).dy;
    final stripTop = tester.getTopLeft(thumbnailStrip).dy;
    expect(stripTop, closeTo(primaryBottom, 0.5));

    await tester.tap(
      find.byKey(const Key('inventoryPrimaryPhotoTapTarget')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryPhotoViewer')), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('inventoryPhotoViewerPageView')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 of 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('inventoryPhotoViewerCloseButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryPhotoViewer')), findsNothing);

    await tester.tap(
      find.byKey(const Key('inventoryPhotoThumbnailTapTarget-1')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryPhotoViewer')), findsOneWidget);
    expect(find.text('2 of 2'), findsOneWidget);
  });

  testWidgets('Sell Item opens a sale for the selected inventory item', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-sell-action',
      inventoryNumber: 'BAT-2608-0101',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      askingPriceCents: 32500,
      status: InventoryStatus.available,
    );
    final repository = InMemoryInventoryRepository(initialItems: const [item]);
    final transactionRepository = InMemoryTransactionRepository();

    final router = GoRouter(
      initialLocation: '/inventory/item-sell-action',
      routes: [
        GoRoute(
          path: AppRoutes.sellInventory,
          name: AppRouteNames.sellInventory,
          builder: (context, state) {
            final selectedItem = state.extra as InventoryItem?;
            return Scaffold(
              body: Text('Selling ${selectedItem?.inventoryNumber}'),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.inventoryDetail,
          name: AppRouteNames.inventoryDetail,
          builder: (context, state) {
            return Scaffold(
              body: InventoryItemDetailScreen(
                itemId: state.pathParameters['itemId']!,
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(repository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('inventoryItemPrimaryActions')),
      findsOneWidget,
    );
    final sellButton = find.byKey(const Key('inventoryItemSellButton'));
    expect(sellButton, findsOneWidget);

    await tester.ensureVisible(sellButton);
    await tester.pumpAndSettle();
    await tester.tap(sellButton);
    await tester.pumpAndSettle();

    expect(find.text('Selling BAT-2608-0101'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('inventoryItemPrimaryActions')),
      findsOneWidget,
    );
  });

  testWidgets('sold inventory does not display the Sell Item action', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'sold-item-actions',
      inventoryNumber: 'BAT-2608-0102',
      category: InventoryCategory.bat,
      brand: 'Combat',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );
    final repository = InMemoryInventoryRepository(initialItems: const [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'sold-item-actions'),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryItemSellButton')), findsNothing);
  });

  testWidgets('opens inventory QR code from the QR action', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-qr-123',
      inventoryNumber: 'BAT-2608-0100',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'item-qr-123'),
    );

    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('inventoryQuickInfoAction-QR Code')),
      findsOneWidget,
    );

    expect(find.byKey(const Key('inventoryQrCode')), findsNothing);

    final qrButton = find.byKey(
      const ValueKey('inventoryQuickInfoAction-QR Code'),
    );
    await tester.ensureVisible(qrButton);
    await tester.pumpAndSettle();
    await tester.tap(qrButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryQrDialog')), findsOneWidget);
    expect(find.byKey(const Key('inventoryQrCode')), findsOneWidget);

    expect(find.text('Inventory QR Code'), findsOneWidget);
    expect(find.text('BAT-2608-0100'), findsAtLeastNWidgets(1));
    expect(find.text('Combat Spec H1'), findsAtLeastNWidgets(1));

    expect(
      find.text('Scan this code to open this inventory item.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('inventoryPrintLabelButton')), findsOneWidget);
    expect(find.text('Print Label'), findsOneWidget);

    // A narrow phone must keep both print actions and Close on separate rows.
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(360, 760));
    await tester.pumpAndSettle();
    final portable = tester.getRect(
      find.byKey(const Key('inventoryPrintCplm10Button')),
    );
    final avery = tester.getRect(
      find.byKey(const Key('inventoryPrintLabelButton')),
    );
    final close = tester.getRect(
      find.byKey(const Key('inventoryQrCloseButton')),
    );
    expect(portable.bottom, lessThanOrEqualTo(avery.top));
    expect(avery.bottom, lessThanOrEqualTo(close.top));
    expect(portable.width, closeTo(avery.width, 1));
    expect(tester.takeException(), isNull);
  });
  testWidgets('Print Label opens Avery starting position selection', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-label-123',
      inventoryNumber: 'BAT-2608-0101',
      category: InventoryCategory.bat,
      brand: 'Easton',
      model: 'Hype Fire',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 10000,
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'item-label-123'),
    );

    await tester.pumpAndSettle();

    final qrButton = find.byKey(
      const ValueKey('inventoryQuickInfoAction-QR Code'),
    );
    await tester.ensureVisible(qrButton);
    await tester.pumpAndSettle();
    await tester.tap(qrButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryPrintLabelButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('inventoryPrintLabelButton')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('inventoryLabelPositionDialog')),
      findsOneWidget,
    );

    expect(find.text('Choose Label Position'), findsOneWidget);

    expect(
      find.text(
        'Select the first unused label position on the Avery 5366 sheet.',
      ),
      findsOneWidget,
    );

    expect(
      find.byKey(const Key('inventoryLabelPositionField')),
      findsOneWidget,
    );

    expect(find.text('Position 1'), findsOneWidget);

    expect(find.text('Avery 5366 has 30 labels per sheet.'), findsOneWidget);

    expect(
      find.byKey(const Key('inventoryLabelPositionCancelButton')),
      findsOneWidget,
    );

    expect(
      find.byKey(const Key('inventoryLabelPositionContinueButton')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('inventoryLabelPositionCancelButton')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('inventoryLabelPositionDialog')), findsNothing);

    expect(find.byKey(const Key('inventoryQrDialog')), findsOneWidget);
  });
  testWidgets('displays glove-specific inventory details', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-2',
      inventoryNumber: 'GLV-2608-0001',
      category: InventoryCategory.glove,
      brand: 'Rawlings',
      model: 'Heart of the Hide',
      acquisitionType: AcquisitionType.traded,
      acquisitionValueCents: 12500,
      gloveSizeInches: 11.5,
      handOrientation: 'Right Hand Throw',
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'item-2'),
    );

    await tester.pumpAndSettle();

    expect(find.text('Rawlings Heart of the Hide'), findsAtLeastNWidgets(1));
    expect(find.text('Glove'), findsOneWidget);
    expect(find.text('Traded'), findsOneWidget);
    expect(find.textContaining('11.5"'), findsAtLeastNWidgets(1));
    expect(find.textContaining('Right Hand Throw'), findsAtLeastNWidgets(1));

    expect(find.text('Bat Length'), findsNothing);
    expect(find.text('Bat Weight'), findsNothing);
    expect(find.text('Drop'), findsNothing);
  });

  testWidgets('displays not-found state for unknown item ID', (
    WidgetTester tester,
  ) async {
    final repository = InMemoryInventoryRepository();

    await tester.pumpWidget(
      createTestApp(repository: repository, itemId: 'missing-item'),
    );

    await tester.pumpAndSettle();

    expect(find.text('Inventory item not found.'), findsOneWidget);

    expect(
      find.text('The item may have been removed or is no longer available.'),
      findsOneWidget,
    );
  });
  testWidgets('Edit button opens a prefilled edit form', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      condition: InventoryCondition.likeNew,
      askingPriceCents: 32500,
      lengthInches: 32,
      weightOunces: 29,
      drop: -3,
      certification: 'BBCOR',
      notes: 'Original notes.',
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);
    addTearDown(repository.dispose);

    final router = GoRouter(
      initialLocation: '/inventory/item-1',
      routes: [
        ShellRoute(
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: AppRoutes.inventory,
              name: AppRouteNames.inventory,
              builder: (context, state) =>
                  const Scaffold(body: Text('Inventory destination')),
            ),
            GoRoute(
              path: AppRoutes.inventoryDetail,
              name: AppRouteNames.inventoryDetail,
              builder: (context, state) {
                return InventoryItemDetailScreen(
                  itemId: state.pathParameters['itemId']!,
                );
              },
            ),
            GoRoute(
              path: AppRoutes.inventoryEdit,
              name: AppRouteNames.inventoryEdit,
              builder: (context, state) {
                return EditInventoryScreen(
                  itemId: state.pathParameters['itemId']!,
                );
              },
            ),
            GoRoute(
              path: AppRoutes.search,
              name: AppRouteNames.search,
              builder: (context, state) =>
                  const Scaffold(body: Text('Search destination')),
            ),
            GoRoute(
              path: AppRoutes.settings,
              name: AppRouteNames.settings,
              builder: (context, state) =>
                  const Scaffold(body: Text('Settings destination')),
            ),
          ],
        ),
      ],
    );

    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [inventoryRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.pumpAndSettle();

    final editButton = find.byKey(const Key('inventoryDetailHeaderEditButton'));
    expect(editButton, findsOneWidget);

    await tester.tap(editButton);
    await tester.pumpAndSettle();

    expect(find.text('Edit Inventory'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    final brandField = tester.widget<TextFormField>(
      find.byKey(const Key('buyInventoryBrandField')),
    );
    final modelField = tester.widget<TextFormField>(
      find.byKey(const Key('buyInventoryModelField')),
    );
    final acquisitionValueField = tester.widget<TextFormField>(
      find.byKey(const Key('buyInventoryAcquisitionValueField')),
    );

    expect(brandField.initialValue, 'Combat');
    expect(modelField.initialValue, 'Spec H1');
    expect(acquisitionValueField.initialValue, '200.00');

    expect(find.byKey(const Key('buyInventoryLengthField')), findsOneWidget);
    expect(find.byKey(const Key('buyInventoryWeightField')), findsOneWidget);
    expect(find.byKey(const Key('buyInventoryDropField')), findsOneWidget);
  });
  testWidgets('changes and persists inventory status', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.available,
    );

    final repository = InMemoryInventoryRepository(initialItems: [item]);

    addTearDown(repository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [inventoryRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final statusButton = find.byKey(const Key('inventoryItemStatusButton'));

    expect(statusButton, findsOneWidget);
    expect(find.text('Available'), findsAtLeastNWidgets(1));

    await tester.ensureVisible(statusButton);
    await tester.pumpAndSettle();
    await tester.tap(statusButton);
    await tester.pumpAndSettle();

    expect(find.text('On Hold'), findsOneWidget);
    expect(find.text('Broken'), findsOneWidget);
    expect(find.text('Sold'), findsNothing);
    expect(find.text('Disposed'), findsOneWidget);
    expect(
      find.byKey(const Key('inventoryStatusCancelButton')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('inventoryStatusCurrentLabel')),
      findsOneWidget,
    );

    final cancelButton = find.byKey(const Key('inventoryStatusCancelButton'));
    await tester.ensureVisible(cancelButton);
    await tester.pumpAndSettle();
    await tester.tap(cancelButton);
    await tester.pumpAndSettle();
    expect(find.text('Change Status'), findsNothing);

    await tester.tap(statusButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('On Hold'));
    await tester.pumpAndSettle();

    expect(find.text('Inventory status changed to On Hold.'), findsOneWidget);

    final storedItem = await repository.getInventoryItem('item-1');

    expect(storedItem, isNotNull);
    expect(storedItem?.status, InventoryStatus.inactive);
    expect(storedItem?.id, item.id);
    expect(storedItem?.inventoryNumber, item.inventoryNumber);
    expect(storedItem?.brand, item.brand);
    expect(storedItem?.model, item.model);
  });
  testWidgets('sold item displays matching sale information', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final sale = SaleTransaction(
      id: 'sale-1',
      inventoryItemId: 'item-1',
      salePriceCents: 32500,
      saleDate: DateTime(2026, 8, 3),
      paymentMethod: PaymentMethod.venmo,
      notes: 'Sold during tournament.',
      acquisitionValueCents: 20000,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialSales: [sale],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sale Information'), findsOneWidget);
    expect(find.textContaining('08/03/2026'), findsOneWidget);
    expect(find.textContaining(r'$325'), findsOneWidget);
    expect(find.textContaining(r'+$125'), findsOneWidget);
    expect(find.text('Venmo'), findsNothing);
    expect(find.text('Sold during tournament.'), findsNothing);

    final saleSection = find.byKey(
      const Key('inventorySaleInformationSection'),
    );
    await tester.ensureVisible(saleSection);
    await tester.pumpAndSettle();
    await tester.tap(saleSection);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('inventoryItemViewTransactionButton')),
      findsOneWidget,
    );
  });
  testWidgets('available item does not display sale information', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.available,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sale Information'), findsNothing);

    expect(
      find.byKey(const Key('inventoryItemViewTransactionButton')),
      findsNothing,
    );
  });
  testWidgets('sold item without a sale displays warning', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sale Information'), findsOneWidget);

    expect(
      find.text(
        'This item is marked Sold, but no matching sale transaction was found.',
      ),
      findsOneWidget,
    );

    expect(
      find.byKey(const Key('inventoryItemViewTransactionButton')),
      findsNothing,
    );
  });
  testWidgets('View Transaction opens matching transaction details', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final sale = SaleTransaction(
      id: 'sale-1',
      inventoryItemId: 'item-1',
      salePriceCents: 32500,
      saleDate: DateTime(2026, 8, 3),
      paymentMethod: PaymentMethod.cash,
      notes: 'Navigation test sale.',
      acquisitionValueCents: 20000,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialSales: [sale],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    final router = GoRouter(
      initialLocation: '/inventory/item-1',
      routes: [
        GoRoute(
          path: AppRoutes.inventoryDetail,
          name: AppRouteNames.inventoryDetail,
          builder: (context, state) {
            return Scaffold(
              body: InventoryItemDetailScreen(
                itemId: state.pathParameters['itemId']!,
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.transactionDetail,
          name: AppRouteNames.transactionDetail,
          builder: (context, state) {
            return Scaffold(
              body: TransactionDetailScreen(
                transactionId: state.pathParameters['transactionId']!,
              ),
            );
          },
        ),
      ],
    );

    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.pumpAndSettle();

    final saleSection = find.byKey(
      const Key('inventorySaleInformationSection'),
    );
    await tester.ensureVisible(saleSection);
    await tester.pumpAndSettle();
    await tester.tap(saleSection);
    await tester.pumpAndSettle();

    final viewTransactionButton = find.byKey(
      const Key('inventoryItemViewTransactionButton'),
    );

    expect(viewTransactionButton, findsOneWidget);

    await tester.ensureVisible(viewTransactionButton);
    await tester.pumpAndSettle();

    await tester.tap(viewTransactionButton);
    await tester.pumpAndSettle();

    final transactionHero = find.byKey(const Key('saleTransactionItemHero'));
    expect(transactionHero, findsOneWidget);
    expect(
      find.byKey(const Key('saleTransactionDetailsSection')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: transactionHero,
        matching: find.text('BAT-2608-0001'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: transactionHero,
        matching: find.text('Combat Spec H1'),
      ),
      findsOneWidget,
    );
    expect(find.text('Navigation test sale.'), findsOneWidget);
  });
  testWidgets('item without a seller displays no seller linked', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final contactRepository = InMemoryContactRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(contactRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Seller'), findsOneWidget);
    expect(find.text('No seller linked'), findsOneWidget);

    expect(
      find.byKey(const Key('inventoryItemViewSellerButton')),
      findsNothing,
    );
  });
  testWidgets('linked seller information is displayed', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      sellerContactId: 'contact-1',
    );

    const seller = Contact(
      id: 'contact-1',
      name: 'Taylor Morgan',
      phone: '555-123-4567',
      email: 'taylor@example.com',
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final contactRepository = InMemoryContactRepository(
      initialContacts: const [seller],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(contactRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Seller'), findsOneWidget);
    final sellerTitleFinder = find.byKey(const Key('inventorySellerTitle'));
    expect(sellerTitleFinder, findsOneWidget);
    final sellerTitle = tester.widget<Text>(sellerTitleFinder);
    expect(sellerTitle.style?.color, const Color(0xFF082A4A));
    expect(sellerTitle.style?.fontWeight, FontWeight.w900);
    expect(find.text('Taylor Morgan'), findsOneWidget);
    expect(find.text('555-123-4567'), findsNothing);
    expect(find.text('taylor@example.com'), findsNothing);

    final sellerSection = find.byKey(const Key('inventorySellerSection'));
    await tester.ensureVisible(sellerSection);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inventorySellerContactLink')), findsOneWidget);
  });
  testWidgets('missing linked seller displays warning', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      sellerContactId: 'missing-contact',
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final contactRepository = InMemoryContactRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(contactRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Seller'), findsOneWidget);

    expect(
      find.text(
        'A seller is linked to this item, but the Contact record is unavailable.',
      ),
      findsOneWidget,
    );

    expect(
      find.byKey(const Key('inventoryItemViewSellerButton')),
      findsNothing,
    );
  });
  testWidgets('Seller name opens the linked contact detail screen', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      sellerContactId: 'contact-1',
    );

    const seller = Contact(
      id: 'contact-1',
      name: 'Taylor Morgan',
      phone: '555-123-4567',
      email: 'taylor@example.com',
      address: '100 Main Street',
      notes: 'Inventory seller.',
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final contactRepository = InMemoryContactRepository(
      initialContacts: const [seller],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(contactRepository.dispose);

    final router = GoRouter(
      initialLocation: '/inventory/item-1',
      routes: [
        GoRoute(
          path: AppRoutes.inventoryDetail,
          name: AppRouteNames.inventoryDetail,
          builder: (context, state) {
            return Scaffold(
              body: InventoryItemDetailScreen(
                itemId: state.pathParameters['itemId']!,
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.contactDetail,
          name: AppRouteNames.contactDetail,
          builder: (context, state) {
            return Scaffold(
              body: ContactDetailScreen(
                contactId: state.pathParameters['contactId']!,
              ),
            );
          },
        ),
      ],
    );

    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.pumpAndSettle();

    final sellerLink = find.byKey(const Key('inventorySellerContactLink'));
    expect(sellerLink, findsOneWidget);

    await tester.ensureVisible(sellerLink);
    await tester.pumpAndSettle();

    await tester.tap(sellerLink);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('contactIdentityCard')), findsOneWidget);
    expect(find.text('Taylor Morgan'), findsAtLeastNWidgets(1));
    expect(find.text('(555) 123-4567'), findsAtLeastNWidgets(1));
    expect(find.text('taylor@example.com'), findsAtLeastNWidgets(1));
    expect(find.text('100 Main Street'), findsOneWidget);
    expect(find.text('Inventory seller.'), findsOneWidget);
  });
  testWidgets('sold item without a buyer displays no buyer linked', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final sale = SaleTransaction(
      id: 'sale-1',
      inventoryItemId: 'item-1',
      salePriceCents: 32500,
      saleDate: DateTime(2026, 8, 3),
      paymentMethod: PaymentMethod.cash,
      acquisitionValueCents: 20000,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialSales: [sale],
    );

    final contactRepository = InMemoryContactRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);
    addTearDown(contactRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sale Information'), findsOneWidget);
    expect(find.textContaining('No buyer linked'), findsOneWidget);

    expect(find.byKey(const Key('inventoryItemViewBuyerButton')), findsNothing);
  });
  testWidgets('sold item displays linked buyer information', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final sale = SaleTransaction(
      id: 'sale-1',
      inventoryItemId: 'item-1',
      salePriceCents: 32500,
      saleDate: DateTime(2026, 8, 3),
      paymentMethod: PaymentMethod.cash,
      buyerContactId: 'contact-1',
      acquisitionValueCents: 20000,
    );

    const buyer = Contact(
      id: 'contact-1',
      name: 'Taylor Morgan',
      phone: '555-123-4567',
      email: 'taylor@example.com',
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialSales: [sale],
    );

    final contactRepository = InMemoryContactRepository(
      initialContacts: const [buyer],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);
    addTearDown(contactRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sale Information'), findsOneWidget);
    expect(find.textContaining('Taylor Morgan'), findsOneWidget);
    expect(find.text('555-123-4567'), findsNothing);
    expect(find.text('taylor@example.com'), findsNothing);

    final saleSection = find.byKey(
      const Key('inventorySaleInformationSection'),
    );
    await tester.ensureVisible(saleSection);
    await tester.pumpAndSettle();
    await tester.tap(saleSection);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('inventoryItemViewBuyerButton')),
      findsOneWidget,
    );
  });
  testWidgets('sold item displays warning for missing linked buyer', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final sale = SaleTransaction(
      id: 'sale-1',
      inventoryItemId: 'item-1',
      salePriceCents: 32500,
      saleDate: DateTime(2026, 8, 3),
      paymentMethod: PaymentMethod.cash,
      buyerContactId: 'missing-contact',
      acquisitionValueCents: 20000,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialSales: [sale],
    );

    final contactRepository = InMemoryContactRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);
    addTearDown(contactRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Sale Information'), findsOneWidget);

    expect(
      find.textContaining(
        'A buyer is linked to this sale, but the Contact record is unavailable.',
      ),
      findsOneWidget,
    );

    expect(find.byKey(const Key('inventoryItemViewBuyerButton')), findsNothing);
  });
  testWidgets('View Buyer opens buyer contact details from sold item', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.sold,
    );

    final sale = SaleTransaction(
      id: 'sale-1',
      inventoryItemId: 'item-1',
      salePriceCents: 32500,
      saleDate: DateTime(2026, 8, 3),
      paymentMethod: PaymentMethod.cash,
      buyerContactId: 'contact-1',
      acquisitionValueCents: 20000,
    );

    const buyer = Contact(
      id: 'contact-1',
      name: 'Taylor Morgan',
      phone: '555-123-4567',
      email: 'taylor@example.com',
      address: '100 Main Street',
      notes: 'Repeat buyer.',
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialSales: [sale],
    );

    final contactRepository = InMemoryContactRepository(
      initialContacts: const [buyer],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);
    addTearDown(contactRepository.dispose);

    final router = GoRouter(
      initialLocation: '/inventory/item-1',
      routes: [
        GoRoute(
          path: AppRoutes.inventoryDetail,
          name: AppRouteNames.inventoryDetail,
          builder: (context, state) {
            return Scaffold(
              body: InventoryItemDetailScreen(
                itemId: state.pathParameters['itemId']!,
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.contactDetail,
          name: AppRouteNames.contactDetail,
          builder: (context, state) {
            return Scaffold(
              body: ContactDetailScreen(
                contactId: state.pathParameters['contactId']!,
              ),
            );
          },
        ),
      ],
    );

    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
          contactRepositoryProvider.overrideWithValue(contactRepository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.pumpAndSettle();

    final saleSection = find.byKey(
      const Key('inventorySaleInformationSection'),
    );
    await tester.ensureVisible(saleSection);
    await tester.pumpAndSettle();
    await tester.tap(saleSection);
    await tester.pumpAndSettle();

    final viewBuyerButton = find.byKey(
      const Key('inventoryItemViewBuyerButton'),
    );

    expect(viewBuyerButton, findsOneWidget);

    await tester.ensureVisible(viewBuyerButton);
    await tester.pumpAndSettle();

    await tester.tap(viewBuyerButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('contactIdentityCard')), findsOneWidget);
    expect(find.text('Taylor Morgan'), findsAtLeastNWidgets(1));
    expect(find.text('(555) 123-4567'), findsAtLeastNWidgets(1));
    expect(find.text('taylor@example.com'), findsAtLeastNWidgets(1));
    expect(find.text('100 Main Street'), findsOneWidget);
    expect(find.text('Repeat buyer.'), findsOneWidget);
  });
  testWidgets('Repair opens repair form for the selected item', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.available,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    final router = GoRouter(
      initialLocation: '/inventory/item-1',
      routes: [
        GoRoute(
          path: AppRoutes.inventoryDetail,
          name: AppRouteNames.inventoryDetail,
          builder: (context, state) {
            return Scaffold(
              body: InventoryItemDetailScreen(
                itemId: state.pathParameters['itemId']!,
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.addRepair,
          name: AppRouteNames.addRepair,
          builder: (context, state) {
            return Scaffold(
              body: AddRepairScreen(
                inventoryItemId: state.pathParameters['itemId']!,
              ),
            );
          },
        ),
      ],
    );

    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    await tester.pumpAndSettle();

    final addRepairButton = find.byKey(
      const Key('inventoryItemAddRepairButton'),
    );

    expect(addRepairButton, findsOneWidget);

    await tester.ensureVisible(addRepairButton);
    await tester.pumpAndSettle();

    await tester.tap(addRepairButton);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('addRepairInventoryItemField')),
      findsOneWidget,
    );

    expect(find.text('BAT-2608-0001'), findsAtLeastNWidgets(1));
    expect(find.text('Combat Spec H1'), findsAtLeastNWidgets(1));

    expect(find.byKey(const Key('addRepairCostField')), findsOneWidget);

    expect(find.byKey(const Key('addRepairDescriptionField')), findsOneWidget);

    expect(find.byKey(const Key('addRepairSubmitButton')), findsOneWidget);
  });
  testWidgets('hides empty repair history and keeps current true cost', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.available,
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository();

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Repair History'), findsNothing);
    expect(
      find.text('No repairs have been recorded for this item.'),
      findsNothing,
    );
    expect(
      find.byKey(const Key('inventoryRepairHistoryEmpty')),
      findsOneWidget,
    );

    expect(find.text(r'$200.00'), findsAtLeastNWidgets(1));
  });
  testWidgets('displays repair history newest first with total and true cost', (
    WidgetTester tester,
  ) async {
    const item = InventoryItem(
      id: 'item-1',
      inventoryNumber: 'BAT-2608-0001',
      category: InventoryCategory.bat,
      brand: 'Combat',
      model: 'Spec H1',
      acquisitionType: AcquisitionType.purchased,
      acquisitionValueCents: 20000,
      status: InventoryStatus.available,
    );

    final olderRepair = RepairTransaction(
      id: 'repair-1',
      inventoryItemId: 'item-1',
      repairDate: DateTime(2026, 8, 3),
      costCents: 2500,
      description: 'Cleaned and conditioned.',
    );

    final newerRepair = RepairTransaction(
      id: 'repair-2',
      inventoryItemId: 'item-1',
      repairDate: DateTime(2026, 8, 5),
      costCents: 4500,
      description: 'Replaced damaged grip.',
      notes: 'Completed in-house.',
    );

    final unrelatedRepair = RepairTransaction(
      id: 'repair-3',
      inventoryItemId: 'item-2',
      repairDate: DateTime(2026, 8, 6),
      costCents: 3000,
      description: 'Re-laced glove.',
    );

    final inventoryRepository = InMemoryInventoryRepository(
      initialItems: const [item],
    );

    final transactionRepository = InMemoryTransactionRepository(
      initialRepairs: [olderRepair, unrelatedRepair, newerRepair],
    );

    addTearDown(inventoryRepository.dispose);
    addTearDown(transactionRepository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryRepositoryProvider.overrideWithValue(inventoryRepository),
          transactionRepositoryProvider.overrideWithValue(
            transactionRepository,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: InventoryItemDetailScreen(itemId: 'item-1')),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Repair History'), findsOneWidget);
    final repairSection = find.byKey(
      const Key('inventoryRepairHistorySection'),
    );
    await tester.ensureVisible(repairSection);
    await tester.pumpAndSettle();
    await tester.tap(repairSection);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsAtLeastNWidgets(1));
    expect(find.text(r'$70.00'), findsOneWidget);
    expect(find.text(r'$270.00'), findsAtLeastNWidgets(1));

    expect(
      find.byKey(const ValueKey('repairHistoryEntry-repair-1')),
      findsOneWidget,
    );

    expect(
      find.byKey(const ValueKey('repairHistoryEntry-repair-2')),
      findsOneWidget,
    );

    expect(
      find.byKey(const ValueKey('repairHistoryEntry-repair-3')),
      findsNothing,
    );

    expect(find.text('Replaced damaged grip.'), findsOneWidget);

    expect(find.text('Cleaned and conditioned.'), findsOneWidget);

    expect(find.text('Completed in-house.'), findsOneWidget);

    expect(find.text('Re-laced glove.'), findsNothing);

    final newerEntry = find.byKey(
      const ValueKey('repairHistoryEntry-repair-2'),
    );

    final olderEntry = find.byKey(
      const ValueKey('repairHistoryEntry-repair-1'),
    );

    expect(
      tester.getTopLeft(newerEntry).dy,
      lessThan(tester.getTopLeft(olderEntry).dy),
    );
  });
}
