import Foundation

struct IntroTrackState: Equatable {
    var dim = 0.0
    var lap = 0.0
    var morph = 0.0
    var drain = 0.0
    var score: Int?

    static let rest = IntroTrackState()
}

struct IntroSnapshot: Equatable {
    var score: Int?
    var workoutTitle: String?

    static let empty = IntroSnapshot()

    init(score: Int? = nil, workoutTitle: String? = nil) {
        self.score = score
        self.workoutTitle = workoutTitle
    }

    init(widget: WidgetSnapshot, now: Date, calendar: Calendar = .current) {
        guard calendar.isDate(widget.updatedAt, inSameDayAs: now) else {
            self.init()
            return
        }
        self.init(score: widget.score, workoutTitle: widget.workoutTitle.flatMap { $0.isEmpty ? nil : $0 })
    }

    static func load(now: Date = .now) -> IntroSnapshot {
        IntroSnapshot(widget: WidgetSharedConstants.load(), now: now)
    }
}
