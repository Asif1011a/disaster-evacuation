import 'package:material_ui/material_ui.dart';

/// The SafeEvac mark: a map pin whose middle is a way up and out. The app icon uses the same shape, drawn
/// by tool/icon.py.
class Logo extends StatelessWidget {
  const Logo({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'SafeEvac',
    child: CustomPaint(size: Size.square(size), painter: const _Mark()),
  );
}

class _Mark extends CustomPainter {
  const _Mark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, 100, 100, const Radius.circular(26)),
      Paint()..color = const Color(0xFF1F5EFF),
    );
    final pin = Path()
      ..moveTo(50, 84)
      ..cubicTo(41, 73, 25, 59, 25, 42)
      ..arcToPoint(const Offset(75, 42), radius: const Radius.circular(25))
      ..cubicTo(75, 59, 59, 73, 50, 84)
      ..close();
    canvas.drawPath(pin, Paint()..color = Colors.white);
    canvas.drawPath(
      Path()
        ..moveTo(50, 55)
        ..lineTo(50, 31)
        ..moveTo(39, 41.5)
        ..lineTo(50, 30.5)
        ..lineTo(61, 41.5),
      Paint()
        ..color = const Color(0xFF12A150)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Mark old) => false;
}
