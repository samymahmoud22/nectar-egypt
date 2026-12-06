import '../../products/domain/entities/product_entity.dart';

class ProductValidation {
  static String? requiredText(String? value) =>
      value == null || value.trim().isEmpty ? 'Required / مطلوب' : null;

  static String? price(String? value) {
    final number = double.tryParse(value?.trim() ?? '');
    return number == null || !number.isFinite || number <= 0
        ? 'Enter a positive price / أدخل سعرًا أكبر من صفر'
        : null;
  }

  static String? stock(String? value) {
    final number = int.tryParse(value?.trim() ?? '');
    return number == null || number < 0
        ? 'Enter a whole number ≥ 0 / أدخل عددًا صحيحًا'
        : null;
  }

  static String? imageUrl(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    return uri == null || uri.scheme != 'https' || uri.host.isEmpty
        ? 'Use an HTTPS image URL / أدخل رابط صورة HTTPS'
        : null;
  }

  static void validate(ProductEntity product) {
    final error =
        requiredText(product.title) ??
        requiredText(product.category) ??
        requiredText(product.unit) ??
        price('${product.price}') ??
        stock('${product.stock}') ??
        imageUrl(product.image);
    if (error != null) throw ArgumentError(error);
    if (product.id <= 0 ||
        (product.originalPrice != null &&
            (!product.originalPrice!.isFinite ||
                product.originalPrice! <= product.price))) {
      throw ArgumentError('Original price must exceed the selling price.');
    }
  }
}
