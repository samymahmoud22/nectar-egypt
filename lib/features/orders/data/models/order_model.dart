import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../addresses/data/models/address_model.dart';
import '../../domain/entities/order_entity.dart';

class OrderModel extends OrderEntity {
  const OrderModel({
    required super.id,
    required super.orderNumber,
    required super.userId,
    required super.items,
    required super.subtotal,
    required super.deliveryFee,
    required super.codFee,
    required super.discountAmount,
    required super.totalAmount,
    super.currency,
    super.promoCode,
    required super.paymentMethod,
    required super.paymentStatus,
    super.paymobOrderId,
    super.paymobTransactionId,
    required super.status,
    required super.deliveryType,
    required super.shippingAddress,
    super.driverName,
    super.driverPhone,
    super.driverVehicle,
    super.estimatedDeliveryText,
    super.notes,
    super.statusHistory,
    required super.createdAt,
    required super.updatedAt,
  });

  static DateTime _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  static OrderStatus parseOrderStatus(String? raw) {
    switch (raw) {
      case 'confirmed':
        return OrderStatus.confirmed;
      case 'preparing':
        return OrderStatus.preparing;
      case 'out_for_delivery':
      case 'outForDelivery':
        return OrderStatus.outForDelivery;
      case 'delivered':
        return OrderStatus.delivered;
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.pending;
    }
  }

  static PaymentMethodType parsePaymentMethod(String? raw) {
    switch (raw) {
      case 'paymob_card':
      case 'paymobCard':
        return PaymentMethodType.paymobCard;
      case 'paymob_wallet':
      case 'paymobWallet':
        return PaymentMethodType.paymobWallet;
      default:
        return PaymentMethodType.cashOnDelivery;
    }
  }

  static PaymentStatus parsePaymentStatus(String? raw) {
    switch (raw) {
      case 'paid':
        return PaymentStatus.paid;
      case 'failed':
        return PaymentStatus.failed;
      case 'refunded':
        return PaymentStatus.refunded;
      default:
        return PaymentStatus.pending;
    }
  }

  static DeliveryType parseDeliveryType(String? raw) {
    return raw == 'express' ? DeliveryType.express : DeliveryType.standard;
  }

  factory OrderModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    final rawItems = (map['items'] as List<dynamic>? ?? []);
    final items = rawItems.map((entry) {
      final m = Map<String, dynamic>.from(entry as Map);
      return OrderItemEntity(
        productId: (m['productId'] as num).toInt(),
        title: (m['title'] as String?) ?? '',
        image: (m['image'] as String?) ?? '',
        unit: (m['unit'] as String?) ?? '1kg',
        unitPrice: (m['unitPrice'] as num).toDouble(),
        quantity: (m['quantity'] as num).toInt(),
      );
    }).toList();

    final rawHistory = (map['statusHistory'] as List<dynamic>? ?? []);
    final history = rawHistory.map((entry) {
      final m = Map<String, dynamic>.from(entry as Map);
      return OrderStatusUpdate(
        status: parseOrderStatus(m['status'] as String?),
        title: (m['title'] as String?) ?? '',
        description: (m['description'] as String?) ?? '',
        timestamp: _parseDate(m['timestamp']),
      );
    }).toList();

    final addressMap = Map<String, dynamic>.from(
      (map['shippingAddress'] as Map?) ?? {},
    );

    return OrderModel(
      id: docId ?? (map['id'] as String? ?? ''),
      orderNumber: (map['orderNumber'] as String?) ?? '',
      userId: (map['userId'] as String?) ?? '',
      items: items,
      subtotal: (map['subtotal'] as num?)?.toDouble() ?? 0,
      deliveryFee: (map['deliveryFee'] as num?)?.toDouble() ?? 0,
      codFee: (map['codFee'] as num?)?.toDouble() ?? 0,
      discountAmount: (map['discountAmount'] as num?)?.toDouble() ?? 0,
      totalAmount: (map['totalAmount'] as num?)?.toDouble() ?? 0,
      currency: (map['currency'] as String?) ?? 'EGP',
      promoCode: map['promoCode'] as String?,
      paymentMethod: parsePaymentMethod(map['paymentMethod'] as String?),
      paymentStatus: parsePaymentStatus(map['paymentStatus'] as String?),
      paymobOrderId: map['paymobOrderId']?.toString(),
      paymobTransactionId: map['paymobTransactionId']?.toString(),
      status: parseOrderStatus(map['status'] as String?),
      deliveryType: parseDeliveryType(map['deliveryType'] as String?),
      shippingAddress: AddressModel.fromMap(addressMap),
      driverName: map['driverName'] as String?,
      driverPhone: map['driverPhone'] as String?,
      driverVehicle: map['driverVehicle'] as String?,
      estimatedDeliveryText:
          (map['estimatedDeliveryText'] as String?) ?? 'Within 60 - 90 mins',
      notes: map['notes'] as String?,
      statusHistory: history,
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
    );
  }
}
