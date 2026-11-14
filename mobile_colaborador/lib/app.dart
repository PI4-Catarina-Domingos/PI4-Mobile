import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'data/demo_data.dart';
import 'features/auth/login_page.dart';
import 'features/workspace/workspace.dart';

class CollaboratorApp extends StatefulWidget {
  const CollaboratorApp({super.key});
  @override
  State<CollaboratorApp> createState() => _CollaboratorAppState();
}

class _CollaboratorAppState extends State<CollaboratorApp> {
  bool loggedIn = false;
  final works = createDemoWorks();
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Atelier · Colaborador',
    theme: atelierTheme(),
    home: loggedIn
        ? Workspace(
            works: works,
            onLogout: () => setState(() => loggedIn = false),
          )
        : LoginPage(onLogin: () => setState(() => loggedIn = true)),
  );
}
