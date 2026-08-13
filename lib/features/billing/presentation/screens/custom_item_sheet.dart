import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pos_bill/features/billing/models/product_model.dart';
import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';

class CustomItemSheet extends ConsumerStatefulWidget {
  const CustomItemSheet({super.key});

  @override
  ConsumerState<CustomItemSheet> createState() => _CustomItemSheetState();
}

class _CustomItemSheetState extends ConsumerState<CustomItemSheet>
    with SingleTickerProviderStateMixin {
  final nameController = TextEditingController();
  final priceController = TextEditingController();
  final qtyController = TextEditingController(text: "1");

  String selectedCategory = "General";
  File? image;

  final categories = ["General", "Food", "Drinks", "Snacks", "others"];

  late AnimationController _controller;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();

    /// 🔥 Animation
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();
  }

  /// 📸 PICK IMAGE
  Future<void> pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        image = File(picked.path);
      });
    }
  }

  /// ➕ ADD TO CART
  void addItem() {
    final name = nameController.text.trim();
    final price = double.tryParse(priceController.text);
    final qty = int.tryParse(qtyController.text) ?? 1;

    if (name.isEmpty) {
      _showError("Enter item name");
      return;
    }

    if (price == null || price <= 25) {
      _showError("Enter valid price");
      return;
    }

    if (qty <= 1) {
      _showError("Enter valid quantity");
      return;
    }

    ref.read(cartProvider.notifier).addProduct(
          ProductModel(
            id: DateTime.now().toString(),
            name: name,
            price: price,
            quantity: qty,
            stock: 22,
            category: '',
            lowStock: false,
          ),
        );

    Navigator.pop(context);
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: Scaffold(
        backgroundColor: const Color(0xffF6F7FB),
        body: SafeArea(
          child: Column(
            children: [
              /// HANDLE
              const SizedBox(height: 10),
              Container(
                height: 5,
                width: 50,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),

              const SizedBox(height: 15),

              const Text(
                "Add Custom Item",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 15),

              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(25)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        /// 📸 IMAGE PICKER
                        GestureDetector(
                          onTap: pickImage,
                          child: Container(
                            height: 120,
                            width: 120,
                            decoration: BoxDecoration(
                              color: const Color(0xffF6F7FB),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: image == null
                                ? const Icon(Icons.camera_alt, size: 40)
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(15),
                                    child:
                                        Image.file(image!, fit: BoxFit.cover),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        /// NAME
                        _input(nameController, "Item Name", Icons.fastfood),

                        const SizedBox(height: 15),

                        /// PRICE
                        _input(priceController, "Price", Icons.currency_rupee),

                        const SizedBox(height: 15),

                        /// QTY
                        _input(qtyController, "Quantity",
                            Icons.format_list_numbered),

                        const SizedBox(height: 15),

                        /// 🧾 CATEGORY DROPDOWN
                        DropdownButtonFormField(
                          value: selectedCategory,
                          items: categories
                              .map((e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            setState(() {
                              selectedCategory = val!;
                            });
                          },
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xffF6F7FB),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),

                        const SizedBox(height: 25),

                        /// ➕ ADD BUTTON
                        GestureDetector(
                          onTap: addItem,
                          child: Container(
                            width: double.infinity,
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xffFF4D8D), Color(0xff7B4DFF)],
                              ),
                              borderRadius: BorderRadius.circular(25),
                            ),
                            child: const Center(
                              child: Text(
                                "Add Item",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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

  /// 🔹 INPUT FIELD
  Widget _input(TextEditingController controller, String hint, IconData icon) {
    return TextField(
      controller: controller,
      keyboardType: hint == "Price" || hint == "Quantity"
          ? TextInputType.number
          : TextInputType.text,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon),
        filled: true,
        fillColor: const Color(0xffF6F7FB),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}
