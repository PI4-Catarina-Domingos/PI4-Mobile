import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'application/auth_controller.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.controller});

  final AuthController controller;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _scrollController = ScrollController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _email.dispose();
    _password.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await widget.controller.login(_email.text, _password.text);
    if (mounted &&
        widget.controller.status == AuthStatus.unauthenticated &&
        _scrollController.hasClients) {
      await _scrollToTop();
    }
  }

  Future<void> _scrollToTop() async {
    if (!_scrollController.hasClients || _scrollController.offset <= 0) return;
    await _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  @override
  void didChangeMetrics() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || MediaQuery.viewInsetsOf(context).bottom != 0) return;
      unawaited(_scrollToTop());
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) => Scaffold(
      backgroundColor: ivory,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 56,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Image.asset(
                          'assets/images/Logo_Lab_Catarina_Domingos.png',
                          width: 184,
                          height: 143,
                          fit: BoxFit.contain,
                          semanticLabel: 'Laboratório Catarina Domingos',
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Center(
                        child: Eyebrow('IDENTIDADE SEGURA · APLICAÇÃO MÓVEL'),
                      ),
                      const SizedBox(height: 9),
                      Center(
                        child: Container(
                          width: 42,
                          height: 3,
                          decoration: BoxDecoration(
                            color: logoHighlight,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Card(
                        margin: EdgeInsets.zero,
                        color: surface,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: line),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Iniciar sessão',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(fontSize: 22),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Use as credenciais da sua conta do laboratório.',
                                  style: TextStyle(color: muted),
                                ),
                                const SizedBox(height: 22),
                                TextFormField(
                                  key: const Key('login-email'),
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.username],
                                  autocorrect: false,
                                  onChanged: (_) =>
                                      widget.controller.clearError(),
                                  validator: (value) {
                                    final email = value?.trim() ?? '';
                                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                        .hasMatch(email)) {
                                      return 'Introduza um endereço de email válido.';
                                    }
                                    return null;
                                  },
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.alternate_email),
                                  ),
                                ),
                                const SizedBox(height: 15),
                                TextFormField(
                                  key: const Key('login-password'),
                                  controller: _password,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onChanged: (_) =>
                                      widget.controller.clearError(),
                                  onFieldSubmitted: (_) => _submit(),
                                  validator: (value) => (value ?? '').isEmpty
                                      ? 'Introduza a palavra-passe.'
                                      : null,
                                  decoration: InputDecoration(
                                    labelText: 'Palavra-passe',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Mostrar palavra-passe'
                                          : 'Ocultar palavra-passe',
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.controller.errorMessage
                                    case final message?)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 15),
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: const Color(0xfff7e7e5),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            Icons.error_outline,
                                            color: danger,
                                            size: 19,
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              message,
                                              style: const TextStyle(
                                                color: danger,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 20),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    key: const Key('login-submit'),
                                    onPressed: widget.controller.isBusy
                                        ? null
                                        : _submit,
                                    child: widget.controller.isBusy
                                        ? const SizedBox(
                                            width: 21,
                                            height: 21,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text('Entrar'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Center(
                        child: Text(
                          'Sessões móveis expiram após 30 minutos.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
