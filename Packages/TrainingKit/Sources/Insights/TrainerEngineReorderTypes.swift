import Foundation
import TrainingCore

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

public struct TrainerReorderDraft: Sendable, Equatable {
    public var week: Day
    public var today: Day
    public var days: [Day]
    public var workouts: [Day: TrainerWorkout]
    public var slots: [Day: Day]
    public var tray: [Day]
    public var missed: Set<Day>
    public var strength: [TrainerReorderStrength]
    public var strengthDays: [Day]

    public init(
        week: Day, today: Day, days: [Day], workouts: [Day: TrainerWorkout], slots: [Day: Day], tray: [Day], missed: Set<Day>,
        strength: [TrainerReorderStrength], strengthDays: [Day]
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
    }
}

public enum TrainerReorderWarningKind: String, Sendable, Equatable {
    case backToBack
    case eveOfLong
    case afterLong
}

public struct TrainerReorderFix: Sendable, Equatable {
    public var source: Day
    public var target: Day
    public var label: String

    public init(source: Day, target: Day, label: String) {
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
