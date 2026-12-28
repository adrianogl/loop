import Foundation

public enum TrainerNameForm: Sendable, Equatable {
    case masculine
    case feminine
    case masculinePlural
    case femininePlural
}

public struct TrainerWorkoutName: Sendable, Equatable {
    public let short: String
    public let title: String
    public let dayTitle: String
    public let inline: String
    public let form: TrainerNameForm
    public let session: String
    public let label: String
    public let hasPaceTarget: Bool

    init(
        short: String, title: String? = nil, dayTitle: String? = nil, inline: String? = nil, form: TrainerNameForm = .masculine, session: String? = nil,
        label: String? = nil, hasPaceTarget: Bool = true
    ) {
        let inline = inline ?? short.lowercased()
        self.short = short
        self.title = title ?? short
        self.dayTitle = dayTitle ?? title ?? short
        self.inline = inline
        self.form = form
        self.session = session ?? (form == .masculine ? inline : TrainerWorkoutNameConstants.sessionPrefix + inline)
        self.label = label ?? inline
        self.hasPaceTarget = hasPaceTarget
    }
}
