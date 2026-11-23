import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'ficha8/login_page.dart';

void main() {
  runApp(const Ficha8App());
}

class Ficha8App extends StatelessWidget {
  const Ficha8App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aesthetics Design Lab — ADM',
      debugShowCheckedModeBanner: false,
      theme: atelierTheme(),
      home: const Ficha8LoginPage(),
    );
  }
}
