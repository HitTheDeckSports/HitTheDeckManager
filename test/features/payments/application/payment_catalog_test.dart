import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hit_the_deck_manager/features/payments/application/payment_catalog.dart';
import 'package:hit_the_deck_manager/features/payments/presentation/payment_settings_dialog.dart';
import 'package:image/image.dart' as img;

void main() {
  test('verified empty catalog exposes the original three payment methods', () {
    final catalog = PaymentCatalog(overrides: const [], verified: true);
    expect(catalog.enabledMethods.map((method) => method.id), [
      'zelle',
      'cash_app',
      'venmo',
    ]);
    expect(catalog.enabledMethods.every((method) => method.hasQr), isTrue);
  });

  test(
    'remote records replace defaults and removed defaults do not reappear',
    () {
      final customImage = Uint8List.fromList([1, 2, 3]);
      final catalog = PaymentCatalog(
        verified: true,
        overrides: [
          const PaymentMethod(
            id: 'zelle',
            name: 'Zelle',
            order: 0,
            removed: true,
            enabled: false,
          ),
          PaymentMethod(
            id: 'cash_app',
            name: 'Cash App New',
            order: 2,
            enabled: false,
            revision: 2,
            qrBytes: customImage,
          ),
          PaymentMethod(
            id: 'new',
            name: 'PayPal',
            order: 0,
            qrBytes: customImage,
          ),
        ],
      );
      expect(catalog.find('zelle'), isNull);
      expect(catalog.find('cash_app')?.qrBytes, same(customImage));
      expect(catalog.find('cash_app')?.revision, 2);
      expect(catalog.enabledMethods.map((method) => method.id), [
        'new',
        'venmo',
      ]);
    },
  );

  test('removal clears custom images and disables the payment method', () {
    final removed = PaymentMethod(
      id: 'custom',
      name: 'PayPal',
      order: 3,
      revision: 4,
      qrBytes: Uint8List.fromList([1]),
      logoBytes: Uint8List.fromList([2]),
    ).asRemoved();
    expect(removed.removed, isTrue);
    expect(removed.enabled, isFalse);
    expect(removed.revision, 4);
    expect(removed.qrBytes, isNull);
    expect(removed.logoBytes, isNull);
  });

  test(
    'imports preserve original PNG bytes and reject invalid or oversized images',
    () {
      final bytes = img.encodePng(img.Image(width: 200, height: 200));
      expect(() => validatePaymentImage(bytes, logo: false), returnsNormally);
      expect(
        () => validatePaymentImage(Uint8List.fromList([1, 2]), logo: false),
        throwsFormatException,
      );
      expect(
        () =>
            validatePaymentImage(Uint8List(maxPaymentQrBytes + 1), logo: false),
        throwsFormatException,
      );
      expect(
        () => validatePaymentImage(
          img.encodePng(img.Image(width: 20, height: 20)),
          logo: false,
        ),
        throwsFormatException,
      );
    },
  );
  test('oversized logos are automatically resized under the stored limit', () {
    final random = Random(17);
    final image = img.Image(width: 640, height: 320, numChannels: 4);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        image.setPixelRgba(
          x,
          y,
          random.nextInt(256),
          random.nextInt(256),
          random.nextInt(256),
          255,
        );
      }
    }
    final original = img.encodePng(image);
    expect(original.length, greaterThan(maxPaymentLogoBytes));
    final output = preparePaymentImage(original, logo: true);
    expect(output.length, lessThanOrEqualTo(maxPaymentLogoBytes));
    final result = img.decodeImage(output)!;
    expect(result.width, lessThanOrEqualTo(256));
    expect(result.width / result.height, 2);
    expect(() => validatePaymentImage(output, logo: true), returnsNormally);
  });

  test('small logos and QR images retain the exact original bytes', () {
    final original = img.encodePng(img.Image(width: 200, height: 200));
    expect(preparePaymentImage(original, logo: true), same(original));
    expect(preparePaymentImage(original, logo: false), same(original));
    expect(
      () => preparePaymentImage(Uint8List(maxPaymentQrBytes + 1), logo: false),
      throwsFormatException,
    );
    expect(
      () => preparePaymentImage(
        Uint8List(maxPaymentLogoSourceBytes + 1),
        logo: true,
      ),
      throwsFormatException,
    );
  });
}
