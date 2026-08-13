import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart'; 
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/exceptions/exception_mapper.dart';
import 'package:pos_bill/core/handlers/exception_handler.dart';
import 'package:pos_bill/core/logging/exception_logger.dart';
import 'package:pos_bill/core/models/exception_context.dart';
import 'package:pos_bill/core/widgets/app_dialog.dart';
import 'package:pos_bill/core/widgets/app_snackbar.dart';

class SignInViewModel extends ChangeNotifier {
  final SupabaseRepository _repository = SupabaseRepository();
  final mobileController = TextEditingController();
  final passwordController = TextEditingController();
  bool isPasswordVisible = false;
  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  bool _hasMobileError = false;
  bool get hasMobileError => _hasMobileError;

  // ✅ 1. Add Password Error State
  bool _hasPasswordError = false;
  bool get hasPasswordError => _hasPasswordError;

  SignInViewModel() {
    mobileController.addListener(() {
      if (_hasMobileError) {
        _hasMobileError = false;
        notifyListeners();
      }
    });

    // ✅ 2. Clear password error instantly when they start typing
    passwordController.addListener(() {
      if (_hasPasswordError) {
        _hasPasswordError = false;
        notifyListeners();
      }
    });
  }

  void togglePasswordVisibility() {
    isPasswordVisible = !isPasswordVisible;
    notifyListeners();
  }

  String _normalizeMobile(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  Future<void> onSignInPressed(BuildContext context) async {
    bool hasError = false;
    final identifier = mobileController.text.trim();
    final isEmail = identifier.contains('@');
    final normalizedIdentifier = isEmail ? identifier.toLowerCase() : _normalizeMobile(identifier);

    // Validate email/mobile identifier
    if (identifier.isEmpty) {
      _hasMobileError = true;
      hasError = true;
    } else if (isEmail) {
      final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
      if (!emailRegex.hasMatch(normalizedIdentifier)) {
        _hasMobileError = true;
        hasError = true;
      }
    } else {
      final mobileRegex = RegExp(r'^\d{10}$');
      if (!mobileRegex.hasMatch(normalizedIdentifier)) {
        _hasMobileError = true;
        hasError = true;
      }
    }

    // ✅ 4. Validate Password (Checking if it's empty)
    if (passwordController.text.trim().isEmpty) {
      _hasPasswordError = true;
      hasError = true;
    }

    // Stop and show red borders if there is ANY error
    if (hasError) {
      notifyListeners(); 
      return; 
    }

    // If valid, clear errors and navigate
    _hasMobileError = false;
    _hasPasswordError = false;
    notifyListeners();
    
    _isSubmitting = true;
    notifyListeners();

    try {
      if (!isEmail) {
        final linkedEmail = await _repository.findUserEmailByMobile(
          mobile: normalizedIdentifier,
        );

        // If mobile belongs to owner account, always authenticate via linked email.
        if (linkedEmail != null) {
          await _repository.signInWithEmail(
            email: linkedEmail,
            password: passwordController.text.trim(),
          );

          EmployeeSession.clear();
          if (context.mounted) {
            if (ShopSession.selectedShopId != null &&
                ShopSession.selectedShopId!.isNotEmpty) {
              context.go('/billing-home', extra: {
                'shopId': ShopSession.selectedShopId,
                'shopName': ShopSession.selectedShopName,
              });
            } else {
              context.go('/shops');
            }
          }
          return;
        }
      }

      final isEmployeeIdentifier =
          await _repository.isEmployeeIdentifier(normalizedIdentifier);

      if (isEmployeeIdentifier) {
        final employee = await _repository.signInEmployeeWithIdentifier(
          identifier: normalizedIdentifier,
          password: passwordController.text.trim(),
        );

        final shopId = employee['shop_id']?.toString();
        final shopName = employee['shop_name']?.toString();
        if (shopId == null || shopName == null || shopId.isEmpty || shopName.isEmpty) {
          throw EmployeeException(
            message: 'No shop has been assigned to your account.',
            errorCode: ErrorCodes.noAssignedShop,
            context: const ExceptionContext(screen: 'signIn', feature: 'auth'),
          );
        }

        final rawIsActive = employee['is_active'];
        final rawStatus = employee['status']?.toString().toLowerCase();
        final bool isActive = rawIsActive is bool
            ? rawIsActive
            : (rawStatus != null ? rawStatus == 'active' : true);

        if (!isActive) {
          throw EmployeeException(
            message: 'Your account has been deactivated.',
            errorCode: ErrorCodes.employeeInactive,
            context: const ExceptionContext(screen: 'signIn', feature: 'auth'),
          );
        }

        Map<String, bool>? permissionsMap;
        if (employee['permissions'] != null && employee['permissions'] is Map) {
          permissionsMap = Map<String, bool>.from(employee['permissions'] as Map);
        }

        EmployeeSession.start(
          employeeIdValue: employee['employee_id']?.toString() ?? '',
          shopIdValue: shopId,
          shopNameValue: shopName,
          employeeNameValue: employee['employee_name']?.toString(),
          employeeRoleValue: employee['employee_role']?.toString(),
          permissionsValue: permissionsMap,
        );

        ShopSession.setShop(id: shopId, name: shopName);

        if (context.mounted) {
          context.go('/billing-home', extra: {
            'shopId': shopId,
            'shopName': shopName,
            'isEmployeeMode': true,
          });
        }
        return;
      }

      // Remaining identifiers are treated as owner/admin users.
      if (isEmail) {
        await _repository.signInWithEmail(
          email: normalizedIdentifier,
          password: passwordController.text.trim(),
        );
      } else {
        throw AuthenticationException(
          message: 'No account found for this mobile number.',
          errorCode: ErrorCodes.authInvalid,
          context: const ExceptionContext(screen: 'signIn', feature: 'auth'),
        );
      }

      EmployeeSession.clear();
      if (context.mounted) {
        if (ShopSession.selectedShopId != null && ShopSession.selectedShopId!.isNotEmpty) {
          context.go('/billing-home', extra: {
            'shopId': ShopSession.selectedShopId,
            'shopName': ShopSession.selectedShopName,
          });
        } else {
          context.go('/shops');
        }
      }
    } catch (e, stack) {
      final appEx = ExceptionMapper.map(
        e,
        const ExceptionContext(screen: 'signIn', feature: 'auth', api: 'signIn'),
      );
      ExceptionLogger.log(appEx, stack);

      if (context.mounted) {
        final response = ExceptionHandler.handle(appEx);
        if (response.showDialog) {
          AppDialog.show(
            context,
            title: response.title,
            message: response.message,
            confirmLabel: response.action,
          );
        } else {
          AppSnackBar.error(
            context,
            response.message,
            title: response.title,
          );
        }
      }
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    mobileController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}