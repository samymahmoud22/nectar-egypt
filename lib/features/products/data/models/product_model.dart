import '../../domain/entities/product_entity.dart';

class ProductModel extends ProductEntity {
  const ProductModel({
    required super.id,
    required super.title,
    required super.description,
    required super.category,
    required super.price,
    super.originalPrice,
    required super.image,
    required super.sold,
    required super.views,
    super.unit,
    super.stock,
    super.nutrition,
    super.rating,
    super.reviewCount,
    super.isActive,
  });

  factory ProductModel.fromEntity(ProductEntity entity) {
    return ProductModel(
      id: entity.id,
      title: entity.title,
      description: entity.description,
      category: entity.category,
      price: entity.price,
      originalPrice: entity.originalPrice,
      image: entity.image,
      sold: entity.sold,
      views: entity.views,
      unit: entity.unit,
      stock: entity.stock,
      nutrition: entity.nutrition,
      rating: entity.rating,
      reviewCount: entity.reviewCount,
      isActive: entity.isActive,
    );
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'pantry',
      price: (json['price'] as num).toDouble(),
      originalPrice: (json['originalPrice'] as num?)?.toDouble(),
      image: (json['image'] as String?) ?? '',
      sold: (json['sold'] as num?)?.toInt() ?? 0,
      views: (json['views'] as num?)?.toInt() ?? 0,
      unit: (json['unit'] as String?) ?? '1kg',
      stock: (json['stock'] as num?)?.toInt() ?? 50,
      nutrition:
          (json['nutrition'] as String?) ??
          'Energy: 120 kcal | Protein: 2g | Carbs: 18g | Fiber: 3g',
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 12,
      isActive: (json['isActive'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'price': price,
      if (originalPrice != null) 'originalPrice': originalPrice,
      'image': image,
      'sold': sold,
      'views': views,
      'unit': unit,
      'stock': stock,
      'nutrition': nutrition,
      'rating': rating,
      'reviewCount': reviewCount,
      'isActive': isActive,
    };
  }
}
