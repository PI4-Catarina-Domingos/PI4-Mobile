import 'package:flutter/material.dart';

class ListaItens extends StatelessWidget {
  const ListaItens({
    super.key,
    required this.itens,
    this.indiceSelecionado,
    this.onSelecionado,
  });

  final List<String> itens;

  // Os dois parâmetros a seguir são opcionais -- quem usar ListaItens só
  // para mostrar uma lista (sem seleção) continua a funcionar exatamente
  // como antes, sem lhes tocar.
  final int? indiceSelecionado;
  final ValueChanged<int>? onSelecionado;

  @override
  Widget build(BuildContext context) => ListView.builder(
        itemCount: itens.length,
        itemBuilder: (context, indice) => ListTile(
          title: Text(itens[indice]),
          selected: indice == indiceSelecionado,
          selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
          onTap: onSelecionado == null
              ? null
              : () => onSelecionado!(indice),
        ),
      );
}
