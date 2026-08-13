import 'package:shared_preferences/shared_preferences.dart';
// Keep your existing imports...

class PrinterManager {
  // Keep your existing variables and methods here...

  // --- 1. SAVE PRINTER ---
  Future<void> savePrinterPreferences(String name, String macAddress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_printer_name', name);
    await prefs.setString('saved_printer_mac', macAddress);
  }

  // --- 2. FORGET PRINTER ---
  Future<void> clearSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('saved_printer_name');
    await prefs.remove('saved_printer_mac');
    
    // If your package has a disconnect method, call it here. For example:
    // await bluetooth.disconnect(); 
  }

  // --- 3. AUTO-CONNECT ON STARTUP ---
  Future<bool> autoConnectSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMac = prefs.getString('saved_printer_mac');
    final savedName = prefs.getString('saved_printer_name');

    if (savedMac != null && savedMac.isNotEmpty) {
      try {
        print("Found saved printer: $savedName. Attempting auto-connect...");
        
        // Use your existing connection logic here, passing the saved MAC
        // Example (adjust to match your specific bluetooth package):
        // await bluetooth.connect(savedMac);
        
        return true; // Connection successful
      } catch (e) {
        print("Auto-connect failed: $e");
        return false; // Connection failed
      }
    }
    return false; // No printer was saved
  }
}