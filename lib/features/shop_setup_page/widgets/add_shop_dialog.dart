import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../view_model/shop_setup_view_model.dart';
import '../../owner_details/widgets/custom_input_field.dart';

class AddShopDialog extends StatelessWidget {
  const AddShopDialog({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ShopSetupViewModel>();

    return Scaffold(
      // This is the key! It makes the scaffold resize when the keyboard appears
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.transparent,
      body: Center(
        child: SingleChildScrollView(
          // InsetPadding ensures the dialog doesn't touch the screen edges
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Add Shop',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close, color: Color(0xFF94A3B8), size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFFF1F5F9),
                          shape: const CircleBorder(),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 32, color: Color(0xFFF1F5F9)),

                  // Form Fields
                  CustomInputField(
                    label: 'Shop Name',
                    hintText: 'Downtown Store',
                    prefixIcon: Icons.storefront_outlined,
                    controller: viewModel.nameController,
                  ),
                  const SizedBox(height: 16),
                  CustomInputField(
                    label: 'Address',
                    hintText: '123 Main St, City, State',
                    prefixIcon: Icons.location_on_outlined,
                    controller: viewModel.addressController,
                  ),
                  const SizedBox(height: 16),
                  CustomInputField(
                    label: 'Phone',
                    hintText: '+1 (555) 000-0000',
                    prefixIcon: Icons.phone_outlined,
                    controller: viewModel.phoneController,
                  ),
                  const SizedBox(height: 16),
                  CustomInputField(
                    label: 'GST Number (Optional)',
                    hintText: '22AAAAA0000A1Z5',
                    prefixIcon: Icons.description_outlined,
                    controller: viewModel.gstController,
                  ),
                  const SizedBox(height: 32),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            viewModel.addShop();
                            Navigator.pop(context);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF5B4DFF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Add Shop',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}