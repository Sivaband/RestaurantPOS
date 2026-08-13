import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import '../../../core/design_tokens/app_colors.dart';
import '../view_model/shop_count_view_model.dart';

class ShopCountScreen extends ConsumerWidget {
  const ShopCountScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(shopCountViewModelProvider);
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
            child: Column(
              children: [
                // --- 1. BRANDING HEADER ---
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
                          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                        ),
                      ),
                      const SizedBox(width: 10),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                          children: [
                            TextSpan(text: "Anarav ", style: TextStyle(color: Colors.white)),
                            TextSpan(text: "POS", style: TextStyle(color: Color(0xFF8B5CF6))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // --- 2. STEP PROGRESS ---
                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.1,
                  offset: const Offset(0, -20.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (index) {
                      bool isActive = index <= 1; 
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        height: 4,
                        width: 32,
                        decoration: BoxDecoration(
                          color: isActive ? const Color(0xFF8B5CF6) : const Color(0xFF2E2F4C),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(height: 40),

                // --- 3. TITLE & SUBTITLE ---
                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.2,
                  offset: const Offset(-80.0, 0),
                  child: Column(
                    children: const [
                      Text(
                        "How many shops do you own?",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 10),
                      Text(
                        "This helps us tailor your experience",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // --- 4. SELECTION CARDS ---
                Expanded(
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    physics: const BouncingScrollPhysics(),
                    itemCount: viewModel.options.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 16),
                    itemBuilder: (context, index) {
                      final option = viewModel.options[index];
                      final isSelected = viewModel.selectedOptionId == option.id;
                      final cardDelay = 0.3 + (index * 0.15);

                      return _buildSlideAnimation(
                        duration: animDuration,
                        delay: cardDelay,
                        offset: const Offset(-100, 0),
                        child: GestureDetector(
                          onTap: () => viewModel.selectOption(option.id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isSelected 
                                  ? const Color(0xFF8B5CF6).withOpacity(0.1) 
                                  : Colors.white.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? const Color(0xFF8B5CF6) : Colors.white.withOpacity(0.05),
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    gradient: option.gradient,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Icon(option.icon, color: Colors.white, size: 24),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        option.title,
                                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      Text(
                                        option.subtitle,
                                        style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected ? const Color(0xFF8B5CF6) : const Color(0xFF2E2F4C),
                                      width: 2,
                                    ),
                                  ),
                                  child: isSelected 
                                      ? Center(
                                          child: Container(
                                            width: 10,
                                            height: 10,
                                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF8B5CF6)),
                                          ),
                                        ) 
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                const SizedBox(height: 32),

                // --- 5. UPDATED NAVIGATION BUTTONS (Like OwnerDetails) ---
                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.75,
                  offset: const Offset(0, 40),
                  child: Row(
                    children: [
                      // Back Button (Secondary Style)
                      Expanded(child: _buildSecondaryButton(context, "Back")),
                      const SizedBox(width: 12),
                      // Continue Button (Primary Gradient Style)
                      Expanded(
                        child: _buildPrimaryButton(
                          context, 
                          "Continue", 
                          viewModel.canContinue, // Passing enabled state
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 24),
                
                // --- 6. STEP TEXT ---
                _buildSlideAnimation(
                  duration: animDuration,
                  delay: 0.85,
                  offset: const Offset(0, 40),
                  child: const Text("Step 2 of 4", style: TextStyle(color: Color(0xFF475569), fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- REUSABLE BUTTON WIDGETS (Matching OwnerDetailsScreen) ---

  Widget _buildPrimaryButton(BuildContext context, String text, bool isEnabled) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        // Show gradient only if enabled, else show muted background
        gradient: isEnabled 
            ? const LinearGradient(colors: [Color(0xFF9D65FF), Color(0xFF7A42FF)]) 
            : null,
        color: isEnabled ? null : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        boxShadow: isEnabled ? [
          BoxShadow(color: const Color(0xFF8B5CF6).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 4)),
        ] : null,
      ),
      child: ElevatedButton(
        onPressed: isEnabled
            ? () async {
                final viewModel =
                    ProviderScope.containerOf(context).read(shopCountViewModelProvider);
                final success = await viewModel.saveSelectedShopCountForCurrentUser();
                if (!context.mounted) return;
                if (success) {
                  context.push('/shop-setup');
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(viewModel.errorMessage ?? 'Failed to save shop count.'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Consumer(
              builder: (context, ref, _) {
                final isSaving = ref.watch(shopCountViewModelProvider).isSaving;
                return Text(
                  isSaving ? 'Saving...' : text,
                  style: TextStyle(
                    color: isEnabled ? Colors.white : const Color(0xFF475569),
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                );
              },
            ),
            const SizedBox(width: 4),
            Consumer(
              builder: (context, ref, _) {
                final isSaving = ref.watch(shopCountViewModelProvider).isSaving;
                if (isSaving) {
                  return const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  );
                }
                return Icon(
                  Icons.arrow_forward,
                  color: isEnabled ? Colors.white : const Color(0xFF475569),
                  size: 18,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecondaryButton(BuildContext context, String text) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: () => context.pop(),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white.withOpacity(0.08),
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Text(text, style: const TextStyle(color: Color(0xFFA5A9B8), fontWeight: FontWeight.bold)),
      ),
    );
  }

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
            offset: Offset(offset.dx * (1.0 - value), offset.dy * (1.0 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}