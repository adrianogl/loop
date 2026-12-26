import Testing
import WorkoutAnalysis
@testable import Insights

@Suite struct DetailedPurposeTests {
    @Test(arguments: [
        (RunKind.easy, "Rodagem 10 km", nil, "Somar km"), (.long, "Longão 16 km", nil, "Aumentar a sua resistência"), (.tempo, "Limiar 3x2km", 2_000, "Subir o seu limiar"),
        (.tempo, "Ritmo de prova", 1_000, "Acostumar o corpo ao ritmo"), (.intervals, "Ritmo de prova 8x1km", 1_000, "Acostumar o corpo ao ritmo"), (.intervals, "Pace-alvo 3x2km", 2_000, "Aguentar cada vez mais tempo"),
        (.intervals, "VO2 12x400", 400, "Aumentar o VO2 máx"), (.intervals, "Tiros 10x300", 300, "Correr mais rápido gastando menos"),
        (.intervals, "Tiros em subida", 200, "Ganhar força"),
    ] as [(RunKind, String, Double?, String)])
    func purposeFollowsTheWorkout(kind: RunKind, name: String, meters: Double?, start: String) {
        #expect(DetailedPurpose.text(kind: kind, name: name, repeatMeters: meters)?.hasPrefix(start) == true)
    }

    @Test func unknownPurposeStaysOut() {
        #expect(DetailedPurpose.text(kind: .race, name: "Prova 10 km") == nil)
        #expect(DetailedPurpose.text(kind: .tempo, name: "Ritmo 6 km") == nil)
        #expect(DetailedPurpose.text(kind: .intervals, name: "Ritmo de maratona 3x4km") == nil)
    }
}
