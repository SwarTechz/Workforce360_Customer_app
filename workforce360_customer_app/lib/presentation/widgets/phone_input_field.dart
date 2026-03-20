import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PhoneInputField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback? onChanged;
  final String? labelText;
  final String? hintText;
  final String? prefixText;
  final Icon? prefixIcon;
  final int? maxLength;
  final bool enabled;

  const PhoneInputField({
    super.key,
    required this.controller,
    this.onChanged,
    this.labelText = "Phone Number",
    this.hintText = "Enter 10-digit number",
    this.prefixText = "",
    this.prefixIcon = const Icon(Icons.phone),
    this.maxLength = 10,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      keyboardType: TextInputType.phone,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: labelText,
        hintText: hintText,
        prefixText: prefixText,
        prefixIcon: prefixIcon != null
            ? Icon(
          prefixIcon?.icon,
          color: enabled
              ? null
              : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38),
        )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5),
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Theme.of(context).colorScheme.primary,
            width: 2,
          ),
        ),
        filled: true,
        fillColor: enabled
            ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.5)
            : Theme.of(context).colorScheme.surface.withValues(alpha: 0.2),
      ),
      maxLength: maxLength,
      onChanged: (_) => onChanged?.call(),
    );
  }
}
