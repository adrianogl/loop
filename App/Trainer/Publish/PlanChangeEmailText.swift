enum PlanChangeEmailText {
    static func planLabel(week: Int, of total: Int) -> String {
        "semana \(week) de \(total)"
    }

    static func fallbackReason(_ kind: PlanChangeKind) -> String {
        switch kind {
        case .signals: "Sinais do corpo"
        case .dayAdjust: "Ajuste do dia"
        case .eve: "Troca na véspera"
        case .postponeLong: "Longão adiado"
        case .adjustPlan: "Ajustar plano"
        case .manualEdit: "Edição manual"
        case .newPlan: "Plano novo"
        }
    }
}
