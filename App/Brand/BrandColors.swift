import SwiftUI

enum BrandColors {
    static let background = Color(light: 0xF3F4F0, dark: 0x0D1014)
    static let sidebar = Color(light: 0xEAEBE6, dark: 0x151A20)
    static let card = Color(light: 0xFFFFFF, dark: 0x181E26)
    static let accent = Color(pista: ThemedHex(light: 0x4E6A00, dark: 0xC8F05A), lilac: ThemedHex(light: 0x6237C2, dark: 0xC9A8FF))
    static let accentFill = Color(pista: ThemedHex(light: 0x9CC421, dark: 0xC8F05A), lilac: ThemedHex(light: 0xA88AF2, dark: 0xC9A8FF))
    static let onAccent = Color(pista: ThemedHex(light: 0x0D1014, dark: 0x0D1014), lilac: ThemedHex(light: 0x130D1F, dark: 0x130D1F))
    static let ready = Color(light: 0x4E6A00, dark: 0xC8F05A)
    static let readyFill = Color(light: 0x9CC421, dark: 0xC8F05A)
    static let text = Color(light: 0x14181C, dark: 0xE8ECEF)
    static let dim = Color(light: 0x5C636C, dark: 0x8A949F)
    static let neutralText = Color(light: 0x3F454C, dark: 0xC3CAD2)
    static let iconTile = Color(light: 0xDCDFD7, dark: 0x222A34)
    static let line = Color(light: 0x14181C, dark: 0xFFFFFF, lightOpacity: 0.09, darkOpacity: 0.10)
    static let cardBorder = line
    static let iconBase = Color(hex: 0x0B0E12)
    static let iconAccent = Color(pista: ThemedHex(light: 0xC8F05A, dark: 0xC8F05A), lilac: ThemedHex(light: 0xC9A8FF, dark: 0xC9A8FF))
    static let iconRunner = Color(hex: 0xEDEFF2)
    static let loaderFill = Color(pista: ThemedHex(light: 0x1A2410, dark: 0x1A2410), lilac: ThemedHex(light: 0x1D1430, dark: 0x1D1430))
    static let loaderEdge = Color(pista: ThemedHex(light: 0x3C5214, dark: 0x3C5214), lilac: ThemedHex(light: 0x4A3478, dark: 0x4A3478))
    static let shareTop = Color(hex: 0x10141A)
    static let checkerLight = Color(hex: 0x2A2D33)
    static let checkerDark = Color(hex: 0x1D2025)
    static let stickerLabel = Color.white.opacity(0.78)
    static let stickerShadow = Color.black.opacity(0.55)
    static let race = Color(light: 0xD45A1E, dark: 0xFF8A4C)
    static let danger = Color(light: 0xC52039, dark: 0xF05C72)
    static let accentGlow = Color(pista: ThemedHex(light: 0x9CC421, dark: 0xC8F05A, lightOpacity: 0.14, darkOpacity: 0.10), lilac: ThemedHex(light: 0xA88AF2, dark: 0xC9A8FF, lightOpacity: 0.16, darkOpacity: 0.12))
    static let chipSelectedFill = Color(pista: ThemedHex(light: 0x9CC421, dark: 0xC8F05A, darkOpacity: 0.10), lilac: ThemedHex(light: 0xA88AF2, dark: 0xC9A8FF, darkOpacity: 0.12))
    static let chipSelectedText = Color(pista: ThemedHex(light: 0x0D1014, dark: 0xC8F05A), lilac: ThemedHex(light: 0x130D1F, dark: 0xC9A8FF))
    static let heatmapEmptyBorder = Color(light: 0x14181C, dark: 0xFFFFFF, lightOpacity: 0.16, darkOpacity: 0)
    static let spinnerTrack = Color(light: 0x14181C, dark: 0xE8ECEF, lightOpacity: 0.22, darkOpacity: 0.12)
    static let attention = Color(light: 0xB87A00, dark: 0xFFC24C)
    static let avatar = Color(light: 0xDCDFE3, dark: 0x2A3038)
    static let record = Color(light: 0x8A7300, dark: 0xFFDF3C)
    static let recordFill = Color(light: 0xF9D006, dark: 0xFFDF3C)
    static let recordGlow = Color(light: 0xF9D006, dark: 0xFFDF3C, lightOpacity: 0.14, darkOpacity: 0.12)
    static let fitness = Color(light: 0x2069C5, dark: 0x5C9DF0)
    static let garmin = Color(light: 0x007CC3, dark: 0x3FA9F5)
    static let form = Color(light: 0xA27F00, dark: 0xE8C547)
    static let attentionText = Color(light: 0x976400, dark: 0xFFC24C)
    static let raceText = Color(light: 0xB94F1A, dark: 0xFF8A4C)
    static let formText = Color(light: 0x886B00, dark: 0xE8C547)
    static let rest = danger
    static let strength = Color(pista: ThemedHex(light: 0x6820C5, dark: 0xB586F4), lilac: ThemedHex(light: 0x0E8C7E, dark: 0x5FD3C4))
    static let strengthGlow = Color(pista: ThemedHex(light: 0x6820C5, dark: 0xB586F4, lightOpacity: 0.15, darkOpacity: 0.15), lilac: ThemedHex(light: 0x0E8C7E, dark: 0x5FD3C4, lightOpacity: 0.15, darkOpacity: 0.15))
    static let marker = Color(light: 0x14181C, dark: 0xFFFFFF, lightOpacity: 0.35, darkOpacity: 0.35)
    static let neutralBar = Color(light: 0x14181C, dark: 0xFFFFFF, lightOpacity: 0.30, darkOpacity: 0.35)
    static let track = Color(light: 0x14181C, dark: 0xFFFFFF, lightOpacity: 0.07, darkOpacity: 0.06)
    static let band = Color(light: 0x14181C, dark: 0xFFFFFF, lightOpacity: 0.40, darkOpacity: 0.45)
    static let intensityLight = Color(light: 0xC3C8CE, dark: 0x4A525C)
    static let intensityModerate = Color(light: 0x8A929B, dark: 0x9AA3AD)
    static let intensityHard = Color(light: 0x2B3036, dark: 0xE8ECEF)
    static let intensityStripe = Color(light: 0x8A929B, dark: 0x5D646C)
    static let zoneShades = [
        Color(light: 0x858D96, dark: 0x353C44),
        Color(light: 0x666E77, dark: 0x4A525C),
        Color(light: 0x4A525B, dark: 0x9AA3AD),
        Color(light: 0x2B3036, dark: 0xE8ECEF),
        Color(light: 0x2B3036, dark: 0xE8ECEF),
    ]
    static let zones = [
        Color(light: 0x2069C5, dark: 0x5C9DF0),
        Color(light: 0x20C538, dark: 0x5CF071),
        Color(light: 0x9CC421, dark: 0xC8F05A),
        Color(light: 0xE0A21A, dark: 0xFFC24C),
        Color(light: 0xC52039, dark: 0xF05C72),
    ]
    static func zoneShade(_ number: Int?) -> Color {
        guard let number, zoneShades.indices.contains(number - 1) else { return neutralBar }
        return zoneShades[number - 1]
    }

    static func zoneStriped(_ number: Int?) -> Bool {
        (number ?? 0) >= zoneShades.count
    }

    static func zone(_ number: Int?) -> Color {
        guard let number, zones.indices.contains(number - 1) else { return neutralBar }
        return zones[number - 1]
    }
}
