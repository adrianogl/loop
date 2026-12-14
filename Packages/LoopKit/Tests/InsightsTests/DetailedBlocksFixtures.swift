import FITReader
import Foundation
import Storage
@testable import Insights

struct BlockPart {
    var intensity: StepIntensity
    var paces: [Double]
    var meters: Double
    var heartRate: Int
    var peak: Int
}

let thresholdBlockTarget = StepTarget.speed(low: 1_000 / 250, high: 1_000 / 244)

let thresholdSessionParts = [
    BlockPart(intensity: .warmup, paces: [295], meters: 3_000, heartRate: 140, peak: 150),
    BlockPart(intensity: .active, paces: [245, 245, 258], meters: 3_000, heartRate: 166, peak: 172),
    BlockPart(intensity: .rest, paces: [600], meters: 100, heartRate: 140, peak: 150),
    BlockPart(intensity: .active, paces: [248], meters: 2_000, heartRate: 168, peak: 174),
    BlockPart(intensity: .rest, paces: [600], meters: 100, heartRate: 142, peak: 150),
    BlockPart(intensity: .active, paces: [244], meters: 1_000, heartRate: 170, peak: 176),
]

func blockSession(id: Int64, offset: Int, name: String, parts: [BlockPart]) -> ActivityRecord {
    var laps: [LapSummary] = []
    var steps: [PrescribedStep] = []
    var samples = [FITSample(t: 0, heartRate: parts.first?.heartRate, speed: 1_000 / (parts.first?.paces.first ?? 300), distance: 0)]
    var time = 0.0
    var distance = 0.0
    for (index, part) in parts.enumerated() {
        let start = time
        var covered = 0.0
        while covered < part.meters {
            let chunk = Int(covered / 1_000)
            let pace = part.paces[min(chunk, part.paces.count - 1)]
            time += pace / 100
            covered += 10
            distance += 10
            samples.append(FITSample(t: time, heartRate: part.heartRate, speed: 1_000 / pace, distance: distance))
        }
        let seconds = time - start
        laps.append(LapSummary(
            stepIndex: index, intensity: part.intensity, startOffset: start, timerSeconds: seconds, distance: part.meters,
            avgSpeed: part.meters / seconds, avgHeartRate: part.heartRate, maxHeartRate: part.peak
        ))
        let duration: StepDuration = part.intensity == .rest ? .time(seconds: seconds) : .distance(meters: part.meters)
        steps.append(PrescribedStep(index: index, intensity: part.intensity, duration: duration, target: part.intensity == .active ? thresholdBlockTarget : .open))
    }
    let structure = WorkoutStructure(prescription: WorkoutPrescription(name: name, steps: steps), laps: laps)
    let day = daysAgo(offset)
    return ActivityRecord(
        activityId: id, typeKey: "running", name: name, start: noon(day), distance: distance, duration: time,
        samplesData: try? JSONEncoder().encode(samples), localDay: day.iso, workoutName: name,
        structureData: try? JSONEncoder().encode(structure)
    )
}

func thresholdBlockScenario() -> DetailedScenario {
    let steady = thresholdSessionParts.map { part in
        var copy = part
        if copy.intensity == .active {
            copy.paces = [250]
            copy.heartRate = 170
        }
        return copy
    }
    return DetailedScenario(
        record: blockSession(id: 300, offset: 0, name: "Limiar", parts: thresholdSessionParts),
        history: [
            blockSession(id: 301, offset: 14, name: "Limiar", parts: steady),
            blockSession(id: 302, offset: 7, name: "Limiar", parts: steady),
        ],
        daily: []
    )
}
