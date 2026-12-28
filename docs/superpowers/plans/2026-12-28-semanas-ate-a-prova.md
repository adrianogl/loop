# Semanas até a prova Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mostrar as semanas até a prova no Hoje, no Plano e em Provas, e avisar quando a prova cai num ciclo que não reduz o volume.

**Architecture:** O `LoopKit` conta as semanas, acha a semana do ciclo e decide o aviso. O app transforma isso em texto num único arquivo (`RaceCountdownText`) e as três telas usam o mesmo texto. O carregador de metas do menu lateral passa a servir também o Hoje.

**Tech Stack:** Swift, SwiftUI, SwiftData, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-28-semanas-ate-a-prova-design.md`

## Global Constraints

- Não alterar `TrainerEngine*` nem `docs/regras/prescricao.md`. O código novo só lê o que o motor expõe.
- Sem comentários no código. Tipos em `*Types.swift`, constantes e textos fixos em `*Constants.swift`.
- Nenhum modal abre outro; usar `dsModal`.
- Contagem inclui a semana atual e usa `WeekStart.current`. O aviso começa em 4 semanas.
- Worktree `.claude/worktrees/prova-alvo`, branch `feat/semanas-ate-a-prova`. Conferir `git branch --show-current` antes de editar.
- Fazer rebase na `main` depois que `feat/forca-linha-propria` e `feat/evolucao-sem-cartoes` entrarem, antes da Task 4: as duas mexem em `docs/telas.md`, e a primeira também em `TrainerView.swift`, `TrainerModel.swift` e `TrainerTypes.swift`. Rebase só com aprovação.
- Um commit só, no fim, com aprovação. Nenhuma task faz commit.
- Testes do app: `xcodegen generate` e `xcodebuild test -project loop.xcodeproj -scheme loop -destination 'platform=iOS Simulator,name=loop testes' -derivedDataPath DerivedData -only-testing:AppTests/<Suite>`, num simulador temporário sem login.

## Review Focus

- Prova amanhã, mas na semana seguinte (hoje domingo, prova segunda): dizer "amanhã", não "2 semanas". Task 2.
- Semana que começa no domingo: a conta muda no dia em que a semana da tela muda. Task 1.
- Prova editada, apagada ou criada com o Hoje aberto: o bloco atualiza sem reabrir o app. Task 3.
- Plano dessa prova já agendado para depois do ciclo: o aviso não insiste. Task 1.
- Prova além dos ciclos previstos ou nos dias de entrada: não inventar semana do ciclo. Task 1.

---

### Task 1: Contagem, posição no ciclo e aviso no LoopKit

**Files:**
- Modify: `Packages/LoopKit/Sources/LoopCore/Day.swift`
- Create: `Packages/LoopKit/Sources/Insights/RaceInCycle.swift`, `RaceInCycleTypes.swift`, `RaceInCycleConstants.swift`
- Modify: `Packages/LoopKit/Sources/Insights/RaceOutlook.swift`
- Test: `Packages/LoopKit/Tests/LoopCoreTests/DayWeeksUntilTests.swift`, `Packages/LoopKit/Tests/InsightsTests/RaceInCycleTests.swift`

**Interfaces (Produces):**

```swift
extension Day { public func calendarWeeks(until other: Day, startingOn start: WeekStart = .current) -> Int }
public func targetRace(among races: [RaceRecord], today: Day) -> RaceRecord?
public enum RaceCyclePlacement: Equatable, Sendable { case week(Int, cycle: Int), afterPlan }
public enum RaceCycleAction: Equatable, Sendable { case createPlan, adjustWeek }
public struct RaceCycleNotice: Equatable, Sendable { public let taperWeeks: Int; public let action: RaceCycleAction }
public func raceCyclePlacement(_ plan: TrainerPlan, raceDay: Day, today: Day, startingOn start: WeekStart = .current) -> RaceCyclePlacement?
public func raceCycleNotice(_ plan: TrainerPlan, raceId: UUID, raceDay: Day, meters: Double, today: Day, startingOn start: WeekStart = .current) -> RaceCycleNotice?
```

- [ ] **Step 1: Testes da contagem**

```swift
@Test(arguments: [
    ("2026-12-28", "2027-04-04", 14), ("2027-01-03", "2027-04-04", 14), ("2027-01-04", "2027-04-04", 13),
    ("2026-12-28", "2027-06-13", 24), ("2027-03-29", "2027-04-04", 1), ("2027-04-04", "2027-04-04", 1), ("2027-04-04", "2027-04-05", 2),
])
func countsTheCurrentWeek(today: String, race: String, weeks: Int) {
    #expect(Day(iso: today)!.calendarWeeks(until: Day(iso: race)!, startingOn: .monday) == weeks)
}

@Test func followsTheConfiguredWeekStart() {
    let race = Day(iso: "2027-04-04")!
    #expect(Day(iso: "2027-04-03")!.calendarWeeks(until: race, startingOn: .sunday) == 2)
    #expect(Day(iso: "2027-04-03")!.calendarWeeks(until: race, startingOn: .monday) == 1)
}
```

- [ ] **Step 2: Testes de posição e aviso**, com um plano contínuo de Performance de 12 semanas que começa em 28/12/2026, criado como em `TrainerCycleFixtures`/`TrainerCyclePlanTests`, e `startingOn: .monday`:
  - prova em 14/02/2027 → `.week(7, cycle: 1)`; em 04/04/2027 → `.week(2, cycle: 2)`;
  - o mesmo plano com `continuous = false` e prova em 04/04/2027 → `.afterPlan`;
  - prova depois do `last` do último `cycleOutlook` → `nil`; prova numa semana com `number == nil` → `nil`;
  - aviso para 04/04/2027 com 15 km: hoje 07/03 (5 semanas) → `nil`; 08/03 (4 semanas) → `createPlan`, `taperWeeks == 2`; 29/03 → `adjustWeek`; 04/04 → `nil`;
  - com 10 km e longão no sábado, `taperWeeks == 1`;
  - `plan.next` com alvo do mesmo `raceId` → `nil`; de outra prova → aviso continua; `plan.cycle == nil` → `nil`;
  - `targetRace(among:)`: B em 10/01 e A em 04/04 → A; só B e C → a mais próxima; só passadas ou apagadas → `nil`.
- [ ] **Step 3: Rodar e ver falhar.** `swift test --package-path Packages/LoopKit --filter "DayWeeksUntilTests|RaceInCycleTests"`. Esperado: erro de compilação por símbolo inexistente.
- [ ] **Step 4: Implementar.**
  - A semana da prova no plano é `raceDay.weekStart(startingOn: start).mainISOWeekStart`, a mesma conversão de `week(displayedFrom:)`.
  - Ciclo atual: `number` da semana em `ownWeeks`. Ciclos previstos: itens `.forecast` de `TrainerEngine.cycleOutlook`, com dias desde `first` / 7 + 1.
  - `taperWeeks` chama `TrainerEngine.taperWeeks(for:structure:)`, interna do mesmo módulo.
  - `RaceInCycleConstants.noticeWeeks = 4`.
  - `targetRace(in:today:)` passa a chamar `targetRace(among:today:)`, que descarta `deletedAt != nil`.
- [ ] **Step 5: Rodar de novo**, com `GoalStandingsTests` e `RaceOutlookTests` no filtro. Esperado: tudo passa.

### Task 2: Textos da contagem e página de Provas

**Files:**
- Create: `App/Races/RaceCountdownText.swift`, `App/Races/RaceCountdownConstants.swift`
- Modify: `App/Races/RacesTypes.swift`, `RaceTargetBuilder.swift`, `RacesText.swift`, `NextRaceView.swift`
- Test: `AppTests/RaceCountdownTextTests.swift`

**Interfaces:**
- Consumes: `Day.calendarWeeks(until:startingOn:)`.
- Produces: `RaceTargetData.weeks: Int` e

```swift
enum RaceCountdownText {
    static func number(today: Day, race: Day, startingOn: WeekStart = .current) -> (value: String, unit: String)
    static func days(today: Day, race: Day) -> String?
    static func plan(today: Day, race: Day, startingOn: WeekStart = .current) -> String
    static func list(weeks: Int, days: Int, weather: String?) -> String
    static func title(weeks: Int, days: Int) -> String
}
```

- [ ] **Step 1: Testes**, com semana na segunda:

| Hoje → prova | `number` | `days` | `plan` |
| --- | --- | --- | --- |
| 28/12/2026 → 04/04/2027 | "14", " semanas" | "97 dias" | "prova em 14 semanas" |
| 30/03 → 04/04 | "é domingo", "" | "5 dias" | "prova domingo" |
| 03/04 → 04/04 | "é amanhã", "" | nil | "prova amanhã" |
| 04/04 → 05/04 | "é amanhã", "" | nil | "prova amanhã" |
| 04/04 → 04/04 | "é hoje", "" | nil | "prova hoje" |

```swift
#expect(RaceCountdownText.list(weeks: 14, days: 97, weather: nil) == "14 semanas · 97 dias")
#expect(RaceCountdownText.list(weeks: 2, days: 9, weather: "18°") == "2 semanas · 18°")
#expect(RaceCountdownText.list(weeks: 1, days: 5, weather: nil) == RacesText.daysText(5))
#expect(RaceCountdownText.list(weeks: 1, days: 5, weather: "18°") == "18°")
#expect(RaceCountdownText.list(weeks: 2, days: 1, weather: nil) == RacesText.daysText(1))
#expect(RaceCountdownText.title(weeks: 14, days: 97) == "em 14 semanas, 97 dias")
#expect(RaceCountdownText.title(weeks: 1, days: 5) == RacesText.countdownText(days: 5))
#expect(RaceCountdownText.title(weeks: 2, days: 1) == RacesText.countdownText(days: 1))
```

- [ ] **Step 2: Rodar `RaceCountdownTextTests` e ver falhar** na compilação.
- [ ] **Step 3: Implementar.** `RaceTargetBuilder` preenche `weeks`; `RacesText.timelineCaption` usa `list`; o cabeçalho de `NextRaceView` usa `title` + "."; `RacesText.listHeadline` não muda.
- [ ] **Step 4: Rodar** `RaceCountdownTextTests`, `RacesTextTests`, `RacesAndGoalsLayoutTests` e `NextRaceModelTests`. Esperado: passam.

### Task 3: Bloco Prova-alvo no Hoje

**Files:**
- Create: `App/Goals/RaceGoalsTypes.swift`, `App/Goals/RaceGoalsLoader.swift`, `App/Today/TodayRaceBlock.swift`, `App/Today/TodayGoalsSection.swift`
- Delete: `App/Sidebar/SidebarGoalsLoader.swift`
- Modify: `App/Sidebar/SidebarTypes.swift`, `SidebarGoalCards.swift`; `App/Today/TodayTypes.swift`, `TodayModel.swift`, `TodayView.swift`; `AppTests/TodayCardsSnapshotTests.swift`, `ReadinessStageSnapshotTests.swift`
- Test: `AppTests/RaceGoalsLoaderTests.swift`, `AppTests/TodayRaceBlockSnapshotTests.swift`

**Interfaces:**
- Consumes: `RaceCountdownText.number`, `.days`.
- Produces: `TargetRaceSummary` (o `SidebarRace` atual mais `id: UUID` e `predictionSeconds: Double?`) e `RaceGoals { race: TargetRaceSummary?; others: [GoalStanding] }`, os dois `Codable, Equatable, Sendable`; `RaceGoalsLoader.load/read/last` com as assinaturas de `SidebarGoalsLoader`; `RaceGoalsToken` no lugar de `SidebarGoalsToken`; `TodayRoute.race(UUID)`.

- [ ] **Step 1: Testes do carregador**, em container de memória: prova A sem meta → `race.goal == nil` e `others` só com as outras metas; prova A com meta → `race.goal?.targetSeconds == 3_600` e o `id` dela fora de `others`; sem prova futura → `race == nil`; com corridas de `TodayModelTests.store(withRace:goalSeconds: nil)`, `race.predictionSeconds != nil`.
- [ ] **Step 2: Rodar `RaceGoalsLoaderTests` e ver falhar** na compilação.
- [ ] **Step 3: Implementar o carregador.** `predictionSeconds` vem de `raceOutlook(distance:goalSeconds:efforts:today:).today`. O menu lateral usa os tipos novos e fica igual na tela. Em `TodayLoad`, `raceGoals: RaceGoals` substitui `goals`.
- [ ] **Step 4: Implementar as views.**
  - `TodayGoalsSection` mostra `RaceGoalsLoader.last ?? model.raceGoals` e recarrega com `RaceGoalsToken`, como `SidebarGoalCards`. Substitui `goalBlock` em `TodayView.cards`, na mesma posição.
  - `TodayRaceBlock`: `DSSectionHeader("Prova-alvo", data, chevron)`, número com `BrandFonts.number`, dias à direita, linha divisória e `GoalStandingRow` com `showsCountdown: false`. Sem meta: distância, "Definir meta" e a previsão de `RacesText.todayText`.
  - O bloco abre `TodayRoute.race(id)`, que mostra `NextRaceView(raceId:)`. "Definir meta" abre `RaceEditorSheet(raceId:)` por `dsModal`. São dois alvos de toque irmãos, não um botão dentro do outro.
  - Metas some quando `others` está vazio.
- [ ] **Step 5: Snapshot** do bloco com meta, sem meta, "é domingo" e fonte de acessibilidade, claro e escuro, no padrão de `TodayCardsSnapshotTests`.
- [ ] **Step 6: Rodar** `RaceGoalsLoaderTests`, `TodayRaceBlockSnapshotTests`, `TodayModelTests`, `TodayCardsSnapshotTests` e `ReadinessStageSnapshotTests`. Esperado: passam. Conferir os PNGs.
- [ ] **Step 7: Atualização ao vivo.** No simulador sem login, com o Hoje aberto, mudar a data da prova, tirar a meta e apagar a prova. O bloco acompanha cada mudança.

### Task 4: Prova no Plano

**Files:**
- Create: `App/Trainer/CyclePlan/TrainerCycleRaceSection.swift`, `TrainerCycleRaceText.swift`, `TrainerCycleRaceTypes.swift`
- Modify: `App/Trainer/CyclePlan/TrainerCycleCard.swift`; `App/Trainer/TrainerView.swift`, `TrainerModel.swift`, `TrainerTypes.swift`, `TrainerPlanPageText.swift`, `TrainerNewPlanView.swift`
- Test: `AppTests/TrainerCycleRaceTextTests.swift`, `AppTests/TrainerCyclePlanSnapshotTests.swift`

**Interfaces:**
- Consumes: `targetRace(among:today:)`, `raceCyclePlacement`, `raceCycleNotice`, `RaceCountdownText.plan` e `.number`.
- Produces: `TrainerRoute.race(UUID)`; `TrainerNewPlanView(initialRaceId: UUID? = nil)`; `TrainerPlanPageText.weekEyebrow(index:total:cells:race: String?)`; `TrainerCycleCard(..., race: TrainerRaceOption? = nil, onCreatePlan: () -> Void = {}, onAdjustWeek: () -> Void = {})`.

- [ ] **Step 1: Testes de texto** com as frases exatas do spec:
  - posição: `.week(2, cycle: 2)` → "cai na semana 2 do ciclo 2"; `.week(8, cycle: 1)` em ciclo não contínuo → "cai na semana 8 do ciclo"; `.afterPlan` → "depois do fim do ciclo";
  - aviso: os três corpos da seção "Texto do aviso";
  - eyebrow: `index: 1, total: 12`, fase base e "prova em 14 semanas" → "1 de 12 · base · prova em 14 semanas"; `race: nil` → igual a hoje; `index: nil` com prova → "prova em 14 semanas";
  - `weeksToTarget` de um plano com alvo em 04/04/2027: 14 em 03/01/2027 e `nil` depois da data.
- [ ] **Step 2: Rodar `TrainerCycleRaceTextTests` e ver falhar** na compilação.
- [ ] **Step 3: Implementar.**
  - `TrainerView` lê as provas com `@Query` e calcula o alvo com `targetRace(among:)`, para refletir edição na hora. A eyebrow usa `plan.target.date` quando `plan.target.kind == .race`.
  - A linha da prova fica no cartão entre `TrainerPhaseProgress` e Ciclos, e aparece também em ciclo não contínuo. O aviso vem logo abaixo, com `TrainerWarningLine` e `.ds(.secondary)`.
  - `initialRaceId` seleciona o modo Prova e a prova depois do `prefill` e do `continueCycle`, que podem trocar o modo.
  - "Ajustar a semana" abre `TrainerAdjustView(entry: TrainerAdjustEntry())` pelo `dsModal`.
  - `weeksToTarget` usa `calendarWeeks(until:)`.
- [ ] **Step 4: Snapshots** do cartão em quatro estados: 14 semanas, 3 semanas com aviso, semana da prova e sem prova.
- [ ] **Step 5: Rodar** `TrainerCycleRaceTextTests`, `TrainerCyclePlanSnapshotTests`, `TrainerPlanCardsSnapshotTests` e `TrainerCyclePlanModelTests`. Esperado: passam.
- [ ] **Step 6: Conferir o atalho no simulador sem login.** "Criar plano de prova" abre em Prova com a prova certa mesmo quando existe outra mais próxima; cancelar deixa o plano igual.

### Task 5: Documentação, comparação com o mock e entrega

**Files:**
- Modify: `docs/telas.md` (parágrafos de Hoje, Plano e Provas); `server/landing/index.html` (réplica do Hoje)

- [ ] **Step 1: Atualizar `docs/telas.md`** com o bloco no Hoje, a linha e o aviso no Plano e as semanas em Provas. Na landing, a réplica do Hoje tira de Metas a "Meia em 1:24:00", com "prova em 90 dias", e mostra essa prova num bloco Prova-alvo acima de Metas, com 13 semanas e 90 dias. Conferir as outras réplicas que mostram a mesma meta.
- [ ] **Step 2: Capturar** Hoje, Plano, Provas e página da prova no iPhone, no iPad vertical e no horizontal, claro e escuro, sem login. Comparar com o mock e corrigir as diferenças.
- [ ] **Step 3: Suíte inteira** antes do merge: `swift test --package-path Packages/LoopKit` e `scripts/dev-run.sh --test`. Esperado: sem falhas.
- [ ] **Step 4: Revisão** por um revisor em contexto novo e correção do que for bloqueante.
- [ ] **Step 5: Propor o commit** e esperar aprovação:

```
feat(provas): mostra as semanas até a prova no hoje e no plano

Novidade: Semanas até a prova
Detalhe: O Hoje mostra a prova-alvo com as semanas que faltam, e o Plano diz em que semana do ciclo ela cai. Se o ciclo não reduz o volume antes da prova, o app avisa.
Onde: hoje
```
