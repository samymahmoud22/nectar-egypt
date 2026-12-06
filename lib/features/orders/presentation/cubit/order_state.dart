import 'package:equatable/equatable.dart';
import '../../domain/entities/order_entity.dart';

abstract class OrderState extends Equatable {
  const OrderState();

  @override
  List<Object?> get props => [];
}

class OrderIdleState extends OrderState {}

class OrderSubmittingState extends OrderState {}

class OrderCodSuccessState extends OrderState {
  final OrderEntity order;

  const OrderCodSuccessState(this.order);

  @override
  List<Object?> get props => [order];
}

class OrderPaymobReadyState extends OrderState {
  final PaymobCheckoutSession session;

  const OrderPaymobReadyState(this.session);

  @override
  List<Object?> get props => [session];
}

class OrderFailureState extends OrderState {
  final String message;

  const OrderFailureState(this.message);

  @override
  List<Object?> get props => [message];
}
