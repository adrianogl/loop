import Testing
@testable import loop

@Suite struct AppVersionSummaryTests {
    private let release = AppRelease(
        versao: "1.31.1", build: 44, versao_app: "1.31.0", notas: ["Recorde"],
        historico: [
            AppReleaseNotes(versao: "1.31.0", notas: ["Recorde", "Meta"]),
            AppReleaseNotes(versao: "1.30.0", notas: ["Cantos"]),
        ]
    )

    @Test func upToDateShowsNotesOfInstalledVersion() {
        let summary = AppVersion.summary(release: release, installed: "1.31.0")
        #expect(summary.installed == "1.31.0")
        #expect(summary.latest == "1.31.0")
        #expect(!summary.hasUpdate)
        #expect(summary.entries.first?.version == "1.31.0")
        #expect(summary.entries.first?.highlights.map(\.title) == ["Recorde", "Meta"])
    }

    @Test func newerVersionShowsItsNotes() {
        let summary = AppVersion.summary(release: release, installed: "1.30.0")
        #expect(summary.latest == "1.31.0")
        #expect(summary.hasUpdate)
        #expect(summary.entries.first?.version == "1.31.0")
        #expect(summary.entries.first?.highlights.map(\.title) == ["Recorde", "Meta"])
    }

    @Test func installedWithoutNotesFallsBackToPreviousWithNotes() {
        let summary = AppVersion.summary(release: release, installed: "1.30.2")
        #expect(summary.entries.first?.version == "1.31.0")
        let older = AppVersion.summary(release: AppRelease(versao: "1.30.0", build: 42, versao_app: "1.30.0", notas: ["Cantos"]), installed: "1.30.1")
        #expect(older.entries.first?.version == "1.30.0")
        #expect(older.entries.first?.highlights.map(\.title) == ["Cantos"])
        #expect(!older.hasUpdate)
    }

    @Test func listsRecentVersionsNewestFirst() {
        let summary = AppVersion.summary(release: release, installed: "1.31.0")
        #expect(summary.entries.map(\.version) == ["1.31.0", "1.30.0"])
    }

    @Test func highlightsWinOverNotesAndKeepDetailAndPlace() {
        let highlight = AppHighlight(title: "Treinos mostra uma semana por vez", detail: "A aba abre só a semana em andamento.", place: "treinos")
        let entry = AppReleaseNotes(versao: "1.86.0", notas: ["Mostra só a semana em foco"], novidades: [highlight], data: "2026-12-07")
        let summary = AppVersion.summary(release: AppRelease(versao: "1.86.0", build: 135, versao_app: "1.86.0", notas: [], historico: [entry]), installed: "1.86.0")
        #expect(summary.entries.first?.highlights == [highlight])
        #expect(summary.entries.first?.day == "2026-12-07")
        #expect(highlight.section == .workouts)
        #expect(highlight.url?.absoluteString == "loop://treinos")
    }

    @Test func highlightWithoutPlaceHasNoLink() {
        #expect(AppHighlight(title: "Corrige").url == nil)
        #expect(AppHighlight(title: "Corrige", place: "").url == nil)
    }

    @Test func withoutReleaseShowsOnlyInstalled() {
        let summary = AppVersion.summary(release: nil, installed: "1.31.0")
        #expect(summary.latest == nil)
        #expect(summary.entries.isEmpty)
        #expect(!summary.hasUpdate)
    }
}
