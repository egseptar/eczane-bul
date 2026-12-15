import 'package:flutter/material.dart';

/// Simgeler aynı 24 birimlik ızgarayı ve yuvarlak çizgi uçlarını kullanır.
class HealthIcon extends StatelessWidget {
  final bool pharmacy;
  final bool duty;
  final Color color;
  final double size;
  const HealthIcon({
    super.key,
    required this.pharmacy,
    this.duty = false,
    required this.color,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _Symbol(pharmacy, duty, color),
  );
}

class _Symbol extends CustomPainter {
  final bool pharmacy;
  final bool duty;
  final Color color;
  const _Symbol(this.pharmacy, this.duty, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final ink = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (pharmacy && duty) {
      canvas.drawCircle(const Offset(12, 13), 8.5, ink);
      canvas.drawPath(
        Path()
          ..moveTo(12, 8)
          ..lineTo(12, 13)
          ..lineTo(15, 15)
          ..moveTo(3, 6)
          ..lineTo(6, 3)
          ..moveTo(18, 3)
          ..lineTo(21, 6),
        ink,
      );
    } else if (pharmacy) {
      canvas.translate(12, 12);
      canvas.rotate(-0.785398);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-10, -5, 20, 10),
          const Radius.circular(5),
        ),
        ink,
      );
      canvas.drawLine(const Offset(0, -5), const Offset(0, 5), ink);
      canvas.drawLine(const Offset(3, -2), const Offset(5, -2), ink);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(6, 2, 12, 20),
          const Radius.circular(2),
        ),
        ink,
      );
      canvas.drawPath(
        Path()
          ..moveTo(6, 9)
          ..lineTo(2, 10)
          ..lineTo(2, 21)
          ..lineTo(22, 21)
          ..lineTo(22, 10)
          ..lineTo(18, 9)
          ..moveTo(10, 8)
          ..lineTo(14, 8)
          ..moveTo(12, 6)
          ..lineTo(12, 10)
          ..moveTo(10, 21)
          ..lineTo(10, 16)
          ..lineTo(14, 16)
          ..lineTo(14, 21),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_Symbol old) =>
      old.pharmacy != pharmacy || old.duty != duty || old.color != color;
}
