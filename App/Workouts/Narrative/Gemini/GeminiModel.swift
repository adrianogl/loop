import CryptoKit
import Foundation
import GarminAPI
import LoopCore
import Observation
import UIKit

@MainActor @Observable final class GeminiModel {
    @ObservationIgnored var pull: () async -> Void = {}
    @ObservationIgnored var push: () -> Void = {}

    private(set) var hasKey: Bool
    @ObservationIgnored private var keyHash: String?
    private var revision = 0
    @ObservationIgnored private var isPulled = false
    @ObservationIgnored private var isClosed = false
    @ObservationIgnored private let keyStore: any APIKeyStore
    @ObservationIgnored private let transport: any HTTPTransport
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let ledger: GeminiLedger
    @ObservationIgnored private let now: () -> Date

    private typealias C = GeminiConstants

    init(
        keyStore: any APIKeyStore, transport: any HTTPTransport, defaults: UserDefaults,
        device: String = UIDevice.current.identifierForVendor?.uuidString ?? "", now: @escaping () -> Date = { .now }
    ) {
        self.keyStore = keyStore
        self.transport = transport
        self.defaults = defaults
        self.ledger = GeminiLedger(defaults: defaults, device: device)
        self.now = now
        CredentialSyncStore.open(id: DeviceSyncConstants.geminiKeyId, defaults: defaults)
        let key = Self.read(keyStore)
        self.hasKey = key != nil
        self.keyHash = key.map(Self.hash)
        ledger.recover()
    }

    var isEnabled: Bool {
        _ = revision
        return DetailedNarrativePreference(defaults: defaults).isEnabled
    }
    var isOn: Bool { hasKey && isEnabled }

    var pause: GeminiPause? {
        _ = revision
        return defaults.data(forKey: C.pauseKey).flatMap { try? JSONDecoder().decode(GeminiPause.self, from: $0) }
            .flatMap { $0.until > now() ? $0 : nil }
    }

    var month: GeminiMonth {
        _ = revision
        return ledger.month(now())
    }

    var credit: GeminiCredit? {
        _ = revision
        return defaults.data(forKey: C.creditKey).flatMap { try? JSONDecoder().decode(GeminiCredit.self, from: $0) }
    }

    var balance: GeminiCreditBalance? {
        credit.flatMap { GeminiCreditBalance($0, spent: ledger.spent(since: $0.day), today: GeminiCalendar.day(now()).iso) }
    }

    func setCredit(_ credit: GeminiCredit?) {
        defaults.set(credit.flatMap { try? JSONEncoder().encode($0) }, forKey: C.creditKey)
        revision += 1
        push()
    }

    func refresh() {
        revision += 1
    }

    func reloadKey() {
        guard !isClosed else { return }
        let key = Self.read(keyStore)
        let hash = key.map(Self.hash)
        if hash != keyHash { setPause(nil) }
        keyHash = hash
        hasKey = key != nil
        revision += 1
    }

    func save(_ text: String) async -> GeminiKeyCheck {
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, key.unicodeScalars.allSatisfy({ $0.isASCII && $0.value > 32 }) else { return .rejected }
        let check = await GeminiClient(key: key, transport: transport).check()
        guard check == .valid else { return check }
        guard !isClosed, (try? keyStore.save(key)) != nil else { return .unavailable }
        setPause(nil)
        DetailedNarrativePreference(defaults: defaults).set(true)
        CredentialSyncStore.recordChange(id: DeviceSyncConstants.geminiKeyId, token: key, defaults: defaults, now: now())
        keyHash = Self.hash(key)
        hasKey = true
        push()
        return .valid
    }

    func close() {
        isClosed = true
        CredentialSyncStore.forgetOnThisDevice(id: DeviceSyncConstants.geminiKeyId, tokenStore: keyStore, defaults: defaults)
        forgetKey()
    }

    func removeKey() {
        guard (try? keyStore.delete()) != nil else { return }
        CredentialSyncStore.recordSignOut(id: DeviceSyncConstants.geminiKeyId, defaults: defaults, now: now())
        forgetKey()
        push()
    }

    private func forgetKey() {
        setPause(nil)
        keyHash = nil
        hasKey = false
    }

    func block(_ use: GeminiUse, text: String? = nil, isBackfill: Bool = false) -> GeminiBlock? {
        _ = revision
        return stop ?? ledger.block(use, worstCase: Self.worstCase(use), text: text.map(Self.hash), isBackfill: isBackfill, now: now())
    }

    func isOverLimit(_ use: GeminiUse, limits: [GeminiBlock]) -> Bool {
        _ = revision
        return ledger.block(use, worstCase: Self.worstCase(use), now: now()).map(limits.contains) ?? false
    }

    var monthName: String { TodayConstants.months[GeminiCalendar.day(now()).month - 1] }
    var nextMonthName: String { GeminiCalendar.nextMonthName(after: now()) }

    func write(_ prompt: GeminiPrompt, use: GeminiUse, text: String? = nil, isBackfill: Bool = false) async -> GeminiAnswer {
        if let stop { return .blocked(stop) }
        if !isPulled { await pull() }
        isPulled = true
        if let stop { return .blocked(stop) }
        guard !Task.isCancelled, let key = Self.read(keyStore), let body = GeminiClient.body(prompt) else { return .blocked(.off) }
        let worstCase = GeminiCost.worstCase(bodyBytes: body.count, maxOutputTokens: prompt.maxOutputTokens)
        let text = text.map(Self.hash)
        if let block = ledger.block(use, worstCase: worstCase, text: text, isBackfill: isBackfill, now: now()) { return .blocked(block) }
        let reservation = ledger.reserve(use, micros: worstCase, text: text, isBackfill: isBackfill, now: now())
        revision += 1
        if use.isText {
            await pull()
            let conflict = ledger.conflict(reservation, now: now()) ?? (isOn ? nil : .off) ?? (Task.isCancelled ? .off : nil)
            if let conflict {
                settle(reservation, charge: .none)
                return .blocked(conflict)
            }
        }
        let reply = await GeminiClient(key: key, transport: transport).send(body, timeout: prompt.timeout)
        settle(reservation, charge: reply.charge)
        return answer(reply.result)
    }

    private var stop: GeminiBlock? {
        guard isOn else { return .off }
        return pause.map { .paused($0.reason) }
    }

    private func settle(_ reservation: GeminiReservation, charge: GeminiCharge) {
        ledger.settle(reservation, charge: charge, now: now())
        revision += 1
        push()
    }

    private func answer(_ result: GeminiCallResult) -> GeminiAnswer {
        switch result {
        case .text(let text): return .text(text)
        case .incomplete, .invalid, .refused: return .failed
        case .offline: return .offline
        case .lost: return .lost
        case .rejectedKey: return paused(.rejectedKey, until: .distantFuture)
        case .noCredit: return paused(.noCredit, until: now().addingTimeInterval(C.longPause))
        case .busy: return paused(.busy, until: now().addingTimeInterval(C.shortPause))
        case .unavailable: return paused(.unavailable, until: now().addingTimeInterval(C.shortPause))
        }
    }

    private func paused(_ reason: GeminiPauseReason, until: Date) -> GeminiAnswer {
        setPause(GeminiPause(reason: reason, until: until))
        return .blocked(.paused(reason))
    }

    private func setPause(_ pause: GeminiPause?) {
        defaults.set(pause.flatMap { try? JSONEncoder().encode($0) }, forKey: C.pauseKey)
        revision += 1
    }

    private static func worstCase(_ use: GeminiUse) -> Int {
        GeminiCost.worstCase(bodyBytes: C.typicalTextBytes, maxOutputTokens: use == .conversation ? C.maxConversationOutput : C.maxTextOutput)
    }

    private static func read(_ store: any APIKeyStore) -> String? {
        ((try? store.read()) ?? nil).flatMap { $0.isEmpty ? nil : $0 }
    }

    private static func hash(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
