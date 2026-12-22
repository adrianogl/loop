import Foundation
import Testing
@testable import loop

@MainActor @Suite struct DeepLinkTests {
    private func link(_ text: String) -> DeepLink? {
        DeepLink(url: URL(string: text)!)
    }

    @Test func parsesEveryNotificationLink() {
        #expect(link("loop://hoje/prontidao") == .readiness)
        #expect(link("loop://hoje") == .section(.today))
        #expect(link("loop://ajustes") == .section(.more))
        #expect(link("loop://mais") == .section(.more))
        #expect(link(DeepLinkConstants.moreWatch) == .more(.watch))
        #expect(link(DeepLinkConstants.moreAbout) == .more(.about))
        #expect(link("loop://provas") == .section(.races))
        #expect(link(DeepLink.workoutURL(123)) == .workout(123))
        #expect(link("loop://treinos") == .section(.workouts))
        #expect(link(DeepLinkConstants.trainerStrength) == .trainer(.strength))
        #expect(link(DeepLinkConstants.trainerChanges) == .trainer(.changes))
        #expect(link(DeepLinkConstants.trainerSend) == .more(.watch))
        #expect(link(DeepLink.trainerDayURL("2026-11-25")) == .trainer(.day("2026-11-25")))
        #expect(link("https://loop.aglv.dev") == nil)
    }

    @Test func onlyTheLoopSchemeOpensScreens() {
        for path in ["hoje/prontidao", "hoje", "ajustes", "mais/relogio", "provas", "treinos/123", "treinador/forca", "treinador/dia/2026-11-25"] {
            #expect(link("loop://\(path)") != nil)
            #expect(link("training://\(path)") == nil)
        }
        #expect(link("loop-ciq://hoje") == nil)
    }

    @Test func generatedLinksUseTheLoopScheme() {
        #expect(DeepLink.workoutURL(1).hasPrefix("loop://"))
        #expect(DeepLinkConstants.today == "loop://hoje")
    }

    @Test func trainerLinksOpenWorkoutsWithTheRoute() {
        #expect(link(DeepLinkConstants.trainerStrength)?.section == .workouts)
        #expect(link(DeepLinkConstants.trainerStrength)?.trainerPath == [.strength])
        #expect(link(DeepLinkConstants.trainerSend)?.section == .more)
        #expect(link(DeepLinkConstants.trainerSend)?.trainerPath == nil)
        #expect(link(DeepLinkConstants.trainerSend)?.moreItem == .watch)
        #expect(link(DeepLinkConstants.more)?.moreItem == nil)
        #expect(link(DeepLink.trainerDayURL("2026-11-25"))?.trainerPath == [.day("2026-11-25")])
        #expect(link("loop://treinador") == .section(.trainer))
        #expect(link("loop://treinador")?.section == .workouts)
        #expect(link("loop://treinador")?.trainerPath == [])
        #expect(link("loop://treinos")?.trainerPath == nil)
        #expect(link(DeepLink.workoutURL(5))?.trainerPath == [.workout(5)])
    }

    @Test func planLinksFromMoreOpenThePlanTab() {
        #expect(link(DeepLinkConstants.moreRun) == .section(.trainer))
        #expect(link(DeepLinkConstants.moreRun)?.trainerPath == [])
        #expect(link(DeepLinkConstants.moreStrength) == .trainer(.strengthPlan))
        #expect(link(DeepLinkConstants.moreCourses) == .trainer(.courses))
        #expect(link(DeepLinkConstants.moreHistory) == .trainer(.history))
        for url in [DeepLinkConstants.moreRun, DeepLinkConstants.moreStrength, DeepLinkConstants.moreCourses, DeepLinkConstants.moreHistory] {
            #expect(link(url)?.section == .workouts)
            #expect(link(url)?.moreItem == nil)
        }
        #expect(link(DeepLinkConstants.moreStrength)?.trainerPath == [.strengthPlan])
        #expect(link(DeepLinkConstants.moreRun) != link(DeepLinkConstants.trainerStrength))
        #expect(link("loop://mais/inexistente") == .section(.more))
    }

    @Test func centerKeepsTheLinkUntilTheScreenTakesIt() {
        let center = DeepLinkCenter()
        center.open(URL(string: DeepLink.workoutURL(7))!)
        #expect(center.take { $0 == .readiness } == nil)
        #expect(center.pending == .workout(7))
        #expect(center.take { if case .workout = $0 { true } else { false } } == .workout(7))
        #expect(center.pending == nil)
    }

    @Test @MainActor func repeatedTrainerLinkCountsAsANewOpening() throws {
        let center = DeepLinkCenter()
        let day = try #require(URL(string: "loop://treinador/dia/2026-12-22"))
        let today = try #require(URL(string: "loop://hoje"))
        center.open(day)
        center.open(today)
        center.open(day)
        #expect(center.trainerOpenings == 2)
    }
}
