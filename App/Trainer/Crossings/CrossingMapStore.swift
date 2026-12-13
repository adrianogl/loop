import FITReader
import Foundation
import Storage
import SwiftData
import TrainingCore
import WorkoutAnalysis

enum CrossingMapStore {
    private typealias C = CrossingMapConstants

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
        guard let data = try? encoder.encode(file) else { return }
        try? data.write(to: url, options: .atomic)
    }

    nonisolated static func refreshInBackground(container: ModelContainer) {
        Task.detached(priority: .utility) {
            guard await CrossingMapRefreshGate.shared.enter() else { return }
            await refresh(container: container)
            await CrossingMapRefreshGate.shared.leave()
        }
    }

    nonisolated static func refresh(container: ModelContainer, today: Day = .today(), now: Date = .now) async {
        let tiles = TrainerHistoryLoader.pauseTiles(container: container, today: today)
        let pending = CrossingMap.pending(tiles, file: read(), now: now)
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
