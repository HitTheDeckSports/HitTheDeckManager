import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

final class Cplm10Printer {
  const Cplm10Printer({required this.name, required this.address});

  final String name;
  final String address;
}

/// Android CPLM10 interface. Other platforms retain the existing PDF workflow.
final class Cplm10PrinterService {
  const Cplm10PrinterService({
    this.channel = const MethodChannel('com.hitthedecksports.manager/cplm10'),
  });

  static const int labelWidth = 240;
  static const int labelHeight = 96;

  final MethodChannel channel;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _requireAndroid() {
    if (!isSupported) {
      throw UnsupportedError(
        'CPLM10 Bluetooth printing is supported on Android.',
      );
    }
  }

  Future<List<Cplm10Printer>> listPairedPrinters() async {
    _requireAndroid();
    final devices =
        await channel.invokeListMethod<Map<Object?, Object?>>(
          'listPairedPrinters',
        ) ??
        const [];
    return List.unmodifiable(
      devices.map(
        (device) => Cplm10Printer(
          name: device['name']! as String,
          address: device['address']! as String,
        ),
      ),
    );
  }

  /// Sends exactly one landscape binary label. A successful return is an
  /// acknowledged job, not proof of the label's physical output.
  ///
  /// PlatformException code 'print_unconfirmed' means paper must be inspected
  /// before attempting a second print. The service never retries automatically.
  Future<void> printLabel({
    required Cplm10Printer printer,
    required Uint8List pixels,
  }) async {
    _requireAndroid();
    if (pixels.length != labelWidth * labelHeight ||
        pixels.any((pixel) => pixel != 0 && pixel != 1)) {
      throw ArgumentError('Expected a 240 x 96 binary label.');
    }
    await channel.invokeMethod<void>('printLabel', {
      'address': printer.address,
      'pixels': pixels,
    });
  }
}
