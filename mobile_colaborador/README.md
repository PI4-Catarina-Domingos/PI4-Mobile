# Atelier · App do Colaborador

Primeira versão Flutter/Android do protótipo móvel existente em `../src/App.tsx`.

Execute a partir desta pasta (não da pasta `mobile_colaborador/` aninhada, que é um scaffold anterior preservado):

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

A entrada é demonstrativa: email contendo `@` e palavra-passe não vazia. Os campos iniciais seguem o protótipo. Os nove trabalhos são locais; não há API nem sincronização. Reiniciar o processo repõe os dados.

Consulte [o relatório do Sprint 01](docs/SPRINT_01.md) para análise, mapeamento React → Flutter, decisões, limitações, testes e próximos passos.
