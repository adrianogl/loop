import FITReader
import Foundation
import Insights
import LoopCore
import Storage
@testable import loop

@MainActor
enum DetailedMatrixFixtures {
    private typealias F = DetailedNarrativeFixtures
    private typealias X = DetailedSectionsFixtures
    private typealias S = SyntheticRun

    static func series(
        _ paces: [Double], meters: [Double] = [400], target: StepTarget = .speed(low: 1_000 / 236, high: 1_000 / 230), heartRates: [Double] = [160], rest: Double = 60, laps: Int = 1, last: Double? = nil
    ) -> SyntheticRun {
        func size(_ index: Int) -> Double { meters[index % meters.count] }
        let isEqual = Set(meters).count == 1 && paces.count > 1
        let steps = [S.step(0, .warmup, meters: 2_000)] + (isEqual
            ? [S.step(1, .active, meters: meters[0], target: target), S.rest(2, seconds: rest), S.repeats(3, from: 1, count: paces.count)]
            : paces.indices.flatMap { [S.step($0 * 2 + 1, .active, meters: size($0), target: target), S.rest($0 * 2 + 2, seconds: rest)] })
        let reps = paces.enumerated().flatMap { index, pace -> [S.Segment] in
            let distance = index == paces.count - 1 ? last ?? size(index) : size(index)
            let rate = heartRates[index % heartRates.count]
            let step = isEqual ? 1 : index * 2 + 1
            let work = (0 ..< laps).map { _ in
                S.Segment(step: step, intensity: .active, meters: distance / Double(laps), seconds: pace * distance / Double(laps) / 1_000, heartRateFrom: rate, heartRateTo: rate)
            }
            return work + [S.Segment(step: step + 1, intensity: .rest, meters: 10, seconds: rest, heartRateFrom: rate, heartRateTo: max(rate - 30, 0))]
        }
        return SyntheticRun(steps: steps, segments: [S.Segment(step: 0, intensity: .warmup, meters: 2_000, seconds: 640, heartRateFrom: 130, heartRateTo: 138)] + reps)
    }

    static func block(_ laps: [Double], target: StepTarget = .speed(low: 1_000 / 252, high: 1_000 / 244), heartRates: [Double] = [165], planned: Double? = nil) -> SyntheticRun {
        SyntheticRun(
            steps: [S.step(0, .warmup, meters: 2_000), S.step(1, .active, meters: planned ?? Double(laps.count) * 1_000, target: target), S.step(2, .cooldown, meters: 1_000)],
            segments: [S.Segment(step: 0, intensity: .warmup, meters: 2_000, seconds: 640, heartRateFrom: 130, heartRateTo: 138)]
                + laps.enumerated().map { index, pace in
                    S.Segment(step: 1, intensity: .active, meters: 1_000, seconds: pace, heartRateFrom: heartRates[index % heartRates.count], heartRateTo: heartRates[index % heartRates.count])
                }
                + [S.Segment(step: 2, intensity: .cooldown, meters: 1_000, seconds: 330, heartRateFrom: 140, heartRateTo: 135)]
        )
    }

    static func run(_ paces: [Double], heartRates: [Double]? = nil, planned: Double? = nil) -> SyntheticRun {
        let run = F.continuous(paces, heartRates: heartRates ?? paces.indices.map { 140 + Double($0) / 3 })
        return planned.map { SyntheticRun(steps: [S.step(0, .active, meters: $0 * 1_000)], segments: run.segments) } ?? run
    }

    static func record(_ run: SyntheticRun, _ name: String, daysAgo: Int = 0, effect: Double? = 3.2, zones: [Double] = [600, 900, 600, 700, 140], type: String = "running") -> ActivityRecord {
        let record = X.measured(F.record(run, name: name, id: F.garminId + Int64(daysAgo), daysAgo: daysAgo), effect: effect, zones: zones)
        record.typeKey = type
        return record
    }

    static func withoutHeartRate(_ record: ActivityRecord) -> ActivityRecord {
        change(record) { $0.heartRate = nil }
        if let data = record.structureData, let structure = try? JSONDecoder().decode(WorkoutStructure.self, from: data) {
            let laps = structure.laps.map { lap in
                LapSummary(stepIndex: lap.stepIndex, intensity: lap.intensity, startOffset: lap.startOffset, timerSeconds: lap.timerSeconds, distance: lap.distance, avgSpeed: lap.avgSpeed, avgHeartRate: nil, maxHeartRate: nil)
            }
            record.structureData = try? JSONEncoder().encode(WorkoutStructure(prescription: structure.prescription, laps: laps))
        }
        record.zoneSeconds = []
        record.aerobicTrainingEffect = nil
        return record
    }

    static func hilly(_ record: ActivityRecord, metersPerKilometer: [Double]) -> ActivityRecord {
        change(record) { sample in
            let done = (sample.distance ?? 0) / 1_000
            let whole = min(Int(done), metersPerKilometer.count - 1)
            sample.altitude = 800 + metersPerKilometer.prefix(whole).reduce(0, +) + metersPerKilometer[whole] * min(done - Double(whole), 1)
        }
        return record
    }

    private static func change(_ record: ActivityRecord, _ edit: (inout FITSample) -> Void) {
        guard let data = record.samplesData, var samples = try? JSONDecoder().decode([FITSample].self, from: data) else { return }
        for index in samples.indices { edit(&samples[index]) }
        record.samplesData = try? JSONEncoder().encode(samples)
    }

    private static let heartRateTarget = StepTarget.heartRateBpm(low: 160, high: 170)
    private static func flat(_ pace: Double, _ count: Int) -> [Double] { Array(repeating: pace, count: count) }

    static var all: [DetailedMatrixCase] { vo2 + threshold + easy + long + race + history }

    private static var vo2: [DetailedMatrixCase] {
        let rising = (0 ..< 8).map { 156 + Double($0) }
        return [
            DetailedMatrixCase(name: "VO2, todos no alvo", records: [record(series([233, 232, 233, 234, 233, 232, 233, 232], heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, todos fora e regulares", records: [record(series(flat(250, 8), heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, todos mais rápidos que o alvo", records: [record(series(flat(215, 8), heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, queda", records: [record(series([230, 232, 234, 237, 240, 243, 246, 249], heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, queda de 4 s e FC subindo", records: [record(series([231, 232, 232, 233, 234, 234, 235, 236], heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, recuperação", records: [record(series([230, 233, 238, 242, 241, 236, 232, 230], heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, recuperação e FC caindo", records: [record(series([230, 233, 238, 242, 241, 236, 232, 230], heartRates: rising.reversed()), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, ganhou ritmo e FC subindo", records: [record(series([236, 235, 234, 234, 233, 232, 231, 230], heartRates: rising), "VO2 8x400")]),
            DetailedMatrixCase(name: "VO2, último interrompido", records: [record(series([232, 233, 233, 234, 233, 232], heartRates: rising, last: 150), "VO2 6x400")]),
            DetailedMatrixCase(name: "VO2, pirâmide", records: [record(series([224, 230, 236, 231, 225], meters: [200, 400, 800, 400, 200], target: .speed(low: 1_000 / 240, high: 1_000 / 220), heartRates: rising), "VO2, tiros em pirâmide")]),
            DetailedMatrixCase(name: "VO2, alvo de FC", records: [record(series(flat(233, 5), meters: [1_000], target: heartRateTarget, heartRates: [163, 164, 165, 166, 167], rest: 120), "VO2 5x1km")]),
            DetailedMatrixCase(name: "VO2, sem alvo", records: [record(series([233, 234, 233, 232, 233], meters: [1_000], target: .open, heartRates: [163, 164, 165, 166, 167], rest: 120), "VO2 5x1km")]),
            DetailedMatrixCase(name: "VO2, sem FC", records: [withoutHeartRate(record(series(flat(233, 8)), "VO2 8x400"))]),
            DetailedMatrixCase(name: "VO2, sem meta", records: [record(series(flat(233, 8), heartRates: rising), "VO2 8x400")], goals: []),
            DetailedMatrixCase(name: "VO2, esteira", records: [record(series(flat(233, 8), heartRates: rising), "VO2 8x400", type: "treadmill_running")]),
            DetailedMatrixCase(name: "VO2, dois tiros", records: [record(series([233, 235], meters: [1_000], heartRates: [165, 167], rest: 120), "VO2 2x1km")]),
        ]
    }

    private static var threshold: [DetailedMatrixCase] {
        let target = StepTarget.speed(low: 1_000 / 252, high: 1_000 / 244)
        func reps(_ paces: [Double], _ rates: [Double] = [162, 165, 168, 170], target: StepTarget = target, meters: [Double] = [2_000], last: Double? = nil) -> SyntheticRun {
            series(paces, meters: meters, target: target, heartRates: rates, rest: 120, last: last)
        }
        return [
            DetailedMatrixCase(name: "Limiar, todos no alvo", records: [record(reps([248, 247, 248, 248]), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, todos fora e regulares", records: [record(reps(flat(262, 4)), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, queda", records: [record(reps([245, 249, 254, 259]), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, recuperação", records: [record(reps([245, 252, 255, 246]), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, ganhou ritmo", records: [record(reps([252, 250, 248, 245]), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, último interrompido", records: [record(reps([248, 248, 247, 248], last: 700), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, dois blocos", records: [record(reps([248, 249], [162, 166], meters: [3_000]), "Limiar 2x3km")]),
            DetailedMatrixCase(name: "Limiar, escada 3 + 2 + 1 km", records: [record(reps([248, 247, 245], [162, 165, 168], meters: [3_000, 2_000, 1_000]), "Limiar 3+2+1 km")]),
            DetailedMatrixCase(name: "Limiar, alvo de FC", records: [record(reps(flat(250, 4), [163, 165, 167, 169], target: heartRateTarget), "Limiar 4x2km")]),
            DetailedMatrixCase(name: "Limiar, sem FC", records: [withoutHeartRate(record(reps(flat(248, 4)), "Limiar 4x2km"))]),
            DetailedMatrixCase(name: "Bloco único, no alvo", records: [record(block([248, 247, 248, 249, 248, 248]), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, média no alvo com queda", records: [record(block([238, 241, 246, 250, 255, 260], heartRates: [158, 161, 164, 167, 170, 172]), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, fora e regular", records: [record(block(flat(262, 6)), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, ganhou ritmo", records: [record(block([252, 251, 249, 248, 246, 244]), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, interrompido", records: [record(block(flat(248, 3), planned: 6_000), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, alvo de FC", records: [record(block([240, 244, 249, 255, 260, 263], target: heartRateTarget), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, sem alvo", records: [record(block(flat(248, 6), target: .open), "Tempo 6 km")]),
            DetailedMatrixCase(name: "Bloco único, sem FC", records: [withoutHeartRate(record(block(flat(248, 6)), "Tempo 6 km"))]),
        ]
    }

    private static var easy: [DetailedMatrixCase] {
        let short = record(run(flat(330, 5)), "Rodagem 5 km", effect: 1.4, zones: [600, 1_050, 0, 0, 0])
        return [
            DetailedMatrixCase(name: "Rodagem curta, constante", records: [short]),
            DetailedMatrixCase(name: "Rodagem, constante e FC subindo", records: [record(run(flat(330, 8), heartRates: (0 ..< 8).map { 130 + Double($0) * 3 }), "Rodagem 8 km", effect: 2.2, zones: [600, 2_000, 40, 0, 0])]),
            DetailedMatrixCase(name: "Rodagem, queda", records: [record(run([320, 320, 321, 320, 336, 338, 340, 342]), "Rodagem 8 km", effect: 2.2)]),
            DetailedMatrixCase(name: "Rodagem, terminou mais rápido", records: [record(run([340, 338, 336, 334, 328, 326, 324, 322]), "Rodagem 8 km", effect: 2.2)]),
            DetailedMatrixCase(name: "Rodagem, interrompida e constante", records: [record(run(flat(330, 5), planned: 10), "Rodagem 10 km", effect: 1.8)], plannedMeters: 10_000),
            DetailedMatrixCase(name: "Rodagem, descida na volta", records: [hilly(record(run([335, 335, 335, 335, 325, 325, 325, 325]), "Rodagem 8 km"), metersPerKilometer: flat(6, 4) + flat(-6, 4))]),
            DetailedMatrixCase(name: "Rodagem, descida forte na volta", records: [hilly(record(run([335, 335, 335, 335, 325, 325, 325, 325]), "Rodagem 8 km"), metersPerKilometer: flat(15, 4) + flat(-15, 4))]),
            DetailedMatrixCase(name: "Rodagem, subida na volta", records: [hilly(record(run([325, 325, 325, 325, 335, 335, 335, 335]), "Rodagem 8 km"), metersPerKilometer: [-15, -15, -15, -15, 15, 15, 15, 15])]),
            DetailedMatrixCase(name: "Rodagem, ritmo variado", records: [record(run([330, 345, 320, 340, 325, 344, 322, 340]), "Rodagem 8 km")]),
            DetailedMatrixCase(name: "Rodagem, sem FC", records: [withoutHeartRate(record(run(flat(330, 8)), "Rodagem 8 km"))]),
            DetailedMatrixCase(name: "Rodagem, sem meta", records: [record(run(flat(330, 8)), "Rodagem 8 km")], goals: []),
            DetailedMatrixCase(name: "Rodagem, esteira", records: [record(run(flat(330, 8)), "Rodagem 8 km", type: "treadmill_running")]),
            DetailedMatrixCase(name: "Rodagem, 3 km", records: [record(run(flat(330, 3)), "Rodagem 3 km", effect: 0.8, zones: [600, 390, 0, 0, 0])]),
        ]
    }

    private static var long: [DetailedMatrixCase] {
        [
            DetailedMatrixCase(name: "Longão, constante", records: [record(run(flat(296, 16)), "Longão 16 km", effect: 3.8)]),
            DetailedMatrixCase(name: "Longão, queda", records: [record(run(flat(290, 10) + [302, 306, 310, 314, 316, 318]), "Longão 16 km", effect: 4.1)]),
            DetailedMatrixCase(name: "Longão, progressivo", records: [record(run((0 ..< 16).map { 304 - Double($0) }), "Longão 16 km", effect: 3.8)]),
            DetailedMatrixCase(name: "Longão, interrompido e constante", records: [record(run(flat(296, 10), planned: 18), "Longão 18 km")], plannedMeters: 18_000),
            DetailedMatrixCase(name: "Longão, descida na volta", records: [hilly(record(run(flat(302, 8) + flat(292, 8)), "Longão 16 km"), metersPerKilometer: flat(6, 8) + flat(-6, 8))]),
            DetailedMatrixCase(name: "Longão, descida forte na volta", records: [hilly(record(run(flat(302, 8) + flat(292, 8)), "Longão 16 km"), metersPerKilometer: flat(15, 8) + flat(-15, 8))]),
            DetailedMatrixCase(name: "Longão, subida na volta", records: [hilly(record(run(flat(292, 8) + flat(302, 8)), "Longão 16 km"), metersPerKilometer: flat(-15, 8) + flat(15, 8))]),
            DetailedMatrixCase(name: "Longão, sem FC", records: [withoutHeartRate(record(run(flat(296, 14)), "Longão 14 km"))]),
            DetailedMatrixCase(name: "Longão, esteira", records: [record(run(flat(296, 14)), "Longão 14 km", type: "treadmill_running")]),
        ]
    }

    private static var race: [DetailedMatrixCase] {
        [
            DetailedMatrixCase(name: "Prova, constante", records: [record(run(flat(239, 10), heartRates: [172]  + flat(174, 9)), "Prova 10 km", effect: 4.3)]),
            DetailedMatrixCase(name: "Prova, com bloco", records: [record(block(flat(248, 6)), "Prova 6 km")]),
            DetailedMatrixCase(name: "Prova, queda", records: [record(run([235, 236, 236, 237, 238, 247, 249, 250, 251, 252], heartRates: (0 ..< 10).map { 168 + Double($0) }), "Prova 10 km", effect: 5.0)]),
            DetailedMatrixCase(name: "Prova, terminou mais rápido", records: [record(run([246, 245, 245, 244, 243, 240, 238, 237, 236, 232], heartRates: (0 ..< 10).map { 168 + Double($0) }), "Prova 10 km")]),
            DetailedMatrixCase(name: "Prova, sem meta e sem FC", records: [withoutHeartRate(record(run(flat(239, 10)), "Prova 10 km"))], goals: []),
        ]
    }

    private static var history: [DetailedMatrixCase] {
        let target = StepTarget.speed(low: 1_000 / 252, high: 1_000 / 244)
        func reps(_ count: Int, pace: Double, rate: Double) -> SyntheticRun { series(flat(pace, count), meters: [2_000], target: target, heartRates: [rate], rest: 120) }
        func longs(_ paces: [[Double]]) -> [ActivityRecord] { paces.enumerated().map { record(run($1, heartRates: flat(146, $1.count)), "Longão", daysAgo: ($0 + 1) * 7) } }
        let falling = flat(290, 7) + flat(306, 9)
        return [
            DetailedMatrixCase(name: "Histórico, igual em tudo", records: [record(reps(4, pace: 248, rate: 165), "Limiar 4x2km"), record(reps(4, pace: 248, rate: 165), "Limiar 4x2km", daysAgo: 7)]),
            DetailedMatrixCase(name: "Histórico, o dobro de volume no mesmo ritmo", records: [record(reps(6, pace: 248, rate: 165), "Limiar 6x2km"), record(reps(3, pace: 249, rate: 166), "Limiar 3x2km", daysAgo: 7)]),
            DetailedMatrixCase(name: "Histórico, menos volume no mesmo ritmo", records: [record(reps(3, pace: 248, rate: 165), "Limiar 3x2km"), record(reps(6, pace: 249, rate: 166), "Limiar 6x2km", daysAgo: 7)]),
            DetailedMatrixCase(name: "Histórico, 14 e 8 km de rodagem parecidos", records: [record(run(flat(330, 14), heartRates: flat(140, 14)), "Rodagem 14 km"), record(run(flat(331, 8), heartRates: flat(141, 8)), "Rodagem 8 km", daysAgo: 4), record(run(flat(331, 8), heartRates: flat(141, 8)), "Rodagem 8 km", daysAgo: 9)]),
            DetailedMatrixCase(name: "Histórico, longões sem queda", records: [record(run(flat(294, 16)), "Longão 16 km")] + longs([flat(296, 14), flat(300, 15), flat(292, 13)])),
            DetailedMatrixCase(name: "Histórico, longão caiu e o outro não", records: [record(run(falling), "Longão 16 km")] + longs([flat(300, 14)])),
            DetailedMatrixCase(name: "Histórico, longão caiu aos poucos e o outro não", records: [record(run((0 ..< 16).map { 290 + Double($0) * 0.8 }), "Longão 16 km")] + longs([flat(300, 14)])),
            DetailedMatrixCase(name: "Histórico, longão caiu e outros também", records: [record(run(falling), "Longão 16 km")] + longs([falling, flat(302, 14), falling])),
            DetailedMatrixCase(name: "Histórico, longão segurou e o outro caiu", records: [record(run(flat(292, 16)), "Longão 16 km")] + longs([falling, flat(300, 14)])),
            DetailedMatrixCase(name: "Histórico, 70 s/km mais lento", records: [record(run(flat(400, 8), heartRates: flat(130, 8)), "Rodagem 8 km"), record(run(flat(330, 8), heartRates: flat(142, 8)), "Rodagem 8 km", daysAgo: 7), record(run(flat(331, 8), heartRates: flat(142, 8)), "Rodagem 8 km", daysAgo: 12)]),
            DetailedMatrixCase(name: "Histórico, só outro formato", records: [record(reps(4, pace: 248, rate: 165), "Limiar 4x2km"), record(series(flat(246, 8), meters: [800], target: target, heartRates: [168], rest: 60), "Limiar 8x800", daysAgo: 7)]),
            DetailedMatrixCase(name: "Histórico, prontidão baixa e semana pesada", records: [record(run(flat(330, 8)), "Rodagem 8 km")] + [2, 3, 5].map { record(run(flat(330, 15)), "Rodagem", daysAgo: $0) } + [12, 19, 26, 33].map { record(run(flat(330, 10)), "Rodagem", daysAgo: $0) }, readiness: 48),
            DetailedMatrixCase(name: "Histórico, semana com tiros", records: [record(run(flat(330, 8)), "Rodagem 8 km"), record(series(flat(233, 8)), "VO2 8x400", daysAgo: 2), record(run(flat(330, 10)), "Rodagem", daysAgo: 12), record(run(flat(330, 10)), "Rodagem", daysAgo: 20)]),
        ]
    }
}
