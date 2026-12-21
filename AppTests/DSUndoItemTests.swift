import Testing
@testable import loop

@MainActor
@Suite struct DSUndoItemTests {
    @Test func undoFromOutsideTheBarBlocksTheLaterCommit() {
        var undone = 0
        var committed = 0
        let item = DSUndoItem(text: "Semana 7 leve.", undo: { undone += 1 }, commit: { committed += 1 })
        let copy = item

        #expect(item.undo())
        #expect(!copy.commit())
        #expect(undone == 1)
        #expect(committed == 0)
        #expect(copy.isResolved)
    }

    @Test func commitRunsOnceWhenTheBarClosesAndThenDisappears() {
        var undone = 0
        var committed = 0
        let item = DSUndoItem(text: "Treino excluído.", undo: { undone += 1 }, commit: { committed += 1 })

        #expect(item.commit())
        #expect(!item.commit())
        #expect(!item.undo())
        #expect(committed == 1)
        #expect(undone == 0)
    }
}
