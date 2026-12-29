import Foundation
import GarminAPI
import Metrics
import Synchronization
@testable import loop

enum ReliefFixtures {
    static let metersPerDegree = 111_194.93
    static let origin = (lat: 10.02, lon: 20.02)

    static func path(_ vertices: [(east: Double, north: Double)]) -> [GarminCoursePoint] {
        GarminCourses.measured(vertices.map { coordinate(east: $0.east, north: $0.north, altitude: nil) })
    }

    static func run(from: Double, to: Double, north: Double = 0, altitude: (Double) -> Double) -> [GarminCoursePoint] {
        GarminCourses.measured(stride(from: from, through: to, by: 5).map { coordinate(east: $0, north: north, altitude: altitude($0)) })
    }

    static func coordinate(east: Double, north: Double, altitude: Double?) -> (latitude: Double, longitude: Double, altitude: Double?) {
        (origin.lat + north / metersPerDegree, origin.lon + east / (metersPerDegree * cos(origin.lat * .pi / 180)), altitude)
    }

    static func png(width: Int = 256, height: Int = 256, gamma: UInt32? = nil, color: (Int, Int) -> [UInt8]) -> Data {
        var raw: [UInt8] = []
        for row in 0..<height {
            raw.append(0)
            for column in 0..<width { raw += color(column, row) }
        }
        var data = Data([137, 80, 78, 71, 13, 10, 26, 10])
        data += chunk("IHDR", bytes(UInt32(width)) + bytes(UInt32(height)) + [8, 2, 0, 0, 0])
        if let gamma { data += chunk("gAMA", bytes(gamma)) }
        data += chunk("IDAT", stored(raw))
        data += chunk("IEND", [])
        return data
    }

    private static func stored(_ raw: [UInt8]) -> [UInt8] {
        var result: [UInt8] = [0x78, 0x01]
        var start = 0
        while start < raw.count {
            let end = min(start + 65_535, raw.count)
            let size = UInt16(end - start)
            result += [end == raw.count ? 1 : 0, UInt8(size & 255), UInt8(size >> 8), UInt8(~size & 255), UInt8(~size >> 8)]
            result += raw[start..<end]
            start = end
        }
        var a: UInt32 = 1
        var b: UInt32 = 0
        for byte in raw {
            a = (a + UInt32(byte)) % 65_521
            b = (b + a) % 65_521
        }
        return result + bytes(b << 16 | a)
    }

    private static func chunk(_ name: String, _ body: [UInt8]) -> Data {
        let content = Array(name.utf8) + body
        return Data(bytes(UInt32(body.count)) + content + bytes(crc(content)))
    }

    private static func crc(_ content: [UInt8]) -> UInt32 {
        ~content.reduce(UInt32.max) { crc, byte in
            (0..<8).reduce(crc ^ UInt32(byte)) { value, _ in value & 1 == 1 ? value >> 1 ^ 0xEDB8_8320 : value >> 1 }
        }
    }

    private static func bytes(_ value: UInt32) -> [UInt8] {
        [24, 16, 8, 0].map { UInt8(value >> $0 & 255) }
    }
}

final class ReliefServer: Sendable {
    private let received = Mutex<[URLRequest]>([])
    private let answer: @Sendable (URLRequest) throws -> (Data, Int)

    init(_ answer: @escaping @Sendable (URLRequest) throws -> (Data, Int)) {
        self.answer = answer
    }

    var requests: [URLRequest] { received.withLock { $0 } }

    func fetch(_ request: URLRequest) async throws -> (Data, URLResponse) {
        received.withLock { $0.append(request) }
        try await Task.sleep(for: .milliseconds(50))
        let (data, status) = try answer(request)
        guard let url = request.url, let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (data, response)
    }
}
