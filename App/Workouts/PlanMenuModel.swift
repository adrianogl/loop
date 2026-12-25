import Foundation
import Insights
import LoopCore

enum PlanMenuModel {
    private typealias C = PlanTopBarConstants

    static func links(strengthPlan: StrengthPlan?, strengthEnded: Bool, strengthSessions: [TrainerStrengthSession], courses: CourseLibrary) -> [PlanMenuLink] {
        let hasStrength = strengthPlan != nil || !strengthSessions.isEmpty
        return [
            PlanMenuLink(
                title: C.strengthPlan,
                subtitle: hasStrength ? MoreStatus.strength(plan: strengthPlan, ended: strengthEnded, sessions: strengthSessions) : nil,
                route: .strengthPlan
            ),
            PlanMenuLink(title: C.courses, subtitle: courses.courses.isEmpty ? nil : MoreStatus.courses(courses), route: .courses),
        ]
    }

    static func days(_ plan: TrainerPlan, start: WeekStart = .current) -> String {
        let order = start.isoWeekdays
        let running = order.indices.filter { plan.structure[order[$0]].map(TrainerPlanScreenConstants.runningKinds.contains) ?? false }
        let names = running.map { TrainerText.weekdayName(order[$0] - 1) }
        guard running.count > 2, let first = running.first, let last = running.last, last - first == running.count - 1 else {
            return names.joined(separator: ", ")
        }
        return C.dayRange(names[0], names[names.count - 1])
    }

    static func previousCycles(_ count: Int) -> PlanMenuLink? {
        count > 0 ? PlanMenuLink(title: C.previousCycles, subtitle: MoreText.cycles(count), route: .history) : nil
    }

    static func publishTime(minutes: Int) -> String {
        let date = Calendar.current.date(byAdding: .minute, value: minutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        return date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(WorkoutConstants.locale))
    }
}
