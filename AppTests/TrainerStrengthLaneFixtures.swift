import Foundation
import Insights
import MFIT
@testable import loop

enum TrainerStrengthLaneFixtures {
    static let program = MFITProgram(id: 1, title: "Treino", start: nil, end: nil, workouts: [
        MFITWorkout(id: 7, title: "Treino B · inferiores", order: 1, blocks: StrengthPageFixtures.blocks, completions: []),
    ])

    static var mfitSessions: [TrainerStrengthSession] {
        TrainerMFITStrength.sessions(program: program, schedule: StrengthSchedule(defaults: UserDefaults(suiteName: "forca-\(UUID().uuidString)")!))
    }

    static let planSessions = [1, 2, 3, 7].map { weekday in
        TrainerStrengthSession(
            weekday: weekday, group: weekday == 2 ? .lower : .core, legLoad: weekday == 2 ? .heavy : .light,
            name: weekday == 2 ? "Força de pernas" : "Core e mobilidade", source: .trainer
        )
    }
}
