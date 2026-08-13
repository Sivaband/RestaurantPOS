import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';

import 'package:pos_bill/features/billing/presentation/screens/billing_home.dart';
import 'package:pos_bill/features/billing/presentation/screens/import_product_dailog.dart';
import 'package:pos_bill/features/billing/presentation/screens/parked_bills_sheet.dart';
import 'package:pos_bill/features/checkout/views/checkout_screen.dart';
import 'package:pos_bill/features/demo_user_page/view/demo_user_screen.dart';
import 'package:pos_bill/features/employee_page/view/employee_screen.dart';
import 'package:pos_bill/features/setup_complete_page/view/setup_complete_screen.dart';
import 'package:pos_bill/features/employee/views/employee_list_screen.dart';
import 'package:pos_bill/features/shop_count_page/view/shop_count_screen.dart';
import 'package:pos_bill/features/shop_setup_page/view/shop_setup_screen.dart';
import 'package:pos_bill/features/sign_in_page/view/forgot_password_screen.dart';
import 'package:pos_bill/features/sign_in_page/view/reset_password_screen.dart';
import '../features/sign_in_page/view/sign_in_screen.dart';
import '../features/owner_details/view/owner_details_screen.dart';
import '../features/welcome_page/view/welcome_screen.dart';
import 'package:pos_bill/features/items/screens/add_item_screen.dart';
import 'package:pos_bill/features/setting/view/shift_management_screen.dart';

bool _isPublicRoute(String location) {
  const publicRoutes = {
    '/welcome',
    '/signin',
    '/forgot-password',
    '/reset-password',
    '/owner-details',
    '/shop-count',
    '/shop-setup',
    '/employee-setup',
    '/setup-complete',
  };
  return publicRoutes.contains(location);
}

final goRouter = GoRouter(
  initialLocation: '/welcome',
  redirect: (context, state) {
    final location = state.matchedLocation;
    final fullUri = state.uri.toString();
    final isAuthError = fullUri.contains('error_code=') ||
        fullUri.contains('error=access_denied') ||
        state.uri.queryParameters.containsKey('error') ||
        state.uri.queryParameters.containsKey('error_code');

    if (isAuthError && location != '/forgot-password') {
      return '/forgot-password?expired=true';
    }

    final hasEmployeeSession = EmployeeSession.isActive;
    final hasOwnerSession = Supabase.instance.client.auth.currentSession != null && !hasEmployeeSession;
    final hasSession = hasOwnerSession || hasEmployeeSession;

    const employeeAllowedRoutes = {
      '/billing-home',
      '/products-add',
      '/products-import',
      '/check-out',
      '/print-pdf',
      '/parked-bills',
    };

    if (!hasSession && !_isPublicRoute(location)) {
      return '/welcome';
    }

    if (hasEmployeeSession && !employeeAllowedRoutes.contains(location)) {
      return '/billing-home';
    }

    if (hasOwnerSession && (location == '/welcome' || location == '/signin')) {
      final selectedShopId = ShopSession.selectedShopId;
      if (selectedShopId != null && selectedShopId.isNotEmpty) {
        return '/billing-home';
      }
      return '/shops';
    }

    return null;
  },
  routes: [
    GoRoute(
      path: '/signin',
      name: 'signin',
      builder: (context, state) => const SignInScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      name: 'forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/reset-password',
      name: 'reset-password',
      builder: (context, state) => const ResetPasswordScreen(),
    ),
    GoRoute(
      path: '/welcome',
      name: 'welcome',
      builder: (context, state) => const WelcomeScreen(),
    ),
    GoRoute(
      path: '/owner-details',
      builder: (context, state) => const OwnerDetailsScreen(), 
    ),
   GoRoute(
      path: '/shop-count', 
      name: 'shop-count',
      builder: (context, state) => const ShopCountScreen(),
    ),
    GoRoute(
    path: '/shop-setup',
    name: 'shop-setup',
     builder: (context, state) => const ShopSetupScreen(), // Ensure this screen exists
    ),
    GoRoute(
      path: '/employee-setup',
      name:'employee-setup',
      builder:(context,state)=>const EmployeeScreen()),
    GoRoute(
      path: '/setup-complete',
      name: 'setup-complete',
      builder: (context, state) => const SetupCompleteScreen(),
    ),
    GoRoute(
      path: '/shops',
      name: 'shops',
      builder: (context, state) => const DemoUserScreen(),
    ),
    GoRoute(
      path: '/employee-list-screen',
      name: 'employee-list-screen',
      builder: (context, state) {
        final shopName = state.extra is String ? (state.extra as String) : null;
        return EmployeeListScreen(shopName: shopName);
      },
    ),
    GoRoute(
      path: '/billing-home',
      builder: (context, state) {
        final extra = state.extra;
        String? shopId = ShopSession.selectedShopId;
        String? shopName = ShopSession.selectedShopName;
        bool isEmployeeMode = EmployeeSession.isActive;
        if (extra is Map<String, dynamic>) {
          shopId = extra['shopId']?.toString();
          shopName = extra['shopName']?.toString();
          isEmployeeMode = extra['isEmployeeMode'] == true || isEmployeeMode;
        }
        return HomeBilling(
          selectedShopId: shopId,
          selectedShopName: shopName,
          isEmployeeMode: isEmployeeMode,
        );
      },
    ),
    GoRoute(
      path: '/products-import',
      name: 'import-products',
      builder: (context, state) => const ImportProductsDialog(),
    ),
    GoRoute(
      path: '/products-add',
      name: 'products-add',
      builder: (context, state) => const AddItemScreen(),
    ),
    GoRoute(
      path: '/shifts',
      name: 'shifts',
      builder: (context, state) => const ShiftManagementScreen(),
    ),
    GoRoute(
      path: '/parked-bills',
      name: 'parked-bills',
      builder: (context, state) => const ParkedBillsSheet(),
    ),
    GoRoute(
      path: '/check-out',
      name: 'checkout',
      builder: (context, state) => const CheckoutScreen(),
    ),
    GoRoute(
      path: '/employee-management',
      name: 'employee-management',
      builder: (context, state) => const EmployeeListScreen(),
    ),
    // GoRoute(
    //     path: '/print-pdf',
    //     name: 'printpdf',
    //     builder: (context, state) => const PrintPreviewScreen()),
  ],
  errorBuilder: (context, state) => Scaffold(
    body: Center(
      child: Text('Page not found}'),
    ),
  ),
);
