import 'package:flutter/material.dart';

import '../../core/api_environment.dart';
import '../../core/theme.dart';
import 'auth_session.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onLogin,
    required this.demoMode,
    this.sessionNotice,
    this.clinic = false,
  });

  final Future<void> Function(String email, String password) onLogin;
  final bool demoMode;
  final bool clinic;
  final String? sessionNotice;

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
    error = widget.sessionNotice;
    email = TextEditingController(
      text: widget.demoMode ? 'colaborador@example.test' : '',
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
    FocusManager.instance.primaryFocus?.unfocus();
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
    final submittedPassword = password.text;
    if (!widget.demoMode) password.clear();
    try {
      await widget.onLogin(email.text.trim(), submittedPassword);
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
    appBar:
        MediaQuery.viewInsetsOf(context).bottom > 0 &&
            MediaQuery.sizeOf(context).height < 500
        ? null
        : AppBar(
            title: Text(
              widget.clinic ? 'App da Clínica' : 'App do Colaborador',
            ),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(2),
              child: ColoredBox(
                color: gold,
                child: SizedBox(height: 2, width: double.infinity),
              ),
            ),
          ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 510),
          child: PageBody(
            children: [
              Row(
                children: [
                  Image.asset(
                    'assets/brand/laboratory_logo.png',
                    width: 86,
                    height: 74,
                    fit: BoxFit.contain,
                    semanticLabel: 'Laboratório Catarina Domingos',
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Eyebrow('CATARINA DOMINGOS'),
                        Text(
                          widget.clinic
                              ? 'Área da clínica'
                              : 'Área do colaborador',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Panel(
                title: recovery ? 'Recuperar' : 'Entrar',
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.demoMode)
                        const Text('Demonstração de colaborador'),
                      if (ApiEnvironment.name == 'staging')
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text('Staging · usar apenas dados sintéticos.'),
                        ),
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
                          autocorrect: false,
                          enableSuggestions: false,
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
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: submitting ? null : submit,
                        child: submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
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
                      const SizedBox(height: 12),
                      Text(
                        widget.demoMode
                            ? 'Demonstração local. As alterações são mantidas apenas enquanto a aplicação está aberta.'
                            : 'A sessão é protegida neste dispositivo e validada ao abrir.',
                        style: const TextStyle(fontSize: 13, color: muted),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
