import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../addresses/domain/entities/address_entity.dart';
import '../../../cart/domain/entities/cart_item.dart';
import '../../domain/entities/order_entity.dart';
import '../../domain/repositories/order_repository.dart';
import 'order_state.dart';

class OrderCubit extends Cubit<OrderState> {
  final OrderRepository _repository;

  OrderCubit(this._repository) : super(OrderIdleState());

  Future<PromoCodeResult> validatePromoCode({
    required String code,
    required double subtotal,
  }) {
    return _repository.validatePromoCode(code: code, subtotal: subtotal);
  }

  Future<OrderEntity?> placeCashOnDeliveryOrder({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    String? promoCode,
    String? notes,
  }) async {
    emit(OrderSubmittingState());
    try {
      final order = await _repository.placeCashOnDeliveryOrder(
        userId: userId,
        cartItems: cartItems,
        shippingAddress: shippingAddress,
        deliveryType: deliveryType,
        promoCode: promoCode,
        notes: notes,
      );
      emit(OrderCodSuccessState(order));
      return order;
    } catch (e) {
      emit(OrderFailureState(e.toString().replaceFirst('Exception: ', '')));
      return null;
    }
  }

  Future<PaymobCheckoutSession?> initiatePaymobCheckout({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    required PaymentMethodType paymentMethod,
    String? promoCode,
    String? notes,
  }) async {
    emit(OrderSubmittingState());
    try {
      final session = await _repository.initiatePaymobCheckout(
        userId: userId,
        cartItems: cartItems,
        shippingAddress: shippingAddress,
        deliveryType: deliveryType,
        paymentMethod: paymentMethod,
        promoCode: promoCode,
        notes: notes,
      );
      emit(OrderPaymobReadyState(session));
      return session;
    } catch (e) {
      emit(OrderFailureState(e.toString().replaceFirst('Exception: ', '')));
      return null;
    }
  }

  Stream<List<OrderEntity>> watchUserOrders(String userId) {
    return _repository.watchUserOrders(userId);
  }

  Stream<OrderEntity?> watchOrder(String orderId) {
    return _repository.watchOrder(orderId);
  }

  Future<String?> cancelOrder(String orderId) async {
    try {
      await _repository.cancelOrder(orderId);
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  void resetState() {
    emit(OrderIdleState());
  }
}
