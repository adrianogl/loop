import FITReader
import Foundation
import Storage

struct StridesRunSpec {
    var id: Int64
    var offset = 0
    var name = "Rodagem 11 km"
    var kilometers = 10.4
    var pace = 298.0
    var heartRate = 151
    var strides = 6
    var pauseAtMeters: Double?
}

func stridesRun(_ spec: StridesRunSpec) throws -> ActivityRecord {
    var rows = [FITSample(t: 0, heartRate: spec.heartRate, distance: 0)]
    var time = 0.0
    var distance = 0.0
    var moving = 0.0
    func add(meters: Double, seconds: Double, heartRate: Int) {
        time += seconds
        distance += meters
        moving += seconds
        rows.append(FITSample(t: time, heartRate: heartRate, distance: distance))
    }
    for _ in 0..<Int((spec.kilometers * 100).rounded()) {
        add(meters: 10, seconds: spec.pace / 100, heartRate: spec.heartRate)
        if distance == spec.pauseAtMeters {
            time += 64
            rows.append(FITSample(t: time, heartRate: spec.heartRate, distance: distance))
        }
    }
    let easySeconds = time
    let easyMeters = distance
    var laps = [LapSummary(stepIndex: 0, intensity: .active, startOffset: 0, timerSeconds: easySeconds, distance: easyMeters, avgHeartRate: spec.heartRate, maxHeartRate: 158)]
    for rep in 0..<spec.strides {
        laps.append(LapSummary(stepIndex: 1, intensity: .active, startOffset: time, timerSeconds: 21, distance: 100, avgHeartRate: 150, maxHeartRate: 160 + rep))
        for _ in 0..<10 { add(meters: 10, seconds: 2.1, heartRate: 160) }
        laps.append(LapSummary(stepIndex: 2, intensity: .rest, startOffset: time, timerSeconds: 60, distance: 10, avgHeartRate: 140))
        for _ in 0..<12 { add(meters: 10.0 / 12, seconds: 5, heartRate: 120) }
    }
    var steps = [PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: easyMeters), target: .open)]
    if spec.strides > 0 {
        steps += [
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 100), target: .open),
            PrescribedStep(index: 2, intensity: .rest, duration: .time(seconds: 60), target: .open),
            PrescribedStep(index: 3, intensity: .active, duration: .repeatSteps(fromIndex: 1, count: spec.strides), target: .open),
        ]
    }
    let day = daysAgo(spec.offset)
    let record = ActivityRecord(
        activityId: spec.id, typeKey: "running", name: spec.name, start: noon(day), distance: distance, duration: time,
        samplesData: try JSONEncoder().encode(rows), localDay: day.iso, workoutName: spec.name,
        structureData: try JSONEncoder().encode(WorkoutStructure(prescription: WorkoutPrescription(name: spec.name, steps: steps), laps: laps))
    )
    record.movingDuration = moving
    record.averageHR = 140
    return record
}
