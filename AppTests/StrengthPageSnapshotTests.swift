import GarminAPI
import Insights
import SwiftUI
import Testing
import UIKit
@testable import loop

@MainActor
@Suite struct StrengthPageSnapshotTests {
    private typealias F = StrengthPageFixtures
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let devices = [("ipad-1192", 1_192.0, 1_400.0), ("ipad-1590", 1_590, 1_400), ("iphone", 440, 2_300)]

    @Test func fourCases() async throws {
        let record = try #require(F.record())
        for (device, width, height) in Self.devices {
            for scheme in [ColorScheme.light, .dark] {
                let suffix = "\(device)-\(scheme == .dark ? "escuro" : "claro")"
                try await capture("prevista-mfit-\(suffix)", page { StrengthPlannedPage(content: StrengthPageBuilder.planned(mfit: F.workout), isWide: $0, onOpen: { _ in }) }, width, height, scheme)
                try await capture("prevista-plano-\(suffix)", page { trainer(isWide: $0) }, width, height, scheme)
                try await capture("feita-\(suffix)", page { StrengthDonePage(content: content(.recorded(record)), isWide: $0, onOpen: { _ in }) }, width, height, scheme)
                try await capture("feita-sem-series-\(suffix)", page { StrengthDonePage(content: content(.none), isWide: $0, onOpen: { _ in }) }, width, height, scheme)
            }
        }
    }

    @Test func variants() async throws {
        let record = try #require(F.record(F.garminSets.filter { $0.category != "PLANK" }))
        try await capture("corrigir-iphone-claro", page { StrengthDonePage(content: content(.recorded(record)), isWide: $0, onOpen: { _ in }, onCorrect: { _, _ in }) }, 440, 2_300, .light)
        try await capture("so-numeros-iphone-claro", page { StrengthDonePage(content: content(.none, workout: nil), isWide: $0, onOpen: { _ in }) }, 440, 600, .light)
        let large = page { StrengthDonePage(content: content(.recorded(record)), isWide: $0, onOpen: { _ in }) }.dynamicTypeSize(.accessibility2)
        try await capture("letra-grande-iphone-claro", large, 440, 2_300, .light)
    }

    private func content(_ state: StrengthSetsState, workout: StrengthWorkout? = F.workout) -> StrengthDoneContent {
        StrengthDoneBuilder.content(StrengthDoneInput(session: F.session, workout: workout, state: state, previousBest: F.previousBest))
    }

    private func page<Content: View>(@ViewBuilder _ content: @escaping (Bool) -> Content) -> some View {
        NavigationStack {
            StrengthPageScroll(content: content).navigationTitle("Seg 5").navigationBarTitleDisplayMode(.inline)
        }
    }

    private func trainer(isWide: Bool) -> some View {
        StrengthPlannedPage(
            content: StrengthPageBuilder.planned(trainer: F.generated, day: F.day.iso, week: "semana 3 de 8", isClaude: false), isWide: isWide, onOpen: { _ in },
            onSwap: { _ in }
        ) {
            ForEach(F.generated.adjustments, id: \.self) { TrainerStrengthBanner(adjustment: $0) {} }
        } actions: {
            Button(TrainerStrengthText.painAction) {}.buttonStyle(.ds(.secondary))
        }
    }

    private func capture(_ name: String, _ view: some View, _ width: CGFloat, _ height: CGFloat, _ scheme: ColorScheme) async throws {
        guard let output = Self.output else { return }
        let size = CGSize(width: width, height: height)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.overrideUserInterfaceStyle = scheme == .dark ? .dark : .light
        window.rootViewController = UIHostingController(rootView: view.frame(width: width, height: height, alignment: .top).background(BrandColors.background).environment(\.colorScheme, scheme))
        window.isHidden = false
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(700))
        let format = UIGraphicsImageRendererFormat()
        format.scale = width > 600 ? 1 : 2
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        window.isHidden = true
        try #require(image.pngData()).write(to: output.appending(path: "forca-\(name).png"))
    }
}
