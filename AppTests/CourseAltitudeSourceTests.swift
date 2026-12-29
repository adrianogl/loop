import FITReader
import Foundation
import GarminAPI
import Metrics
import Storage
import SwiftData
import Testing
@testable import loop

@Suite struct CourseAltitudeSourceTests {
    private typealias F = ReliefFixtures

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let path = ReliefFixtures.path([(0, 0), (430, 0), (1_000, 0)])
    private let flat = ReliefFixtures.png { _, _ in [131, 32, 0] }

    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("relief-\(UUID().uuidString)")
    }

    private func store(_ server: ReliefServer, folder: URL? = nil) -> ReliefStore {
        ReliefStore(folder: folder ?? self.folder(), fetch: server.fetch)
    }

    @Test func recordedNeedsNinetyPercent() throws {
        let run = F.run(from: 0, to: 930) { 800 + $0 / 100 }
        let found = try #require(CourseAltitudeSource.recorded(path, runs: [run]))
        #expect(found.allSatisfy { $0.altitude != nil })
        let middle = try #require(found.first { abs($0.distance - 500) < 0.5 }?.altitude)
        #expect(abs(middle - 805) < 0.2)
        #expect(abs((found.last?.altitude ?? 0) - 809.3) < 0.2)

        #expect(CourseAltitudeSource.recorded(path, runs: [F.run(from: 0, to: 780) { _ in 800 }]) == nil)
        let halves = [F.run(from: 0, to: 500) { _ in 800 }, F.run(from: 500, to: 1_000) { _ in 800 }]
        #expect(CourseAltitudeSource.recorded(path, runs: halves) == nil)
    }

    @Test func largestCoverageWinsThenTheFirst() {
        let partial = F.run(from: 0, to: 930) { _ in 700 }
        let newest = F.run(from: -50, to: 1_050) { _ in 800 }
        let oldest = F.run(from: -50, to: 1_050) { _ in 900 }
        let found = CourseAltitudeSource.recorded(path, runs: [partial, newest, oldest])
        #expect(found?.allSatisfy { $0.altitude == 800 } == true)
    }

    @Test func recordedKeepsTheShapeAndTheLength() throws {
        let corner = F.path([(0, 0), (430, 0), (430, 333)])
        let run = F.run(from: 0, to: 430) { _ in 800 }
            + GarminCourses.measured(stride(from: 0.0, through: 333, by: 5).map { F.coordinate(east: 430, north: $0, altitude: 800) })
        let found = try #require(CourseAltitudeSource.recorded(corner, runs: [run]))
        #expect(keepsShape(found, of: corner))
    }

    @Test func reliefKeepsTheShapeAndTheLength() async throws {
        let corner = F.path([(0, 0), (430, 0), (430, 333)])
        let flat = flat
        let store = store(ReliefServer { _ in (flat, 200) })
        let found = try #require(await CourseAltitudeSource.relief(corner, store: store))
        #expect(keepsShape(found, of: corner))
        #expect(found.allSatisfy { $0.altitude == 800 })
    }

    private func keepsShape(_ found: [GarminCoursePoint], of path: [GarminCoursePoint]) -> Bool {
        let measured = GarminCourses.measured(found.map { ($0.latitude, $0.longitude, $0.altitude) })
        let hasVertices = path.allSatisfy { vertex in
            found.contains { $0.latitude == vertex.latitude && $0.longitude == vertex.longitude && $0.distance == vertex.distance }
        }
        return hasVertices && found.last?.distance == path.last?.distance
            && abs((measured.last?.distance ?? 0) - (path.last?.distance ?? 0)) < 0.01
    }

    @Test func reliefFollowsTheSlope() async throws {
        let server = ReliefServer { request in
            let x = Int(request.url?.deletingLastPathComponent().lastPathComponent ?? "") ?? 0
            return (F.png { column, _ in
                let pixels = (x - 2_275) * 256 + column
                return [131, UInt8(clamping: pixels / 4), UInt8(pixels % 4 * 64)]
            }, 200)
        }
        let long = F.path([(0, 0), (4_000, 0)])
        let found = try #require(await CourseAltitudeSource.relief(long, store: store(server)))
        let start = try #require(found.first { $0.distance >= 1_000 })
        let end = try #require(found.first { $0.distance >= 3_000 })
        let climbed = try #require(end.altitude) - (try #require(start.altitude))
        let pixels = ReliefTile.pixel(lat: end.latitude, lon: end.longitude).x - ReliefTile.pixel(lat: start.latitude, lon: start.longitude).x
        #expect(abs(climbed - pixels / 4) < 0.1)
    }

    @Test func failedTileReturnsNil() async {
        let flat = flat
        let small = F.png(width: 2, height: 2) { _, _ in [131, 32, 0] }
        let servers = [
            ReliefServer { _ in throw URLError(.notConnectedToInternet) },
            ReliefServer { _ in (flat, 404) },
            ReliefServer { _ in (Data("erro".utf8), 200) },
            ReliefServer { _ in (small, 200) },
        ]
        for server in servers {
            #expect(await CourseAltitudeSource.relief(path, store: store(server)) == nil)
        }
    }

    @Test func oneFailedTileDropsTheWholePath() async {
        let flat = flat
        let long = F.path([(0, 0), (12_000, 0)])
        let server = ReliefServer { request in
            request.url?.absoluteString.contains("/2275/") == true ? (flat, 200) : (flat, 500)
        }
        #expect(await CourseAltitudeSource.relief(long, store: store(server)) == nil)
        #expect(server.requests.count > 1)
    }

    @Test func failureIsTriedAgain() async {
        let flat = flat
        let folder = folder()
        #expect(await CourseAltitudeSource.relief(path, store: store(ReliefServer { _ in (flat, 503) }, folder: folder)) == nil)
        #expect(await CourseAltitudeSource.relief(path, store: store(ReliefServer { _ in (flat, 200) }, folder: folder)) != nil)
    }

    @Test func concurrentRequestsShareTheDownload() async {
        let flat = flat
        let server = ReliefServer { _ in (flat, 200) }
        let store = store(server)
        async let first = CourseAltitudeSource.relief(path, store: store)
        async let second = CourseAltitudeSource.relief(path, store: store)
        #expect(await first != nil)
        #expect(await second != nil)
        #expect(server.requests.count == Set(server.requests.compactMap(\.url)).count)
    }

    @Test func savedTileNeedsNoNetwork() async {
        let flat = flat
        let folder = folder()
        #expect(await CourseAltitudeSource.relief(path, store: store(ReliefServer { _ in (flat, 200) }, folder: folder)) != nil)
        let offline = ReliefServer { _ in throw URLError(.notConnectedToInternet) }
        #expect(await CourseAltitudeSource.relief(path, store: store(offline, folder: folder)) != nil)
        #expect(offline.requests.isEmpty)
    }

    @Test func requestCarriesOnlyTheTile() throws {
        let request = try #require(ReliefStore.request(ReliefTile(x: 2_275, y: 1_933)))
        #expect(request.url?.absoluteString == "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/12/2275/1933.png")
        #expect(request.httpBody == nil)
        #expect(request.allHTTPHeaderFields == ["User-Agent": "loop", "Accept-Language": "*"])
    }

    @Test(arguments: [nil, 100_000, 45_455] as [UInt32?])
    func decoderKeepsTheRawBytes(gamma: UInt32?) throws {
        let colors: [[UInt8]] = [[131, 32, 0], [128, 0, 0], [1, 2, 3], [250, 127, 64], [17, 200, 99], [0, 255, 254]]
        let png = F.png(width: 3, height: 2, gamma: gamma) { colors[$1 * 3 + $0] }
        let image = try #require(ReliefImage(png: png))
        #expect(image.width == 3)
        #expect(image.height == 2)
        #expect(image.pixels == colors.flatMap { $0 })
        #expect(image.meters(column: 0, row: 0) == 800)
        #expect(image.meters(column: 1, row: 0) == 0)
    }

    @Test func recordedRunComesBeforeTheRelief() async {
        let flat = flat
        let server = ReliefServer { _ in (flat, 200) }
        let store = store(server)
        let covered = await CourseAltitudeSource.altitudes(path, runs: [F.run(from: 0, to: 1_000) { _ in 640 }], store: store)
        #expect(covered?.allSatisfy { $0.altitude == 640 } == true)
        #expect(server.requests.isEmpty)
        let uncovered = await CourseAltitudeSource.altitudes(path, runs: [F.run(from: 0, to: 700) { _ in 640 }], store: store)
        #expect(uncovered?.allSatisfy { $0.altitude == 800 } == true)
    }

    @Test func cancelledReliefReturnsNil() async {
        let flat = flat
        let path = path
        let store = store(ReliefServer { _ in (flat, 200) })
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await CourseAltitudeSource.relief(path, store: store)
        }
        #expect(await task.value == nil)
    }

    @Test func pointWithoutReliefReturnsNil() async {
        let flat = flat
        let broken = GarminCoursePoint(latitude: .nan, longitude: 20.02, altitude: nil, distance: 1_050)
        #expect(await CourseAltitudeSource.relief(path + [broken], store: store(ReliefServer { _ in (flat, 200) })) == nil)
    }

    @Test func pathWithoutLengthHasNoAltitude() async {
        let flat = flat
        let server = ReliefServer { _ in (flat, 200) }
        #expect(CourseAltitudeSource.recorded([], runs: []) == nil)
        #expect(await CourseAltitudeSource.relief([], store: store(server)) == nil)
        #expect(await CourseAltitudeSource.relief(Array(path.prefix(1)), store: store(server)) == nil)
    }

    @Test func candidatesAreRecentNearbyRunsNewestFirst() async throws {
        let container = try TrainingSchema.container(inMemory: true)
        let context = ModelContext(container)
        func insert(_ id: Int64, days: Double, type: String = "running", east: Double = 0, hasRoute: Bool = true) throws {
            let run = F.run(from: east, to: east + 1_000) { _ in Double(id) }
            let samples = run.enumerated().map { index, point in
                var sample = FITSample(t: Double(index))
                sample.lat = point.latitude
                sample.lon = point.longitude
                sample.altitude = point.altitude
                return sample
            }
            let record = ActivityRecord(activityId: id, typeKey: type, start: now.addingTimeInterval(-days * 86_400))
            record.samplesData = FITSampleCoding.encode(samples)
            if hasRoute { record.routeData = try JSONEncoder().encode(run.map { Coordinate(lat: $0.latitude, lon: $0.longitude) }) }
            context.insert(record)
        }
        try insert(9_000_001, days: 40)
        try insert(9_000_002, days: 2, hasRoute: false)
        try insert(9_000_003, days: 91)
        try insert(9_000_004, days: 3, type: "cycling")
        try insert(9_000_005, days: 4, east: 20_000)
        try context.save()

        let runs = await CourseRunTracks.recent(near: path, container: container, now: now)
        #expect(runs.compactMap { $0.first?.altitude } == [9_000_002, 9_000_001])
    }
}
