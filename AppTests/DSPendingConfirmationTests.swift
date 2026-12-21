import Testing
@testable import loop

@Suite struct DSPendingConfirmationTests {
    @Test func runsWithTheConfirmedItemAfterTheBindingIsCleared() {
        var selection: String? = "convite"
        var pending = DSPendingConfirmation<String>()
        pending.confirm(selection)
        selection = nil
        var received: [String] = []
        pending.run { received.append($0) }
        pending.run { received.append($0) }

        #expect(selection == nil)
        #expect(received == ["convite"])
    }

    @Test func doesNothingWithoutConfirmation() {
        var pending = DSPendingConfirmation<String>()
        var received: [String] = []
        pending.run { received.append($0) }

        #expect(received.isEmpty)
    }
}
