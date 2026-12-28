import LoopCore

public enum MuscleGroup: String, CaseIterable, Sendable, Codable {
    case chest, shoulders, biceps, triceps, forearms, abs, obliques, traps, lats, lowerBack, glutes, quads, hamstrings, adductors, calves
}

public enum StrengthScale: Sendable {
    case session
    case week
}
