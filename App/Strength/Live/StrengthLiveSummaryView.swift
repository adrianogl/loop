import Insights
import SwiftUI
import LoopCore

private typealias C = StrengthLiveViewConstants
private typealias T = StrengthLiveText

struct StrengthLiveSummaryView: View {
    let snapshot: StrengthLiveSnapshot
    let summary: LiveStrengthSummary
    let nextDay: Day?
    @State private var correcting: LiveStrengthExerciseSummary?

    var body: some View {
        VStack(alignment: .leading, spacing: C.cardSpacing) {
            HStack(spacing: DSSpacing.s2) {
                DSChip(text: T.strength.lowercased())
                Text(T.summaryCaption(snapshot.session.plan.title, start: snapshot.startedAt, duration: summary.durationSeconds))
                    .font(.footnote).foregroundStyle(BrandColors.dim)
            }
            Text(T.volumeValue(summary.volume) + " " + T.kilogramUnit)
                .font(BrandFonts.number(C.volumeSize))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1).minimumScaleFactor(0.6)
            DSAnswerHeadline(primary: T.summaryHeadline(summary.volumeChange), secondary: T.summaryDetail(summary))
            if let upload = snapshot.finish?.upload {
                uploadLine(upload)
            }
            DSLaneGroup {
                DSLane(title: T.duration, value: T.durationValue(summary.durationSeconds))
                if let average = summary.averageHeartRate { DSLane(title: T.averageHRLane, value: "\(average)") }
                DSLane(title: T.sets, value: "\(summary.setsDone) / \(summary.setsPlanned)")
                if let offPlan = T.offPlan(summary.offPlan) {
                    DSLane(title: T.warningMark + offPlan, dimmed: false)
                }
            }
            DSSectionTitle(T.exercisesToCorrect).padding(.top, DSSpacing.s2)
            exercises
            nextSection
        }
    }

    @ViewBuilder private func uploadLine(_ upload: StrengthLiveUploadState) -> some View {
        if upload == .failed {
            HStack(spacing: DSSpacing.s2) {
                Text(T.warningMark + T.uploadFailedLine).font(.footnote).foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button(T.retry) { StrengthLiveModel.shared.uploadPending() }.buttonStyle(.ds(.text))
            }
        } else {
            Text(T.uploadChip(upload)).font(.footnote).foregroundStyle(BrandColors.dim)
        }
    }

    @ViewBuilder private var nextSection: some View {
        let loads = LiveStrengthReport.nextLoads(snapshot.session)
        if !loads.isEmpty {
            DSLaneGroup(title: T.nextTitle(snapshot.session.plan.title, day: nextDay)) {
                ForEach(loads) { load in
                    DSLane(title: load.name) {
                        Text(T.nextLoadMark(load)).font(.subheadline.monospacedDigit().weight(load.rises ? .semibold : .regular))
                            .foregroundStyle(BrandColors.text)
                    }
                }
            }
            Text(T.nextNote(rises: loads.contains(where: \.rises))).font(.caption).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var exercises: some View {
        let items = summary.exercises
        return VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                Button { if !item.sets.isEmpty { correcting = item } } label: {
                    HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
                        Text(item.change == .skipped ? T.none : "\(index + 1)").font(.subheadline.monospacedDigit())
                            .foregroundStyle(BrandColors.dim).frame(width: C.markerWidth, alignment: .leading)
                        VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                            Text(item.name).font(.subheadline)
                                .foregroundStyle(item.change == .skipped ? BrandColors.dim : BrandColors.text)
                            StrengthLiveSummaryLine(exercise: snapshot.session.plan.exercise(item.id), sets: item.sets).font(.caption)
                        }
                        Spacer(minLength: DSSpacing.s2)
                        Text(T.changeMark(item.change)).font(.subheadline.monospacedDigit().weight(.semibold))
                            .foregroundStyle(changeColor(item.change))
                    }
                    .padding(.vertical, DSLaneConstants.verticalPadding)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(item.sets.isEmpty)
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            }
        }
        .sheet(item: $correcting) { item in
            if let exercise = snapshot.session.plan.exercise(item.id) {
                StrengthLiveCorrectSheet(exercise: exercise, sets: item.sets) { index, reps, weight in
                    correcting = nil
                    StrengthLiveModel.shared.correct(exerciseId: item.id, setIndex: index, reps: reps, weight: weight)
                }
                .presentationDetents([.height(C.correctSheetHeight)])
            }
        }
    }

    private func changeColor(_ change: LiveStrengthChange) -> Color {
        switch change {
        case .heavier: BrandColors.accent
        case .lighter, .fewerReps: BrandColors.attentionText
        case .asPlanned, .skipped: BrandColors.dim
        }
    }
}

struct StrengthLiveSummaryLine: View {
    let exercise: LiveStrengthExercise?
    let sets: [LiveStrengthSetResult]

    var body: some View {
        text.foregroundStyle(BrandColors.dim).lineLimit(1)
    }

    private var text: Text {
        guard let exercise, !sets.isEmpty else { return Text(T.none) }
        let planReps = exercise.kind == .timed ? exercise.seconds : exercise.reps
        let values = sets.map { exercise.kind == .timed ? $0.seconds : $0.reps }
        let weights = sets.compactMap(\.weight).filter { $0 > 0 }
        var line: Text
        if Set(values).count == 1, let value = values.first {
            line = Text("\(sets.count) × " + (value.map { exercise.kind == .timed ? "\($0) s" : "\($0)" } ?? T.none))
        } else {
            line = values.enumerated().reduce(Text("")) { partial, pair in
                let piece = Text(pair.element.map(String.init) ?? T.none)
                    .foregroundStyle((pair.element ?? 0) < (planReps ?? 0) ? BrandColors.attentionText : BrandColors.dim)
                return pair.offset == 0 ? piece : partial + Text(", ") + piece
            }
        }
        guard let first = weights.first, let last = weights.last else {
            return exercise.bodyweight ? line + Text(" · peso corporal") : line
        }
        if first == last {
            return line + Text(" · " + T.kilograms(first) + " kg")
        }
        return line + Text(" · " + T.kilograms(first) + " → ") + Text(T.kilograms(last) + " kg").foregroundStyle(BrandColors.attentionText)
    }
}
