import Insights
import LoopCore
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct AchievementsTests {
    private static func day(_ iso: String) -> Day { Day(iso: iso)! }

    private static func badge(
        _ id: String, _ kind: PlanBadgeKind, _ title: String, earned: String? = nil, progress: (Int, Int)? = nil,
        next: String? = nil, isOpen: Bool = true, due: String? = nil
    ) -> PlanBadge {
        PlanBadge(
            id: id, kind: kind, title: title,
            earned: earned.map { PlanBadgeEarned(id: id, block: "b", kind: kind, title: title, day: day($0), activityId: 1) },
            progress: progress.map { PlanBadgeProgress(done: $0.0, total: $0.1, nextDay: next.map(day)) },
            isOpen: isOpen, dueDay: due.map(day)
        )
    }

    private static let long20 = badge("long-20", .long, "Longão 20 km", progress: (18, 20), next: "2030-01-06")

    private static let board = PlanBadgeBoard(block: "b", name: "Meia de exemplo", badges: [
        badge("long-10", .long, "Longão 10 km", earned: "2029-11-28", progress: (10, 10), isOpen: false),
        badge("long-15", .long, "Longão 15 km", earned: "2029-12-05", progress: (15, 15), isOpen: false),
        long20,
        badge("threshold-base", .threshold, "Limiares no alvo na base", progress: (2, 4), isOpen: false),
        badge("vo2max-base", .vo2max, "VO2 no alvo na base", progress: (1, 3), isOpen: false),
        badge("threshold-build", .threshold, "Limiares no alvo na construção", progress: (3, 5), next: "2030-01-08"),
        badge("vo2max-build", .vo2max, "VO2 no alvo na construção", progress: (2, 4), next: "2030-01-10"),
        badge("strength-4", .strength, "4 semanas de força", progress: (2, 4)),
        badge("strength-8", .strength, "8 semanas de força", progress: (2, 8)),
        badge("strength-12", .strength, "12 semanas de força", progress: (2, 12)),
        badge("light-8", .lightWeek, "Semana leve · sem 8", due: "2030-01-21"),
        badge("threshold-specific", .threshold, "Limiares no alvo no específico", progress: (0, 4), next: "2030-02-12"),
        badge("goal", .goal, "Meta da prova", due: "2030-04-07"),
    ], next: long20)

    private static func challenge(_ states: [PhaseChallengeTickState]) -> PhaseChallenge {
        PhaseChallenge(
            key: "k", kind: .easyHeartRate, phase: .build, heartRateCeiling: 150, evidence: PhaseChallengeEvidence(flagged: 3, total: 8),
            weekStart: day("2029-12-31"), ticks: states.enumerated().map {
                PhaseChallengeTick(day: day("2030-01-02").adding(days: $0.offset), state: $0.element, heartRate: nil, activityId: nil)
            }, daysLeft: 3
        )
    }

    @Test func eachBadgeShowsWhatItNeeds() {
        let status = Dictionary(uniqueKeysWithValues: Self.board.badges.map { ($0.id, GamificationText.badgeStatus($0)) })
        #expect(status["long-10"] == GamificationText.shortDate(Self.day("2029-11-28")))
        #expect(status["long-20"] == "18 de 20 km")
        #expect(status["threshold-build"] == "3 de 5")
        #expect(status["threshold-base"] == "fora do alvo")
        #expect(status["light-8"] == "semana de " + GamificationText.shortDate(Self.day("2030-01-21")))
        #expect(status["goal"] == GamificationText.shortDate(Self.day("2030-04-07")))
    }

    @Test func nextDetailNamesTheLongestRunAndTheNextChance() {
        #expect(GamificationText.nextDetail(Self.long20).hasPrefix("Seu maior até agora: 18 km. O próximo é domingo"))
        #expect(GamificationText.nextDetail(Self.badge("long-10", .long, "Longão 10 km", progress: (0, 10))) == "Nenhum longão ainda.")
    }

    @Test func challengeDaysUseShortNamesWhenThereAreMany() {
        let two = Self.challenge([.done, .pending]).ticks
        #expect(two.map { GamificationText.challengeDay($0, count: 2) } == ["✓\u{00A0}quarta", "quinta"])
        #expect(GamificationText.challengeDay(two[0], count: 4) == "✓\u{00A0}" + TrainerText.weekdayShort(two[0].day))
        #expect(GamificationText.challengeDayLabel(two[1]) == "quinta, pendente")
    }

    @Test func snapshots() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let page = EvolutionAchievementsPage(board: Self.board, challenge: Self.challenge([.done, .pending]), tally: PhaseChallengeTally(done: 3, missed: 1, streak: 2))
        func section(_ challenge: PhaseChallenge?, board: PlanBadgeBoard? = Self.board) -> some View {
            ScrollView { EvolutionAchievementsSection(board: board, challenge: challenge).padding(16) }.background(BrandColors.background)
        }
        func save(_ view: some View, _ name: String, width: CGFloat, height: CGFloat, regular: Bool, dark: Bool, type: DynamicTypeSize = .large) async throws {
            let root = NavigationStack { view }
                .environment(\.horizontalSizeClass, regular ? .regular : .compact)
                .environment(\.dynamicTypeSize, type)
            let window = UIWindow(windowScene: scene)
            window.frame = CGRect(x: 0, y: 0, width: width, height: height)
            window.overrideUserInterfaceStyle = dark ? .dark : .light
            window.rootViewController = UIHostingController(rootView: root)
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(500))
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            try image.pngData()?.write(to: URL(filePath: dir).appending(path: name + ".png"))
            window.isHidden = true
        }
        for dark in [false, true] {
            let theme = dark ? "escuro" : "claro"
            try await save(section(Self.challenge([.done, .pending])), "secao-iphone-\(theme)", width: 440, height: 620, regular: false, dark: dark)
            try await save(section(Self.challenge([.done, .failed, .pending, .pending])), "secao-ipad-\(theme)", width: 560, height: 420, regular: true, dark: dark)
            try await save(page, "pagina-iphone-\(theme)", width: 440, height: 1200, regular: false, dark: dark)
            try await save(page, "pagina-ipad-\(theme)", width: 1192, height: 900, regular: true, dark: dark)
            try await save(page, "pagina-ipad-largo-\(theme)", width: 1590, height: 900, regular: true, dark: dark)
        }
        try await save(section(Self.challenge([.done, .pending])), "secao-letra-grande", width: 440, height: 1100, regular: false, dark: false, type: .accessibility3)
        try await save(section(nil, board: nil), "secao-sem-plano", width: 440, height: 300, regular: false, dark: false)
    }
}
