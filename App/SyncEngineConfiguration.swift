import Foundation
import GarminAPI
import Sync
import SwiftData
import LoopCore

struct SyncEngineConfiguration: Equatable {
    let fitLimit: Int?
    let mode: SyncMode
    let waitsOnRateLimit: Bool
    let deferredFITOlderThanDays: Int?

    init(trigger: SyncTrigger, hasOutdatedRuns: Bool = false) {
        switch trigger {
        case .launch:
            fitLimit = AppConstants.launchFITLimit
            mode = .foreground
            deferredFITOlderThanDays = AppConstants.launchDeferredFITDays
        case .pull:
            fitLimit = hasOutdatedRuns ? nil : AppConstants.launchFITLimit
            mode = .foreground
            deferredFITOlderThanDays = nil
        case .settings:
            fitLimit = nil
            mode = .foreground
            deferredFITOlderThanDays = nil
        case .background, .workoutFinished:
            fitLimit = nil
            mode = .background
            deferredFITOlderThanDays = nil
        }
        waitsOnRateLimit = mode == .foreground
    }

    static func hasOutdatedRuns(container: ModelContainer) async -> Bool {
        await Task.detached(priority: .userInitiated) {
            (try? Sync.hasOutdatedRuns(in: ModelContext(container))) == true
        }.value
    }

    func makeClient(tokens: TokenProvider, transport: any HTTPTransport) -> GarminClient {
        GarminClient(tokens: tokens, transport: transport, waitsOnRateLimit: waitsOnRateLimit)
    }

    func makeEngine(source: any GarminDataSource, container: ModelContainer) -> SyncEngine {
        SyncEngine(
            source: source, container: container, today: { Day.today() }, fitLimit: fitLimit, mode: mode,
            deferredFITOlderThanDays: deferredFITOlderThanDays, excludedActivityIds: ActivityExclusionStore().deletedIds
        )
    }
}
