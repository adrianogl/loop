# App (SwiftUI)

Telas, modelos de tela e integrações do app de iPhone e iPad. `Widgets/` e `Shared/` seguem as mesmas regras. Cálculo novo vai para `Packages/LoopKit`, não para cá: o app monta a tela a partir do que o pacote devolve.

## Organização

- Uma pasta por área (`Today/`, `Trainer/`, `Workouts/`, `Strength/`, `Races/`, `Settings/`...). O nome da área no código está em inglês; o texto da tela é pt-BR.
- Constantes ficam em `<Nome>Constants.swift` e tipos e structs de props em `<Nome>Types.swift`, ao lado do arquivo que usa. Não declarar constante nem tipo dentro da view.
- Componentes visuais vêm de `DesignSystem/` (`DSButton`, `DSChip`, `DSStatusLine`, `DSRow`, `DSStat`, `DSScreenHeader`...), com espaçamento e raio de `DSSpacing` e `DSRadius` (`DSMetrics.swift`). Antes de criar um componente, procure um equivalente lá.
- Nenhum modal abre outro. Use `dsModal` e `dsConfirmation`, nunca `.sheet` ou `.alert` direto; regra em `docs/design/confirmacoes.md`.
- Cores e marca em `Brand/` (`BrandColors`, `BrandConstants`). Os logos oficiais de Garmin, MFIT, Strava e Claude não estão no repo: o passo "Brand logos" do `project.yml` copia de `~/.config/loop/brand-logos/`, e sem a pasta `BrandLogo.image(for:)` devolve nil e a tela usa o ícone SF. Serviço novo entra em `BrandLogoConstants.files`.
- Texto gerado e conversa seguem a ordem Gemini (chave da pessoa, no Keychain, direto do app), Apple Intelligence e template dos mesmos números (`App/Workouts/Narrative/`, `App/Workouts/Chat/`). A chave é da conta: sincroniza cifrada pelo `CredentialSyncStore` e nunca vai para log, `UserDefaults` ou mensagem de erro. Dado do Apple Saúde e do Strava nunca vai ao Google. Toda tela precisa funcionar sem modelo.
- Prescrição na tela é sempre por distância (km ou metros). A única exceção é o descanso parado entre blocos, em tempo. Detalhes em `docs/regras/prescricao.md`.

## Testes

Swift Testing (`import Testing`, `@Suite`, `@Test`, `#expect`). Sem XCTest.

Rode só a suíte que a mudança tocou:

```bash
xcodegen generate
xcodebuild test -project loop.xcodeproj -scheme loop \
  -destination 'platform=iOS Simulator,name=loop testes' \
  -derivedDataPath DerivedData \
  -only-testing:AppTests/TodayModelTests
```

- Rode a suíte num simulador limpo. Os simuladores "loop iPhone 16 Pro Max" e "iPad Air 13-inch (M4)" têm dados e login do app, e o sync em segundo plano quebra os testes de sync. Crie um temporário (`xcrun simctl create "loop testes" com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro-Max com.apple.CoreSimulator.SimRuntime.iOS-27-0`) e apague no fim.
- `scripts/dev-run.sh --test` roda a suíte inteira. Use só antes do merge.
- Testes de imagem (`*SnapshotTests`) renderizam com `ImageRenderer` e gravam PNG quando `SNAPSHOT_DIR` existe. Pelo `xcodebuild`, passe `TEST_RUNNER_SNAPSHOT_DIR=<pasta>` no ambiente.
- O esquema define `LOOP_TEST_HOST=1` e o app não inicia sync quando roda como host de teste (`AppConstants.testHostEnvironmentVariable`).

## Layout

- Mudança visual começa num mock aprovado. Depois de implementar, tire print no iPhone e no iPad e compare com o mock antes de propor commit.
- Para abrir no simulador com dados reais: `scripts/dev-run.sh`, que copia `garmin-data/snapshot/` (fora do git) para o simulador.
- Os prints de comparação usam o "loop iPhone 16 Pro Max" (tema escuro) e o "iPad Air 13-inch (M4)" (tema claro). O app restaura a rolagem, então arraste para o topo antes de capturar.
- Pasta `CaptureUITests/` e esquema `Capture` no `project.yml` são temporários de captura. Restaure o `project.yml` e apague a pasta antes do commit.
