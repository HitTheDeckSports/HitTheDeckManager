import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/formatting/currency_formatter.dart';
import '../qr/inventory_qr_codec.dart';
import 'cplm10_printer_service.dart';
import 'inventory_label_data.dart';

/// Produces a 30 x 15 mm landscape label with an oversized compact QR code.
/// Text stays outside the four-module QR quiet zone and is never truncated.
final class Cplm10LabelRenderer {
  const Cplm10LabelRenderer._();

  static const int _width = Cplm10PrinterService.labelWidth;
  static const int _height = Cplm10PrinterService.labelHeight;
  static const int _margin = 4;
  static const int _quietModules = 4;

  static Future<Uint8List> render(InventoryLabelData label) async {
    final inventoryNumber = label.inventoryNumber.trim();
    if (inventoryNumber.isEmpty || inventoryNumber == 'Not assigned') {
      throw ArgumentError(
        'A printed label requires an assigned inventory number.',
      );
    }
    final itemId = InventoryQrCodec.tryParseInventoryItemId(label.qrValue);
    if (itemId == null) {
      throw ArgumentError('The inventory QR value is not recognized.');
    }
    final payload = InventoryQrCodec.encodePortableInventoryItemId(itemId);
    final QrCode code;
    if (payload.startsWith(InventoryQrCodec.portablePrefix)) {
      // Exactly 25 alphanumeric characters fit in version 1, error level L.
      // Version 1 enables three printer dots/module and a four-module quiet zone.
      code = QrCode(1, QrErrorCorrectLevel.L)..addAlphaNumeric(payload);
    } else {
      final validation = QrValidator.validate(
        data: payload,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
      );
      final fallback = validation.qrCode;
      if (!validation.isValid || fallback == null) {
        throw ArgumentError('The inventory QR value could not be encoded.');
      }
      code = fallback;
    }
    final qr = QrImage(code);
    final totalModules = qr.moduleCount + 2 * _quietModules;
    final dots = math.min(3, (_height - 2 * _margin) ~/ totalModules);
    if (dots < 2) {
      throw ArgumentError(
        'The inventory QR value is too dense for CPLM10 labels.',
      );
    }
    final side = totalModules * dots;
    final top = (_height - side) ~/ 2;
    final textLeft = _margin + side + 7;
    final textWidth = (_width - _margin - textLeft).toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
    final ink = ui.Paint()
      ..color = const ui.Color(0xFF000000)
      ..isAntiAlias = false;

    for (var row = 0; row < qr.moduleCount; row++) {
      for (var column = 0; column < qr.moduleCount; column++) {
        if (qr.isDark(row, column)) {
          canvas.drawRect(
            ui.Rect.fromLTWH(
              (_margin + (column + _quietModules) * dots).toDouble(),
              (top + (row + _quietModules) * dots).toDouble(),
              dots.toDouble(),
              dots.toDouble(),
            ),
            ink,
          );
        }
      }
    }

    final askingPrice = label.askingPriceCents;
    final price = askingPrice == null
        ? 'NO PRICE'
        : CurrencyFormatter.formatCents(askingPrice);
    // Three independent lines, all outside the complete QR quiet zone.
    _drawText(canvas, 'HIT THE DECK', textLeft, 6, textWidth, 12, 9);
    _drawText(canvas, inventoryNumber, textLeft, 26, textWidth, 17, 10);
    _drawText(canvas, price, textLeft, 55, textWidth, 23, 12);

    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(_width, _height);
      try {
        final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (raw == null) {
          throw StateError('Label raster could not be generated.');
        }
        final bitmap = Uint8List(_width * _height);
        for (var i = 0; i < bitmap.length; i++) {
          bitmap[i] = raw.getUint8(i * 4) < 128 ? 1 : 0;
        }
        return bitmap;
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  static void _drawText(
    ui.Canvas canvas,
    String text,
    int left,
    int top,
    double width,
    double initialSize,
    double minimumSize,
  ) {
    for (var size = initialSize; size >= minimumSize; size--) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: const ui.Color(0xFF000000),
            fontFamily: 'monospace',
            fontSize: size,
            fontWeight: ui.FontWeight.w600,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
        maxLines: 1,
      );
      try {
        painter.layout();
        if (!painter.didExceedMaxLines &&
            painter.width <= width &&
            top + painter.height <= _height - _margin) {
          painter.paint(canvas, ui.Offset(left.toDouble(), top.toDouble()));
          return;
        }
      } finally {
        painter.dispose();
      }
    }
    throw ArgumentError('Label text is too long to print without truncation.');
  }
}
