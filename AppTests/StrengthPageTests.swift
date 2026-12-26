import Foundation
import GarminAPI
import Insights
import LoopCore
import Testing
@testable import loop

@MainActor
@Suite struct StrengthPageTests {
    private typealias F = StrengthPageFixtures

    private func values(_ items: [DSStatItem]) -> [String] { items.map { "\($0.value) \($0.caption)" } }

    private func done(_ state: StrengthSetsState, workout: StrengthWorkout? = F.workout, session: StrengthSession = F.session, showsNext: Bool = true) -> StrengthDoneContent {
        StrengthDoneBuilder.content(StrengthDoneInput(session: session, workout: workout, state: state, previousBest: F.previousBest, showsNext: showsNext))
    }

    @Test func plannedMFITNumbersCountRestOncePerRound() {
        let content = StrengthPageBuilder.planned(mfit: F.workout)
        #expect(values(content.compactNumbers) == ["32 min tempo previsto", "6 exercícios", "18 séries"])
        #expect(values(content.wideNumbers).last == "7.560 kg volume previsto")
        #expect(content.heading == StrengthPageHeading(title: "Treino B, inferiores.", subtitle: "Do seu professor.", origin: "MFIT · na ordem do professor"))
        #expect(content.groups.map(\.header) == [nil, nil, "em sequência, descanso 60 s no fim da volta", nil, nil])
        #expect(content.groups.flatMap(\.rows).map(\.number) == [1, 2, 3, 4, 5, 6])
        #expect(content.groups.flatMap(\.rows).map(\.dose) == ["4 × 8", "3 × 10", "3 × 12", "3 × 12", "3 × 15", "2 × 40 s"])
        #expect(content.groups[4].rows[0].load == "peso corporal")
        #expect(StrengthPageText.legSets(content.muscles) == "16 das 18 séries são de perna.")
    }

    @Test func unknownRepetitionsAndLoadsHideTimeAndVolume() {
        let blocks = [
            StrengthBlock(exercises: [F.exercise("Supino", "BENCH_PRESS", detail: "até a falha")], sets: 3, restSeconds: 60),
            StrengthBlock(exercises: [F.exercise("Remada", "ROW", reps: 8, weight: 20, detail: "8 a 12 rep")], sets: 3, restSeconds: 60),
            StrengthBlock(exercises: [F.exercise("Rosca", "CURL", reps: 10, weight: 8, detail: "10 rep cada braço")], sets: 3, restSeconds: nil),
        ]
        let content = StrengthPageBuilder.planned(mfit: StrengthWorkout(id: 1, day: "", title: "A", blocks: blocks))
        #expect(values(content.wideNumbers) == ["3 exercícios", "9 séries"])
        let rows = content.groups.flatMap(\.rows)
        #expect(rows.map(\.dose) == ["3 séries", "3 × 8–12", "3 × 10"])
        #expect(rows.map(\.captions) == [["até a falha", "descanso 60 s"], ["descanso 60 s"], ["10 rep cada braço", "em sequência"]])
        #expect(rows[0].load == nil)
    }

    @Test func combinedBlockTakesTheTargetFromItsNote() {
        let pair = StrengthBlock(
            exercises: [StrengthExercise(name: "Agachamento", detail: nil, category: "SQUAT", exerciseKey: nil, reps: nil, seconds: nil)], sets: 3, restSeconds: 60, note: "12 rep"
        )
        let content = StrengthPageBuilder.planned(mfit: StrengthWorkout(id: 1, day: "", title: "A", blocks: [pair]))
        #expect(content.groups[0].rows[0].dose == "3 × 12")
    }

    @Test func trainerPageKeepsSwapAndPlanWeek() {
        let content = StrengthPageBuilder.planned(trainer: F.generated, day: F.day.iso, week: "semana 3 de 8", isClaude: false)
        #expect(content.heading == StrengthPageHeading(title: "Força de pernas.", subtitle: "Do seu plano.", origin: "Treinador · na academia · semana 3 de 8"))
        #expect(content.compactNumbers.first?.value == "\(Int(F.generated.estimatedMinutes.rounded())) min")
        #expect(content.groups[2].rows[0].captions == ["trocado por você · era Ponte de glúteo unilateral", "descanso 60 s"])
        #expect(content.groups[0].rows[0].detail == .trainer(F.generated.exercises[0], day: F.day.iso))
    }

    @Test func recordedSessionShowsTilesTopicsAndNextLoads() throws {
        let record = try #require(F.record())
        let content = done(.recorded(record))
        #expect(values(content.numbers) == [
            "41 min duração", "18 de 18 séries", "7.500 kg volume", "112 FC média", "148 FC máx", "6 de 10 esforço",
        ])
        let rows = content.groups.flatMap(\.rows)
        #expect(rows[0].tiles.map(\.fit) == [.asPlanned, .asPlanned, .above, .above])
        #expect(rows[1].tiles.map(\.fit) == [.asPlanned, .asPlanned, .below])
        #expect(rows[0].tiles[2].label == "Série 3, 8 repetições, 62,5 kg, acima do previsto")
        #expect(rows[5].tiles.map(\.value) == ["40 s", "40 s"])
        #expect(rows[5].tiles.map(\.load) == ["corpo", "corpo"])
        #expect(content.topics == [
            SummaryTopic(mark: .good, title: "Treino completo", detail: "As 18 séries feitas, em 41 minutos."),
            SummaryTopic(mark: .standout, title: "Recorde no agachamento livre", detail: "62,5 kg, 2,5 kg acima do anterior."),
            SummaryTopic(mark: .attention, title: "Faltaram 2 repetições no terra romeno", detail: "Foi na última série. O próximo treino mantém 50 kg."),
        ])
        #expect(content.nextTitle == "Próximo treino B")
        #expect(content.next.first { $0.name == "Terra romeno" }?.value == "50 kg =")
        #expect(content.next.last?.name == "Outros exercícios")
        #expect(content.exercisesNote == nil)
    }

    @Test func laterSessionHidesNextLoads() throws {
        let content = done(.recorded(try #require(F.record())), showsNext: false)
        #expect(content.next.isEmpty)
        #expect(content.topics.last?.detail == "Foi na última série.")
    }

    @Test func missingSetsAreNamed() throws {
        let sets = F.garminSets.filter { $0.category != "PLANK" }
        let content = done(.recorded(try #require(F.record(sets))))
        #expect(content.topics.first == SummaryTopic(mark: .attention, title: "Faltaram 2 séries", detail: "Prancha, 0 de 2."))
        #expect(content.groups[4].rows[0].emptySets == "Nenhuma série registrada")
        #expect(content.muscles?.sets == 16)
    }

    @Test func unmatchedSetsHideVolumeAndMissingClaims() throws {
        let sets = F.garminSets.filter { $0.category != "PLANK" } + [StrengthSet(category: "ROW", exerciseKey: nil, reps: 10, weight: 20)]
        let content = done(.recorded(try #require(F.record(sets))))
        #expect(!content.numbers.contains { $0.caption == "volume" })
        #expect(content.topics.first?.title == "16 de 18 séries identificadas")
        #expect(content.exercisesNote == "1 série do relógio não corresponde a nenhum exercício deste treino.")
    }

    @Test func everythingAsPlannedGetsASecondTopic() throws {
        let plan = StrengthPageBuilder.plan(F.workout)
        let full = Dictionary(uniqueKeysWithValues: plan.blocks.flatMap { block in
            block.exercises.map { ($0.id, Array(repeating: LiveStrengthSetResult(reps: $0.reps, seconds: $0.seconds, weight: $0.weight), count: block.rounds)) }
        })
        let content = done(.recorded(StrengthSetsRecord(activityId: 900, origin: .live, plan: plan, done: full)))
        #expect(content.topics.map(\.title) == ["Treino completo", "Tudo como previsto"])
    }

    @Test func withoutSetsShowsOnlyThePlan() {
        let content = done(.none)
        #expect(values(content.numbers) == ["41 min duração", "6 de 10 esforço", "112 FC média", "148 FC máx"])
        #expect(content.exercisesTitle == "Exercícios previstos")
        #expect(content.exercisesNote == "As séries deste treino não foram registradas. A lista mostra o que o professor passou.")
        #expect(content.topics.isEmpty && content.next.isEmpty && !content.showsFitLegend)
        #expect(content.groups.flatMap(\.rows).allSatisfy { $0.tiles.isEmpty && $0.emptySets == nil })
        #expect(done(.failed).exercisesNote?.hasPrefix("Não deu para buscar") == true)
    }

    @Test func withoutPlanShowsOnlyTheNumbers() {
        let content = done(.none, workout: nil)
        #expect(content.heading.title == "Força feita.")
        #expect(content.groups.isEmpty && content.muscles == nil)
        #expect(content.numbers.count == 4)
    }

    @Test func feminineNamesUseTheRightArticle() {
        #expect(StrengthPageText.inExercise("Mesa flexora") == "na mesa flexora")
        #expect(StrengthPageText.inExercise("Supino reto") == "no supino reto")
    }

    @Test func storeKeepsTheLiveRecordOverTheGarminOne() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "strength-sets-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StrengthSetsStore(url: url)
        let garmin = try #require(F.record())
        let live = StrengthSetsRecord(activityId: garmin.activityId, origin: .live, plan: garmin.plan, done: garmin.done)
        store.save(garmin)
        #expect(store.record(activityId: 900) == garmin)
        store.save(live)
        store.save(garmin)
        #expect(store.record(activityId: 900) == live)
        #expect(store.record(activityId: 1) == nil)
    }

    @Test func liveSnapshotBecomesARecordOnlyForItsActivity() {
        var session = LiveStrengthSession(plan: StrengthPageBuilder.plan(F.workout))
        session.done = ["b1e1": [LiveStrengthSetResult(reps: nil, weight: 60)]]
        let finish = StrengthLiveFinish(at: .now, saved: true, durationSeconds: 60, averageHeartRate: nil, activityId: 900, upload: .sent)
        let snapshot = StrengthLiveSnapshot(startedAt: .now, session: session, finish: finish)
        #expect(StrengthSetsModel.record(snapshot, activityId: 900)?.done["b1e1"]?.first?.reps == 8)
        #expect(StrengthSetsModel.record(snapshot, activityId: 901) == nil)
    }

    @Test func withoutClientTheStoredSeriesStay() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "strength-sets-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = StrengthSetsStore(url: url)
        let empty = StrengthSetsModel(store: store)
        await empty.load(activityId: 900, workout: F.workout, live: nil, client: nil)
        #expect(empty.state == .failed)
        await empty.load(activityId: 900, workout: nil, live: nil, client: nil)
        #expect(empty.state == .none)
        let record = try #require(F.record())
        store.save(record)
        let model = StrengthSetsModel(store: store)
        await model.load(activityId: 900, workout: F.workout, live: nil, client: nil)
        #expect(model.state == .recorded(record))
    }
}
