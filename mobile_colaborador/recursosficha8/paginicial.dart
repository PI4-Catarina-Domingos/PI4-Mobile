import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'basededados.dart';

class PaginaInicial extends StatefulWidget {
  const PaginaInicial({super.key});

  @override
  State<PaginaInicial> createState() => _PaginaInicialState();
}

class _PaginaInicialState extends State<PaginaInicial> {
  @override
  void initState() {
    super.initState();
    _verificarSessao();
  }

  Future<void> _verificarSessao() async {
    final ativo = await Basededados().obterUtilizadorAtivo();
    if (!mounted) return;
    if (ativo == null) {
      context.go('/login');
      return;
    }
    final perfil = ativo['perfil'];
    if (perfil == 'administrador') {
      context.go('/administrador');
    } else if (perfil == 'colaborador') {
      context.go('/colaborador');
    } else {
      context.go('/cliente');
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}