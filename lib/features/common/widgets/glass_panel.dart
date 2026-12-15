import 'dart:ui';
import 'package:flutter/material.dart';

class GlassPanel extends StatelessWidget {
  final Widget child;
  final double radius;
  final bool blur;
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 24,
    this.blur = false,
  });
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final opaque = MediaQuery.highContrastOf(context);
    final shape = BorderRadius.circular(radius);
    final surface = dark ? const Color(0xff1c2532) : Colors.white;
    final pane = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.16 : .9),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            surface.withValues(alpha: opaque ? 1 : .91),
            surface.withValues(alpha: opaque ? 1 : .68),
          ],
        ),
      ),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: const Color(
              0xff102945,
            ).withValues(alpha: dark ? 0.16 : .055),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: blur && !opaque
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: pane,
              )
            : pane,
      ),
    );
  }
}
