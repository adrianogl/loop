import Foundation

private typealias C = TrainerEngineConstants

extension TrainerEngineText {
    static let hillsTitle = "Subidas"
    static let editFieldHills = "subidas"
    static let hillRunName = "Rodagem com subidas"
    static let hillRunLabel = "Rodagem com \(C.hillSprintRepeats) × \(distance(C.hillSprintMeters)) em subida"
    static let hillRunReason = "No fim, \(C.hillSprintRepeats) × \(distance(C.hillSprintMeters)) em subida, soltos e rápidos, sem pace, com volta caminhando até recuperar: um estímulo curto de força, sem virar outro treino forte. \(hillsBasis)"
    static let hillsBasis = "Use uma subida de 4% a 6% ou a esteira."
    static let cycleHillsReason = "Força e mecânica de corrida, com menos impacto que o tiro no plano. Desça trotando leve ou andando."

    static func hillsState(_ enabled: Bool) -> String { enabled ? "ligadas" : "desligadas" }
}
