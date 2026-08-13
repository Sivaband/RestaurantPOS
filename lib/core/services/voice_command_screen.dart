import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_bill/core/services/voice_service.dart';

// Make sure these paths match your actual project structure!
import 'package:pos_bill/features/billing/viewmodels/cart_viewmodel.dart';
import 'package:pos_bill/features/billing/viewmodels/product_viewmodel.dart';
import 'package:pos_bill/features/billing/models/product_model.dart';

// 1. Change to ConsumerStatefulWidget
class VoiceCommandScreen extends ConsumerStatefulWidget {
  const VoiceCommandScreen({super.key});

  @override
  ConsumerState<VoiceCommandScreen> createState() => _VoiceCommandScreenState();
}

// 2. Change to ConsumerState
class _VoiceCommandScreenState extends ConsumerState<VoiceCommandScreen> {
  bool listening = false;
  String spokenText = "";

  void startVoice() async {
    final voice = VoiceService();

    setState(() {
      listening = true;
      spokenText = ""; // Clear previous text
    });

    final result = await voice.startListening();

    if (result != null && result.isNotEmpty) {
      setState(() {
        spokenText = result;
        listening = false;
      });
      
      // 3. Process the command after recording stops
      _processVoiceCommand(result);
    } else {
      setState(() {
        listening = false;
      });
    }
  }

  // --- NEW: Voice Parsing Logic ---
  void _processVoiceCommand(String command) {
    if (command.isEmpty) return;

    // Fetch available products from Riverpod
    final products = ref.read(productViewModelProvider);
    
    // Normalize text (lowercase, trim spaces)
    String text = command.toLowerCase().trim();
    
    // Remove filler words like "add" at the beginning
    if (text.startsWith("add ")) {
      text = text.substring(4).trim();
    }
    
    int quantity = 1;
    String productName = text;
    
    // Split into words to check for quantities
    final words = text.split(' ');
    if (words.isNotEmpty) {
      final firstWord = words[0];
      
      // Map common spoken numbers to integers
      final numberMap = {
        'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 
        'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10
      };
      
      // Check if the first word is a digit (e.g., "2") or a mapped word (e.g., "two")
      if (int.tryParse(firstWord) != null) {
        quantity = int.parse(firstWord);
        productName = words.sublist(1).join(' ').trim(); // The rest of the string is the product
      } else if (numberMap.containsKey(firstWord)) {
        quantity = numberMap[firstWord]!;
        productName = words.sublist(1).join(' ').trim();
      }
    }
    
    // Find matching product in your inventory
    try {
      final matchedProduct = products.firstWhere((p) => 
        p.name.toLowerCase().contains(productName) || 
        productName.contains(p.name.toLowerCase())
      );
      
      // Add to cart with proper product id and quantity
      final toAdd = ProductModel(
        name: matchedProduct.name,
        price: matchedProduct.price,
        stock: matchedProduct.stock,
        category: matchedProduct.category,
        id: matchedProduct.id,
        lowStock: matchedProduct.lowStock,
        quantity: quantity,
      );
      ref.read(cartProvider.notifier).addProduct(toAdd);
      
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Added $quantity x ${matchedProduct.name} to cart!'), 
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
      
    } catch (e) {
      // Product not found
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not find product matching: "$productName"'), 
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
  // --------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black54,
      body: Center(
        child: Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              width: 4,
              color: Colors.deepPurple,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              children: [
                /// HEADER
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: const [
                        CircleAvatar(
                          backgroundColor: Colors.deepPurple,
                          child: Icon(Icons.auto_awesome, color: Colors.white),
                        ),
                        SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Voice Command",
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              "Speak to add items",
                              style: TextStyle(color: Colors.grey),
                            )
                          ],
                        )
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    )
                  ],
                ),

                const SizedBox(height: 40),

                /// MIC BUTTON
                GestureDetector(
                  onTap: startVoice,
                  child: Container(
                    height: 120,
                    width: 120,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xff6C63FF), Color(0xff9C27B0)],
                      ),
                    ),
                    child: const Icon(
                      Icons.mic,
                      size: 50,
                      color: Colors.white,
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  listening ? "Listening..." : "Tap microphone to start",
                  style: const TextStyle(fontSize: 16),
                ),

                const SizedBox(height: 20),

                /// TRY SAYING
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Column(
                    children: [
                      Text("Try saying:", style: TextStyle(color: Colors.grey)),
                      SizedBox(height: 10),
                      Text('"Add 2 Pepsi"'),
                      Text('"Two Milk"'),
                      Text('"Add Coffee"'),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                /// COMMAND HELP
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Voice Commands",
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text('• "Add [quantity] [product]"'),
                      Text('• "[quantity] [product]"'),
                      Text('• "Add [product]"'),
                      Text('• "Close" or "Done" to finish'),
                      SizedBox(height: 10),
                      Divider(),
                      SizedBox(height: 10),
                      Text(
                        "✓ Items add to cart automatically",
                        style: TextStyle(color: Colors.green),
                      ),
                      Text(
                        "Close this overlay to view your cart",
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                /// VIEW CART
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    child: const Text(
                      "View Cart",
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                if (spokenText.isNotEmpty)
                  Text(
                    "You said: $spokenText",
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.deepPurple),
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}