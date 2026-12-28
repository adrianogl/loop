import Foundation
import Testing
@testable import RemoteSync

@Suite struct WatchFaceTests {
    @Test func clampsToServerLimits() {
        let face = WatchFace(
            vo2Delta: 30,
            weekPlannedKm: -2,
            weekDoneKm: 5_000,
            workout: String(repeating: "a", count: 50),
            workoutShape: [[0, 9], [150, 0]] + Array(repeating: [1, 1], count: 30),
            raceName: "",
            raceGoal: 0,
            racePrediction: 6_000
        )

        #expect(face.vo2Delta == 20)
        #expect(face.weekPlannedKm == 0)
        #expect(face.weekDoneKm == RemoteSyncConstants.watchFaceWeekKmLimit)
        #expect(face.workout?.count == 40)
        #expect(face.workoutShape?.count == 24)
        #expect(face.workoutShape?.prefix(2).map { $0 } == [[1, 5], [100, 1]])
        #expect(face.raceName == nil)
        #expect(face.raceGoal == nil)
        #expect(face.racePrediction == 6_000)
    }

    @Test func keepsTenValidEventsWithTrimmedTitles() {
        let events = [
            WatchEvent(start: 0, title: "Sem horário"),
            WatchEvent(start: 1_794_908_700, title: ""),
            WatchEvent(start: 1_794_908_700, title: String(repeating: "a", count: 50)),
            WatchEvent(start: 1_794_910_000, title: "Daily MEF"),
            WatchEvent(start: 1_794_920_000, title: "Refinamento"),
        ] + (0..<10).map { WatchEvent(start: 1_794_930_000 + $0, title: "Evento") }

        let face = WatchFace(events: events)

        #expect(face.events?.count == 10)
        #expect(face.events?.first?.title.count == 40)
        #expect(face.events?[2].title == "Refinamento")
        #expect(WatchFace(events: nil).events == nil)
    }

    @Test func nextRunsAndRaceDropWhatTheServerWouldReject() {
        let runs = [WatchNextRun(day: "2026-12-29", title: "")] + (0..<9).map { WatchNextRun(day: "2026-12-3\($0 % 2)", title: "Rodagem \($0) km") }
        let face = WatchFace(nextRuns: runs, nextRace: WatchNextRace(name: String(repeating: "a", count: 50), day: "2027-04-04", prediction: 0))

        #expect(face.nextRuns?.count == 7)
        #expect(face.nextRuns?.first?.title == "Rodagem 0 km")
        #expect(face.nextRace?.name.count == 40)
        #expect(face.nextRace?.prediction == nil)
        #expect(WatchFace(nextRuns: []) == WatchFace())
    }

    @Test func weekDoneKmIsLeftOutWhenMissing() throws {
        let missing = String(decoding: try JSONEncoder().encode(WatchFace(weekPlannedKm: 50)), as: UTF8.self)
        let sent = String(decoding: try JSONEncoder().encode(WatchFace(weekPlannedKm: 50, weekDoneKm: 12.4)), as: UTF8.self)

        #expect(!missing.contains("weekDoneKm"))
        #expect(sent.contains("\"weekDoneKm\":12.4"))
    }

    @Test func standardLayoutIsLeftOutAndChosenLayoutIsSent() throws {
        let standard = String(decoding: try JSONEncoder().encode(WatchFace(weekPlannedKm: 50, layout: .standard)), as: UTF8.self)
        let chosen = WatchFaceLayout(middle: .race, footer: .workout, nextWeek: false, seconds: false, weather: true)
        let face = WatchFace(weekPlannedKm: 50, layout: chosen)
        let sent = try JSONEncoder().encode(face)

        #expect(!standard.contains("layout"))
        #expect(try JSONDecoder().decode(WatchFace.self, from: sent).layout == chosen)
        let object = try #require(JSONSerialization.jsonObject(with: sent) as? [String: Any])
        let layout = try #require(object["layout"] as? [String: Any])
        #expect(layout["middle"] as? String == "race")
        #expect(layout["footer"] as? String == "workout")
        #expect(layout["nextWeek"] as? Bool == false)
    }

    @Test func badgeIsSentWithTitleDayAndStreak() throws {
        let badge = try #require(WatchFaceBadge(title: "Longão 20 km", day: "2026-12-06", streak: 7))
        let sent = try JSONEncoder().encode(WatchFace(badge: badge))
        let object = try #require(JSONSerialization.jsonObject(with: sent) as? [String: Any])
        let body = try #require(object["badge"] as? [String: Any])

        #expect(body["title"] as? String == "Longão 20 km")
        #expect(body["day"] as? String == "2026-12-06")
        #expect(body["streak"] as? Int == 7)
        #expect(!String(decoding: try JSONEncoder().encode(WatchFace(weekPlannedKm: 50)), as: UTF8.self).contains("badge"))
    }

    @Test func badgeClampsToServerLimits() {
        let long = WatchFaceBadge(title: String(repeating: "é", count: 40), day: "2026-12-06", streak: 900)

        #expect(long?.title.unicodeScalars.count == 32)
        #expect(long?.streak == 520)
        #expect(WatchFaceBadge(title: "Longão", day: "2026-12-06", streak: 0)?.streak == nil)
        #expect(WatchFaceBadge(title: "", day: "2026-12-06", streak: 3) == nil)
        #expect(WatchFaceBadge(title: "Longão\n20 km", day: "2026-12-06", streak: 3) == nil)
        #expect(WatchFaceBadge(title: "Longão", day: "2026-02-30", streak: 3) == nil)
    }

    @Test func readinessWithoutFaceOmitsKey() throws {
        let body = try String(decoding: JSONEncoder().encode(WatchReadiness(day: "2026-11-13", score: 62, verdict: "Moderado")), as: UTF8.self)

        #expect(!body.contains("face"))
    }

    @Test func faceWithoutScoreOmitsScoreAndVerdict() throws {
        let readiness = WatchReadiness(day: "2026-11-14", score: nil, verdict: nil, face: WatchFace(raceName: "LIVE!21K"))
        let body = try String(decoding: JSONEncoder().encode(readiness), as: UTF8.self)

        #expect(!body.contains("score"))
        #expect(!body.contains("verdict"))
        #expect(body.contains("LIVE!21K"))
    }

    @Test func emptyAgendaIsSentButMissingAgendaIsLeftOut() throws {
        let empty = WatchFace(events: [])
        let missing = WatchFace(events: nil)

        #expect(empty.events == [])
        #expect(missing.events == nil)
        let encoded = String(data: try JSONEncoder().encode(missing), encoding: .utf8) ?? ""
        #expect(!encoded.contains("events"))
    }

    @Test func runKeepsValidPlanAndEncodesCompactArrays() throws {
        let steps = [[0, 3_000, 0, 345, 330, 0, 0, 0, 0, 0, 2], [2, 1_000, 0, 246, 240, 1, 2, 1, 5, 0, 5], [3, 0, 150, 0, 0, 1, 0, 0, 0, 0, 0]]
        let blocks = [
            WatchFaceRunBlock(kind: 0, meters: 3_000, slow: 345, fast: 330, reps: 0, name: "Aquec. 3 km"),
            WatchFaceRunBlock(kind: 2, meters: 5_000, slow: 246, fast: 240, reps: 5, name: "5 × 1 km"),
        ]
        let run = try #require(WatchFaceRun(day: "2026-12-02", label: "VO2", total: 8_000, steps: steps, blocks: blocks))

        let body = try String(decoding: JSONEncoder().encode(WatchFace(run: run)), as: UTF8.self)

        #expect(body.contains("\"v\":2"))
        #expect(body.contains("\"label\":\"VO2\""))
        #expect(body.contains("\"blocks\":[[0,3000,345,330,0,\"Aquec. 3 km\"],[2,5000,246,240,5,\"5 × 1 km\"]]"))
        #expect(!body.contains("ring"))
        #expect(!body.contains("heat"))
        let decoded = try JSONDecoder().decode(WatchFace.self, from: Data(body.utf8))
        #expect(decoded.run == run)
    }

    @Test func runOutsideLimitsIsDropped() {
        let step = [1, 1_000, 0, 300, 290, 0, 0, 0, 0, 0, 4]
        let block = WatchFaceRunBlock(kind: 1, meters: 1_000, slow: 300, fast: 290, reps: 0, name: "Limiar 1 km")
        func run(
            total: Int = 1_000, steps: [[Int]]? = nil, blocks: [WatchFaceRunBlock]? = nil, day: String = "2026-12-02", label: String = "LIMIAR"
        ) -> WatchFaceRun? {
            WatchFaceRun(day: day, label: label, total: total, steps: steps ?? [step], blocks: blocks ?? [block])
        }
        func named(_ name: String) -> [WatchFaceRunBlock] {
            [WatchFaceRunBlock(kind: 1, meters: 1_000, slow: 300, fast: 290, reps: 0, name: name)]
        }

        #expect(run() != nil)
        #expect(run(steps: Array(repeating: step, count: 81)) == nil)
        #expect(run(steps: []) == nil)
        #expect(run(steps: [[1, 50_001, 0, 0, 0, 0, 0, 0, 0, 0, 0]]) == nil)
        #expect(run(steps: [[1, 0, 7_201, 0, 0, 0, 0, 0, 0, 0, 0]]) == nil)
        #expect(run(steps: [[1, 1_000, 0, 119, 100, 0, 0, 0, 0, 0, 0]]) == nil)
        #expect(run(steps: [[1, 1_000, 0, 300, 290, 1, 0, 0, 0, 0, 0]]) == nil)
        #expect(run(steps: [[1, 1_000, 0, 300, 290, -1, 0, 0, 0, 0, 0]]) == nil)
        #expect(run(steps: [[1, 1_000, 0, 300, 290, 0, 0, 0, 0, 1, 0]]) == nil)
        #expect(run(steps: [[1, 1_000, 0, 300]]) == nil)
        #expect(run(day: "2026-13-01") == nil)
        #expect(run(steps: [[1, 1_000, 0, 300, 290, 0, 0, 0, 0, 0, 6]]) == nil)
        #expect(run(steps: [[1, 1_000, 0, 300, 290, 0, 0, 0, 0, 0]]) == nil)
        #expect(run(label: "REGENERATIVO") != nil)
        #expect(run(label: String(repeating: "A", count: 15)) == nil)
        #expect(run(label: "") == nil)
        #expect(run(label: "LI\nMIAR") == nil)
        #expect(run(blocks: []) == nil)
        #expect(run(blocks: Array(repeating: block, count: 20)) != nil)
        #expect(run(blocks: Array(repeating: block, count: 21)) == nil)
        #expect(run(blocks: named("")) == nil)
        #expect(run(blocks: named("Desaq. 12,5k")) != nil)
        #expect(run(blocks: named("Desaq. 12,5 k")) == nil)
        #expect(run(blocks: named("Z2\n6 km")) == nil)
        #expect(run(blocks: [WatchFaceRunBlock(kind: 5, meters: 1_000, slow: 0, fast: 0, reps: 0, name: "X")]) == nil)
        #expect(run(blocks: [WatchFaceRunBlock(kind: 1, meters: 200_001, slow: 0, fast: 0, reps: 0, name: "X")]) == nil)
        #expect(run(blocks: [WatchFaceRunBlock(kind: 1, meters: 1_000, slow: 100, fast: 0, reps: 0, name: "X")]) == nil)
        #expect(run(blocks: [WatchFaceRunBlock(kind: 2, meters: 1_000, slow: 0, fast: 0, reps: 81, name: "X")]) == nil)
    }
}
