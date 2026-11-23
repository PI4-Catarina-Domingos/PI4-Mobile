import 'package:flutter/material.dart';

const ink = Color(0xff111111);
const gold = Color(0xffb89b5e);
const logoGold = Color(0xffc09700);
const logoHighlight = Color(0xffeac026);
const accentDark = Color(0xff493b20);
const ivory = Color(0xfff5f3ee);
const line = Color(0xffe2ded5);
const muted = Color(0xff696762);
const surface = Color(0xffffffff);
const danger = Color(0xffa9433d);

ThemeData atelierTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: 'Manrope',
  scaffoldBackgroundColor: ivory,
  colorScheme: const ColorScheme.light(
    primary: accentDark,
    onPrimary: Colors.white,
    secondary: logoGold,
    onSecondary: ink,
    surface: surface,
    onSurface: ink,
    error: danger,
    surfaceContainerLowest: ivory,
  ),
  textTheme: const TextTheme(
    bodyLarge: TextStyle(color: ink, height: 1.45),
    bodyMedium: TextStyle(color: ink, height: 1.45),
    bodySmall: TextStyle(color: muted, height: 1.4),
    titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w800),
    titleMedium: TextStyle(color: ink, fontWeight: FontWeight.w700),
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
      minimumSize: const Size(48, 52),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      textStyle: const TextStyle(fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: ink,
      minimumSize: const Size(48, 48),
      side: const BorderSide(color: line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: accentDark, width: 2),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: danger),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: danger, width: 2),
    ),
    labelStyle: const TextStyle(color: muted),
    floatingLabelStyle: const TextStyle(color: accentDark),
    errorStyle: const TextStyle(color: danger, fontWeight: FontWeight.w600),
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
      fontSize: 10,
      letterSpacing: 1,
      color: accentDark,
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
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: line),
    ),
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
  );
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _GridPainter(),
    child: ListView(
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
