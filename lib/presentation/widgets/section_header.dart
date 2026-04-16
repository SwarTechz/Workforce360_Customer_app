import 'package:flutter/material.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;

  const SectionHeader({
    super.key,
    required this.title,
    this.fontSize = 18,
    this.fontWeight = FontWeight.w500,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    // Use the app theme's titleMedium (fallback if null) and apply overrides.
    final baseStyle = Theme.of(context).textTheme.titleMedium ??
        TextStyle(fontSize: fontSize, fontWeight: fontWeight);

    return Text(
      title,
      style: baseStyle.copyWith(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color ?? baseStyle.color,
      ),
    );
  }
}
