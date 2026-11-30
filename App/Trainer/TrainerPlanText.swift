import Foundation
import Insights

extension TrainerText {
    static let pastScoreboards = "Semanas anteriores"

    static func weekProgress(index: Int?, total: Int) -> String? {
        guard let index, total > 0 else { return nil }
        return "semana \(index) de \(total)"
    }
}
