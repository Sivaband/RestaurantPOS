import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final ownerDetailsViewModelProvider = ChangeNotifierProvider.autoDispose<OwnerDetailsViewModel>((ref) {
  return OwnerDetailsViewModel();
});

class OwnerDetailsViewModel extends ChangeNotifier {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController mobileController = TextEditingController();
  final TextEditingController addressController = TextEditingController();

  @override
  void dispose() {
    nameController.dispose();
    mobileController.dispose();
    addressController.dispose();
    super.dispose();
  }

  // void onContinuePressed(BuildContext context) {
  //   // 1. Save data to the model
  //   _model.fullName = nameController.text;
  //   _model.mobileNumber = mobileController.text;
  //   _model.shopAddress = addressController.text;

  //   debugPrint("User Data Saved: ${_model.fullName}");

  //   // 2. Add your logic to navigate to Step 2 (ShopCountScreen)
  //   // We navigate here so the ViewModel controls the flow
  // }
}