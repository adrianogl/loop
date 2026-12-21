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
    let style: DSConfirmStyle
}
