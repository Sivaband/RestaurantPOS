import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF6F7FB),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /// HEADER
              const Text(
                "More",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xff6C63FF),
                ),
              ),

              const SizedBox(height: 20),

              /// STORE PROFILE CARD
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xff6C63FF), Color(0xff9C27B0)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.store,
                        color: Color(0xff6C63FF),
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Ravi Mart",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            "Owner: Ravi Kumar",
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios,
                      color: Colors.white,
                      size: 16,
                    )
                  ],
                ),
              ),

              const SizedBox(height: 20),

              /// SUBSCRIPTION PLAN
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium,
                      color: Color(0xff6C63FF),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Pro Subscription",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            "Valid until Dec 2026",
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xff6C63FF).withOpacity(.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        "Active",
                        style: TextStyle(
                          color: Color(0xff6C63FF),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Expanded(
                child: ListView(
                  children: [
                    /// MANAGEMENT
                    const _sectionTitle("Management"),

                    _menuTile(
                      icon: Icons.store,
                      title: "Business Settings",
                      onTap: () {},
                    ),

                    _menuTile(
                      icon: Icons.people,
                      title: "Employees",
                      onTap: () {context.push('/employee-list-screen');},
                    ),

                    _menuTile(
                      icon: Icons.inventory,
                      title: "Inventory",
                      onTap: () {},
                    ),

                    const SizedBox(height: 20),

                    /// REPORTS
                    const _sectionTitle("Reports & Finance"),

                    _menuTile(
                      icon: Icons.bar_chart,
                      title: "Reports",
                      onTap: () {},
                    ),

                    _menuTile(
                      icon: Icons.receipt_long,
                      title: "Invoices",
                      onTap: () {},
                    ),

                    const SizedBox(height: 20),

                    /// GENERAL
                    const _sectionTitle("General"),

                    _menuTile(
                      icon: Icons.settings,
                      title: "App Settings",
                      onTap: () {},
                    ),

                    _menuTile(
                      icon: Icons.backup,
                      title: "Backup Data",
                      onTap: () {},
                    ),

                    _menuTile(
                      icon: Icons.help_outline,
                      title: "Help & Support",
                      onTap: () {},
                    ),

                    _menuTile(
                      icon: Icons.logout,
                      title: "Logout",
                      color: Colors.red,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// SECTION TITLE
class _sectionTitle extends StatelessWidget {
  final String title;

  const _sectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
    );
  }
}

/// MENU TILE
class _menuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color? color;
  final VoidCallback? onTap;

  const _menuTile({
    required this.icon,
    required this.title,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: const Color(0xff6C63FF).withOpacity(.1),
              child: Icon(
                icon,
                color: color ?? const Color(0xff6C63FF),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const Icon(Icons.arrow_forward_ios, size: 16)
          ],
        ),
      ),
    );
  }
}
