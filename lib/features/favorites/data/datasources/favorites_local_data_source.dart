import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../features/products/data/models/product_model.dart';
import '../../../../features/products/domain/entities/product_entity.dart';

abstract class FavoritesLocalDataSource {
  Future<void> saveFavorites(List<ProductEntity> items);
  List<ProductEntity> loadFavorites();
}

class FavoritesLocalDataSourceImpl implements FavoritesLocalDataSource {
  final SharedPreferences sharedPreferences;
  static const _favoritesKey = 'cached_favorites';

  FavoritesLocalDataSourceImpl({required this.sharedPreferences});

  @override
  Future<void> saveFavorites(List<ProductEntity> items) async {
    final List<Map<String, dynamic>> rawList = items
        .map((item) => ProductModel.fromEntity(item).toJson())
        .toList();
    await sharedPreferences.setString(_favoritesKey, json.encode(rawList));
  }

  @override
  List<ProductEntity> loadFavorites() {
    final rawJson = sharedPreferences.getString(_favoritesKey);
    if (rawJson == null) return [];
    try {
      final List<dynamic> decoded = json.decode(rawJson) as List<dynamic>;
      return decoded.map((item) {
        return ProductModel.fromJson(item as Map<String, dynamic>);
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
