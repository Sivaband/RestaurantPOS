import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/connectivity_helper.dart';

class NetworkMonitorService extends StateNotifier<bool> {
  Timer? _timer;

  NetworkMonitorService() : super(true) {
    _startMonitoring();
  }

  void _startMonitoring() {
    // Initial check
    checkConnection();
    
    // Periodic check every 10 seconds
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => checkConnection());
  }

  Future<void> checkConnection() async {
    if (kIsWeb) {
      final isConnected = isWebOnline();
      if (state != isConnected) {
        state = isConnected;
      }
      return;
    }

    try {
      final result = await InternetAddress.lookup('google.com').timeout(const Duration(seconds: 5));
      final isConnected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      if (state != isConnected) {
        state = isConnected;
      }
    } catch (_) {
      if (state != false) {
        state = false;
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final networkMonitorProvider = StateNotifierProvider<NetworkMonitorService, bool>((ref) {
  return NetworkMonitorService();
});
