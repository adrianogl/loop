import Foundation
import LoopCore

public struct TrainerReorderStrength: Sendable, Equatable, Identifiable {
    public var id: UUID
    public var session: TrainerStrengthSession
    public var origin: Day
    public var day: Day?

    public init(session: TrainerStrengthSession, origin: Day, day: Day?) {
        self.id = session.id
        self.session = session
        self.origin = origin
        self.day = day
    }
}

public enum TrainerReorderSource: Hashable, Sendable {
    case planned(Day)
    case original(Day)

    public var day: Day {
        switch self {
        case .planned(let day), .original(let day): day
        }
    }
}

public struct TrainerReorderDraft: Sendable, Equatable {
    public var week: Day
    public var today: Day
    public var days: [Day]
    public var workouts: [TrainerReorderSource: TrainerWorkout]
    public var slots: [Day: TrainerReorderSource]
    public var tray: [TrainerReorderSource]
    public var missed: Set<TrainerReorderSource>
    public var strength: [TrainerReorderStrength]
    public var strengthDays: [Day]
    public var original: [TrainerWorkout]?
    public var restoredPast: [Day: TrainerWorkout]
    public var doneChoices: [Day: TrainerDoneChoice]

    public init(
        week: Day, today: Day, days: [Day], workouts: [TrainerReorderSource: TrainerWorkout], slots: [Day: TrainerReorderSource], tray: [TrainerReorderSource], missed: Set<TrainerReorderSource>,
        strength: [TrainerReorderStrength], strengthDays: [Day], original: [TrainerWorkout]? = nil, restoredPast: [Day: TrainerWorkout] = [:], doneChoices: [Day: TrainerDoneChoice] = [:]
    ) {
        self.week = week
        self.today = today
        self.days = days
        self.workouts = workouts
        self.slots = slots
        self.tray = tray
        self.missed = missed
        self.strength = strength
        self.strengthDays = strengthDays
        self.original = original
        self.restoredPast = restoredPast
        self.doneChoices = doneChoices
    }
}

public enum TrainerReorderWarningKind: String, Sendable, Equatable {
    case backToBack
    case eveOfLong
    case afterLong
    case strongLongRest
}

public struct TrainerReorderFix: Sendable, Equatable {
    public var source: TrainerReorderSource
    public var target: Day
    public var label: String

    public init(source: TrainerReorderSource, target: Day, label: String) {
        self.source = source
        self.target = target
        self.label = label
    }
}

public struct TrainerReorderWarning: Sendable, Equatable, Identifiable {
    public var kind: TrainerReorderWarningKind
    public var first: Day
    public var second: Day
    public var title: String
    public var text: String
    public var fix: TrainerReorderFix?

    public var id: String { kind.rawValue + first.iso }

    public init(kind: TrainerReorderWarningKind, first: Day, second: Day, title: String, text: String, fix: TrainerReorderFix?) {
        self.kind = kind
        self.first = first
        self.second = second
        self.title = title
        self.text = text
        self.fix = fix
    }
}

public struct StrengthWeekMove: Codable, Sendable, Equatable {
    public var sessionId: UUID
    public var from: Day
    public var to: Day?

    public init(sessionId: UUID, from: Day, to: Day?) {
        self.sessionId = sessionId
        self.from = from
        self.to = to
    }
}

public struct StrengthWeekEntry: Sendable, Equatable {
    public var session: TrainerStrengthSession
    public var origin: Day
    public var day: Day?

    public init(session: TrainerStrengthSession, origin: Day, day: Day?) {
        self.session = session
        self.origin = origin
        self.day = day
    }
}
