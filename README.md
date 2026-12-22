# PI4 Mobile

As aplicações Android de Clínica e Colaborador partilham a implementação Flutter em [mobile_colaborador](mobile_colaborador/README.md). Essa pasta é a raiz do projeto ativo. O scaffold aninhado é histórico.

| Componente | Referência |
| --- | --- |
| Instalação, acesso e sincronização | [Guia da aplicação](mobile_colaborador/README.md) |
| Configuração e distribuição Android | [Ambientes, assinatura e instalação](mobile_colaborador/docs/RELEASE.md) |
| Identidade visual | [Provas SVG de Ana Costa](mobile_colaborador/docs/brand/README.md) |
| Integração | API PI4-Django em `/api/v1`, Bearer e permissões do servidor |

Para validar a versão de trabalho, usar Flutter 3.47.5 e Dart 3.13.4.

```powershell
Set-Location mobile_colaborador
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
.\tool\build_android.ps1 -Environment local
```

O workflow de pull request executa as verificações e os dois builds de debug, sem credenciais, publicação de APKs ou deploy. O ensaio com PostgreSQL isolado e emulador Android está descrito no guia de distribuição.
