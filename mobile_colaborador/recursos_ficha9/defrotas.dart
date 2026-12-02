import 'package:go_router/go_router.dart';
import 'paginicial.dart';
import 'login.dart';
import 'ecraadministrador.dart';
import 'ecracolaborador.dart';
import 'ecracliente.dart';

final rotas = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
        name: 'home',
        path: '/',
        builder: (context, state) => const PaginaInicial()),
    GoRoute(
        name: 'login',
        path: '/login',
        builder: (context, state) => const PaginaLogin(titulo: 'Login')),
    GoRoute(
        name: 'administrador',
        path: '/administrador',
        builder: (context, state) => const EcraAdministrador()),
    GoRoute(
        name: 'colaborador',
        path: '/colaborador',
        builder: (context, state) => const EcraColaborador()),
    GoRoute(
        name: 'cliente',
        path: '/cliente',
        builder: (context, state) => const EcraCliente()),
  ],
);