import Foundation
import Metrics

actor ReliefStore {
    private typealias C = ReliefStoreConstants

    static let shared = ReliefStore()

    private let folder: URL
    private let fetch: ReliefFetch
    private var images: [ReliefTile: ReliefImage] = [:]
    private var loading: [ReliefTile: Task<ReliefImage?, Never>] = [:]

    init(
        folder: URL = .cachesDirectory.appendingPathComponent(ReliefStoreConstants.folderName),
        fetch: @escaping ReliefFetch = { try await ReliefStore.session.data(for: $0) }
    ) {
        self.folder = folder
        self.fetch = fetch
    }

    static func request(_ tile: ReliefTile) -> URLRequest? {
        guard let url = URL(string: "\(C.endpoint)/\(ReliefTile.zoom)/\(tile.x)/\(tile.y).\(C.fileExtension)") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: C.requestTimeout)
        request.setValue(C.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(C.anyLanguage, forHTTPHeaderField: "Accept-Language")
        return request
    }

    func images(for tiles: Set<ReliefTile>) async -> [ReliefTile: ReliefImage]? {
        await withTaskGroup(of: (ReliefTile, ReliefImage?).self) { group in
            for tile in tiles {
                group.addTask { (tile, await self.image(for: tile)) }
            }
            var result: [ReliefTile: ReliefImage] = [:]
            for await (tile, image) in group { result[tile] = image }
            return result.count == tiles.count ? result : nil
        }
    }

    private func image(for tile: ReliefTile) async -> ReliefImage? {
        if let image = images[tile] { return image }
        if let running = loading[tile] { return await running.value }
        let task = Task.detached { [folder, fetch] in await Self.load(tile, folder: folder, fetch: fetch) }
        loading[tile] = task
        let image = await task.value
        loading[tile] = nil
        if let image {
            if images.count >= C.tilesInMemory { images.removeAll() }
            images[tile] = image
        }
        return image
    }

    private static let session = URLSession(configuration: .ephemeral)

    private static func load(_ tile: ReliefTile, folder: URL, fetch: ReliefFetch) async -> ReliefImage? {
        let file = folder.appendingPathComponent("\(tile.x)-\(tile.y).\(C.fileExtension)")
        if let saved = (try? Data(contentsOf: file)).flatMap(decoded) { return saved }
        guard let request = request(tile),
              let (data, response) = try? await fetch(request),
              (response as? HTTPURLResponse)?.statusCode == C.okStatus,
              let image = decoded(data) else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        return image
    }

    private static func decoded(_ png: Data) -> ReliefImage? {
        guard let image = ReliefImage(png: png), image.width == ReliefTile.pixels, image.height == ReliefTile.pixels else { return nil }
        return image
    }
}
