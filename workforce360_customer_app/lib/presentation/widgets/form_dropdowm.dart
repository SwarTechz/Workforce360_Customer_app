import 'package:flutter/material.dart';

class FormDropdown extends StatelessWidget {
  final String labelText;
  final String? value;
  final List<String> items;
  final Function(String?) onChanged;
  final String? Function(String?)? validator;
  final TextStyle? textStyle;

  const FormDropdown({
    super.key,
    required this.labelText,
    required this.value,
    required this.items,
    required this.onChanged,
    this.validator,
    this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      decoration: InputDecoration(
        labelText: labelText,
        border: const OutlineInputBorder(),
      ),
      value: value,
      isExpanded: true,
      items: items
          .map((item) => DropdownMenuItem(
          value: item, child: Text(item, style: textStyle)))
          .toList(),
      onChanged: onChanged,
      validator: validator,
    );
  }
}
