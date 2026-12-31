import 'dart:typed_data' as bytes;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../application/labels/cplm10_label_renderer.dart';
import '../../application/labels/cplm10_printer_preferences.dart';
import '../../application/labels/cplm10_printer_service.dart';
import '../../application/labels/inventory_label_data.dart';

Future<void> showCplm10PrinterDialog(
  BuildContext context, {
  InventoryLabelData? label,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (context) => Cplm10PrinterDialog(label: label),
);

/// A shared dialog for Settings and single-inventory-label printing.
class Cplm10PrinterDialog extends StatefulWidget {
  const Cplm10PrinterDialog({
    super.key,
    this.label,
    this.printerService = const Cplm10PrinterService(),
    this.preferences = const Cplm10PrinterPreferences(),
    this.renderLabel = Cplm10LabelRenderer.render,
  });

  final InventoryLabelData? label;
  final Cplm10PrinterService printerService;
  final Cplm10PrinterPreferences preferences;
  final Future<bytes.Uint8List> Function(InventoryLabelData) renderLabel;

  @override
  State<Cplm10PrinterDialog> createState() => _Cplm10PrinterDialogState();
}

class _Cplm10PrinterDialogState extends State<Cplm10PrinterDialog> {
  Cplm10Printer? _selected;
  List<Cplm10Printer>? _paired;
  bool _busy = false;
  bool _unconfirmed = false;
  String? _message;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _run(() async {
      final printer = await widget.preferences.load();
      if (mounted) {
        setState(() => _selected = printer);
      }
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _isError = false;
    });
    try {
      await action();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _message = error.message ?? 'Printer request failed.';
          _isError = true;
          if (error.code == 'print_unconfirmed') {
            _unconfirmed = true;
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = error is ArgumentError
              ? error.message.toString()
              : 'Printer operation failed. No automatic retry was made.';
          _isError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _findPrinters() => _run(() async {
    final paired = await widget.printerService.listPairedPrinters();
    if (mounted) {
      setState(() => _paired = paired);
    }
  });

  Future<void> _choose(Cplm10Printer printer) => _run(() async {
    await widget.preferences.save(printer);
    if (mounted) {
      setState(() {
        _selected = printer;
        _paired = null;
        _message = 'Printer saved on this device.';
      });
    }
  });

  Future<void> _clear() => _run(() async {
    await widget.preferences.clear();
    if (mounted) {
      setState(() {
        _selected = null;
        _message = 'Printer selection cleared.';
      });
    }
  });

  Future<void> _print() => _run(() async {
    final printer = _selected;
    final label = widget.label;
    if (label == null || printer == null || _unconfirmed) {
      return;
    }
    final bitmap = await widget.renderLabel(label);
    await widget.printerService.printLabel(printer: printer, pixels: bitmap);
    if (mounted) {
      setState(() {
        _message = 'Printer acknowledged one label. Check the printed output.';
      });
    }
  });

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final selected = _selected;
    final paired = _paired;
    final message = _message;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(
          label == null ? 'Portable Label Printer' : 'Print CPLM10 Label',
        ),
        scrollable: true,
        content: SizedBox(
          width: 360,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != null) ...[
                Text(
                  label.inventoryNumber,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(label.displayName),
                const SizedBox(height: 12),
              ],
              const Text('Core Innovation CPLM10 · 30 × 15 mm precut labels'),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.print_outlined),
                title: Text(selected?.name ?? 'No printer selected'),
                subtitle: selected == null ? null : Text(selected.address),
              ),
              OutlinedButton.icon(
                key: const Key('cplm10FindPrintersButton'),
                onPressed: _busy ? null : _findPrinters,
                icon: const Icon(Icons.bluetooth_searching),
                label: Text(
                  selected == null ? 'Find paired printers' : 'Change printer',
                ),
              ),
              if (paired != null) ...[
                if (paired.isEmpty)
                  const Text(
                    'No compatible paired printer found. Pair the CPLM10 in Android Bluetooth settings, then try again.',
                  ),
                for (final device in paired)
                  ListTile(
                    key: ValueKey('cplm10Printer-${device.address}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(device.name),
                    subtitle: Text(device.address),
                    trailing: device.address == selected?.address
                        ? const Icon(Icons.check)
                        : const Icon(Icons.chevron_right),
                    onTap: _busy ? null : () => _choose(device),
                  ),
              ],
              if (label == null && selected != null)
                TextButton(
                  onPressed: _busy ? null : _clear,
                  child: const Text('Forget printer'),
                ),
              if (_busy) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (message != null) ...[
                const SizedBox(height: 12),
                Text(
                  message,
                  key: const Key('cplm10OperationMessage'),
                  style: TextStyle(
                    color: _isError
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                ),
              ],
              if (_unconfirmed)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _unconfirmed = false;
                          _message =
                              'Inspect the paper before requesting another print.';
                        }),
                  child: const Text('I inspected the printer'),
                ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        actions: [
          SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (label != null) ...[
                  FilledButton.icon(
                    key: const Key('cplm10PrintOneButton'),
                    onPressed: _busy || selected == null || _unconfirmed
                        ? null
                        : _print,
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Print 1 Label'),
                  ),
                  const SizedBox(height: 8),
                ],
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
