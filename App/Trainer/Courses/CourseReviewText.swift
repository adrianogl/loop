import Foundation
import WorkoutAnalysis

enum CourseReviewText {
    static let section = "Alvo ajustado ao percurso"
    static let header = "alvo · seu"
    static let inTargetMark = "✓"
    static let fasterMark = "↗\u{FE0E}"
    static let slowerMark = "↘\u{FE0E}"
    static let missingPace = "—"

    static func legTitles(_ targets: [CourseTarget]) -> [Int: String] {
        let legs = targets.reduce(into: [Int: CourseTargetLeg?]()) { $0[$1.lap] = $0[$1.lap] ?? $1.leg }
        return legs.keys.reduce(into: [:]) { titles, lap in
            guard let leg = legs[lap] ?? nil else {
                titles[lap] = "\(CourseText.roleName(.lap)) \(lap + 1)"
                return
            }
            let name = CourseText.roleName(leg == .out ? .out : .back)
            let same = legs.filter { $0.value == leg }.keys
            titles[lap] = same.count > 1 ? "\(name) \(same.filter { $0 <= lap }.count)" : name
        }
    }

    static func show(_ title: String) -> String {
        "Ver " + title.lowercased()
    }

    static func terrain(_ terrain: CourseTerrain) -> String {
        switch terrain {
        case .climb: "Subida"
        case .flat: "Plano"
        case .descent: "Descida"
        }
    }

    static func rowTitle(_ target: CourseTarget) -> String {
        "\(terrain(target.terrain)) \(kilometers(target.meters))"
    }

    static func range(_ fastest: Double?, _ slowest: Double?) -> String {
        guard let fastest, let slowest else { return missingPace }
        return "\(WorkoutFormat.clock(fastest))–\(WorkoutFormat.clock(slowest))"
    }

    static func pace(_ pace: Double?) -> String {
        pace.map(WorkoutFormat.clock) ?? missingPace
    }

    static func mark(_ status: BlockStatus) -> String? {
        switch status {
        case .inTarget: inTargetMark
        case .faster: fasterMark
        case .slower: slowerMark
        default: nil
        }
    }

    static func summary(_ review: CourseReview) -> String {
        let count = "Dentro do alvo em \(review.inTarget) de \(review.total) \(review.total == 1 ? "trecho" : "trechos")."
        guard let row = review.highlight, let pace = row.pace else { return count }
        let adjusted = switch row.status {
        case .inTarget: "dentro do ajustado"
        case .faster: "mais rápido que o ajustado"
        default: "mais lento que o ajustado"
        }
        let climb = "Na subida do km \(kilometers(row.target.startMeters, unit: false)) você fez \(WorkoutFormat.clock(pace)), \(adjusted) (\(range(row.fastest, row.slowest)))."
        return [count, climb, flat(row, pace: pace)].compactMap { $0 }.joined(separator: " ")
    }

    private static func flat(_ row: CourseReviewRow, pace: Double) -> String? {
        guard let fastest = row.flatFastest, let slowest = row.flatSlowest else { return nil }
        if pace > slowest {
            return "Pelo alvo plano, esse trecho ficaria \(Int((pace - slowest).rounded())) s/km lento."
        }
        if pace < fastest {
            return "Pelo alvo plano, esse trecho ficaria \(Int((fastest - pace).rounded())) s/km rápido."
        }
        return "Pelo alvo plano, também ficaria dentro."
    }

    static func kilometers(_ meters: Double, unit: Bool = false) -> String {
        let text = String(format: "%.1f", meters / 1_000).replacingOccurrences(of: ".", with: ",")
        return unit ? text + " km" : text
    }
}
