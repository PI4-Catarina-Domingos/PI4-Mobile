# Catarina Domingos · Apps do Colaborador e da Clínica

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

Na sessão API, o nome, email, perfil e permissões vêm do backend. As iniciais do avatar derivam dessa identidade.

## Operações do Colaborador

O cliente HTTP de `lib/core/api_client.dart` recusa redirecionamentos de pedidos Bearer. Uma resposta 401, a revogação ou o fim da validade da sessão devolvem a app ao login. O encaminhamento oferece apenas os destinatários elegíveis indicados pelo servidor. Notas e documentos percorrem todas as páginas. A app verifica `GET /api/v1/works/capabilities` antes de consultar filas, detalhe, histórico, notas, documentos e notificações. Na Neon development, o acesso exige a ativação do workflow na base e a elegibilidade individual atribuída pelo administrador. Falhas de rede e de formato apresentam um erro recuperável.

O teste `python scripts/test-operational-postgres.py --android` em PI4-Django utiliza PostgreSQL isolado e cobre CLAIM, START, PAUSE, RESUME, COMPLETE e FORWARD. O dispositivo é selecionado com `PI4_ANDROID_DEVICE`.

O login e os recursos Android usam o PNG original de `PI4-Web/1x/Logo_Lab_Catarina_Domingos.png`, identificado pelo SHA-256 `60b5b253e33964aa7b0ba9f57ccc4a359868653c1ad1b25a9217544a6c667c1e`. O launcher adaptativo e o splash usam o mesmo ficheiro em molduras nativas Android.

Para validar a app instalada com o Django local atualizado, usar `adb reverse tcp:8000 tcp:8000` e `flutter run --dart-define=PI4_API_BASE_URL=http://127.0.0.1:8000/api/v1`. O servidor precisa de carregar as rotas da Sprint 3.5. As capturas locais do ensaio com dados sintéticos ficam em `build/sprint-4a-validation/`.

Consulte [o relatório do Sprint 01](docs/SPRINT_01.md) para análise, mapeamento React → Flutter, decisões, limitações, testes e próximos passos.

## App Clínica

O flavor `clinica` instala um pacote independente com sufixo `.clinica`. O flavor predefinido `colaborador` conserva o identificador existente.

```powershell
flutter run --flavor clinica --dart-define=PI4_API_BASE_URL=http://10.0.2.2:8000/api/v1
```

A app autentica o perfil CLINIC e permite consultar os médicos, as referências a pacientes por encomenda e as encomendas da própria clínica. Na instalação OP-01 também pode consultar fichas ativas e abrir as encomendas ligadas por UUID. O detalhe inclui os trabalhos associados. Atualiza os dados ao regressar ao primeiro plano. Para testar com dados sintéticos, executar `python scripts/test-core-postgres.py --clinic` em PI4-Django com o emulador ativo e `PI4_ANDROID_DEVICE` definido.

O protótipo anterior com dados em memória e odontograma continua separado em `lib/clinic_prototype_main.dart`. O odontograma continua sem persistência.
