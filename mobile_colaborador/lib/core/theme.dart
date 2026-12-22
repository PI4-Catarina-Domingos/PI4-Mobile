import 'package:flutter/material.dart';

const ink = Color(0xff090909);
const gold = Color(0xffbba17c);
const accentText = Color(0xff493b20);
const ivory = Color(0xfff4f0e7);
const line = Color(0xffe2ded5);
const muted = Color(0xff696762);
ThemeData atelierTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Manrope',
  scaffoldBackgroundColor: ivory,
  colorScheme: const ColorScheme.light(
    primary: ink,
    onPrimary: Colors.white,
    secondary: gold,
    surface: ivory,
    onSurface: ink,
    error: Color(0xffa9433d),
  ),
  navigationBarTheme: const NavigationBarThemeData(
    height: 70,
    backgroundColor: Colors.white,
    indicatorColor: Color(0xffe6d3b5),
    labelTextStyle: WidgetStatePropertyAll(
      TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ink),
    ),
  ),
  progressIndicatorTheme: const ProgressIndicatorThemeData(color: accentText),
  textTheme: const TextTheme(
    headlineMedium: TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.1,
      color: ink,
    ),
    headlineSmall: TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.6,
      color: ink,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: ink,
    ),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: ink,
    foregroundColor: Colors.white,
    toolbarHeight: 64,
    centerTitle: false,
  ),
  dividerTheme: const DividerThemeData(color: line),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: ink,
      foregroundColor: Colors.white,
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: ink,
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderSide: BorderSide(color: line)),
  ),
);

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'IBM Plex Mono',
      fontSize: 12,
      letterSpacing: 1,
      color: accentText,
      fontWeight: FontWeight.w600,
    ),
  );
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final paused = text == 'Em pausa';
    final done =
        text == 'Concluído' ||
        text == 'Concluída' ||
        text == 'Disponível' ||
        text == 'Sessão ativa';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: paused
            ? const Color(0xffeeebf1)
            : done
            ? const Color(0xffe6f1e9)
            : const Color(0xfff1ebdf),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: paused
              ? const Color(0xff655d70)
              : done
              ? const Color(0xff356c50)
              : const Color(0xff493b20),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: Colors.white,
      shape: Border.all(color: line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(15),
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const Divider(height: 1),
          child,
        ],
      ),
    ),
  );
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GridPainter(),
    child: ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(15, 18, 15, 28),
      children: children,
    ),
  );
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x05111111);
    for (double x = 0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LaboratoryMark extends StatelessWidget {
  const LaboratoryMark({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: ColoredBox(
      color: ivory,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Image.asset(
          'assets/brand/laboratory_logo.png',
          width: 40,
          semanticLabel: 'Laboratório Catarina Domingos',
        ),
      ),
    ),
  );
}

class ToothIcon extends StatelessWidget {
  const ToothIcon({super.key, this.color = gold});
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 24,
    height: 24,
    child: CustomPaint(painter: _ToothPainter(color)),
  );
}

class _ToothPainter extends CustomPainter {
  _ToothPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    // Original tooth path from the Figma Make Icon component, 24 x 24.
    final p = Path()
      ..moveTo(12, 3)
      ..cubicTo(10, 1, 5, 2, 4, 6)
      ..cubicTo(3, 10, 6, 11, 6, 15)
      ..cubicTo(6, 18, 7, 21, 9, 21)
      ..cubicTo(11, 21, 10, 15, 12, 15)
      ..cubicTo(14, 15, 13, 21, 15, 21)
      ..cubicTo(17, 21, 18, 18, 18, 15)
      ..cubicTo(18, 11, 21, 10, 20, 6)
      ..cubicTo(19, 2, 14, 1, 12, 3)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ToothPainter oldDelegate) =>
      color != oldDelegate.color;
}

class SurfaceTile extends StatelessWidget {
  const SurfaceTile({
    super.key,
    this.contentPadding,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });
  final EdgeInsetsGeometry? contentPadding;
  final Widget? leading, title, subtitle, trailing;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: ListTile(
      contentPadding: contentPadding,
      leading: leading,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
    ),
  );
}
