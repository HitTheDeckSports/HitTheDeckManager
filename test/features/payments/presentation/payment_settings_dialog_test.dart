import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hit_the_deck_manager/features/payments/application/payment_catalog.dart';
import 'package:hit_the_deck_manager/features/payments/presentation/payment_settings_dialog.dart';
import 'package:image/image.dart' as img;

class _FakeRepository implements PaymentCatalogRepository {
  final changes = <PaymentMethod>[];

  @override
  Stream<PaymentCatalog> watch() =>
      Stream.value(PaymentCatalog(overrides: changes, verified: true));

  @override
  String newId() => 'new-payment';

  @override
  Future<void> save(List<PaymentMethod> changes) async {
    this.changes.addAll(changes);
  }
}

void main() {
  testWidgets(
    'adding a payment method requires image and recipient confirmation',
    (tester) async {
      final repo = _FakeRepository();
      final bytes = img.encodePng(img.Image(width: 160, height: 160));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            paymentCatalogRepositoryProvider.overrideWithValue(repo),
            paymentCatalogProvider.overrideWith((ref) => repo.watch()),
            paymentImagePickerProvider.overrideWithValue(
              ({required bool logo}) async => bytes,
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showPaymentSettingsDialog(context),
                  child: const Text('Open settings'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('addPaymentMethodButton')));
      await tester.pumpAndSettle();

      final save = find.byKey(const Key('savePaymentMethodButton'));
      await tester.enterText(
        find.byKey(const Key('paymentMethodNameField')),
        'PayPal',
      );
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.tap(find.byKey(const Key('importPaymentQrButton')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.ensureVisible(
        find.byKey(const Key('confirmPaymentRecipient')),
      );
      await tester.tap(find.byKey(const Key('confirmPaymentRecipient')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(repo.changes, hasLength(1));
      expect(repo.changes.single.name, 'PayPal');
      expect(repo.changes.single.qrBytes, bytes);
    },
  );
}
