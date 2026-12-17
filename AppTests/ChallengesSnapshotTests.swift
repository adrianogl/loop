import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct ChallengesSnapshotTests {
    private let monday = Day(year: 2026, month: 12, day: 14)
    private let tally = PhaseChallengeTally(done: 3, missed: 1, streak: 2)

    private var challenge: PhaseChallenge {
        PhaseChallenge(
            key: "k", kind: .easyHeartRate, phase: .build, heartRateCeiling: 152, evidence: PhaseChallengeEvidence(flagged: 5, total: 9),
            weekStart: monday, ticks: [
                PhaseChallengeTick(day: monday, state: .done, heartRate: 149, activityId: 1),
                PhaseChallengeTick(day: monday.adding(days: 2), state: .done, heartRate: 150, activityId: 2),
                PhaseChallengeTick(day: monday.adding(days: 4), state: .pending, heartRate: nil, activityId: nil),
            ],
            daysLeft: 4
        )
    }

    private func week(_ offset: Int, kind: PhaseChallengeKind, phase: TrainerPhase, states: [PhaseChallengeTickState]) -> PhaseChallengeWeek {
        let start = monday.adding(days: -7 * offset)
        let ticks = states.enumerated().map { PhaseChallengeTick(day: start.adding(days: $0.offset * 2), state: $0.element, heartRate: nil, activityId: nil) }
        return PhaseChallengeWeek(
            key: "w\(offset)", weekStart: start, weekIndex: 5 - offset, phase: phase, kind: kind, heartRateCeiling: 152,
            evidence: PhaseChallengeEvidence(flagged: 2, total: 4), ticks: ticks, isClosed: true, recordedAt: .now
        )
    }

    private var weeks: [PhaseChallengeWeek] {
        [
            week(4, kind: .longComplete, phase: .general, states: [.done]),
            week(3, kind: .easyHeartRate, phase: .general, states: [.done, .done, .done]),
            week(2, kind: .qualityOnTarget, phase: .base, states: [.done, .failed]),
            week(1, kind: .longComplete, phase: .base, states: [.done]),
        ]
    }

    @Test func screensRender() async throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let output = URL(filePath: dir, directoryHint: .isDirectory)
        let section = ScrollView {
            VStack(alignment: .leading, spacing: TodayConstants.rowSpacing) {
                DSSectionTitle(GamificationText.challengesTitle)
                ChallengesSummaryCard(challenge: challenge, tally: tally)
                ChallengesSummaryCard(challenge: nil, tally: PhaseChallengeTally(done: 0, missed: 0, streak: 0))
            }
            .padding(.horizontal, BrandConstants.screenPadding)
        }
        .background(BrandBackground())
        let page = NavigationStack {
            ChallengesPageContent(subtitle: GamificationText.challengesHeader(phase: .build, weekIndex: 5, weekCount: 18), challenge: challenge, weeks: weeks, tally: tally)
        }
        let empty = NavigationStack {
            ChallengesPageContent(subtitle: nil, challenge: nil, weeks: [], tally: PhaseChallengeTally(done: 0, missed: 0, streak: 0))
        }
        let detail = NavigationStack { ChallengeDetailView(challenge: challenge, allLinkTally: tally) }
        for (name, scheme, width) in [("iphone-escuro", ColorScheme.dark, 440.0), ("ipad-claro", ColorScheme.light, 820.0)] {
            try await capture(section, scheme: scheme, size: CGSize(width: width, height: 620), to: output.appending(path: "conquistas-\(name).png"))
            try await capture(page, scheme: scheme, size: CGSize(width: width, height: 1_500), to: output.appending(path: "pagina-\(name).png"))
            try await capture(empty, scheme: scheme, size: CGSize(width: width, height: 1_000), to: output.appending(path: "pagina-vazia-\(name).png"))
            try await capture(detail, scheme: scheme, size: CGSize(width: width, height: 760), to: output.appending(path: "detalhe-\(name).png"))
        }
    }

    private func capture(_ view: some View, scheme: ColorScheme, size: CGSize, to url: URL) async throws {
        let host = UIHostingController(rootView: view.environment(\.colorScheme, scheme))
        host.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = host.overrideUserInterfaceStyle
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.makeKeyAndVisible()
        try await Task.sleep(for: .milliseconds(800))
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try image.pngData()?.write(to: url)
        window.isHidden = true
    }
}
