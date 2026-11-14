import 'package:flutter/material.dart';

import '../../core/theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin});
  final VoidCallback onLogin;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(text: 'catarina@atelier.pt');
  final password = TextEditingController(text: 'laboratorio');
  bool recovery = false;
  String? error;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void submit() {
    if (recovery) {
      setState(
        () => error =
            'Pedido simulado enviado. Consulte o email de demonstração.',
      );
      return;
    }
    if (!email.text.contains('@') || password.text.isEmpty) {
      setState(
        () => error =
            'Introduza um email válido e a palavra-passe de demonstração.',
      );
      return;
    }
    widget.onLogin();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const Center(child: ToothIcon()),
      title: const Text('Atelier'),
    ),
    body: SafeArea(
      child: PageBody(
        children: [
          const Eyebrow('CATARINA DOMINGOS · LABORATÓRIO'),
          const SizedBox(height: 18),
          const Text(
            'Prótese\ndentária.',
            style: TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Precisão digital e mestria manual, coordenadas num único sistema de produção.',
          ),
          const SizedBox(height: 28),
          Panel(
            title: recovery ? 'Recuperar' : 'Entrar',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Eyebrow('ACCESS / DEMONSTRATION'),
                  const SizedBox(height: 12),
                  const Text('Colaborador · Aplicação móvel'),
                  const SizedBox(height: 18),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    textInputAction: TextInputAction.next,
                  ),
                  if (!recovery) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: password,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Palavra-passe',
                      ),
                      onSubmitted: (_) => submit(),
                    ),
                  ],
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(error!),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: submit,
                    child: Text(recovery ? 'Enviar instruções' : 'Entrar →'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      recovery = !recovery;
                      error = null;
                    }),
                    child: Text(
                      recovery ? 'Voltar ao login' : 'Recuperar palavra-passe',
                    ),
                  ),
                  const Text(
                    'Demonstração local. As alterações são mantidas apenas enquanto a aplicação está aberta.',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
