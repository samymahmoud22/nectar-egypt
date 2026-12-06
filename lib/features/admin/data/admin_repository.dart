import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../../../core/config/backend_config.dart';
import '../../../core/firebase/firebase_bootstrap.dart';
import '../../orders/data/models/order_model.dart';
import '../../orders/domain/entities/order_entity.dart';
import '../../products/data/datasources/egypt_catalog_seed.dart';
import '../../products/data/models/product_model.dart';
import '../../products/domain/entities/product_entity.dart';
import '../domain/product_validation.dart';

class PromoCodeItem {
  final String code;
  final double discountPercent;
  final double discountFixed;
  final double minOrderAmount;
  final double? maxDiscount;
  final bool isActive;

  const PromoCodeItem({
    required this.code,
    this.discountPercent = 0,
    this.discountFixed = 0,
    this.minOrderAmount = 0,
    this.maxDiscount,
    this.isActive = true,
  });

  factory PromoCodeItem.fromMap(Map<String, dynamic> map, String id) {
    return PromoCodeItem(
      code: (map['code'] as String?) ?? id,
      discountPercent: (map['discountPercent'] as num?)?.toDouble() ?? 0,
      discountFixed: (map['discountFixed'] as num?)?.toDouble() ?? 0,
      minOrderAmount: (map['minOrderAmount'] as num?)?.toDouble() ?? 0,
      maxDiscount: (map['maxDiscount'] as num?)?.toDouble(),
      isActive: (map['isActive'] as bool?) ?? true,
    );
  }
}

class AdminRepository {
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  void _ensureConfigured() {
    if (!FirebaseBootstrap.isReady) {
      throw Exception('Firebase is not connected yet.');
    }
  }

  Stream<List<OrderEntity>> watchAllOrders() {
    if (!FirebaseBootstrap.isReady) return Stream.value([]);
    return _firestore
        .collection('orders')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => OrderModel.fromMap(d.data(), docId: d.id))
              .toList(),
        );
  }

  Stream<List<ProductEntity>> watchAllProducts() {
    if (!FirebaseBootstrap.isReady) return Stream.value([]);
    return _firestore
        .collection('products')
        .orderBy('id')
        .snapshots()
        .map(
          (snap) => snap.docs
              .where((d) => d.data()['isDeleted'] != true)
              .map((d) => ProductModel.fromJson(d.data()))
              .toList(),
        );
  }

  Stream<List<PromoCodeItem>> watchPromoCodes() {
    if (!FirebaseBootstrap.isReady) return Stream.value([]);
    return _firestore
        .collection('promo_codes')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => PromoCodeItem.fromMap(d.data(), d.id))
              .toList(),
        );
  }

  Future<void> updateOrderStatus({
    required String orderId,
    required OrderStatus status,
    String? driverName,
    String? driverPhone,
    String? driverVehicle,
    String? estimatedDeliveryText,
  }) async {
    _ensureConfigured();
    final statusStr = switch (status) {
      OrderStatus.pending => 'pending',
      OrderStatus.confirmed => 'confirmed',
      OrderStatus.preparing => 'preparing',
      OrderStatus.outForDelivery => 'out_for_delivery',
      OrderStatus.delivered => 'delivered',
      OrderStatus.cancelled => 'cancelled',
    };

    if (BackendConfig.hasServer) {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      final response = await http.post(
        BackendConfig.endpoint('/api/admin/orders/status'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({
          'orderId': orderId,
          'status': statusStr,
          'driverName': driverName,
          'driverPhone': driverPhone,
          'driverVehicle': driverVehicle,
          'estimatedDeliveryText': estimatedDeliveryText,
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        throw Exception(data['error'] ?? 'Failed to update order.');
      }
      return;
    }

    throw Exception('Configure BACKEND_URL to manage orders securely.');
  }

  Future<void> upsertProduct(
    ProductEntity product, {
    ProductEntity? existing,
  }) async {
    _ensureConfigured();
    ProductValidation.validate(product);
    final ref = _firestore.collection('products').doc('${product.id}');
    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (existing == null && snapshot.exists) {
        throw Exception('This product ID already exists. Please try again.');
      }
      if (existing != null &&
          (!snapshot.exists || snapshot.data()?['isDeleted'] == true)) {
        throw Exception('This product has been removed. Refresh the catalog.');
      }
      // Detect another editor or a checkout changing stock while the form is open.
      if (existing != null) {
        final current = ProductModel.fromJson(snapshot.data()!);
        if (current.title != existing.title ||
            current.description != existing.description ||
            current.category != existing.category ||
            current.price != existing.price ||
            current.originalPrice != existing.originalPrice ||
            current.image != existing.image ||
            current.unit != existing.unit ||
            current.nutrition != existing.nutrition ||
            current.isActive != existing.isActive ||
            (product.stock != existing.stock &&
                current.stock != existing.stock)) {
          throw Exception(
            'Product changed while editing. Reopen it and try again.',
          );
        }
      }
      tx.set(ref, {
        'id': product.id,
        'title': product.title.trim(),
        'description': product.description.trim(),
        'category': product.category.trim().toLowerCase(),
        'price': product.price,
        'originalPrice': product.originalPrice,
        'unit': product.unit.trim(),
        if (existing == null || product.stock != existing.stock)
          'stock': product.stock,
        'image': product.image.trim(),
        'nutrition': product.nutrition.trim(),
        'isActive': product.isActive,
        if (existing == null) ...{
          'sold': 0,
          'views': 0,
          'rating': 0,
          'reviewCount': 0,
          'isDeleted': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  Future<void> setProductVisibility(ProductEntity product, bool visible) async {
    _ensureConfigured();
    final ref = _firestore.collection('products').doc('${product.id}');
    await _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists || snapshot.data()?['isDeleted'] == true) {
        throw Exception('This product has been removed.');
      }
      tx.update(ref, {
        'isActive': visible,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteProduct(ProductEntity product) async {
    _ensureConfigured();
    // Keep inventory references and historical reviews intact for existing orders.
    await _firestore.collection('products').doc('${product.id}').update({
      'isActive': false,
      'isDeleted': true,
      'deletedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> uploadProductImage(XFile imageFile, int productId) async {
    _ensureConfigured();
    final bytes = await imageFile.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      throw Exception('Choose an image smaller than 5 MB.');
    }
    final extension = imageFile.name.split('.').last.toLowerCase();
    final type = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => throw Exception('Choose a JPEG, PNG or WebP image.'),
    };
    final ref = FirebaseStorage.instance.ref().child(
      'products/$productId-${DateTime.now().microsecondsSinceEpoch}.$extension',
    );
    await ref.putData(bytes, SettableMetadata(contentType: type));
    return ref.getDownloadURL();
  }

  Future<void> upsertPromoCode(PromoCodeItem promo) async {
    _ensureConfigured();
    final code = promo.code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9_-]{2,30}$').hasMatch(code) ||
        !promo.discountPercent.isFinite ||
        promo.discountPercent < 0 ||
        promo.discountPercent > 100 ||
        !promo.discountFixed.isFinite ||
        promo.discountFixed < 0 ||
        !promo.minOrderAmount.isFinite ||
        promo.minOrderAmount < 0 ||
        (promo.maxDiscount != null &&
            (!promo.maxDiscount!.isFinite || promo.maxDiscount! < 0))) {
      throw ArgumentError(
        'Enter a valid code and non-negative discount values (percent up to 100).',
      );
    }
    await _firestore.collection('promo_codes').doc(code).set({
      'code': code,
      'discountPercent': promo.discountPercent,
      'discountFixed': promo.discountFixed,
      'minOrderAmount': promo.minOrderAmount,
      'maxDiscount': promo.maxDiscount,
      'isActive': promo.isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> seedInitialCatalog() async {
    _ensureConfigured();
    await _firestore.runTransaction((tx) async {
      final refs = [
        for (final item in egyptCatalogSeedJson)
          _firestore.collection('products').doc('${item['id']}'),
      ];
      final snapshots = [for (final ref in refs) await tx.get(ref)];
      for (var i = 0; i < refs.length; i++) {
        if (!snapshots[i].exists) {
          tx.set(refs[i], {
            ...egyptCatalogSeedJson[i],
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    });
  }
}
