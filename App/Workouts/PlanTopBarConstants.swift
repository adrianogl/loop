import CoreGraphics

enum PlanTopBarConstants {
    static let modes: [DSSegmentOption<WorkoutsScreen>] = [
        DSSegmentOption(value: .week, title: "Semana"),
        DSSegmentOption(value: .month, title: "Mês"),
    ]
    static let menuSymbol = "ellipsis"
    static let menuLabel = "Mais opções do plano"
    static let tapSize: CGFloat = 44
    static let wordmarkLeading: CGFloat = 4
    static let compactTop: CGFloat = -8
    static let adjust = TrainerAdjustText.title
    static let settings = "Configurar plano"
    static let runGroup = "Corrida"
    static let otherGroup = "Também no plano"
    static let endGroup = "Encerrar"
    static let editPlan = "Meta e volume"
    static let createPlan = "Criar plano de corrida"
    static let days = "Dias de corrida"
    static let long = "Longão"
    static let zones = "Zonas e ritmos"
    static let lightWeeks = "Semanas leves"
    static let goal = "Objetivo"
    static let send = "Enviar ao relógio"
    static let history = "Histórico e objetivo"
    static let cycle = "Análise do ciclo"
    static let previousCycle = "Análise do ciclo anterior"
    static let newPlan = "Criar novo plano"
    static let strengthPlan = "Plano de força"
    static let courses = CourseText.title
    static let previousCycles = "Ciclos anteriores"
    static let publish = "Publicação no Garmin"

    static func dayRange(_ first: String, _ last: String) -> String { "\(first) a \(last)" }
}
