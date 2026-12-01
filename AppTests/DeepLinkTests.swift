import Foundation
import Testing
@testable import trAIning

@MainActor @Suite struct DeepLinkTests {
    private func link(_ text: String) -> DeepLink? {
        DeepLink(url: URL(string: text)!)
    }

    @Test func parsesEveryNotificationLink() {
        #expect(link("training://hoje/prontidao") == .readiness)
        #expect(link("training://hoje") == .section(.today))
        #expect(link("training://ajustes") == .section(.more))
        #expect(link("training://mais") == .section(.more))
        #expect(link(DeepLinkConstants.moreWatch) == .more(.watch))
        #expect(link(DeepLinkConstants.moreAbout) == .more(.about))
        #expect(link("training://provas") == .section(.races))
        #expect(link(DeepLink.workoutURL(123)) == .workout(123))
        #expect(link("training://treinos") == .section(.workouts))
        #expect(link(DeepLinkConstants.trainerStrength) == .trainer(.strength))
        #expect(link(DeepLinkConstants.trainerChanges) == .trainer(.changes))
        #expect(link(DeepLinkConstants.trainerSend) == .more(.watch))
        #expect(link(DeepLink.trainerDayURL("2026-11-25")) == .trainer(.day("2026-11-25")))
        #expect(link("https://training.aglv.dev") == nil)
    }

    @Test func trainerLinksOpenWorkoutsWithTheRoute() {
        #expect(link(DeepLinkConstants.trainerStrength)?.section == .workouts)
        #expect(link(DeepLinkConstants.trainerStrength)?.trainerPath == [.strength])
        #expect(link(DeepLinkConstants.trainerSend)?.section == .more)
        #expect(link(DeepLinkConstants.trainerSend)?.trainerPath == nil)
        #expect(link(DeepLinkConstants.trainerSend)?.moreItem == .watch)
        #expect(link(DeepLinkConstants.more)?.moreItem == nil)
        #expect(link(DeepLink.trainerDayURL("2026-11-25"))?.trainerPath == [.day("2026-11-25")])
        #expect(link("training://treinador") == .section(.trainer))
        #expect(link("training://treinador")?.section == .workouts)
        #expect(link("training://treinador")?.trainerPath == [])
        #expect(link("training://treinos")?.trainerPath == nil)
        #expect(link(DeepLink.workoutURL(5))?.trainerPath == [.workout(5)])
    }

    @Test func centerKeepsTheLinkUntilTheScreenTakesIt() {
        let center = DeepLinkCenter()
        center.open(URL(string: DeepLink.workoutURL(7))!)
        #expect(center.take { $0 == .readiness } == nil)
        #expect(center.pending == .workout(7))
        #expect(center.take { if case .workout = $0 { true } else { false } } == .workout(7))
        #expect(center.pending == nil)
    }
}
