import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/services/shop_session.dart';
import 'package:pos_bill/features/setting/viewmodels/settings_view_model.dart';

class UpiConfigurationScreen extends ConsumerStatefulWidget {
  const UpiConfigurationScreen({super.key});

  @override
  ConsumerState<UpiConfigurationScreen> createState() => _UpiConfigurationScreenState();
}

class _UpiConfigurationScreenState extends ConsumerState<UpiConfigurationScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _merchantNameController = TextEditingController();
  final TextEditingController _upiIdController = TextEditingController();

  bool _enableUpiQr = false;
  bool _printQrOnReceipt = false;
  bool _autoPrintAfterPayment = false; // future-ready mock
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = ref.read(settingsProvider);
      _merchantNameController.text = settings.upiMerchantName.isNotEmpty
          ? settings.upiMerchantName
          : settings.shopName;
      _upiIdController.text = settings.upiId ?? '';
      setState(() {
        _enableUpiQr = settings.enableUpiQr;
        _printQrOnReceipt = settings.printQrOnReceipt;
      });
    });
  }

  @override
  void dispose() {
    _merchantNameController.dispose();
    _upiIdController.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);

    final ok = await ref.read(settingsProvider.notifier).saveUpiConfiguration(
          merchantName: _merchantNameController.text.trim(),
          upiId: _upiIdController.text.trim(),
          enableUpiQr: _enableUpiQr,
          printQrOnReceipt: _printQrOnReceipt,
        );

    setState(() => _saving = false);

    if (!mounted) return;

    final vm = ref.read(settingsProvider.notifier);
    final error = vm.errorMessage;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'UPI QR Configuration saved successfully!'
            : error ?? 'Failed to save configuration.'),
        backgroundColor: ok ? Colors.green : Colors.redAccent,
        duration: const Duration(seconds: 4),
      ),
    );

    if (ok) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shopName = ShopSession.selectedShopName ?? 'My Shop';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        leading: const BackButton(color: Color(0xFF6A5EFF)),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "UPI Configuration",
              style: TextStyle(
                color: Color(0xFF6A5EFF),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              "Dynamic receipt QR settings",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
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
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Merchant Details",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const Divider(height: 24, color: Color(0xFFF1F5F9)),
                    
                    // Merchant Name Input
                    const Text(
                      "Merchant Name",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _merchantNameController,
                      decoration: InputDecoration(
                        hintText: "Enter Merchant Name",
                        prefixIcon: const Icon(Icons.person_outline, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        filled: true,
                        fillColor: const Color(0xFFF8F9FB),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return "Merchant Name is required";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Merchant UPI ID Input
                    const Text(
                      "Merchant UPI ID",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _upiIdController,
                      decoration: InputDecoration(
                        hintText: "e.g., sivafoods@okaxis",
                        prefixIcon: const Icon(Icons.account_balance_wallet_outlined, size: 20),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        filled: true,
                        fillColor: const Color(0xFFF8F9FB),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return "Merchant UPI ID is required";
                        }
                        if (!val.contains('@')) {
                          return "Invalid UPI ID (missing @)";
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "QR Printing Rules",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const Divider(height: 24, color: Color(0xFFF1F5F9)),

                    // Enable Dynamic UPI QR Switch
                    SwitchListTile(
                      title: const Text(
                        "Enable Dynamic UPI QR",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        "Generate QR codes dynamically for payable amounts",
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _enableUpiQr,
                      activeColor: const Color(0xFF6A5EFF),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) {
                        setState(() {
                          _enableUpiQr = val;
                          if (!val) {
                            _printQrOnReceipt = false;
                          }
                        });
                      },
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),

                    // Print QR on Receipt Switch
                    SwitchListTile(
                      title: const Text(
                        "Print QR on Receipt",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        "Automatically render QR codes on printed receipts",
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _printQrOnReceipt,
                      activeColor: const Color(0xFF6A5EFF),
                      contentPadding: EdgeInsets.zero,
                      onChanged: _enableUpiQr
                          ? (val) {
                              setState(() {
                                _printQrOnReceipt = val;
                              });
                            }
                          : null,
                    ),
                    const Divider(height: 16, color: Color(0xFFF1F5F9)),

                    // Auto Print Switch (Future)
                    SwitchListTile(
                      title: const Text(
                        "Auto Print after Payment (Future)",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        "Immediately print bill when transaction completes",
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _autoPrintAfterPayment,
                      activeColor: const Color(0xFF6A5EFF),
                      contentPadding: EdgeInsets.zero,
                      onChanged: null, // Disabled / Mocked
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _saveSettings,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6A5EFF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 1,
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          "Save Settings",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
