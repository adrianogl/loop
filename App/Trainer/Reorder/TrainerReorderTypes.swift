import CoreTransferable
import Foundation
import TrainingCore
import UniformTypeIdentifiers

struct TrainerReorderStrengthRow: Identifiable, Equatable {
    let id: UUID
    let name: String
    let before: Day?
    let after: Day?
}

enum TrainerReorderItem: Equatable {
    case workout(Day)
    case strength(UUID)

    init?(payload: String) {
        let parts = payload.split(separator: TrainerReorderConstants.payloadSeparator, maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        switch parts[0] {
        case TrainerReorderConstants.workoutPrefix:
            guard let day = Day(iso: parts[1]) else { return nil }
            self = .workout(day)
        case TrainerReorderConstants.strengthPrefix:
            guard let id = UUID(uuidString: parts[1]) else { return nil }
            self = .strength(id)
        default:
            return nil
        }
    }

    var payload: String {
        switch self {
        case .workout(let day): TrainerReorderConstants.workoutPrefix + String(TrainerReorderConstants.payloadSeparator) + day.iso
        case .strength(let id): TrainerReorderConstants.strengthPrefix + String(TrainerReorderConstants.payloadSeparator) + id.uuidString
        }
    }
}

enum TrainerReorderStep: Hashable {
    case review
}
