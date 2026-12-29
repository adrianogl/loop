import Testing
import UIKit
@testable import loop

@MainActor @Suite struct MoreHubTests {
    @Test func moreHoldsTheProfileAndTheCourses() {
        #expect(MoreHubRoute.allCases.map(\.section) == [.more, .courses])
        #expect(MoreHubRoute.allCases.map(\.section.title) == ["Você", "Percursos"])
        #expect(MoreHubRoute(section: .courses) == .courses)
        #expect(MoreHubRoute(section: .more) == .profile)
        #expect(MoreHubRoute(section: .races) == nil)
    }

    @Test func eachRowHasItsOwnSymbol() {
        #expect(MoreHubRoute.allCases.map(\.symbol) == ["person", AppSection.courses.systemImage])
    }

    @Test func theAttentionDotKeepsItsColor() {
        let traits = UITraitCollection(userInterfaceStyle: .dark)
        #expect(MoreTabIcon.image(selected: false, attention: true, traits: traits).renderingMode == .alwaysOriginal)
        #expect(MoreTabIcon.image(selected: false, attention: false, traits: traits).renderingMode != .alwaysOriginal)
    }
}
