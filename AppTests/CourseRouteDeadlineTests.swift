import Foundation
import Testing
@testable import loop

@MainActor
@Suite(.timeLimit(.minutes(1))) struct CourseRouteDeadlineTests {
    @MainActor
    private final class Operation {
        var answer: CourseRouteDeadline<Int>.Answer?
        var starts = 0
        var cancels = 0

        func run(limit: Duration) async -> Result<Int, any Error> {
            do {
                return .success(try await CourseRouteDeadline<Int>.run(limit: limit) { answer in
                    starts += 1
                    self.answer = answer
                } cancel: {
                    self.cancels += 1
                })
            } catch {
                return .failure(error)
            }
        }
    }

    private func isTimeout(_ result: Result<Int, any Error>) -> Bool {
        if case .failure(CourseRouterError.timedOut) = result { true } else { false }
    }

    private func isCancellation(_ result: Result<Int, any Error>) -> Bool {
        if case .failure(let error) = result { error is CancellationError } else { false }
    }

    @Test func answerInTimeIsReturned() async throws {
        let operation = Operation()
        let running = Task { await operation.run(limit: .seconds(30)) }
        await EditorWait.until { operation.answer != nil }

        operation.answer?(.success(7))

        #expect(try await running.value.get() == 7)
        await EditorWait.forPendingWork()
        #expect(operation.cancels == 0)
    }

    @Test func immediateAnswerIsReturned() async throws {
        let value = try await CourseRouteDeadline<Int>.run(limit: .seconds(30)) { $0(.success(3)) } cancel: {}

        #expect(value == 3)
    }

    @Test func operationThatNeverAnswersTimesOut() async {
        let operation = Operation()

        let result = await operation.run(limit: .milliseconds(20))

        #expect(isTimeout(result))
        await EditorWait.forPendingWork()
        #expect(operation.cancels == 1)
    }

    @Test func answerAfterTheTimeoutIsIgnored() async {
        let operation = Operation()

        let result = await operation.run(limit: .milliseconds(20))
        operation.answer?(.success(7))
        operation.answer?(.success(8))

        #expect(isTimeout(result))
    }

    @Test func cancellationDoesNotWaitForTheOperation() async {
        let operation = Operation()
        let running = Task { await operation.run(limit: .seconds(30)) }
        await EditorWait.until { operation.answer != nil }

        running.cancel()
        let result = await running.value

        #expect(isCancellation(result))
        await EditorWait.forPendingWork()
        #expect(operation.cancels == 1)
        operation.answer?(.success(7))
    }

    @Test func cancelledBeforeStartingNeverStarts() async {
        let operation = Operation()
        let running = Task { await operation.run(limit: .seconds(30)) }
        running.cancel()

        #expect(isCancellation(await running.value))
        #expect(operation.starts == 0)
    }
}
