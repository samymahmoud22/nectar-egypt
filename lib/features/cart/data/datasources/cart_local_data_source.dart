import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/cart_item.dart';
import '../../../../features/products/data/models/product_model.dart';

abstract class CartLocalDataSource {
  Future<void> saveCartItems(List<CartItem> items);
  List<CartItem> loadCartItems();
}

class CartLocalDataSourceImpl implements CartLocalDataSource {
  final SharedPreferences sharedPreferences;
  static const _cartKey = 'cached_cart';

  CartLocalDataSourceImpl({required this.sharedPreferences});

  @override
  Future<void> saveCartItems(List<CartItem> items) async {
    final List<Map<String, dynamic>> rawList = items.map((item) {
      return {
        'product': ProductModel.fromEntity(item.product).toJson(),
        'quantity': item.quantity,
      };
    }).toList();
    await sharedPreferences.setString(_cartKey, json.encode(rawList));
  }

  @override
  List<CartItem> loadCartItems() {
    final rawJson = sharedPreferences.getString(_cartKey);
    if (rawJson == null) return [];
    try {
      final List<dynamic> decoded = json.decode(rawJson) as List<dynamic>;
      return decoded.map((item) {
        final map = item as Map<String, dynamic>;
        return CartItem(
          product: ProductModel.fromJson(
            map['product'] as Map<String, dynamic>,
          ),
          quantity: (map['quantity'] as num).toInt(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
