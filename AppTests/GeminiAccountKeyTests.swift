import Foundation
import GarminAPI
import RemoteSync
import Testing
@testable import loop

@MainActor
@Suite struct GeminiAccountKeyTests {
    private typealias G = GeminiFixtures
    private nonisolated static let now = DetailedNarrativeFixtures.now

    @MainActor private final class Device {
        let defaults = GeminiFixtures.defaults()
        let keys: MemoryKeyStore
        private(set) var model: GeminiModel
        private let transport: any HTTPTransport

        private let isPhone: Bool

        init(key: String? = nil, isPhone: Bool = true, transport: any HTTPTransport = FakeSyncServer()) {
            keys = MemoryKeyStore(key)
            self.transport = transport
            self.isPhone = isPhone
            DetailedNarrativePreference(defaults: defaults).set(true)
            model = GeminiModel(keyStore: keys, transport: transport, defaults: defaults, device: "a", now: { GeminiAccountKeyTests.now })
        }

        var key: String? { (try? keys.read()) ?? nil }

        func store(after seconds: Double = 0) -> CredentialSyncStore {
            CredentialSyncStore(id: DeviceSyncConstants.geminiKeyId, tokenStore: keys, defaults: defaults, recoversHistory: true, isPhone: isPhone) {
                GeminiAccountKeyTests.now.addingTimeInterval(seconds)
            }
        }

        func send(after seconds: Double = 0) -> [RemoteBlob] {
            let store = store(after: seconds)
            let blobs = store.pendingBlobs()
            store.markBlobsPushed(blobs)
            return blobs
        }

        func receive(_ blob: RemoteBlob) -> Bool {
            let isApplied = store().apply(blob)
            store().markHistoryRead()
            if isApplied { model.reloadKey() }
            return isApplied
        }

        func signInAgain() {
            model = GeminiModel(keyStore: keys, transport: transport, defaults: defaults, device: "a", now: { GeminiAccountKeyTests.now })
        }
    }

    @Test func keyAlreadySavedOnTheTabletReachesThePhone() throws {
        let tablet = Device(key: "chave"), phone = Device()
        #expect(phone.store().needsHistory)
        #expect(phone.send().isEmpty)

        let blob = try #require(tablet.send(after: -60).first)
        #expect(phone.receive(blob))

        #expect(phone.key == "chave" && phone.model.isOn)
        #expect(!phone.store().needsHistory && phone.send().isEmpty)
        #expect(!"\(phone.defaults.dictionaryRepresentation())".contains("chave\""))
    }

    @Test func removingTheKeyRemovesItFromTheOtherDevice() throws {
        let tablet = Device(key: "chave"), phone = Device()
        #expect(phone.receive(try #require(tablet.send(after: -60).first)))

        phone.model.removeKey()
        let removal = try #require(phone.send().first)

        #expect(removal.data.isEmpty)
        #expect(tablet.receive(removal))
        #expect(tablet.key == nil && !tablet.model.hasKey)
    }

    @Test func signingOutKeepsTheAccountKeyAndSigningInBringsItBack() throws {
        let tablet = Device(key: "chave"), phone = Device()
        let blob = try #require(tablet.send(after: -60).first)
        #expect(phone.receive(blob))

        phone.model.close()
        #expect(phone.key == nil && phone.send().isEmpty)
        #expect(!phone.receive(blob))
        #expect(phone.key == nil && phone.store().needsHistory)

        phone.signInAgain()
        #expect(phone.receive(blob))
        #expect(phone.key == "chave" && phone.model.hasKey)
    }

    @Test func removalNotSentBeforeSigningOutIsStillSent() throws {
        let phone = Device(key: "chave")
        _ = phone.send(after: -60)

        phone.model.removeKey()
        phone.model.close()
        phone.signInAgain()

        #expect(phone.send().map(\.data) == [Data()])
    }

    @Test func newKeyFromTheOtherDeviceEndsThePause() async throws {
        let phone = Device(transport: FakeSyncServer([G.check: [.status(200, "{}")]]))
        #expect(await phone.model.save("nova") == .valid)
        let tablet = Device(key: "antiga", isPhone: false, transport: FakeSyncServer([G.route: [.status(401, "{}")]]))
        _ = tablet.send(after: -60)
        _ = await tablet.model.write(G.prompt, use: .conversation)
        #expect(tablet.model.pause?.reason == .rejectedKey)

        #expect(tablet.receive(try #require(phone.send().first)))

        #expect(tablet.model.pause == nil && tablet.key == "nova")
    }

    @Test func inheritedKeyLosesToAChangeMadeOnTheOtherDevice() async throws {
        let tablet = Device(key: "antiga", isPhone: false, transport: FakeSyncServer([G.check: [.status(200, "{}")]]))
        _ = tablet.send()
        for replaces in [true, false] {
            if replaces { #expect(await tablet.model.save("nova") == .valid) } else { tablet.model.removeKey() }
            let change = try #require(tablet.send().first)
            let phone = Device(key: "antiga")

            let inherited = try #require(phone.send(after: 3_600).first)

            #expect(inherited.updatedAt < change.updatedAt)
            #expect(!tablet.receive(inherited) && phone.receive(change))
            #expect(phone.key == (replaces ? "nova" : nil) && tablet.key == phone.key)
        }
    }

    @Test func differentInheritedKeysSettleOnThePhoneKey() throws {
        let tablet = Device(key: "do-ipad", isPhone: false), phone = Device(key: "do-iphone")
        let fromTablet = try #require(tablet.send().first), fromPhone = try #require(phone.send().first)

        #expect(tablet.receive(fromPhone) && !phone.receive(fromTablet))
        #expect(tablet.key == "do-iphone" && phone.key == "do-iphone")
    }
}
