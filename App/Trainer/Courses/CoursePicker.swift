import Foundation
import Insights

enum CoursePicker {
    static func groups(courses: [SavedCourse], bound: CoursePickerGroup?) -> [CoursePickerGroup] {
        guard let bound, !bound.courses.isEmpty else {
            return courses.isEmpty ? [] : [CoursePickerGroup(title: "", courses: courses)]
        }
        let others = courses.filter { course in !bound.courses.contains { $0.id == course.id } }
        return [bound, CoursePickerGroup(title: CourseText.othersGroup, courses: others)]
    }

    static func detail(_ course: SavedCourse, in group: CoursePickerGroup) -> String {
        let summary = CourseText.sizeSummary(course)
        guard group.picked == course.id, group.courses.count > 1 else { return summary }
        return summary + CourseText.separator + note(group)
    }

    static func bound(_ options: CourseBindingOptions?, meters: Double) -> CoursePickerGroup? {
        guard let options, let title = CourseText.boundGroup(options.source) else { return nil }
        return CoursePickerGroup(title: title, courses: options.courses, picked: options.picked?.id, meters: meters, reason: options.reason)
    }

    private static func note(_ group: CoursePickerGroup) -> String {
        switch group.reason {
        case .closest: CourseText.closestNote(group.meters)
        case .flattest: CourseText.flattestNote
        case .nearestHill: CourseText.nearestHillNote
        }
    }

    static func choice(_ choice: CoursePickerChoice, standard: String?) -> CourseChoice? {
        guard choice.courseId != standard else { return nil }
        return choice.courseId.map(CourseChoice.course) ?? CourseChoice.none
    }
}
