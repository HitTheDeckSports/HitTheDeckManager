import 'package:flutter/services.dart';

import 'cplm10_printer_service.dart';

/// Printer selection is local to the Android device, not a business record.
final class Cplm10PrinterPreferences {
  const Cplm10PrinterPreferences({
    this.channel = const MethodChannel('com.hitthedecksports.manager/cplm10'),
  });

  final MethodChannel channel;

  Future<Cplm10Printer?> load() async {
    final saved = await channel.invokeMapMethod<String, String>(
      'getSavedPrinter',
    );
    if (saved == null) {
      return null;
    }
    final name = saved['name'];
    final address = saved['address'];
    if (name == null || address == null) {
      throw StateError('Saved printer selection is incomplete.');
    }
    return Cplm10Printer(name: name, address: address);
  }

  Future<void> save(Cplm10Printer printer) => channel.invokeMethod<void>(
    'savePrinter',
    {'name': printer.name, 'address': printer.address},
  );

  Future<void> clear() => channel.invokeMethod<void>('clearSavedPrinter');
}
