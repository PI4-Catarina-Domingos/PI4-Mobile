import 'package:flutter/material.dart';

import 'basededados.dart';

class DatabasePage extends StatefulWidget {
  const DatabasePage({super.key});

  @override
  State<DatabasePage> createState() => _DatabasePageState();
}

class _DatabasePageState extends State<DatabasePage> {
  late Future<List<Map<String, dynamic>>> tabelasFuture;

  @override
  void initState() {
    super.initState();
    tabelasFuture = Basededados.instance.listarTabelas();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Base de Dados Local')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: tabelasFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Erro: ${snapshot.error}'));
          }

          final tabelas = snapshot.data ?? [];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                '${tabelas.length} tabelas criadas',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              ...tabelas.map((tabela) {
                final nome = tabela['name'] as String;

                return FutureBuilder<int>(
                  future: Basededados.instance.contarRegistos(nome),
                  builder: (context, countSnapshot) {
                    return ListTile(
                      leading: const Icon(Icons.table_chart),
                      title: Text(nome),
                      trailing: countSnapshot.hasData
                          ? Text('${countSnapshot.data} registos')
                          : const CircularProgressIndicator(),
                    );
                  },
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
