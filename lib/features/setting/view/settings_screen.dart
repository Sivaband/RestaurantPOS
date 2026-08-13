import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../viewmodels/settings_view_model.dart';
import '../viewmodels/shifts_view_model.dart';
import 'shift_management_screen.dart';
import 'upi_configuration_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _shopNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _gstController = TextEditingController();
  final _taxController = TextEditingController();
  final _currencyController = TextEditingController();
  final _headerController = TextEditingController();
  final _footerController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSettings());
  }

  @override
  void dispose() {
    _shopNameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _gstController.dispose();
    _taxController.dispose();
    _currencyController.dispose();
    _headerController.dispose();
    _footerController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    final vm = ref.read(settingsProvider.notifier);
    await vm.ensureLoaded();
    final settings = ref.read(settingsProvider);

    if (!mounted) return;

    _shopNameController.text = settings.shopName;
    _addressController.text = settings.address;
    _phoneController.text = settings.phoneNumber;
    _gstController.text = settings.gstNumber;
    _taxController.text = settings.taxRate.toString();
    _currencyController.text = settings.currencySymbol;
    _headerController.text = settings.receiptHeader;
    _footerController.text = settings.receiptFooter;

    setState(() {
      _loading = false;
      _loadError = vm.errorMessage;
    });
  }

  Future<void> _saveShopDetails() async {
    setState(() => _saving = true);
    final ok = await ref.read(settingsProvider.notifier).saveShopDetails(
          shopName: _shopNameController.text,
          address: _addressController.text,
          phoneNumber: _phoneController.text,
          gstNumber: _gstController.text,
        );
    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Settings saved successfully' : 'Failed to save settings'),
        backgroundColor: ok ? Colors.green : Colors.redAccent,
      ),
    );
  }

  void _updateConfig({
    String? businessType,
    bool? enableShiftMenu,
    bool? autoDetectShift,
    bool? manualShiftOverride,
    String? currentActiveShiftId,
    bool? enableItemImages,
  }) async {
    final settings = ref.read(settingsProvider);
    final ok = await ref.read(settingsProvider.notifier).saveShopConfiguration(
      businessType: businessType ?? settings.businessType,
      enableShiftMenu: enableShiftMenu ?? settings.enableShiftMenu,
      autoDetectShift: autoDetectShift ?? settings.autoDetectShift,
      manualShiftOverride: manualShiftOverride ?? settings.manualShiftOverride,
      currentActiveShiftId: currentActiveShiftId ?? settings.currentActiveShiftId,
      enableItemImages: enableItemImages ?? settings.enableItemImages,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok ? 'Configuration updated successfully' : 'Failed to update configuration'),
          backgroundColor: ok ? Colors.green : Colors.redAccent,
          duration: const Duration(milliseconds: 800),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final vm = ref.read(settingsProvider.notifier);

    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(
          leading: const BackButton(color: Color(0xFF6A5EFF)),
          title: const Text('Settings'),
          backgroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _loadError!,
              style: const TextStyle(color: Colors.redAccent),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        leading: const BackButton(color: Color(0xFF6A5EFF)),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Settings",
              style: TextStyle(
                color: Color(0xFF6A5EFF),
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              "Shop configuration",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildSectionCard("Shop Details", Icons.storefront_outlined, [
              _buildTextField("Shop Name", _shopNameController),
              _buildTextField("Address", _addressController),
              _buildTextField("Phone Number", _phoneController),
              _buildTextField("GST Number (Optional)", _gstController, hintText: 'e.g., 29ABCDE1234F1Z5'),
            ]),
            const SizedBox(height: 16),
            _buildSectionCard("Tax & Currency", Icons.percent_outlined, [
              _buildTextField("Tax Rate (%)", _taxController),
              _buildTextField("Currency Symbol", _currencyController),
            ]),
            const SizedBox(height: 16),
            _buildSectionCard(
              "Receipt Customization",
              Icons.description_outlined,
              [
                _buildTextField("Receipt Header", _headerController),
                _buildTextField("Receipt Footer", _footerController),
              ],
            ),
            const SizedBox(height: 16),
            _buildSectionCard("Business Configuration", Icons.business_center_outlined, [
              const Text(
                "Business Type",
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 4),
              DropdownButtonFormField<String>(
                value: settings.businessType,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFFF8F9FB),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                items: const [
                  DropdownMenuItem(value: "retail", child: Text("Retail Mode")),
                  DropdownMenuItem(value: "restaurant", child: Text("Restaurant Mode")),
                ],
                onChanged: (val) {
                  if (val != null) {
                    _updateConfig(businessType: val);
                  }
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text(
                  "Display Item Images",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  "Show product/menu photos inside POS UI",
                  style: TextStyle(fontSize: 12),
                ),
                value: settings.enableItemImages,
                activeColor: const Color(0xFF6A5EFF),
                contentPadding: EdgeInsets.zero,
                onChanged: (val) => _updateConfig(enableItemImages: val),
              ),
            ]),
            if (settings.businessType == "restaurant") ...[
              const SizedBox(height: 16),
              Builder(
                builder: (context) {
                  final activeShifts = ref.watch(shiftsProvider).where((s) => s.status == 'Active').toList();
                  return _buildSectionCard("Restaurant Settings", Icons.restaurant_menu_outlined, [
                    SwitchListTile(
                      title: const Text(
                        "Enable Shift Menu",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      subtitle: const Text(
                        "Restrict billing menu per shifts",
                        style: TextStyle(fontSize: 12),
                      ),
                      value: settings.enableShiftMenu,
                      activeColor: const Color(0xFF6A5EFF),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (val) => _updateConfig(enableShiftMenu: val),
                    ),
                    if (settings.enableShiftMenu) ...[
                      SwitchListTile(
                        title: const Text(
                          "Auto Detect Active Shift",
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text(
                          "Set shift automatically based on current time",
                          style: TextStyle(fontSize: 12),
                        ),
                        value: settings.autoDetectShift,
                        activeColor: const Color(0xFF6A5EFF),
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => _updateConfig(autoDetectShift: val),
                      ),
                      SwitchListTile(
                        title: const Text(
                          "Manual Shift Override",
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Text(
                          "Manually choose the active shift",
                          style: TextStyle(fontSize: 12),
                        ),
                        value: settings.manualShiftOverride,
                        activeColor: const Color(0xFF6A5EFF),
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => _updateConfig(manualShiftOverride: val),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Current Active Shift",
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String?>(
                        value: settings.currentActiveShiftId,
                        disabledHint: const Text("Managed automatically"),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFF8F9FB),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        onChanged: (settings.manualShiftOverride || !settings.autoDetectShift)
                            ? (val) {
                                _updateConfig(currentActiveShiftId: val ?? '');
                              }
                            : null,
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text("None / Select Shift"),
                          ),
                          ...activeShifts.map((s) => DropdownMenuItem<String?>(
                                value: s.id,
                                child: Text(s.name),
                              )),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF0FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.schedule, color: Color(0xFF6A5EFF)),
                      ),
                      title: const Text(
                        "Shift Management",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: const Text("Define working shifts and time slots"),
                      trailing: const Icon(Icons.chevron_right),
                      contentPadding: EdgeInsets.zero,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ShiftManagementScreen(),
                          ),
                        );
                      },
                    ),
                  ]);
                },
              ),
            ],
            const SizedBox(height: 16),
            _buildSectionCard("Payment Settings", Icons.payment_outlined, [
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDF2F8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.qr_code, color: Color(0xFFEC4899)),
                ),
                title: const Text(
                  "UPI Configuration",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: const Text("Configure merchant name, UPI ID, and QR printing rules"),
                trailing: const Icon(Icons.chevron_right),
                contentPadding: EdgeInsets.zero,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const UpiConfigurationScreen(),
                    ),
                  );
                },
              ),
            ]),
            const SizedBox(height: 16),
            _buildPrintSettings(settings, vm),
            const SizedBox(height: 16),
            _buildReceiptPreview(settings),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveShopDetails,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6A5EFF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(_saving ? 'Saving...' : 'Save Shop Details'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(String title, IconData icon, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF6A5EFF), size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3142),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    String? hintText,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            style: const TextStyle(color: Color(0xFF1E293B), fontSize: 15),
            decoration: InputDecoration(
              hintText: hintText,
              filled: true,
              fillColor: const Color(0xFFF8F9FB),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrintSettings(settings, vm) {
    return _buildSectionCard("Print Settings", Icons.print_outlined, [
      SwitchListTile(
        title: const Text(
          "Show Print Preview",
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          "Preview before printing bills",
          style: TextStyle(fontSize: 12),
        ),
        value: settings.showPrintPreview,
        activeColor: const Color(0xFF6A5EFF),
        onChanged: (val) => vm.togglePreview(val),
      ),
      SwitchListTile(
        title: const Text(
          "Require Printer for Checkout",
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        subtitle: const Text(
          "Block checkout payments if no printer is connected",
          style: TextStyle(fontSize: 12),
        ),
        value: settings.requirePrinterForPayment,
        activeColor: const Color(0xFF6A5EFF),
        onChanged: (val) => vm.toggleRequirePrinter(val),
      ),
      const SizedBox(height: 8),
      const Divider(height: 16, color: Colors.black12),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Number of Bill Copies",
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Print the bill this many times after checkout",
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline, color: Color(0xFF6A5EFF)),
                  onPressed: settings.billCopies > 1
                      ? () => vm.updateBillCopies(settings.billCopies - 1)
                      : null,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF0FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "${settings.billCopies}",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF6A5EFF),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, color: Color(0xFF6A5EFF)),
                  onPressed: settings.billCopies < 5
                      ? () => vm.updateBillCopies(settings.billCopies + 1)
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
      const Divider(height: 16, color: Colors.black12),
      const SizedBox(height: 12),
      const Text(
        "Print Template",
        style: TextStyle(fontSize: 12, color: Colors.grey),
      ),
      const SizedBox(height: 8),
      _templateOption(
        "Classic Receipt",
        "Traditional thermal printer style",
        settings.selectedTemplate == "Classic Receipt",
        () => vm.selectTemplate("Classic Receipt"),
      ),
      _templateOption(
        "Modern Invoice",
        "Clean and colorful design",
        settings.selectedTemplate == "Modern Invoice",
        () => vm.selectTemplate("Modern Invoice"),
      ),
      _templateOption(
        "Minimal Bill",
        "Ultra-clean and simple",
        settings.selectedTemplate == "Minimal Bill",
        () => vm.selectTemplate("Minimal Bill"),
      ),
    ]);
  }

  Widget _templateOption(
    String title,
    String sub,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEEF0FF) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF6A5EFF) : Colors.black12,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle, color: Color(0xFF6A5EFF)),
          ],
        ),
      ),
    );
  }

  Widget _buildReceiptPreview(settings) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2138), // Dark Blue Preview
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Text(
            "Receipt Preview",
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Text(
            settings.shopName,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          Text(
            settings.address,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          Text(
            settings.phoneNumber,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const Divider(color: Colors.white24, height: 24),
          Text(
            settings.receiptHeader,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const Divider(color: Colors.white24, height: 24),
          Text(
            settings.receiptFooter,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
