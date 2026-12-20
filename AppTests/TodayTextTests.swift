import Foundation
import GarminAPI
import Testing
import LoopCore
@testable import loop

@Suite struct TodayTextTests {
    private static let date = "domingo, 20 de dezembro"

    @Test func subtitleCarriesTheSyncState() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(TodayText.subtitle(date: Self.date, sync: .idle, isStale: false, now: now) == Self.date)
        #expect(TodayText.subtitle(date: Self.date, sync: .running(progress: 0.42), isStale: false, now: now) == "\(Self.date) · sincronizando 42%")
        #expect(TodayText.subtitle(date: Self.date, sync: .running(progress: 0), isStale: true, now: now) == "\(Self.date) · sincronizando")
        #expect(TodayText.subtitle(date: Self.date, sync: .idle, isStale: true, now: now) == "\(Self.date) · atualizando")
        #expect(TodayText.subtitle(date: Self.date, sync: .finished(now.addingTimeInterval(-20)), isStale: false, now: now) == "\(Self.date) · atualizado agora")
        #expect(TodayText.subtitle(date: Self.date, sync: .failed(.missingKey), isStale: false, now: now) == "\(Self.date) · não sincronizou")
        let older = TodayText.subtitle(date: Self.date, sync: .finished(now.addingTimeInterval(-3_600)), isStale: false, now: now)
        #expect(older.hasPrefix("\(Self.date) · atualizado às "))
    }

    @Test func tomorrowLineStartsLowercase() {
        #expect(TodayText.tomorrow("Rodagem 11 km", detail: "57 min–1h00") == "Amanhã: rodagem 11 km · 57 min–1h00")
        #expect(TodayText.tomorrow("Limiar", detail: nil) == "Amanhã: limiar")
    }

    @Test func stepsLineJoinsBlocksAndRepeats() {
        let steps = [
            PlannedStep(kind: .active, meters: 10_400, target: .pace(fastest: 290, slowest: 304)),
            PlannedStep(kind: .other, repeats: 6, children: [
                PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 220, slowest: 226)),
                PlannedStep(kind: .recovery, meters: 100),
            ]),
        ]
        #expect(PlanText.stepsLine(steps) == "10,4 km 4:50–5:04/km + 6× 100 m 3:40–3:46/km")
        #expect(PlanText.stepsLine([]) == nil)
    }

    @Test func volumeLinkAveragesClosedWeeks() {
        let start = Day(iso: "2026-10-26")!
        let points = [50.0, 60, 70].enumerated().map { VolumePoint(start: start.adding(days: $0.offset * 7), kilometers: $0.element, plannedKm: nil, isCurrent: $0.offset == 2) }
        #expect(TodayText.volumeLink(VolumeSeries(points: points, average4Weeks: 0, adherence: nil, projectedKm: nil)) == "Últimas 3 semanas · média 55 km")
        #expect(TodayText.volumeLink(VolumeSeries(points: Array(points.prefix(1)), average4Weeks: 0, adherence: nil, projectedKm: nil)) == nil)
    }
}
