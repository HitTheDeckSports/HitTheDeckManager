import 'package:flutter_test/flutter_test.dart';

import 'package:hit_the_deck_manager/features/inventory/application/qr/inventory_qr_codec.dart';

void main() {
  group('compact portable inventory QR', () {
    test('round trips mixed-case Firestore IDs without changing identity', () {
      for (final id in [
        'AbCdEfGhIjKlMnOpQrSt',
        '00000000000000000000',
        'zzzzzzzzzzzzzzzzzzzz',
        '0a9z8Y7X6W5V4U3T2s1R',
      ]) {
        final payload = InventoryQrCodec.encodePortableInventoryItemId(id);
        expect(payload.length, 25);
        expect(payload.startsWith('HT:'), isTrue);
        expect(InventoryQrCodec.tryParseInventoryItemId(payload), id);
      }
    });

    test('rejects malformed and out-of-range compact values', () {
      expect(InventoryQrCodec.tryParseInventoryItemId('HT:123'), isNull);
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'HT:${List.filled(22, 'a').join()}',
        ),
        isNull,
      );
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'HT:${List.filled(22, '/').join()}',
        ),
        isNull,
      );
    });

    test('retains URI format for IDs outside the compact format', () {
      final payload = InventoryQrCodec.encodePortableInventoryItemId(
        'item-123',
      );
      expect(payload, 'hitthedeck://inventory/item-123');
      expect(InventoryQrCodec.tryParseInventoryItemId(payload), 'item-123');
    });
  });

  group('InventoryQrCodec.encodeInventoryItemId', () {
    test('creates the inventory QR URI', () {
      expect(
        InventoryQrCodec.encodeInventoryItemId('item-123'),
        'hitthedeck://inventory/item-123',
      );
    });

    test('trims the inventory item ID', () {
      expect(
        InventoryQrCodec.encodeInventoryItemId('  item-123  '),
        'hitthedeck://inventory/item-123',
      );
    });

    test('rejects an empty inventory item ID', () {
      expect(
        () => InventoryQrCodec.encodeInventoryItemId('   '),
        throwsArgumentError,
      );
    });
  });

  group('InventoryQrCodec.tryParseInventoryItemId', () {
    test('returns the inventory item ID from a valid QR value', () {
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'hitthedeck://inventory/item-123',
        ),
        'item-123',
      );
    });

    test('supports encoded inventory item IDs', () {
      final encoded = InventoryQrCodec.encodeInventoryItemId('item 123');

      expect(InventoryQrCodec.tryParseInventoryItemId(encoded), 'item 123');
    });

    test('rejects an unrelated web URL', () {
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'https://example.com/inventory/item-123',
        ),
        isNull,
      );
    });

    test('rejects another Hit the Deck QR type', () {
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'hitthedeck://contact/contact-123',
        ),
        isNull,
      );
    });

    test('rejects a QR with extra path segments', () {
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'hitthedeck://inventory/item-123/extra',
        ),
        isNull,
      );
    });

    test('rejects a QR with query parameters', () {
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'hitthedeck://inventory/item-123?test=true',
        ),
        isNull,
      );
    });

    test('rejects a QR with a fragment', () {
      expect(
        InventoryQrCodec.tryParseInventoryItemId(
          'hitthedeck://inventory/item-123#test',
        ),
        isNull,
      );
    });

    test('rejects an empty value', () {
      expect(InventoryQrCodec.tryParseInventoryItemId('   '), isNull);
    });
  });
}
