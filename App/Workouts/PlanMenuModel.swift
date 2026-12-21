import Foundation
import Insights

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

    static func previousCycles(_ count: Int) -> PlanMenuLink? {
        count > 0 ? PlanMenuLink(title: C.previousCycles, subtitle: MoreText.cycles(count), route: .history) : nil
    }

    static func publishTime(minutes: Int) -> String {
        let date = Calendar.current.date(byAdding: .minute, value: minutes, to: Calendar.current.startOfDay(for: .now)) ?? .now
        return C.publishFrom(date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(WorkoutConstants.locale)))
    }
}
