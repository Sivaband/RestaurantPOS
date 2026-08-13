import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pos_bill/core/services/employee_session.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'core/app_router.dart'; // Import your router file
import 'package:pos_bill/core/printer/printer_manager.dart';

import 'package:pos_bill/core/exceptions/global_exception_handler.dart';
import 'package:pos_bill/core/exceptions/app_exception.dart';
import 'package:pos_bill/core/exceptions/error_codes.dart';
import 'package:pos_bill/core/exceptions/error_severity.dart';
import 'package:pos_bill/core/widgets/offline_banner.dart';

StreamSubscription<AuthState>? _authSubscription;

void main() {
  GlobalExceptionHandler.runSafe(() async {
    WidgetsFlutterBinding.ensureInitialized();

    await dotenv.load(fileName: '.env');
    final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
    final supabaseAnonKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw BusinessConfigurationException(
        message: 'Supabase keys missing in .env',
        errorCode: ErrorCodes.businessConfigurationMissing,
        severity: ErrorSeverity.critical,
      );
    }

    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );

    _authSubscription ??=
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        goRouter.go('/reset-password');
      }
    });

    await ShopSession.restore();
    await EmployeeSession.restore();
    if (EmployeeSession.isActive) {
      ShopSession.setShop(id: EmployeeSession.shopId, name: EmployeeSession.shopName);
    }

    // Non-blocking printer manager initialization
    PrinterManager.instance.initialize();

    runApp(
      const ProviderScope(
        child: MyApp(),
      ),
    );
  });
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // We use .router constructor to enable GoRouter
    return MaterialApp.router(
      title: 'Anarav POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primarySwatch: Colors.purple,
        scaffoldBackgroundColor: const Color(0xFFF8F9FB),
        textTheme: const TextTheme(
          titleMedium: TextStyle(color: Color(0xFF1E293B)),
          bodyLarge: TextStyle(color: Color(0xFF1E293B)),
          bodyMedium: TextStyle(color: Color(0xFF1E293B)),
        ),
      ),
      // Connect the router configuration here
      routerConfig: goRouter,
      builder: (context, child) => OfflineBanner(child: child ?? const SizedBox()),
    );
  }
}