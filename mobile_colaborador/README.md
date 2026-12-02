# Atelier · App do Colaborador

Aplicação Flutter/Android do colaborador integrada com a autenticação Django.

Execute a partir desta pasta (não da pasta `mobile_colaborador/` aninhada, que é um scaffold anterior preservado):

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

As fixtures de trabalhos locais são usadas apenas pelos testes automatizados. A execução normal não ativa uma sessão demonstrativa nem apresenta registos fictícios.

## Sessão local com a API PI4

O perfil de Colaborador usa autenticação Mobile Bearer na API PI4-Django. Com Django em `127.0.0.1:8000` e `DJANGO_DEBUG=true`, arrancar no emulador Android:

```powershell
flutter run --dart-define=PI4_API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Sem `PI4_API_BASE_URL`, a entrada é recusada com uma mensagem explícita de configuração. A integração aceita HTTP apenas para hosts locais em builds debug. O token Mobile fica apenas em memória, expira ao fim de 30 minutos e não existe endpoint de renovação. O perfil consulta a sessão ao ser aberto, ao regressar ao primeiro plano e de dois em dois minutos enquanto permanece visível. A API não oferece sincronização incremental/cursor para esta identidade; cada consulta devolve o pequeno snapshot de sessão completo e a interface só redesenha os campos que mudaram.

Na sessão API, o nome, email, role e permissões vêm do backend. Os ecrãs de trabalhos, indicadores e alertas apresentam o estado «Esta secção ainda não está ligada à API» até existirem consultas e comandos persistentes. Não simulam dados nem sucesso operacional.

Consulte [o relatório do Sprint 01](docs/SPRINT_01.md) para análise, mapeamento React → Flutter, decisões, limitações, testes e próximos passos.
