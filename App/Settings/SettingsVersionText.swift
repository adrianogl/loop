import CoreGraphics
import Foundation
import LoopCore

enum SettingsVersionText {
    static let installedTitle = "Versão instalada"
    static let upToDate = "em dia"
    static let installHint = "Instale pelo Mac: deixe o aparelho perto dele e no mesmo Wi-Fi."
    static let versionSize: CGFloat = 40
    static let dayFormat = "%02d/%02d"

    static func installedValue(version: String, build: String) -> String {
        build.isEmpty ? version : "\(version) (\(build))"
    }

    static func build(_ build: String) -> String { "build \(build)" }
    static func released(_ version: String) -> String { "\(version) saiu" }

    static func entryTitle(_ entry: AppVersionEntry) -> String {
        guard let day = day(entry) else { return entry.version }
        return entry.version + MoreText.separator + day
    }

    static func day(_ entry: AppVersionEntry) -> String? {
        guard let iso = entry.day, let day = Day(iso: iso) else { return nil }
        return String(format: dayFormat, day.day, day.month)
    }
}
