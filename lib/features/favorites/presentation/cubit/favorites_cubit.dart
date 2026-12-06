import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/datasources/favorites_local_data_source.dart';
import '../../../products/domain/entities/product_entity.dart';

class FavoritesCubit extends Cubit<List<ProductEntity>> {
  final FavoritesLocalDataSource _localDataSource;

  FavoritesCubit(this._localDataSource)
    : super(_localDataSource.loadFavorites());

  @override
  void onChange(Change<List<ProductEntity>> change) {
    super.onChange(change);
    _localDataSource.saveFavorites(change.nextState);
  }

  void toggleFavorite(ProductEntity product) {
    final index = state.indexWhere((item) => item.id == product.id);
    if (index >= 0) {
      emit(state.where((item) => item.id != product.id).toList());
    } else {
      emit([...state, product]);
    }
  }

  bool isFavorite(ProductEntity product) {
    return state.any((item) => item.id == product.id);
  }

  void syncWithCatalog(List<ProductEntity> products) {
    final latest = {for (final p in products) p.id: p};
    emit([
      for (final saved in state)
        if (latest[saved.id] case final product? when product.isActive) product,
    ]);
  }
}
