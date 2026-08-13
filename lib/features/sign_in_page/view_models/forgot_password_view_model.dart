import 'dart:async';
import 'package:flutter/material.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';

class ForgotPasswordViewModel extends ChangeNotifier {
  final SupabaseRepository _repository = SupabaseRepository();

  bool _isLoading = false;
  bool _isEmailSent = false;
  int _cooldownSeconds = 0;
  String _sentEmail = '';
  String? _errorMessage;
  Timer? _timer;

  bool get isLoading => _isLoading;
  bool get isEmailSent => _isEmailSent;
  int get cooldownSeconds => _cooldownSeconds;
  bool get isInCooldown => _cooldownSeconds > 0;
  String get sentEmail => _sentEmail;
  String? get errorMessage => _errorMessage;

  static bool isValidEmail(String email) {
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return emailRegex.hasMatch(email.trim());
  }

  Future<bool> sendResetLink(String email) async {
    final cleanEmail = email.trim();
    if (!isValidEmail(cleanEmail)) {
      _errorMessage = 'Please enter a valid email address.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.sendPasswordResetEmail(cleanEmail);
      _sentEmail = cleanEmail;
      _isEmailSent = true;
      startCooldown();
      return true;
    } catch (e) {
      _errorMessage = 'Unable to connect. Please check your internet connection.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void startCooldown() {
    _timer?.cancel();
    _cooldownSeconds = 30;
    notifyListeners();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldownSeconds > 1) {
        _cooldownSeconds--;
        notifyListeners();
      } else {
        _cooldownSeconds = 0;
        timer.cancel();
        notifyListeners();
      }
    });
  }

  void resetToInputStage() {
    _isEmailSent = false;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
