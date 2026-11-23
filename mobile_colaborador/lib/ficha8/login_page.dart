import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'servidor.dart';
import 'dashboard_page.dart';

class Ficha8LoginPage extends StatefulWidget {
  const Ficha8LoginPage({super.key});

  @override
  State<Ficha8LoginPage> createState() => _Ficha8LoginPageState();
}

class _Ficha8LoginPageState extends State<Ficha8LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final servidor = Servidor(url: 'http://193.137.7.56:8000/laboratorio');

  bool loading = false;
  bool ocultar = true;
  String? erro;

  Future<void> entrar() async {
    if (loading || !formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      loading = true;
      erro = null;
    });

    try {
      final login = await servidor
          .login(email.text.trim(), password.text)
          .timeout(const Duration(seconds: 15));

      if (login == null) {
        throw Exception('Credenciais inválidas.');
      }

      final dados = await servidor
          .sincronizar(login['token'] as String)
          .timeout(const Duration(seconds: 15));

      final perfil = (login['perfil'] ?? '').toString().trim().toLowerCase();

      final titulo = switch (perfil) {
        'admin' || 'administrador' => 'Administrador',
        'colaborador' => 'Colaborador',
        'cliente' || 'clinica' || 'clínica' => 'Clínica',
        _ => throw Exception('Perfil não reconhecido: $perfil'),
      };

      if (!mounted) return;

      password.clear();

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => Ficha8DashboardPage(
            titulo: titulo,
            nome: login['nome']?.toString() ?? titulo,
            dados: dados,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        erro = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ivory,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/images/Logo_Lab_Catarina_Domingos.png',
                    height: 143,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 20),
                  const Center(child: Eyebrow('ADM · FICHA 8')),
                  const SizedBox(height: 24),
                  Card(
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Iniciar sessão',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            const Text('Área de demonstração académica.'),
                            const SizedBox(height: 24),
                            TextFormField(
                              controller: email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.alternate_email),
                              ),
                              validator: (v) => (v ?? '').trim().isEmpty
                                  ? 'Introduza o email.'
                                  : null,
                            ),
                            const SizedBox(height: 15),
                            TextFormField(
                              controller: password,
                              obscureText: ocultar,
                              onFieldSubmitted: (_) => entrar(),
                              decoration: InputDecoration(
                                labelText: 'Palavra-passe',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  onPressed: () =>
                                      setState(() => ocultar = !ocultar),
                                  icon: Icon(
                                    ocultar
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (v) => (v ?? '').isEmpty
                                  ? 'Introduza a palavra-passe.'
                                  : null,
                            ),
                            if (erro != null) ...[
                              const SizedBox(height: 15),
                              Text(
                                erro!,
                                style: const TextStyle(color: danger),
                              ),
                            ],
                            const SizedBox(height: 22),
                            FilledButton(
                              onPressed: loading ? null : entrar,
                              child: loading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Entrar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Center(
                    child: Text(
                      'Tecnologias e Design de Multimédia',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
