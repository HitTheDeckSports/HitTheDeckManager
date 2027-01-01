import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../application/payment_catalog.dart';
import 'payment_qr_dialog.dart';

typedef PaymentImagePicker = Future<Uint8List?> Function({required bool logo});

// Logos are decorative and can be safely downsampled; QR images must not
// be resized or recompressed. Keep the Firestore storage limits unchanged.
const maxPaymentLogoSourceBytes = 12 * 1024 * 1024;

final paymentImagePickerProvider = Provider<PaymentImagePicker>(
  (ref) => ({required bool logo}) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final limit = logo ? maxPaymentLogoSourceBytes : maxPaymentQrBytes;
    if (await file.length() > limit) {
      throw FormatException(
        logo
            ? 'Choose a logo smaller than 12 MB.'
            : 'Choose a QR image smaller than 800 KB.',
      );
    }
    return preparePaymentImage(await file.readAsBytes(), logo: logo);
  },
);

Uint8List preparePaymentImage(Uint8List bytes, {required bool logo}) {
  if (!logo || bytes.length <= maxPaymentLogoBytes) {
    validatePaymentImage(bytes, logo: logo);
    return bytes;
  }
  if (bytes.length > maxPaymentLogoSourceBytes) {
    throw const FormatException('Choose a logo smaller than 12 MB.');
  }
  final decoded = _decodePaymentImage(bytes, logo: true);
  // A PNG preserves logo transparency. Resize its longest side while
  // maintaining the aspect ratio, trying progressively smaller dimensions.
  for (final edge in [256, 192, 128]) {
    final landscape = decoded.width >= decoded.height;
    final longest = landscape ? decoded.width : decoded.height;
    final target = longest < edge ? longest : edge;
    final resized = img
        .copyResize(
          decoded,
          width: landscape ? target : null,
          height: landscape ? null : target,
          interpolation: img.Interpolation.average,
        )
        .convert(format: img.Format.uint8, numChannels: 4);
    // Render into a fresh single-frame image to exclude metadata and
    // animated frames from the saved logo.
    final canvas = img.Image(
      width: resized.width,
      height: resized.height,
      numChannels: 4,
    );
    img.compositeImage(canvas, resized);
    final encoded = img.encodePng(canvas);
    if (encoded.length <= maxPaymentLogoBytes) {
      validatePaymentImage(encoded, logo: true);
      return encoded;
    }
  }
  throw const FormatException('The logo could not be reduced to 100 KB.');
}

void validatePaymentImage(Uint8List bytes, {required bool logo}) {
  final limit = logo ? maxPaymentLogoBytes : maxPaymentQrBytes;
  if (bytes.isEmpty || bytes.length > limit) {
    throw const FormatException('The image is empty or too large.');
  }
  _decodePaymentImage(bytes, logo: logo);
}

img.Image _decodePaymentImage(Uint8List bytes, {required bool logo}) {
  final png =
      bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4e &&
      bytes[3] == 0x47;
  final jpeg =
      bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;
  final webp =
      bytes.length >= 12 &&
      String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
      String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
  if (!png && !jpeg && !webp) {
    throw const FormatException('Choose a PNG, JPEG, or WebP image.');
  }
  final decoded = img.decodeImage(bytes);
  if (decoded == null ||
      decoded.width > 4096 ||
      decoded.height > 4096 ||
      (logo
          ? decoded.width < 16 || decoded.height < 16
          : decoded.width < 150 || decoded.height < 150)) {
    throw const FormatException(
      'The image is invalid or has unsupported dimensions.',
    );
  }
  return decoded;
}

Future<void> showPaymentSettingsDialog(BuildContext context) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _PaymentSettingsDialog(),
    );

class _PaymentSettingsDialog extends ConsumerStatefulWidget {
  const _PaymentSettingsDialog();

  @override
  ConsumerState<_PaymentSettingsDialog> createState() =>
      _PaymentSettingsDialogState();
}

class _PaymentSettingsDialogState
    extends ConsumerState<_PaymentSettingsDialog> {
  bool _saving = false;
  String? _message;

  Future<void> _save(List<PaymentMethod> changes) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await ref.read(paymentCatalogRepositoryProvider).save(changes);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Could not save payment settings. Refresh and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit(PaymentMethod method) async {
    final result = await showDialog<PaymentMethod>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PaymentEditor(method: method),
    );
    if (result != null && mounted) await _save([result]);
  }

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _toggle(PaymentMethod method, bool value) async {
    if (value &&
        !await _confirm(
          'Enable ${method.name}?',
          'Verify that this QR code belongs to the intended payment recipient.',
        )) {
      return;
    }
    if (mounted) await _save([method.copyWith(enabled: value)]);
  }

  Future<void> _remove(PaymentMethod method) async {
    if (await _confirm(
          'Remove ${method.name}?',
          'This method will be removed from the payment menu on all devices.',
        ) &&
        mounted) {
      await _save([method.asRemoved()]);
    }
  }

  Future<void> _move(List<PaymentMethod> methods, int index, int delta) async {
    final reordered = [...methods];
    final method = reordered.removeAt(index);
    reordered.insert(index + delta, method);
    await _save([
      for (var i = 0; i < reordered.length; i++)
        if (reordered[i].order != i) reordered[i].copyWith(order: i),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(paymentCatalogProvider);
    final catalog = state.asData?.value;
    final ready = catalog != null && catalog.verified && !_saving;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('Payment Methods'),
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_saving) const LinearProgressIndicator(),
              if (_message != null)
                Text(
                  _message!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (state.isLoading)
                const Center(child: CircularProgressIndicator())
              else if (catalog == null || !catalog.verified)
                const Text(paymentVerificationMessage)
              else ...[
                if (catalog.methods.isEmpty)
                  const Text('No payment methods configured.'),
                for (var i = 0; i < catalog.methods.length; i++)
                  _methodTile(catalog.methods, i, ready),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            key: const Key('addPaymentMethodButton'),
            onPressed: catalog == null || !catalog.verified || _saving
                ? null
                : () {
                    final methods = catalog.methods;
                    final order = methods.isEmpty ? 0 : methods.last.order + 1;
                    final id = ref
                        .read(paymentCatalogRepositoryProvider)
                        .newId();
                    _edit(PaymentMethod(id: id, name: '', order: order));
                  },
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _methodTile(List<PaymentMethod> methods, int index, bool ready) {
    final method = methods[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: SizedBox(
            width: 56,
            height: 38,
            child: PaymentMethodLogo(method: method),
          ),
          title: Text(method.name),
          subtitle: Text(method.enabled ? 'Enabled' : 'Disabled'),
          trailing: Switch(
            key: Key('paymentEnabled_${method.id}'),
            value: method.enabled,
            onChanged: ready ? (value) => _toggle(method, value) : null,
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          children: [
            IconButton(
              tooltip: 'Move up',
              onPressed: ready && index > 0
                  ? () => _move(methods, index, -1)
                  : null,
              icon: const Icon(Icons.arrow_upward),
            ),
            IconButton(
              tooltip: 'Move down',
              onPressed: ready && index < methods.length - 1
                  ? () => _move(methods, index, 1)
                  : null,
              icon: const Icon(Icons.arrow_downward),
            ),
            IconButton(
              key: Key('editPayment_${method.id}'),
              tooltip: 'Edit ${method.name}',
              onPressed: ready ? () => _edit(method) : null,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              key: Key('removePayment_${method.id}'),
              tooltip: 'Remove ${method.name}',
              onPressed: ready ? () => _remove(method) : null,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        const Divider(),
      ],
    );
  }
}

class _PaymentEditor extends ConsumerStatefulWidget {
  const _PaymentEditor({required this.method});

  final PaymentMethod method;

  @override
  ConsumerState<_PaymentEditor> createState() => _PaymentEditorState();
}

class _PaymentEditorState extends ConsumerState<_PaymentEditor> {
  late final TextEditingController _name;
  late PaymentMethod _draft;
  bool _picking = false;
  bool _confirmedRecipient = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _draft = widget.method;
    _name = TextEditingController(text: _draft.name);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _import({required bool logo}) async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final bytes = await ref.read(paymentImagePickerProvider)(logo: logo);
      if (bytes != null && mounted) {
        setState(() {
          _draft = logo
              ? _draft.copyWith(logoBytes: bytes)
              : _draft.copyWith(qrBytes: bytes);
          if (!logo) _confirmedRecipient = false;
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not import image.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_picking,
      child: AlertDialog(
        title: Text(
          widget.method.name.isEmpty
              ? 'Add Payment Method'
              : 'Edit Payment Method',
        ),
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('paymentMethodNameField'),
                controller: _name,
                enabled: !_picking,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Payment method name',
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (_draft.hasQr)
                Center(
                  child: SizedBox(
                    width: 170,
                    child: PaymentQrPreview(method: _draft),
                  ),
                ),
              OutlinedButton.icon(
                key: const Key('importPaymentQrButton'),
                onPressed: _picking ? null : () => _import(logo: false),
                icon: const Icon(Icons.image_outlined),
                label: Text(
                  _draft.hasQr ? 'Replace QR image' : 'Import QR image',
                ),
              ),
              if (_draft.logoBytes != null)
                SizedBox(height: 40, child: PaymentMethodLogo(method: _draft)),
              OutlinedButton.icon(
                onPressed: _picking ? null : () => _import(logo: true),
                icon: const Icon(Icons.image_outlined),
                label: const Text('Import optional logo'),
              ),
              if (_draft.logoBytes != null)
                TextButton(
                  onPressed: _picking
                      ? null
                      : () => setState(
                          () => _draft = _draft.copyWith(clearLogo: true),
                        ),
                  child: const Text('Remove imported logo'),
                ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              CheckboxListTile(
                key: const Key('confirmPaymentRecipient'),
                contentPadding: EdgeInsets.zero,
                value: _confirmedRecipient,
                title: const Text(
                  'I verified the QR code belongs to the intended recipient.',
                ),
                onChanged: _picking
                    ? null
                    : (value) =>
                          setState(() => _confirmedRecipient = value ?? false),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _picking ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('savePaymentMethodButton'),
            onPressed:
                _picking ||
                    _name.text.trim().isEmpty ||
                    !_draft.hasQr ||
                    !_confirmedRecipient
                ? null
                : () => Navigator.pop(
                    context,
                    _draft.copyWith(name: _name.text.trim()),
                  ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
