# Distribuição Android

A versão de trabalho é `1.2.0+3` em `pubspec.yaml` para ambos os flavors. Incrementar o número de compilação antes de uma nova distribuição. Confirmar os identificadores e a identidade do responsável pelas chaves antes da primeira publicação.

## Preparação

Instalar Flutter 3.47.5, Android SDK 36, as ferramentas de compilação Android e um JDK compatível com o Android Studio. Correr `flutter doctor -v` e corrigir os requisitos Android no posto de desenvolvimento. Executar os comandos na pasta exterior `mobile_colaborador`. Em Windows, usar PowerShell.

| Ambiente | Endereço e modo | Colaborador | Clínica |
| --- | --- | --- | --- |
| Local | Emulador, `http://10.0.2.2:8000/api/v1`, debug | `com.example.mobile_colaborador` | `com.example.mobile_colaborador.clinica` |
| Aceitação | API efémera do ensaio Django, debug | Pacote local + `.acceptance` | Pacote local + `.acceptance` |
| Staging | `PI4_STAGING_API_BASE_URL`, release | ID base + `.staging` | ID base + `.clinica.staging` |
| Produção futura | `PI4_PRODUCTION_API_BASE_URL`, release | ID base aprovado | ID base + `.clinica` |

Para staging e produção, o valor do endereço vem da configuração privada do posto de build e deve terminar em `/api/v1`. Só usar um host HTTPS previamente verificado para o ambiente. Os dois ambientes têm hosts distintos. O script valida o formato e deixa a confirmação do serviço e do seu ambiente a cargo da equipa. O identificador base vem de `PI4_ANDROID_APPLICATION_ID`. Staging admite o identificador provisório se essa variável estiver ausente. Produção exige um identificador aprovado fora de `com.example`. Conservar o ID após publicar.

O script transmite apenas `PI4_ENV` e `PI4_API_BASE_URL` ao Dart. Ambas as definições são públicas no APK. Nunca incorporar passwords, chaves, URLs PostgreSQL ou tokens de armazenamento. Em debug local, HTTP está limitado a loopback e ao endereço do emulador. O cliente rejeita redirecionamentos autenticados.

## Assinatura

Guardar o keystore fora do Git num local com permissões restritas. Manter cópia de recuperação cifrada e controlada pela organização. Usar material distinto para testes e produção. Criar `android/key.properties` apenas no posto de build, com uma entrada por linha para `storeFile`, `storePassword`, `keyAlias` e `keyPassword`. Usar um caminho absoluto de keystore com barras `/` em Windows. O Gradle confirma os quatro valores e a existência do ficheiro. A compilação de distribuição pelo script exige assinatura e não recorre à chave debug.

## Validação e instalação local

Com o Django local em `127.0.0.1:8000`, configurado para dados sintéticos, e um emulador de teste autorizado, executar os seguintes comandos. Selecionar o número de série do emulador em `PI4_ANDROID_DEVICE` antes de instalar. Para não interferir com instalações existentes, usar um emulador dedicado.

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
.\tool\build_android.ps1 -Environment local
adb devices
adb -s $env:PI4_ANDROID_DEVICE install build/pi4/local/colaborador-local-debug.apk
adb -s $env:PI4_ANDROID_DEVICE install build/pi4/local/clinica-local-debug.apk
```

Para a aceitação integrada, manter os quatro repositórios na mesma pasta. Instalar as dependências do PI4-Database e do PI4-Django, configurar `POSTGRES_BIN` para os binários de PostgreSQL 18 e manter o emulador ativo. Dentro de PI4-Django, com o ambiente virtual ativado, correr `python scripts/test-core-postgres.py --clinic --collaborator`. O ensaio cria credenciais sintéticas e uma base de dados efémera em loopback. Nunca usar os APKs de integração para distribuição.

Na aplicação Clínica, iniciar sessão com a conta sintética da clínica. Consultar Médicos, Pacientes, Encomendas e Perfil. Confirmar o conteúdo da encomenda e a ausência de etapas internas. No Colaborador elegível, assumir e iniciar uma etapa, testar pausa, retoma, conclusão e encaminhamento. Verificar as notas, os documentos e as notificações internas. Sem ligação, analisar a última sincronização e aguardar pela confirmação das operações pendentes antes de agir novamente. Terminar sessão e confirmar o regresso ao login.

## Staging e produção futura

Quando o endpoint e a assinatura de staging forem autorizados e configurados, executar `.\tool\build_android.ps1 -Environment staging`. O resultado fica em `build/pi4/staging/`. Verificar cada certificado com `apksigner verify --print-certs` e comparar o SHA-256 com o emitido pelo script. Instalar os APKs de staging apenas em dispositivos de teste. Validar o pacote, o indicador de staging, a API HTTPS, o isolamento entre contas e a revogação de sessões.

O modo `production` fica reservado à aprovação da equipa, do responsável pelo tratamento e das validações de segurança e privacidade. Não foi feita distribuição clínica nem foi configurado um serviço de staging por este repositório.
