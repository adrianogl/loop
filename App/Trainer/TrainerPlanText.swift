import Foundation
import Insights

extension TrainerText {
    static func weekProgress(index: Int?, total: Int) -> String? {
        guard let index, total > 0 else { return nil }
        return "semana \(index) de \(total)"
    }

    static func weekProgress(_ progress: String?, cells: [TrainerWeekCell]) -> String? {
        let phase = cells.first(where: \.isCurrent)?.phase.flatMap(phaseName)
        let parts = [progress, phase].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func phaseName(_ phase: TrainerPhase) -> String? {
        phases.first { $0.0 == phase }?.1
    }

    static func phaseProgress(_ cells: [TrainerWeekCell]) -> [TrainerPhaseShare] {
        let weeks = cells.compactMap { cell in cell.phase.map { (phase: $0, cell: cell) } }
        var order: [TrainerPhase] = []
        for week in weeks where !order.contains(week.phase) { order.append(week.phase) }
        return order.map { phase in
            let inPhase = weeks.filter { $0.phase == phase }.map(\.cell)
            let reached = inPhase.filter { $0.isPast || $0.isCurrent }.count
            return TrainerPhaseShare(
                phase: phase, name: phaseName(phase) ?? "", share: Double(reached) / Double(inPhase.count), isCurrent: inPhase.contains(where: \.isCurrent)
            )
        }
    }
}
