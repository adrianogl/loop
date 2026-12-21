import GarminAPI
import Insights
import LoopCore
import SwiftUI

struct StrengthWorkoutView: View {
    let model: StrengthModel
    let workoutId: Int64

    var body: some View {
        ScrollView {
            if let workout = model.workout(id: workoutId) {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    Text(StrengthText.exercisesCount(workout.blocks.reduce(0) { $0 + $1.exercises.count }))
                        .font(BrandFonts.number(StrengthConstants.bigNumberSize))
                        .foregroundStyle(BrandColors.text)
                    DSAnswerHeadline(primary: StrengthText.mfitHeadline(workout.title), secondary: StrengthText.inOrder + ".")
                    DSLaneGroup {
                        DSLane(title: StrengthText.workoutSubtitle) { DSChip(text: StrengthText.mfitChip) }
                    }
                    StrengthBlockList(blocks: workout.blocks, workoutDay: workout.day)
                    StrengthMusclesSection(levels: model.levels(for: workout))
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
                .padding(.bottom, DSSpacing.s6)
            }
        }
        .background(BrandBackground())
        .navigationTitle(model.workout(id: workoutId).flatMap { Day(iso: $0.day) }.map(StrengthText.dayTitle) ?? StrengthText.workoutTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct StrengthMusclesSection: View {
    let levels: [MuscleGroup: Int]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(StrengthText.musclesShort)
            BodyMapView(levels: levels, height: StrengthConstants.detailMapHeight)
            BodyMapLegend()
        }
        .padding(.top, DSSpacing.s4)
    }
}

struct StrengthSessionView: View {
    let model: StrengthModel
    let sessionId: Int64

    var body: some View {
        ScrollView {
            if let session = model.session(id: sessionId) {
                let blocks = model.blocks(forSession: sessionId)
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    HStack(spacing: DSSpacing.s2) {
                        DSChip(text: StrengthText.strengthChip)
                        if !blocks.isEmpty { DSChip(text: StrengthText.mfitChip) }
                    }
                    if let minutes = session.minutes {
                        Text(String(format: StrengthText.minutesFormat, minutes))
                            .font(BrandFonts.number(StrengthConstants.bigNumberSize))
                            .foregroundStyle(BrandColors.text)
                    }
                    DSAnswerHeadline(
                        primary: blocks.isEmpty ? StrengthText.doneNoMFIT : StrengthText.doneHeadline(session.title),
                        secondary: blocks.isEmpty ? StrengthText.noMFITToCompare : session.effort.map(StrengthText.effortSentence)
                    )
                    DSLaneGroup {
                        if let average = session.averageHR { DSLane(title: StrengthText.averageHRLane, value: "\(average)") }
                        if let maximum = session.maxHR { DSLane(title: StrengthText.maxHRLane, value: "\(maximum)") }
                        if let effort = session.effort {
                            DSLane(title: StrengthText.effortLane) {
                                HStack(spacing: DSSpacing.s2) {
                                    DSIntensityTick(intensity: StrengthText.effortLevel(effort))
                                    Text(StrengthText.effortValue(effort)).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
                                }
                            }
                        }
                        if blocks.isEmpty { DSLane(title: StrengthText.noWorkoutLine, dimmed: true) }
                    }
                    if !blocks.isEmpty {
                        DSSectionTitle(StrengthText.sessionWorkout).padding(.top, DSSpacing.s3)
                        StrengthBlockList(blocks: blocks, workoutDay: session.day.iso)
                        StrengthMusclesSection(levels: model.levels(forSession: sessionId))
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, DSSpacing.s2)
                .padding(.bottom, DSSpacing.s6)
            }
        }
        .background(BrandBackground())
        .navigationTitle(model.session(id: sessionId).map { StrengthText.dayTitle($0.day) } ?? StrengthText.sessionTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct StrengthVolumeView: View {
    let model: StrengthModel

    private typealias T = StrengthText
    private typealias C = StrengthConstants

    var body: some View {
        let rows = model.volumeRows
        let weeks = Array(model.volumeWeekStarts.dropLast())
        let last = rows.map { row in (row.group, Int(row.weekly.dropLast().last ?? 0), Int(row.weekly.dropLast().dropLast().last ?? 0)) }
            .sorted { $0.1 > $1.1 }
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.volumeTotalCaption).font(.caption).foregroundStyle(BrandColors.dim)
                    Text("\(last.reduce(0) { $0 + $1.1 })").font(BrandFonts.number(C.bigNumberSize)).foregroundStyle(BrandColors.text)
                }
                .accessibilityElement(children: .combine)
                if let top = last.first, let bottom = last.last, last.count > 1 {
                    DSAnswerHeadline(primary: T.volumeTop(T.groupName(top.0), top.1), secondary: T.volumeBottom(T.groupName(bottom.0), bottom.1))
                }
                grid(rows, weeks: weeks)
                DSLaneGroup(title: T.volumeLastWeekTitle) {
                    ForEach(last, id: \.0) { group, value, previous in
                        DSLane(title: T.groupName(group)) {
                            HStack(spacing: DSSpacing.s2) {
                                Text("\(value)").font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
                                Text(T.trendMark(value, previous))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(value > previous ? BrandColors.accent : value < previous ? BrandColors.attentionText : BrandColors.dim)
                                    .frame(width: C.trendWidth)
                            }
                        }
                    }
                }
                HStack(spacing: DSSpacing.s3) {
                    ForEach(Array(T.volumeLegend.enumerated()), id: \.offset) { index, label in
                        DSLegendItem(text: label, color: C.heat[index], mark: .square)
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(T.volumeTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func grid(_ rows: [StrengthVolumeRow], weeks: [Day]) -> some View {
        Grid(horizontalSpacing: C.cellSpacing, verticalSpacing: C.cellSpacing) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(Array(weeks.enumerated()), id: \.offset) { index, start in
                    Text(index == weeks.count - 1 ? T.volumeLastWeek : "\(start.day)/\(start.month)")
                        .font(.caption2.weight(index == weeks.count - 1 ? .bold : .regular))
                        .foregroundStyle(index == weeks.count - 1 ? BrandColors.accent : BrandColors.dim)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            ForEach(rows) { row in
                GridRow {
                    Text(T.groupName(row.group)).font(.footnote).foregroundStyle(BrandColors.text).lineLimit(1)
                        .gridColumnAlignment(.leading)
                    ForEach(Array(row.weekly.dropLast().enumerated()), id: \.offset) { _, value in
                        let level = StrengthMuscles.level(value, scale: .week)
                        Text("\(Int(value))")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(level > 0 ? C.heatText[level - 1] : BrandColors.text)
                            .frame(maxWidth: .infinity, minHeight: C.cellHeight)
                            .background(level > 0 ? C.heat[level - 1] : C.muscleOff, in: RoundedRectangle(cornerRadius: C.cellRadius, style: .continuous))
                    }
                }
            }
        }
    }
}
