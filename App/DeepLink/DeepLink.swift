import Foundation

enum DeepLink: Equatable {
    case section(AppSection)
    case readiness
    case workout(Int64)
    case trainer(TrainerRoute)
    case more(MoreItem)

    init?(url: URL) {
        guard let section = AppSection(url: url) else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch (section, parts.first) {
        case (.today, DeepLinkConstants.readinessPath): self = .readiness
        case (.workouts, let id?): self = Int64(id).map { .workout($0) } ?? .section(section)
        case (.trainer, DeepLinkConstants.strengthPath): self = .trainer(.strength)
        case (.trainer, DeepLinkConstants.changesPath): self = .trainer(.changes)
        case (.trainer, DeepLinkConstants.sendPath): self = .more(.watch)
        case (.trainer, DeepLinkConstants.dayPath) where parts.count > 1: self = .trainer(.day(parts[1]))
        case (.more, DeepLinkConstants.watchPath): self = .more(.watch)
        case (.more, DeepLinkConstants.aboutPath): self = .more(.about)
        case (.more, DeepLinkConstants.runPath): self = .section(.trainer)
        case (.more, DeepLinkConstants.strengthPath): self = .trainer(.strengthPlan)
        case (.more, DeepLinkConstants.coursesPath): self = .trainer(.courses)
        case (.more, DeepLinkConstants.historyPath): self = .trainer(.history)
        default: self = .section(section)
        }
    }

    var section: AppSection {
        switch self {
        case .section(.trainer): .workouts
        case .section(let section): section
        case .readiness: .today
        case .workout: .workouts
        case .trainer: .workouts
        case .more: .more
        }
    }

    var trainerPath: [TrainerRoute]? {
        switch self {
        case .trainer(let route): [route]
        case .section(.trainer): []
        case .workout(let id): [.workout(id)]
        case .section, .readiness, .more: nil
        }
    }

    var moreItem: MoreItem? {
        if case .more(let item) = self { return item }
        return nil
    }

    static func workoutURL(_ activityId: Int64) -> String {
        DeepLinkConstants.workoutsPrefix + String(activityId)
    }

    static func trainerDayURL(_ iso: String) -> String {
        DeepLinkConstants.trainerDayPrefix + iso
    }
}
