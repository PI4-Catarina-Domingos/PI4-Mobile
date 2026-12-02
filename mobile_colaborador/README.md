# Atelier · App do Colaborador

Primeira versão Flutter/Android do protótipo móvel existente em `../src/App.tsx`.

Execute a partir desta pasta (não da pasta `mobile_colaborador/` aninhada, que é um scaffold anterior preservado):

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

A entrada continua demonstrativa por omissão: email contendo `@` e palavra-passe não vazia. Os campos iniciais seguem o protótipo. Os nove trabalhos são locais e são repostos ao reiniciar o processo.

## Sessão local com a API PI4

O perfil de Colaborador pode usar a autenticação Mobile Bearer e a identidade de sessão da API Express existente. Para o emulador Android e a API local em `127.0.0.1:3001`, executar:

```powershell
flutter run --dart-define=PI4_API_BASE_URL=http://10.0.2.2:3001/api/v1
```

Sem `PI4_API_BASE_URL`, a aplicação permanece em demonstração local. A integração atual só aceita hosts locais em builds debug e não usa Neon nem um serviço publicado, em linha com o estado experimental da API. O token Mobile fica apenas em memória, expira ao fim de 30 minutos e não existe endpoint de renovação. O perfil consulta a sessão ao ser aberto, ao regressar ao primeiro plano e de dois em dois minutos enquanto permanece visível. A API não oferece sincronização incremental/cursor para esta identidade; cada consulta devolve o pequeno snapshot de sessão completo e a interface só redesenha os campos que mudaram. HTTP local é aceite apenas em debug.

Na sessão API, os ecrãs de trabalhos, indicadores e alertas continuam a usar dados de demonstração e são identificados como tal. A API atual ainda não disponibiliza consultas de etapas/tarefas para `COLLABORATOR`, comandos de conclusão, nem cadastro/endpoints de médicos. Esses fluxos não são apresentados como dados reais.

Consulte [o relatório do Sprint 01](docs/SPRINT_01.md) para análise, mapeamento React → Flutter, decisões, limitações, testes e próximos passos.

## Identidade visual Atelier

O pacote `assets/brand/` contém as assinaturas SVG/PNG para fundos claros/escuros e monocromáticos, o símbolo, o manual e as regras de uso. Os PNG do Android estão em `android/app/src/main/res/mipmap-*`; o splash do Android usa `android/app/src/main/res/drawable/launch_image.png`. As cores e fontes seguem o protótipo atual. Confirmar o nome comercial com o laboratório antes de uma publicação institucional.

## Protótipo separado da Clínica

Existe uma entrada isolada para explorar os fluxos de médicos e pacientes sem alterar a aplicação do Colaborador:

```powershell
flutter run -t lib/clinic_prototype_main.dart
```

O protótipo inclui pesquisa, filtros de pacientes, fichas, formulário mínimo e odontograma interativo. Os registos são exemplos, os dados criados só ficam em memória e não existe ligação à API. Os campos do formulário, os dados das fichas e as regras clínicas têm de ser validados com a equipa antes de qualquer utilização real.
