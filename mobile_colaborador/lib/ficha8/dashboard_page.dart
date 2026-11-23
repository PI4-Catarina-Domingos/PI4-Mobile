import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'database_page.dart';
import 'login_page.dart';

class Ficha8DashboardPage extends StatelessWidget {
  const Ficha8DashboardPage({
    super.key,
    required this.titulo,
    required this.nome,
    required this.dados,
  });

  final String titulo;
  final String nome;
  final Map<String, dynamic> dados;

  int contar(String campo) {
    final valor = dados[campo];
    return valor is List ? valor.length : 0;
  }

  @override
  Widget build(BuildContext context) {
    final campos = switch (titulo) {
      'Administrador' => {
        'Clientes': 'clientes',
        'Utilizadores': 'utilizadores',
        'Trabalhos': 'trabalhos',
        'Pacientes': 'pacientes',
        'Etapas': 'etapas',
        'Notificações': 'notificacoes',
      },
      'Colaborador' => {
        'Trabalhos disponíveis': 'trabalhos',
        'Etapas': 'etapas',
        'Materiais': 'materiais',
        'Notas': 'notas',
        'Ficheiros': 'ficheiros',
        'Notificações': 'notificacoes',
      },
      _ => {
        'Trabalhos': 'trabalhos',
        'Pacientes': 'pacientes',
        'Médicos': 'medicos',
        'Notificações': 'notificacoes',
      },
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(titulo),
        actions: [
          IconButton(
            tooltip: 'Terminar sessão',
            icon: const Icon(Icons.logout),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const Ficha8LoginPage()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: PageBody(
          children: [
            Image.asset(
              'assets/images/Logo_Lab_Catarina_Domingos.png',
              height: 105,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 22),
            Eyebrow('ÁREA DE ${titulo.toUpperCase()}'),
            const SizedBox(height: 8),
            Text(
              'Olá, $nome',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text('Visão geral dos dados do laboratório.'),
            const SizedBox(height: 24),

            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final campo in campos.entries)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      border: Border.all(color: line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${contar(campo.value)}',
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            color: accentDark,
                            fontFamily: 'IBM Plex Mono',
                          ),
                        ),
                        const SizedBox(height: 6),
                        Flexible(child: Text(campo.key)),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 24),

            Panel(
              title: 'Base de dados local',
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Consulta a estrutura SQLite criada para armazenar '
                      'os dados do laboratório.',
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.storage),
                      label: const Text('Consultar base de dados'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DatabasePage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            Panel(
              title: 'Sincronização',
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Dados recebidos da API'),
                    const SizedBox(height: 8),
                    Text(
                      dados['servidor_em']?.toString() ?? '—',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.code),
                      label: const Text('Consultar JSON'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(title: Text('JSON — $titulo')),
                              body: SafeArea(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(16),
                                  child: SelectableText(
                                    const JsonEncoder.withIndent('  ')
                                        .convert(dados),
                                    style: const TextStyle(
                                      fontFamily: 'IBM Plex Mono',
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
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
}
