import Foundation

enum AppVersion {
    static func parts(_ version: String) -> [Int] {
        version.split(separator: ".").map { Int($0) ?? 0 }
    }

    static func isNewer(_ candidate: String, than installed: String) -> Bool {
        let lhs = parts(candidate)
        let rhs = parts(installed)
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        for index in 0..<max(lhs.count, rhs.count) {
            let left = index < lhs.count ? lhs[index] : 0
            let right = index < rhs.count ? rhs[index] : 0
            if left != right { return left > right }
        }
        return false
    }

    static func update(for release: AppRelease, installed: String, bundleId: String? = Bundle.main.bundleIdentifier) -> AppUpdate? {
        guard release.loopURL(bundleId: bundleId) == nil, isNewer(release.versao_app, than: installed) else { return nil }
        let highlights = highlights(in: release, after: installed, upTo: release.versao_app)
        return AppUpdate(latest: release.versao, installed: installed, highlights: Array(highlights.prefix(AppUpdateConstants.maxNotes)))
    }

    static func highlights(in release: AppRelease, after previous: String, upTo version: String) -> [AppHighlight] {
        let highlights = entries(release)
            .filter { !isNewer($0.versao, than: version) && (previous.isEmpty || isNewer($0.versao, than: previous)) }
            .sorted { isNewer($0.versao, than: $1.versao) }
            .flatMap(\.highlights)
        return highlights.reduce(into: []) { unique, highlight in
            if !unique.contains(where: { $0.title == highlight.title }) { unique.append(highlight) }
        }
    }

    static func summary(release: AppRelease?, installed: String, hidesUpdate: Bool = false) -> AppVersionSummary {
        guard let release else {
            return AppVersionSummary(installed: installed, latest: nil, hasUpdate: false, entries: [])
        }
        let hasUpdate = !hidesUpdate && isNewer(release.versao_app, than: installed)
        let ceiling = hasUpdate ? release.versao_app : installed
        let entries = entries(release)
            .filter { !isNewer($0.versao, than: ceiling) && !$0.highlights.isEmpty }
            .sorted { isNewer($0.versao, than: $1.versao) }
            .prefix(AppUpdateConstants.maxSummaryVersions)
            .map { AppVersionEntry(version: $0.versao, day: $0.data, highlights: $0.highlights) }
        return AppVersionSummary(installed: installed, latest: release.versao_app, hasUpdate: hasUpdate, entries: Array(entries))
    }

    private static func entries(_ release: AppRelease) -> [AppReleaseNotes] {
        release.historico ?? [AppReleaseNotes(versao: release.versao_app, notas: release.notas, novidades: release.novidades)]
    }

    static func bundledRelease(_ bundle: Bundle = .main) -> AppRelease? {
        bundle.url(forResource: AppUpdateConstants.bundledResource, withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(AppRelease.self, from: $0) }
    }
}
