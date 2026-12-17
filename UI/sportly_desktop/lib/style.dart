import 'package:material_ui/material_ui.dart';

const navy = Color(0xff10283a),
    teal = Color(0xff007967),
    mint = Color(0xff92f1c6),
    canvas = Color(0xfff3f6f8),
    line = Color(0xffdce5e9),
    muted = Color(0xff54697a),
    red = Color(0xffac343b);
const headline = TextStyle(
  color: navy,
  fontSize: 29,
  fontWeight: FontWeight.w700,
  letterSpacing: -.8,
);
const sub = TextStyle(color: muted, fontSize: 14);
const section = TextStyle(
  color: navy,
  fontSize: 18,
  fontWeight: FontWeight.w700,
);
BoxDecoration panel({Color color = Colors.white}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: line),
);

class Brand extends StatelessWidget {
  const Brand({super.key, this.dark = false});
  final bool dark;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: mint,
          borderRadius: BorderRadius.circular(11),
        ),
        child: const Icon(Icons.sports_tennis_rounded, color: navy, size: 25),
      ),
      const SizedBox(width: 10),
      Text(
        'Sportly',
        style: headline.copyWith(
          color: dark ? Colors.white : navy,
          fontSize: 26,
        ),
      ),
    ],
  );
}
