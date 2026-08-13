import 'package:flutter/material.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF5E6782)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Help & Support",
              style: TextStyle(
                color: Color(0xFF6A5EFF),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(
              "We're here to help",
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Top Quick Links Card ---
            _buildSectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _buildQuickLink(
                    Icons.menu_book_outlined,
                    "User Guide",
                    const Color(0xFFEEF0FF),
                    const Color(0xFF6A5EFF),
                  ),
                  const Divider(height: 1),
                  _buildQuickLink(
                    Icons.videocam_outlined,
                    "Video Tutorials",
                    const Color(0xFFF8EFFF),
                    const Color(0xFFA74AFF),
                  ),
                  const Divider(height: 1),
                  _buildQuickLink(
                    Icons.chat_bubble_outline,
                    "Chat with Support",
                    const Color(0xFFE8F5E9),
                    const Color(0xFF4CAF50),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            const Text(
              "Frequently Asked Questions",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Color(0xFF34405E),
              ),
            ),
            const SizedBox(height: 12),

            // --- FAQ Section ---
            _buildSectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _buildFAQTile(
                    "How do I add a new product?",
                    "Go to Products tab → Tap \"+ Add Product\" → Fill in details → Save",
                  ),
                  const Divider(height: 1),
                  _buildFAQTile(
                    "How do I apply discounts?",
                    "In the billing cart, tap the discount icon next to any item or use cart-level discount",
                  ),
                  const Divider(height: 1),
                  _buildFAQTile(
                    "Can I park a bill and return later?",
                    "Yes! Tap \"Hold Bill\" in billing screen to save current cart and start fresh",
                  ),
                  const Divider(height: 1),
                  _buildFAQTile(
                    "How do I close the day?",
                    "Go to More → Daily Closing → Review summary → Tap \"Close Day\"",
                  ),
                  const Divider(height: 1),
                  _buildFAQTile(
                    "Where can I see past transactions?",
                    "Go to More → Invoices to view all past bills and re-print receipts",
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // --- Contact Support Purple Card ---
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF8B78FF), Color(0xFFAB68FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Contact Support",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildContactInfo(
                    Icons.email_outlined,
                    "support@anaravpos.com",
                  ),
                  const SizedBox(height: 10),
                  _buildContactInfo(Icons.phone_outlined, "+91 90140 77121"),
                ],
              ),
            ),
            const SizedBox(height: 40),

            // --- Footer / App Info ---
            Center(
              child: Column(
                children: [
                  Container(
                    height: 60,
                    width: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B78FF),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Center(
                      child: Text(
                        "A",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "Anarav POS",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const Text(
                    "Version 1.0.0",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "© 2026 Anarav Technologies",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // Helper: Section Card
  Widget _buildSectionCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: padding ?? const EdgeInsets.all(16),
      child: child,
    );
  }

  // Helper: Quick Links (Top)
  Widget _buildQuickLink(
    IconData icon,
    String title,
    Color bgColor,
    Color iconColor,
  ) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
      ),
      trailing: const Icon(Icons.open_in_new, size: 18, color: Colors.grey),
      onTap: () {},
    );
  }

  // Helper: FAQ Tile (ExpansionTile)
  Widget _buildFAQTile(String question, String answer) {
    return ExpansionTile(
      title: Text(
        question,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Color(0xFF5E6782),
        ),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedAlignment: Alignment.centerLeft,
      children: [
        Text(
          answer,
          style: const TextStyle(color: Colors.grey, fontSize: 13, height: 1.5),
        ),
      ],
    );
  }

  // Helper: Contact Info (Inside Purple Card)
  Widget _buildContactInfo(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}
