import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hit_the_deck_manager/features/inventory/application/labels/cplm10_label_renderer.dart';
import 'package:hit_the_deck_manager/features/inventory/application/labels/inventory_label_data.dart';
import 'package:hit_the_deck_manager/features/inventory/application/qr/inventory_qr_codec.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'compact QR has three-dot modules, quiet zone and asking-price ink',
    () async {
      final label = InventoryLabelData(
        qrValue: InventoryQrCodec.encodeInventoryItemId('AbCdEfGhIjKlMnOpQrSt'),
        inventoryNumber: 'BAT-2607-0001',
        displayName: 'Test inventory item',
        askingPriceCents: 14999,
      );
      final bitmap = await Cplm10LabelRenderer.render(label);
      expect(bitmap.length, 240 * 96);
      expect(bitmap.every((pixel) => pixel == 0 || pixel == 1), isTrue);
      final payload = InventoryQrCodec.encodePortableInventoryItemId(
        'AbCdEfGhIjKlMnOpQrSt',
      );
      final qr = QrImage(
        QrCode(1, QrErrorCorrectLevel.L)..addAlphaNumeric(payload),
      );
      expect(
        InventoryQrCodec.tryParseInventoryItemId(payload),
        'AbCdEfGhIjKlMnOpQrSt',
      );
      final fullSize = qr.moduleCount + 8;
      final dots = math.min(3, 88 ~/ fullSize);
      final side = fullSize * dots;
      final top = (96 - side) ~/ 2;
      expect(dots, 3);
      expect(qr.moduleCount, 21);
      var textInk = 0;
      var priceInk = 0;
      for (var y = 0; y < 96; y++) {
        for (var x = 0; x < 240; x++) {
          if (x < 4 + side) {
            final localX = x - 4;
            final localY = y - top;
            final insideQr =
                localX >= 4 * dots &&
                localX < (fullSize - 4) * dots &&
                localY >= 4 * dots &&
                localY < (fullSize - 4) * dots;
            final expected =
                insideQr && qr.isDark(localY ~/ dots - 4, localX ~/ dots - 4);
            expect(bitmap[y * 240 + x], expected ? 1 : 0);
          } else if (bitmap[y * 240 + x] == 1) {
            textInk++;
            if (y >= 55) {
              priceInk++;
            }
          }
        }
      }
      expect(textInk, greaterThan(0));
      expect(priceInk, greaterThan(0));
    },
  );

  test('rejects missing inventory number', () async {
    await expectLater(
      Cplm10LabelRenderer.render(
        const InventoryLabelData(
          qrValue: 'hitthedeck://inventory/test',
          inventoryNumber: 'Not assigned',
          displayName: 'Test',
        ),
      ),
      throwsArgumentError,
    );
  });

  test('rejects QR values too dense for two-dot modules', () async {
    await expectLater(
      Cplm10LabelRenderer.render(
        InventoryLabelData(
          qrValue: 'hitthedeck://inventory/${List.filled(300, 'x').join()}',
          inventoryNumber: 'HTD-000123',
          displayName: 'Test',
        ),
      ),
      throwsArgumentError,
    );
  });
}
