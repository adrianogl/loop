import Foundation

@MainActor
final class DSUndoResolution {
    private(set) var isResolved = false

    func resolve(_ action: () -> Void) -> Bool {
        guard !isResolved else { return false }
        isResolved = true
        action()
        return true
    }
}

@MainActor
struct DSUndoItem: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var undoTitle = DSUndoBarConstants.undo
    private let undoAction: @MainActor () -> Void
    private let commitAction: @MainActor () -> Void
    private let resolution = DSUndoResolution()

    init(text: String, undoTitle: String = DSUndoBarConstants.undo, undo: @escaping @MainActor () -> Void, commit: @escaping @MainActor () -> Void = {}) {
        self.text = text
        self.undoTitle = undoTitle
        undoAction = undo
        commitAction = commit
    }

    var isResolved: Bool { resolution.isResolved }

    @discardableResult
    func undo() -> Bool { resolution.resolve(undoAction) }

    @discardableResult
    func commit() -> Bool { resolution.resolve(commitAction) }

    nonisolated static func == (lhs: DSUndoItem, rhs: DSUndoItem) -> Bool { lhs.id == rhs.id }
}
