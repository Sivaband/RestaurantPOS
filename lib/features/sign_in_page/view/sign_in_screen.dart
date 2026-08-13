import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_svg/svg.dart';

// Make sure these import paths match your project!
import '../view_model/sign_in_view_model.dart';
import '../strings/sign_in_strings.dart';
import '../../../core/design_tokens/app_colors.dart';

final signInViewModelProvider = ChangeNotifierProvider.autoDispose<SignInViewModel>((ref) {
  return SignInViewModel();
});

class SignInScreen extends ConsumerWidget {
  const SignInScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(signInViewModelProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0D0E1A),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppColors.mainBackgroundGradient,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Column(
              children: [
                const SizedBox(height: 10),

                // 1. Logo & App Name Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 1000),
                      curve: Curves.elasticOut,
                      builder: (context, value, child) => Transform.scale(
                        scale: value,
                        child: child,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF9D65FF).withOpacity(0.4),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: SvgPicture.asset(
                          'assets/icons/storeIcon.svg',
                          width: 28,
                          height: 28,
                          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) => Transform.translate(
                        offset: Offset(0, 20 * (1 - value)),
                        child: Opacity(opacity: value, child: child),
                      ),
                      child: RichText(
                        text: const TextSpan(
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: -0.5),
                          children: [
                            TextSpan(text: SignInStrings.appName, style: TextStyle(color: Colors.white)),
                            TextSpan(text: SignInStrings.appNameHighlight, style: TextStyle(color: Color(0xFF8B5CF6))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Form and Footer Animation Wrapper
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 1000),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Transform.translate(
                    offset: Offset(0, 40 * (1 - value)),
                    child: Opacity(opacity: value, child: child),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        SignInStrings.appSubtitle,
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                      ),
                      const SizedBox(height: 40),

                      // 2. Main Form Card
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.glassWhite,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              SignInStrings.welcomeTitle,
                              style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              SignInStrings.welcomeSubtitle,
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                            ),
                            const SizedBox(height: 32),

                            // --- EMAIL OR MOBILE FIELD ---
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'EMAIL OR MOBILE NUMBER',
                                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF26283D),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: viewModel.hasMobileError ? Colors.redAccent : Colors.white.withOpacity(0.05),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: TextField(
                                    controller: viewModel.mobileController,
                                    keyboardType: TextInputType.emailAddress,
                                    style: const TextStyle(color: Colors.white),
                                    decoration: InputDecoration(
                                      hintText: 'Enter email or 10-digit mobile',
                                      hintStyle: const TextStyle(color: Color(0xFF475569), fontSize: 14),
                                      prefixIcon: const Icon(Icons.alternate_email, color: Color(0xFF64748B), size: 20),
                                      border: InputBorder.none,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 18),
                                    ),
                                  ),
                                ),
                                if (viewModel.hasMobileError)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 8.0, left: 4.0),
                                    child: Text("Enter a valid email or 10-digit mobile number", style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                                  )
                              ],
                            ),
                            
                            const SizedBox(height: 20),

                            // --- PASSWORD FIELD ---
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      SignInStrings.passwordLabel,
                                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                                    ),
                                    const SizedBox(height: 10),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF26283D),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: viewModel.hasPasswordError ? Colors.redAccent : Colors.white.withOpacity(0.05),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: TextField(
                                        controller: viewModel.passwordController,
                                        obscureText: !viewModel.isPasswordVisible,
                                        style: const TextStyle(color: Colors.white),
                                        decoration: InputDecoration(
                                          hintText: SignInStrings.passwordHint,
                                          hintStyle: const TextStyle(color: Color(0xFF475569), fontSize: 14),
                                          prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF64748B), size: 20),
                                          suffixIcon: IconButton(
                                            icon: Icon(
                                              viewModel.isPasswordVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                              color: const Color(0xFF64748B),
                                              size: 20,
                                            ),
                                            onPressed: viewModel.togglePasswordVisibility,
                                          ),
                                          border: InputBorder.none,
                                          contentPadding: const EdgeInsets.symmetric(vertical: 18),
                                        ),
                                      ),
                                    ),
                                    if (viewModel.hasPasswordError)
                                      const Padding(
                                        padding: EdgeInsets.only(top: 8.0, left: 4.0),
                                        child: Text("Please enter a valid password", style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                                      )
                                  ],
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: () {
                                    context.push('/forgot-password');
                                  },
                                  child: const Text(
                                    SignInStrings.forgotPassword,
                                    style: TextStyle(color: Color(0xFF8B5CF6), fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 32),

                            // --- SIGN IN BUTTON ---
                            Container(
                              width: double.infinity,
                              height: 56,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF8B5CF6).withOpacity(0.3),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: viewModel.isSubmitting
                                    ? null
                                    : () => viewModel.onSignInPressed(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      viewModel.isSubmitting ? "Signing In..." : "Sign In",
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                    const SizedBox(width: 8),
                                    viewModel.isSubmitting
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      // 3. Footer Badges
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shield_outlined, color: Color(0xFF8B5CF6), size: 16),
                          SizedBox(width: 8),
                          Text(SignInStrings.securityBadge, style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
                          SizedBox(width: 16),
                          Icon(Icons.bolt_outlined, color: Color(0xFF8B5CF6), size: 16),
                          SizedBox(width: 8),
                          Text(SignInStrings.accessBadge, style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12)),
                        ],
                      ),

                      const SizedBox(height: 40),

                      // 4. Create Account Link
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(SignInStrings.newToApp, style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14)),
                          GestureDetector(
                            onTap: () {
                              context.push('/owner-details');
                            },
                            child: const Text(
                              " Create Account >",
                              style: TextStyle(color: Color(0xFF6366F1), fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),
                      
                      // 5. Shops Link
                      GestureDetector(
                        onTap: () {context.push('/shops');},
                        child: const Text(
                          SignInStrings.demoUser,
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                            decoration: TextDecoration.underline,
                            decorationColor: Color(0xFF64748B),
                          ),
                        ),
                      ),

                      const SizedBox(height: 40),
                      const Text(SignInStrings.version, style: TextStyle(color: Color(0xFF475569), fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}