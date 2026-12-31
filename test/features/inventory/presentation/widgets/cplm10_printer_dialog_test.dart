import 'dart:typed_data' as bytes;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hit_the_deck_manager/features/inventory/application/labels/inventory_label_data.dart';
import 'package:hit_the_deck_manager/features/inventory/presentation/widgets/cplm10_printer_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.hitthedecksports.manager/cplm10');
  const device = {'name': 'Label Printer', 'address': '01:23:45:67:89:AB'};
  const label = InventoryLabelData(
    qrValue: 'hitthedeck://inventory/test-item',
    inventoryNumber: 'HTD-000123',
    displayName: 'Test bat',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  Map<String, String>? saved;
  bool uncertain = false;

  setUp(() {
    calls.clear();
    saved = null;
    uncertain = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getSavedPrinter':
          return saved;
        case 'listPairedPrinters':
          return [device];
        case 'savePrinter':
          saved = Map<String, String>.from(call.arguments as Map);
          return null;
        case 'clearSavedPrinter':
          saved = null;
          return null;
        case 'printLabel':
          if (uncertain) {
            throw PlatformException(
              code: 'print_unconfirmed',
              message: 'Print not confirmed. Inspect the paper.',
            );
          }
          return null;
        default:
          throw MissingPluginException(call.method);
      }
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> open(WidgetTester tester, {bool printing = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Cplm10PrinterDialog(
            label: printing ? label : null,
            renderLabel: (_) async => bytes.Uint8List(240 * 96),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('settings saves and clears a selected paired printer', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('No printer selected'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cplm10FindPrintersButton')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('cplm10Printer-01:23:45:67:89:AB')),
    );
    await tester.pumpAndSettle();
    expect(saved, device);
    expect(find.text('Printer saved on this device.'), findsOneWidget);
    await tester.tap(find.text('Forget printer'));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(calls.where((call) => call.method == 'printLabel'), isEmpty);
  });

  testWidgets('saved printer only prints after explicit inventory action', (
    tester,
  ) async {
    saved = device;
    await open(tester, printing: true);
    expect(find.text('HTD-000123'), findsOneWidget);
    expect(calls.where((call) => call.method == 'printLabel'), isEmpty);
    await tester.tap(find.byKey(const Key('cplm10PrintOneButton')));
    await tester.pumpAndSettle();
    final print = calls.singleWhere((call) => call.method == 'printLabel');
    expect(print.arguments['address'], device['address']);
    expect((print.arguments['pixels'] as bytes.Uint8List).length, 240 * 96);
    expect(
      find.text('Printer acknowledged one label. Check the printed output.'),
      findsOneWidget,
    );
  });

  testWidgets('uncertain print disables retry until paper is inspected', (
    tester,
  ) async {
    saved = device;
    uncertain = true;
    await open(tester, printing: true);
    final button = find.byKey(const Key('cplm10PrintOneButton'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(calls.where((call) => call.method == 'printLabel'), hasLength(1));
    await tester.ensureVisible(find.text('I inspected the printer'));
    await tester.tap(find.text('I inspected the printer'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    expect(calls.where((call) => call.method == 'printLabel'), hasLength(1));
  });
}
