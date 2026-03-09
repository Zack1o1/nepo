import 'package:flutter/material.dart';
import '../theme/nepogram_theme.dart';

class GradientAvatar extends StatelessWidget {
  final double radius;
  final ImageProvider? image;
  final VoidCallback? onTap;

  const GradientAvatar({
    super.key,
    required this.radius,
    this.image,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = radius;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: r * 2,
        height: r * 2,
        padding: const EdgeInsets.all(2.2),
        decoration: BoxDecoration(
          gradient: NepoGramTheme.accentGradient,
          shape: BoxShape.circle,
        ),
        child: CircleAvatar(
          backgroundColor: NepoGramTheme.card,
          backgroundImage: image,
          child: image == null
              ? Icon(Icons.person, color: NepoGramTheme.textSoft, size: r)
              : null,
        ),
      ),
    );
  }
}
