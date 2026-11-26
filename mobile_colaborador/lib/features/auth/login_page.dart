import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'auth_session.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.onLogin, required this.demoMode});

  final Future<void> Function(String email, String password) onLogin;
  final bool demoMode;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController email;
  late final TextEditingController password;
  bool recovery = false;
  bool submitting = false;
  String? error;

  @override
  void initState() {
    super.initState();
    email = TextEditingController(
      text: widget.demoMode ? 'catarina@atelier.pt' : '',
    );
    password = TextEditingController(
      text: widget.demoMode ? 'laboratorio' : '',
    );
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (submitting) return;
    if (recovery) {
      setState(
        () => error =
            'Pedido simulado enviado. Consulte o email de demonstração.',
      );
      return;
    }
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      await widget.onLogin(email.text.trim(), password.text);
    } on AuthException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } on Object {
      if (mounted) {
        setState(
          () => error = 'Não foi possível iniciar sessão. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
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
                  Eyebrow(
                    widget.demoMode
                        ? 'ACCESS / DEMONSTRATION'
                        : 'ACCESS / PI4 API',
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.demoMode
                        ? 'Colaborador · Aplicação móvel'
                        : 'Colaborador · Sessão autenticada pela API PI4',
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: email,
                    enabled: !submitting,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    textInputAction: TextInputAction.next,
                  ),
                  if (!recovery) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: password,
                      obscureText: true,
                      enabled: !submitting,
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
                    onPressed: submitting ? null : submit,
                    child: submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(recovery ? 'Enviar instruções' : 'Entrar →'),
                  ),
                  if (widget.demoMode)
                    TextButton(
                      onPressed: submitting
                          ? null
                          : () => setState(() {
                              recovery = !recovery;
                              error = null;
                            }),
                      child: Text(
                        recovery
                            ? 'Voltar ao login'
                            : 'Recuperar palavra-passe',
                      ),
                    ),
                  Text(
                    widget.demoMode
                        ? 'Demonstração local. As alterações são mantidas apenas enquanto a aplicação está aberta.'
                        : 'A sessão API expira ao fim de 30 minutos. O token fica apenas na memória desta aplicação.',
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
