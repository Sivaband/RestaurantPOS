import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import '../models/settings_model.dart';
import 'shifts_view_model.dart';
import '../models/shift_model.dart';

final settingsProvider =
    StateNotifierProvider<SettingsViewModel, ShopSettings>((ref) {
  return SettingsViewModel(ref);
});

class SettingsViewModel extends StateNotifier<ShopSettings> {
  final Ref ref;

  SettingsViewModel(this.ref) : super(ShopSettings()) {
    // 1. Restore local cache immediately on provider creation
    _restoreLocalCacheOnLaunch();

    // 2. Listen to shifts provider changes to run auto-detection check
    ref.listen<List<ShiftModel>>(shiftsProvider, (previous, next) {
      Future.microtask(() {
        checkAndAutoDetectShift();
      });
    });
  }

  final SupabaseRepository _repository = SupabaseRepository();
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;
  String? _loadedShopId;

  /// Restores local configuration from SharedPreferences on app startup or hot restart
  Future<void> _restoreLocalCacheOnLaunch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final shopId = EmployeeSession.shopId ??
          ShopSession.selectedShopId ??
          prefs.getString('last_active_shop_id');
      if (shopId != null && shopId.isNotEmpty) {
        final raw = prefs.getString('config_$shopId');
        if (raw != null && raw.isNotEmpty) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          state = ShopSettings.fromMap(map);
          _loadedShopId = shopId;
        }
      }
    } catch (e) {
      debugPrint("Error restoring local settings cache: $e");
    }
  }

  /// Ensures settings for the currently active shop are loaded
  Future<void> ensureLoaded() async {
    final shopId = EmployeeSession.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      _errorMessage = 'No shop selected.';
      return;
    }

    if (_loadedShopId == shopId && !_isLoading && state.shopName.isNotEmpty) return;
    await loadSettingsForShop(shopId);
  }

  /// Load settings using the 4-step storage strategy:
  /// 1. Load from SharedPreferences cache immediately (if available).
  /// 2. Fetch from Supabase (if online).
  /// 3. If online fetch succeeds, update state & cache to SharedPreferences.
  /// 4. If Supabase fails / offline, keep local SharedPreferences cache.
  Future<void> loadSettingsForShop(String shopId) async {
    _isLoading = true;
    _errorMessage = null;

    // Step 1: Immediate local SharedPreferences read
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('config_$shopId');
      if (raw != null && raw.isNotEmpty) {
        final localMap = jsonDecode(raw) as Map<String, dynamic>;
        state = ShopSettings.fromMap(localMap);
        _loadedShopId = shopId;
      }
    } catch (_) {}

    // Step 2 & 3: Fetch from Supabase & merge
    try {
      final remoteRow =
          await _repository.fetchShopSettingsForCurrentOwner(shopId: shopId);
      final remoteSettings = ShopSettings.fromMap(remoteRow);

      final mergedSettings = remoteSettings.copyWith(shopId: shopId);
      state = mergedSettings;
      _loadedShopId = shopId;

      // Update local SharedPreferences cache & record active shop ID
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'config_$shopId', jsonEncode(mergedSettings.toMap()));
      await prefs.setString('last_active_shop_id', shopId);

      // Sync pending offline changes if any exist
      final pendingSync = prefs.getBool('pending_sync_$shopId') ?? false;
      if (pendingSync) {
        await _pushLocalSettingsToSupabase(shopId, mergedSettings);
        await prefs.setBool('pending_sync_$shopId', false);
      }

      checkAndAutoDetectShift();
    } catch (e) {
      if (state.shopName.isEmpty) {
        final fallbackName = EmployeeSession.shopName ?? ShopSession.selectedShopName;
        if (fallbackName != null && fallbackName.isNotEmpty) {
          state = state.copyWith(shopName: fallbackName, shopId: shopId);
        }
      }
      _errorMessage = "Using last saved local configuration ($e)";
      debugPrint("Supabase settings fetch failed, using cached settings: $e");
    } finally {
      _isLoading = false;
    }
  }

  /// Helper to persist current state locally to SharedPreferences
  Future<void> _persistLocally(String shopId, ShopSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('config_$shopId', jsonEncode(settings.toMap()));
      await prefs.setString('last_active_shop_id', shopId);
    } catch (e) {
      debugPrint("Failed to write SharedPreferences: $e");
    }
  }

  /// Helper to push local settings to Supabase
  Future<void> _pushLocalSettingsToSupabase(
      String shopId, ShopSettings settings) async {
    await _repository.saveShopSettingsForCurrentOwner(
      shopId: shopId,
      shopName: settings.shopName,
      address: settings.address,
      phone: settings.phoneNumber,
      gstNumber: settings.gstNumber,
    );
    await _repository.saveShopConfiguration(
      shopId: shopId,
      businessType: settings.businessType,
      enableShiftMenu: settings.enableShiftMenu,
      autoDetectShift: settings.autoDetectShift,
      manualShiftOverride: settings.manualShiftOverride,
      currentActiveShiftId: settings.currentActiveShiftId,
      enableItemImages: settings.enableItemImages,
      billCopies: settings.billCopies,
    );
    if (settings.upiMerchantName.isNotEmpty ||
        (settings.upiId != null && settings.upiId!.isNotEmpty)) {
      await _repository.saveUpiConfiguration(
        shopId: shopId,
        merchantName: settings.upiMerchantName,
        upiId: settings.upiId ?? '',
        enableUpiQr: settings.enableUpiQr,
        printQrOnReceipt: settings.printQrOnReceipt,
      );
    }
  }

  /// Save Shop Details (Shop Name, Address, Phone, GST)
  Future<bool> saveShopDetails({
    required String shopName,
    required String address,
    required String phoneNumber,
    required String gstNumber,
  }) async {
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      _errorMessage = 'No shop selected.';
      return false;
    }

    final updated = state.copyWith(
      shopId: shopId,
      shopName: shopName.trim(),
      address: address.trim(),
      phoneNumber: phoneNumber.trim(),
      gstNumber: gstNumber.trim(),
    );

    // 1. Update state & save locally FIRST
    state = updated;
    ShopSession.selectedShopName = updated.shopName;
    await _persistLocally(shopId, updated);

    // 2. Push to Supabase
    try {
      await _repository.saveShopSettingsForCurrentOwner(
        shopId: shopId,
        shopName: updated.shopName,
        address: updated.address,
        phone: updated.phoneNumber,
        gstNumber: updated.gstNumber.isEmpty ? null : updated.gstNumber,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', false);
      _errorMessage = null;
      return true;
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', true);
      _errorMessage = 'Saved locally. Will sync when online.';
      return true; // Local save succeeded!
    }
  }

  /// Save Shop Configuration (Business Type, Shift Settings, Item Images, Feature Toggles)
  Future<bool> saveShopConfiguration({
    required String businessType,
    required bool enableShiftMenu,
    required bool autoDetectShift,
    required bool manualShiftOverride,
    required String? currentActiveShiftId,
    required bool enableItemImages,
    bool? enableTableManagement,
    bool? enableKot,
    bool? enableCombo,
    bool? enableInventory,
    bool? enableBarcode,
    bool? enableLowStockAlerts,
    String? defaultPaymentMethod,
    bool? enableTax,
    bool? autoConnectPrinter,
    String? savedPrinterName,
    String? paperWidth,
    bool? enableDailyReport,
    int? billCopies,
  }) async {
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      _errorMessage = 'No shop selected.';
      return false;
    }

    String? finalActiveShiftId = currentActiveShiftId;
    if (businessType == 'restaurant' &&
        enableShiftMenu &&
        autoDetectShift &&
        !manualShiftOverride) {
      finalActiveShiftId = getAutoDetectedShiftId();
    }

    final updated = state.copyWith(
      shopId: shopId,
      businessType: businessType,
      enableShiftMenu: enableShiftMenu,
      autoDetectShift: autoDetectShift,
      manualShiftOverride: manualShiftOverride,
      currentActiveShiftId: finalActiveShiftId,
      enableItemImages: enableItemImages,
      enableTableManagement:
          enableTableManagement ?? state.enableTableManagement,
      enableKot: enableKot ?? state.enableKot,
      enableCombo: enableCombo ?? state.enableCombo,
      enableInventory: enableInventory ?? state.enableInventory,
      enableBarcode: enableBarcode ?? state.enableBarcode,
      enableLowStockAlerts: enableLowStockAlerts ?? state.enableLowStockAlerts,
      defaultPaymentMethod: defaultPaymentMethod ?? state.defaultPaymentMethod,
      enableTax: enableTax ?? state.enableTax,
      autoConnectPrinter: autoConnectPrinter ?? state.autoConnectPrinter,
      savedPrinterName: savedPrinterName ?? state.savedPrinterName,
      paperWidth: paperWidth ?? state.paperWidth,
      enableDailyReport: enableDailyReport ?? state.enableDailyReport,
      billCopies: billCopies ?? state.billCopies,
    );

    // 1. Update state & save to SharedPreferences FIRST
    state = updated;
    await _persistLocally(shopId, updated);

    // 2. Push to Supabase
    try {
      await _repository.saveShopConfiguration(
        shopId: shopId,
        businessType: businessType,
        enableShiftMenu: enableShiftMenu,
        autoDetectShift: autoDetectShift,
        manualShiftOverride: manualShiftOverride,
        currentActiveShiftId: finalActiveShiftId,
        enableItemImages: enableItemImages,
        billCopies: updated.billCopies,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', false);
      _errorMessage = null;
      return true;
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', true);
      _errorMessage = 'Saved locally. Will sync when online.';
      return true; // Local save succeeded!
    }
  }

  /// Save Full Business Configuration Object
  Future<bool> saveFullConfiguration(ShopSettings newSettings) async {
    final shopId = newSettings.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      _errorMessage = 'No shop selected.';
      return false;
    }

    final updated = newSettings.copyWith(shopId: shopId);
    state = updated;
    ShopSession.selectedShopName = updated.shopName;
    await _persistLocally(shopId, updated);

    try {
      await _pushLocalSettingsToSupabase(shopId, updated);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', false);
      _errorMessage = null;
      return true;
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', true);
      _errorMessage = 'Saved locally. Will sync when online.';
      return true;
    }
  }

  void checkAndAutoDetectShift() {
    if (state.businessType == 'restaurant' &&
        state.enableShiftMenu &&
        state.autoDetectShift &&
        !state.manualShiftOverride) {
      final autoShiftId = getAutoDetectedShiftId();
      if (autoShiftId != state.currentActiveShiftId) {
        saveShopConfiguration(
          businessType: state.businessType,
          enableShiftMenu: state.enableShiftMenu,
          autoDetectShift: state.autoDetectShift,
          manualShiftOverride: state.manualShiftOverride,
          currentActiveShiftId: autoShiftId,
          enableItemImages: state.enableItemImages,
        );
      }
    }
  }

  String? getAutoDetectedShiftId() {
    final shifts =
        ref.read(shiftsProvider).where((s) => s.status == 'Active').toList();
    final now = DateTime.now();
    for (final shift in shifts) {
      if (_isTimeInShift(shift.startTime, shift.endTime, now)) {
        return shift.id;
      }
    }
    return null;
  }

  bool _isTimeInShift(
      String startTimeStr, String endTimeStr, DateTime checkTime) {
    int parseTimeToMinutes(String timeStr) {
      timeStr = timeStr.trim().toUpperCase();
      final ampmRegex = RegExp(r'^(\d+):(\d+)\s*(AM|PM)$');
      if (ampmRegex.hasMatch(timeStr)) {
        final match = ampmRegex.firstMatch(timeStr)!;
        int hour = int.parse(match.group(1)!);
        final minute = int.parse(match.group(2)!);
        final ampm = match.group(3)!;
        if (ampm == 'PM' && hour < 12) hour += 12;
        if (ampm == 'AM' && hour == 12) hour = 0;
        return hour * 60 + minute;
      }
      final simpleRegex = RegExp(r'^(\d+):(\d+)$');
      if (simpleRegex.hasMatch(timeStr)) {
        final match = simpleRegex.firstMatch(timeStr)!;
        final hour = int.parse(match.group(1)!);
        final minute = int.parse(match.group(2)!);
        return hour * 60 + minute;
      }
      return 0;
    }

    final startMinutes = parseTimeToMinutes(startTimeStr);
    final endMinutes = parseTimeToMinutes(endTimeStr);
    final checkMinutes = checkTime.hour * 60 + checkTime.minute;

    if (startMinutes <= endMinutes) {
      return checkMinutes >= startMinutes && checkMinutes <= endMinutes;
    } else {
      return checkMinutes >= startMinutes || checkMinutes <= endMinutes;
    }
  }

  void updateShopName(String val) {
    state = state.copyWith(shopName: val);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId != null) _persistLocally(shopId, state);
  }

  void updateAddress(String val) {
    state = state.copyWith(address: val);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId != null) _persistLocally(shopId, state);
  }

  void togglePreview(bool val) {
    state = state.copyWith(showPrintPreview: val);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId != null) _persistLocally(shopId, state);
  }

  void toggleRequirePrinter(bool val) {
    state = state.copyWith(requirePrinterForPayment: val);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId != null) _persistLocally(shopId, state);
  }

  void selectTemplate(String template) {
    state = state.copyWith(selectedTemplate: template);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId != null) _persistLocally(shopId, state);
  }

  void updateUpiId(String? val) {
    state = state.copyWith(upiId: val);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId != null) _persistLocally(shopId, state);
  }

  Future<bool> saveUpiConfiguration({
    required String merchantName,
    required String upiId,
    required bool enableUpiQr,
    required bool printQrOnReceipt,
  }) async {
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) {
      _errorMessage = 'No shop selected.';
      return false;
    }

    final updated = state.copyWith(
      shopId: shopId,
      upiMerchantName: merchantName,
      upiId: upiId,
      enableUpiQr: enableUpiQr,
      printQrOnReceipt: printQrOnReceipt,
    );

    // 1. Update state & save locally FIRST
    state = updated;
    await _persistLocally(shopId, updated);

    // 2. Push to Supabase
    try {
      await _repository.saveUpiConfiguration(
        shopId: shopId,
        merchantName: merchantName,
        upiId: upiId,
        enableUpiQr: enableUpiQr,
        printQrOnReceipt: printQrOnReceipt,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', false);
      _errorMessage = null;
      return true;
    } catch (e) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('pending_sync_$shopId', true);
      _errorMessage = 'Saved locally. Will sync when online.';
      return true; // Local save succeeded!
    }
  }

  Future<void> updateBillCopies(int copies) async {
    final clamped = copies.clamp(1, 5);
    final shopId = state.shopId ?? ShopSession.selectedShopId;
    if (shopId == null || shopId.isEmpty) return;

    await saveShopConfiguration(
      businessType: state.businessType,
      enableShiftMenu: state.enableShiftMenu,
      autoDetectShift: state.autoDetectShift,
      manualShiftOverride: state.manualShiftOverride,
      currentActiveShiftId: state.currentActiveShiftId,
      enableItemImages: state.enableItemImages,
      billCopies: clamped,
    );
  }
}