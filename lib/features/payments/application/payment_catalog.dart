import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../authentication/presentation/providers/authorization_providers.dart';

const maxPaymentQrBytes = 800 * 1024;
const maxPaymentLogoBytes = 100 * 1024;

class PaymentMethod {
  const PaymentMethod({
    required this.id,
    required this.name,
    required this.order,
    this.enabled = true,
    this.removed = false,
    this.revision = 0,
    this.qrBytes,
    this.logoBytes,
  });

  final String id;
  final String name;
  final int order;
  final bool enabled;
  final bool removed;
  final int revision;
  final Uint8List? qrBytes;
  final Uint8List? logoBytes;

  static const defaults = [
    PaymentMethod(id: 'zelle', name: 'Zelle', order: 0),
    PaymentMethod(id: 'cash_app', name: 'Cash App', order: 1),
    PaymentMethod(id: 'venmo', name: 'Venmo', order: 2),
  ];

  bool get hasBuiltInImage => defaults.any((method) => method.id == id);
  bool get hasQr => qrBytes != null || hasBuiltInImage;

  PaymentMethod copyWith({
    String? name,
    int? order,
    bool? enabled,
    bool? removed,
    Uint8List? qrBytes,
    Uint8List? logoBytes,
    bool clearLogo = false,
  }) {
    return PaymentMethod(
      id: id,
      name: name ?? this.name,
      order: order ?? this.order,
      enabled: enabled ?? this.enabled,
      removed: removed ?? this.removed,
      revision: revision,
      qrBytes: qrBytes ?? this.qrBytes,
      logoBytes: clearLogo ? null : logoBytes ?? this.logoBytes,
    );
  }

  PaymentMethod asRemoved() => PaymentMethod(
    id: id,
    name: name,
    order: order,
    enabled: false,
    removed: true,
    revision: revision,
  );

  factory PaymentMethod.fromMap(String id, Map<String, dynamic> data) {
    return PaymentMethod(
      id: id,
      name: data['name'] as String,
      order: data['order'] as int,
      enabled: data['enabled'] as bool,
      removed: data['removed'] as bool,
      revision: data['revision'] as int,
      qrBytes: (data['qrImage'] as Blob?)?.bytes,
      logoBytes: (data['logoImage'] as Blob?)?.bytes,
    );
  }

  Map<String, Object?> toMap(String uid) => {
    'name': name,
    'order': order,
    'enabled': enabled,
    'removed': removed,
    'revision': revision + 1,
    'qrImage': qrBytes == null ? null : Blob(qrBytes!),
    'logoImage': logoBytes == null ? null : Blob(logoBytes!),
    'updatedBy': uid,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

class PaymentCatalog {
  PaymentCatalog({
    required Iterable<PaymentMethod> overrides,
    required this.verified,
  }) : methods = _merge(overrides);

  final bool verified;
  final List<PaymentMethod> methods;

  List<PaymentMethod> get enabledMethods =>
      methods.where((method) => method.enabled && method.hasQr).toList();

  PaymentMethod? find(String id) {
    for (final method in methods) {
      if (method.id == id) return method;
    }
    return null;
  }

  static List<PaymentMethod> _merge(Iterable<PaymentMethod> overrides) {
    final byId = {
      for (final method in PaymentMethod.defaults) method.id: method,
      for (final method in overrides) method.id: method,
    };
    final result = byId.values.where((method) => !method.removed).toList()
      ..sort((a, b) {
        final order = a.order.compareTo(b.order);
        return order == 0 ? a.id.compareTo(b.id) : order;
      });
    return List.unmodifiable(result);
  }
}

abstract interface class PaymentCatalogRepository {
  Stream<PaymentCatalog> watch();
  String newId();
  Future<void> save(List<PaymentMethod> changes);
}

class FirestorePaymentCatalogRepository implements PaymentCatalogRepository {
  FirestorePaymentCatalogRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('payment_methods');

  @override
  Stream<PaymentCatalog> watch() => _collection
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => PaymentCatalog(
          verified:
              !snapshot.metadata.isFromCache &&
              !snapshot.metadata.hasPendingWrites,
          overrides: snapshot.docs.map(
            (document) => PaymentMethod.fromMap(document.id, document.data()),
          ),
        ),
      );

  @override
  String newId() => _collection.doc().id;

  @override
  Future<void> save(List<PaymentMethod> changes) async {
    if (changes.isEmpty) return;
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Sign in again before editing payments.');

    // A server transaction prevents two devices from silently overwriting
    // each other's payment destinations or reordering from stale data.
    await _db.runTransaction((transaction) async {
      for (final method in changes) {
        final document = await transaction.get(_collection.doc(method.id));
        final actualRevision = document.data()?['revision'] as int? ?? 0;
        if (actualRevision != method.revision) {
          throw StateError('Payment settings changed. Refresh and try again.');
        }
      }
      for (final method in changes) {
        transaction.set(_collection.doc(method.id), method.toMap(uid));
      }
    });
  }
}

final paymentCatalogRepositoryProvider = Provider<PaymentCatalogRepository>(
  (ref) => FirestorePaymentCatalogRepository(
    FirebaseFirestore.instance,
    FirebaseAuth.instance,
  ),
);

final paymentCatalogProvider = StreamProvider.autoDispose<PaymentCatalog>((
  ref,
) {
  final session = ref.watch(authenticatedSessionProvider).value;
  if (session == null) {
    return Stream.value(PaymentCatalog(overrides: const [], verified: false));
  }
  return ref.watch(paymentCatalogRepositoryProvider).watch();
});
