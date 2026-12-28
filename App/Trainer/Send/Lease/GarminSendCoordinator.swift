import Foundation
import Observation
import UIKit

@MainActor @Observable final class GarminSendCoordinator {
    private typealias C = GarminSendConstants

    private(set) var serverLacksLease = false
    let isPhone: Bool
    @ObservationIgnored var holder: String?
    @ObservationIgnored var lease: () -> SendLeaseClient? = { nil }
    @ObservationIgnored var sync: () async -> RemoteSyncConfirmation = { .failed }
    @ObservationIgnored var sendingChanged: () -> Void = {}
    @ObservationIgnored var finished: () -> Void = {}
    @ObservationIgnored var now: () -> Date = { .now }
    @ObservationIgnored var backgroundTimeRemaining: () -> TimeInterval = { UIApplication.shared.backgroundTimeRemaining }
    @ObservationIgnored var backgroundDeadline: () -> Date? = { nil }
    @ObservationIgnored var busyRetryDelay = C.busyRetryDelay
    @ObservationIgnored private var isRunning = false
    @ObservationIgnored private var waiters: [CheckedContinuation<Void, Never>] = []

    init(isPhone: Bool = StrengthPlanEndNotifier.runsOnPhone) {
        self.isPhone = isPhone
    }

    var sendsFromThisDevice: Bool {
        isPhone || (!serverLacksLease && lease() != nil)
    }

    var hasTimeToClean: Bool {
        let system = backgroundTimeRemaining()
        let refresh = backgroundDeadline()?.timeIntervalSinceNow ?? system
        return min(system, refresh) > C.cleaningReserve
    }

    func run<Value>(
        waitsForOtherDevice: Bool = false, removesOnly: Bool = false, _ work: (GarminSendSession) async -> Value
    ) async -> GarminSendOutcome<Value> {
        await enter()
        let endBackgroundTime = keepAliveInBackground()
        defer {
            leave()
            finished()
            endBackgroundTime()
        }
        guard !Task.isCancelled else { return .unavailable }
        guard let client = lease() else { return await runWithoutLease(removesOnly: removesOnly, work) }
        let asked = now()
        switch await acquire(client, retries: waitsForOtherDevice ? C.busyRetries : 0) {
        case .unsupported:
            serverLacksLease = true
            return await runWithoutLease(removesOnly: removesOnly, work)
        case .denied:
            return .busy
        case .failed:
            return .unavailable
        case .granted(let takenOver):
            serverLacksLease = false
            if takenOver { C.logger.notice("Reserva assumida de um envio que parou no meio") }
            guard accepts(await sync()) else {
                if !takenOver { await release(client) }
                return .unavailable
            }
            let session = GarminSendSession(mode: .reserved, renewedAt: asked, now: now, renew: { await client.acquire(renew: true) }, sync: { [self] in accepts(await sync()) })
            let value = await work(session)
            await finish(session, client: client)
            return .done(value)
        }
    }

    private func acquire(_ client: SendLeaseClient, retries: Int) async -> SendLeaseReply {
        var reply = await client.acquire()
        for _ in 0..<retries where reply == .denied {
            try? await Task.sleep(for: busyRetryDelay)
            guard !Task.isCancelled else { return .failed }
            reply = await client.acquire()
        }
        return reply
    }

    private func runWithoutLease<Value>(removesOnly: Bool, _ work: (GarminSendSession) async -> Value) async -> GarminSendOutcome<Value> {
        guard isPhone || removesOnly else { return .phoneOnly }
        return .done(await work(GarminSendSession(mode: .phoneOnly)))
    }

    private func finish(_ session: GarminSendSession, client: SendLeaseClient) async {
        await Task {
            if session.hasChanges, !accepts(await sync()) { return }
            if !session.isLost { await client.release() }
        }.value
    }

    private func accepts(_ confirmation: RemoteSyncConfirmation) -> Bool {
        switch confirmation {
        case .complete: true
        case .receivedOnly: isPhone
        case .failed: false
        }
    }

    private func release(_ client: SendLeaseClient) async {
        await Task { await client.release() }.value
    }

    private func keepAliveInBackground() -> () -> Void {
        var task = UIBackgroundTaskIdentifier.invalid
        let end = {
            guard task != .invalid else { return }
            UIApplication.shared.endBackgroundTask(task)
            task = .invalid
        }
        task = UIApplication.shared.beginBackgroundTask { MainActor.assumeIsolated { end() } }
        return end
    }

    private func enter() async {
        guard isRunning else {
            isRunning = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func leave() {
        guard !waiters.isEmpty else {
            isRunning = false
            return
        }
        waiters.removeFirst().resume()
    }
}
