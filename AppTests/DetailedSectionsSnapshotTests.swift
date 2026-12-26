import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct DetailedSectionsSnapshotTests {
    private typealias F = DetailedNarrativeFixtures
    private typealias X = DetailedSectionsFixtures
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    @Test(arguments: DetailedSectionsFixtures.Workout.allCases) func geminiExamplesPassTheCheck(workout: DetailedSectionsFixtures.Workout) throws {
        let reply = try #require(DetailedSectionsReplies.all[workout])
        let accepted = try accepted(workout)

        #expect(accepted.sections?.filter { $0.kind != .next }.map(\.text) == NarrativeSectionKind.allCases.compactMap { kind in reply.sections.first { $0.part == kind.rawValue }?.text })
        #expect(accepted.sections?.last?.steps == reply.steps)
        #expect(accepted.parts?.values.flatMap { $0 }.allSatisfy { $0 != nil } ?? true)
        #expect((accepted.parts?.count ?? 0) == (reply.blocks?.count ?? 0))
    }

    @Test(arguments: DetailedSectionsFixtures.Workout.allCases) func pagesRender(workout: DetailedSectionsFixtures.Workout) async throws {
        let model = X.model(try X.container(workout))
        #expect(!model.drafts.sections.isEmpty)
        guard let output = Self.output else { return }
        try X.plain(model).write(to: output.appending(path: "texto-\(workout.rawValue).txt"), atomically: true, encoding: .utf8)
        let request = DetailedNarrativeFacts.request(try #require(DetailedNarrativeSource.load(activityId: F.garminId, container: try X.container(workout), watch: .garmin)))
        let prompt = DetailedNarrativePrompt.make(request)
        try ("\(GeminiClient.body(prompt)?.count ?? 0) bytes\n" + prompt.instructions + "\n=====\n" + prompt.input).write(to: output.appending(path: "prompt-\(workout.rawValue).txt"), atomically: true, encoding: .utf8)
        if DetailedSectionsReplies.all.isEmpty { return }
        for (text, narrative) in [("gemini", try accepted(workout)), ("app", nil)] {
            let written = WrittenAnalysis.resolve(gemini: narrative, apple: [:], drafts: model.drafts)
            try await capture("\(workout.rawValue)-\(text)", DetailedAnalysisContent(model: model, written: written, status: .app), output: output)
        }
    }

    private func accepted(_ workout: DetailedSectionsFixtures.Workout) throws -> DetailedNarrative {
        let source = try #require(DetailedNarrativeSource.load(activityId: F.garminId, container: try X.container(workout), watch: .garmin))
        return DetailedNarrativeCheck.accepted(try #require(DetailedSectionsReplies.all[workout]), request: DetailedNarrativeFacts.request(source))
    }

    private func capture(_ name: String, _ view: some View, output: URL) async throws {
        for (device, width, height) in [("iphone", 440.0, 2_730.0), ("ipad-1192", 1_192, 1_900), ("ipad-1590", 1_590, 1_700)] {
            for scheme in [ColorScheme.light, .dark] {
                let content = view
                    .padding(.horizontal, BrandConstants.screenPadding)
                    .padding(.vertical, DSSpacing.s4)
                    .frame(width: width)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(BrandColors.background)
                    .environment(\.colorScheme, scheme)
                    .environment(\.horizontalSizeClass, device == "iphone" ? .compact : .regular)
                    .ignoresSafeArea()
                let pages = device == "iphone" ? 2 : 1
                for page in 0 ..< pages {
                    let host = UIHostingController(rootView: content.offset(y: -CGFloat(page) * height).frame(height: height, alignment: .top).clipped())
                    host.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
                    let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
                    let window = UIWindow(windowScene: scene)
                    window.overrideUserInterfaceStyle = host.overrideUserInterfaceStyle
                    window.frame = CGRect(x: 0, y: 0, width: width, height: height)
                    window.rootViewController = host
                    window.makeKeyAndVisible()
                    try await Task.sleep(for: .milliseconds(500))
                    let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
                    let suffix = pages > 1 ? "-\(page + 1)" : ""
                    try image.pngData()?.write(to: output.appending(path: "\(name)-\(device)-\(scheme == .dark ? "escuro" : "claro")\(suffix).png"))
                    window.isHidden = true
                }
            }
        }
    }
}
