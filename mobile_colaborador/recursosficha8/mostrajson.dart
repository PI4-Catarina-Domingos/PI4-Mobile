import 'package:flutter/material.dart';

class VisualizadorTexto extends StatelessWidget {
  const VisualizadorTexto({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: SelectableText(
          texto,
          style: const TextStyle(fontFamily: 'monospace'),
        ),
      );
}
