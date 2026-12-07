import Foundation
import TrainingCore

enum SettingsVersionText {
    static let title = "Versão"
    static let installed = "Instalada"
    static let latest = "Última"
    static let updateFormat = "%@ · instale pelo Mac"

    static func installedValue(version: String, build: String) -> String {
        build.isEmpty ? version : "\(version) (\(build))"
    }

    static func latestValue(_ summary: AppVersionSummary) -> String? {
        guard let latest = summary.latest else { return nil }
        return summary.hasUpdate ? String(format: updateFormat, latest) : latest
    }

    static func entryTitle(_ entry: AppVersionEntry) -> String {
        guard let iso = entry.day, let day = Day(iso: iso) else { return entry.version }
        return "\(entry.version) · \(day.day)/\(day.month)"
    }
}
