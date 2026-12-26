import SwiftUI

struct TrainerPartialLane: Identifiable, Equatable {
    let title: String
    let value: String
    var note: String?
    var tone = DSStateTone.neutral
    var isPlainText = false

    var id: String { title }
}
