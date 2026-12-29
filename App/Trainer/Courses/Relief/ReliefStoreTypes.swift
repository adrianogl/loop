import Foundation

typealias ReliefFetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)
