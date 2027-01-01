final class InventoryQrCodec {
  const InventoryQrCodec._();

  static const String scheme = 'hitthedeck';
  static const String inventoryHost = 'inventory';

  /// Versioned compact representation for small thermal labels. The 20-character
  /// Firestore auto-ID is encoded losslessly into 22 QR-alphanumeric characters.
  static const String portablePrefix = 'HT:';
  static const String _idDigits =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  static const String _labelDigits =
      r'0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ$%*+-./';
  static final BigInt _idBase = BigInt.from(_idDigits.length);
  static final BigInt _labelBase = BigInt.from(_labelDigits.length);
  static const int _idLength = 20;
  static const int _labelLength = 22;

  /// Falls back to the existing URI for IDs outside the Firestore auto-ID format.
  static String encodePortableInventoryItemId(String itemId) {
    final id = itemId.trim();
    if (id.length != _idLength) {
      return encodeInventoryItemId(id);
    }
    var value = BigInt.zero;
    for (var i = 0; i < id.length; i++) {
      final digit = _idDigits.indexOf(id[i]);
      if (digit < 0) {
        return encodeInventoryItemId(id);
      }
      value = value * _idBase + BigInt.from(digit);
    }
    final result = List<String>.filled(_labelLength, _labelDigits[0]);
    for (var i = result.length - 1; i >= 0; i--) {
      result[i] = _labelDigits[(value % _labelBase).toInt()];
      value ~/= _labelBase;
    }
    if (value != BigInt.zero) {
      throw StateError('Inventory ID exceeds compact QR capacity.');
    }
    return '$portablePrefix${result.join()}';
  }

  static String? _decodePortableInventoryItemId(String payload) {
    if (payload.length != portablePrefix.length + _labelLength) {
      return null;
    }
    var value = BigInt.zero;
    for (var i = portablePrefix.length; i < payload.length; i++) {
      final digit = _labelDigits.indexOf(payload[i]);
      if (digit < 0) {
        return null;
      }
      value = value * _labelBase + BigInt.from(digit);
    }
    final result = List<String>.filled(_idLength, _idDigits[0]);
    for (var i = result.length - 1; i >= 0; i--) {
      result[i] = _idDigits[(value % _idBase).toInt()];
      value ~/= _idBase;
    }
    // Reject unused numbers in the base-43 representation.
    return value == BigInt.zero ? result.join() : null;
  }

  static String encodeInventoryItemId(String itemId) {
    final normalizedItemId = itemId.trim();

    if (normalizedItemId.isEmpty) {
      throw ArgumentError.value(
        itemId,
        'itemId',
        'Inventory item ID cannot be empty.',
      );
    }

    return Uri(
      scheme: scheme,
      host: inventoryHost,
      pathSegments: [normalizedItemId],
    ).toString();
  }

  static String? tryParseInventoryItemId(String rawValue) {
    final normalizedValue = rawValue.trim();

    if (normalizedValue.isEmpty) {
      return null;
    }

    if (normalizedValue.startsWith(portablePrefix)) {
      return _decodePortableInventoryItemId(normalizedValue);
    }

    final uri = Uri.tryParse(normalizedValue);

    if (uri == null ||
        uri.scheme != scheme ||
        uri.host != inventoryHost ||
        uri.pathSegments.length != 1 ||
        uri.pathSegments.single.trim().isEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }

    return uri.pathSegments.single;
  }
}
