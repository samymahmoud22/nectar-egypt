import 'package:equatable/equatable.dart';

class ProductEntity extends Equatable {
  final int id;
  final String title;
  final String description;
  final String category;
  final double price;
  final double? originalPrice;
  final String image;
  final int sold;
  final int views;
  final String unit;
  final int stock;
  final String nutrition;
  final double rating;
  final int reviewCount;
  final bool isActive;

  const ProductEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.price,
    this.originalPrice,
    required this.image,
    required this.sold,
    required this.views,
    this.unit = '1kg',
    this.stock = 50,
    this.nutrition = 'Energy: 120 kcal | Protein: 2g | Carbs: 18g | Fiber: 3g',
    this.rating = 4.8,
    this.reviewCount = 12,
    this.isActive = true,
  });

  bool get isInStock => isActive && stock > 0;
  bool get hasDiscount => originalPrice != null && originalPrice! > price;

  @override
  List<Object?> get props => [
    id,
    title,
    description,
    category,
    price,
    originalPrice,
    image,
    sold,
    views,
    unit,
    stock,
    nutrition,
    rating,
    reviewCount,
    isActive,
  ];
}
