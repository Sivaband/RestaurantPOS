import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_tokens/app_colors.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';

class OwnerDetailsScreen extends ConsumerStatefulWidget {
  const OwnerDetailsScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<OwnerDetailsScreen> createState() => _OwnerDetailsScreenState();
}

class _OwnerDetailsScreenState extends ConsumerState<OwnerDetailsScreen> {
  final SupabaseRepository _repository = SupabaseRepository();
  final fullNameController = TextEditingController();
  final mobileController = TextEditingController();
  final passwordController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();
  // Add these to your state variables
  String? _mobileErrorMessage;
  String? _emailErrorMessage;

  bool _hasNameError = false;
  bool _hasMobileError = false;
  bool _hasPasswordError = false;
  bool _hasEmailError = false;
  bool _hasAddressError = false;
  bool _isPasswordVisible = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    fullNameController.addListener(() {
      if (_hasNameError) setState(() => _hasNameError = false);
    });
    mobileController.addListener(() {
      if (_hasMobileError) setState(() => _hasMobileError = false);
    });
    passwordController.addListener(() {
      if (_hasPasswordError) setState(() => _hasPasswordError = false);
    });
    emailController.addListener(() {
      if (_hasEmailError) setState(() => _hasEmailError = false);
    });
    addressController.addListener(() {
      if (_hasAddressError) setState(() => _hasAddressError = false);
    });
  }

  @override
  void dispose() {
    fullNameController.dispose();
    mobileController.dispose();
    passwordController.dispose();
    emailController.dispose();
    addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const Duration animDuration = Duration(milliseconds: 1800);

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
            physics: const BouncingScrollPhysics(),
            padding:
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Column(
              children: [
                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.0,
                  offset: const Offset(0, -60.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SvgPicture.asset(
                          'assets/icons/storeIcon.svg',
                          width: 28,
                          height: 28,
                          colorFilter: const ColorFilter.mode(
                              Colors.white, BlendMode.srcIn),
                        ),
                      ),
                      const SizedBox(width: 16),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                              fontSize: 28, fontWeight: FontWeight.bold),
                          children: [
                            TextSpan(
                                text: "Anarav ",
                                style: TextStyle(color: Colors.white)),
                            TextSpan(
                                text: "POS",
                                style: TextStyle(color: Color(0xFF8B5CF6))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Step Progress
                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.1,
                  offset: const Offset(0, -20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                        4,
                        (index) => Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height: 6,
                              width: index == 0 ? 24 : 16,
                              decoration: BoxDecoration(
                                color: index == 0
                                    ? const Color(0xFF8B5CF6)
                                    : const Color(0xFF475569).withOpacity(0.5),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            )),
                  ),
                ),
                const SizedBox(height: 32),

                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.2,
                  offset: const Offset(-80.0, 0),
                  child: const Column(
                    children: [
                      Text(
                        "Tell us about yourself",
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 8),
                      Text(
                        "We'll use this to personalize your experience",
                        style:
                            TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withOpacity(0.05)),
                  ),
                  child: Column(
                    children: [
                      _buildSlideAnimation(
                        duration: animDuration,
                        delay: 0.3,
                        offset: const Offset(-100, 0),
                        child: _buildInputField(
                          label: "FULL NAME",
                          hint: "Ravi Kumar",
                          icon: Icons.person_outline,
                          controller: fullNameController,
                          hasError: _hasNameError,
                          errorMessage: "Full Name is required",
                        ),
                      ),
                      const SizedBox(height: 20),

                      // ✅ MOBILE NUMBER WITH +91
                      _buildSlideAnimation(
                        duration: animDuration,
                        delay: 0.45,
                        offset: const Offset(-100, 0),
                        child: _buildInputField(
                          label: "MOBILE NUMBER",
                          hint: "98765 43210",
                          icon: Icons.phone_outlined,
                          controller: mobileController,
                          keyboardType: TextInputType.phone,
                          hasError: _hasMobileError,
                          // Logic: Show backend error if it exists, else show default validation error
                          errorMessage: _mobileErrorMessage ??
                              "Enter a valid 10-digit number",
                          prefixText: "+91 ",
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // --- EMAIL FIELD ---
                      _buildSlideAnimation(
                        duration: animDuration,
                        delay: 0.52,
                        offset: const Offset(-100, 0),
                        child: _buildInputField(
                          label: "EMAIL",
                          hint: "you@example.com",
                          icon: Icons.email_outlined,
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          hasError: _hasEmailError,
                          // Logic: Show backend error if it exists, else show default validation error
                          errorMessage: _emailErrorMessage ??
                              "Enter a valid email address",
                        ),
                      ),
                      const SizedBox(height: 20),

                      // --- PASSWORD FIELD ---
                      _buildSlideAnimation(
                        duration: animDuration,
                        delay: 0.55,
                        offset: const Offset(-100, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("PASSWORD",
                                style: const TextStyle(
                                    color: Color(0xFF94A3B8),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2)),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _hasPasswordError
                                      ? Colors.redAccent
                                      : Colors.white.withOpacity(0.05),
                                  width: 1.5,
                                ),
                              ),
                              child: TextField(
                                controller: passwordController,
                                obscureText: !_isPasswordVisible,
                                style: const TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  hintText: "Enter a password",
                                  hintStyle: const TextStyle(
                                      color: Color(0xFF475569), fontSize: 14),
                                  prefixIcon: Icon(Icons.lock_outline,
                                      color: const Color(0xFF475569), size: 20),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                        _isPasswordVisible
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: const Color(0xFF475569)),
                                    onPressed: () => setState(() =>
                                        _isPasswordVisible =
                                            !_isPasswordVisible),
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                      vertical: 18, horizontal: 12),
                                ),
                              ),
                            ),
                            if (_hasPasswordError)
                              Padding(
                                padding:
                                    const EdgeInsets.only(top: 8.0, left: 4.0),
                                child: Text(
                                    "Password must be at least 6 characters",
                                    style: const TextStyle(
                                        color: Colors.redAccent, fontSize: 12)),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      _buildSlideAnimation(
                        duration: animDuration,
                        delay: 0.6,
                        offset: const Offset(-100, 0),
                        child: _buildInputField(
                          label: "SHOP ADDRESS",
                          hint: "MG Road, Nellore, AP",
                          icon: Icons.location_on_outlined,
                          controller: addressController,
                          hasError: _hasAddressError,
                          errorMessage: "Shop Address is required",
                        ),
                      ),
                      const SizedBox(height: 32),

                      _buildSlideAnimation(
                        duration: animDuration,
                        delay: 0.75,
                        offset: const Offset(0, 40),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                                child: _buildSecondaryButton(context, "Back")),
                            const SizedBox(width: 12),
                            Expanded(
                                child:
                                    _buildPrimaryButton(context, "Continue")),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  "Step 1 of 4",
                  style: TextStyle(color: Color(0xFF475569), fontSize: 12),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- WIDGET BUILDERS ---

  Widget _buildSlideAnimation({
    required Duration duration,
    required double delay,
    required Offset offset,
    required Widget child,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Interval(delay, 1.0, curve: Curves.easeOutExpo),
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset:
                Offset(offset.dx * (1.0 - value), offset.dy * (1.0 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required IconData icon,
    TextEditingController? controller,
    List<TextInputFormatter>? inputFormatters,
    TextInputType? keyboardType,
    required bool hasError,
    required String errorMessage,
    String? prefixText, // ✅ New Parameter
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  hasError ? Colors.redAccent : Colors.white.withOpacity(0.05),
              width: 1.5,
            ),
          ),
          child: TextField(
            controller: controller,
            inputFormatters: inputFormatters,
            keyboardType: keyboardType,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle:
                  const TextStyle(color: Color(0xFF475569), fontSize: 14),
              prefixIcon: Icon(icon, color: const Color(0xFF475569), size: 20),

              // ✅ Dynamic Prefix implementation
              prefix: prefixText != null
                  ? Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(prefixText,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold)),
                    )
                  : null,

              border: InputBorder.none,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 8.0, left: 4.0),
            child: Text(errorMessage,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ),
      ],
    );
  }

  Widget _buildPrimaryButton(BuildContext context, String text) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF8B5CF6).withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 4)),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isSubmitting
            ? null
            : () async {
                setState(() {
                  _hasNameError = fullNameController.text.trim().isEmpty;
                  _hasMobileError = mobileController.text.length != 10;
                  _hasEmailError = !(emailController.text.contains('@') &&
                      emailController.text.contains('.'));
                  _hasPasswordError = passwordController.text.length < 6;
                  _hasAddressError = addressController.text.trim().isEmpty;

                  // Reset specific backend error messages
                  _mobileErrorMessage = null;
                  _emailErrorMessage = null;
                });

                if (_hasNameError ||
                    _hasMobileError ||
                    _hasEmailError ||
                    _hasPasswordError ||
                    _hasAddressError) {
                  return;
                }

                setState(() => _isSubmitting = true);

                try {
                  await _repository.signUp(
                    email: emailController.text.trim(),
                    password: passwordController.text.trim(),
                    fullName: fullNameController.text.trim(),
                    mobile: mobileController.text.trim(),
                  );

                  if (!mounted) return;
                  context.push('/shop-count');
                } catch (e) {
                  if (!mounted) return;

                  setState(() {
                    // Check for our custom error codes from the repository
                    if (e.toString().contains('EMAIL_EXISTS')) {
                      _hasEmailError = true;
                      _emailErrorMessage = "This email is already registered";
                    } else if (e.toString().contains('MOBILE_EXISTS')) {
                      _hasMobileError = true;
                      _mobileErrorMessage =
                          "This mobile number is already in use";
                    } else {
                      // Fallback for unexpected errors
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(e.toString()),
                            backgroundColor: Colors.redAccent),
                      );
                    }
                  });
                } finally {
                  if (mounted) {
                    setState(() => _isSubmitting = false);
                  }
                }
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _isSubmitting ? 'Creating...' : text,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15),
            ),
            const SizedBox(width: 4),
            _isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.arrow_forward,
                    color: Colors.white, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryButton(BuildContext context, String text) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: () => context.go('/signin'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white.withOpacity(0.08),
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Text(text,
            style: const TextStyle(
                color: Color(0xFFA5A9B8), fontWeight: FontWeight.bold)),
      ),
    );
  }
}
