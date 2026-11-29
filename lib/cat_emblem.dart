import 'package:flutter/material.dart';

class CatEmblem extends StatelessWidget {
  const CatEmblem({
    super.key,
    this.size = 28,
    this.color = const Color(0xff28685e),
  });
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: CatEmblemPainter(color: color),
  );
}

/// A code-native cat mark shared by the launcher and in-app navigation.
class CatEmblemPainter extends CustomPainter {
  const CatEmblemPainter({this.color = const Color(0xff28685e)});
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final body = Paint()..color = color;
    final head = Path()
      ..moveTo(13, 42)
      ..lineTo(15, 15)
      ..quadraticBezierTo(16, 11, 20, 14)
      ..lineTo(35, 25)
      ..quadraticBezierTo(50, 20, 65, 25)
      ..lineTo(80, 14)
      ..quadraticBezierTo(84, 11, 85, 15)
      ..lineTo(87, 42)
      ..cubicTo(94, 70, 78, 85, 50, 86)
      ..cubicTo(22, 85, 6, 70, 13, 42)
      ..close();
    canvas.drawPath(head, body);
    final eye = Paint()..color = const Color(0xfff7faf7);
    canvas.drawCircle(const Offset(34, 51), 4, eye);
    canvas.drawCircle(const Offset(66, 51), 4, eye);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(45, 61, 10, 6),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xfff1c66d),
    );
    final whisker = Paint()
      ..color = const Color(0xfff7faf7)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(22, 61), const Offset(11, 58), whisker);
    canvas.drawLine(const Offset(22, 66), const Offset(11, 69), whisker);
    canvas.drawLine(const Offset(78, 61), const Offset(89, 58), whisker);
    canvas.drawLine(const Offset(78, 66), const Offset(89, 69), whisker);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CatEmblemPainter oldDelegate) =>
      oldDelegate.color != color;
}
