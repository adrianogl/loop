import FITReader
import Foundation
import GarminAPI
import Insights
import Metrics
import Narrative
import Observation
import Storage
import SwiftData
import LoopCore
import WorkoutAnalysis

@MainActor @Observable final class WorkoutDetailModel {
    let activityId: Int64
    private(set) var summary: WorkoutSummary?
    private(set) var isRun = false
    private(set) var weather: RunWeather?
    private(set) var hasPrescription = false
    private(set) var structureMissing = false
    private(set) var blocks: [WorkoutBlock] = []
    private(set) var sections: [WorkoutSection] = []
    private(set) var easyHeartRate: ClosedRange<Int>?
    private(set) var kilometers: BlockKilometers = [:]
    private(set) var assessment = WorkoutAssessment(positives: [], negatives: [], attention: [])
    private(set) var comparison: WorkoutComparison?
    private(set) var comparisonRows: [ComparisonRow] = []
    private(set) var comparisonNotice: String?
    private(set) var evolutionText: String?
    private(set) var reading = WorkoutReading(findings: [], evolution: nil, findingsOnDevice: false, evolutionOnDevice: false)
    private(set) var route: [Coordinate] = []
    private(set) var heartRate: [(t: Double, bpm: Int)] = []
    private(set) var altitude: [(t: Double, meters: Double)] = []
    private(set) var effort: SessionEffortReview?
    @ObservationIgnored private var samples: [FITSample] = []
    @ObservationIgnored private var zones: HeartRateZones?
    @ObservationIgnored private var feedbackContext = WorkoutFeedbackContext()
    @ObservationIgnored private var isLatestRun = false
    private(set) var zoneShares: [ZoneShare] = []
    private(set) var ruler: ZoneRulerData?
    private(set) var shareInput: WorkoutShareInput?
    private(set) var shareSource: ShareSource?
    private(set) var recordHits: [RecordHit] = []
    private(set) var recordSteps: [RecordStep] = []
    private(set) var localDay: String?
    private(set) var meters: Double?
    @ObservationIgnored private var averageHeartRate: Int?
    private(set) var workoutName: String?
    private(set) var planDoneFacts: PlanDoneFacts?
    private(set) var readiness: Int?
    private(set) var chatContext: WorkoutChatContext?
    private(set) var score: WorkoutScore?
    private(set) var scorePending: ScorePending?
    private(set) var scoreWithoutWind = false
    private(set) var scoreCard: ScoreCardData?
    private(set) var isFreeRun = false
    private(set) var freeRunHeadline: FreeRunHeadline?
    private(set) var freeRunLanes: [FreeRunLane] = []
    private(set) var perfectLine: String?
    private(set) var aboveExpected: [AboveExpectedSignal] = []
    private(set) var trainingEffect: TrainingEffectData?
    private(set) var courseReview: CourseReview?
    private(set) var track: [GarminCoursePoint] = []

    init(activityId: Int64, context: ModelContext, analysis precomputed: WorkoutAnalysisContext? = nil) {
        self.activityId = activityId
        let records = (try? context.fetch(FetchDescriptor<ActivityRecord>(sortBy: [SortDescriptor(\.start, order: .reverse)]))) ?? []
        guard let record = records.first(where: { $0.activityId == activityId }) else { return }
        let analysis = precomputed ?? WorkoutAnalysisStore.stored(record) ?? WorkoutAnalysisContext.build(record: record, records: records, in: context)
        isRun = analysis.isRun
        hasPrescription = analysis.hasPrescription
        localDay = WorkoutListModel.row(record).dayIso
        summary = Self.summary(record, isRun: isRun, hasPrescription: hasPrescription, isFreeRun: analysis.isFreeRun, records: records)
        weather = isRun ? record.runWeather : nil
        if isRun {
            let efforts = PersonalRecords.runEfforts(records)
            recordHits = PersonalRecords.timeline(efforts)[activityId]?.records ?? []
            if recordHits.count == 1, let meters = recordHits.first?.effort.meters {
                recordSteps = Array(PersonalRecords.progression(efforts, meters: meters, through: activityId).suffix(RecordCardConstants.historyLimit))
            }
        }
        zoneShares = Self.zoneShares(record.zoneSeconds)
        trainingEffect = Self.effect(record)
        guard isRun else { return }
        structureMissing = analysis.structureMissing
        let samples = WorkoutAnalysisContext.samples(record)
        ruler = ZoneRulerData.make(
            watchZones: analysis.watchZones,
            watchSeconds: record.zoneSeconds,
            thresholdHeartRate: analysis.thresholdHeartRate,
            thresholdSeconds: Self.thresholdSeconds(record, threshold: analysis.thresholdHeartRate, samples: samples)
        )
        blocks = analysis.blocks
        kilometers = analysis.kilometers
        sections = WorkoutSectionBuilder.sections(blocks, kilometers: kilometers, workoutName: record.workoutName, samples: samples)
        easyHeartRate = WorkoutChartText.easyHeartRate(blocks, workoutName: record.workoutName, zones: analysis.zones)
        route = ChartData.routePoints(Self.route(record))
        track = CourseSave.track(samples.compactMap { sample in
            guard let lat = sample.lat, let lon = sample.lon else { return nil }
            return (lat, lon, sample.altitude)
        })
        courseReview = analysis.coursed.map { reviewCourse(blocks, adjustment: $0.targets) }.flatMap { $0.rows.isEmpty ? nil : $0 }
        let fullHeartRate = ChartData.heartRateSeries(samples)
        heartRate = ChartData.thinned(fullHeartRate, limit: WorkoutDetailConstants.maxChartPoints) { Double($0.bpm) }
        altitude = ChartData.thinned(ChartData.altitudeSeries(samples), limit: WorkoutDetailConstants.maxChartPoints) { $0.meters }
        self.samples = samples
        zones = analysis.zones
        updateEffort(paces: nil)

        scorePending = ScoreReadiness.pending(record)
        isFreeRun = analysis.isFreeRun
        score = scorePending == nil && !isFreeRun ? analysis.score : nil
        scoreWithoutWind = score != nil && ScoreReadiness.scoredWithoutWind(record)
        if isFreeRun, scorePending == nil {
            freeRunHeadline = FreeRunText.headline(
                meters: record.distance, seconds: WorkoutListModel.movingSeconds(record), heartRate: record.averageHR, efficiency: analysis.efficiency
            )
            freeRunLanes = FreeRunText.lanes(analysis.efficiency)
        }
        scoreCard = score.map {
            ScoreDetailText.card($0, detail: analysis.scoreDetail, blocks: analysis.blocks, zones: analysis.zones, workoutName: record.workoutName)
        }
        perfectLine = score.flatMap { ScoreRows.perfectLine($0, blocks: analysis.blocks) }
        aboveExpected = analysis.aboveExpected
        assessment = analysis.assessment
        comparison = analysis.comparison
        comparisonRows = analysis.comparisonRows
        comparisonNotice = analysis.comparisonNotice
        reading = WorkoutReading.resolve(stored: record.narrativeData, assessment: assessment, blocks: blocks, evolution: analysis.evolution)
        evolutionText = reading.evolution
        shareInput = Self.shareInput(record, blocks: blocks, route: route, hasPrescription: hasPrescription, reading: reading, assessment: assessment)
        shareInput?.records = recordHits.map { ShareRecord(label: RecordText.label($0.effort.meters), seconds: $0.effort.seconds, isWholeRun: $0.effort.source == .wholeRun) }
        meters = record.distance
        averageHeartRate = record.averageHR.map { Int($0.rounded()) }
        workoutName = record.workoutName
        feedbackContext = .build(analysis: analysis, record: record, records: records, score: score)
        isLatestRun = !records.contains { ActivityTypeKey.isRun($0.typeKey) && $0.start > record.start }
        if let meters = record.distance, meters > 0 {
            let kilometers = meters / WorkoutConstants.metersPerKilometer
            let average = (record.movingDuration ?? record.duration).map { $0 / kilometers }
            let work = blockWork(record)
            let check = CompletedCheck(
                kilometers: kilometers,
                paceSecondsPerKm: work?.paceSeconds ?? (hasPrescription ? shareInput?.activePaceSecondsPerKm : nil) ?? average,
                averageHeartRate: work?.heartRate ?? record.averageHR,
                fadeSecondsPerKm: PlannedBriefingLoader.fade(samples, work: work),
                isBlocks: work != nil
            )
            planDoneFacts = PlanDoneFacts(
                check: check, movingSeconds: WorkoutListModel.movingSeconds(record), timerSeconds: record.duration, blocks: blocks, effect: trainingEffect
            )
        }
        if let summary {
            let iso = record.localDay ?? ""
            var dailyDescriptor = FetchDescriptor<DailyRecord>(predicate: #Predicate { $0.day == iso })
            dailyDescriptor.fetchLimit = 1
            let daily = (try? context.fetch(dailyDescriptor))?.first
            readiness = daily?.readinessScore
            chatContext = WorkoutChatContextBuilder.context(
                summary: summary, score: score?.value, analysis: analysisSummary, blocks: blocks,
                comparison: comparisonRows, daily: daily, hasPrescription: hasPrescription,
                goals: (try? goalSnapshots(context: context, today: Day.today())) ?? []
            )
        }
        shareSource = shareInput.map { input in
            var source = ShareSourceBuilder.source(
                input: input, route: Self.route(record), samples: samples, zoneFloors: analysis.zones?.floors ?? [],
                blocks: blocks, comparisonRows: comparisonRows, analysis: analysisSummary
            )
            source.recordHits = recordHits
            source.recordSteps = recordSteps
            source.recordActivityId = activityId
            return source
        }
    }

    func updateEffort(paces: TrainerPaces?) {
        effort = reviewSessionEffort(blocks: blocks, samples: samples, zones: zones) { pace in
            paces.map { TrainerZones.zone(forPace: pace, paces: $0) }
        }
    }

    var awaitsWeather: Bool {
        scorePending == .weather || scoreWithoutWind
    }

    var analysisSummary: WorkoutAnalysisSummary {
        analysisSummary(next: nil)
    }

    func analysisSummary(next: TrainerWorkout?) -> WorkoutAnalysisSummary {
        var context = feedbackContext
        context.next = isLatestRun ? next : nil
        return WorkoutFeedback.summary(
            assessment: Self.movingAboveExpected(assessment, signals: aboveExpected), blocks: blocks, workoutName: workoutName, context: context
        )
    }

    func topics(plannedMeters: Double?) -> SummaryTopicList {
        SummaryTopicBuilder.list(SummaryTopicInput(
            summary: analysisSummary, sections: sections, aboveExpected: aboveExpected, doneMeters: meters, plannedMeters: plannedMeters,
            temperature: weather?.temperature, averagePace: summary?.paceSeconds, averageHeartRate: averageHeartRate
        ))
    }

    private static func movingAboveExpected(_ assessment: WorkoutAssessment, signals: [AboveExpectedSignal]) -> WorkoutAssessment {
        let moved = Set(signals.compactMap { WorkoutDetailConstants.aboveExpectedReplaces[$0.kind] })
        var result = assessment
        result.positives.removeAll { moved.contains($0.kind) }
        return result
    }

    private static func shareInput(
        _ record: ActivityRecord,
        blocks: [WorkoutBlock],
        route: [Coordinate],
        hasPrescription: Bool,
        reading: WorkoutReading,
        assessment: WorkoutAssessment
    ) -> WorkoutShareInput {
        let distance = record.distance.flatMap { $0 > 0 ? $0 : nil }
        let seconds = WorkoutListModel.movingSeconds(record)
        let pace = distance.flatMap { meters in seconds.map { $0 / (meters / WorkoutConstants.metersPerKilometer) } }
        let active = blocks.filter { $0.kind == .active }
        let activeSeconds = active.reduce(0) { $0 + $1.seconds }
        let activeDistance = active.reduce(0) { $0 + $1.distance }
        let activePace = hasPrescription && activeDistance > 0 ? activeSeconds / (activeDistance / WorkoutConstants.metersPerKilometer) : nil
        return WorkoutShareInput(
            title: record.displayTitle,
            dateText: ComparisonText.shortDate(record.start),
            distanceMeters: distance,
            movingSeconds: seconds,
            avgPaceSecondsPerKm: pace,
            avgHeartRate: record.averageHR,
            activePaceSecondsPerKm: activePace,
            elevationGain: record.elevationGain,
            route: route,
            blocks: blocks,
            readingLine: assessment.positives.isEmpty ? nil : reading.findings.first
        )
    }

    private static func thresholdSeconds(_ record: ActivityRecord, threshold: Int?, samples: [FITSample]) -> [Double] {
        guard let threshold else { return [] }
        if record.thresholdUsed == threshold { return record.thresholdZoneSeconds }
        return zoneSeconds(samples, zones: thresholdZones(thresholdHeartRate: threshold)) ?? []
    }

    private static func route(_ record: ActivityRecord) -> [Coordinate] {
        guard let data = record.routeData else { return [] }
        return (try? JSONDecoder().decode([Coordinate].self, from: data)) ?? []
    }

    nonisolated static func effect(_ record: ActivityRecord) -> TrainingEffectData {
        TrainingEffectData(
            label: record.trainingEffectLabel,
            aerobic: record.aerobicTrainingEffect,
            anaerobic: record.anaerobicTrainingEffect,
            highZoneSeconds: record.zoneSeconds.count >= 5 ? WorkoutDetailConstants.highZoneIndices.reduce(0) { $0 + record.zoneSeconds[$1] } : nil,
            load: record.activityTrainingLoad
        )
    }

    private static func zoneShares(_ seconds: [Double]) -> [ZoneShare] {
        let shares = ChartData.zoneShares(seconds)
        guard shares.contains(where: { $0 > 0 }) else { return [] }
        return zip(shares, seconds).enumerated().map { index, pair in
            ZoneShare(zone: index + 1, share: pair.0, seconds: pair.1)
        }
    }

    private static func recentLoads(_ record: ActivityRecord, records: [ActivityRecord]) -> [Double] {
        let start = record.start.addingTimeInterval(-Double(TrainingLoadConstants.windowDays) * 86_400)
        return records
            .filter { $0.activityId != record.activityId && ActivityTypeKey.isRun($0.typeKey) && $0.start >= start && $0.start < record.start }
            .compactMap(\.activityTrainingLoad)
    }

    private static func summary(_ record: ActivityRecord, isRun: Bool, hasPrescription: Bool, isFreeRun: Bool, records: [ActivityRecord]) -> WorkoutSummary {
        let row = WorkoutListModel.row(record)
        let kind = hasPrescription ? WorkoutConstants.plannedKind : isRun ? WorkoutConstants.freeRunKind : record.name
        return WorkoutSummary(
            title: row.title,
            dateText: row.dateText,
            distanceText: record.distance.flatMap { $0 > 0 ? $0 : nil }.map(WorkoutFormat.kilometers),
            durationText: row.durationText,
            paceText: row.paceText,
            averageHeartRateText: record.averageHR.map { "\(Int($0.rounded()))" },
            elevationText: record.elevationGain.map { "+\(Int($0.rounded())) m" },
            loadText: record.activityTrainingLoad.map { "\(Int($0.rounded()))" },
            hasPrescription: hasPrescription,
            bestKilometerText: isRun ? record.fastestSplit_1000.flatMap { $0 > 0 ? WorkoutFormat.clock($0) : nil } : nil,
            maxHeartRateText: record.maxHR.map { "\(Int($0.rounded()))" },
            loadCaption: TrainingLoadText.caption(load: record.activityTrainingLoad, others: isRun ? recentLoads(record, records: records) : []),
            paceSeconds: isRun ? WorkoutListModel.pace(distance: record.distance ?? 0, duration: record.movingDuration ?? record.duration ?? 0) : nil,
            place: record.locationName,
            timeText: record.start > .distantPast ? record.start.formatted(.dateTime.hour().minute().locale(WorkoutConstants.locale)) : nil,
            kind: kind == row.title ? nil : kind
        )
    }
}
