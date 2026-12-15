// Khối giao diện dùng chung, cùng bảng màu với web.
import 'package:material_ui/material_ui.dart';

const jade = Color(0xff244d3d);
const jadeDeep = Color(0xff17392c);
const mint = Color(0xffe9efe2);
const paper = Color(0xfff8f6ed);
const surface = Color(0xfffffcf3);
const line = Color(0xffb9bdb0);
const muted = Color(0xff44564a);
const success = Color(0xff2f7650);
const warning = Color(0xff9a5b16);

TextStyle serif(double size, {Color color = jadeDeep}) => TextStyle(
  fontFamily: 'Playfair Display',
  fontWeight: FontWeight.w600,
  fontSize: size,
  height: 1.2,
  color: color,
);

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 16});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => FadeIn(child: _box());

  Widget _box() => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 10),
    padding: EdgeInsets.all(padding),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: surface,
      border: const Border(top: BorderSide(color: line)),
    ),
    // Material trong suốt để ListTile, ExpansionTile vẽ hiệu ứng chạm lên khung.
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// Hiện dần và trượt nhẹ lên, như Fade Content của React Bits.
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (context, value, child) => Opacity(
      opacity: value,
      alwaysIncludeSemantics: true,
      child: Transform.translate(
        offset: Offset(0, 10 * (1 - value)),
        child: child,
      ),
    ),
  );
}

class PanelHeading extends StatelessWidget {
  const PanelHeading({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 20, color: jade),
      const SizedBox(width: 8),
      Expanded(
        child: Semantics(header: true, child: Text(title, style: serif(21))),
      ),
      ?trailing,
    ],
  );
}

class PageIntro extends StatelessWidget {
  const PageIntro({
    super.key,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String eyebrow, title, text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: jade),
            const SizedBox(width: 6),
            Text(
              eyebrow,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.3,
                color: jade,
              ),
            ),
          ],
        ),
        const Divider(height: 18),
        Semantics(header: true, child: Text(title, style: serif(34))),
        const SizedBox(height: 4),
        Text(text, style: const TextStyle(color: muted)),
      ],
    ),
  );
}

// Mặt đàn dùng cùng xanh ngọc với khối đầu trang.
/// Mỗi tên nốt một màu nhạt, chữ đậm đặt trên vẫn đọc rõ.
Color noteColor(String name) => switch (name) {
  'Sol' => const Color(0xfff6c2b8),
  'La' => const Color(0xfff9d99a),
  'Đô' => const Color(0xffbfe3b4),
  'Rê' => const Color(0xffb6ddf0),
  'Mi' => const Color(0xffdccbf0),
  _ => const Color(0xffe4e4dc),
};

const board = BoxDecoration(
  gradient: LinearGradient(colors: [jadeDeep, jade, jadeDeep]),
  borderRadius: BorderRadius.all(Radius.circular(14)),
);
const stringColor = Color(0xffe9d9ae);
const gold = Color(0xfff2c35b);
const cream = Color(0xfffff7e5);
