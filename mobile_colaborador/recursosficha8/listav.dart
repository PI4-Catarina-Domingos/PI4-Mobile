import 'package:flutter/material.dart';

class ListaItens extends StatelessWidget {
  const ListaItens({super.key, required this.itens});

  final List<String> itens;

  @override
  Widget build(BuildContext context) => ListView.builder(
        itemCount: itens.length,
        itemBuilder: (context, indice) => ListTile(
          title: Text(itens[indice]),
        ),
      );
}