import Foundation
import LoopCore

extension TrainerEngineText {
    static func comebackStarted(_ comeback: TrainerComeback, meters: Double) -> String {
        "Foram \(comeback.emptyWeeks) semanas sem correr. O plano recomeça com \(kilometers(meters)) na semana de \(date(comeback.start)), só com rodagens e longão leve, e volta ao volume de antes em \(comeback.weeks) semanas."
    }

    static func comebackResumed(_ comeback: TrainerComeback, number: Int, meters: Double) -> String {
        "Foram \(comeback.emptyWeeks) semanas sem correr. O plano volta ao volume de antes em \(comeback.weeks) semanas, e a próxima é a \(number)ª, com \(kilometers(meters))."
    }

    static func comebackProgress(_ comeback: TrainerComeback, number: Int, meters: Double) -> String {
        "A volta da parada segue: a semana \(number) de \(comeback.weeks) tem \(kilometers(meters))."
    }

    static let comebackCancelled = "A corrida que chegou depois mostra que não houve parada. O plano segue o esqueleto."
}
