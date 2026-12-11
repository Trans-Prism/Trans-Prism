import 'package:flutter/material.dart';

/// 无边框填充式输入框
class DrugFilledField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputType? keyboardType;
  final bool isDark;

  const DrugFilledField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: isDark ? const Color(0xFFEDEDF0) : const Color(0xFF333333),
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade500,
        ),
        hintText: hint,
        hintStyle: TextStyle(
          fontSize: 16,
          color: Colors.grey.shade300,
        ),
        filled: true,
        fillColor: isDark ? const Color(0xFF24242C) : Colors.grey.shade100,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFF5A9B8), width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }
}

/// 规格换算表的一行：规格单位（如「针」）+ 折合多少个剂量单位（如 5）
class ConversionEntry {
  final TextEditingController unit;
  final TextEditingController factor;

  ConversionEntry(String u, String f)
      : unit = TextEditingController(text: u),
        factor = TextEditingController(text: f);

  void dispose() {
    unit.dispose();
    factor.dispose();
  }
}
