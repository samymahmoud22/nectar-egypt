import 'package:equatable/equatable.dart';
import '../../../addresses/domain/entities/address_entity.dart';

enum OrderStatus {
  pending,
  confirmed,
  preparing,
  outForDelivery,
  delivered,
  cancelled;

  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.preparing:
        return 'Packed & Preparing';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  int get stepIndex {
    switch (this) {
      case OrderStatus.pending:
      case OrderStatus.confirmed:
        return 0;
      case OrderStatus.preparing:
        return 1;
      case OrderStatus.outForDelivery:
        return 2;
      case OrderStatus.delivered:
        return 3;
      case OrderStatus.cancelled:
        return -1;
    }
  }
}

enum PaymentMethodType {
  cashOnDelivery,
  paymobCard,
  paymobWallet;

  String get apiValue {
    switch (this) {
      case PaymentMethodType.cashOnDelivery:
        return 'cash_on_delivery';
      case PaymentMethodType.paymobCard:
        return 'paymob_card';
      case PaymentMethodType.paymobWallet:
        return 'paymob_wallet';
    }
  }

  String get displayName {
    switch (this) {
      case PaymentMethodType.cashOnDelivery:
        return 'Cash on Delivery (الدفع عند الاستلام)';
      case PaymentMethodType.paymobCard:
        return 'Paymob - Bank Card (Visa / Mastercard / Meeza)';
      case PaymentMethodType.paymobWallet:
        return 'Paymob - Mobile Wallet (Vodafone / Orange / Etisalat)';
    }
  }

  bool get isPaymob =>
      this == PaymentMethodType.paymobCard ||
      this == PaymentMethodType.paymobWallet;
}

enum PaymentStatus {
  pending,
  paid,
  failed,
  refunded;

  String get label {
    switch (this) {
      case PaymentStatus.pending:
        return 'Pending Payment';
      case PaymentStatus.paid:
        return 'Paid';
      case PaymentStatus.failed:
        return 'Payment Failed';
      case PaymentStatus.refunded:
        return 'Refunded';
    }
  }
}

enum DeliveryType { standard, express }

class OrderItemEntity extends Equatable {
  final int productId;
  final String title;
  final String image;
  final String unit;
  final double unitPrice;
  final int quantity;

  const OrderItemEntity({
    required this.productId,
    required this.title,
    required this.image,
    required this.unit,
    required this.unitPrice,
    required this.quantity,
  });

  double get lineTotal => unitPrice * quantity;

  @override
  List<Object?> get props => [
    productId,
    title,
    image,
    unit,
    unitPrice,
    quantity,
  ];
}

class OrderStatusUpdate extends Equatable {
  final OrderStatus status;
  final String title;
  final String description;
  final DateTime timestamp;

  const OrderStatusUpdate({
    required this.status,
    required this.title,
    required this.description,
    required this.timestamp,
  });

  @override
  List<Object?> get props => [status, title, description, timestamp];
}

class PromoCodeResult extends Equatable {
  final String code;
  final double discountAmount;
  final String description;

  const PromoCodeResult({
    required this.code,
    required this.discountAmount,
    required this.description,
  });

  @override
  List<Object?> get props => [code, discountAmount, description];
}

class PaymobCheckoutSession extends Equatable {
  final String orderId;
  final String orderNumber;
  final String checkoutUrl;

  const PaymobCheckoutSession({
    required this.orderId,
    required this.orderNumber,
    required this.checkoutUrl,
  });

  @override
  List<Object?> get props => [orderId, orderNumber, checkoutUrl];
}

class OrderEntity extends Equatable {
  final String id;
  final String orderNumber;
  final String userId;
  final List<OrderItemEntity> items;
  final double subtotal;
  final double deliveryFee;
  final double codFee;
  final double discountAmount;
  final double totalAmount;
  final String currency;
  final String? promoCode;
  final PaymentMethodType paymentMethod;
  final PaymentStatus paymentStatus;
  final String? paymobOrderId;
  final String? paymobTransactionId;
  final OrderStatus status;
  final DeliveryType deliveryType;
  final AddressEntity shippingAddress;
  final String? driverName;
  final String? driverPhone;
  final String? driverVehicle;
  final String estimatedDeliveryText;
  final String? notes;
  final List<OrderStatusUpdate> statusHistory;
  final DateTime createdAt;
  final DateTime updatedAt;

  const OrderEntity({
    required this.id,
    required this.orderNumber,
    required this.userId,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.codFee,
    required this.discountAmount,
    required this.totalAmount,
    this.currency = 'EGP',
    this.promoCode,
    required this.paymentMethod,
    required this.paymentStatus,
    this.paymobOrderId,
    this.paymobTransactionId,
    required this.status,
    required this.deliveryType,
    required this.shippingAddress,
    this.driverName,
    this.driverPhone,
    this.driverVehicle,
    this.estimatedDeliveryText = 'Within 60 - 90 mins',
    this.notes,
    this.statusHistory = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  bool get canCancel =>
      paymentStatus != PaymentStatus.paid &&
      (status == OrderStatus.pending || status == OrderStatus.confirmed);

  @override
  List<Object?> get props => [
    id,
    orderNumber,
    userId,
    items,
    subtotal,
    deliveryFee,
    codFee,
    discountAmount,
    totalAmount,
    currency,
    promoCode,
    paymentMethod,
    paymentStatus,
    paymobOrderId,
    paymobTransactionId,
    status,
    deliveryType,
    shippingAddress,
    driverName,
    driverPhone,
    driverVehicle,
    estimatedDeliveryText,
    notes,
    statusHistory,
    createdAt,
    updatedAt,
  ];
}
