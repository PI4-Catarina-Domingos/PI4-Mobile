import 'dart:async';

import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'core/router/app_router.dart';
import 'features/auth/application/auth_controller.dart';

class Pi4MobileApp extends StatefulWidget {
  const Pi4MobileApp({super.key, required this.controller});
  final AuthController controller;

  @override
  State<Pi4MobileApp> createState() => _Pi4MobileAppState();
}

class _Pi4MobileAppState extends State<Pi4MobileApp>
    with WidgetsBindingObserver {
  late final router = createAppRouter(widget.controller);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(widget.controller.restore());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.controller.status == AuthStatus.authenticated) {
      unawaited(widget.controller.restore());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    router.dispose();
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    debugShowCheckedModeBanner: false,
    title: 'Laboratório Catarina Domingos',
    theme: atelierTheme(),
    routerConfig: router,
  );
}
