import 'package:flutter/material.dart';
import '../../models/menu_option.dart';

class MenuSectionCard extends StatelessWidget {
  final List<MenuOption> options;

  const MenuSectionCard({super.key, required this.options});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0E0E0).withOpacity(0.5)),
      ),
      child: Column(
        children: List.generate(options.length, (index) {
          final item = options[index];
          return Column(
            children: [
              ListTile(
                onTap: item.onTap,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: item.iconBgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(item.icon, color: item.iconColor, size: 24),
                ),
                title: Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF2D3142),
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: Color(0xFFBDBDBD),
                ),
              ),
              // Last item thappa migatha vatiki divider
              if (index != options.length - 1)
                const Divider(
                  height: 1,
                  indent: 70,
                  endIndent: 16,
                  color: Color(0xFFF1F3F9),
                ),
            ],
          );
        }),
      ),
    );
  }
}
