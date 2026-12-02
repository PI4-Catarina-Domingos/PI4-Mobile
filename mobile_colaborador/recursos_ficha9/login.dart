import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'drawer.dart';
import 'basededados.dart';

class PaginaLogin extends StatefulWidget {
  const PaginaLogin({super.key, required this.titulo});

  final String titulo;

  @override
  State<PaginaLogin> createState() => _PaginaLoginState();
}

class _PaginaLoginState extends State<PaginaLogin> {
  late final TextEditingController _controladorlogin;
  late final TextEditingController _controladorpassword;

  @override
  void initState() {
    super.initState();
    _controladorlogin = TextEditingController();
    _controladorpassword = TextEditingController();
  }

  @override
  void dispose() {
    _controladorlogin.dispose();
    _controladorpassword.dispose();
    super.dispose();
  }

  Future<void> _validarLogin() async {
    bool utilizadorValido;
    try {
      utilizadorValido = await Basededados().validarUtilizador(
        _controladorlogin.text,
        _controladorpassword.text,
      );
    } catch (e) {
      // DEBUG temporário -- mostra o erro real, em vez do texto fixo,
      // só para diagnosticar. Depois de resolvido, volta a pôr a
      // mensagem genérica de "sem ligação à internet".
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro real: $e')),
      );
      return;
    }

    if (!mounted) return;

    if (utilizadorValido) {
      context.go('/');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Login ou password incorretos.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      drawer: const MeuDrawer(),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _controladorlogin,
              decoration: const InputDecoration(labelText: 'Login'),
            ),
            TextField(
              controller: _controladorpassword,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            ElevatedButton(
              onPressed: _validarLogin,
              child: const Text('Entrar'),
            ),
          ],
        ),
      ),
    );
  }
}
