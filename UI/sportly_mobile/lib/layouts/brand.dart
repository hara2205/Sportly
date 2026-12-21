import 'package:material_ui/material_ui.dart';

const navy = Color(0xff10283a),
    teal = Color(0xff007967),
    mint = Color(0xff92f1c6);

class SportlyHeader extends StatelessWidget {
  const SportlyHeader({super.key});
  @override
  Widget build(BuildContext context) => Container(
    color: navy,
    height: 132,
    child: Stack(
      children: [
        Positioned(
          right: -12,
          top: -12,
          child: Transform.rotate(
            angle: -.33,
            child: CustomPaint(size: const Size(133, 175), painter: _Court()),
          ),
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sports_tennis, color: mint, size: 30),
                SizedBox(width: 8),
                Text(
                  'Sportly',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Court extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xff48a697);
    c.drawRect(const Rect.fromLTWH(4, 2, 110, 169), p);
    c.drawRect(const Rect.fromLTWH(16, 32, 86, 107), p);
    c.drawLine(const Offset(59, 32), const Offset(59, 139), p);
    c.drawLine(const Offset(4, 85), const Offset(114, 85), p);
    c.drawCircle(const Offset(34, 61), 9, Paint()..color = mint);
  }

  @override
  bool shouldRepaint(_Court old) => false;
}
