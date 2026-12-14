import 'package:flutter/material.dart';

/// Ultra-lightweight vector sprites (< 4 KB total, zero PNG bloat)
/// Styled after the openqris.id Navy Blue (#002B6B) & Vibrant Orange (#FF6B00) Otter mascot.

class OtterSprite extends StatelessWidget {
  final double size;
  const OtterSprite({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _OtterPainter());
}

class _OtterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final navy = Paint()..color = const Color(0xFF002B6B);
    final navyDark = Paint()..color = const Color(0xFF001B44);
    final white = Paint()..color = Colors.white;
    final orange = Paint()..color = const Color(0xFFFF6B00);
    final whisker = Paint()
      ..color = const Color(0xFF002B6B)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    // Rounded navy ears
    canvas.drawCircle(Offset(w * 0.22, h * 0.36), w * 0.11, navy);
    canvas.drawCircle(Offset(w * 0.78, h * 0.36), w * 0.11, navy);
    canvas.drawCircle(Offset(w * 0.22, h * 0.36), w * 0.05, white);
    canvas.drawCircle(Offset(w * 0.78, h * 0.36), w * 0.05, white);

    // Wide navy otter head
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 0.72, height: h * 0.6),
      navy,
    );

    // White cap with navy brim & orange badge
    final capRect = Rect.fromCenter(center: Offset(w * 0.5, h * 0.28), width: w * 0.56, height: h * 0.34);
    canvas.drawArc(capRect, 3.14159, 3.14159, true, white);
    canvas.drawArc(
      capRect,
      3.14159,
      3.14159,
      false,
      Paint()
        ..color = const Color(0xFF002B6B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    // Cap visor
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.54, h * 0.33), width: w * 0.58, height: h * 0.08),
        const Radius.circular(6),
      ),
      white,
    );
    // Orange QR-style emblem on cap
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.5, h * 0.22), width: w * 0.12, height: h * 0.1),
        const Radius.circular(2),
      ),
      orange,
    );

    // Crisp white muzzle
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.68), width: w * 0.5, height: h * 0.34),
      white,
    );

    // Bright eyes with white highlight
    canvas.drawCircle(Offset(w * 0.36, h * 0.52), w * 0.055, navyDark);
    canvas.drawCircle(Offset(w * 0.64, h * 0.52), w * 0.055, navyDark);
    canvas.drawCircle(Offset(w * 0.345, h * 0.505), w * 0.02, white);
    canvas.drawCircle(Offset(w * 0.625, h * 0.505), w * 0.02, white);

    // Cute navy nose
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.61), width: w * 0.14, height: h * 0.09),
      navyDark,
    );

    // Whiskers
    canvas.drawLine(Offset(w * 0.12, h * 0.62), Offset(w * 0.28, h * 0.65), whisker);
    canvas.drawLine(Offset(w * 0.12, h * 0.71), Offset(w * 0.28, h * 0.69), whisker);
    canvas.drawLine(Offset(w * 0.88, h * 0.62), Offset(w * 0.72, h * 0.65), whisker);
    canvas.drawLine(Offset(w * 0.88, h * 0.71), Offset(w * 0.72, h * 0.69), whisker);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BearSprite extends StatelessWidget {
  final double size;
  const BearSprite({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _BearPainter());
}

class _BearPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final orange = Paint()..color = const Color(0xFFFF6B00);
    final muzzle = Paint()..color = const Color(0xFFFFE0B2);
    final dark = Paint()..color = const Color(0xFF002B6B);

    // Ears
    canvas.drawCircle(Offset(w * 0.24, h * 0.26), w * 0.14, orange);
    canvas.drawCircle(Offset(w * 0.76, h * 0.26), w * 0.14, orange);

    // Head
    canvas.drawCircle(Offset(w * 0.5, h * 0.54), w * 0.34, orange);

    // Muzzle
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.62), width: w * 0.28, height: h * 0.2),
      muzzle,
    );

    // Eyes & nose
    canvas.drawCircle(Offset(w * 0.37, h * 0.48), w * 0.045, dark);
    canvas.drawCircle(Offset(w * 0.63, h * 0.48), w * 0.045, dark);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 0.12, height: h * 0.08),
      dark,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class WaterRippleSprite extends StatelessWidget {
  final double size;
  const WaterRippleSprite({super.key, this.size = 52});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _WaterRipplePainter());
}

class _WaterRipplePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final ringOuter = Paint()
      ..color = const Color(0xFF002B6B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final ringInner = Paint()
      ..color = const Color(0xFFFF6B00)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 0.72, height: h * 0.32),
      ringOuter,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.58), width: w * 0.4, height: h * 0.16),
      ringInner,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CrosshairSprite extends StatelessWidget {
  final double size;
  final Color color;
  const CrosshairSprite({super.key, this.size = 88, this.color = Colors.white});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _CrosshairPainter(color));
}

class _CrosshairPainter extends CustomPainter {
  final Color color;
  _CrosshairPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    canvas.drawCircle(Offset(w / 2, h / 2), w * 0.36, stroke);
    canvas.drawLine(Offset(w / 2, h * 0.05), Offset(w / 2, h * 0.28), stroke);
    canvas.drawLine(Offset(w / 2, h * 0.72), Offset(w / 2, h * 0.95), stroke);
    canvas.drawLine(Offset(w * 0.05, h / 2), Offset(w * 0.28, h / 2), stroke);
    canvas.drawLine(Offset(w * 0.72, h / 2), Offset(w * 0.95, h / 2), stroke);
    canvas.drawCircle(Offset(w / 2, h / 2), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _CrosshairPainter old) => old.color != color;
}
