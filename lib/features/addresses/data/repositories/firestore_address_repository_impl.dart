import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';
import '../../domain/entities/address_entity.dart';
import '../../domain/repositories/address_repository.dart';
import '../models/address_model.dart';

class FirestoreAddressRepositoryImpl implements AddressRepository {
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(String userId) {
    return _firestore.collection('users').doc(userId).collection('addresses');
  }

  void _ensureConfigured() {
    if (!FirebaseBootstrap.isReady) {
      throw Exception(
        'Firebase is not connected yet. Run `flutterfire configure` to save delivery addresses.',
      );
    }
  }

  @override
  Future<List<AddressEntity>> getAddresses(String userId) async {
    if (!FirebaseBootstrap.isReady || userId.isEmpty) {
      return [];
    }
    final snapshot = await _collection(userId)
        .orderBy('isDefault', descending: true)
        .get();
    return snapshot.docs
        .map((doc) => AddressModel.fromMap(doc.data(), docId: doc.id))
        .toList();
  }

  @override
  Future<AddressEntity> saveAddress(
    String userId,
    AddressEntity address,
  ) async {
    _ensureConfigured();
    final col = _collection(userId);
    final isNew = address.id.isEmpty;
    final docRef = isNew ? col.doc() : col.doc(address.id);

    final batch = _firestore.batch();
    if (address.isDefault) {
      final existing = await col.where('isDefault', isEqualTo: true).get();
      for (final doc in existing.docs) {
        if (doc.id != docRef.id) {
          batch.update(doc.reference, {'isDefault': false});
        }
      }
    }

    final savedModel = AddressModel.fromEntity(
      address.copyWith(id: docRef.id),
    );
    batch.set(docRef, {
      ...savedModel.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      if (isNew) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
    return savedModel;
  }

  @override
  Future<void> deleteAddress(String userId, String addressId) async {
    _ensureConfigured();
    await _collection(userId).doc(addressId).delete();
  }

  @override
  Future<void> setDefaultAddress(String userId, String addressId) async {
    _ensureConfigured();
    final col = _collection(userId);
    final docs = await col.get();
    final batch = _firestore.batch();
    for (final doc in docs.docs) {
      batch.update(doc.reference, {'isDefault': doc.id == addressId});
    }
    await batch.commit();
  }
}
