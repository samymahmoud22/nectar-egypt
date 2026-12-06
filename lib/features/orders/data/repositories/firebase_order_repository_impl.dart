import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../../../../core/config/backend_config.dart';
import '../../../../core/firebase/firebase_bootstrap.dart';
import '../../../addresses/data/models/address_model.dart';
import '../../../addresses/domain/entities/address_entity.dart';
import '../../../cart/domain/entities/cart_item.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/order_repository.dart';
import '../models/order_model.dart';

class FirebaseOrderRepositoryImpl implements OrderRepository {
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  void _ensureConfigured() {
    if (!FirebaseBootstrap.isReady) {
      throw Exception(
        'Firebase is not connected yet. Run `flutterfire configure` first (Free Spark Plan).',
      );
    }
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Please sign in first.');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  @override
  Future<PromoCodeResult> validatePromoCode({
    required String code,
    required double subtotal,
  }) async {
    _ensureConfigured();
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      throw Exception('Please enter a promo code.');
    }

    final doc = await _firestore
        .collection('promo_codes')
        .doc(normalized)
        .get();
    if (!doc.exists || doc.data() == null) {
      throw Exception('Invalid promo code.');
    }

    final data = doc.data()!;
    final isActive = (data['isActive'] as bool?) ?? false;
    if (!isActive) {
      throw Exception('This promo code is no longer active.');
    }

    final expiresAtRaw = data['expiresAt'];
    if (expiresAtRaw is Timestamp &&
        expiresAtRaw.toDate().isBefore(DateTime.now())) {
      throw Exception('This promo code has expired.');
    }

    final minOrder = (data['minOrderAmount'] as num?)?.toDouble() ?? 0.0;
    if (subtotal < minOrder) {
      throw Exception(
        'Minimum order EGP ${minOrder.toStringAsFixed(0)} required for $normalized.',
      );
    }

    final percent = (data['discountPercent'] as num?)?.toDouble() ?? 0.0;
    final fixed = (data['discountFixed'] as num?)?.toDouble() ?? 0.0;
    final maxDiscount = (data['maxDiscount'] as num?)?.toDouble();

    double discount = percent > 0 ? (subtotal * percent / 100.0) : fixed;
    if (maxDiscount != null && discount > maxDiscount) {
      discount = maxDiscount;
    }
    if (discount > subtotal) {
      discount = subtotal;
    }

    final desc = percent > 0
        ? '${percent.toStringAsFixed(0)}% off ($normalized)'
        : 'EGP ${discount.toStringAsFixed(0)} off ($normalized)';

    return PromoCodeResult(
      code: normalized,
      discountAmount: discount,
      description: desc,
    );
  }

  @override
  Future<OrderEntity> placeCashOnDeliveryOrder({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    String? promoCode,
    String? notes,
  }) async {
    _ensureConfigured();

    // If the free Node.js server is deployed, validate and execute through it.
    if (BackendConfig.hasServer) {
      final headers = await _authHeaders();
      final response = await http.post(
        BackendConfig.endpoint('/api/orders/cod'),
        headers: headers,
        body: json.encode({
          'items': cartItems
              .map((e) => {'productId': e.product.id, 'quantity': e.quantity})
              .toList(),
          'shippingAddress': AddressModel.fromEntity(shippingAddress).toMap(),
          'deliveryType': deliveryType == DeliveryType.express
              ? 'express'
              : 'standard',
          if (promoCode != null && promoCode.isNotEmpty) 'promoCode': promoCode,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        }),
      );
      final data = json.decode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(data['error'] ?? 'Failed to place order.');
      }
      final orderId = data['orderId'] as String;
      final snap = await _firestore.collection('orders').doc(orderId).get();
      return OrderModel.fromMap(snap.data()!, docId: snap.id);
    }

    throw Exception(
      'Checkout is not configured. Set BACKEND_URL to your order server.',
    );
  }

  @override
  Future<PaymobCheckoutSession> initiatePaymobCheckout({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    required PaymentMethodType paymentMethod,
    String? promoCode,
    String? notes,
  }) async {
    _ensureConfigured();
    if (!BackendConfig.hasServer) {
      throw Exception(
        'Online payment via Paymob requires deploying the free Node server (in server/ folder on Vercel or Render — no credit card required) and setting BACKEND_URL. Cash on Delivery works right now without a server!',
      );
    }

    final headers = await _authHeaders();
    final response = await http.post(
      BackendConfig.endpoint('/api/payments/paymob/intention'),
      headers: headers,
      body: json.encode({
        'items': cartItems
            .map((e) => {'productId': e.product.id, 'quantity': e.quantity})
            .toList(),
        'shippingAddress': AddressModel.fromEntity(shippingAddress).toMap(),
        'deliveryType': deliveryType == DeliveryType.express
            ? 'express'
            : 'standard',
        'paymentMethod': paymentMethod.apiValue,
        if (promoCode != null && promoCode.isNotEmpty) 'promoCode': promoCode,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      }),
    );

    final data = json.decode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        data['error'] ?? 'Failed to start Paymob checkout session.',
      );
    }

    return PaymobCheckoutSession(
      orderId: data['orderId'] as String,
      orderNumber: data['orderNumber'] as String,
      checkoutUrl: data['checkoutUrl'] as String,
    );
  }

  @override
  Stream<List<OrderEntity>> watchUserOrders(String userId) {
    if (!FirebaseBootstrap.isReady || userId.isEmpty) {
      return Stream.value([]);
    }
    return _firestore
        .collection('orders')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => OrderModel.fromMap(doc.data(), docId: doc.id))
              .toList(),
        );
  }

  @override
  Stream<OrderEntity?> watchOrder(String orderId) {
    if (!FirebaseBootstrap.isReady || orderId.isEmpty) {
      return Stream.value(null);
    }
    return _firestore.collection('orders').doc(orderId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return OrderModel.fromMap(doc.data()!, docId: doc.id);
    });
  }

  @override
  Future<void> cancelOrder(String orderId) async {
    _ensureConfigured();
    if (BackendConfig.hasServer) {
      final headers = await _authHeaders();
      final response = await http.post(
        BackendConfig.endpoint('/api/orders/cancel'),
        headers: headers,
        body: json.encode({'orderId': orderId}),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        throw Exception(data['error'] ?? 'Could not cancel order.');
      }
      return;
    }

    throw Exception('Configure BACKEND_URL to cancel orders securely.');
  }
}
