import '../../../addresses/domain/entities/address_entity.dart';
import '../../../cart/domain/entities/cart_item.dart';
import '../entities/order_entity.dart';

abstract class OrderRepository {
  Future<PromoCodeResult> validatePromoCode({
    required String code,
    required double subtotal,
  });

  Future<OrderEntity> placeCashOnDeliveryOrder({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    String? promoCode,
    String? notes,
  });

  Future<PaymobCheckoutSession> initiatePaymobCheckout({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    required PaymentMethodType paymentMethod,
    String? promoCode,
    String? notes,
  });

  Stream<List<OrderEntity>> watchUserOrders(String userId);
  Stream<OrderEntity?> watchOrder(String orderId);
  Future<void> cancelOrder(String orderId);
}
