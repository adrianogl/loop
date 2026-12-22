import Foundation
import Testing
import LoopCore
@testable import loop

@Suite struct PlannedUntilEndTests {
    private let today = Day(iso: "2026-11-21")!

    @Test func endIsTheLatestOfPrescriptionAndPlan() {
        #expect(WorkoutListModel.plannedEnd(today: today, mfitEnd: "2027-01-15", planEnd: Day(iso: "2026-12-20")) == Day(iso: "2027-01-15"))
        #expect(WorkoutListModel.plannedEnd(today: today, mfitEnd: nil, planEnd: Day(iso: "2026-12-20")) == Day(iso: "2026-12-20"))
        #expect(WorkoutListModel.plannedEnd(today: today, mfitEnd: nil, planEnd: nil) == today.adding(days: WorkoutConstants.plannedDays))
        #expect(WorkoutListModel.plannedEnd(today: today, mfitEnd: "2026-11-22", planEnd: nil) == today.adding(days: WorkoutConstants.plannedDays))
        #expect(WorkoutListModel.plannedEnd(today: today, mfitEnd: "2028-01-01", planEnd: nil) == today.adding(days: WorkoutConstants.plannedMaxDays))
    }
}
