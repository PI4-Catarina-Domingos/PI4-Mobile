import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'basededados.dart';

class MeuDrawer extends StatelessWidget {
  const MeuDrawer({super.key});

  void _login(BuildContext context) {
    context.go('/login');
  }


  Future<void> _logout(BuildContext context) async {
    await Basededados().terminarSessao();
    if (!context.mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) => Drawer(
    child: FutureBuilder<Map<String, dynamic>?>(
      future: Basededados().obterUtilizadorAtivo(),
      builder: (context, snapshot) {
        final sessaoAtiva = snapshot.data != null;

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.blue),
              child: Text('Drawer da ficha 6'),
            ),
            ListTile(
              title: const Text('Login'),
              enabled: !sessaoAtiva,
              onTap: sessaoAtiva ? null : () => _login(context),
            ),
            ListTile(
              title: const Text('Logout'),
              enabled: sessaoAtiva,
              onTap: sessaoAtiva ? () => _logout(context) : null,
            ),
            
          ],
        );
      },
    ),
  );
}