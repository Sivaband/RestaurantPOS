import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_tokens/app_colors.dart';

class SetupCompleteScreen extends StatelessWidget {
  const SetupCompleteScreen({Key? key}) : super(key: key);

  // --- REUSABLE SLOW ANIMATOR HELPER ---
  Widget _buildSlowAnimation({
    required Duration duration,
    required double delay,
    required Offset offset,
    double scale = 1.0, // Added scale for zoom effects
    required Widget child,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Interval(delay, 1.0, curve: Curves.easeOutExpo),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(offset.dx * (1.0 - value), offset.dy * (1.0 - value)),
            child: Transform.scale(
              // Logic for Zoom: if scale is 2.0, it starts large and shrinks to 1.0 (Zoom Out)
              scale: scale == 1.0 ? 1.0 : (scale - ((scale - 1.0) * value)),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    const Duration animDuration = Duration(milliseconds: 1800);

    return Scaffold(
      backgroundColor: const Color(0xFF0D0E1A),
      body: SingleChildScrollView(
        child: Container(
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height,
          decoration: const BoxDecoration(
            gradient: AppColors.mainBackgroundGradient,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  const SizedBox(height: 20),

                  // 1. Header - Animates UP to DOWN
                  _buildSlowAnimation(
                    duration: animDuration,
                    delay: 0.0,
                    offset: const Offset(0, -50),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: SvgPicture.asset(
                            'assets/icons/storeIcon.svg',
                            width: 24,
                            height: 24,
                            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                          ),
                        ),
                        const SizedBox(width: 12),
                        RichText(
                          text: const TextSpan(
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                            children: [
                              TextSpan(text: "Anarav ", style: TextStyle(color: Colors.white)),
                              TextSpan(text: "POS", style: TextStyle(color: Color(0xFF8B5CF6))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),

                  // 2. Success Icon - ZOOM OUT (Starts big, settles to normal)
                  _buildSlowAnimation(
                    duration: animDuration,
                    delay: 0.2,
                    offset: Offset.zero,
                    scale: 2.5, // Zoom Out effect start point
                    child: _buildSuccessCheck(),
                  ),

                  const SizedBox(height: 30),

                  // 3. Main Text - Animates UP to DOWN
                  _buildSlowAnimation(
                    duration: animDuration,
                    delay: 0.4,
                    offset: const Offset(0, -30),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text(
                              "You're all set!",
                              style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
                            ),
                            SizedBox(width: 8),
                            Text("🎉", style: TextStyle(fontSize: 28)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          "Your Anarav POS is ready to start processing\ntransactions",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14, height: 1.5),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 2),

                  // 4. Summary Card Items - Animates LEFT to RIGHT
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.glassWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    child: Column(
                      children: [
                        _buildSlowAnimation(
                          duration: animDuration, delay: 0.5,
                          offset: const Offset(-100, 0),
                          child: _buildCheckItem("Owner details configured"),
                        ),
                        const SizedBox(height: 16),
                        _buildSlowAnimation(
                          duration: animDuration, delay: 0.6,
                          offset: const Offset(-100, 0),
                          child: _buildCheckItem("Shops added successfully"),
                        ),
                        const SizedBox(height: 16),
                        _buildSlowAnimation(
                          duration: animDuration, delay: 0.7,
                          offset: const Offset(-100, 0),
                          child: _buildCheckItem("Team members configured"),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(flex: 3),

                  // 5. Bottom Button - Animates DOWN to UP
                  _buildSlowAnimation(
                    duration: animDuration,
                    delay: 0.9,
                    offset: const Offset(0, 100),
                    child: Container(
                      height: 56,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF8B5CF6).withOpacity(0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () {context.go('/shops');},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text("Start Using Anarav POS",
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward, color: Colors.white, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCheckItem(String text) {
    return Row(
      children: [
        const Icon(Icons.check_circle, color: Color(0xFF8B5CF6), size: 22),
        const SizedBox(width: 12),
        Text(text, style: const TextStyle(color: Colors.white, fontSize: 14)),
      ],
    );
  }

  Widget _buildSuccessCheck() {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF00FF88).withOpacity(0.1),
            border: Border.all(color: const Color(0xFF00FF88).withOpacity(0.2), width: 2),
          ),
        ),
        const Icon(Icons.check_circle, color: Color(0xFF00FF88), size: 60),
      ],
    );
  }
}