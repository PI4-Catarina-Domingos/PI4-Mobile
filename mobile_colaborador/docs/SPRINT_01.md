# Estado atual do PI4 Mobile

Este documento substitui o relatório histórico do Sprint 01. A app evoluiu desde o protótipo: o código atual inclui integração com a API PI4-Django para Colaborador e Clínica.

## O que existe

- Dois flavors Android: `colaborador` e `clinica`.
- Autenticação Bearer contra a API e validação da sessão no arranque.
- Cliente HTTP que recusa redirecionamentos de pedidos autenticados.
- Consulta de trabalhos e ações de produção no perfil Colaborador, sujeitas às capacidades devolvidas pelo servidor.
- Consulta de dados autorizados da clínica no perfil Clínica.
- Armazenamento local separado por sessão, cifrado, com sincronização e recuperação de recibos.
- Testes unitários, de widgets e testes de aceitação Android em `test/` e `integration_test/`.

## O que tem de estar preparado para funcionar

1. O backend PI4-Django tem de estar acessível e implementar os endpoints descritos no README e usados pelos repositórios em `lib/`.
2. A execução precisa de `PI4_API_BASE_URL`. Para o emulador Android local, por exemplo:

   ```powershell
   flutter run --flavor colaborador --dart-define=PI4_API_BASE_URL=http://10.0.2.2:8000/api/v1
   ```

3. As contas precisam de perfil, clínica e permissões configurados no backend. Os testes de aceitação dependem ainda do script e da base PostgreSQL do projeto PI4-Django.
4. Antes de distribuir, validar os dois flavors num emulador e num dispositivo, com backend de teste, incluindo autenticação, revogação, sincronização, operações e reconciliação após falha de rede.
5. Definir o identificador Android definitivo e a assinatura release da organização. O identificador atual continua `com.example.mobile_colaborador`.

## Assinatura Android

A configuração release lê `android/key.properties` quando o ficheiro existe. Criar esse ficheiro localmente (não o adicionar ao Git) com:

```properties
storeFile=../release-key.jks
storePassword=...
keyAlias=...
keyPassword=...
```

O caminho de `storeFile` é relativo a `android/app`. Sem `key.properties`, a build release fica sem assinatura; não usa a chave debug. Guardar o keystore e as palavras-passe fora do repositório e manter cópias de segurança controladas pela organização.

## Verificações

Verificações executadas neste ambiente:

- `flutter pub get`: dependências restauradas com sucesso.
- `flutter analyze`: sem problemas.
- `flutter test`: 37 testes aprovados.
- Não foi executada build Android nem aceitação ponta a ponta com PI4-Django nesta verificação.

Para repetir a análise, testes e builds de debug:

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug --flavor colaborador
flutter build apk --debug --flavor clinica
```

Para aceitação ponta a ponta, consultar também `integration_test/` e o script `scripts/test-core-postgres.py` no repositório PI4-Django. Os testes de integração Android precisam de emulador ativo e serviço configurado.
