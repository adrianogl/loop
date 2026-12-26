import Observation
import RemoteSync

@MainActor @Observable final class NarrativeSpendingModel {
    private(set) var state = NarrativeSpendingState.loading
    @ObservationIgnored private let client: @MainActor () -> AdminClient?

    init(client: @escaping @MainActor () -> AdminClient?) {
        self.client = client
    }

    func load() async {
        state = .loading
        do {
            guard let client = client() else { return state = .failed }
            state = .loaded(try await client.narrativeSpending())
        } catch {
            state = .failed
        }
    }
}
