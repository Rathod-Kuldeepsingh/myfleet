import 'package:flutter/material.dart';

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double padding;
  final double borderRadius;

  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 20,
    this.padding = 10,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(icon, size: size, color: color),
    );
  }
}
