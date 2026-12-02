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

Na sessão API, o nome, email, perfil e permissões vêm do backend. As iniciais do avatar derivam dessa identidade. O separador Notificações mostra a indisponibilidade da integração até existir um endpoint próprio.

## Sprint 4A

O cliente HTTP de `lib/core/api_client.dart` serve a autenticação e a produção no mesmo endereço local em debug. Os pedidos Bearer recusam redirecionamentos. O token permanece em memória e a palavra-passe introduzida é limpa do formulário ao enviar o login. Uma resposta `401`, uma revogação detetada ou a hora de expiração devolve a app ao login. Um `403` da produção apresenta acesso negado e a app verifica se a sessão ainda pertence ao colaborador.

Início e Trabalhos consultam `GET /api/v1/works/capabilities`, conforme `PI4-Django/docs/OPERATIONAL-API.md`. A resposta atual `PRODUCTION_NOT_CONFIGURED` apresenta **Produção indisponível**. Se a API anunciar `available: true`, o repositório está preparado para consultar as primeiras páginas de `GET /works?assignee=me` e `GET /works?assignee=unassigned&status=AVAILABLE`. Só duas respostas válidas e vazias confirmam a ausência de trabalhos. Esses contratos de fila ainda dependem da camada operacional. Falhas de rede e de formato apresentam um estado de erro recuperável.

Os cartões mostram apenas a projeção dos trabalhos recebidos. A timeline, o odontograma FDI, as secções de informação técnica, histórico e documentos e as ações de execução foram preparados em `lib/features/production/work_detail_components.dart`. Ficam fora da navegação normal até existirem endpoints autorizados de detalhe e comandos.

O login e os recursos Android usam o PNG original de `PI4-Web/1x/Logo_Lab_Catarina_Domingos.png`, identificado pelo SHA-256 `60b5b253e33964aa7b0ba9f57ccc4a359868653c1ad1b25a9217544a6c667c1e`. O launcher adaptativo e o splash usam o mesmo ficheiro em molduras nativas Android.

Para validar a app instalada com o Django local atualizado, usar `adb reverse tcp:8000 tcp:8000` e `flutter run --dart-define=PI4_API_BASE_URL=http://127.0.0.1:8000/api/v1`. O servidor precisa de carregar as rotas da Sprint 3.5. As capturas locais do ensaio com dados sintéticos ficam em `build/sprint-4a-validation/`.

Consulte [o relatório do Sprint 01](docs/SPRINT_01.md) para análise, mapeamento React → Flutter, decisões, limitações, testes e próximos passos.

## Identidade visual Atelier

O pacote `assets/brand/` contém as assinaturas SVG/PNG para fundos claros/escuros e monocromáticos, o símbolo, o manual e as regras de uso. Os PNG do Android estão em `android/app/src/main/res/mipmap-*`; o splash do Android usa `android/app/src/main/res/drawable/launch_image.png`. As cores e fontes seguem o protótipo atual. Confirmar o nome comercial com o laboratório antes de uma publicação institucional.

## Protótipo separado da Clínica

Existe uma entrada isolada para explorar os fluxos de médicos e pacientes sem alterar a aplicação do Colaborador:

```powershell
flutter run -t lib/clinic_prototype_main.dart
```

O protótipo inclui pesquisa, filtros de pacientes, fichas, formulário mínimo e odontograma interativo. Os registos são exemplos, os dados criados só ficam em memória e não existe ligação à API. Os campos do formulário, os dados das fichas e as regras clínicas têm de ser validados com a equipa antes de qualquer utilização real.
