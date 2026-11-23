import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'data/auth_api.dart';

class SessionRestoringPage extends StatelessWidget {
  const SessionRestoringPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/Logo_Lab_Catarina_Domingos.png',
              width: 150,
              height: 118,
              fit: BoxFit.contain,
              semanticLabel: 'Laboratório Catarina Domingos',
            ),
            const SizedBox(height: 26),
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            const Text('A verificar sessão segura…'),
          ],
        ),
      ),
    ),
  );
}

class SessionUnavailablePage extends StatelessWidget {
  const SessionUnavailablePage({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onLogout,
  });

  final String? message;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/Logo_Lab_Catarina_Domingos.png',
                  width: 150,
                  height: 118,
                  fit: BoxFit.contain,
                  semanticLabel: 'Laboratório Catarina Domingos',
                ),
                const SizedBox(height: 24),
                const Icon(Icons.cloud_off_outlined, size: 36, color: muted),
                const SizedBox(height: 12),
                Text(
                  message ?? 'Não foi possível confirmar a sessão.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tentar novamente'),
                  ),
                ),
                TextButton(
                  onPressed: onLogout,
                  child: const Text('Terminar sessão neste dispositivo'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class ProfileHomePage extends StatelessWidget {
  const ProfileHomePage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.identity,
    required this.onLogout,
  });

  final String title;
  final String subtitle;
  final AuthIdentity identity;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        IconButton(
          tooltip: 'Terminar sessão',
          onPressed: onLogout,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset(
                      'assets/images/Logo_Lab_Catarina_Domingos.png',
                      width: 132,
                      height: 102,
                      fit: BoxFit.contain,
                      semanticLabel: 'Laboratório Catarina Domingos',
                    ),
                    const SizedBox(height: 20),
                    Eyebrow(identity.role),
                    const SizedBox(height: 8),
                    Text(
                      identity.displayName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(subtitle),
                    if (identity.role == 'CLINIC' &&
                        identity.clinicId != null) ...[
                      const SizedBox(height: 18),
                      SelectableText('Clínica associada: ${identity.clinicId}'),
                    ],
                    const SizedBox(height: 22),
                    const Text(
                      'Este ecrã demonstra apenas a autenticação e o encaminhamento por perfil. '
                      'Os dados de encomendas e trabalhos ainda não estão ligados à API.',
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onLogout,
                        icon: const Icon(Icons.logout),
                        label: const Text('Terminar sessão'),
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
  );
}
