import Foundation

enum DSConfirmStyle: Equatable {
    case destructive
    case neutral
    case primary
}

enum DSConfirmRowTone: Equatable {
    case plain
    case attention
}

struct DSConfirmRow: Identifiable, Equatable {
    let label: String
    let value: String
    var tone: DSConfirmRowTone = .plain

    var id: String { label }
}

struct DSConfirmGroup: Identifiable, Equatable {
    var title: String?
    let rows: [DSConfirmRow]

    var id: String { (title ?? "") + rows.map(\.label).joined() }
}

struct DSConfirmContent: Equatable {
    let title: String
    var subtitle: String?
    var irreversible = false
    var groups: [DSConfirmGroup] = []
    let confirmTitle: String
    var keepTitle = DSConfirmSheetConstants.back
    var saveTitle: String?
    let style: DSConfirmStyle
}

enum DSConfirmChoice {
    case save
    case confirm
}

struct DSPendingConfirmation<Item> {
    private(set) var item: Item?

    mutating func confirm(_ item: Item?) {
        self.item = item
    }

    mutating func run(_ action: (Item) -> Void) {
        guard let item else { return }
        self.item = nil
        action(item)
    }
}
