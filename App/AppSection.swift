import Foundation

enum AppSection: String, CaseIterable, Identifiable, Hashable, Codable {
    case today
    case workouts
    case evolution
    case races
    case trainer
    case more

    var id: String { rawValue }

    var path: String {
        switch self {
        case .today: "hoje"
        case .evolution: "evolucao"
        case .workouts: "treinos"
        case .races: "provas"
        case .trainer: "treinador"
        case .more: "mais"
        }
    }

    static func debugOverride(defaults: UserDefaults = .standard) -> AppSection? {
        #if DEBUG
        return defaults.string(forKey: AppConstants.initialSectionDefaultsKey).flatMap(Self.init(path:))
        #else
        return nil
        #endif
    }

    init?(path: String) {
        guard let section = Self.allCases.first(where: { $0.path == path }) ?? AppConstants.legacySectionPaths[path] else { return nil }
        self = section
    }

    init?(url: URL) {
        guard url.scheme == AppConstants.urlScheme, let host = url.host(), let section = Self(path: host) else { return nil }
        self = section
    }

    static var sidebarSections: [AppSection] { allCases.filter { $0 != .trainer && $0 != .more } }

    static var sidebarDestinations: [AppSection] { sidebarSections + [.more] }

    var title: String {
        switch self {
        case .today: "Hoje"
        case .evolution: "Evolução"
        case .workouts: "Plano"
        case .races: "Provas"
        case .trainer: "Treinador"
        case .more: "Você"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "gauge.with.needle"
        case .evolution: "chart.line.uptrend.xyaxis"
        case .workouts: "calendar"
        case .races: "medal"
        case .trainer: "figure.run.square.stack"
        case .more: "person.crop.circle"
        }
    }
}
