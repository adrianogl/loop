import Foundation

@MainActor final class GarminSendSession {
    let mode: GarminSendMode
    private(set) var isLost = false
    private(set) var hasChanges = false
    private var renewedAt: Date
    private let now: () -> Date
    private let renew: () async -> SendLeaseReply
    private let sync: () async -> Bool

    init(
        mode: GarminSendMode, renewedAt: Date = .now, now: @escaping () -> Date = { .now },
        renew: @escaping () async -> SendLeaseReply = { .granted(takenOver: false) }, sync: @escaping () async -> Bool = { true }
    ) {
        self.mode = mode
        self.renewedAt = renewedAt
        self.now = now
        self.renew = renew
        self.sync = sync
    }

    func markChanged() {
        hasChanges = true
    }

    func canContinue() async -> Bool {
        guard !isLost, !Task.isCancelled else { return false }
        let asked = now()
        guard mode == .reserved, asked.timeIntervalSince(renewedAt) >= GarminSendConstants.renewAfter else { return true }
        guard case .granted = await renew() else {
            isLost = true
            return false
        }
        renewedAt = asked
        return !Task.isCancelled
    }

    func save() async -> Bool {
        guard mode == .reserved else { return true }
        return await sync()
    }
}
