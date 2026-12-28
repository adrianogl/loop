import Foundation
import LoopCore
import Storage

private typealias C = TrainerWorkoutNameConstants

extension TrainerWorkoutName {
    public init(kind: TrainerDayKind, method: TrainerMethod? = nil, variant: TrainerVariant? = nil) {
        self = switch kind {
        case .threshold:
            switch (method, variant) {
            case (_, .referencePace?): C.referencePace
            case (.racePace?, _): C.racePace
            case (_, .continuousTempo?): C.tempo
            case (_, .progressiveThreshold?): C.progressiveThreshold
            default: C.threshold
            }
        case .vo2max:
            switch (method, variant) {
            case (.goalPace?, _): C.goalPace
            case (_, .hills?): C.hills
            case (_, .shortReps?): C.shortReps
            default: C.vo2max
            }
        case .long: C.long
        case .optionalEasy: variant == .fartlek ? C.fartlek : C.optional
        case .easy:
            switch variant {
            case .mediumLong?: C.mediumLong
            case .hillSprints?: C.hillRun
            default: C.easy
            }
        case .race: C.race
        case .off: C.off
        }
    }

    public init?(title: String) {
        let folded = Self.folded(title)
        guard let match = C.titled.first(where: { folded == Self.folded($0.short) || folded.hasPrefix(Self.folded($0.short) + " ") }) else { return nil }
        self = match
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: C.titleLocale)
    }

    public var article: String { C.articles[form] ?? "" }

    public var indefinite: String { "\(C.indefiniteArticles[form] ?? "") \(inline)" }

    public var ofArticle: String { C.ofPrefix + article }

    public var ofName: String { C.ofPrefix + withArticle }

    public func agreeing(_ masculine: String, _ feminine: String, _ masculinePlural: String, _ femininePlural: String) -> String {
        switch form {
        case .masculine: masculine
        case .feminine: feminine
        case .masculinePlural: masculinePlural
        case .femininePlural: femininePlural
        }
    }

    public var isPlural: Bool { form == .masculinePlural || form == .femininePlural }

    public var withArticle: String { "\(article) \(inline)" }

    public var sentenceStart: String { withArticle.prefix(1).uppercased() + withArticle.dropFirst() }
}

extension TrainerWorkout {
    public var name: TrainerWorkoutName { TrainerWorkoutName(kind: kind, method: method, variant: variant) }

    public var displayName: String { name.dayTitle }
}

extension ActivityRecord {
    public var prescribedName: TrainerWorkoutName? {
        workoutName.flatMap { TrainerWorkoutName(title: WorkoutTitle.clean($0)) }
    }

    public var comparisonName: TrainerWorkoutName? {
        prescribedName.flatMap { C.generic.contains($0) ? nil : $0 }
    }
}
