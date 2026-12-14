import FITReader
import Foundation
import Storage
import SwiftData
import Synchronization
import LoopCore
import WorkoutAnalysis

private let crossingMapRevision = Mutex(0)

enum CrossingMapStore {
    private typealias C = CrossingMapConstants

    nonisolated static var revision: Int { crossingMapRevision.withLock { $0 } }

    nonisolated static var fileURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent(C.fileName)
    }

    nonisolated static func read(from url: URL? = fileURL) -> CrossingMapFile {
        guard let url, let data = try? Data(contentsOf: url) else { return CrossingMapFile() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(CrossingMapFile.self, from: data)) ?? CrossingMapFile()
    }

    nonisolated static func points(from url: URL? = fileURL) -> [String: [Coordinate]] {
        read(from: url).tiles.mapValues(\.points)
    }

    nonisolated static func write(_ file: CrossingMapFile, to url: URL? = fileURL) {
        guard let url else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(file), (try? data.write(to: url, options: .atomic)) != nil else { return }
        crossingMapRevision.withLock { $0 += 1 }
    }

    nonisolated static func refreshInBackground(container: ModelContainer) {
        Task.detached(priority: .utility) {
            await CrossingMapRefreshGate.shared.run { await refresh(container: container) }
        }
    }

    nonisolated static func refreshBeforeClose(container: ModelContainer) async {
        let running = Task.detached(priority: .utility) {
            await CrossingMapRefreshGate.shared.run { await refresh(container: container) }
        }
        let waiter = CrossingMapWaiter()
        Task {
            await running.value
            waiter.finish()
        }
        let timer = Task {
            try? await Task.sleep(for: C.closeWaitLimit)
            waiter.finish()
        }
        await withTaskCancellationHandler {
            await waiter.wait()
        } onCancel: {
            waiter.finish()
        }
        timer.cancel()
    }

    nonisolated static func refresh(container: ModelContainer, today: Day = .today(), now: Date = .now) async {
        let tiles = TrainerHistoryLoader.pauseTiles(container: container, today: today)
        let stored = read()
        let kept = CrossingMap.pruned(stored, keeping: tiles)
        if kept != stored { write(kept) }
        let pending = CrossingMap.pending(tiles, file: kept, now: now)
        guard !pending.isEmpty else { return }
        let session = URLSession(configuration: .ephemeral)
        for tile in pending {
            let points = await CrossingMap.fetch(tile, session: session)
            var file = read()
            if let points {
                file.tiles[tile.key] = CrossingMapTile(fetchedAt: now, points: points)
                file.failedAt[tile.key] = nil
            } else {
                file.failedAt[tile.key] = now
            }
            write(file)
        }
    }
}
