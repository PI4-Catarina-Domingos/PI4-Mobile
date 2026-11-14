# Sprint 01 — App do Colaborador

## Análise e âmbito

O projeto existente é React 19 + Vite, com toda a aplicação operacional concentrada em `src/App.tsx`. Foram lidas as instruções de `AGENTS.md`, os modelos, as coleções demonstrativas, a função de transição, o login e todos os componentes móveis; os estilos estão em `src/index.css`. O website público vive separadamente em `src/website/`. Nenhum destes ficheiros foi alterado.

Já existiam dois scaffolds Flutter com o contador de exemplo: `mobile_colaborador/` e `mobile_colaborador/mobile_colaborador/`. Foi desenvolvido o primeiro. O segundo permanece intacto e está excluído da análise do projeto principal; não executar os comandos nessa pasta aninhada.

### Fontes originais e equivalência

| Origem React (`src/App.tsx`) | Destino Flutter (`lib/`) | Comportamento |
| --- | --- | --- |
| `Login`, linhas 630–634 | `features/auth/login_page.dart` | Email, palavra-passe, entrada e recuperação demonstrativas |
| `MobileCollaboratorApp`, linha 558; `MobilePage`, linha 542 | `features/workspace/workspace.dart` | Navegação tipada de seis destinos e seleção do trabalho |
| `MobileTopbar`, `MobileNav`, linhas 548–549 | `Workspace` | Cabeçalho preto, avatar, quatro destinos inferiores, contador de alertas |
| `MobileHome`, linha 550 | `HomePage` | Saudação, três indicadores, continuar trabalho e prioridades |
| `MobileWorks`, linha 551 | `WorksPage` | Nove trabalhos, pesquisa e cinco filtros originais |
| `MobileWorkDetail`, linha 554 | `features/production/work_pages.dart`: `WorkDetailPage` | Informação técnica, notas, odontograma, workflow, histórico e execução |
| `MobileOdontogram`, linha 553 | `WorkDetailPage` | Arcada superior, 16 dentes em duas linhas, seleção demonstrativa 11/12/21 |
| `MobileExecution`, linha 555 | `ExecutionPage`, `ProductionSheet` | Iniciar, pausar, retomar, confirmar conclusão e avançar etapa |
| `MobileNotifications`, linha 556 | Ramo `notifications` de `Workspace` | Três alertas, marcar lidos e abrir trabalho associado |
| `MobileProfile`, linha 557 | Ramo `profile` de `Workspace` | Ana Martins, função, limitações e saída |
| `Work`, `StageExecution`, `WorkHistoryEvent`, linhas 10–25 | `features/production/work.dart` | Modelos Dart e enums de estado |
| `initialJobTypes`, `initialOrders`, `createWork`, linhas 93–157 | `data/demo_data.dart` | Snapshot isolado dos nove trabalhos e seis fluxos usados |
| `transitionWork`, linhas 378–389 | `Work.transition` | Transições usadas pela aplicação móvel, com guardas e histórico |
| `Button`, `Badge`, `SectionHeader`, `Icon` | `core/theme.dart` e widgets Material personalizados | Botões, estados, painéis, grelha e desenho original do dente |
| `src/index.css`: `:root`, `.mobile-*`, `.execution-*` | `core/theme.dart`, páginas | Paleta, tipografia, superfícies, hierarquia e espaçamentos |

As rotas móveis React são estados internos, não URLs. O Flutter preserva essa organização num enum `MobilePage`: `home`, `works`, `detail`, `execute`, `notifications`, `profile`. O botão Android de voltar regressa da execução ao detalhe, deste à lista, e dos destinos principais ao início. A navegação inferior continua disponível no detalhe e na execução.

## Estado e regras preservadas

- Entrada aceita email contendo `@` e palavra-passe não vazia, como no protótipo; não autentica num servidor. A recuperação apenas apresenta uma mensagem demonstrativa.
- Iniciar uma etapa disponível atribui-a a Ana Martins e passa o trabalho a «Em processamento». Não existe uma ação independente «Assumir» no protótipo móvel.
- Pausar exige motivo não vazio; retomar remove o motivo ativo, mantendo-o no histórico.
- Concluir exige execução ativa. A próxima etapa fica disponível e sem responsável. A última conclusão termina o trabalho. Progresso deriva do número de etapas concluídas.
- Ações incompatíveis ou com identificador de etapa desatualizado não alteram o estado nem o histórico.
- Todas as páginas consultam a mesma coleção em memória. Sair e entrar conserva os trabalhos enquanto o processo está aberto; os alertas lidos reiniciam ao entrar, como no componente React remontado.
- Os contadores iniciais são 1 atribuído a Ana, 3 em curso/pausa e 5 disponíveis/por iniciar. O progresso de TR-0142 é 38%.
- A encomenda 0145 é urgente no React, mas `createWork` não recebe essa prioridade: o trabalho conserva «Normal». Esta particularidade foi preservada, sem inventar herança da prioridade.
- O filtro «Disponível» não inclui «Por iniciar», apesar de o indicador de disponíveis agregar ambos. Preservado conforme o React.
- Notificações, data da saudação (02 Nov 2026), natureza «Digital» e odontograma são dados fixos de demonstração, não leituras do backend nem da data do dispositivo. O histórico de novas ações usa a hora local real.

## Identidade e adaptação Android

Valores originais: preto `#111111`, champanhe `#b89b5e`, marfim `#f5f3ee`, linhas `#e2ded5`, texto secundário `#696762`, verde `#356c50`, roxo de pausa `#655d70`. A execução usa fundo preto e painel `#151515`; início e detalhe têm blocos escuros com filete dourado. Mantêm-se grelha de 24 px, margens de 15 px, painéis separados por 14 px e hierarquia editorial.

Manrope e IBM Plex Mono estão incluídas em `assets/fonts/`, com as licenças OFL, sem depender da rede em execução. O desenho do dente reproduz o path original; os restantes ícones usam equivalentes Material outlined. Texto muito pequeno do CSS (6–9 px) foi aumentado para legibilidade e alvos interativos têm pelo menos 48 px. As etiquetas podem quebrar linha e os ecrãs/folhas são deslocáveis, respeitando áreas seguras e teclado. Não existe a moldura de dispositivo web limitada a 430 px.

## Estrutura

```text
mobile_colaborador/
  android/                  aplicação Android existente, nome atualizado
  assets/fonts/             fontes e licenças
  lib/
    main.dart               entrada
    app.dart                sessão demonstrativa e coleção em memória
    core/theme.dart         tema Material 3 e componentes partilhados
    data/demo_data.dart     snapshot isolado
    features/auth/          entrada e recuperação
    features/workspace/     navegação, início, lista, alertas e perfil
    features/production/    modelos, transições, detalhe e execução
  test/                     testes de domínio e widgets
  docs/SPRINT_01.md          este relatório
```

## Limites e diferenças funcionais

O `MobileWorkDetail` original não renderiza anexos, embora existam documentos nas encomendas e estilos `.mobile-files`. Portanto, a versão móvel conserva a consulta das notas técnicas e não acrescenta um visualizador de anexos inexistente. Os ficheiros do protótipo são metadados simulados, sem conteúdo binário. Consulta/download de anexos reais permanece pendente de contrato e autorização.

A função React partilhada suporta encaminhar para colaborador e terminar antecipadamente o trabalho, mas esses controlos só estão no Backoffice (`ActionModal`). A app móvel expõe apenas avanço para a etapa seguinte. Não se adicionaram permissões ou atalhos administrativos ao Flutter.

Não há API, armazenamento persistente, sincronização com Backoffice, autenticação real, notificações push ou controlo de permissões por servidor. As operações permanecem demonstrativas. O seletor de perspetivas do login web foi substituído pelo contexto fixo de colaborador; a opção «Manter sessão iniciada», sem efeito no React, não foi apresentada como persistência real.

O identificador Android e a assinatura de debug do scaffold foram preservados. Esta versão destina-se a desenvolvimento; publicação e assinatura de produção não fazem parte deste sprint.

## Próximos passos para backend

1. Validar com a equipa os estados, permissões, atribuição e regras de encaminhamento já representados; resolver as inconsistências demonstrativas antes de as transformar em regras de produção.
2. Definir contrato para trabalhos, snapshots de etapas, ações de produção, histórico e documentos autorizados. Separar DTOs de transporte dos modelos locais.
3. Introduzir um repositório de dados injetável, substituindo o snapshot por implementação real apenas quando existir API. Tratar carregamento, erro, concorrência e operações idempotentes.
4. Integrar autenticação real e armazenamento seguro de credenciais; aplicar autorização no servidor.
5. Definir explicitamente persistência, funcionamento offline, sincronização e notificações. Não apresentar sincronização antes da confirmação do servidor.
6. Validar visualmente com a equipa no dispositivo físico, configurar identificador definitivo, ícone e assinatura de distribuição.

## Verificação

Resultados finais registados após os testes e a execução Android, abaixo.

### Resultados executados

- `flutter pub get`: sucesso; dependências resolvidas. O gestor indica versões mais recentes fora das restrições atuais; não foi feita atualização de dependências sem necessidade.
- `flutter analyze`: sem problemas.
- `flutter test`: 4 testes aprovados. Cobrem snapshot/contadores, guardas de transição, atribuição, motivo de pausa, retoma, avanço de todas as etapas, conclusão final, pesquisa vazia e por referência, navegação, histórico, alertas, logout e layout a 320 × 640 com texto a 150% e inset de teclado de 280 px.
- `flutter build apk --debug`: sucesso.
- `flutter emulators --launch android35`: emulador local iniciado.
- `flutter run -d emulator-5554 --no-resident`: compilação, instalação e arranque com sucesso em Android 15 / API 35, x86_64.
- Inspeção visual no emulador: login, início, detalhe e execução a 320 × 640. Evidências em `docs/screenshots/`. Conteúdo longo é deslocável; não se detetou overflow nos testes realizados. Isto não substitui validação em dispositivos físicos e em todas as dimensões.
- `git diff --exit-code -- src package.json index.html vite.config.ts`: sem alterações no frontend web. Não foram feitos commits nem publicação.

O Gradle emitiu avisos sobre acesso nativo Java e versões de XML do SDK, mas terminou a compilação com sucesso. Não houve alterações à instalação global das ferramentas.
