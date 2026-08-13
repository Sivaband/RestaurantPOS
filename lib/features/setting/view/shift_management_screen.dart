import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/shift_model.dart';
import '../viewmodels/shifts_view_model.dart';

class ShiftManagementScreen extends ConsumerStatefulWidget {
  const ShiftManagementScreen({super.key});

  @override
  ConsumerState<ShiftManagementScreen> createState() => _ShiftManagementScreenState();
}

class _ShiftManagementScreenState extends ConsumerState<ShiftManagementScreen> {
  final List<Map<String, dynamic>> _colors = [
    {'name': 'Purple', 'hex': '#6A5EFF'},
    {'name': 'Blue', 'hex': '#2563EB'},
    {'name': 'Green', 'hex': '#10B981'},
    {'name': 'Orange', 'hex': '#F59E0B'},
    {'name': 'Red', 'hex': '#EF4444'},
    {'name': 'Pink', 'hex': '#EC4899'},
  ];

  final List<Map<String, dynamic>> _icons = [
    {'name': 'Sun / Morning', 'icon': Icons.wb_sunny_outlined, 'key': 'morning'},
    {'name': 'Noon / Lunch', 'icon': Icons.light_mode_outlined, 'key': 'lunch'},
    {'name': 'Sunset / Afternoon', 'icon': Icons.wb_twilight_outlined, 'key': 'afternoon'},
    {'name': 'Night / Dinner', 'icon': Icons.nights_stay_outlined, 'key': 'night'},
    {'name': 'Clock / Standard', 'icon': Icons.schedule, 'key': 'clock'},
  ];

  @override
  Widget build(BuildContext context) {
    final shifts = ref.watch(shiftsProvider);
    final viewModel = ref.read(shiftsProvider.notifier);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FB),
      appBar: AppBar(
        title: const Text(
          "Shift Management",
          style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
        ),
        backgroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : shifts.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: shifts.length,
                  itemBuilder: (context, index) {
                    final shift = shifts[index];
                    return _buildShiftCard(shift);
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditDialog(null),
        backgroundColor: const Color(0xFF6A5EFF),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Add Shift", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF0FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.schedule,
              size: 64,
              color: Color(0xFF6A5EFF),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "No Shifts Defined Yet",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1E293B)),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              "Add morning, afternoon, and evening slots to restrict your menu dynamically.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShiftCard(ShiftModel shift) {
    final hexColor = shift.color ?? '#6A5EFF';
    final parsedColor = Color(int.parse(hexColor.replaceFirst('#', '0xFF')));
    
    IconData shiftIcon = Icons.schedule;
    for (final iconOpt in _icons) {
      if (iconOpt['key'] == shift.icon) {
        shiftIcon = iconOpt['icon'];
        break;
      }
    }

    final isActive = shift.status == 'Active';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: parsedColor, width: 6)),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: parsedColor.withOpacity(0.1),
                child: Icon(shiftIcon, color: parsedColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          shift.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isActive ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            shift.status,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isActive ? Colors.green[800] : Colors.red[800],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "${shift.startTime} - ${shift.endTime}",
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "Display Order: ${shift.displayOrder}",
                      style: const TextStyle(color: Colors.black54, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, color: Colors.grey, size: 20),
                    onPressed: () => _showAddEditDialog(shift),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                    onPressed: () => _confirmDelete(shift.id),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(String shiftId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Shift"),
        content: const Text("Are you sure you want to remove this shift? Items mapped to this shift will lose their association."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await ref.read(shiftsProvider.notifier).deleteShift(shiftId);
                if (mounted) Navigator.pop(context);
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Error: $e"), backgroundColor: Colors.redAccent),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showAddEditDialog(ShiftModel? editingShift) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: editingShift?.name ?? '');
    final orderController = TextEditingController(text: editingShift?.displayOrder.toString() ?? '0');
    
    String startTime = editingShift?.startTime ?? '06:00 AM';
    String endTime = editingShift?.endTime ?? '11:00 AM';
    String status = editingShift?.status ?? 'Active';
    String selectedColorHex = editingShift?.color ?? _colors.first['hex'];
    String selectedIconKey = editingShift?.icon ?? _icons.first['key'];

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            
            Future<void> pickTime(bool isStart) async {
              final initialTime = isStart 
                  ? _parseTimeStr(startTime)
                  : _parseTimeStr(endTime);
                  
              final picked = await showTimePicker(
                context: context,
                initialTime: initialTime,
              );
              if (picked != null) {
                setDialogState(() {
                  if (isStart) {
                    startTime = _formatTimeOfDay(picked);
                  } else {
                    endTime = _formatTimeOfDay(picked);
                  }
                });
              }
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(editingShift == null ? "Add Shift" : "Edit Shift", style: const TextStyle(fontWeight: FontWeight.bold)),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: "Shift Name",
                          hintText: "e.g., Morning",
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => value == null || value.trim().isEmpty ? "Name is required" : null,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => pickTime(true),
                              child: Text("Starts: $startTime"),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => pickTime(false),
                              child: Text("Ends: $endTime"),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: orderController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: "Display Order",
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => int.tryParse(value ?? '') == null ? "Must be an integer" : null,
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: status,
                        decoration: const InputDecoration(
                          labelText: "Status",
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: "Active", child: Text("Active")),
                          DropdownMenuItem(value: "Inactive", child: Text("Inactive")),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => status = val);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      const Text("Color Theme", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: _colors.map((c) {
                          final isSelected = c['hex'] == selectedColorHex;
                          final parsedColor = Color(int.parse(c['hex'].replaceFirst('#', '0xFF')));
                          return GestureDetector(
                            onTap: () => setDialogState(() => selectedColorHex = c['hex']),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: parsedColor,
                                shape: BoxShape.circle,
                                border: isSelected 
                                    ? Border.all(color: Colors.black, width: 2)
                                    : null,
                              ),
                              child: isSelected 
                                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      const Text("Icon", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: selectedIconKey,
                        decoration: const InputDecoration(border: OutlineInputBorder()),
                        items: _icons.map((i) {
                          return DropdownMenuItem<String>(
                            value: i['key'],
                            child: Row(
                              children: [
                                Icon(i['icon'], color: Colors.grey[700]),
                                const SizedBox(width: 8),
                                Text(i['name']),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedIconKey = val);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (formKey.currentState!.validate()) {
                      final newShift = ShiftModel(
                        id: editingShift?.id ?? '',
                        shopId: editingShift?.shopId ?? '',
                        name: nameController.text.trim(),
                        startTime: startTime,
                        endTime: endTime,
                        displayOrder: int.parse(orderController.text),
                        status: status,
                        color: selectedColorHex,
                        icon: selectedIconKey,
                      );

                      try {
                        if (editingShift == null) {
                          await ref.read(shiftsProvider.notifier).addShift(newShift);
                        } else {
                          await ref.read(shiftsProvider.notifier).updateShift(newShift);
                        }
                        if (context.mounted) Navigator.pop(dialogContext);
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Failed to save shift: $e"), backgroundColor: Colors.redAccent),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A5EFF)),
                  child: const Text("Save", style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  TimeOfDay _parseTimeStr(String timeStr) {
    timeStr = timeStr.trim().toUpperCase();
    final ampmRegex = RegExp(r'^(\d+):(\d+)\s*(AM|PM)$');
    if (ampmRegex.hasMatch(timeStr)) {
      final match = ampmRegex.firstMatch(timeStr)!;
      int hour = int.parse(match.group(1)!);
      final minute = int.parse(match.group(2)!);
      final ampm = match.group(3)!;
      if (ampm == 'PM' && hour < 12) hour += 12;
      if (ampm == 'AM' && hour == 12) hour = 0;
      return TimeOfDay(hour: hour, minute: minute);
    }
    return const TimeOfDay(hour: 6, minute: 0);
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final min = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return "${hour.toString().padLeft(2, '0')}:$min $period";
  }
}
