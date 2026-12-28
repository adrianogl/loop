import Foundation
import Insights
import LoopCore

enum TrainerMFITText {
    static let note = "Os treinos e os dias vêm do programa do MFIT. Para trocar o dia de um treino, use Mais › MFIT. O treinador encaixa as corridas em volta e evita tiro ou longão no dia seguinte à perna pesada."

    static let falls = (singular: "cai", plural: "caem")
    static let went = (singular: "foi", plural: "foram")

    static func dayName(_ day: Day) -> String {
        MFITAccountConstants.weekdayNames[day.isoWeekday - 1]
    }

    static func shortTitle(_ workout: TrainerWorkout) -> String {
        workout.title.components(separatedBy: " · ").first ?? workout.title
    }

    static func swapHeadline(_ swap: TrainerLegSwap) -> String {
        "\(shortTitle(swap.quality)) de \(dayName(swap.quality.day)) \(swap.quality.name.isPlural ? falls.plural : falls.singular) no dia seguinte ao \(swap.strengthName) de \(dayName(swap.strengthDay))."
    }

    static func swapBody(_ swap: TrainerLegSwap) -> String {
        "Sugestão: trocar com a rodagem de \(dayName(swap.easy.day)). Assim o treino forte fica longe da perna pesada, e a rodagem passa para \(dayName(swap.quality.day))."
    }

    static func swapReason(_ swap: TrainerLegSwap) -> String {
        "\(shortTitle(swap.quality)) \(swap.quality.name.isPlural ? went.plural : went.singular) para \(dayName(swap.easy.day)) e a rodagem para \(dayName(swap.quality.day)), para não cair no dia seguinte ao \(swap.strengthName) de \(dayName(swap.strengthDay))."
    }
}
