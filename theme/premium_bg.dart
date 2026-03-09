import 'package:flutter/material.dart';
import 'nepogram_theme.dart';

class PremiumBackground extends StatelessWidget {
  final Widget child;
  const PremiumBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.8, -0.9),
          radius: 1.2,
          colors: [
            NepoGramTheme.igPurple.withValues(alpha: 0.28),
            NepoGramTheme.bg,
          ],
        ),
      ),
      child: child,
    );
  }
}
