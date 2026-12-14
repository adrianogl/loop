import Insights
import TrainingCore

extension TrainerText {
    static let stepTimeSeparator = " · "
    static let warmupShort = "Aquec."
    static let cooldownShort = "desaq."
    static let recoveryShort = "rec."
    static let blockShort = "bloco"

    static func stepTimeRows(_ workout: TrainerWorkout) -> [TrainerStepRow] {
        let rows = stepRows(workout)
        return rows.compactMap { row in
            guard !row.isHeader, !row.isTurn else { return nil }
            var short = row
            short.title = stepTimeTitle(row, series: seriesHeader(of: row, in: rows)?.title)
            short.detail = ""
            return short
        }
    }

    private static func stepTimeTitle(_ row: TrainerStepRow, series: String?) -> String {
        let parts = row.detail.components(separatedBy: stepTimeSeparator)
        let distance = parts.first ?? ""
        switch row.kind {
        case .warmup, .cooldown, .recovery:
            return [row.title, distance].filter { !$0.isEmpty }.joined(separator: stepTimeSeparator)
        case .work, .steady:
            guard parts.count > 1 else {
                return [row.title, distance.replacingOccurrences(of: CourseConstants.paceSuffix, with: "")].filter { !$0.isEmpty }
                    .joined(separator: stepTimeSeparator)
            }
            let size = [series, distance].compactMap { $0 }.joined(separator: " ")
            return [size, parts[1].replacingOccurrences(of: CourseConstants.paceSuffix, with: "")].joined(separator: stepTimeSeparator)
        }
    }

    static func stepTimeLine(_ workout: TrainerWorkout) -> String? {
        let rows = stepRows(workout)
        guard rows.contains(where: \.isHeader) || TrainerEngine.plannedPauses(of: workout) > 0 else { return nil }
        let parts = rows.compactMap { row -> String? in
            guard !row.isHeader, !row.isTurn else { return nil }
            let value = row.time.map { RunTimeText.duration($0, repeated: false) } ?? (row.kind == .recovery && !row.detail.isEmpty ? row.detail : nil)
            guard let value else { return nil }
            return "\(seriesHeader(of: row, in: rows)?.title ?? stepShort(row)) \(value)"
        }
        return parts.count > 1 ? parts.joined(separator: stepTimeSeparator) : nil
    }

    private static func seriesHeader(of row: TrainerStepRow, in rows: [TrainerStepRow]) -> TrainerStepRow? {
        guard row.isNested, let previous = rows.first(where: { $0.id == row.id - 1 }), previous.isHeader else { return nil }
        return previous
    }

    private static func stepShort(_ row: TrainerStepRow) -> String {
        switch row.kind {
        case .warmup: warmupShort
        case .cooldown: cooldownShort
        case .recovery: recoveryShort
        case .steady: blockShort
        case .work: row.title
        }
    }
}
