import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hit_the_deck_manager/features/inventory/application/labels/cplm10_printer_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.hitthedecksports.manager/cplm10');
  const service = Cplm10PrinterService(channel: channel);
  const printer = Cplm10Printer(
    name: 'Label Printer',
    address: '01:23:45:67:89:AB',
  );
  final calls = <MethodCall>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'listPairedPrinters') {
        return [
          {'name': printer.name, 'address': printer.address},
        ];
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('reads paired printer name and address', () async {
    final devices = await service.listPairedPrinters();
    expect(devices.single.name, printer.name);
    expect(devices.single.address, printer.address);
    expect(calls.single.method, 'listPairedPrinters');
  });

  test('sends one binary label to the selected printer', () async {
    final pixels = Uint8List(240 * 96)..[0] = 1;
    await service.printLabel(printer: printer, pixels: pixels);
    expect(calls.single.method, 'printLabel');
    expect(calls.single.arguments['address'], printer.address);
    expect(calls.single.arguments['pixels'], pixels);
  });

  test('rejects invalid label before contacting native printer', () async {
    await expectLater(
      service.printLabel(printer: printer, pixels: Uint8List(2)),
      throwsArgumentError,
    );
    final grayscale = Uint8List(240 * 96)..[0] = 2;
    await expectLater(
      service.printLabel(printer: printer, pixels: grayscale),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });

  test('Windows never invokes Android printer channel', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(service.isSupported, isFalse);
    await expectLater(service.listPairedPrinters(), throwsUnsupportedError);
    expect(calls, isEmpty);
  });

  test('uncertain print fails without retrying', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      throw PlatformException(
        code: 'print_unconfirmed',
        details: {'labelMayHavePrinted': true},
      );
    });
    await expectLater(
      service.printLabel(printer: printer, pixels: Uint8List(240 * 96)),
      throwsA(
        isA<PlatformException>().having(
          (exception) => exception.code,
          'code',
          'print_unconfirmed',
        ),
      ),
    );
    expect(calls, hasLength(1));
  });
}
