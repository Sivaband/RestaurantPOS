import 'package:flutter/material.dart';
import '../model/feature_model.dart';
import '../strings/welcome_strings.dart';
import '../../../core/design_tokens/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
final welcomeViewModelProvider = ChangeNotifierProvider.autoDispose<WelcomeViewModel>((ref) {
  return WelcomeViewModel();
});
class WelcomeViewModel with ChangeNotifier {
  // 1. Updated features list using svgPath and AppColors gradients
  final List<FeatureModel> _features = [
    FeatureModel(
      svgPath: 'assets/icons/storeIcon.svg',
      title: WelcomeStrings.multiStoreTitle,
      description: WelcomeStrings.multiStoreDesc,
      gradient: AppColors.multiStoreGradient, // Purple
    ),
    FeatureModel(
      svgPath: 'assets/icons/bolt.svg',
      title: WelcomeStrings.lightningFastTitle,
      description: WelcomeStrings.lightningFastDesc,
      gradient: AppColors.billingGradient, // Orange
    ),
    FeatureModel(
      svgPath: 'assets/icons/trending.svg',
      title: WelcomeStrings.realTimeAnalyticsTitle,
      description: WelcomeStrings.realTimeAnalyticsDesc,
      gradient: AppColors.analyticsGradient, // Green
    ),
    FeatureModel(
      svgPath: 'assets/icons/people.svg',
      title: WelcomeStrings.teamManagementTitle,
      description: WelcomeStrings.teamManagementDesc,
      gradient: AppColors.teamGradient, // Blue
    ),
  ];

  // Getter to expose the features to the WelcomeScreen
  List<FeatureModel> get features => _features;

  // 2. Navigation logic
  // void onGetStartedPressed(BuildContext context) {
  //   debugPrint("Get Started Pressed - Navigating to Setup...");
  //   // Replace 'const Placeholder()' with your actual target screen when ready
  //   Navigator.push(
  //     context, 
  //     MaterialPageRoute(builder: (context) => const Placeholder()),
  //   );
  // }
}