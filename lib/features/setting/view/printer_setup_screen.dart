import 'package:flutter/material.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  final BlueThermalPrinter _bluetooth = BlueThermalPrinter.instance;
  List<BluetoothDevice> _devices = [];
  bool _isLoading = true;
  String? _savedDeviceAddress;

  @override
  void initState() {
    super.initState();
    _loadSavedPrinter();
    _initBluetooth();
  }

  // Load the currently saved default printer
  Future<void> _loadSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _savedDeviceAddress = prefs.getString('saved_printer_address');
    });
  }

  Future<void> _initBluetooth() async {
    try {
      List<BluetoothDevice> devices = await _bluetooth.getBondedDevices();
      setState(() {
        _devices = devices;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.red,
            content: Text(
                'Failed to get Bluetooth devices. Ensure Bluetooth is ON.'),
          ),
        );
      }
    }
  }

  Future<void> _savePrinter(BluetoothDevice device) async {
    setState(() => _isLoading = true);

    try {
      // 1. Test connection to ensure it actually works before saving
      bool? isConnected = await _bluetooth.isConnected;
      if (isConnected == true) {
        await _bluetooth.disconnect();
      }
      await _bluetooth.connect(device);

      // 2. Connection successful! Save to SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_printer_address', device.address ?? '');
      await prefs.setString('saved_printer_name', device.name ?? '');

      setState(() {
        _savedDeviceAddress = device.address;
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green,
            content: Text('${device.name} saved as Default Printer!'),
          ),
        );
      }

      await _bluetooth.disconnect();
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text('Could not connect to ${device.name}. Cannot save.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Printer Settings',
          style: TextStyle(
              color: Colors.black87, fontSize: 18, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF7E57C2)),
            onPressed: () {
              setState(() => _isLoading = true);
              _initBluetooth();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF7E57C2)))
          : _devices.isEmpty
              ? _buildEmptyState()
              : _buildDeviceList(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                  color: Color(0xFFF8EFFF), shape: BoxShape.circle),
              child: const Icon(Icons.print_disabled_outlined,
                  size: 64, color: Color(0xFFA74AFF)),
            ),
            const SizedBox(height: 24),
            const Text('No Printers Found',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            const Text(
              'Please pair your thermal printer in your phone\'s Bluetooth settings first.',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontSize: 14, color: Colors.black54, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _devices.length,
      itemBuilder: (context, index) {
        final device = _devices[index];
        final isSaved = _savedDeviceAddress == device.address;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isSaved ? const Color(0xFFF8EFFF) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSaved ? const Color(0xFF7E57C2) : Colors.transparent,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSaved ? Colors.white : const Color(0xFFF8EFFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.print,
                  color: isSaved
                      ? const Color(0xFF7E57C2)
                      : const Color(0xFFA74AFF)),
            ),
            title: Text(device.name ?? 'Unknown Device',
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            subtitle: Text(device.address ?? 'No MAC Address',
                style: const TextStyle(fontSize: 13, color: Colors.black54)),
            trailing: isSaved
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Default',
                          style: TextStyle(
                              color: Color(0xFF7E57C2),
                              fontWeight: FontWeight.bold)),
                      SizedBox(width: 8),
                      Icon(Icons.check_circle, color: Color(0xFF7E57C2)),
                    ],
                  )
                : TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0xFF7E57C2),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () => _savePrinter(device),
                    child: const Text('Save'),
                  ),
          ),
        );
      },
    );
  }
}
