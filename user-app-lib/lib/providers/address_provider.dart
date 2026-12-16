import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/address_model.dart';
import '../services/address_service.dart';

final addressServiceProvider =
    Provider<AddressService>((ref) => AddressService());

class AddressController extends StateNotifier<AsyncValue<List<AddressModel>>> {
  final AddressService _service;

  AddressController(this._service) : super(const AsyncValue.loading()) {
    final cachedAddresses = _service.readCachedAddresses();
    if (cachedAddresses != null) state = AsyncData(cachedAddresses);
    load();
  }

  Future<void> load() async {
    state = const AsyncLoading<List<AddressModel>>().copyWithPrevious(state);
    state = await AsyncValue.guard(() => _service.fetchAddresses());
  }

  Future<void> updateAddress(String id, String newAddressLine) async {
    await _service.updateAddress(id, newAddressLine);
    await load();
  }

  Future<void> updateAddressDetails(AddressModel address) async {
    await _service.updateAddressDetails(address);
    await load();
  }

  Future<AddressModel> setDefaultAddress(AddressModel address) async {
    await _service.setDefaultAddress(address.id);
    final selectedAddress = address.copyWith(isDefault: true);
    final addresses = state.valueOrNull;
    if (addresses != null) {
      state = AsyncData([
        for (final savedAddress in addresses)
          savedAddress.copyWith(isDefault: savedAddress.id == address.id),
      ]);
    }
    return selectedAddress;
  }

  Future<AddressModel> addAddress(AddressModel address) async {
    final savedAddress = await _service.addAddress(address);
    await load();
    return savedAddress;
  }

  Future<void> deleteAddress(String id) async {
    await _service.deleteAddress(id);
    await load();
  }
}

final addressControllerProvider =
    StateNotifierProvider<AddressController, AsyncValue<List<AddressModel>>>(
        (ref) {
  return AddressController(ref.watch(addressServiceProvider));
});

final selectedAddressProvider = StateProvider<AddressModel?>((ref) => null);
