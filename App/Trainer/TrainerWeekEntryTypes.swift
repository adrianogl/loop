import Foundation
import Insights
import LoopCore

struct TrainerWeekStrength: Identifiable {
    let dayIso: String
    var line: TrainerStrengthLine?
    var activity: WorkoutRowData?
    var showsDate = false

    var id: String {
        if let line { return "forca-\(dayIso)-\(line.id)" }
        return "forca-\(dayIso)-\(activity?.activityId ?? 0)"
    }

    var name: String {
        if let activity, line?.source != .mfit { return activity.title }
        return line?.name ?? activity?.title ?? TrainerStrengthConstants.workoutTitle
    }
    var isDone: Bool { activity != nil || line?.isDone == true }
}

struct TrainerWeekStrengthKey: Equatable {
    let start: Day
    let day: Day
    let revision: Int
    let pauses: MFITPauses
    let external: [TrainerExternalWorkout]
    let sessions: [TrainerStrengthSession]
    let claude: Data?
    let prefs: Data?
    let programModifiedAt: Date?
}

struct TrainerWeekStrengthPreview: Equatable {
    var minutes: Int?
    var adjustedName: String?
    var sets: TrainerWeekStrengthSets?
}

enum TrainerWeekEntry: Identifiable {
    case workout(TrainerWeekItem)
    case strength(TrainerWeekStrength)

    var id: String {
        switch self {
        case .workout(let item): item.id
        case .strength(let strength): strength.id
        }
    }

    var dayIso: String {
        switch self {
        case .workout(let item): item.dayIso
        case .strength(let strength): strength.dayIso
        }
    }

    var workout: TrainerWeekItem? {
        guard case .workout(let item) = self else { return nil }
        return item
    }

    var strength: TrainerWeekStrength? {
        guard case .strength(let strength) = self else { return nil }
        return strength
    }
}
