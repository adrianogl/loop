import Foundation
import HealthImport
import Insights
import LoopCore
import Storage
import SwiftData
import Testing
@testable import loop

@MainActor
@Suite struct DetailedSectionsTests {
    private typealias F = DetailedNarrativeFixtures
    private typealias X = DetailedSectionsFixtures
    private typealias Workout = DetailedSectionsFixtures.Workout

    private static let all: [NarrativeSectionKind] = [.summary, .workout, .heartRate, .worked, .compared, .context, .goal, .positive, .next]

    private func model(_ records: [ActivityRecord], readiness: Int? = 72, goals: [GoalRecord] = [], entries: [WorkoutGoalEntry] = []) throws -> DetailedAnalysisModel {
        let container = try F.container(records, readiness: readiness, goals: goals)
        return DetailedAnalysisModel(activityId: records[0].activityId, goalEntries: entries, plannedMeters: nil, context: container.mainContext)
    }

    private func kinds(_ model: DetailedAnalysisModel, _ gemini: DetailedNarrative? = nil) -> [NarrativeSectionKind] {
        WrittenAnalysis.resolve(gemini: gemini, apple: [:], drafts: model.drafts).sections.map(\.section.kind)
    }

    private func text(_ kind: NarrativeSectionKind, _ model: DetailedAnalysisModel) -> String {
        model.drafts.sections.first { $0.kind == kind }?.text ?? ""
    }

    private func both(_ records: [ActivityRecord]) throws -> (model: DetailedAnalysisModel, source: DetailedNarrativeSource) {
        let container = try F.container(records, readiness: 72)
        let id = records[0].activityId
        return (X.model(container, id: id), try #require(DetailedNarrativeSource.load(activityId: id, container: container, watch: .garmin)))
    }

    private func strong(_ id: Int64, heartRate: Double = 166, daysAgo: Int) -> ActivityRecord { F.record(F.repeats(heartRate: heartRate), name: "VO2 8x400", id: id, daysAgo: daysAgo) }

    @Test(arguments: DetailedSectionsFixtures.Workout.allCases) func everyKindOfWorkoutHasEverySectionInOrder(workout: DetailedSectionsFixtures.Workout) throws {
        let model = X.model(try X.container(workout))

        #expect(kinds(model) == Self.all)
        #expect(Self.all.map { NarrativeDraftConstants.sectionTitles[$0] } == [
            "Em resumo", "Como o treino evoluiu", "O que a FC mostra", "O que este treino trabalhou", "Comparado com os anteriores", "No contexto dos seus treinos", "Na sua meta",
            "O que saiu bem", "Para o próximo treino assim",
        ])
        #expect(DetailedScreenConstants.openingKinds + [.compared] + DetailedScreenConstants.closingKinds == Self.all)
    }

    @Test(arguments: DetailedSectionsFixtures.Workout.allCases) func appTextIsMadeOfWholeSentences(workout: DetailedSectionsFixtures.Workout) throws {
        let model = X.model(try X.container(workout))
        let texts = model.drafts.sections.flatMap { [$0.text] + $0.steps.map(\.text) } + model.drafts.parts.values.flatMap { $0.map(\.text) }

        for sentence in texts.flatMap(NarrativeNote.sentences) {
            #expect(sentence.hasSuffix("."), "\(sentence)")
            #expect(sentence.first?.isUppercase == true || sentence.first?.isNumber == true, "\(sentence)")
            #expect(!sentence.contains("desvio padrão") && !sentence.contains("mediana") && !sentence.contains("%@"), "\(sentence)")
        }
    }

    @Test func workoutTimeZonesAndEffectAreTold() throws {
        let model = X.model(try X.container(.vo2))

        #expect(text(.worked, model).hasPrefix("O objetivo de um treino de tiros é aumentar o VO2 máx, "))
        #expect(text(.worked, model).contains("foram 20:45 somados nos tiros. No treino inteiro, foram 15:00 em Z4–Z5."))
        #expect(text(.worked, model).hasSuffix("O relógio marcou 3,6 de efeito aeróbico, na faixa de melhora."))
    }

    @Test func raceHasNoObjective() throws {
        let race = X.measured(F.record(F.continuous(Array(repeating: 239, count: 10), heartRates: Array(repeating: 172, count: 10)), name: "Prova 10 km"), effect: 4.2, zones: [0, 0, 100, 1_800, 490])
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let entries = WorkoutGoalCheck.entries(record: race, runs: [race], blocks: [], goals: [goal])
        let model = try model([race], goals: [goal], entries: entries)

        #expect(model.analysis?.kind == .race)
        #expect(text(.worked, model).hasPrefix("Você correu por 39:50, com 38:10 em Z4–Z5."))
        #expect(text(.goal, model) == "A sua meta é 10 km em 40:00, ou 4:00/km. Você fez 10 km em 39:50: meta batida.")
        #expect(!kinds(model).contains(.compared))
    }

    @Test func timeBeatenOutsideARaceIsToldAsBeaten() throws {
        let run = F.record(F.continuous(Array(repeating: 239, count: 10), heartRates: Array(repeating: 160, count: 10)), name: "Rodagem 10 km")
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let entries = WorkoutGoalCheck.entries(record: run, runs: [run], blocks: [], goals: [goal])
        let model = try model([run], goals: [goal], entries: entries)

        #expect(model.analysis?.kind == .easy)
        #expect(text(.goal, model) == "A sua meta é 10 km em 40:00, ou 4:00/km. Você fez 10 km em 39:50: meta batida.")
    }

    @Test func slowEasyRunAtTheGoalDistanceKeepsThePaceComparison() throws {
        let run = F.record(F.continuous(Array(repeating: 300, count: 10), heartRates: Array(repeating: 140, count: 10)), name: "Rodagem 10 km")
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let entries = WorkoutGoalCheck.entries(record: run, runs: [run], blocks: [], goals: [goal])
        let text = text(.goal, try model([run], goals: [goal], entries: entries))

        #expect(entries.isEmpty)
        #expect(!text.contains("Você fez"))
        #expect(text.hasSuffix("É o esperado: rodagem é para correr leve, e não mostra se você está perto ou longe da meta."))
    }

    @Test func missedRaceGoalIsToldWithoutSofteningIt() throws {
        let race = F.record(F.continuous(Array(repeating: 243, count: 10), heartRates: Array(repeating: 172, count: 10)), name: "Prova 10 km")
        let goal = GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400)
        let entries = WorkoutGoalCheck.entries(record: race, runs: [race], blocks: [], goals: [goal])
        let text = text(.goal, try model([race], goals: [goal], entries: entries))

        #expect(text.hasPrefix("A sua meta é 10 km em 40:00, ou 4:00/km. Você fez 10 km em 40:30"))
        #expect(!text.contains("batida"))
    }

    @Test func tableShowsThisWorkoutAndUpToThreeOthers() throws {
        let records = [F.record(F.twelve, name: "VO2 12x400")] + [9, 16, 23, 30].map { strong(F.garminId + 1_000 + Int64($0), daysAgo: $0) }
        let rows = try model(records).compared

        #expect(rows.count == 4)
        #expect(rows.first == DetailedComparedRow(id: F.garminId, title: "Este, 12 × 400 m", pace: "3:50", heartRate: "158", isCurrent: true, isOtherFormat: false))
        #expect(rows[1] == DetailedComparedRow(id: F.garminId + 1_009, title: "1 de mar., 8 × 400 m", pace: "3:51", heartRate: "166", isCurrent: false, isOtherFormat: false))
        #expect(rows.dropFirst().map(\.id) == [1_009, 1_016, 1_023].map { F.garminId + $0 })
    }

    @Test func otherFormatIsMarkedAndNeverConcludesAnything() throws {
        func other() -> ActivityRecord { F.record(F.thresholds(pace: 236), name: "Tiros 3x2km", id: F.garminId + 1_100, daysAgo: 16) }
        let mixed = try model([F.record(F.twelve, name: "VO2 12x400"), strong(F.garminId + 1_101, daysAgo: 9), other()])
        let alone = try model([F.record(F.twelve, name: "VO2 12x400"), other()])

        #expect(mixed.compared.map(\.isOtherFormat) == [false, false, true])
        #expect(text(.compared, mixed).contains("O treino de 22 de fevereiro tem outro formato e fica só como referência."))
        #expect(alone.compared.map(\.isOtherFormat) == [false, true])
        #expect(alone.analysis?.compared.isEmpty == true)
        #expect(text(.compared, alone).hasPrefix("Nenhum treino dos últimos 90 dias tem o mesmo formato. O da tabela fica só como referência."))
        for word in ["mais rápido", "mais baixa", "gastando menos"] { #expect(!text(.compared, alone).contains(word)) }
    }

    @Test func missingDataTakesTheSectionAway() throws {
        let noHeartRate = F.continuous([300, 300, 300, 300, 300, 300], heartRates: [0, 0, 0, 0, 0, 0])
        let bare = F.record(SyntheticRun(steps: noHeartRate.steps, segments: noHeartRate.segments), name: "Rodagem 6 km")
        let samples = noHeartRate.samples.map { sample in
            var sample = sample
            sample.heartRate = nil
            return sample
        }
        bare.samplesData = try JSONEncoder().encode(samples)
        let (model, sent) = try both([bare])

        #expect(!kinds(model).contains(.heartRate) && !kinds(model).contains(.compared) && !kinds(model).contains(.goal))
        #expect(model.compared.isEmpty)
        #expect(!DetailedNarrativeFacts.request(sent).facts.contains { $0.hasPrefix("Meta") || $0.contains("FC") })
    }

    @Test func goalSectionNeedsATimeGoalAndPromisesNothing() throws {
        func time() -> GoalRecord { GoalRecord(kind: .time, distanceKm: 10, targetSeconds: 2_400) }
        func half() -> GoalRecord { GoalRecord(kind: .time, distanceKm: 21.0975, targetSeconds: 5_400) }
        func continuous() -> GoalRecord { GoalRecord(kind: .continuousLong, distanceKm: 18, paceSecondsPerKm: 330) }

        for workout in Workout.allCases {
            #expect(!kinds(X.model(try X.container(workout, goals: []))).contains(.goal))
            #expect(!kinds(X.model(try X.container(workout, goals: [continuous()]))).contains(.goal))
            let text = text(.goal, X.model(try X.container(workout, goals: [time(), half()])))
            #expect(text.contains("10 km em 40:00, ou 4:00/km") && text.contains("4:16/km"))
            for promise in ["vai conseguir", "você consegue", "vai bater", "previsão"] { #expect(!text.lowercased().contains(promise)) }
        }
        for workout in [Workout.longao, .rodagem] { #expect(text(.goal, X.model(try X.container(workout))).contains("É o esperado")) }
    }

    @Test func runsFromStravaOrHealthStayInTheAppTableOnly() throws {
        for id in [HealthMapping.activityId(UUID()), StravaActivityId.make(3_000)] {
            let records = [F.record(F.twelve, name: "VO2 12x400"), strong(F.garminId + 1_200, daysAgo: 9), strong(id, heartRate: 170, daysAgo: 16)]
            let (local, sent) = try both(records)
            let request = DetailedNarrativeFacts.request(sent)

            #expect(local.compared.contains { $0.id == id })
            #expect(sent.compared.isEmpty && sent.averages == nil && sent.longestGainKilometers == nil && sent.weekLoad == nil)
            #expect(!request.facts.contains { $0.contains("parecid") || $0.contains("anterior") || $0.contains("Carga") })
        }
        let other = F.record(F.thresholds(), name: "Tiros 3x2km", id: StravaActivityId.make(3_100), daysAgo: 16)
        let sent = try both([F.record(F.twelve, name: "VO2 12x400"), strong(F.garminId + 1_201, daysAgo: 9), other]).source
        #expect(sent.compared.isEmpty && !DetailedNarrativeFacts.request(sent).facts.contains { $0.contains("formato") || $0.contains("treino anterior") })
    }

    @Test func newFactsAreSentWithoutDatesOrNames() throws {
        let container = try X.container(.vo2)
        let request = DetailedNarrativeFacts.request(try #require(DetailedNarrativeSource.load(activityId: F.garminId, container: container, watch: .garmin)))
        let input = DetailedNarrativePrompt.make(request).input

        for fact in [
            "Objetivo desse tipo de treino: Aumentar o VO2 máx, o quanto de oxigênio o seu corpo consegue usar em esforço forte.", "Tempo somado nos tiros, em minutos e segundos: 20:45.",
            "Tempo em Z4–Z5 no treino inteiro: 15:00.", "Efeito aeróbico medido pelo relógio: 3,6, no nível \"melhora\".", "Este treino teve 4 tiros a mais que esse treino anterior.",
        ] { #expect(request.facts.contains(fact), "\(fact)") }
        #expect(request.blocks.first { $0.title == "12 × 400 m" }?.facts.contains("Sem o 1º, a diferença entre o mais rápido e o mais lento dos outros 11: 5 s/km.") == true)
        for secret in ["março", "fevereiro", "mar.", "fev.", "Praça", "Cidade", "\(F.garminId)", "2026"] { #expect(!input.contains(secret), "\(secret)") }
        #expect(request.facts.count <= DetailedNarrativeConstants.maxFacts)
    }

    @Test func aWrongNumberDropsOnlyItsSection() throws {
        let container = try X.container(.vo2)
        let request = DetailedNarrativeFacts.request(try #require(DetailedNarrativeSource.load(activityId: F.garminId, container: container, watch: .garmin)))
        let reply = DetailedNarrativeReply(sections: [
            .init(part: "summary", text: "Você fez 5,4 km nos tiros."), .init(part: "worked", text: "Foram 20:45 nos tiros e 15:00 em Z4–Z5."), .init(part: "compared", text: "A FC ficou 47 bpm mais baixa."),
            .init(part: "goal", text: "Os tiros saíram 10 s/km mais rápidos que a meta de 4:00/km."), .init(part: "positive", text: "Você vai correr em 38:12."),
        ])
        let accepted = DetailedNarrativeCheck.accepted(reply, request: request)
        let model = X.model(container)
        let written = WrittenAnalysis.resolve(gemini: accepted, apple: [:], drafts: model.drafts)

        #expect(accepted.sections?.map(\.kind) == [.summary, .worked, .goal])
        #expect(written.sections.map(\.section.kind) == Self.all)
        #expect(written.sections.filter { $0.source == .gemini }.map(\.section.kind) == [.summary, .worked, .goal])
    }

    @Test func savedTextsOfBothOldFormatsStillOpen() throws {
        let model = X.model(try X.container(.vo2))
        let oldest = DetailedNarrative(summary: "Foram 5,4 km nos tiros.", blocks: ["2": "Ritmo firme."])
        let first = WrittenAnalysis.resolve(gemini: oldest, apple: [:], drafts: model.drafts)
        #expect(first.oldSummary == "Foram 5,4 km nos tiros." && first.oldBlocks["2"] == "Ritmo firme.")
        #expect(first.sections.map(\.section.kind) == Array(Self.all.dropFirst(2)))
        #expect(first.sources.contains(.gemini))

        let json = #"{"blocks":{},"sections":[{"kind":"workout","text":"Você segurou o ritmo.","steps":[]},{"kind":"positive","text":"O fim foi forte.","steps":[]}],"parts":{"1":[{"title":"Ritmo","text":"Leve."},{"title":"Acelerações","text":"No fim."}]}}"#
        let current = try JSONDecoder().decode(DetailedNarrative.self, from: Data(json.utf8))
        let second = WrittenAnalysis.resolve(gemini: current, apple: [:], drafts: model.drafts)
        #expect(second.oldSummary == nil && second.sections.map(\.section.kind) == Self.all)
        #expect(second.sections.first { $0.section.kind == .workout }?.section.text == "Você segurou o ritmo.")
        #expect(second.sections.filter { $0.source == .gemini }.map(\.section.kind) == [.workout, .positive])
        #expect(second.parts["1"]?.map(\.part.title) == ["Ritmo", "Acelerações"] && second.parts["1"]?.allSatisfy { $0.source == .gemini } == true)
    }

    @Test func oldTextWithoutSummaryKeepsTheAppSections() throws {
        let model = X.model(try X.container(.vo2))
        let written = WrittenAnalysis.resolve(gemini: DetailedNarrative(summary: nil, blocks: ["2": "Ritmo firme."]), apple: [:], drafts: model.drafts)

        #expect(written.oldBlocks["2"] == "Ritmo firme.")
        #expect(written.sections.map(\.section.kind) == Self.all)
    }

    @Test func weekFactsThatExplainTheLoadFollowItsSentence() {
        let intervals = NarrativeNoteConstants.weekIntervals
        let note = NarrativeNote(sentences: ["Você chegou com a semana na média: 22,0 km nos 7 dias antes.", intervals], topics: ["semana"])

        #expect(note.missing(from: [], section: "Foram 22,0 km nos 7 dias antes.") == nil)
        #expect(note.missing(from: [], section: "")?.contains(intervals) == true)
    }

    @Test func savedTextOfTheCurrentFormatIsNotAskedAgain() async throws {
        let defaults = UserDefaults(suiteName: "sections-\(UUID().uuidString)")!
        let server = FakeSyncServer()
        let container = try X.container(.vo2)
        DetailedNarrativeStore(defaults: defaults).save(DetailedNarrative(blocks: [:], sections: [NarrativeSection(kind: .workout, text: "Você segurou o ritmo.")]), for: F.garminId)
        let narratives = DetailedNarrativeModel(container: container, defaults: defaults, gemini: GeminiFixtures.model(server, defaults: defaults), apple: GeminiFixtures.apple(defaults), now: { F.now })
        narratives.watch = { .garmin }
        narratives.isActive = { true }

        narratives.open(F.garminId, drafts: X.model(container).drafts)
        await narratives.finish()

        #expect(server.requests.isEmpty)
        #expect(narratives.narrative(F.garminId)?.sections?.first?.text == "Você segurou o ritmo.")
    }

    @Test func geminiSectionWithoutDataIsLeftOut() throws {
        let model = X.model(try X.container(.vo2, goals: []))
        let gemini = DetailedNarrative(blocks: [:], sections: [NarrativeSection(kind: .summary, text: "Bom treino."), NarrativeSection(kind: .goal, text: "Não há meta cadastrada.")])

        #expect(!kinds(model, gemini).contains(.goal))
    }

    @Test(arguments: DetailedSectionsFixtures.Workout.allCases) func requestFitsTheReservedSize(workout: DetailedSectionsFixtures.Workout) throws {
        let source = try #require(DetailedNarrativeSource.load(activityId: F.garminId, container: try X.container(workout), watch: .garmin))
        let body = try #require(GeminiClient.body(DetailedNarrativePrompt.make(DetailedNarrativeFacts.request(source))))

        #expect(body.count <= GeminiConstants.typicalTextBytes)
    }

    @Test func complementLeavesOutTheExplanationOfWhatIsAlreadyWritten() throws {
        let model = X.model(try X.container(.longao))
        let gemini = DetailedNarrative(blocks: [:], sections: [
            NarrativeSection(kind: .heartRate, text: "Para o mesmo ritmo, a FC subiu 4%."), NarrativeSection(kind: .context, text: "Você fez 36,0 km nos 7 dias antes da corrida, contra 35,0 km por semana nas 4 semanas anteriores."),
        ])
        let written = WrittenAnalysis.resolve(gemini: gemini, apple: [:], drafts: model.drafts)
        let notes = written.sections.flatMap(\.notes).joined(separator: " ")

        #expect(!notes.contains(NarrativeNoteConstants.driftNormalLong) && !notes.contains(NarrativeNoteConstants.driftNormal))
        #expect(!notes.contains("nem mais carregado"))
        #expect(notes.contains("A sua prontidão no dia era 72."))
    }

    @Test func complementDoesNotRepeatTheTableOrTheChart() throws {
        let model = X.model(try X.container(.longao))
        let gemini = DetailedNarrative(blocks: [:], sections: [
            NarrativeSection(kind: .compared, text: "Você correu 4 s/km mais rápido que no treino anterior."), NarrativeSection(kind: .heartRate, text: "A FC subiu pouco."),
        ])
        let written = WrittenAnalysis.resolve(gemini: gemini, apple: [:], drafts: model.drafts)
        let notes = Dictionary(uniqueKeysWithValues: written.sections.map { ($0.section.kind, $0.notes.joined(separator: " ")) })

        #expect(notes[.heartRate]?.contains("4%") == true)
        #expect(notes[.heartRate]?.contains(NarrativeNoteConstants.driftNormalLong) == true)
        #expect(notes[.compared]?.contains("s/km") == false && notes[.compared]?.contains("bpm") == false)
    }
}
