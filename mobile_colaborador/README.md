# Catarina Domingos · Apps do Colaborador e da Clínica

Um projeto Flutter com dois pacotes Android independentes, ambos autenticados pela API Django.

Execute a partir desta pasta (não da pasta `mobile_colaborador/` aninhada, que é um scaffold anterior preservado):

```powershell
flutter pub get
flutter analyze
flutter test
flutter run --flavor colaborador --dart-define=PI4_API_BASE_URL=http://10.0.2.2:8000/api/v1
```

As fixtures de trabalhos locais são usadas apenas pelos testes automatizados. A execução normal não ativa uma sessão demonstrativa nem apresenta registos fictícios.

## Sessão local com a API PI4

O perfil de Colaborador usa autenticação Mobile Bearer na API PI4-Django. Com Django em `127.0.0.1:8000` e `DJANGO_DEBUG=true`, arrancar no emulador Android:

```powershell
flutter run --flavor colaborador --dart-define=PI4_API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Sem `PI4_API_BASE_URL`, a entrada é recusada com uma mensagem de configuração. HTTP só é aceite para hosts locais em debug. O token e a chave da sessão usam o armazenamento seguro do dispositivo. No arranque, o servidor valida identidade, perfil, clínica e validade antes de abrir o espaço local. Sem rede, o utilizador pode tentar novamente ou esquecer a sessão.

Cada sessão tem uma base SQLite própria. A versão 2 acrescenta o registo de operações à versão 1. Os dados das páginas e das operações são cifrados com AES-GCM. A projeção local exclui nomes de pacientes, notas e ficheiros. O cliente consulta `POST /mobile/sync` ao entrar, ao retomar a aplicação, manualmente e a cada dois minutos em primeiro plano (um minuto com atualização frequente). Só substitui a projeção após receber todas as páginas do mesmo cursor.

Durante uma interrupção, os indicadores da sessão aberta mostram a última sincronização. Os comandos de produção ficam bloqueados. Se uma resposta se perder, a recuperação consulta `GET /mobile/receipts/{key}` e verifica a revisão e a execução. Uma operação pendente exige revisão pelo utilizador antes de repetir a ação. A app nunca reenvia o comando automaticamente.

Na sessão API, o nome, email, perfil e permissões vêm do backend. As iniciais do avatar derivam dessa identidade.

## Operações do Colaborador

O cliente HTTP de `lib/core/api_client.dart` recusa redirecionamentos de pedidos Bearer. Uma resposta 401, a revogação ou o fim da validade da sessão devolvem a app ao login. O encaminhamento oferece apenas os destinatários elegíveis indicados pelo servidor. Notas e documentos percorrem todas as páginas. A app verifica `GET /api/v1/works/capabilities` antes de consultar filas, detalhe, histórico, notas, documentos e notificações. Na Neon development, o acesso exige a ativação do workflow na base e a elegibilidade individual atribuída pelo administrador. Falhas de rede e de formato apresentam um erro recuperável.

Em PI4-Django, `python scripts/test-core-postgres.py --clinic --collaborator` usa PostgreSQL isolado e pacotes Android de teste com o sufixo `.acceptance`. Cobre as duas clínicas e o percurso CLAIM, START, PAUSE, RESUME, COMPLETE e FORWARD. O dispositivo é selecionado com `PI4_ANDROID_DEVICE`.

O login e os recursos Android usam o PNG original de `PI4-Web/1x/Logo_Lab_Catarina_Domingos.png`, identificado pelo SHA-256 `60b5b253e33964aa7b0ba9f57ccc4a359868653c1ad1b25a9217544a6c667c1e`. O launcher adaptativo e o splash usam o mesmo ficheiro em molduras nativas Android.

As três variantes SVG em `assets/brand/variants/` estão disponíveis para validação visual. O logótipo ativo, o launcher e o splash mantêm os recursos aprovados.

Consultar o [guia de distribuição](docs/RELEASE.md) para os identificadores, os três ambientes, a assinatura, os comandos de instalação e o ensaio Android. As [provas transparentes de Ana Costa](docs/brand/README.md) permanecem fora do APK até validação visual.

## App Clínica

O flavor `clinica` instala um pacote independente com sufixo `.clinica`. O flavor predefinido `colaborador` conserva o identificador existente.

```powershell
flutter run --flavor clinica --dart-define=PI4_API_BASE_URL=http://10.0.2.2:8000/api/v1
```

A app autentica o perfil CLINIC e permite consultar os médicos, as referências a pacientes por encomenda e as encomendas da própria clínica. Também inclui relatórios scoped à clínica, com período, totais, distribuição por tipo de trabalho e evolução mensal. Na instalação OP-01 também pode consultar fichas ativas e abrir as encomendas ligadas por UUID. O detalhe inclui os trabalhos associados. Atualiza os dados ao regressar ao primeiro plano. Para testar com dados sintéticos, executar `python scripts/test-core-postgres.py --clinic` em PI4-Django com o emulador ativo e `PI4_ANDROID_DEVICE` definido.

Os avisos de mudança de estado são locais e surgem após sincronização. A clínica só consulta os dados autorizados pela API. Quando a migration `014` está ativa (`/api/v1/odontogram/capabilities`), a app apresenta os dados clínicos/demográficos do paciente (`gender`, `age`, `birthDate`, `nif`, `phone`, `email`, `notes`), filtro por género em **Pacientes → Fichas**, o odontograma clínico em leitura com ligações aos trabalhos, e edição do odontograma do trabalho nas encomendas em `Novo` ou `Por aceitar`. Na app do Colaborador, o detalhe do trabalho permite consultar sob pedido os dentes FDI e notas associados (`/api/v1/works/{workId}/odontogram`). O protótipo offline continua separado em `lib/clinic_prototype_main.dart` e os novos fluxos estão cobertos em `test/odontogram_integration_test.dart`.

## Documentos privados

O Colaborador elegível consulta os documentos internos da API. A seleção de um ficheiro limita a leitura a 50 MiB e a aplicação pede a limpeza dos temporários do seletor após o envio ou cancelamento e ao terminar sessão. A API valida o conteúdo e a integridade. O cliente confirma o tipo e o tamanho antes de abrir o seletor de destino. Documentos exportados voluntariamente para fora da aplicação ficam nesse destino após o logout. Usar apenas os locais autorizados pelo responsável pelo tratamento.

## Pré-visualização do odontograma

Para validar a interação com dados sintéticos, executar `flutter run --flavor clinica -t lib/clinic_prototype_main.dart` num emulador de teste. Abrir **Pacientes**, selecionar uma ficha de demonstração e escolher **Abrir odontograma**. Alternar entre permanente e decídua, selecionar dentes individualmente ou limpar a seleção. A troca de dentição e a saída da página eliminam a seleção.

O componente `lib/core/fdi_odontogram.dart` reutiliza a numeração de referência [ISO 3950, figura de designação dentária](https://cdn.standards.iteh.ai/samples/68292/f72969b198e44f7fbe1caa1347eca0e6/ISO-3950-2016.pdf#page=9). Sem callback, apresenta apenas a leitura. A numeração, dentições, superfícies, intervenções e permissões continuam sujeitas a aprovação. Nenhuma sessão de utilização clínica monta o protótipo ou guarda seleções.
