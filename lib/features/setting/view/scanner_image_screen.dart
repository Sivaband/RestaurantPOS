import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/core/services/supabase_repository.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';

class ScannerImageScreen extends ConsumerStatefulWidget {
  const ScannerImageScreen({super.key});

  @override
  ConsumerState<ScannerImageScreen> createState() => _ScannerImageScreenState();
}

class _ScannerImageScreenState extends ConsumerState<ScannerImageScreen> {
  final SupabaseRepository _repository = SupabaseRepository();
  final TextEditingController _upiController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = true;
  bool _savingUpi = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _upiController.dispose();
    super.dispose();
  }

  // 🔹 Load UPI ID
  Future<void> _loadData() async {
    final shopId = ShopSession.selectedShopId;

    if (shopId == null || shopId.isEmpty) {
      setState(() => _loading = false);
      return;
    }

    try {
      final upiId =
          await _repository.fetchShopUpiForCurrentOwner(shopId: shopId);

      if (!mounted) return;

      setState(() {
        _upiController.text = upiId ?? '';
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _showMessage('Failed to load UPI ID');
    }
  }

  // 🔹 Save UPI ID
  Future<void> _saveUpiId() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final shopId = ShopSession.selectedShopId;

    if (shopId == null || shopId.isEmpty) {
      _showMessage('No shop selected');
      return;
    }

    setState(() => _savingUpi = true);

    try {
      final newUpi = _upiController.text.trim();
      await _repository.saveShopUpiForCurrentOwner(
        shopId: shopId,
        scanner: newUpi,
      );

      // Update the local provider state so it reflects across the app immediately
      ref.read(settingsProvider.notifier).updateUpiId(newUpi);

      _showMessage('UPI ID saved successfully');
    } catch (e) {
  print("UPI SAVE ERROR: $e");
  _showMessage(e.toString());
} finally {
      if (mounted) {
        setState(() => _savingUpi = false);
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
  if (!mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? Colors.red : Colors.green, // ✅ color change
      behavior: SnackBarBehavior.floating,
    ),
  );
}
  @override
  Widget build(BuildContext context) {
    final shopName = ShopSession.selectedShopName ?? 'Selected Shop';

    return Scaffold(
      appBar: AppBar(
        title: const Text('UPI Settings'),
        backgroundColor: Colors.white,
      ),
      backgroundColor: const Color(0xFFF8F9FB),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Shop: $shopName',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'UPI ID',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'This UPI ID will be used to generate QR codes for payment.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Input
                          TextFormField(
                            controller: _upiController,
                            decoration: InputDecoration(
                              hintText: 'e.g.phonenumber@upi',
                              prefixIcon: const Icon(
                                Icons.account_balance_wallet_outlined,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter UPI ID';
                              }
                              if (!value.contains('@')) {
                                return 'Invalid UPI ID';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // Save Button
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _savingUpi ? null : _saveUpiId,
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                              ),
                              child: _savingUpi
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Save UPI ID'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
