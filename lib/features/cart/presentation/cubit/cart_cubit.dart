import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/datasources/cart_local_data_source.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../domain/entities/cart_item.dart';

class CartCubit extends Cubit<List<CartItem>> {
  final CartLocalDataSource _localDataSource;

  CartCubit(this._localDataSource) : super(_localDataSource.loadCartItems());

  @override
  void onChange(Change<List<CartItem>> change) {
    super.onChange(change);
    _localDataSource.saveCartItems(change.nextState);
  }

  bool addToCart(ProductEntity product, {int quantity = 1}) {
    if (!product.isInStock || quantity <= 0) return false;
    final index = state.indexWhere((item) => item.product.id == product.id);
    if (index >= 0) {
      final currentQty = state[index].quantity;
      final newQty = currentQty + quantity;
      if (newQty > product.stock) {
        return false;
      }
      final updatedList = List<CartItem>.from(state);
      updatedList[index] = updatedList[index].copyWith(
        product: product,
        quantity: newQty,
      );
      emit(updatedList);
      return true;
    } else {
      final clampedQty = quantity > product.stock ? product.stock : quantity;
      emit([...state, CartItem(product: product, quantity: clampedQty)]);
      return true;
    }
  }

  void syncWithCatalog(List<ProductEntity> latestProducts) {
    if (state.isEmpty) return;
    final catalogMap = {for (final p in latestProducts) p.id: p};
    final synced = <CartItem>[];
    for (final item in state) {
      final latest = catalogMap[item.product.id];
      if (latest == null) {
        continue;
      } else if (!latest.isInStock) {
        continue;
      } else {
        final clampedQty = item.quantity > latest.stock
            ? latest.stock
            : item.quantity;
        synced.add(item.copyWith(product: latest, quantity: clampedQty));
      }
    }
    emit(synced);
  }

  void decreaseQuantity(ProductEntity product) {
    final index = state.indexWhere((item) => item.product.id == product.id);
    if (index >= 0) {
      final updatedList = List<CartItem>.from(state);
      if (updatedList[index].quantity > 1) {
        updatedList[index] = updatedList[index].copyWith(
          quantity: updatedList[index].quantity - 1,
        );
        emit(updatedList);
      } else {
        removeFromCart(product);
      }
    }
  }

  void removeFromCart(ProductEntity product) {
    emit(state.where((item) => item.product.id != product.id).toList());
  }

  void clearCart() {
    emit([]);
  }

  double get totalPrice {
    return state.fold(
      0.0,
      (sum, item) => sum + (item.product.price * item.quantity),
    );
  }

  int get totalItems {
    return state.fold(0, (sum, item) => sum + item.quantity);
  }
}
