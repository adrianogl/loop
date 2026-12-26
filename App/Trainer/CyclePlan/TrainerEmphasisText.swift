import Insights

enum TrainerEmphasisText {
    static let title = "Ênfase"
    static let byReview = "Ênfase pela análise"

    static func name(_ emphasis: TrainerEmphasis) -> String {
        switch emphasis {
        case .long: "Longão e regularidade"
        case .threshold: "Limiar"
        case .vo2: "VO2"
        }
    }

    static func short(_ emphasis: TrainerEmphasis) -> String { emphasis == .long ? "Longão" : name(emphasis) }

    static func legend(_ emphasis: TrainerEmphasis) -> String {
        "Ênfase no \(short(emphasis).lowercasedUnlessVO2)"
    }

    static func change(from before: TrainerEmphasis?, to after: TrainerEmphasis) -> String {
        guard let before, before != after else { return name(after) }
        return "\(short(before))\(TrainerCyclePlanText.arrow)\(short(after))"
    }

    static func cause(_ plan: TrainerPlan) -> String? {
        guard let cause = plan.cycle?.emphasisCause else { return nil }
        let emphasis = TrainerEngine.currentEmphasis(plan)
        switch cause {
        case .regularity: return "Faltaram corridas ou km no ciclo anterior."
        case .leastProgress: return "O \(short(emphasis).lowercasedUnlessVO2) foi o que menos evoluiu."
        case .rotation: return "Faltaram dados para comparar, então a ênfase segue a ordem: longão, limiar e VO2."
        }
    }
}

extension String {
    var lowercasedUnlessVO2: String { self == TrainerEmphasisText.name(.vo2) ? self : lowercased() }
}
