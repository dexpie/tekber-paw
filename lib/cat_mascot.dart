import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A small PawMap companion; motion follows the device accessibility setting.
class CatMascot extends StatefulWidget {
  const CatMascot({super.key, this.size = 96, this.animate = true});
  final double size;
  final bool animate;
  @override
  State<CatMascot> createState() => _CatMascotState();
}

class _CatMascotState extends State<CatMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(CatMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion();
  }

  void _updateMotion() {
    if (widget.animate && !MediaQuery.disableAnimationsOf(context)) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _CatPainter(math.sin(_controller.value * math.pi * 2)),
      ),
    ),
  );
}

class _CatPainter extends CustomPainter {
  _CatPainter(this.motion);
  final double motion;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final dark = Paint()..color = const Color(0xff285f55);
    final sage = Paint()..color = const Color(0xffa8c9b5);
    final cream = Paint()..color = const Color(0xfffff9ec);
    final honey = Paint()..color = const Color(0xfff1c66d);
    final line = Paint()
      ..color = const Color(0xff285f55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(
      const Rect.fromLTWH(15, 87, 70, 6),
      Paint()..color = const Color(0x1f285f55),
    );
    final tail = Path()
      ..moveTo(72, 79)
      ..cubicTo(100, 87, 94, 51 + motion * 4, 82, 53 + motion * 4);
    canvas.drawPath(
      tail,
      Paint()
        ..color = const Color(0xff285f55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, 48, 58, 40),
        const Radius.circular(22),
      ),
      sage,
    );
    canvas.drawOval(const Rect.fromLTWH(30, 64, 42, 24), cream);
    canvas.save();
    canvas.translate(0, motion * 1.3);
    final head = Path()
      ..moveTo(18, 34)
      ..lineTo(20, 12)
      ..lineTo(35, 19)
      ..quadraticBezierTo(51, 13, 65, 19)
      ..lineTo(79, 12)
      ..lineTo(81, 34)
      ..quadraticBezierTo(83, 57, 50, 59)
      ..quadraticBezierTo(17, 57, 18, 34)
      ..close();
    canvas.drawPath(head, dark);
    final face = Path()
      ..moveTo(23, 34)
      ..lineTo(24, 20)
      ..lineTo(35, 25)
      ..quadraticBezierTo(51, 19, 65, 25)
      ..lineTo(75, 20)
      ..lineTo(77, 34)
      ..quadraticBezierTo(78, 53, 50, 54)
      ..quadraticBezierTo(22, 53, 23, 34)
      ..close();
    canvas.drawPath(face, sage);
    canvas.drawCircle(const Offset(39, 37), 2.2, dark);
    canvas.drawCircle(const Offset(61, 37), 2.2, dark);
    canvas.drawOval(const Rect.fromLTWH(47, 42, 6, 4), honey);
    canvas.drawLine(const Offset(50, 46), const Offset(50, 48), line);
    canvas.drawLine(const Offset(50, 48), const Offset(47, 50), line);
    canvas.drawLine(const Offset(50, 48), const Offset(53, 50), line);
    canvas.drawLine(const Offset(29, 43), const Offset(18, 41), line);
    canvas.drawLine(const Offset(29, 47), const Offset(18, 48), line);
    canvas.drawLine(const Offset(71, 43), const Offset(82, 41), line);
    canvas.drawLine(const Offset(71, 47), const Offset(82, 48), line);
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CatPainter oldDelegate) =>
      oldDelegate.motion != motion;
}
