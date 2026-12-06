import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';
import '../models/product_model.dart';
import 'egypt_catalog_seed.dart';

abstract class ProductRemoteDataSource {
  Future<List<ProductModel>> getProducts();
  Future<void> seedDefaultProductsIfEmpty();
}

class ProductRemoteDataSourceImpl implements ProductRemoteDataSource {
  @override
  Future<List<ProductModel>> getProducts() async {
    if (!FirebaseBootstrap.isReady) {
      return getEgyptCatalogSeedModels();
    }

    final firestore = FirebaseFirestore.instance;
    final snapshot = await firestore
        .collection('products')
        .where('isActive', isEqualTo: true)
        .get();

    return snapshot.docs
        .map((doc) => ProductModel.fromJson(doc.data()))
        .toList();
  }

  @override
  Future<void> seedDefaultProductsIfEmpty() async {
    if (!FirebaseBootstrap.isReady) return;
    final firestore = FirebaseFirestore.instance;
    final existing = await firestore.collection('products').limit(1).get();
    if (existing.docs.isNotEmpty) return;

    final batch = firestore.batch();
    for (final item in egyptCatalogSeedJson) {
      final docRef = firestore.collection('products').doc('${item['id']}');
      batch.set(docRef, {
        ...item,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}
