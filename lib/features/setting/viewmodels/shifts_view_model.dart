import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import '../models/shift_model.dart';

final shiftsProvider = StateNotifierProvider<ShiftsViewModel, List<ShiftModel>>((ref) {
  return ShiftsViewModel();
});

class ShiftsViewModel extends StateNotifier<List<ShiftModel>> {
  ShiftsViewModel() : super([]) {
    loadShifts();
  }

  final SupabaseRepository _repository = SupabaseRepository();
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? get _activeShopId => EmployeeSession.shopId ?? ShopSession.selectedShopId;

  Future<void> loadShifts() async {
    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    try {
      final list = await _repository.fetchShifts(shopId);
      state = list;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
    }
  }

  Future<void> addShift(ShiftModel shift) async {
    final shopId = _activeShopId;
    if (shopId == null || shopId.isEmpty) return;

    try {
      final newShift = await _repository.createShift(shift.copyWith(shopId: shopId));
      state = [...state, newShift];
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> updateShift(ShiftModel shift) async {
    try {
      final updated = await _repository.updateShift(shift);
      state = [
        for (final s in state)
          if (s.id == updated.id) updated else s
      ];
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }

  Future<void> deleteShift(String shiftId) async {
    try {
      await _repository.deleteShift(shiftId);
      state = state.where((s) => s.id != shiftId).toList();
    } catch (e) {
      _errorMessage = e.toString();
      rethrow;
    }
  }
}
