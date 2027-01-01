import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/payment_catalog.dart';

enum _BuiltInAsset {
  zelle('zelle', Size(1498, 1536), Rect.fromLTWH(0, 0, 1498, 1536)),
  cashApp(
    'cash_app',
    Size(1215, 1536),
    Rect.fromLTWH(75, 385, 1065, 1080),
    account: 'Jeff Higginbotham',
    handle: r'$jeffhigg2019',
    logo: Rect.fromLTWH(450, 760, 315, 315),
  ),
  venmo(
    'venmo',
    Size(1399, 1536),
    Rect.fromLTWH(260, 440, 880, 880),
    account: 'Jeff Higginbotham',
    handle: '@Jeff-Higginbotham-9',
    logo: Rect.fromLTWH(400, 1270, 600, 180),
  );

  const _BuiltInAsset(
    this.id,
    this.imageSize,
    this.qrRegion, {
    this.account,
    this.handle,
    this.logo,
  });

  final String id;
  final Size imageSize;
  final Rect qrRegion;
  final String? account;
  final String? handle;
  final Rect? logo;

  String get assetPath => 'assets/payment/$id.webp';

  static _BuiltInAsset? forId(String id) {
    for (final asset in values) {
      if (asset.id == id) return asset;
    }
    return null;
  }
}

const paymentVerificationMessage =
    'Payment settings could not be verified. Connect to the internet and try again.';

Future<void> showPaymentQrDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Consumer(
      builder: (context, ref, child) {
        final state = ref.watch(paymentCatalogProvider);
        return AlertDialog(
          title: const Text('Payment QR codes'),
          scrollable: true,
          content: SizedBox(
            width: 360,
            child: state.when(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              data: (catalog) {
                if (!catalog.verified) {
                  return const Text(paymentVerificationMessage);
                }
                if (catalog.enabledMethods.isEmpty) {
                  return const Text(
                    'No enabled payment methods. Add one in Settings.',
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final method in catalog.enabledMethods)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          key: Key('paymentMethod_${method.id}'),
                          onPressed: () => _showCode(dialogContext, method.id),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 88,
                                height: 44,
                                child: PaymentMethodLogo(method: method),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(method.name)),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
              error: (_, _) => const Text(paymentVerificationMessage),
              loading: () => const Center(child: CircularProgressIndicator()),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> _showCode(BuildContext context, String id) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Consumer(
      builder: (context, ref, child) {
        final state = ref.watch(paymentCatalogProvider);
        final catalog = state.asData?.value;
        final method = catalog != null && catalog.verified
            ? catalog.find(id)
            : null;
        final available = method != null && method.enabled && method.hasQr
            ? method
            : null;
        return AlertDialog(
          key: Key('paymentQrDialog_$id'),
          title: Text(available != null ? available.name : 'Payment QR code'),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),
          scrollable: true,
          contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          content: SizedBox(
            width: 440,
            child: available != null
                ? PaymentQrPreview(method: available)
                : const Text(
                    'This payment method is unavailable or its settings '
                    'cannot be verified.',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Back'),
            ),
          ],
        );
      },
    ),
  );
}

class PaymentQrPreview extends StatelessWidget {
  const PaymentQrPreview({required this.method, super.key});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    final original = method.qrBytes == null
        ? _BuiltInAsset.forId(method.id)
        : null;
    final image = method.qrBytes;
    final account = original?.account;
    final handle = original?.handle;
    if (image == null && original == null) {
      return const Text('No QR code imported.');
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (account != null)
          Text(
            account,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (handle != null) Text(handle, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Semantics(
          label: '${method.name} payment QR code',
          image: true,
          child: Container(
            key: Key('paymentQrImage_${method.id}'),
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: AspectRatio(
              aspectRatio: original == null
                  ? 1
                  : original.qrRegion.width / original.qrRegion.height,
              child: original != null
                  ? _AssetRegion(asset: original, region: original.qrRegion)
                  : InteractiveViewer(
                      maxScale: 4,
                      child: Image.memory(
                        image!,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.none,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) =>
                            const Center(child: Text('Invalid QR code image')),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class PaymentMethodLogo extends StatelessWidget {
  const PaymentMethodLogo({required this.method, super.key});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    if (method.logoBytes != null) {
      return Image.memory(
        method.logoBytes!,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const Icon(Icons.payments_outlined),
      );
    }
    final original = _BuiltInAsset.forId(method.id);
    // Do not show a different service's logo after a method is renamed.
    final sameName = PaymentMethod.defaults.any(
      (item) => item.id == method.id && item.name == method.name,
    );
    if (original != null && sameName) {
      final region = original.logo;
      if (region != null) {
        return ColoredBox(
          color: Colors.white,
          child: _AssetRegion(asset: original, region: region),
        );
      }
      return const Center(
        child: Text(
          'Zelle',
          style: TextStyle(
            color: Color(0xFF6D1ED4),
            fontWeight: FontWeight.w800,
            fontSize: 26,
          ),
        ),
      );
    }
    return const Icon(Icons.payments_outlined);
  }
}

// Viewport into the original, unmodified QR image.
class _AssetRegion extends StatelessWidget {
  const _AssetRegion({required this.asset, required this.region});

  final _BuiltInAsset asset;
  final Rect region;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: region.width,
        height: region.height,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: -region.left,
              top: -region.top,
              width: asset.imageSize.width,
              height: asset.imageSize.height,
              child: Image.asset(
                asset.assetPath,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.none,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
