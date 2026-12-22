import CoreGraphics

enum PlanTopBarConstants {
    static let modes: [DSSegmentOption<WorkoutsScreen>] = [
        DSSegmentOption(value: .week, title: "Semana"),
        DSSegmentOption(value: .month, title: "Mês"),
        DSSegmentOption(value: .done, title: "Feitos"),
    ]
    static let menuSymbol = "ellipsis"
    static let menuLabel = "Mais opções do plano"
    static let tapSize: CGFloat = 44
    static let wordmarkLeading: CGFloat = 4
    static let compactTop: CGFloat = -8
    static let editPlan = "Editar plano de corrida"
    static let createPlan = "Criar plano de corrida"
    static let days = "Dias de corrida"
    static let long = "Longão"
    static let zones = "Zonas e ritmos"
    static let lightWeeks = "Semanas leves"
    static let goal = "Objetivo"
    static let send = "Enviar ao relógio"
    static let history = "Histórico do plano"
    static let cycle = "Análise do ciclo"
    static let previousCycle = "Análise do ciclo anterior"
    static let newPlan = "Criar novo plano"
    static let strengthPlan = "Plano de força"
    static let courses = CourseText.title
    static let previousCycles = "Ciclos anteriores"
    static let publish = "Publicação no Garmin"

    static func markLight(_ week: Int) -> String { "Marcar S\(week) como semana leve" }
    static func unmarkLight(_ week: Int) -> String { "Desmarcar S\(week) como semana leve" }
    static func version(_ number: Int) -> String { "v\(number)" }
    static func publishFrom(_ time: String) -> String { "a partir das \(time)" }
}
