@MainActor
final class CourseRouteDeadline<Value: Sendable> {
    typealias Answer = @MainActor @Sendable (Result<Value, any Error>) -> Void

    private var continuation: CheckedContinuation<Value, any Error>?
    private var result: Result<Value, any Error>?

    static func run(limit: Duration, start: (@escaping Answer) -> Void, cancel: @escaping @MainActor () -> Void) async throws -> Value {
        try Task.checkCancellation()
        let deadline = CourseRouteDeadline()
        let timer = Task {
            try? await Task.sleep(for: limit)
            let error: any Error = Task.isCancelled ? CancellationError() : CourseRouterError.timedOut
            if deadline.finish(.failure(error)) { cancel() }
        }
        defer { timer.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                guard deadline.waits(continuation) else { return }
                start { deadline.finish($0) }
            }
        } onCancel: {
            timer.cancel()
        }
    }

    private func waits(_ continuation: CheckedContinuation<Value, any Error>) -> Bool {
        if let result {
            continuation.resume(with: result)
            return false
        }
        self.continuation = continuation
        return true
    }

    @discardableResult
    private func finish(_ result: Result<Value, any Error>) -> Bool {
        guard self.result == nil else { return false }
        self.result = result
        continuation?.resume(with: result)
        continuation = nil
        return true
    }
}
