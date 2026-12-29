# Criar percursos Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Desenhar percursos no app e usar o mesmo percurso em treinos de várias distâncias, terminando na largada.

**Architecture:** `Metrics` ganha o cálculo do trajeto do treino sobre o percurso (`CourseRoute`), o arredondamento e o filtro do relevo. O motor passa a ajustar o ritmo pelo trajeto cortado. O app ganha o editor em MapKit e mostra o corte no treino do dia.

**Tech Stack:** Swift, SwiftUI, MapKit, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-28-criar-percursos-design.md`

## Global Constraints

- Tasks 1 e 2 mudam o motor: só com o modelo mais forte (`model: fable`).
- Sem comentários no código. Tipos em `*Types.swift`, constantes e textos fixos em `*Constants.swift` ou `*Text.swift`.
- Nenhum valor novo em `CourseOrigin` ou `CourseKind`. `prescriptionRulesVersion` não sobe.
- Nenhum modal abre outro. O editor é página empilhada em Percursos.
- Raio interno = externo − padding; componentes de `DesignSystem/`. Texto em pt-BR, distância em km.
- Nenhum teste ou fixture com coordenada das corridas reais. Usar a grade sintética de `CourseLibraryTests`.
- Worktree `.claude/worktrees/criar-percursos`, branch `feat/criar-percursos`; a entrega 2 está na branch `feat/desenhar-percurso`. Nenhuma task faz commit; um commit por entrega, com aprovação.
- Testes: `swift test --package-path Packages/LoopKit --filter <Suite>` e `xcodebuild test ... -only-testing:AppTests/<Suite>` com `-derivedDataPath DerivedData`, em simulador temporário sem login.

## Review Focus

- Aparelho com a versão anterior sincroniza a lista: os percursos abrem nos dois. Task 4.
- Treino já enviado com percurso vinculado: aparece como "mudou" uma vez e não fica reenviando. Task 3.
- Volta curta, como pista de 400 m: 10 km viram 25 voltas, sem virada. Task 1.
- Sem internet no meio do desenho: nada do que já foi desenhado se perde. Task 6.
- Tiro que atravessa o ponto de virar: a distância total do treino não muda. Task 2.

---

## Entrega 1: o corte

### Task 1: Trajeto e arredondamento

**Files:** Create `Packages/LoopKit/Sources/Metrics/CourseRoute.swift`, `CourseRouteTypes.swift`, `CourseRouteConstants.swift`; Test `Packages/LoopKit/Tests/MetricsTests/CourseRouteTests.swift`

**Interfaces — Produces:**

```swift
public enum CourseLegRole: Sendable, Equatable { case lap, out, back }
public struct CourseLeg: Sendable, Equatable {
    public let role: CourseLegRole
    public let from: Double
    public let to: Double
    public let startMeters: Double
    public let meters: Double
}
public struct CourseRoute: Sendable, Equatable {
    public let legs: [CourseLeg]
    public let finishGap: Double
    public var turns: [Double]
    public var reach: Double
    public func positions(of courseMeters: Double) -> [Double]
    public static func plan(kind: CourseKind, courseMeters: Double, workoutMeters: Double) -> CourseRoute
}
public enum CourseRounding { public static func nominalMeters(_ measured: Double) -> Double }
```

`from` e `to` são metros do percurso (`from > to` é o sentido contrário); `startMeters` é a posição no treino. `meters` passa de `abs(to - from)` só na sobra de até 100 m. `turns` são as posições no treino em que `out` vira `back`. `reach` é o ponto mais distante usado. `positions` devolve em ordem, sem repetir pontos a menos de 1 m. Constantes: `nearLapMeters = 500`, `overrunMeters = 100`, `roundingMeters = 500`, `roundingSlack = 50`.

- [ ] **Step 1: testes que falham**

| Teste | Entrada (tipo, L, T) | Esperado |
| --- | --- | --- |
| `shortOutAndBackTurnsAtHalf` | ida, 5.000, 8.000 | turns [4.000], reach 4.000, gap 0 |
| `longOutAndBackAddsAShortOne` | ida, 5.000, 12.000 | turns [5.000, 11.000] |
| `measuredExcessIsCutAtTheTurn` | ida, 5.040, 10.000 | turns [5.000] |
| `smallShortageOverrunsTheStart` | ida, 4.985, 10.000 | turns [4.985], 2 trechos, soma 10.000 |
| `shortLoopWorkoutTurnsBack` | volta, 18.206, 8.000 | turns [4.000] |
| `nearLoopKeepsTheLap` | volta, 18.206, 18.000 | turns [], gap 206 |
| `loopPlusExtra` | volta, 18.206, 20.000 | 3 trechos, turns [19.103], gap 0 |
| `trackLapsNeverTurn` | volta, 400, 10.000 | 25 trechos `lap`, turns [] |
| `marksRepeatOnTheWayBack` | ida, 5.000, 8.000; `positions(of: 2_100)` | [2.100, 5.900] |
| `marksBeyondTheTurnAreGone` | ida, 5.000, 8.000; `positions(of: 4_500)` | [] |

`roundsDown`: 9.970 → 10.000; 9.800 → 9.500; 10.300 → 10.000; 10.600 → 10.500; 18.206 → 18.000; 400 → 400. Em todos os casos do `plan`, a soma de `legs.meters` é `T` (tolerância 0,01) e os trechos são contíguos.

- [ ] **Step 2:** `swift test --package-path Packages/LoopKit --filter CourseRouteTests` → falha por tipo inexistente
- [ ] **Step 3:** implementar
- [ ] **Step 4:** mesmo comando → passa

### Task 2: Ritmo pelo trajeto cortado

**Files:** Modify `Metrics/CourseSegments.swift`, `Insights/TrainerEngineCourse.swift`, `docs/regras/prescricao.md` (seção Percursos); Test `MetricsTests/CourseSegmentsTests.swift`, `InsightsTests/TrainerEngineCourseTests.swift`

**Interfaces — Consumes:** `CourseRoute.plan`. **Produces:**

```swift
public static func segments(profile: [(distance: Double, altitude: Double)], route: CourseRoute, minimumMeters: Double = CourseSegmentsConstants.minimumSegmentMeters) -> [CourseSegment]
```

`CourseSegment.lap` passa a ser o índice do trecho em `route.legs`. A assinatura atual com `kind` e `meters` continua e delega para a nova. `TrainerEngine.coursed` mantém a assinatura.

Cada trecho recorta o perfil entre `from` e `to` antes de separar subida, plano e descida; no sentido contrário, espelha. Na sobra, a altitude fica parada.

- [ ] **Step 1: testes que falham**
  - `shortWorkoutMirrorsFromTheTurn`: perfil de 3 km plano + 2 km a 3%, ida, treino de 8 km → subida em 3.000–4.000, descida em 4.000–5.000, plano no resto.
  - `loopShorterThanTheLapComesBackTheSameWay`: volta de 10 km, treino de 8 km → o trecho 0 e o trecho 1 têm inclinações opostas.
  - `turnInsideARepKeepsTheTotal`: treino de 3 km + 5 × 1 km em percurso de ida → soma dos metros dos passos igual a `totalMeters`.
- [ ] **Step 2:** `--filter "CourseSegmentsTests|TrainerEngineCourseTests"` → os novos falham
- [ ] **Step 3:** implementar. Teste antigo só muda quando descreve a regra antiga de volta parcial; anotar quais no relatório
- [ ] **Step 4:** mesmo filtro e `--filter Trainer` → passa
- [ ] **Step 5:** em `prescricao.md`, trocar "Voltas e ida" pela tabela de corte da spec e incluir o arredondamento

### Task 3: O corte no treino do dia

**Files:** Modify `App/Trainer/Courses/CourseLibrary.swift`, `CourseLibraryTypes.swift`, `CourseLibraryConstants.swift` (sai `lapTolerance`), `CourseText.swift`, `CourseDayCard.swift`, `CourseMapView.swift`, `CourseStructure.swift`, `TrainerModel+Courses.swift`; Create `App/Trainer/Courses/CourseRouteText.swift`; Test `AppTests/CourseLibraryTests.swift`, `AppTests/CourseRouteTextTests.swift`, `AppTests/TrainerSendTests.swift`

**Interfaces — Consumes:** Task 1. **Produces:** `ResolvedCourse.route: CourseRoute` no lugar de `laps: Int`; `CourseRouteText.headline(_:)`, `.detail(_:)` e `.line(_:)`, todos `(ResolvedCourse) -> String`; `CourseText.nominal(_ course: SavedCourse) -> String`.

Textos fixos:

| Caso | `headline` | `detail` |
| --- | --- | --- |
| Volta da lagoa, 8 km | `Vire no km 4.` | `Largue no ponto verde e termine no mesmo lugar.` |
| Volta da lagoa, 18 km | `Uma volta.` | `O treino acaba 210 m antes da largada.` |
| Volta da lagoa, 20 km | `Uma volta e mais 1,8 km.` | `Depois da volta, vire no km 19,1. Termina na largada.` |
| Ida e volta de 10 km, 12 km | `Vire no km 5 e no km 11.` | `Largue no ponto verde e termine no mesmo lugar.` |
| Pista de 400 m, 10 km | `25 voltas.` | `Largue no ponto verde e termine no mesmo lugar.` |

Metros até a largada em dezenas. `CourseKind.outAndBack` aparece como "Ida e volta", com o total de ida e volta.

- [ ] **Step 1:** testes dos textos acima; em `TrainerSendTests`, `cutCourseIsSentOnce`: registro com a assinatura antiga → `.changed`; depois de gravar o novo → `.current`
- [ ] **Step 2:** rodar as três suítes → os novos falham
- [ ] **Step 3:** implementar o card conforme o mock: título do corte, mapa com o trecho usado cheio e o resto pontilhado, marcador de virar, altimetria do treino inteiro e "Subida no treino"
- [ ] **Step 4:** as três suítes passam
- [ ] **Step 5:** prints em iPhone, iPad na vertical e na horizontal, claro e escuro, comparados com o momento "No treino" do mock
- [ ] **Step 6:** atualizar `docs/telas.md`; suítes inteiras; propor commit da entrega 1

---

## Entrega 2: criar

### Task 4: Pontos no percurso salvo

**Files:** Modify `CourseLibraryTypes.swift`; Create `App/Trainer/Courses/CourseMarks.swift`; Test `AppTests/CourseMarksTests.swift`

**Interfaces — Produces:** `CourseMarkKind { water, crossing }`; `CourseMark { id: String, kind: CourseMarkKind, meters: Double, lat: Double, lon: Double }`; `SavedCourse.marks: [CourseMark]` (padrão `[]`, só codificado quando há pontos); `CourseMarks.suggested(path: [GarminCoursePoint], crossings: [Coordinate]) -> [CourseMark]`.

- [ ] **Step 1: testes que falham**
  - `oldDocumentStillDecodes`: JSON sem `marks` → `[]`.
  - `courseWithoutMarksKeepsTheOldShape`: JSON gerado não contém `marks`.
  - `suggestsNearbyCrossingsOnce`: pontos a 5, 30 e 90 m do início sobre o traçado e um a 20 m de lado → 2 pontos, em 5 e 90.
- [ ] **Step 2–4:** falha, implementar, passa (`CourseMarksTests`, `CourseLibraryTests`)

Um aparelho com a versão anterior que editar a lista apaga os pontos ao sincronizar. Instalar a versão nova no iPhone e no iPad no mesmo dia.

### Task 5: Altitude

**Files:** Create `Metrics/ReliefFilter.swift`, `Metrics/ReliefTile.swift`, `Metrics/ReliefConstants.swift`, `App/Trainer/Courses/Relief/ReliefStore.swift`, `App/Trainer/Courses/Relief/CourseAltitudeSource.swift`; Modify `docs/dados.md`, `README.md` (privacidade); Test `MetricsTests/ReliefTests.swift`, `AppTests/CourseAltitudeSourceTests.swift`

**Interfaces — Produces:**

```swift
public enum ReliefFilter { public static func filtered(_ altitudes: [Double]) -> [Double] }
public struct ReliefTile: Hashable, Sendable { public let x: Int; public let y: Int
    public static func pixel(lat: Double, lon: Double) -> (x: Double, y: Double)
    public static func meters(red: UInt8, green: UInt8, blue: UInt8) -> Double }
enum CourseAltitudeSource {
    static func recorded(_ path: [GarminCoursePoint], runs: [[GarminCoursePoint]]) -> [GarminCoursePoint]?
    static func relief(_ path: [GarminCoursePoint], store: ReliefStore) async -> [GarminCoursePoint]?
}
```

O percurso é reamostrado a cada 50 m. `filtered` aplica mediana e depois média em 11 amostras centradas, com janela menor nas pontas. Blocos em `https://s3.amazonaws.com/elevation-tiles-prod/terrarium/12/{x}/{y}.png`; metros = `R × 256 + G + B / 256 − 32768`; interpolação bilinear com o centro do pixel em +0,5, buscando o bloco vizinho na borda. Ler os bytes crus do PNG: conversão de cor muda a altitude. Cache em `Caches/relief/`, sem prazo. As corridas vêm das mesmas amostras de `WorkoutDetailModel.swift:97`, limitadas a 90 dias.

- [ ] **Step 1: testes que falham**
  - `decodesMeters`: (131, 32, 0) → 800; (128, 0, 0) → 0.
  - `spikeDisappears`: 41 amostras em 800 com uma em 830 → todas 800.
  - `steadyClimbSurvives`: rampa de 3% em 41 amostras → inclinação entre as amostras 10 e 30 igual a 3% (±0,1).
  - `recordedNeedsNinetyPercent`: corrida cobrindo 95% → altitude dela; 80% → `nil`; duas corridas de 50% → `nil`.
  - `failedTileReturnsNil`: store que falha → `nil`, sem altitude parcial.
- [ ] **Step 2–4:** falha, implementar, passa
- [ ] **Step 5:** documentar a fonte, os blocos e o crédito do relevo (Terrain Tiles, Mapzen/AWS Open Data) em `docs/dados.md`

### Task 6: Desenho

**Files:** Create em `App/Trainer/Courses/Editor/`: `CourseEditorModel.swift`, `CourseEditorTypes.swift`, `CourseEditorConstants.swift`, `CourseEditorText.swift`, `CourseRouter.swift`, `CourseEditorView.swift`, `CourseEditorMap.swift`; Modify `CourseListView.swift`; Test `AppTests/CourseEditorModelTests.swift`

**Interfaces — Consumes:** Tasks 1 e 5. **Produces:**

```swift
protocol CourseRouting: Sendable { func path(from: Coordinate, to: Coordinate) async throws -> [Coordinate] }
@MainActor @Observable final class CourseEditorModel {
    init(router: CourseRouting, start: Coordinate?)
    var kind: CourseKind
    var isFreehand: Bool
    private(set) var path: [GarminCoursePoint]
    private(set) var straightLegs: Int
    var measuredMeters: Double { get }
    var nominalMeters: Double { get }
    var canContinue: Bool { get }
    func tap(_ point: Coordinate) async
    func undo()
}
```

`AppleCourseRouter` usa `MKDirections` com `.walking`. O primeiro toque marca a largada. Na volta fechada, o trecho do último toque até a largada é recalculado a cada toque e não conta no desfazer. Toques são processados em fila; resposta de um trecho já desfeito é descartada. `canContinue` pede três toques na volta, dois na ida e volta, e nenhuma rota em andamento. Falha da rota vira linha reta e a tela diz "Sem rota neste trecho. Ficou uma linha reta."

- [ ] **Step 1: testes que falham** (router falso)
  - `loopClosesByItself`: 3 toques num quadrado de 1 km → último ponto igual à largada.
  - `outAndBackShowsTheTotal`: ida de 5.040 m → `measuredMeters` 10.080, `nominalMeters` 10.000.
  - `undoRemovesOneTap`: 3 toques e um desfazer → mesmo `path` de 2 toques.
  - `failedRouteBecomesAStraightLine`: router que falha no segundo trecho → pontos anteriores intactos, `straightLegs` 1.
  - `freehandSkipsTheRouter`: nenhuma chamada ao router.
  - `lateAnswerAfterUndoIsIgnored`.
- [ ] **Step 2–4:** falha, implementar, passa
- [ ] **Step 5:** tela conforme o momento "Desenhar"; em Percursos, "Criar percurso" vira o botão principal e "Adicionar curso do Garmin" o secundário. O mapa abre na largada da última corrida; sem corrida, na região do último percurso
- [ ] **Step 6:** VoiceOver: distância, subida e trechos retos lidos em texto; botões com rótulo

### Task 7: Marcar pontos e salvar

**Files:** Create `Editor/CourseMarksView.swift`; Modify `CourseEditorModel.swift`, `CrossingMap.swift`, `CourseSave.swift`, `CourseDetailView.swift`, `CourseDayCard.swift`, `CourseMapView.swift`; Test `AppTests/CourseEditorModelTests.swift`, `AppTests/CourseSaveTests.swift`

**Interfaces — Consumes:** Tasks 3, 4, 5, 6 e `CrossingMap.fetch`. **Produces:** `CourseEditorModel.marks`, `toggleMark(kind:near: Coordinate)`, `loadCrossings() async`, `save(name: String, binding: CourseWorkoutType?) async -> CourseSaveResult`.

Tocar a até 30 m de um ponto o remove; tocar no traçado marca o tipo selecionado. Cruzamentos: até 6 blocos, e a falha mostra "Não deu para buscar os cruzamentos." sem impedir de salvar. O crédito "© OpenStreetMap" aparece na lista de cruzamentos. Salvar mantém o fluxo atual do `CourseSave`: cria o curso no Garmin ou fica "Só no app". Nome e vínculo usam os mesmos campos de `CourseSaveView`.

- [ ] **Step 1: testes que falham**
  - `tapNearAMarkRemovesIt` (20 m) e `tapElsewhereAddsIt` (metros do ponto mais próximo do traçado).
  - `marksSurviveSaving`: `SavedCourse.marks` igual ao do editor.
  - `savesWithoutAltitudeOrCrossings`: relevo e cruzamentos falhando → percurso salvo, `alt` nulo, sem pontos sugeridos.
  - No dia: água em 2.100 m, treino de 8 km → `Água: km 2,1 · km 5,9`.
- [ ] **Step 2–4:** falha, implementar, passa
- [ ] **Step 5:** percurso sem altitude mostra "Sem altitude ainda" no detalhe e tenta de novo ao abrir
- [ ] **Step 6:** prints de "Lista", "Marcar pontos" e "No treino" na mesma matriz da Task 3

### Task 8: Textos e fechamento

**Files:** Modify `docs/telas.md`, `docs/instalacao.md`, `docs/dados.md`, `docs/regras/prescricao.md`, `README.md`, `server/landing/index.html`

- [ ] **Step 1:** documentar o editor, os pontos e as fontes; na landing, uma frase no trecho de percursos
- [ ] **Step 2:** suítes inteiras do app, do LoopKit e do servidor
- [ ] **Step 3:** no simulador sem login, desenhar uma volta e uma ida e volta de verdade, com e sem internet
- [ ] **Step 4:** revisão independente do diff e proposta de commit

## Depois do teste no relógio

Se o 965 mostrar os pontos junto com o treino, um plano próprio cobre o envio do curso cortado com `coursePoints` (`WATER`, `GENERIC`). Se não mostrar, o mesmo plano leva água e virada ao campo Etapas. A branch `feat/etapas-ida-volta`, ainda sem merge, mostra "Vire aqui" na metade de todo treino; numa volta completa isso fica errado e precisa usar `CourseRoute.turns`.
