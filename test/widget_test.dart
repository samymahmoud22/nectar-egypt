import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecommerce/core/config/egypt_locations.dart';
import 'package:ecommerce/core/localization/app_locale_cubit.dart';
import 'package:ecommerce/core/utils/app_formatters.dart';
import 'package:ecommerce/features/addresses/data/models/address_model.dart';
import 'package:ecommerce/features/addresses/domain/entities/address_entity.dart';
import 'package:ecommerce/features/addresses/domain/repositories/address_repository.dart';
import 'package:ecommerce/features/addresses/presentation/cubit/address_cubit.dart';
import 'package:ecommerce/features/auth/domain/entities/user_entity.dart';
import 'package:ecommerce/features/auth/domain/repositories/auth_repository.dart';
import 'package:ecommerce/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:ecommerce/features/cart/data/datasources/cart_local_data_source.dart';
import 'package:ecommerce/features/cart/domain/entities/cart_item.dart';
import 'package:ecommerce/features/cart/presentation/cubit/cart_cubit.dart';
import 'package:ecommerce/features/cart/presentation/widgets/checkout_bottom_sheet.dart';
import 'package:ecommerce/features/orders/data/models/order_model.dart';
import 'package:ecommerce/features/orders/domain/entities/order_entity.dart';
import 'package:ecommerce/features/orders/domain/repositories/order_repository.dart';
import 'package:ecommerce/features/orders/presentation/cubit/order_cubit.dart';
import 'package:ecommerce/features/products/data/models/product_model.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Stream<UserEntity?> get authStateChanges => const Stream.empty();
  @override
  UserEntity? get currentUser => null;
  @override
  Future<void> saveFcmToken() async {}
  @override
  Future<void> sendPasswordResetEmail(String email) async {}
  @override
  Future<UserEntity> signInWithEmail({
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> signOut() async {}
  @override
  Future<UserEntity> signUpWithEmail({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> updateProfile({required String name, required String phone}) async {}
  @override
  Future<void> updateUserLocation({required String zone, required String area}) async {}
  @override
  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    int? forceResendingToken,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(UserEntity user) onAutoVerified,
    required void Function(String message) onFailed,
  }) async {}
  @override
  Future<UserEntity> verifyPhoneOtp({
    required String verificationId,
    required String smsCode,
  }) => throw UnimplementedError();
}

class _FakeAddressRepository implements AddressRepository {
  @override
  Future<void> deleteAddress(String userId, String addressId) async {}
  @override
  Future<List<AddressEntity>> getAddresses(String userId) async => [];
  @override
  Future<AddressEntity> saveAddress(String userId, AddressEntity address) async =>
      address;
  @override
  Future<void> setDefaultAddress(String userId, String addressId) async {}
}

class _FakeOrderRepository implements OrderRepository {
  @override
  Future<void> cancelOrder(String orderId) async {}
  @override
  Future<PaymobCheckoutSession> initiatePaymobCheckout({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    required PaymentMethodType paymentMethod,
    String? promoCode,
    String? notes,
  }) => throw UnimplementedError();
  @override
  Future<OrderEntity> placeCashOnDeliveryOrder({
    required String userId,
    required List<CartItem> cartItems,
    required AddressEntity shippingAddress,
    required DeliveryType deliveryType,
    String? promoCode,
    String? notes,
  }) => throw UnimplementedError();
  @override
  Future<PromoCodeResult> validatePromoCode({
    required String code,
    required double subtotal,
  }) => throw UnimplementedError();
  @override
  Stream<OrderEntity?> watchOrder(String orderId) => const Stream.empty();
  @override
  Stream<List<OrderEntity>> watchUserOrders(String userId) => const Stream.empty();
}

void main() {
  group('ProductModel Tests', () {
    test('should parse fromJson with backward-compatible defaults', () {
      final Map<String, dynamic> jsonMap = {
        'id': 1,
        'title': 'Fresh Strawberries',
        'description': 'Sweet and juicy red strawberries.',
        'category': 'fruits',
        'price': 65.0,
        'image': 'https://example.com/berry.png',
        'sold': 127,
        'views': 1405,
      };

      final result = ProductModel.fromJson(jsonMap);

      expect(result.id, 1);
      expect(result.title, 'Fresh Strawberries');
      expect(result.price, 65.0);
      expect(result.unit, '1kg');
      expect(result.stock, 50);
      expect(result.isInStock, true);
    });

    test('should convert toJson correctly', () {
      const model = ProductModel(
        id: 2,
        title: 'Ismailia Mangoes',
        description: 'Tropical and sweet mangoes.',
        category: 'fruits',
        price: 95.0,
        originalPrice: 120.0,
        image: 'https://example.com/mango.png',
        sold: 88,
        views: 312,
        unit: '1kg',
        stock: 15,
      );

      final result = model.toJson();

      expect(result['id'], 2);
      expect(result['price'], 95.0);
      expect(result['originalPrice'], 120.0);
      expect(result['stock'], 15);
      expect(model.hasDiscount, true);
    });
  });

  group('Egypt Formatters, Locations & Localization Tests', () {
    test('should format EGP price and validate Egyptian mobile numbers', () {
      expect(AppFormatters.formatPrice(125.5), 'EGP 125.50');
      expect(AppFormatters.normalizeEgyptPhone('01012345678'), '+201012345678');
      expect(AppFormatters.isValidEgyptMobile('01012345678'), true);
      expect(AppFormatters.isValidEgyptMobile('01912345678'), false);
    });

    test('should calculate delivery fee per Egyptian governorate', () {
      expect(
        EgyptLocations.deliveryFeeFor(zoneName: 'Cairo', isExpress: false),
        35.0,
      );
      expect(
        EgyptLocations.deliveryFeeFor(zoneName: 'Alexandria', isExpress: true),
        85.0,
      );
    });

    test('AppLocaleCubit toggles between English and Arabic', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final localeCubit = AppLocaleCubit(prefs);
      expect(localeCubit.state.languageCode, 'en');
      await localeCubit.toggleLocale();
      expect(localeCubit.state.languageCode, 'ar');
      await localeCubit.close();
    });
  });

  group('OrderModel & AddressModel Tests', () {
    test('should parse COD order and AddressModel with GPS cleanly', () {
      final order = OrderModel.fromMap({
        'orderNumber': '#EG-123456',
        'userId': 'uid_1',
        'items': [
          {
            'productId': 1,
            'title': 'Fresh Strawberries',
            'image': '',
            'unit': '500g',
            'unitPrice': 65.0,
            'quantity': 2,
          },
        ],
        'subtotal': 130.0,
        'deliveryFee': 35.0,
        'codFee': 0.0,
        'discountAmount': 0.0,
        'totalAmount': 165.0,
        'currency': 'EGP',
        'paymentMethod': 'cash_on_delivery',
        'paymentStatus': 'pending',
        'status': 'confirmed',
        'deliveryType': 'standard',
        'shippingAddress': const AddressModel(
          id: 'addr_1',
          label: 'Home',
          recipientName: 'Ahmed Ali',
          phone: '+201012345678',
          governorate: 'Cairo',
          area: 'Nasr City',
          street: 'Abbas El Akkad St',
          building: '12',
          latitude: 30.0609,
          longitude: 31.3344,
          isDefault: true,
        ).toMap(),
      }, docId: 'order_doc_1');

      expect(order.id, 'order_doc_1');
      expect(order.orderNumber, '#EG-123456');
      expect(order.paymentMethod, PaymentMethodType.cashOnDelivery);
      expect(order.status, OrderStatus.confirmed);
      expect(order.totalAmount, 165.0);
      expect(order.shippingAddress.area, 'Nasr City');
      expect(order.shippingAddress.hasGps, true);
    });
  });

  group('CartCubit Stock Enforcement & Sync Tests', () {
    test('should enforce stock limits and sync prices with catalog', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cubit = CartCubit(CartLocalDataSourceImpl(sharedPreferences: prefs));

      const limitedProduct = ProductModel(
        id: 99,
        title: 'Limited Olive Oil',
        description: 'Siwa olive oil',
        category: 'pantry',
        price: 300.0,
        image: '',
        sold: 10,
        views: 50,
        stock: 2,
      );

      expect(cubit.addToCart(limitedProduct), true);
      expect(cubit.addToCart(limitedProduct), true);
      expect(cubit.addToCart(limitedProduct), false);
      expect(cubit.totalItems, 2);
      expect(cubit.totalPrice, 600.0);

      // Sync with updated server price (320 EGP) and reduced stock (1)
      const updatedProduct = ProductModel(
        id: 99,
        title: 'Limited Olive Oil',
        description: 'Siwa olive oil',
        category: 'pantry',
        price: 320.0,
        image: '',
        sold: 11,
        views: 60,
        stock: 1,
      );
      cubit.syncWithCatalog([updatedProduct]);
      expect(cubit.totalItems, 1);
      expect(cubit.totalPrice, 320.0);

      await cubit.close();
    });
  });

  group('CheckoutBottomSheet Widget Test', () {
    testWidgets('shows Cash on Delivery and Paymob Egypt sections', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => AppLocaleCubit(prefs)),
            BlocProvider(create: (_) => AuthCubit(_FakeAuthRepository())),
            BlocProvider(create: (_) => AddressCubit(_FakeAddressRepository())),
            BlocProvider(create: (_) => OrderCubit(_FakeOrderRepository())),
            BlocProvider(
              create: (_) => CartCubit(
                CartLocalDataSourceImpl(sharedPreferences: prefs),
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: CheckoutBottomSheet(grandTotal: 200.0),
            ),
          ),
        ),
      );

      expect(
        find.text('Cash on Delivery (الدفع عند الاستلام)'),
        findsWidgets,
      );
      expect(find.text('Online Payment via Paymob Egypt'), findsOneWidget);
      expect(
        find.text('Bank Card (Visa / Mastercard / Meeza)'),
        findsOneWidget,
      );
      expect(
        find.text('Mobile Wallet (Vodafone / Orange / Etisalat)'),
        findsOneWidget,
      );
    });
  });
}
