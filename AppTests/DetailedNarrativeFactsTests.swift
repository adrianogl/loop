import Foundation
import HealthImport
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@MainActor
@Suite struct DetailedNarrativeFactsTests {
    private typealias F = DetailedNarrativeFixtures
    private static let healthId = HealthMapping.activityId(UUID())

    private func request(_ records: [ActivityRecord], watch: WatchKind? = .garmin) throws -> DetailedNarrativeRequest {
        DetailedNarrativeFacts.request(try #require(try F.source(records, watch: watch)))
    }

    private func text(_ request: DetailedNarrativeRequest) throws -> String {
        DetailedNarrativePrompt.make(request).input
    }

    @Test func repeatsAreSentBlockByBlock() throws {
        let request = try request([F.record(F.repeats(), name: "VO2 Fulano")])

        #expect(request.blocks.map(\.id) == ["1", "2", "3"])
        #expect(request.blocks.map(\.title) == ["Aquecimento", "8 × 400 m", "3 × 200 m"])
        #expect(request.blocks[0].facts == ["3 km a 5:00/km.", "FC média: 140 bpm.", "Strides (acelerações curtas): 4 × 100 m."])
        #expect(request.blocks[1].facts.contains("8 tiros de 400 m."))
        #expect(request.blocks[1].facts.contains("Alvo: 3:50 a 3:56/km."))
        #expect(request.blocks[1].facts.contains("No alvo, contando até 3% mais rápido: 7 de 8."))
        #expect(request.blocks[1].facts.contains("Pace de cada um, em ordem: 1º 3:46, 2º 3:51, 3º 3:54, 4º 3:59, 5º 3:56, 6º 3:53, 7º 3:52, 8º 3:48"))
        #expect(request.blocks[1].facts.contains { $0.hasPrefix("Recuperação depois de cada um") && $0.contains("4º 1:30") })
        #expect(request.facts.contains("Nota do app: 90 de 100."))
        #expect(request.facts.contains("Prontidão do dia: 60 de 100."))
        #expect(request.facts.contains("Temperatura: 25 °C."))
    }

    @Test func runningIsSentKilometerByKilometer() throws {
        let request = try request([F.record(F.long, name: "Longão 16 km", id: F.garminId + 50, climbingKm: 15, pauseAtKm: 4)])

        #expect(request.blocks.isEmpty)
        #expect(request.facts.contains("Distância total: 16,0 km."))
        #expect(request.facts.contains { $0.hasPrefix("Pace de cada km: km 1 5:00, km 2 4:56") })
        #expect(request.facts.contains { $0.hasPrefix("Subida dos km com desnível, em metros: km 15 ") })
        #expect(request.facts.filter { $0.contains("arada") } == ["Paradas (duração em minutos e segundos): 1:32 no km 4"])
        #expect(request.facts.allSatisfy { $0.count <= 240 && !$0.contains(where: \.isNewline) })
    }

    @Test func longRunWithPaceBlocksStaysKilometerByKilometer() throws {
        let source = try #require(try F.source([F.record(F.repeats(), name: "Longão com blocos")]))

        #expect(source.blocks.isEmpty)
        #expect(DetailedNarrativeFacts.request(source).blocks.isEmpty)
    }

    @Test func nameplaceDateAndIdNeverLeaveTheApp() throws {
        let record = F.record(F.repeats(), name: "VO2 Fulano")
        let day = try #require(record.localDay)
        let sent = try text(request([record, F.record(F.repeats(heartRate: 166), name: "VO2 Fulano", id: F.garminId + 1, daysAgo: 7)]))

        for secret in ["Fulano", "Praça", "Cidade", "\(F.garminId)", day, "77", "Sono", "sono", "HRV", "latitude"] {
            #expect(!sent.contains(secret), "\(secret)")
        }
        #expect(sent.contains("de 7 dias antes"))
        #expect(sent.contains("FC média 6 bpm mais baixa que nesse treino anterior."))
    }

    @Test func healthAndStravaRunsCannotBeSent() {
        #expect(!DetailedNarrativePrivacy.canSend(Self.healthId))
        #expect(!DetailedNarrativePrivacy.canSend(StravaActivityId.make(1_000)))
        #expect(DetailedNarrativePrivacy.canSend(F.garminId))
    }

    @Test func scoresAndComparisonStayWhenTheHistoryHasHealthData() throws {
        let current = F.record(F.repeats(), name: "VO2")
        let health = F.record(F.repeats(), name: "VO2", id: Self.healthId, daysAgo: 7)
        for request in [try request([current, health]), try request([F.record(F.repeats(), name: "VO2")], watch: .appleWatch)] {
            #expect(!request.facts.contains { $0.contains("Nota do app") || $0.contains("Prontidão") || $0.contains("anterior") })
            #expect(!request.blocks.isEmpty)
        }
    }

    @Test func stravaRunIsNotUsedInTheComparison() throws {
        let strava = F.record(F.repeats(), name: "VO2", id: StravaActivityId.make(1_000), daysAgo: 7)
        let request = try request([F.record(F.repeats(), name: "VO2"), strava])

        #expect(!request.facts.contains { $0.contains("anterior") })
    }

    private func runs(_ specs: [(kilometers: Int, daysAgo: Int)]) -> [ActivityRecord] {
        specs.enumerated().map { index, spec in
            F.record(
                F.continuous(Array(repeating: 300, count: spec.kilometers), heartRates: Array(repeating: 140, count: spec.kilometers)), name: "Rodagem",
                id: F.garminId + 200 + Int64(index), daysAgo: spec.daysAgo
            )
        }
    }

    @Test func longestDistanceLooksAtTheWholeWindow() throws {
        let recent = (1 ... 9).map { (kilometers: 6, daysAgo: $0 * 3) }
        let longest = try request(runs([(12, 0)] + recent + [(10, 60)]))
        let notLongest = try request(runs([(12, 0)] + recent + [(14, 60)]))
        let outside = try request(runs([(12, 0)] + recent + [(14, 120)]))

        #expect(longest.facts.contains("Maior distância entre os treinos desse tipo dos últimos 90 dias, 2,0 km a mais que a segunda maior."))
        #expect(!notLongest.facts.contains { $0.hasPrefix("Maior distância") })
        #expect(outside.facts.contains { $0.hasSuffix("6,0 km a mais que a segunda maior.") })
    }

    @Test(arguments: [(12_040.0, false), (12_060.0, true)])
    func longestDistanceNeedsATenthOfAKilometer(meters: Double, isSent: Bool) throws {
        let records = runs([(12, 0), (12, 7), (8, 14)])
        records[0].distance = meters

        #expect(try request(records).facts.contains { $0.hasPrefix("Maior distância") } == isSent)
    }

    @Test func plannedDistanceIsTheOneOnTheScreen() throws {
        let record = F.record(F.easy, name: "Rodagem 10 km")
        let planned = DetailedNarrativeFacts.request(try #require(try F.source([record], plannedMeters: 12_000)))

        #expect(planned.facts.contains("Distância planejada: 12,0 km."))
        #expect(try request([F.record(F.easy, name: "Rodagem 10 km")]).facts.contains("Distância planejada: 10,0 km."))
    }

    @Test func blockWithoutFactsStaysOut() throws {
        var source = try #require(try F.source([F.record(F.repeats(), name: "VO2")]))
        let warmup = source.blocks[0]
        source.blocks[0] = DetailedBlock(id: warmup.id, role: warmup.role, title: warmup.title, size: warmup.size, noun: warmup.noun, pluralNoun: warmup.pluralNoun, meters: warmup.meters, pace: nil, heartRate: nil, target: warmup.target, reps: warmup.reps, strides: nil)

        #expect(DetailedNarrativeFacts.request(source).blocks.map(\.id) == ["2", "3"])
    }

    @Test func readinessStaysOutWithoutGarminDayData() throws {
        let source = try #require(try F.source([F.record(F.easy, name: "Rodagem 10 km")], stress: nil))

        #expect(source.readiness == nil)
        #expect(!DetailedNarrativeFacts.request(source).facts.contains { $0.contains("Prontidão") })
    }

    @Test func pausesRepeatTimesAndTheNextDayAreSent() throws {
        var source = try #require(try F.source([F.record(F.repeats(), name: "VO2")]))
        source.nextWorkout = "Rodagem, 10 km"
        let request = DetailedNarrativeFacts.request(source)

        #expect(request.blocks[1].facts.contains("Pausas fora do previsto, em minutos e segundos: depois do 4º 1:30 (previsto 1:00)"))
        #expect(request.blocks[1].facts.contains { $0.hasPrefix("Duração de cada um, em minutos e segundos: 1º 1:30") })
        #expect(request.facts.last == "Treino planejado para o dia seguinte: Rodagem, 10 km.")
        #expect(request.blocks.map(\.parts) == [
            [""], ["Começo, 1º ao 3º: 3:50/km", "Meio, 4º ao 5º: 3:58/km", "Fim, 6º ao 8º: 3:51/km", "Pausas"], ["Ritmo: 3:41/km", "Pausas"],
        ])
    }
}
