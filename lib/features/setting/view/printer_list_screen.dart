import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:pos_bill/features/setting/models/printer_model.dart';
import 'package:pos_bill/features/setting/viewmodels/printer_view_model.dart';

class PrinterSetupScreen extends ConsumerWidget {
  const PrinterSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedSize = ref.watch(selectedPrinterSizeProvider);
    final receiptText = ref.watch(receiptDemoProvider);
    final printerLabel = ref.watch(selectedPrinterLabelProvider);
    final selectedPrinter = ref.watch(selectedPrinterProvider);

    return Scaffold(
      appBar: AppBar(title: const Text("Printer Setup")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBDD3FF)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Connected Printer',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    printerLabel,
                    style: const TextStyle(color: Color(0xFF3B4A66)),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _pickPrinter(context, ref),
                        icon: const Icon(Icons.bluetooth_searching),
                        label: const Text('Connect Printer'),
                      ),
                      OutlinedButton.icon(
                        onPressed: selectedPrinter == null
                            ? null
                            : () => _printTest(context, selectedPrinter),
                        icon: const Icon(Icons.print),
                        label: const Text('Test Print'),
                      ),
                      TextButton(
                        onPressed: selectedPrinter == null
                            ? null
                            : () {
                                ref.read(selectedPrinterProvider.notifier).setPrinter(null);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Printer disconnected')),
                                );
                              },
                        child: const Text('Disconnect'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Supports AirPrint/Mopria/system printers including Bluetooth and WiFi printers available on your device.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF5A6882)),
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text("Select Thermal Paper Size:",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),

          // Size Selection Cards
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: PrinterSize.values.map((size) {
              final isSelected = selectedSize == size;
              return GestureDetector(
                onTap: () =>
                    ref.read(selectedPrinterSizeProvider.notifier).state = size,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.blue.withOpacity(0.1)
                        : Colors.white,
                    border: Border.all(
                        color: isSelected ? Colors.blue : Colors.grey),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(size.name,
                      style: TextStyle(
                          color: isSelected ? Colors.blue : Colors.black)),
                ),
              );
            }).toList(),
          ),

          const Divider(height: 40),
          const Text("Live Preview"),

          // Dynamic Demo Display
          Expanded(
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: selectedSize == PrinterSize.mm58
                    ? 200
                    : 300, // Visual representation of width
                color: Colors.grey[200],
                padding: const EdgeInsets.all(10),
                child: Container(
                  color: Colors.white,
                  child: Column(
                    children: [
                      const Icon(Icons.receipt, size: 40, color: Colors.grey),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          receiptText,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontFamily: 'Courier', fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickPrinter(BuildContext context, WidgetRef ref) async {
    try {
      final printer = await Printing.pickPrinter(context: context);
      if (printer == null) return;
      await ref.read(selectedPrinterProvider.notifier).setPrinter(printer);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connected to ${printer.name}')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not connect printer: $e')),
      );
    }
  }

  Future<void> _printTest(BuildContext context, Printer printer) async {
    final pdf = pw.Document();
    final now = DateTime.now();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        build: (_) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('ANARAV POS TEST PRINT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text('Printer: ${printer.name}'),
              pw.Text('Time: ${now.toIso8601String()}'),
              pw.SizedBox(height: 8),
              pw.Text('If this is printed clearly, your printer setup is working.'),
            ],
          );
        },
      ),
    );

    try {
      await Printing.directPrintPdf(
        printer: printer,
        onLayout: (_) => pdf.save(),
        name: 'Printer_Test',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Test print sent successfully')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Test print failed: $e')),
      );
    }
  }
}
