import Foundation
import GarminAPI
import Insights
import LoopCore
import MFIT
import Testing
@testable import loop

@Suite struct MFITPauseTests {
    private let monday = Day(year: 2026, month: 12, day: 21)

    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "mfit-pause-\(UUID())")!
    }

    @Test func scheduleSkipsPausedDaysAndComesBackAlone() {
        let defaults = defaults()
        let program = MFITProgram(id: 1, title: "T", start: "2026-12-01", end: "2027-02-01", workouts: (0..<3).map {
            MFITWorkout(id: Int64($0), title: "Treino \($0)", order: $0, blocks: [], completions: [])
        })
        MFITPauseStore(defaults: defaults).save(MFITPauses.none.pausing(from: monday.adding(days: 1), until: Day(year: 2027, month: 1, day: 1)))
        let days = StrengthSchedule(defaults: defaults).workouts(program, from: monday.adding(days: -3), through: monday.adding(days: 14)).map(\.day)
        #expect(days == ["2026-12-18", "2027-01-01", "2027-01-04"])
    }

    @Test func returnOptionsAreNextMonthAndItsFirstMonday() {
        #expect(MFITReturnOptions.dates(today: monday.adding(days: 1)).map(\.iso) == ["2027-01-01", "2027-01-04"])
        #expect(MFITReturnOptions.dates(today: Day(year: 2026, month: 12, day: 30)).map(\.iso) == ["2027-02-01"])
        #expect(TrainerText.returnDay(Day(year: 2027, month: 1, day: 1)) == "sex, 1 jan")
    }

    @Test func onlyFutureMFITRecordsInsideThePauseLeaveTheWatch() {
        func record(_ day: Day, _ id: Int64) -> TrainerSentRecord {
            TrainerSentRecord(workoutId: id, signature: "", day: day.iso, kind: .strength)
        }
        let today = monday.adding(days: 1)
        let pauses = MFITPauses.none.pausing(from: today, until: monday.adding(days: 11))
        let records = [
            "mfit|a": record(monday, 1), "mfit|b": record(monday.adding(days: 2), 2),
            "mfit|c": record(monday.adding(days: 11), 3), "strength|d": record(monday.adding(days: 2), 4),
        ]
        #expect(TrainerSendWindow.paused(records, pauses: pauses, from: today).map(\.key) == ["mfit|b"])
    }

    @Test func pausesSyncBetweenDevices() {
        #expect(DeviceSyncConstants.trackedKeys.contains(StrengthConstants.mfitPausesDefaultsKey))
    }
}
