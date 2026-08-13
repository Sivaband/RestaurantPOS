import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:pos_bill/features/items/models/import_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/onboarding_session.dart';
import 'package:pos_bill/core/constants/order_status.dart';
import 'package:pos_bill/features/billing/models/cart_item_model.dart';
import 'package:pos_bill/features/billing/models/dashboard_report_model.dart';
import 'package:pos_bill/features/domain/product_model.dart';
import 'package:pos_bill/features/setting/models/shift_model.dart';

import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/exceptions/exception_mapper.dart';
import 'package:pos_bill/core/logging/exception_logger.dart';
import 'package:pos_bill/core/models/exception_context.dart';

/// A small repository wrapping common Supabase operations used by the app.
/// Methods return domain data or throw an exception on failure.
class SupabaseRepository {
  final SupabaseClient _client = Supabase.instance.client;

  Future<T> _safeCall<T>(Future<T> Function() call, {ExceptionContext context = const ExceptionContext()}) async {
    try {
      return await call();
    } catch (e, stack) {
      final appEx = ExceptionMapper.map(e, context);
      ExceptionLogger.log(appEx, stack);
      throw appEx;
    }
  }
  // static const String _scannerBucket = 'posmobileapplication';

  // Report Caching (30-second TTL)
  static final Map<String, DashboardReport> _reportCache = {};
  static final Map<String, DateTime> _reportCacheTime = {};

  void invalidateReportCache(String shopId) {
    _reportCache.removeWhere((key, _) => key.contains(shopId));
    _reportCacheTime.removeWhere((key, _) => key.contains(shopId));
  }

  void invalidateAllReportCache() {
    _reportCache.clear();
    _reportCacheTime.clear();
  }

  String _normalizeMobile(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';

    // Keep canonical 10-digit mobile, trimming country code prefixes.
    if (digits.length > 10) {
      return digits.substring(digits.length - 10);
    }

    return digits;
  }

  User? get currentUser => _client.auth.currentUser;

  Future<User> signUp({
    required String email,
    required String password,
    required String fullName,
    required String mobile,
  }) {
    return _safeCall(() async {
      final normalizedMobile = _normalizeMobile(mobile);
      if (normalizedMobile.length != 10) {
        throw ValidationException(
          message: 'Invalid mobile number. Must be exactly 10 digits.',
          errorCode: 'INVALID_MOBILE',
          context: const ExceptionContext(screen: 'signUp', feature: 'auth'),
        );
      }

      // 1. Check if mobile exists in custom 'users' table FIRST
      final existingEmail = await findUserEmailByMobile(mobile: normalizedMobile);
      if (existingEmail != null) {
        throw ValidationException(
          message: 'Mobile number already registered.',
          errorCode: 'MOBILE_EXISTS',
          context: const ExceptionContext(screen: 'signUp', feature: 'auth'),
        );
      }

      try {
        // 2. Attempt to sign up with Supabase Auth
        final res = await _client.auth.signUp(
          email: email,
          password: password,
        );

        final user = res.user;
        if (user == null) {
          throw AuthenticationException(
            message: 'Sign up failed.',
            errorCode: 'SIGNUP_FAILED',
            context: const ExceptionContext(screen: 'signUp', feature: 'auth'),
          );
        }

        OnboardingSession.ownerId = user.id;

        // 3. Insert into custom 'users' table
        await _client.from('users').insert({
          'id': user.id,
          'full_name': fullName,
          'mobile': normalizedMobile,
          'email': email,
          'is_active': true,
        });

        return user;
      } on AuthException catch (e) {
        if (e.message.contains('already registered') || e.code == 'user_already_exists') {
          throw ValidationException(
            message: 'Email address already registered.',
            errorCode: 'EMAIL_EXISTS',
            context: const ExceptionContext(screen: 'signUp', feature: 'auth'),
          );
        }
        rethrow;
      }
    }, context: const ExceptionContext(screen: 'signUp', feature: 'auth', api: 'signUp'));
  }

  /// Sign in using email + password
  Future<User> signInWithEmail(
      {required String email, required String password}) {
    return _safeCall(() async {
      final res = await _client.auth.signInWithPassword(email: email, password: password);
      final user = res.user;
      if (user == null) {
        throw AuthenticationException(
          message: 'Authentication failed. No active session.',
          errorCode: ErrorCodes.authInvalid,
          context: const ExceptionContext(screen: 'signIn', feature: 'auth'),
        );
      }
      OnboardingSession.ownerId = user.id;

      // Update last_login in profile table
      await _client.from('users').update(
          {'last_login': DateTime.now().toIso8601String()}).eq('id', user.id);

      return user;
    }, context: const ExceptionContext(screen: 'signIn', feature: 'auth', api: 'signInWithEmail', endpoint: 'signInWithPassword'));
  }

  Future<User> signInWithMobile({
    required String mobile,
    required String password,
  }) {
    return _safeCall(() async {
      final linkedEmail = await findUserEmailByMobile(mobile: mobile);
      if (linkedEmail == null) {
        throw AuthenticationException(
          message: 'No account found for this mobile number.',
          errorCode: ErrorCodes.authInvalid,
          context: const ExceptionContext(screen: 'signIn', feature: 'auth'),
        );
      }

      return signInWithEmail(email: linkedEmail, password: password);
    }, context: const ExceptionContext(screen: 'signIn', feature: 'auth', api: 'signInWithMobile'));
  }

  Future<String?> findUserEmailByMobile({required String mobile}) async {
    final normalizedMobile = _normalizeMobile(mobile);
    if (normalizedMobile.length != 10) {
      return null;
    }

    Map<String, dynamic>? row = await _client
        .from('users')
        .select('email')
        .eq('mobile', normalizedMobile)
        .maybeSingle();

    // Backward compatibility for previously stored non-canonical formats.
    if (row == null) {
      final candidates = await _client
          .from('users')
          .select('email,mobile')
          .like('mobile', '%$normalizedMobile');

      for (final candidate
          in List<Map<String, dynamic>>.from(candidates as List)) {
        final candidateMobile =
            _normalizeMobile(candidate['mobile']?.toString() ?? '');
        if (candidateMobile == normalizedMobile) {
          row = candidate;
          break;
        }
      }
    }

    final linkedEmail = row?['email']?.toString().trim().toLowerCase();
    if (linkedEmail == null || linkedEmail.isEmpty) {
      return null;
    }

    return linkedEmail;
  }

  Future<void> updateUserShopCount({
    required String userId,
    required int numShops,
  }) async {
    await _client
        .from('users')
        .update({'num_shops': numShops}).eq('id', userId);
  }

  Future<int?> fetchUserShopCountLimit(String userId) async {
    final row = await _client
        .from('users')
        .select('num_shops')
        .eq('id', userId)
        .maybeSingle();

    final value = row?['num_shops'];
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  /// Sign out
  Future<void> signOut() async {
    OnboardingSession.clear();
    await _client.auth.signOut();
  }

  Future<bool> isEmailPresentInUsersOrEmployees(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) return false;

    final usersRows = await _client
        .from('users')
        .select('id')
        .ilike('email', normalizedEmail)
        .limit(1);
    if ((usersRows as List).isNotEmpty) {
      return true;
    }

    final employeesRows = await _client
        .from('employees')
        .select('id')
        .ilike('email', normalizedEmail)
        .limit(1);
    return (employeesRows as List).isNotEmpty;
  }

  Future<void> _touchUserProfileByEmail(String email) async {
    try {
      await _client
          .from('users')
          .update({'last_login': DateTime.now().toIso8601String()}).ilike(
              'email', email);
    } catch (_) {
      // Non-blocking profile touch.
    }
  }

  /// Sends a password reset email via Supabase Auth without exposing whether the email exists.
  Future<void> sendPasswordResetEmail(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw Exception('Please enter an email address.');
    }
    try {
      String redirectTo;
      if (kIsWeb) {
        redirectTo = '${Uri.base.origin}/#/reset-password';
      } else if (Platform.isAndroid) {
        redirectTo =
            'intent://auth/reset-password#Intent;scheme=anaravpos;package=com.example.anarav_pos;end';
      } else {
        redirectTo = 'anaravpos://auth/reset-password';
      }
      await _client.auth.resetPasswordForEmail(
        normalizedEmail,
        redirectTo: redirectTo,
      );
    } catch (e) {
      debugPrint('Supabase resetPasswordForEmail note: $e');
      // Always swallow user-not-found errors to prevent email enumeration.
    }
  }

  /// Updates the password for the currently authenticated recovery session.
  Future<void> updatePassword(String newPassword) async {
    final password = newPassword.trim();
    if (password.length < 8) {
      throw Exception('Password must be at least 8 characters long.');
    }

    final session = _client.auth.currentSession;
    if (session == null) {
      throw Exception(
          'Recovery session is invalid or expired. Please request a new reset email.');
    }

    await _client.auth.updateUser(UserAttributes(password: password));

    // Clear recovery session after updating password
    try {
      await _client.auth.signOut();
    } catch (_) {}
  }

  Future<bool> updatePasswordForKnownEmail({
    required String email,
    required String newPassword,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final password = newPassword.trim();

    if (normalizedEmail.isEmpty) {
      throw Exception('Email is required.');
    }
    if (password.length < 6) {
      throw Exception('Password must be at least 6 characters.');
    }

    final exists = await isEmailPresentInUsersOrEmployees(normalizedEmail);
    if (!exists) {
      throw Exception('No account found for this email.');
    }

    final activeEmail = _client.auth.currentUser?.email?.trim().toLowerCase();
    if (activeEmail == normalizedEmail) {
      await _client.auth.updateUser(UserAttributes(password: password));
      await _touchUserProfileByEmail(normalizedEmail);
      return true;
    }

    await sendPasswordResetEmail(normalizedEmail);
    return false;
  }

  Future<void> updateRecoveredPassword({required String newPassword}) async {
    await updatePassword(newPassword);
  }

  // ------------------ Shops ------------------
  /// Create a shop and default shop_settings row
  Future<Map<String, dynamic>> createShop({
    required String ownerId,
    required String name,
    String? address,
    String? phone,
    String? gstNumber,
  }) async {
    final shop = await _client
        .from('shops')
        .insert({
          'owner_id': ownerId,
          'name': name,
          'address': address,
          'phone': phone,
          'gst_number': gstNumber,
        })
        .select()
        .single();

    // Create default settings row
    await _client.from('shop_settings').insert({
      'shop_id': shop['id'],
      'shop_name': name,
      'address': address,
      'phone_number': phone,
      'gst_number': gstNumber,
    });

    return Map<String, dynamic>.from(shop);
  }

  Future<List<Map<String, dynamic>>> fetchShopsForOwner(String ownerId) async {
    return fetchAccessibleShops(ownerId: ownerId);
  }

  Future<List<Map<String, dynamic>>> fetchAccessibleShops(
      {String? ownerId}) async {
    final user = _client.auth.currentUser;
    final effectiveOwnerId = ownerId ?? user?.id ?? OnboardingSession.ownerId;

    // 1. If EmployeeSession is active with an assigned shop ID
    if (EmployeeSession.isActive &&
        EmployeeSession.shopId != null &&
        EmployeeSession.shopId!.isNotEmpty) {
      try {
        final rows = await _client
            .from('shops')
            .select()
            .eq('id', EmployeeSession.shopId!);
        final shops = List<Map<String, dynamic>>.from(rows as List);
        if (shops.isNotEmpty) return shops;
      } catch (_) {}
    }

    // 2. Fetch shops owned by current user / owner ID
    if (effectiveOwnerId != null && effectiveOwnerId.isNotEmpty) {
      try {
        final ownerShopsRows = await _client
            .from('shops')
            .select()
            .eq('owner_id', effectiveOwnerId);
        final ownerShops =
            List<Map<String, dynamic>>.from(ownerShopsRows as List);
        if (ownerShops.isNotEmpty) return ownerShops;
      } catch (_) {}
    }

    // 3. Employee account resolution: query employees table for assigned shops
    final identifier = user?.email ?? user?.phone ?? EmployeeSession.employeeId;
    if (identifier != null && identifier.isNotEmpty) {
      try {
        final bool isUuid = RegExp(
                r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(identifier.trim());
        final orFilter = isUuid
            ? 'email.ilike.$identifier,phone.eq.$identifier,id.eq.$identifier'
            : 'email.ilike.$identifier,phone.eq.$identifier';
        final employeeRows =
            await _client.from('employees').select('shop_id').or(orFilter);

        final empList = List<Map<String, dynamic>>.from(employeeRows as List);
        final activeEmps = empList.where((emp) {
          final rawIsActive = emp['is_active'];
          final rawStatus = emp['status']?.toString().toLowerCase();
          final bool isActive = rawIsActive is bool
              ? rawIsActive
              : (rawStatus != null ? rawStatus == 'active' : true);
          return isActive;
        }).toList();

        final shopIds = activeEmps
            .map((e) => e['shop_id']?.toString())
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList();

        if (shopIds.isNotEmpty) {
          final shopsRows =
              await _client.from('shops').select().inFilter('id', shopIds);
          return List<Map<String, dynamic>>.from(shopsRows as List);
        }
      } catch (_) {}
    }

    return [];
  }

  Future<Map<String, dynamic>> updateShop({
    required String shopId,
    required String name,
    required String address,
    required String phone,
    String? gstNumber,
  }) async {
    final row = await _client
        .from('shops')
        .update({
          'name': name,
          'address': address,
          'phone': phone,
          'gst_number': gstNumber,
        })
        .eq('id', shopId)
        .select()
        .single();

    return Map<String, dynamic>.from(row);
  }

  Future<void> deleteShop(String shopId) async {
    await _client.from('shops').delete().eq('id', shopId);
  }

  Future<void> updateShopEmployeeCount({
    required String shopId,
    required int employeeCount,
  }) async {
    await _client.from('shops').update({
      'employee_count': employeeCount,
    }).eq('id', shopId);
  }

  Future<Map<String, dynamic>> fetchShopSettingsForCurrentOwner({
    required String shopId,
  }) async {
    final user = currentUser;
    final isEmployee =
        EmployeeSession.shopId == shopId || EmployeeSession.isActive;
    if (user == null && !isEmployee) {
      throw Exception('Not authenticated. Please sign in again.');
    }

    final shop = await _client
        .from('shops')
        .select('id,owner_id,name,address,phone,gst_number,scanner')
        .eq('id', shopId)
        .maybeSingle();

    if (shop == null) {
      throw Exception('Shop not found.');
    }

    if (!isEmployee &&
        (user != null && shop['owner_id']?.toString() != user.id)) {
      throw Exception('Unauthorized shop access.');
    }

    Map<String, dynamic> result = {
      'shop_id': shopId,
      'shop_name': shop['name']?.toString() ?? '',
      'address': shop['address']?.toString() ?? '',
      'phone_number': shop['phone']?.toString() ?? '',
      'gst_number': shop['gst_number']?.toString() ?? '',
      'scanner': shop['scanner'],
      'business_type': 'restaurant',
      'enable_shift_menu': true,
      'auto_detect_shift': true,
      'manual_shift_override': false,
      'current_active_shift_id': null,
      'enable_item_images': true,
      'upi_merchant_name': '',
      'enable_upi_qr': false,
      'print_qr_on_receipt': false,
      'bill_copies': 1,
    };

    try {
      final settings = await _client
          .from('shop_settings')
          .select(
              'shop_name,address,phone_number,gst_number,business_type,enable_shift_menu,auto_detect_shift,manual_shift_override,current_active_shift_id,enable_item_images,upi_merchant_name,enable_upi_qr,print_qr_on_receipt,bill_copies')
          .eq('shop_id', shopId)
          .maybeSingle();

      if (settings != null) {
        result['shop_name'] =
            settings['shop_name']?.toString() ?? result['shop_name'];
        result['address'] =
            settings['address']?.toString() ?? result['address'];
        result['phone_number'] =
            settings['phone_number']?.toString() ?? result['phone_number'];
        result['gst_number'] =
            settings['gst_number']?.toString() ?? result['gst_number'];
        result['business_type'] =
            settings['business_type']?.toString() ?? 'restaurant';
        result['enable_shift_menu'] = settings['enable_shift_menu'] == null
            ? true
            : (settings['enable_shift_menu'] == true);
        result['auto_detect_shift'] = settings['auto_detect_shift'] == null
            ? true
            : (settings['auto_detect_shift'] == true);
        result['manual_shift_override'] =
            settings['manual_shift_override'] == true;
        result['current_active_shift_id'] =
            settings['current_active_shift_id']?.toString();
        result['enable_item_images'] = settings['enable_item_images'] == true;
        result['upi_merchant_name'] =
            settings['upi_merchant_name']?.toString() ?? '';
        result['enable_upi_qr'] = settings['enable_upi_qr'] == true;
        result['print_qr_on_receipt'] = settings['print_qr_on_receipt'] == true;
        result['bill_copies'] = ((settings['bill_copies'] as num?)?.toInt() ?? 1).clamp(1, 5);
      }
    } catch (_) {
      // Fallback if custom settings columns are missing
      try {
        final settings = await _client
            .from('shop_settings')
            .select('shop_name,address,phone_number,gst_number')
            .eq('shop_id', shopId)
            .maybeSingle();

        if (settings != null) {
          result['shop_name'] =
              settings['shop_name']?.toString() ?? result['shop_name'];
          result['address'] =
              settings['address']?.toString() ?? result['address'];
          result['phone_number'] =
              settings['phone_number']?.toString() ?? result['phone_number'];
          result['gst_number'] =
              settings['gst_number']?.toString() ?? result['gst_number'];
        }
      } catch (_) {}

      // Try local SharedPreferences fallback
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('config_$shopId');
        if (raw != null) {
          final localConfig = jsonDecode(raw) as Map<String, dynamic>;
          result['business_type'] = localConfig['business_type']?.toString() ??
              result['business_type'];
          result['enable_shift_menu'] = localConfig['enable_shift_menu'] == null
              ? result['enable_shift_menu']
              : (localConfig['enable_shift_menu'] == true);
          result['auto_detect_shift'] = localConfig['auto_detect_shift'] == null
              ? result['auto_detect_shift']
              : (localConfig['auto_detect_shift'] == true);
          result['manual_shift_override'] =
              localConfig['manual_shift_override'] == true;
          result['current_active_shift_id'] =
              localConfig['current_active_shift_id']?.toString();
          result['enable_item_images'] =
              localConfig['enable_item_images'] == true;
          result['upi_merchant_name'] =
              localConfig['upi_merchant_name']?.toString() ?? '';
          result['enable_upi_qr'] = localConfig['enable_upi_qr'] == true;
          result['print_qr_on_receipt'] =
              localConfig['print_qr_on_receipt'] == true;
          result['bill_copies'] = ((localConfig['bill_copies'] as num?)?.toInt() ?? 1).clamp(1, 5);
        }
      } catch (_) {}
    }

    return result;
  }

  Future<void> saveShopSettingsForCurrentOwner({
    required String shopId,
    required String shopName,
    required String address,
    required String phone,
    String? gstNumber,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw Exception('Not authenticated. Please sign in again.');
    }

    await _client
        .from('shops')
        .update({
          'name': shopName,
          'address': address,
          'phone': phone,
          'gst_number': gstNumber,
        })
        .eq('id', shopId)
        .eq('owner_id', user.id);

    try {
      await _client.from('shop_settings').upsert({
        'shop_id': shopId,
        'shop_name': shopName,
        'address': address,
        'phone_number': phone,
        'gst_number': gstNumber,
      });
    } catch (_) {}
  }

  Future<void> saveShopConfiguration({
    required String shopId,
    required String businessType,
    required bool enableShiftMenu,
    required bool autoDetectShift,
    required bool manualShiftOverride,
    required String? currentActiveShiftId,
    required bool enableItemImages,
    int? billCopies,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw Exception('Not authenticated. Please sign in again.');
    }

    final safeCopies = (billCopies ?? 1).clamp(1, 5);

    String shopName = '';
    try {
      final shop = await _client
          .from('shops')
          .select('name')
          .eq('id', shopId)
          .maybeSingle();
      if (shop != null) {
        shopName = shop['name']?.toString() ?? '';
      }
    } catch (_) {}

    try {
      await _client.from('shop_settings').upsert({
        'shop_id': shopId,
        'shop_name': shopName.isNotEmpty ? shopName : 'My Shop',
        'business_type': businessType,
        'enable_shift_menu': enableShiftMenu,
        'auto_detect_shift': autoDetectShift,
        'manual_shift_override': manualShiftOverride,
        'current_active_shift_id': currentActiveShiftId.toString().isEmpty ||
                currentActiveShiftId == null
            ? null
            : currentActiveShiftId,
        'enable_item_images': enableItemImages,
        'bill_copies': safeCopies,
      });
    } catch (e) {
      // Retry without bill_copies if the database column does not exist yet
      try {
        await _client.from('shop_settings').upsert({
          'shop_id': shopId,
          'shop_name': shopName.isNotEmpty ? shopName : 'My Shop',
          'business_type': businessType,
          'enable_shift_menu': enableShiftMenu,
          'auto_detect_shift': autoDetectShift,
          'manual_shift_override': manualShiftOverride,
          'current_active_shift_id': currentActiveShiftId.toString().isEmpty ||
                  currentActiveShiftId == null
              ? null
              : currentActiveShiftId,
          'enable_item_images': enableItemImages,
        });

        // Store in local SharedPreferences so the app still functions perfectly for testing
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'config_$shopId',
              jsonEncode({
                'business_type': businessType,
                'enable_shift_menu': enableShiftMenu,
                'auto_detect_shift': autoDetectShift,
                'manual_shift_override': manualShiftOverride,
                'current_active_shift_id': currentActiveShiftId,
                'enable_item_images': enableItemImages,
                'bill_copies': safeCopies,
              }));
        } catch (_) {}
        return; // Upsert succeeded without bill_copies
      } catch (_) {
        // Both attempts failed, which means other columns (like enable_item_images, manual_shift_override, etc.) are missing.
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'config_$shopId',
              jsonEncode({
                'business_type': businessType,
                'enable_shift_menu': enableShiftMenu,
                'auto_detect_shift': autoDetectShift,
                'manual_shift_override': manualShiftOverride,
                'current_active_shift_id': currentActiveShiftId,
                'enable_item_images': enableItemImages,
                'bill_copies': safeCopies,
              }));
        } catch (_) {}

        throw Exception(
            'Database columns are missing. Please copy and paste the SQL script '
            'from supabase_migration.sql (lines 288-352) into your Supabase SQL Editor to enable full settings and shift support.');
      }
    }
  }

  Future<void> saveUpiConfiguration({
    required String shopId,
    required String merchantName,
    required String upiId,
    required bool enableUpiQr,
    required bool printQrOnReceipt,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw Exception('Not authenticated. Please sign in again.');
    }

    String shopName = '';
    try {
      final shop = await _client
          .from('shops')
          .select('name')
          .eq('id', shopId)
          .maybeSingle();
      if (shop != null) {
        shopName = shop['name']?.toString() ?? '';
      }
    } catch (_) {}

    try {
      await _client.from('shop_settings').upsert({
        'shop_id': shopId,
        'shop_name': shopName.isNotEmpty ? shopName : 'My Shop',
        'upi_merchant_name': merchantName,
        'enable_upi_qr': enableUpiQr,
        'print_qr_on_receipt': printQrOnReceipt,
      });

      // Also update scanner column in shops table for backward compatibility
      await _client.from('shops').update({'scanner': upiId}).eq('id', shopId);
    } catch (e) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('config_$shopId');
        Map<String, dynamic> configMap = {};
        if (raw != null) {
          try {
            configMap = jsonDecode(raw) as Map<String, dynamic>;
          } catch (_) {}
        }
        configMap['scanner'] = upiId;
        configMap['upi_merchant_name'] = merchantName;
        configMap['enable_upi_qr'] = enableUpiQr;
        configMap['print_qr_on_receipt'] = printQrOnReceipt;
        await prefs.setString('config_$shopId', jsonEncode(configMap));
      } catch (_) {}

      throw Exception(
          'Database columns are missing. Please copy and paste the SQL script '
          'from supabase_migration.sql (lines 345-350) into your Supabase SQL Editor to enable full UPI QR configuration support.');
    }
  }

  Future<Map<String, dynamic>> fetchReceiptShopDetails({
    required String shopId,
  }) async {
    final shop = await _client
        .from('shops')
        .select('name,address,phone,gst_number')
        .eq('id', shopId)
        .maybeSingle();

    final settings = await _client
        .from('shop_settings')
        .select(
          'shop_name,address,phone_number,gst_number,currency_symbol,receipt_header,receipt_footer',
        )
        .eq('shop_id', shopId)
        .maybeSingle();

    return {
      'shop_name':
          settings?['shop_name']?.toString() ?? shop?['name']?.toString() ?? '',
      'address': settings?['address']?.toString() ??
          shop?['address']?.toString() ??
          '',
      'phone_number': settings?['phone_number']?.toString() ??
          shop?['phone']?.toString() ??
          '',
      'gst_number': settings?['gst_number']?.toString() ??
          shop?['gst_number']?.toString() ??
          '',
      'currency_symbol': settings?['currency_symbol']?.toString() ?? 'Rs.',
      'receipt_header': settings?['receipt_header']?.toString() ?? '',
      'receipt_footer':
          settings?['receipt_footer']?.toString() ?? 'Thank you! Visit Again',
    };
  }

  // ------------------ Shop Scanner Images ------------------
  Future<void> _assertCurrentOwnerCanAccessShop(String shopId) async {
    final user = currentUser;
    if (user == null) {
      throw Exception('Not authenticated. Please sign in again.');
    }

    final shop = await _client
        .from('shops')
        .select('owner_id')
        .eq('id', shopId)
        .maybeSingle();

    if (shop == null || shop['owner_id']?.toString() != user.id) {
      throw Exception('Unauthorized shop access.');
    }
  }

  // Future<Uint8List?> fetchShopScannerBytes({required String shopId}) async {
  //   const candidateExts = ['png', 'jpg', 'jpeg', 'webp'];
  //   for (final ext in candidateExts) {
  //     final path = '$shopId/scanner.$ext';
  //     try {
  //       final bytes = await _client.storage.from(_scannerBucket).download(path);
  //       if (bytes.isNotEmpty) return bytes;
  //     } catch (_) {
  //       // try next extension
  //     }
  //   }
  //   return null;
  // }

  Future<String?> fetchShopUpiForCurrentOwner({
    required String shopId,
  }) async {
    await _assertCurrentOwnerCanAccessShop(shopId);

    final row = await _client
        .from('shops')
        .select('scanner')
        .eq('id', shopId)
        .maybeSingle();

    return row?['scanner']?.toString();
  }

  Future<void> saveShopUpiForCurrentOwner({
    required String shopId,
    required String scanner, // UPI ID
  }) async {
    await _assertCurrentOwnerCanAccessShop(shopId);

    await _client.from('shops').update({
      'scanner': scanner,
    }).eq('id', shopId);
  }

  // 🔹 CLEAR (remove UPI ID)
  Future<void> clearShopScannerForCurrentOwner({
    required String shopId,
  }) async {
    await _assertCurrentOwnerCanAccessShop(shopId);

    await _client.from('shops').update({
      'scanner': null,
    }).eq('id', shopId);
  }

  // ------------------ Employees ------------------
  Future<Map<String, dynamic>> addEmployee({
    required String shopId,
    required String name,
    required String role,
    String? phone,
    String? email,
    String? password,
  }) async {
    return addEmployeeFull(
      shopId: shopId,
      fullName: name,
      role: role,
      phone: phone,
      email: email,
      password: password,
    );
  }

  Future<Map<String, dynamic>> addEmployeeFull({
    required String shopId,
    required String fullName,
    required String role,
    String? phone,
    String? email,
    String? password,
    Map<String, bool>? permissions,
    bool isActive = true,
  }) async {
    final currentUser = _client.auth.currentUser;
    final ownerId = currentUser?.id ?? OnboardingSession.ownerId;

    final payload = <String, dynamic>{
      'shop_id': shopId,
      'name': fullName,
      'role': role.toLowerCase(),
      'phone': phone,
      'email': email,
      'is_active': isActive,
      'status': isActive ? 'active' : 'inactive',
      if (ownerId != null && ownerId.isNotEmpty) 'owner_id': ownerId,
      if (permissions != null) 'permissions': permissions,
    };

    final row =
        await _client.from('employees').insert(payload).select().single();

    if (email != null &&
        email.isNotEmpty &&
        password != null &&
        password.isNotEmpty) {
      try {
        final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
        final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';
        if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
          final tempAuthClient = SupabaseClient(supabaseUrl, supabaseAnonKey);
          final signUpRes = await tempAuthClient.auth.signUp(
            email: email,
            password: password,
            data: {
              'name': fullName,
              'full_name': fullName,
              'role': role,
              'shop_id': shopId,
            },
          );
          if (signUpRes.user != null) {
            await _client
                .from('employees')
                .update({'user_id': signUpRes.user!.id}).eq('id', row['id']);
          }
        }
      } catch (e) {
        debugPrint('Supabase Auth employee creation note: $e');
      }
    }

    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> updateEmployeeFull({
    required String id,
    required String fullName,
    required String role,
    required String shopId,
    String? phone,
    required Map<String, bool> permissions,
    required bool isActive,
  }) async {
    final payload = <String, dynamic>{
      'name': fullName,
      'role': role.toLowerCase(),
      'shop_id': shopId,
      'phone': phone,
      'permissions': permissions,
      'is_active': isActive,
      'status': isActive ? 'active' : 'inactive',
      'updated_at': DateTime.now().toIso8601String(),
    };

    final row = await _client
        .from('employees')
        .update(payload)
        .eq('id', id)
        .select()
        .single();

    return Map<String, dynamic>.from(row);
  }

  Future<void> toggleEmployeeStatus({
    required String id,
    required bool isActive,
  }) async {
    await _client.from('employees').update({
      'is_active': isActive,
      'status': isActive ? 'active' : 'inactive',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<List<Map<String, dynamic>>> fetchEmployeesByOwner({
    required String ownerId,
    String? shopId,
  }) async {
    var query = _client.from('employees').select('*, shops(name)');

    if (shopId != null && shopId.isNotEmpty) {
      query = query.eq('shop_id', shopId);
    } else if (ownerId.isNotEmpty) {
      query = query.eq('owner_id', ownerId);
    }

    final rows = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<Map<String, dynamic>> signInEmployeeWithIdentifier({
    required String identifier,
    required String password,
  }) async {
    final isEmail = identifier.contains('@');
    final normalizedIdentifier = isEmail
        ? identifier.trim().toLowerCase()
        : _normalizeMobile(identifier);

    String loginEmail = normalizedIdentifier;
    if (!isEmail) {
      final employeeForPhone = await _client
          .from('employees')
          .select('email')
          .eq('phone', normalizedIdentifier)
          .maybeSingle();

      final mappedEmail = employeeForPhone?['email']?.toString();
      if (mappedEmail == null || mappedEmail.isEmpty) {
        throw Exception('No employee account found for this mobile number.');
      }
      loginEmail = mappedEmail;
    }

    AuthResponse authRes;
    try {
      authRes = await _client.auth.signInWithPassword(
        email: loginEmail,
        password: password,
      );
    } on AuthException catch (e) {
      // First-time employee login: create auth user if employee profile exists in DB.
      if (e.message.toLowerCase().contains('invalid login credentials')) {
        final existingEmployee = await _client
            .from('employees')
            .select('id')
            .or('email.ilike.$loginEmail,phone.eq.$loginEmail')
            .maybeSingle();

        if (existingEmployee == null) {
          throw Exception('Invalid employee credentials.');
        }

        try {
          final signUpRes = await _client.auth.signUp(
            email: loginEmail,
            password: password,
          );

          final identities = signUpRes.user?.identities;
          if (identities == null || identities.isEmpty) {
            throw Exception(
                'Invalid password. Please enter the correct employee password.');
          }

          if (signUpRes.session != null) {
            authRes = signUpRes;
          } else {
            authRes = await _client.auth.signInWithPassword(
              email: loginEmail,
              password: password,
            );
          }
        } on AuthException catch (signUpErr) {
          if (signUpErr.message.toLowerCase().contains('already registered') ||
              signUpErr.code == 'user_already_exists') {
            throw Exception(
                'Invalid password. Please enter the correct employee password.');
          }
          rethrow;
        }
      } else {
        rethrow;
      }
    }

    if (_client.auth.currentSession == null && authRes.session == null) {
      throw Exception('Authentication failed. No active session created.');
    }

    final bool isUuid = RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
        .hasMatch(loginEmail.trim());
    final orFilter = isUuid
        ? 'email.ilike.$loginEmail,phone.eq.$loginEmail,id.eq.$loginEmail'
        : 'email.ilike.$loginEmail,phone.eq.$loginEmail';
    final employee = await _client
        .from('employees')
        .select('*, shops(name)')
        .or(orFilter)
        .maybeSingle();

    if (employee == null) {
      throw Exception('Employee profile not found.');
    }

    final rawIsActive = employee['is_active'];
    final rawStatus = employee['status']?.toString().toLowerCase();
    final bool isActive = rawIsActive is bool
        ? rawIsActive
        : (rawStatus != null ? rawStatus == 'active' : true);

    if (!isActive) {
      throw Exception(
          'Employee account is inactive. Please contact the shop owner.');
    }

    final shopId = employee['shop_id']?.toString();
    if (shopId == null || shopId.isEmpty) {
      throw Exception('Employee is not assigned to a shop.');
    }

    final shop = await _client
        .from('shops')
        .select('id,name')
        .eq('id', shopId)
        .maybeSingle();

    if (shop == null) {
      throw Exception('Assigned shop not found.');
    }

    Map<String, bool> parsedPermissions = {};
    if (employee['permissions'] != null && employee['permissions'] is Map) {
      (employee['permissions'] as Map).forEach((k, v) {
        parsedPermissions[k.toString()] = v == true || v.toString() == 'true';
      });
    }

    return {
      'employee_id': employee['id']?.toString(),
      'employee_name': employee['full_name']?.toString() ??
          employee['name']?.toString() ??
          '',
      'employee_role': employee['role']?.toString() ?? 'cashier',
      'shop_id': shopId,
      'shop_name': shop['name']?.toString() ?? 'Shop',
      'is_active': isActive,
      'status': employee['status']?.toString() ?? 'active',
      'permissions': parsedPermissions,
    };
  }

  Future<bool> isEmployeeIdentifier(String identifier) async {
    final isEmail = identifier.contains('@');
    final normalizedIdentifier = isEmail
        ? identifier.trim().toLowerCase()
        : _normalizeMobile(identifier);
    final row = await _client
        .from('employees')
        .select('id')
        .or('email.ilike.$normalizedIdentifier,phone.eq.$normalizedIdentifier')
        .maybeSingle();
    return row != null;
  }

  Future<List<Map<String, dynamic>>> fetchEmployees(String shopId) async {
    final rows = await _client
        .from('employees')
        .select()
        .eq('shop_id', shopId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> deleteEmployee(String employeeId) async {
    await _client.from('employees').delete().eq('id', employeeId);
  }

  Future<Map<String, dynamic>> fetchShopMetrics(String shopId) async {
    final rows = await _client
        .from('orders')
        .select('status,total_amount,created_at')
        .eq('shop_id', shopId);

    final orders = List<Map<String, dynamic>>.from(rows as List);
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);

    int activeOrders = 0;
    double todaysSales = 0;

    for (final order in orders) {
      final status = (order['status'] ?? '').toString();
      if (status == 'draft' || status == 'parked') {
        activeOrders += 1;
      }

      if (status == 'paid') {
        final createdAtRaw = order['created_at']?.toString();
        if (createdAtRaw != null) {
          final createdAt = DateTime.tryParse(createdAtRaw)?.toLocal();
          if (createdAt != null && !createdAt.isBefore(startOfDay)) {
            final total = (order['total_amount'] as num?)?.toDouble() ?? 0;
            todaysSales += total;
          }
        }
      }
    }

    return {
      'activeOrders': activeOrders,
      'todaysSales': todaysSales,
    };
  }

  Future<Map<String, dynamic>> fetchShopReportMetrics({
    required String shopId,
    required String period,
  }) async {
    final rows = await _client
        .from('orders')
        .select('status,total_amount,created_at')
        .eq('shop_id', shopId);

    final orders = List<Map<String, dynamic>>.from(rows as List);
    final now = DateTime.now();
    final normalizedPeriod = period.toLowerCase();

    DateTime rangeStart;
    List<String> labels;

    /// ✅ PERIOD SETUP
    if (normalizedPeriod == 'yearly') {
      rangeStart = DateTime(now.year, 1, 1);
      labels = const [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
    } else if (normalizedPeriod == 'monthly') {
      rangeStart = DateTime(now.year, now.month, 1);
      labels = const ['Week 1', 'Week 2', 'Week 3', 'Week 4', 'Week 5'];
    } else {
      /// 🔥 FIXED WEEKLY (LAST 7 DAYS DYNAMIC)
      rangeStart = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 6));

      labels = List.generate(7, (index) {
        final date = rangeStart.add(Duration(days: index));
        return "${date.day}/${date.month}";
      });
    }

    final bucketTotals = <String, double>{for (final label in labels) label: 0};

    int paidOrders = 0;
    double totalSales = 0;

    /// LABEL HELPERS
    String weeklyLabel(DateTime date) {
      return "${date.day}/${date.month}";
    }

    String monthlyWeekLabel(DateTime date) {
      final week = ((date.day - 1) ~/ 7) + 1;
      return 'Week ${week > 5 ? 5 : week}';
    }

    String yearlyLabel(DateTime date) {
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return months[date.month - 1];
    }

    /// PROCESS DATA
    for (final order in orders) {
      final status = (order['status'] ?? '').toString().toLowerCase();
      if (status != 'paid') continue;

      final createdAtRaw = order['created_at']?.toString();
      if (createdAtRaw == null) continue;

      final createdAt = DateTime.tryParse(createdAtRaw)?.toLocal();
      if (createdAt == null) continue;

      if (createdAt.isBefore(rangeStart)) continue;

      final amount = (order['total_amount'] as num?)?.toDouble() ?? 0;

      totalSales += amount;
      paidOrders += 1;

      final label = normalizedPeriod == 'yearly'
          ? yearlyLabel(createdAt)
          : normalizedPeriod == 'monthly'
              ? monthlyWeekLabel(createdAt)
              : weeklyLabel(createdAt);

      if (bucketTotals.containsKey(label)) {
        bucketTotals[label] = bucketTotals[label]! + amount;
      }
    }

    /// FIND MAX FOR GRAPH
    final maxBucket = bucketTotals.values.fold<double>(
      0,
      (max, value) => value > max ? value : max,
    );

    /// BUILD TREND
    final trend = labels.map((label) {
      final value = bucketTotals[label] ?? 0;

      final factor =
          maxBucket <= 0 ? 0.05 : (value / maxBucket).clamp(0.05, 1.0);

      return {
        'label': label,
        'factor': factor,
        'amount': value,
      };
    }).toList();

    return {
      'sales': totalSales,
      'orders': paidOrders,
      'revenue': totalSales,
      'trend': trend,
    };
  }

  Future<DashboardReport> fetchDashboardReport({
    required String shopId,
    required ReportPeriod period,
    ShiftFilter shiftFilter = ShiftFilter.all,
    DateTimeRange? customRange,
    String businessType = 'retail',
  }) async {
    return fetchEnterpriseDashboardReport(
      shopId: shopId,
      period: period,
      shiftFilter: shiftFilter,
      customRange: customRange,
      businessType: businessType,
    );
  }

  Future<DashboardReport> fetchEnterpriseDashboardReport({
    required String shopId,
    required ReportPeriod period,
    ShiftFilter shiftFilter = ShiftFilter.all,
    DateTimeRange? customRange,
    String businessType = 'retail',
  }) async {
    final cacheKey =
        'report_${shopId}_${period.name}_${shiftFilter.name}_${customRange?.start.millisecondsSinceEpoch}_${customRange?.end.millisecondsSinceEpoch}';
    final cachedTime = _reportCacheTime[cacheKey];
    if (cachedTime != null &&
        DateTime.now().difference(cachedTime) < const Duration(seconds: 30) &&
        _reportCache.containsKey(cacheKey)) {
      final cachedReport = _reportCache[cacheKey]!;
      debugPrint(
          '[Analytics] Dashboard Loaded (Cache) - Shop: $shopId, Period: ${period.name}, Orders: ${cachedReport.completedOrdersCount}, Revenue: ₹${cachedReport.totalSales}, Source: Cache');
      return cachedReport;
    }

    final stopwatch = Stopwatch()..start();
    final now = DateTime.now();
    DateTime start;
    DateTime end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    DateTime prevStart;
    DateTime prevEnd;

    String dateRangeText = '';
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];

    if (period == ReportPeriod.today) {
      start = DateTime(now.year, now.month, now.day);
      end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      prevStart = start.subtract(const Duration(days: 1));
      prevEnd = DateTime(
          prevStart.year, prevStart.month, prevStart.day, 23, 59, 59, 999);
      dateRangeText = '${now.day} ${monthNames[now.month - 1]} ${now.year}';
    } else if (period == ReportPeriod.yesterday) {
      start = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 1));
      end = DateTime(start.year, start.month, start.day, 23, 59, 59, 999);
      prevStart = start.subtract(const Duration(days: 1));
      prevEnd = DateTime(
          prevStart.year, prevStart.month, prevStart.day, 23, 59, 59, 999);
      dateRangeText =
          '${start.day} ${monthNames[start.month - 1]} ${start.year}';
    } else if (period == ReportPeriod.weekly) {
      start = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 6));
      end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      final duration = end.difference(start);
      prevStart = start.subtract(duration);
      prevEnd = start.subtract(const Duration(milliseconds: 1));
      dateRangeText =
          '${start.day} ${monthNames[start.month - 1]} – ${end.day} ${monthNames[end.month - 1]} ${end.year}';
    } else if (period == ReportPeriod.monthly) {
      start = DateTime(now.year, now.month, 1);
      end = DateTime(now.year, now.month + 1, 1)
          .subtract(const Duration(milliseconds: 1));
      prevStart = DateTime(now.year, now.month - 1, 1);
      prevEnd = start.subtract(const Duration(milliseconds: 1));
      dateRangeText = '${monthNames[now.month - 1]} ${now.year}';
    } else if (period == ReportPeriod.yearly) {
      start = DateTime(now.year, 1, 1);
      end = DateTime(now.year + 1, 1, 1)
          .subtract(const Duration(milliseconds: 1));
      prevStart = DateTime(now.year - 1, 1, 1);
      prevEnd = start.subtract(const Duration(milliseconds: 1));
      dateRangeText = '${now.year}';
    } else {
      if (customRange != null) {
        start = DateTime(customRange.start.year, customRange.start.month,
            customRange.start.day);
        end = DateTime(customRange.end.year, customRange.end.month,
            customRange.end.day, 23, 59, 59, 999);
      } else {
        start = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
      }
      final duration = end.difference(start);
      prevStart = start.subtract(duration);
      prevEnd = start.subtract(const Duration(milliseconds: 1));
      dateRangeText =
          '${start.day} ${monthNames[start.month - 1]} – ${end.day} ${monthNames[end.month - 1]} ${end.year}';
    }

    final rows = await _client.from('orders').select('*').eq('shop_id', shopId);
    final allOrders = List<Map<String, dynamic>>.from(rows as List);

    double totalSales = 0.0;
    int completedOrdersCount = 0;
    int pendingOrdersCount = 0;
    int cancelledOrdersCount = 0;
    int refundedOrdersCount = 0;
    int totalOrdersCount = 0;

    double totalDiscount = 0.0;
    double highestDiscount = 0.0;
    double totalTax = 0.0;
    double highestOrderValue = 0.0;
    double lowestOrderValue = double.maxFinite;
    double totalItemsCount = 0;

    double prevSales = 0.0;
    int prevOrdersCount = 0;

    final paymentMap = <String, Map<String, dynamic>>{};
    final itemSalesMap = <String, Map<String, dynamic>>{};
    final shiftSalesMap = <String, Map<String, dynamic>>{
      'Morning': {'amount': 0.0, 'count': 0},
      'Afternoon': {'amount': 0.0, 'count': 0},
      'Evening': {'amount': 0.0, 'count': 0},
      'Night': {'amount': 0.0, 'count': 0},
    };
    final hourlyMap = <int, Map<String, dynamic>>{
      for (int h = 0; h < 24; h++) h: {'amount': 0.0, 'count': 0}
    };

    String mapPaymentMethod(String pm) {
      final lower = pm.trim().toLowerCase();
      if (lower.contains('cash')) return 'Cash';
      if (lower.contains('upi') || lower.contains('qr')) return 'UPI';
      if (lower.contains('card') || lower.contains('swipe')) return 'Card';
      if (lower.contains('wallet')) return 'Wallet';
      if (lower.contains('bank')) return 'Bank';
      if (lower.contains('credit') || lower.contains('udhar')) return 'Credit';
      if (lower.contains('split')) return 'Split';
      return 'Others';
    }

    for (final order in allOrders) {
      final createdAtRaw = order['created_at']?.toString();
      if (createdAtRaw == null) continue;
      final dt = DateTime.tryParse(createdAtRaw)?.toLocal();
      if (dt == null) continue;

      final statusStr = (order['status'] ?? '').toString().toLowerCase();
      final isCompleted = OrderStatus.isCompleted(statusStr);

      // Previous period metrics calculation
      if (dt.isAfter(prevStart.subtract(const Duration(milliseconds: 1))) &&
          dt.isBefore(prevEnd.add(const Duration(milliseconds: 1)))) {
        if (isCompleted) {
          final amt = (order['total_amount'] as num?)?.toDouble() ?? 0.0;
          prevSales += amt;
          prevOrdersCount += 1;
        }
      }

      // Filter for current selected date range
      if (dt.isBefore(start) || dt.isAfter(end)) continue;

      if (OrderStatus.isCountable(statusStr)) {
        totalOrdersCount++;
      }

      if (statusStr == OrderStatus.pending) {
        pendingOrdersCount++;
      } else if (statusStr == OrderStatus.cancelled) {
        cancelledOrdersCount++;
      } else if (statusStr == OrderStatus.refunded) {
        refundedOrdersCount++;
      } else if (isCompleted) {
        completedOrdersCount++;
      }

      if (!isCompleted) continue;

      final amount = (order['total_amount'] as num?)?.toDouble() ?? 0.0;
      final discount = (order['discount_amount'] as num?)?.toDouble() ??
          (order['discount'] as num?)?.toDouble() ??
          0.0;
      final tax = (order['tax_amount'] as num?)?.toDouble() ??
          (order['tax'] as num?)?.toDouble() ??
          0.0;

      totalSales += amount;
      totalDiscount += discount;
      if (discount > highestDiscount) highestDiscount = discount;
      totalTax += tax;

      if (amount > highestOrderValue) highestOrderValue = amount;
      if (amount < lowestOrderValue && amount > 0) lowestOrderValue = amount;

      String shiftName = 'Morning';
      if (dt.hour >= 6 && dt.hour < 12) {
        shiftName = 'Morning';
      } else if (dt.hour >= 12 && dt.hour < 17) {
        shiftName = 'Afternoon';
      } else if (dt.hour >= 17 && dt.hour < 21) {
        shiftName = 'Evening';
      } else {
        shiftName = 'Night';
      }

      if (shiftFilter != ShiftFilter.all) {
        final matchesShift = (shiftFilter == ShiftFilter.morning &&
                shiftName == 'Morning') ||
            (shiftFilter == ShiftFilter.afternoon &&
                shiftName == 'Afternoon') ||
            (shiftFilter == ShiftFilter.evening && shiftName == 'Evening') ||
            (shiftFilter == ShiftFilter.night && shiftName == 'Night');
        if (!matchesShift) continue;
      }

      shiftSalesMap[shiftName]!['amount'] =
          (shiftSalesMap[shiftName]!['amount'] as double) + amount;
      shiftSalesMap[shiftName]!['count'] =
          (shiftSalesMap[shiftName]!['count'] as int) + 1;

      hourlyMap[dt.hour]!['amount'] =
          (hourlyMap[dt.hour]!['amount'] as double) + amount;
      hourlyMap[dt.hour]!['count'] = (hourlyMap[dt.hour]!['count'] as int) + 1;

      // Handle Payment Breakdown & Split Payments
      dynamic splitDetails = order['payment_details'] ??
          order['payment_breakdown'] ??
          order['split_payments'];
      if (splitDetails != null && splitDetails is String) {
        try {
          splitDetails = jsonDecode(splitDetails);
        } catch (_) {}
      }

      if (splitDetails is Map &&
          splitDetails.containsKey('payments') &&
          splitDetails['payments'] is List) {
        splitDetails = splitDetails['payments'];
      }

      if (splitDetails is Map) {
        splitDetails.forEach((key, val) {
          final mName = mapPaymentMethod(key.toString());
          final mAmt = (val as num?)?.toDouble() ?? 0.0;
          if (mAmt > 0 && mName != 'Split') {
            paymentMap.putIfAbsent(mName, () => {'amount': 0.0, 'count': 0});
            paymentMap[mName]!['amount'] =
                (paymentMap[mName]!['amount'] as double) + mAmt;
            paymentMap[mName]!['count'] =
                (paymentMap[mName]!['count'] as int) + 1;
          }
        });
      } else if (splitDetails is List) {
        for (final item in splitDetails) {
          if (item is Map) {
            final mName = mapPaymentMethod(
                (item['method'] ?? item['name'] ?? 'Others').toString());
            final mAmt = (item['amount'] as num?)?.toDouble() ?? 0.0;
            if (mAmt > 0 && mName != 'Split') {
              paymentMap.putIfAbsent(mName, () => {'amount': 0.0, 'count': 0});
              paymentMap[mName]!['amount'] =
                  (paymentMap[mName]!['amount'] as double) + mAmt;
              paymentMap[mName]!['count'] =
                  (paymentMap[mName]!['count'] as int) + 1;
            }
          }
        }
      } else {
        final pm =
            mapPaymentMethod((order['payment_method'] ?? 'Cash').toString());
        if (pm != 'Split') {
          paymentMap.putIfAbsent(pm, () => {'amount': 0.0, 'count': 0});
          paymentMap[pm]!['amount'] =
              (paymentMap[pm]!['amount'] as double) + amount;
          paymentMap[pm]!['count'] = (paymentMap[pm]!['count'] as int) + 1;
        }
      }

      final rawItems = order['line_items'];
      if (rawItems is List) {
        for (final item in rawItems) {
          if (item is Map) {
            final name =
                (item['name'] ?? item['product_name'] ?? 'Item').toString();
            final qty = (item['quantity'] as num?)?.toInt() ?? 1;
            final itemPrice = (item['price'] as num?)?.toDouble() ?? 0.0;
            final itemRev = itemPrice * qty;

            totalItemsCount += qty;

            itemSalesMap.putIfAbsent(name, () => {'qty': 0, 'revenue': 0.0});
            itemSalesMap[name]!['qty'] =
                (itemSalesMap[name]!['qty'] as int) + qty;
            itemSalesMap[name]!['revenue'] =
                (itemSalesMap[name]!['revenue'] as double) + itemRev;
          }
        }
      }
    }

    if (lowestOrderValue == double.maxFinite) lowestOrderValue = 0.0;

    // Average Order Value = Total Sales / Completed Orders (0 if no completed orders)
    final avgOrderValue =
        completedOrdersCount > 0 ? totalSales / completedOrdersCount : 0.0;
    final avgItemsPerOrder =
        completedOrdersCount > 0 ? totalItemsCount / completedOrdersCount : 0.0;
    final avgDiscount =
        completedOrdersCount > 0 ? totalDiscount / completedOrdersCount : 0.0;

    // Growth % calculation: returns 0.0 if previous period sales = 0 (UI renders "New")
    double calcGrowth(double curr, double prev) {
      if (prev <= 0) return 0.0;
      return ((curr - prev) / prev) * 100.0;
    }

    final prevAvgOrderValue =
        prevOrdersCount > 0 ? prevSales / prevOrdersCount : 0.0;
    final salesGrowthPct = calcGrowth(totalSales, prevSales);
    final ordersGrowthPct =
        calcGrowth(completedOrdersCount.toDouble(), prevOrdersCount.toDouble());
    final aovGrowthPct = calcGrowth(avgOrderValue, prevAvgOrderValue);

    final paymentBreakdowns = paymentMap.entries.map((entry) {
      final amt = entry.value['amount'] as double;
      final pct = totalSales > 0 ? (amt / totalSales) * 100.0 : 0.0;
      return PaymentBreakdown(
        method: entry.key,
        amount: amt,
        count: entry.value['count'] as int,
        percentage: pct,
      );
    }).toList();

    final shiftBreakdowns = shiftSalesMap.entries.map((e) {
      return ShiftSalesBreakdown(
        shiftName: e.key,
        amount: e.value['amount'] as double,
        orderCount: e.value['count'] as int,
      );
    }).toList();

    final categoryBreakdowns = [
      CategoryAnalytics(
        name: 'General Items',
        totalRevenue: totalSales,
        itemCount: totalItemsCount.toInt(),
        percentage: 100.0,
      )
    ];

    final sortedItems = itemSalesMap.entries.toList()
      ..sort(
          (a, b) => (b.value['qty'] as int).compareTo(a.value['qty'] as int));

    final topItems = sortedItems.take(10).map((e) {
      return TopSellingItem(
        name: e.key,
        quantitySold: e.value['qty'] as int,
        totalRevenue: e.value['revenue'] as double,
      );
    }).toList();

    final lowItems = sortedItems.reversed.take(5).map((e) {
      return TopSellingItem(
        name: e.key,
        quantitySold: e.value['qty'] as int,
        totalRevenue: e.value['revenue'] as double,
      );
    }).toList();

    List<TrendPoint> trendPoints = [];
    if (period == ReportPeriod.today || period == ReportPeriod.yesterday) {
      final blocks = [
        {
          'label': '8 AM',
          'hours': [6, 7, 8, 9]
        },
        {
          'label': '11 AM',
          'hours': [10, 11, 12, 13]
        },
        {
          'label': '2 PM',
          'hours': [14, 15, 16]
        },
        {
          'label': '5 PM',
          'hours': [17, 18, 19]
        },
        {
          'label': '8 PM',
          'hours': [20, 21, 22]
        },
        {
          'label': '11 PM',
          'hours': [23, 0, 1, 2, 3, 4, 5]
        },
      ];
      double maxAmt = 0.0;
      for (final b in blocks) {
        double bAmt = 0.0;
        for (final h in b['hours'] as List<int>) {
          bAmt += hourlyMap[h]?['amount'] as double? ?? 0.0;
        }
        if (bAmt > maxAmt) maxAmt = bAmt;
      }
      trendPoints = blocks.map((b) {
        double bAmt = 0.0;
        int bCnt = 0;
        for (final h in b['hours'] as List<int>) {
          bAmt += hourlyMap[h]?['amount'] as double? ?? 0.0;
          bCnt += hourlyMap[h]?['count'] as int? ?? 0;
        }
        final factor = maxAmt > 0 ? (bAmt / maxAmt).clamp(0.08, 1.0) : 0.08;
        return TrendPoint(
          label: b['label'] as String,
          subLabel: b['label'] as String,
          amount: bAmt,
          factor: factor,
          orderCount: bCnt,
        );
      }).toList();
    } else {
      final Map<String, double> bucketAmts = {};
      final Map<String, int> bucketCnts = {};

      for (int i = 0; i < (period == ReportPeriod.yearly ? 12 : 7); i++) {
        String label = '';
        if (period == ReportPeriod.yearly) {
          label = monthNames[i];
        } else {
          final d = start.add(Duration(days: i));
          label = '${d.day}/${d.month}';
        }
        bucketAmts[label] = 0.0;
        bucketCnts[label] = 0;
      }

      for (final order in allOrders) {
        final createdAtRaw = order['created_at']?.toString();
        if (createdAtRaw == null) continue;
        final dt = DateTime.tryParse(createdAtRaw)?.toLocal();
        if (dt == null) continue;
        final statusStr = (order['status'] ?? '').toString().toLowerCase();
        if (!OrderStatus.isCompleted(statusStr)) continue;
        if (dt.isBefore(start) || dt.isAfter(end)) continue;

        String key = period == ReportPeriod.yearly
            ? monthNames[dt.month - 1]
            : '${dt.day}/${dt.month}';

        final amt = (order['total_amount'] as num?)?.toDouble() ?? 0.0;
        bucketAmts[key] = (bucketAmts[key] ?? 0.0) + amt;
        bucketCnts[key] = (bucketCnts[key] ?? 0) + 1;
      }

      double maxAmt =
          bucketAmts.values.fold(0.0, (max, v) => v > max ? v : max);

      trendPoints = bucketAmts.entries.map((e) {
        final amt = e.value;
        final factor = maxAmt > 0 ? (amt / maxAmt).clamp(0.08, 1.0) : 0.08;
        return TrendPoint(
          label: e.key,
          subLabel: e.key,
          amount: amt,
          factor: factor,
          orderCount: bucketCnts[e.key] ?? 0,
        );
      }).toList();
    }

    final hourlyPoints = List.generate(24, (h) {
      final hourStr = h == 0
          ? '12 AM'
          : (h < 12 ? '$h AM' : (h == 12 ? '12 PM' : '${h - 12} PM'));
      return HourlySalesPoint(
        hourLabel: hourStr,
        amount: hourlyMap[h]!['amount'] as double,
        orderCount: hourlyMap[h]!['count'] as int,
      );
    });

    final insights = <String>[];
    if (totalSales > 0) {
      insights.add(
          'Revenue total is ₹${totalSales.toStringAsFixed(2)} across $completedOrdersCount completed orders.');
      if (salesGrowthPct > 0) {
        insights.add(
            'Sales increased by ${salesGrowthPct.toStringAsFixed(1)}% compared to the previous period.');
      } else if (salesGrowthPct < 0) {
        insights.add(
            'Sales decreased by ${salesGrowthPct.abs().toStringAsFixed(1)}% compared to the previous period.');
      }
      if (paymentBreakdowns.isNotEmpty) {
        final topPayment =
            paymentBreakdowns.reduce((a, b) => a.amount > b.amount ? a : b);
        insights.add(
            '${topPayment.method} is the preferred payment method (${topPayment.percentage.toStringAsFixed(0)}% of sales).');
      }
      if (topItems.isNotEmpty) {
        insights.add(
            '${topItems.first.name} is the top selling item with ${topItems.first.quantitySold} units sold.');
      }
    } else {
      insights.add(
          'No sales recorded for this selected period. Start billing to see real-time insights.');
    }

    final cgst = totalTax / 2;
    final sgst = totalTax / 2;
    final formattedNowText =
        '${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    final report = DashboardReport(
      period: period,
      shiftFilter: shiftFilter,
      dateRangeText: dateRangeText,
      lastUpdatedText: formattedNowText,
      businessType: businessType,
      totalSales: totalSales,
      completedOrdersCount: completedOrdersCount,
      pendingOrdersCount: pendingOrdersCount,
      cancelledOrdersCount: cancelledOrdersCount,
      refundedOrdersCount: refundedOrdersCount,
      totalOrdersCount: totalOrdersCount,
      avgOrderValue: avgOrderValue,
      avgItemsPerOrder: avgItemsPerOrder,
      highestOrderValue: highestOrderValue,
      lowestOrderValue: lowestOrderValue,
      totalDiscount: totalDiscount,
      avgDiscount: avgDiscount,
      highestDiscount: highestDiscount,
      cgstAmount: cgst,
      sgstAmount: sgst,
      igstAmount: 0.0,
      totalTax: totalTax,
      previousSales: prevSales,
      previousCompletedOrders: prevOrdersCount,
      previousAvgOrderValue: prevAvgOrderValue,
      salesGrowthPct: salesGrowthPct,
      ordersGrowthPct: ordersGrowthPct,
      aovGrowthPct: aovGrowthPct,
      paymentBreakdowns: paymentBreakdowns,
      shiftBreakdowns: shiftBreakdowns,
      categoryBreakdowns: categoryBreakdowns,
      trendPoints: trendPoints,
      hourlyPoints: hourlyPoints,
      topItems: topItems,
      lowItems: lowItems,
      insights: insights,
    );

    stopwatch.stop();
    debugPrint(
        '[Analytics] Dashboard Loaded - Shop: $shopId, Period: ${period.name}, Orders: $completedOrdersCount, Sales: ₹$totalSales, Load Time: ${stopwatch.elapsedMilliseconds} ms, Source: Supabase');

    _reportCache[cacheKey] = report;
    _reportCacheTime[cacheKey] = DateTime.now();

    return report;
  }

  Future<void> parkBill({
    required String shopId,
    required List<CartItem> items,
    String? customerMobile,
    String? notes,
  }) async {
    if (items.isEmpty) {
      throw Exception('Cannot park an empty bill.');
    }

    final subtotal = items.fold<double>(
      0,
      (sum, item) => sum + (item.price * item.quantity),
    );
    const taxAmount = 0.0;
    final totalAmount = subtotal + taxAmount;

    final createdBy = await _auditCreatedByUserIdOrNull();
    final serializedItems = items
        .map((item) => {
              'id': item.id,
              'name': item.name,
              'price': item.price,
              'quantity': item.quantity,
            })
        .toList();

    // Fallback path: if RPC isn't available, decrement `shop_products.stock`
    // for each item here to keep DB in sync. This is not fully atomic (RPC
    // recommended) but provides a client-side safeguard. We will attempt to
    // rollback any partial decrements on error.
    final decremented = <Map<String, dynamic>>[];
    try {
      for (final item in items) {
        final prodIdRaw = item.id;
        final pid = _asUuidOrNull(prodIdRaw);
        // If the item doesn't reference a product UUID (custom item), skip stock updates.
        if (pid == null) continue;

        final qty = item.quantity;

        final shopRow = await _client
            .from('shop_products')
            .select('stock')
            .eq('shop_id', shopId)
            .eq('product_id', pid)
            .maybeSingle();

        final currentStock = (shopRow?['stock'] as num?)?.toInt() ?? 0;
        if (currentStock < qty) {
          throw Exception('Insufficient stock for product ${item.name}');
        }

        // perform update
        await _client
            .from('shop_products')
            .update({'stock': currentStock - qty})
            .eq('shop_id', shopId)
            .eq('product_id', pid);

        decremented.add({'product_id': pid, 'qty': qty});
      }
    } catch (e) {
      // rollback any decremented
      for (final d in decremented) {
        try {
          final pid = d['product_id'] as String;
          final q = d['qty'] as int;
          // increment back
          final row = await _client
              .from('shop_products')
              .select('stock')
              .eq('shop_id', shopId)
              .eq('product_id', pid)
              .maybeSingle();
          final cur = (row?['stock'] as num?)?.toInt() ?? 0;
          await _client
              .from('shop_products')
              .update({'stock': cur + q})
              .eq('shop_id', shopId)
              .eq('product_id', pid);
        } catch (_) {}
      }
      rethrow;
    }
    final notesWithEmbeddedItems = (() {
      final serialized = jsonEncode(serializedItems);
      final cleanNotes = notes?.trim();
      if (cleanNotes == null || cleanNotes.isEmpty) {
        return '__PARKED_ITEMS__:$serialized';
      }
      return '$cleanNotes\n__PARKED_ITEMS__:$serialized';
    })();
    // Try line_items-first payloads, then relax optional fields to fit schema differences.
    final corePayload = <String, dynamic>{
      'shop_id': shopId,
      'status': 'parked',
      'subtotal': subtotal,
      'tax_amount': taxAmount,
      'total_amount': totalAmount,
    };

    final attempts = <Map<String, dynamic>>[
      {
        ...corePayload,
        'customer_mobile': customerMobile,
        'notes': notes,
        'created_by': createdBy,
        'payment_method': 'cash',
        'line_items': serializedItems,
      },
      {
        ...corePayload,
        'customer_mobile': customerMobile,
        'notes': notes,
        'payment_method': 'cash',
        'line_items': serializedItems,
      },
      {
        ...corePayload,
        'customer_mobile': customerMobile,
        'notes': notes,
        'line_items': serializedItems,
      },
      {
        ...corePayload,
        'line_items': serializedItems,
      },
      {
        ...corePayload,
        'customer_mobile': customerMobile,
        'notes': notesWithEmbeddedItems,
        'created_by': createdBy,
        'payment_method': 'cash',
      },
      {
        ...corePayload,
        'customer_mobile': customerMobile,
        'notes': notesWithEmbeddedItems,
      },
      {
        ...corePayload,
        'notes': notesWithEmbeddedItems,
      },
      {
        ...corePayload,
        'customer_mobile': customerMobile,
        'notes': notes,
        'created_by': createdBy,
        'payment_method': 'cash',
        'items': serializedItems,
      },
      {
        ...corePayload,
        'items': serializedItems,
      },
    ];

    Object? lastError;
    for (final payload in attempts) {
      try {
        await _client.from('orders').insert(payload);
        return;
      } catch (e) {
        lastError = e;
      }
    }

    throw Exception('Failed to park bill: $lastError');
  }

  /// Create a cart and its items in `carts` and `cart_items` tables.
  /// Returns the created cart row as a map.
  Future<Map<String, dynamic>> createCart({
    required String shopId,
    required List<CartItem> items,
    String? createdBy,
  }) async {
    // 1. Just throw a raw string here!
    if (items.isEmpty)
      throw 'Cart is empty. Please add items before checking out.';

    final createdById = createdBy ?? await _auditCreatedByUserIdOrNull();

    Object? lastError;
    Map<String, dynamic>? cartRow;
    final settings = await fetchShopSettingsForCurrentOwner(shopId: shopId);

    final bool shouldTrackInventory =
        settings['business_type']?.toString().toLowerCase() != 'restaurant';

    // Handle existing carts: restore stock for their items, then remove them.
    List<CartItem> existingItemsList = [];
    List<String> existingIds = [];
    try {
      final existing =
          await _client.from('carts').select('id').eq('shop_id', shopId);
      final existingList = List<Map<String, dynamic>>.from(existing as List);
      existingIds = existingList
          .map((r) => r['id']?.toString())
          .where((id) => id != null)
          .cast<String>()
          .toList();

      // Collect items from existing carts
      for (final cid in existingIds) {
        try {
          final rows = await _client
              .from('cart_items')
              .select('product_id,quantity')
              .eq('cart_id', cid);
          final list = List<Map<String, dynamic>>.from(rows as List);
          for (final row in list) {
            final pid = row['product_id']?.toString();
            final qty = (row['quantity'] as num?)?.toInt() ?? 0;
            if (pid != null && pid.isNotEmpty) {
              existingItemsList.add(
                CartItem(
                    id: pid, productId: pid, name: '', price: 0, quantity: qty),
              );
            }
          }
        } catch (_) {}
      }
    } catch (e) {
      throw Exception('Failed to read existing carts for shop $shopId: $e');
    }

    // Prepare new items (only those with valid UUID product_id affect stock)
    final newItemsForStock = <CartItem>[];
    for (final item in items) {
      final pid = _asUuidOrNull(item.productId) ?? _asUuidOrNull(item.id);
      if (pid != null) {
        newItemsForStock.add(
          CartItem(
            id: pid,
            productId: pid,
            name: item.name,
            price: 0,
            quantity: item.quantity,
          ),
        );
      }
    }

    // Pre-check availability for new items
    if (shouldTrackInventory) {
      try {
        for (final it in newItemsForStock) {
          final row = await _client
              .from('shop_products')
              .select('stock')
              .eq('shop_id', shopId)
              .eq('product_id', it.id)
              .maybeSingle();

          final currentStock = (row?['stock'] as num?)?.toInt() ?? 0;

          if (currentStock < it.quantity) {
            throw Exception('Insufficient stock for ${it.name}');
          }
        }
      } catch (e) {
        throw Exception('Stock check failed: $e');
      }
    }

    // Restore stock from existing carts before reserving new items
    if (shouldTrackInventory && existingItemsList.isNotEmpty) {
      try {
        await _incrementShopStocks(shopId, existingItemsList);
      } catch (e) {
        throw Exception('Failed to restore stock from existing cart items: $e');
      }
    }

    // Reserve stock for new items (decrement). If this fails, attempt to
    // re-reserve previous items to restore prior state.
    if (shouldTrackInventory && newItemsForStock.isNotEmpty) {
      try {
        await _decrementShopStocks(shopId, newItemsForStock);
      } catch (e) {
        // attempt to revert restoration by decrementing existing items again
        try {
          if (existingItemsList.isNotEmpty) {
            await _decrementShopStocks(shopId, existingItemsList);
          }
        } catch (_) {}
        throw Exception('Failed to reserve stock for new cart items: $e');
      }
    }

    // Delete previous carts/items for this shop now that stock is handled
    if (existingIds.isNotEmpty) {
      for (final id in existingIds) {
        try {
          await _client.from('cart_items').delete().eq('cart_id', id);
        } catch (_) {}
      }
      for (final id in existingIds) {
        try {
          await _client.from('carts').delete().eq('id', id);
        } catch (_) {}
      }
    }

    try {
      cartRow = await _client
          .from('carts')
          .insert({
            'shop_id': shopId,
            'created_by': createdById,
          })
          .select()
          .maybeSingle();
    } catch (e) {
      lastError = e;
    }

    if (cartRow == null) {
      throw Exception('Failed to create cart: $lastError');
    }

    final cartId = cartRow['id']?.toString();
    if (cartId == null || cartId.isEmpty) {
      throw Exception('Failed to obtain created cart id.');
    }

    final itemsPayload = items.map((item) {
      final pid = _asUuidOrNull(item.productId) ?? _asUuidOrNull(item.id);
      final map = <String, dynamic>{
        'cart_id': cartId,
        'name': item.name,
        'unit_price': item.price,
        'quantity': item.quantity,
      };
      if (pid != null) map['product_id'] = pid;
      return map;
    }).toList();

    try {
      await _client.from('cart_items').insert(itemsPayload);
    } catch (e) {
      // rollback created cart on failure to insert items
      try {
        await _client.from('cart_items').delete().eq('cart_id', cartId);
      } catch (_) {}
      try {
        await _client.from('carts').delete().eq('id', cartId);
      } catch (_) {}

      // rollback stock reservations: increment new items back
      try {
        if (shouldTrackInventory && newItemsForStock.isNotEmpty) {
          await _incrementShopStocks(shopId, newItemsForStock);
        }
      } catch (_) {}

      // attempt to re-reserve previous items (decrement) so prior state is restored
      try {
        if (shouldTrackInventory && existingItemsList.isNotEmpty) {
          await _decrementShopStocks(shopId, existingItemsList);
        }
      } catch (_) {}

      throw Exception('Failed to insert cart items: $e');
    }

    return Map<String, dynamic>.from(cartRow as Map);
  }

  Future<void> deleteCartItemForShop({
    required String shopId,
    required CartItem item,
  }) async {
    final cartRows =
        await _client.from('carts').select('id').eq('shop_id', shopId);

    final cartIds = List<Map<String, dynamic>>.from(cartRows as List)
        .map((row) => row['id']?.toString())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toList();

    if (cartIds.isEmpty) return;

    final pid = _asUuidOrNull(item.productId) ?? _asUuidOrNull(item.id);
    final removedForStock = <CartItem>[];

    for (final cartId in cartIds) {
      final rows = await _client
          .from('cart_items')
          .select('id,product_id,name,unit_price,quantity')
          .eq('cart_id', cartId);

      final list = List<Map<String, dynamic>>.from(rows as List);

      for (final row in list) {
        final rowId = row['id']?.toString();
        if (rowId == null || rowId.isEmpty) continue;

        bool matches;
        if (pid != null) {
          matches = row['product_id']?.toString() == pid;
        } else {
          final rowName = row['name']?.toString() ?? '';
          final rowPrice = (row['unit_price'] as num?)?.toDouble() ?? 0.0;
          matches =
              rowName == item.name && (rowPrice - item.price).abs() < 0.0001;
        }

        if (!matches) continue;

        final rowPid = _asUuidOrNull(row['product_id']?.toString() ?? '');
        final qty = (row['quantity'] as num?)?.toInt() ?? 0;

        await _client.from('cart_items').delete().eq('id', rowId);

        if (rowPid != null && qty > 0) {
          removedForStock.add(
            CartItem(
              id: rowPid,
              productId: rowPid,
              name: row['name']?.toString() ?? '',
              price: 0,
              quantity: qty,
            ),
          );
        }
      }
    }

    if (removedForStock.isNotEmpty) {
      await _incrementShopStocks(shopId, removedForStock);
    }
  }

  Future<List<Map<String, dynamic>>> fetchParkedBillsForShop(
      String shopId) async {
    try {
      final rows = await _client
          .from('orders')
          .select('*')
          .eq('shop_id', shopId)
          .eq('status', 'parked')
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(rows as List);
    } catch (_) {
      // Backward compatibility for setups exposing parked bills via a separate table/view.
      final rows = await _client
          .from('parked_bills')
          .select('*')
          .eq('shop_id', shopId)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(rows as List);
    }
  }

  Future<Map<String, dynamic>?> fetchOrderById(String orderId) async {
    final row = await _client
        .from('orders')
        .select('*')
        .eq('id', orderId)
        .maybeSingle();

    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<List<Map<String, dynamic>>> fetchOrdersForShop({
    required String shopId,
    String period = 'all',
  }) async {
    final now = DateTime.now().toUtc();
    DateTime? from;

    switch (period.toLowerCase()) {
      case 'today':
        from = DateTime.utc(now.year, now.month, now.day);
        break;
      case 'week':
        from = now.subtract(const Duration(days: 7));
        break;
      case 'month':
        from = DateTime.utc(now.year, now.month, 1);
        break;
      default:
        from = null;
    }

    var query = _client.from('orders').select('*').eq('shop_id', shopId);
    if (from != null) {
      query = query.gte('created_at', from.toIso8601String());
    }

    final rows = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<Map<String, double>> fetchDailyPaymentBreakdown(String shopId) async {
    final now = DateTime.now().toUtc();
    final start = DateTime.utc(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));

    final rows = await _client
        .from('orders')
        .select('payment_method,total_amount,status,created_at')
        .eq('shop_id', shopId)
        .eq('status', 'paid')
        .gte('created_at', start.toIso8601String())
        .lt('created_at', end.toIso8601String());

    final result = <String, double>{
      'cash': 0.0,
      'card': 0.0,
      'upi': 0.0,
      'wallet': 0.0,
    };

    for (final row in List<Map<String, dynamic>>.from(rows as List)) {
      final amount = (row['total_amount'] as num?)?.toDouble() ?? 0.0;
      final method = (row['payment_method']?.toString() ?? '').toLowerCase();

      if (method.contains('cash')) {
        result['cash'] = (result['cash'] ?? 0.0) + amount;
      } else if (method.contains('card')) {
        result['card'] = (result['card'] ?? 0.0) + amount;
      } else if (method.contains('upi') || method.contains('qr')) {
        result['upi'] = (result['upi'] ?? 0.0) + amount;
      } else if (method.contains('wallet')) {
        result['wallet'] = (result['wallet'] ?? 0.0) + amount;
      }
    }

    return result;
  }

  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {
    await _client.from('orders').update({'status': status}).eq('id', orderId);
  }

  Future<void> deleteParkedOrder({
    String? orderId,
    String? parkedBillId,
  }) async {
    final trimmedOrderId = orderId?.trim();
    final trimmedParkedBillId = parkedBillId?.trim();

    if ((trimmedOrderId == null || trimmedOrderId.isEmpty) &&
        (trimmedParkedBillId == null || trimmedParkedBillId.isEmpty)) {
      return;
    }

    Object? lastError;

    Future<bool> tryDelete(Future<void> Function() action) async {
      try {
        await action();
        return true;
      } catch (e) {
        lastError = e;
        return false;
      }
    }

    var anyDeleteSucceeded = false;

    if (trimmedParkedBillId != null && trimmedParkedBillId.isNotEmpty) {
      anyDeleteSucceeded = await tryDelete(() async {
            await _client
                .from('parked_bills')
                .delete()
                .eq('id', trimmedParkedBillId);
          }) ||
          anyDeleteSucceeded;
    }

    if (trimmedOrderId != null && trimmedOrderId.isNotEmpty) {
      anyDeleteSucceeded = await tryDelete(() async {
            await _client
                .from('parked_bills')
                .delete()
                .eq('order_id', trimmedOrderId);
          }) ||
          anyDeleteSucceeded;

      anyDeleteSucceeded = await tryDelete(() async {
            await _client
                .from('orders')
                .delete()
                .eq('id', trimmedOrderId)
                .eq('status', 'parked');
          }) ||
          anyDeleteSucceeded;
    }

    if (!anyDeleteSucceeded && lastError != null) {
      throw Exception('Failed to delete parked bill: $lastError');
    }
  }

  /// Create a finalized order (paid or otherwise) in the `orders` table.
  /// This does NOT touch `parked_bills`.
  Future<Map<String, dynamic>> createOrder({
    required String shopId,
    required List<CartItem> items,
    String? customerMobile,
    String? notes,
    required String paymentMethod,
    Map<String, dynamic>? paymentDetailsJson,
    String status = 'paid',
    bool isRestaurant = false,
  }) async {
    // Try server-side atomic RPC first (if available). If it fails, fall back
    // to the existing client-side insert/merge logic for backward compatibility.
    if (!isRestaurant) {
      try {
        return await createOrderAtomic(
          shopId: shopId,
          items: items,
          customerMobile: customerMobile,
          notes: notes,
          paymentMethod: paymentMethod,
          status: status,
        );
      } catch (_) {
        // ignore and continue with fallback insert path below
      }
    }
    if (items.isEmpty) throw Exception('Cannot create an order with no items.');

    final subtotal = items.fold<double>(
        0, (sum, item) => sum + (item.price * item.quantity));
    const taxAmount = 0.0;
    final totalAmount = subtotal + taxAmount;

    final createdBy = await _auditCreatedByUserIdOrNull();

    String? _mapPaymentMethod(String pm) {
      final lower = pm.trim().toLowerCase();
      if (lower.isEmpty) return null;
      if (lower.contains('cash')) return 'Cash';
      if (lower.contains('upi') || lower.contains('qr')) return 'UPI';
      if (lower.contains('split')) return 'Split';
      if (lower.contains('card') || lower.contains('swipe')) return 'Card';
      if (lower.contains('wallet')) return 'Wallet';
      return pm[0].toUpperCase() + pm.substring(1);
    }

    final normalizedPaymentMethod = _mapPaymentMethod(paymentMethod);

    final serializedItems = items
        .map((item) => {
              'id': item.id,
              'name': item.name,
              'price': item.price,
              'quantity': item.quantity,
            })
        .toList();

    final payload = <String, dynamic>{
      'shop_id': shopId,
      'created_by': createdBy,
      'customer_mobile': customerMobile,
      'status': status,
      'payment_method': normalizedPaymentMethod,
      if (paymentDetailsJson != null) 'payment_details': paymentDetailsJson,
      'line_items': serializedItems,
      'subtotal': subtotal,
      'tax_amount': taxAmount,
      'total_amount': totalAmount,
      'notes': notes,
    };
    // Insert a new distinct order row in orders table
    Object? lastError;
    Map<String, dynamic>? row;

    try {
      row = await _client.from('orders').insert(payload).select().maybeSingle();
    } catch (e) {
      lastError = e;
      final errStr = e.toString().toLowerCase();

      final fallbackPayload = Map<String, dynamic>.from(payload);
      if (errStr.contains('payment_details')) {
        fallbackPayload.remove('payment_details');
      }
      if (errStr.contains('line_items')) {
        fallbackPayload.remove('line_items');
      }

      if (fallbackPayload.length != payload.length) {
        try {
          row = await _client
              .from('orders')
              .insert(fallbackPayload)
              .select()
              .maybeSingle();
        } catch (e2) {
          lastError = e2;
          final minimalPayload = Map<String, dynamic>.from(payload)
            ..remove('payment_details')
            ..remove('line_items');
          try {
            row = await _client
                .from('orders')
                .insert(minimalPayload)
                .select()
                .maybeSingle();
          } catch (e3) {
            lastError = e3;
          }
        }
      }
    }

    if (row == null) {
      throw Exception('Failed to create order: $lastError');
    }

    // Invalidate report cache for this shop so dashboard displays updated analytics
    invalidateReportCache(shopId);

    // Optionally insert an audit log
    await _insertAuditLog(
        entityType: 'order',
        entityId: row['id']?.toString(),
        action: 'create',
        payload: payload);

    return Map<String, dynamic>.from(row as Map);
  }

  // ------------------ Utilities / Example Queries ------------------
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    try {
      final row =
          await _client.from('users').select().eq('id', userId).single();
      return Map<String, dynamic>.from(row);
    } catch (_) {
      return null;
    }
  }

  // ------------------ Products ------------------
  Future<List<ProductModel>> fetchProducts() async {
    final rows = await _client
        .from('products')
        .select('id,name,category,price,low_stock,stock,barcode')
        .order('created_at', ascending: false);

    final products = List<Map<String, dynamic>>.from(rows as List);
    return products.map((p) {
      return ProductModel(
        id: p['id']?.toString() ?? '',
        name: p['name']?.toString() ?? '',
        category: p['category']?.toString() ?? 'General',
        price: (p['price'] as num?)?.toDouble() ?? 0,
        stock: (p['stock'] as num?)?.toInt() ?? 0,
        barcode: p['barcode']?.toString() ?? '',
        lowStock: p['low_stock'] == true,
      );
    }).toList();
  }

  Future<List<ProductModel>> fetchProductsForShop(String shopId) async {
    List<Map<String, dynamic>> items = [];
    Map<String, List<String>> itemShiftsMap = {};

    try {
      final rows = await _client
          .from('shop_products')
          .select(
              'stock,price,opening_stock,supplier,purchase_price,warehouse,shelf,product:products(id,name,category,price,low_stock,barcode,image,available_all_day,status,prep_time,is_veg,description,display_order)')
          .eq('shop_id', shopId);

      items = List<Map<String, dynamic>>.from(rows as List);

      try {
        final itemShiftsRows =
            await _client.from('item_shifts').select('item_id, shift_id');
        final itemShiftsList =
            List<Map<String, dynamic>>.from(itemShiftsRows as List);
        for (final row in itemShiftsList) {
          final itemId = row['item_id']?.toString() ?? '';
          final shiftId = row['shift_id']?.toString() ?? '';
          if (itemId.isNotEmpty && shiftId.isNotEmpty) {
            itemShiftsMap.putIfAbsent(itemId, () => []).add(shiftId);
          }
        }
      } catch (_) {}
    } catch (_) {
      try {
        final rows = await _client
            .from('shop_products')
            .select(
                'stock,price,product:products(id,name,category,price,low_stock,barcode)')
            .eq('shop_id', shopId);
        items = List<Map<String, dynamic>>.from(rows as List);
      } catch (_) {}
    }

    return items.map((row) {
      final product = Map<String, dynamic>.from(row['product'] as Map);
      final basePrice = (product['price'] as num?)?.toDouble() ?? 0;
      final overridePrice = (row['price'] as num?)?.toDouble();
      final productId = product['id']?.toString() ?? '';

      final rawIsActive = product['is_active'];
      final rawStatus = product['status']?.toString();
      final bool isActive = rawIsActive is bool
          ? rawIsActive
          : (rawStatus != null ? rawStatus.toLowerCase() == 'active' : true);
      final String status = rawStatus ?? (isActive ? 'Active' : 'Inactive');

      return ProductModel(
        id: productId,
        name: product['name']?.toString() ?? '',
        category: product['category']?.toString() ?? 'General',
        price: overridePrice ?? basePrice,
        stock: (row['stock'] as num?)?.toInt() ?? 0,
        barcode: product['barcode']?.toString() ?? '',
        lowStock: product['low_stock'] == true,
        image: product['image']?.toString(),
        availableAllDay: product['available_all_day'] != false,
        status: status,
        isActive: isActive,
        prepTime: (product['prep_time'] as num?)?.toInt() ?? 0,
        isVeg: product['is_veg'] != false,
        description: product['description']?.toString(),
        displayOrder: (product['display_order'] as num?)?.toInt() ?? 0,
        openingStock: (row['opening_stock'] as num?)?.toInt() ?? 0,
        supplier: row['supplier']?.toString(),
        purchasePrice: (row['purchase_price'] as num?)?.toDouble() ?? 0.0,
        warehouse: row['warehouse']?.toString(),
        shelf: row['shelf']?.toString(),
        shiftIds: itemShiftsMap[productId] ?? const <String>[],
      );
    }).toList();
  }

  Future<ProductModel> createProduct(ProductModel product) async {
    Object? lastError;
    Map<String, dynamic>? row;

    try {
      row = await _client
          .from('products')
          .insert({
            'name': product.name,
            'category': product.category,
            'price': product.price,
            'low_stock': product.lowStock,
            'stock': product.stock,
            'barcode': product.barcode,
          })
          .select('id,name,category,price,low_stock,stock,barcode')
          .single();
    } catch (e) {
      lastError = e;
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('stock')) {
        try {
          row = await _client
              .from('products')
              .insert({
                'name': product.name,
                'category': product.category,
                'price': product.price,
                'low_stock': product.lowStock,
              })
              .select('id,name,category,price,low_stock,barcode')
              .single();
        } catch (e2) {
          lastError = e2;
        }
      }
    }

    if (row == null) {
      throw Exception('Failed to create product: $lastError');
    }

    return ProductModel(
      id: row['id']?.toString() ?? '',
      name: row['name']?.toString() ?? '',
      category: row['category']?.toString() ?? 'General',
      price: (row['price'] as num?)?.toDouble() ?? 0,
      stock: (row['stock'] as num?)?.toInt() ?? product.stock,
      barcode: row['barcode']?.toString() ?? product.barcode,
      lowStock: row['low_stock'] == true,
    );
  }

  Future<ProductModel> createProductForShop(
      {required String shopId, required ProductModel product}) async {
    final normalizedName = product.name.trim();
    final normalizedBarcode = product.barcode.trim();
    final normalizedNameLower = normalizedName.toLowerCase();
    final normalizedBarcodeCompact =
        normalizedBarcode.replaceAll(RegExp(r'\s+'), '');

    bool barcodeMatches(String existing) {
      final a = existing.trim();
      if (a.isEmpty || normalizedBarcode.isEmpty) return false;
      if (a == normalizedBarcode) return true;
      return a.replaceAll(RegExp(r'\s+'), '') == normalizedBarcodeCompact;
    }

    Map<String, dynamic>? matchedProduct;
    final matchedShopRows = <Map<String, dynamic>>[];

    // 1) Strongest match: product already attached to this shop.
    final shopLinked = await _client
        .from('shop_products')
        .select(
            'stock,product:products(id,name,category,price,low_stock,barcode,stock)')
        .eq('shop_id', shopId);

    for (final row in List<Map<String, dynamic>>.from(shopLinked as List)) {
      final productMap = Map<String, dynamic>.from(row['product'] as Map);
      final existingName =
          (productMap['name']?.toString() ?? '').trim().toLowerCase();
      final existingBarcode = productMap['barcode']?.toString() ?? '';

      final isBarcodeMatch = barcodeMatches(existingBarcode);
      final isNameMatch =
          existingName.isNotEmpty && existingName == normalizedNameLower;

      if (isBarcodeMatch || isNameMatch) {
        matchedShopRows.add({
          'product': productMap,
          'stock': (row['stock'] as num?)?.toInt() ?? 0,
        });
      }
    }

    if (matchedShopRows.isNotEmpty) {
      matchedProduct =
          Map<String, dynamic>.from(matchedShopRows.first['product'] as Map);
    }

    // 2) Fallback: global product (not yet linked to this shop).
    if (matchedProduct == null && normalizedBarcode.isNotEmpty) {
      final rows = await _client
          .from('products')
          .select('id,name,category,price,low_stock,barcode,stock')
          .eq('barcode', normalizedBarcode)
          .limit(1);
      final list = List<Map<String, dynamic>>.from(rows as List);
      if (list.isNotEmpty) {
        matchedProduct = list.first;
      }

      if (matchedProduct == null) {
        final barcodeRows = await _client
            .from('products')
            .select('id,name,category,price,low_stock,barcode,stock')
            .not('barcode', 'is', null);
        for (final row
            in List<Map<String, dynamic>>.from(barcodeRows as List)) {
          final existingBarcode = row['barcode']?.toString() ?? '';
          if (barcodeMatches(existingBarcode)) {
            matchedProduct = row;
            break;
          }
        }
      }
    }

    if (matchedProduct == null) {
      final rows = await _client
          .from('products')
          .select('id,name,category,price,low_stock,barcode,stock')
          .ilike('name', normalizedName)
          .limit(1);
      final list = List<Map<String, dynamic>>.from(rows as List);
      if (list.isNotEmpty) {
        matchedProduct = list.first;
      }
    }

    late final Map<String, dynamic> productRow;
    late final String productId;
    late final int nextShopStock;

    if (matchedProduct != null) {
      productId = matchedProduct['id']?.toString() ?? '';
      var existingShopStock = 0;
      for (final row in matchedShopRows) {
        existingShopStock += (row['stock'] as int?) ?? 0;
      }

      // If duplicates already exist in this shop for same scanned product,
      // collapse them by keeping one product mapping.
      if (matchedShopRows.length > 1) {
        for (int i = 1; i < matchedShopRows.length; i++) {
          final duplicateProduct =
              Map<String, dynamic>.from(matchedShopRows[i]['product'] as Map);
          final duplicateProductId = duplicateProduct['id']?.toString() ?? '';
          if (duplicateProductId.isEmpty || duplicateProductId == productId)
            continue;
          await _client
              .from('shop_products')
              .delete()
              .eq('shop_id', shopId)
              .eq('product_id', duplicateProductId);
        }
      }

      // If no direct shop row matched but global product matched, read current stock.
      if (existingShopStock == 0) {
        final existingShopProduct = await _client
            .from('shop_products')
            .select('stock')
            .eq('shop_id', shopId)
            .eq('product_id', productId)
            .maybeSingle();
        existingShopStock =
            (existingShopProduct?['stock'] as num?)?.toInt() ?? 0;
      }

      nextShopStock = existingShopStock + product.stock;

      final updatedRows = await _client
          .from('products')
          .update({
            'name': normalizedName,
            'category': product.category,
            'price': product.price,
            'low_stock': product.lowStock,
            'barcode': normalizedBarcode,
            'image': product.image,
            'available_all_day': product.availableAllDay,
            'status': product.status,
            'prep_time': product.prepTime,
            'is_veg': product.isVeg,
            'description': product.description,
            'display_order': product.displayOrder,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', productId)
          .select(
              'id,name,category,price,low_stock,barcode,stock,image,available_all_day,status,prep_time,is_veg,description,display_order');
      final updatedList = List<Map<String, dynamic>>.from(updatedRows as List);
      if (updatedList.isEmpty) {
        throw Exception('Failed to update product: no row returned');
      }
      productRow = updatedList.first;

      await _saveShopProductMapping(
        shopId: shopId,
        productId: productId,
        stock: nextShopStock,
        price: product.price,
        openingStock: product.openingStock,
        supplier: product.supplier,
        purchasePrice: product.purchasePrice,
        warehouse: product.warehouse,
        shelf: product.shelf,
      );
    } else {
      final insertedRows = await _client.from('products').insert({
        if (product.id.isNotEmpty) 'id': product.id,
        'name': normalizedName,
        'category': product.category,
        'price': product.price,
        'low_stock': product.lowStock,
        'barcode': normalizedBarcode,
        'stock': product.stock,
        'image': product.image,
        'available_all_day': product.availableAllDay,
        'status': product.status,
        'prep_time': product.prepTime,
        'is_veg': product.isVeg,
        'description': product.description,
        'display_order': product.displayOrder,
      }).select(
          'id,name,category,price,low_stock,barcode,stock,image,available_all_day,status,prep_time,is_veg,description,display_order');
      final insertedList =
          List<Map<String, dynamic>>.from(insertedRows as List);
      if (insertedList.isEmpty) {
        throw Exception('Failed to create product: no row returned');
      }
      productRow = insertedList.first;

      productId = productRow['id']?.toString() ?? '';
      nextShopStock = product.stock;

      await _saveShopProductMapping(
        shopId: shopId,
        productId: productId,
        stock: nextShopStock,
        price: product.price,
        openingStock: product.openingStock,
        supplier: product.supplier,
        purchasePrice: product.purchasePrice,
        warehouse: product.warehouse,
        shelf: product.shelf,
      );
    }

    // Save shift associations
    await saveItemShifts(productId, product.shiftIds);

    return ProductModel(
      id: productId,
      name: productRow['name']?.toString() ?? normalizedName,
      category: productRow['category']?.toString() ?? 'General',
      price: (productRow['price'] as num?)?.toDouble() ?? product.price,
      stock: nextShopStock,
      barcode: productRow['barcode']?.toString() ?? normalizedBarcode,
      lowStock: productRow['low_stock'] == true,
      image: productRow['image']?.toString(),
      availableAllDay: productRow['available_all_day'] != false,
      status: productRow['status']?.toString() ?? 'Active',
      prepTime: (productRow['prep_time'] as num?)?.toInt() ?? 0,
      isVeg: productRow['is_veg'] != false,
      description: productRow['description']?.toString(),
      displayOrder: (productRow['display_order'] as num?)?.toInt() ?? 0,
      openingStock: product.openingStock,
      supplier: product.supplier,
      purchasePrice: product.purchasePrice,
      warehouse: product.warehouse,
      shelf: product.shelf,
      shiftIds: product.shiftIds,
    );
  }

  Future<void> deleteProduct(String id) async {
    final productSnapshot = await _client
        .from('products')
        .select('id,name,category,price,low_stock')
        .eq('id', id)
        .maybeSingle();

    await _client.from('products').delete().eq('id', id);

    await _insertAuditLog(
      entityType: 'product',
      entityId: _asUuidOrNull(id),
      action: 'delete',
      payload: {
        'source': 'products',
        'deleted_product_id': id,
        'deleted_by': _currentActorPayload(),
        'snapshot': productSnapshot,
      },
    );
  }

  Future<void> deleteProductFromShop(
      {required String shopId, required String productId}) async {
    final productSnapshot = await _client
        .from('products')
        .select('id,name,category,price,low_stock')
        .eq('id', productId)
        .maybeSingle();

    final shopProductSnapshot = await _client
        .from('shop_products')
        .select('shop_id,product_id,stock,price')
        .eq('shop_id', shopId)
        .eq('product_id', productId)
        .maybeSingle();

    await _client
        .from('shop_products')
        .delete()
        .eq('shop_id', shopId)
        .eq('product_id', productId);

    await _insertAuditLog(
      entityType: 'product',
      entityId: _asUuidOrNull(productId),
      action: 'delete',
      payload: {
        'source': 'shop_products',
        'shop_id': shopId,
        'deleted_product_id': productId,
        'deleted_by': _currentActorPayload(),
        'shop_product_snapshot': shopProductSnapshot,
        'product_snapshot': productSnapshot,
      },
    );
  }

  Future<ProductModel> updateProduct(ProductModel product) async {
    Object? lastError;
    Map<String, dynamic>? row;

    try {
      row = await _client
          .from('products')
          .update({
            'name': product.name,
            'category': product.category,
            'price': product.price,
            'low_stock': product.lowStock,
            'stock': product.stock,
            'barcode': product.barcode,
          })
          .eq('id', product.id)
          .select('id,name,category,price,low_stock,stock,barcode')
          .single();
    } catch (e) {
      lastError = e;
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('stock')) {
        try {
          row = await _client
              .from('products')
              .update({
                'name': product.name,
                'category': product.category,
                'price': product.price,
                'low_stock': product.lowStock,
              })
              .eq('id', product.id)
              .select('id,name,category,price,low_stock,barcode')
              .single();
        } catch (e2) {
          lastError = e2;
        }
      }
    }

    if (row == null) throw Exception('Failed to update product: $lastError');

    return ProductModel(
      id: row['id']?.toString() ?? '',
      name: row['name']?.toString() ?? '',
      category: row['category']?.toString() ?? 'General',
      price: (row['price'] as num?)?.toDouble() ?? 0,
      stock: (row['stock'] as num?)?.toInt() ?? product.stock,
      barcode: row['barcode']?.toString() ?? product.barcode,
      lowStock: row['low_stock'] == true,
    );
  }

  Future<ProductModel> updateProductForShop(
      {required String shopId, required ProductModel product}) async {
    final row = await _client
        .from('products')
        .update({
          'name': product.name,
          'category': product.category,
          'price': product.price,
          'low_stock': product.lowStock,
          'stock': product.stock,
          'barcode': product.barcode,
          'image': product.image,
          'available_all_day': product.availableAllDay,
          'status': product.status,
          'prep_time': product.prepTime,
          'is_veg': product.isVeg,
          'description': product.description,
          'display_order': product.displayOrder,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', product.id)
        .select(
            'id,name,category,price,low_stock,stock,barcode,image,available_all_day,status,prep_time,is_veg,description,display_order')
        .single();

    await _saveShopProductMapping(
      shopId: shopId,
      productId: product.id,
      stock: product.stock,
      price: product.price,
      openingStock: product.openingStock,
      supplier: product.supplier,
      purchasePrice: product.purchasePrice,
      warehouse: product.warehouse,
      shelf: product.shelf,
    );

    // Save shift associations
    await saveItemShifts(product.id, product.shiftIds);

    return ProductModel(
      id: row['id']?.toString() ?? '',
      name: row['name']?.toString() ?? '',
      category: row['category']?.toString() ?? 'General',
      price: (row['price'] as num?)?.toDouble() ?? 0,
      stock: (row['stock'] as num?)?.toInt() ?? product.stock,
      barcode: row['barcode']?.toString() ?? product.barcode,
      lowStock: row['low_stock'] == true,
      image: row['image']?.toString(),
      availableAllDay: row['available_all_day'] != false,
      status: row['status']?.toString() ?? 'Active',
      prepTime: (row['prep_time'] as num?)?.toInt() ?? 0,
      isVeg: row['is_veg'] != false,
      description: row['description']?.toString(),
      displayOrder: (row['display_order'] as num?)?.toInt() ?? 0,
      openingStock: product.openingStock,
      supplier: product.supplier,
      purchasePrice: product.purchasePrice,
      warehouse: product.warehouse,
      shelf: product.shelf,
      shiftIds: product.shiftIds,
    );
  }

  Future<void> updateItemStatus({
    required String shopId,
    required String itemId,
    required bool isActive,
  }) async {
    final statusStr = isActive ? 'Active' : 'Inactive';

    try {
      await _client.from('products').update({
        'status': statusStr,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', itemId);
    } catch (_) {
      try {
        await _client.from('products').update({
          'status': statusStr,
        }).eq('id', itemId);
      } catch (_) {}
    }
  }

  String? _asUuidOrNull(String value) {
    final regex = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    );
    return regex.hasMatch(value) ? value : null;
  }

  Future<void> _saveShopProductMapping({
    required String shopId,
    required String productId,
    required int stock,
    required double price,
    int openingStock = 0,
    String? supplier,
    double purchasePrice = 0.0,
    String? warehouse,
    String? shelf,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    await _client.from('shop_products').upsert({
      'shop_id': shopId,
      'product_id': productId,
      'stock': stock,
      'price': price,
      'opening_stock': openingStock,
      'supplier': supplier,
      'purchase_price': purchasePrice,
      'warehouse': warehouse,
      'shelf': shelf,
      'updated_at': nowIso,
    }, onConflict: 'shop_id,product_id');
  }

  Map<String, dynamic> _currentActorPayload() {
    final userId = currentUser?.id;
    final employeeId = EmployeeSession.employeeId;
    return {
      'auth_user_id': userId,
      'employee_id': employeeId,
      'employee_name': EmployeeSession.employeeName,
      'employee_role': EmployeeSession.employeeRole,
      'shop_id': EmployeeSession.shopId,
      'shop_name': EmployeeSession.shopName,
    };
  }

  Future<String?> _auditCreatedByUserIdOrNull() async {
    final userId = currentUser?.id;
    if (userId == null || userId.isEmpty) return null;

    final row =
        await _client.from('users').select('id').eq('id', userId).maybeSingle();

    return row == null ? null : userId;
  }

  Future<void> _insertAuditLog({
    required String entityType,
    required String? entityId,
    required String action,
    Map<String, dynamic>? payload,
  }) async {
    final createdBy = await _auditCreatedByUserIdOrNull();
    await _client.from('audit_logs').insert({
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'payload': payload,
      'created_by': createdBy,
    });
  }

  Future<void> _decrementShopStocks(String shopId, List<CartItem> items) async {
    for (final item in items) {
      try {
        final pid = _asUuidOrNull(item.productId) ?? _asUuidOrNull(item.id);
        if (pid == null) continue;

        final row = await _client
            .from('shop_products')
            .select('stock')
            .eq('shop_id', shopId)
            .eq('product_id', pid)
            .maybeSingle();

        if (row == null) continue;

        final cur = (row['stock'] as num?)?.toInt() ?? 0;
        final next = (cur - item.quantity) < 0 ? 0 : (cur - item.quantity);

        await _client
            .from('shop_products')
            .update(
                {'stock': next, 'updated_at': DateTime.now().toIso8601String()})
            .eq('shop_id', shopId)
            .eq('product_id', pid);
      } catch (_) {}
    }
  }

  Future<void> _incrementShopStocks(String shopId, List<CartItem> items) async {
    for (final item in items) {
      try {
        final pid = _asUuidOrNull(item.productId) ?? _asUuidOrNull(item.id);
        if (pid == null) continue;

        final row = await _client
            .from('shop_products')
            .select('stock')
            .eq('shop_id', shopId)
            .eq('product_id', pid)
            .maybeSingle();

        final cur = (row?['stock'] as num?)?.toInt() ?? 0;
        final next = cur + item.quantity;

        if (row == null) {
          await _client.from('shop_products').upsert(
            {
              'shop_id': shopId,
              'product_id': pid,
              'stock': next,
              'updated_at': DateTime.now().toIso8601String(),
            },
            onConflict: 'shop_id,product_id',
          );
        } else {
          await _client
              .from('shop_products')
              .update({
                'stock': next,
                'updated_at': DateTime.now().toIso8601String()
              })
              .eq('shop_id', shopId)
              .eq('product_id', pid);
        }
      } catch (_) {}
    }
  }

  /// Call the server-side `create_order_atomic` RPC. This will attempt to
  /// validate and decrement stock for all items atomically, and insert an
  /// `orders` row. If the RPC is not available or the call fails, this method
  /// will throw -- callers should handle fallback behavior.
  Future<Map<String, dynamic>> createOrderAtomic({
    required String shopId,
    required List<CartItem> items,
    String? customerMobile,
    String? notes,
    required String paymentMethod,
    String status = 'paid',
  }) async {
    if (items.isEmpty) throw Exception('Cannot create an order with no items.');

    final createdBy = await _auditCreatedByUserIdOrNull();

    String? _mapPaymentMethod(String pm) {
      final lower = pm.trim().toLowerCase();
      if (lower.isEmpty) return null;
      if (lower.contains('cash')) return 'Cash';
      if (lower.contains('card') || lower.contains('swipe')) return 'Card';
      if (lower.contains('upi') || lower.contains('qr')) return 'UPI';
      if (lower.contains('wallet')) return 'Wallet';
      return pm[0].toUpperCase() + pm.substring(1);
    }

    final normalizedPaymentMethod = _mapPaymentMethod(paymentMethod);

    final serializedItems = items
        .map((item) => {
              'id': item.id,
              'name': item.name,
              'price': item.price,
              'quantity': item.quantity,
            })
        .toList();

    // Call RPC. p_items is JSONB; pass as JSON-encoded string.
    final params = {
      'p_shop_id': shopId,
      'p_items': jsonEncode(serializedItems),
      'p_customer_mobile': customerMobile,
      'p_notes': notes,
      'p_payment_method': normalizedPaymentMethod,
      'p_status': status,
      'p_created_by': createdBy,
    };

    final rpcRes = await _client
        .rpc('create_order_atomic', params: params)
        .select()
        .maybeSingle();

    if (rpcRes == null) {
      throw Exception('create_order_atomic returned no result');
    }

    final orderId = rpcRes['order_id']?.toString();
    if (orderId == null || orderId.isEmpty) {
      throw Exception('create_order_atomic did not return order id');
    }

    final order = await fetchOrderById(orderId);
    if (order == null) throw Exception('Failed to fetch created order');

    await _insertAuditLog(
        entityType: 'order',
        entityId: orderId,
        action: 'create',
        payload: {
          'rpc': 'create_order_atomic',
          'items': serializedItems,
        });

    return order;
  }

  // ------------------ Shift Management ------------------
  Future<List<ShiftModel>> fetchShifts(String shopId) async {
    try {
      final rows = await _client
          .from('shifts')
          .select('*')
          .eq('shop_id', shopId)
          .order('display_order', ascending: true);

      final list = List<Map<String, dynamic>>.from(rows as List);
      return list.map((m) => ShiftModel.fromMap(m)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<ShiftModel> createShift(ShiftModel shift) async {
    try {
      final row = await _client
          .from('shifts')
          .insert(shift.toMap())
          .select('*')
          .single();
      return ShiftModel.fromMap(row);
    } catch (e) {
      throw Exception(
          'Failed to create shift. Please ensure you have copied and pasted the '
          'SQL script from supabase_migration.sql (lines 288-344) into your Supabase SQL Editor.');
    }
  }

  Future<ShiftModel> updateShift(ShiftModel shift) async {
    try {
      final row = await _client
          .from('shifts')
          .update(shift.toMap())
          .eq('id', shift.id)
          .select('*')
          .single();
      return ShiftModel.fromMap(row);
    } catch (e) {
      throw Exception(
          'Failed to update shift. Please ensure you have copied and pasted the '
          'SQL script from supabase_migration.sql (lines 288-344) into your Supabase SQL Editor.');
    }
  }

  Future<void> deleteShift(String shiftId) async {
    try {
      await _client.from('shifts').delete().eq('id', shiftId);
    } catch (e) {
      throw Exception(
          'Failed to delete shift. Please ensure you have copied and pasted the '
          'SQL script from supabase_migration.sql (lines 288-344) into your Supabase SQL Editor.');
    }
  }

  // ------------------ Item Shift Associations ------------------
  Future<List<String>> fetchItemShifts(String itemId) async {
    try {
      final rows = await _client
          .from('item_shifts')
          .select('shift_id')
          .eq('item_id', itemId);
      final list = List<Map<String, dynamic>>.from(rows as List);
      return list
          .map((m) => m['shift_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveItemShifts(String itemId, List<String> shiftIds) async {
    try {
      // 1. Delete existing associations
      await _client.from('item_shifts').delete().eq('item_id', itemId);
      // 2. Insert new ones
      if (shiftIds.isNotEmpty) {
        final inserts = shiftIds
            .map((sid) => {
                  'item_id': itemId,
                  'shift_id': sid,
                })
            .toList();
        await _client.from('item_shifts').insert(inserts);
      }
    } catch (e) {
      // Fail silently or log error for local fallback testing
      print('Item shifts table does not exist or save failed: $e');
    }
  }

  // ------------------ Image Uploads ------------------
  Future<String?> uploadProductImage(String shopId, File file) async {
    try {
      final fileName =
          '$shopId/${DateTime.now().millisecondsSinceEpoch}_${file.path.split("/").last}';

      // Attempt upload to public storage bucket 'product-images'
      await _client.storage.from('product-images').upload(fileName, file);

      final String publicUrl =
          _client.storage.from('product-images').getPublicUrl(fileName);
      return publicUrl;
    } catch (e) {
      // Return null or handle error if bucket setup or permission fails
      print('Error uploading image to storage: $e');
      return null;
    }
  }

  Future<void> createCategory({required String shopId, required String categoryName}) async {
    if (categoryName.trim().isEmpty) return;
    try {
      final existing = await _client
          .from('categories')
          .select('id')
          .eq('shop_id', shopId)
          .ilike('name', categoryName.trim())
          .maybeSingle();

      if (existing == null) {
        await _client.from('categories').insert({
          'shop_id': shopId,
          'name': categoryName.trim(),
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      debugPrint('Category auto-create note: $e');
    }
  }

  Future<void> saveImportLog(ImportLog log) async {
    try {
      await _client.from('import_logs').insert(log.toJson());
    } catch (e) {
      debugPrint('Import log save note: $e');
    }
  }
}
