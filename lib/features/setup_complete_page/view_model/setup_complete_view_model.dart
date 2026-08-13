import 'package:flutter/material.dart';

class SetupCompleteViewModel extends ChangeNotifier {
  void onStartUsingPressed(BuildContext context) {
    // Navigate to the main dashboard and remove all previous onboarding screens
    print("Navigating to Dashboard...");
    // Navigator.pushAndRemoveUntil(context, MaterialPageRoute(...), (route) => false);
  }
}