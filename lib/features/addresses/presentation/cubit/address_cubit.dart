import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/address_entity.dart';
import '../../domain/repositories/address_repository.dart';
import 'address_state.dart';

class AddressCubit extends Cubit<AddressState> {
  final AddressRepository _repository;

  AddressCubit(this._repository) : super(const AddressState());

  Future<void> loadAddresses(String userId) async {
    if (userId.isEmpty) {
      emit(const AddressState());
      return;
    }
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final list = await _repository.getAddresses(userId);
      AddressEntity? selected = state.selectedAddress;
      if (selected != null) {
        final matching = list.where((a) => a.id == selected!.id);
        selected = matching.isNotEmpty ? matching.first : null;
      }
      selected ??= list.where((a) => a.isDefault).firstOrNull ?? list.firstOrNull;
      emit(
        state.copyWith(
          addresses: list,
          selectedAddress: selected,
          isLoading: false,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  void selectAddress(AddressEntity address) {
    emit(state.copyWith(selectedAddress: address));
  }

  Future<String?> saveAddress(String userId, AddressEntity address) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final shouldBeDefault = state.addresses.isEmpty || address.isDefault;
      final saved = await _repository.saveAddress(
        userId,
        address.copyWith(isDefault: shouldBeDefault),
      );
      await loadAddresses(userId);
      emit(state.copyWith(selectedAddress: saved, isLoading: false));
      return null;
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(state.copyWith(isLoading: false, errorMessage: msg));
      return msg;
    }
  }

  Future<String?> deleteAddress(String userId, String addressId) async {
    try {
      await _repository.deleteAddress(userId, addressId);
      await loadAddresses(userId);
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<void> setDefaultAddress(String userId, String addressId) async {
    try {
      await _repository.setDefaultAddress(userId, addressId);
      await loadAddresses(userId);
    } catch (_) {}
  }

  void clear() {
    emit(const AddressState());
  }
}
