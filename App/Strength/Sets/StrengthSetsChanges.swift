import Observation

@MainActor @Observable final class StrengthSetsChanges {
    static let shared = StrengthSetsChanges()
    private(set) var revision = 0

    func bump() { revision &+= 1 }
}
