import Foundation
import WorkoutAnalysis

public enum DetailedPurpose {
    private typealias C = DetailedPurposeConstants

    public static func text(kind: RunKind, name: String, repeatMeters: Double? = nil) -> String? {
        switch kind {
        case .easy: TrainerEngineReasonText.easyPurpose
        case .long: TrainerEngineReasonText.longPurpose
        case .tempo, .intervals: quality(kind, name: name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil), repeatMeters: repeatMeters)
        case .race: nil
        }
    }

    private static func quality(_ kind: RunKind, name: String, repeatMeters: Double?) -> String? {
        func mentions(_ words: [String]) -> Bool { words.contains(where: name.contains) }
        if mentions(C.goalWords) { return TrainerEngineReasonText.goalPace([], rest: nil, pace: nil, isLongRace: false).purpose }
        if mentions(C.paceWords), !mentions(C.namedWords) { return mentions(C.raceWords) ? TrainerEngineReasonText.racePace([], rest: nil).purpose : nil }
        guard kind == .intervals else { return PlannedRunReasonText.purpose(.threshold) }
        if mentions(C.hillWords) { return TrainerEngineReasonText.hills([]).purpose }
        if let repeatMeters, repeatMeters <= C.shortRepeatMeters { return TrainerEngineReasonText.shortReps([], rest: nil, isManual: false).purpose }
        return PlannedRunReasonText.purpose(.vo2max)
    }
}
