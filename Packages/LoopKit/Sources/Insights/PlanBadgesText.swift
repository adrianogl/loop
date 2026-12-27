import Foundation

enum PlanBadgesText {
    static func long(_ km: Int) -> String { "Longão \(km) km" }

    static func quality(_ kind: PlanBadgeKind, phase: TrainerPhase) -> String {
        let subject = kind == .vo2max ? "VO2" : "Limiares"
        return "\(subject) no alvo \(phaseIn(phase))"
    }

    static func phaseIn(_ phase: TrainerPhase) -> String {
        switch phase {
        case .general: "na base geral"
        case .base: "na base"
        case .build: "na construção"
        case .specific: "no específico"
        case .taper: "no polimento"
        }
    }

    static func strength(_ weeks: Int) -> String { "\(weeks) semanas de força" }

    static func lightWeek(_ week: Int) -> String { "Semana leve · sem \(week)" }
    static let goal = "Meta da prova"
    static let greatWeek = "Semana com nota \(PlanBadgesConstants.greatScore)"
    static let steadyWeeks = "\(PlanBadgesConstants.steadyWeeks) semanas com nota \(PlanBadgesConstants.steadyScore)"
    static let planDone = "Plano concluído"

    static func streak(_ weeks: Int) -> String { "\(weeks) semanas seguidas no plano" }

    static func cycleDone(_ number: Int) -> String { "Ciclo \(number) concluído" }

    static func record(_ meters: Double) -> String { "Recorde \(distance(meters))" }

    static func distance(_ meters: Double) -> String {
        switch meters {
        case 21_097.5: "da meia"
        case 42_195: "da maratona"
        default: "\(Int((meters / PlanBadgesConstants.metersPerKilometer).rounded())) km"
        }
    }
}
