import Insights
import SwiftUI

private typealias C = StrengthLiveViewConstants
private typealias T = StrengthLiveText

struct StrengthLiveWeightSheet: View {
    let exercise: LiveStrengthExercise
    let setsLeft: Int
    let planned: Double?
    let connected: Bool
    let onSend: (Double?, Bool, Bool) -> Void
    @State private var weight: Double = 0
    @State private var bodyweight = false
    @State private var nextOnly = false

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSAnswerHeadline(primary: exercise.name, secondary: T.setsLeftSentence(setsLeft, last: exercise.last.compactMap(\.weight).last), size: C.sheetHeadlineSize)
            StrengthLiveStepper(value: bodyweight ? nil : weight, unit: bodyweight ? T.noLoad : T.kilogramUnit, format: T.kilograms) { delta in
                weight = max(weight + delta * C.weightStep, 0)
            }
            .disabled(bodyweight)
            DSLaneGroup {
                DSLane(title: T.bodyweightToggle, detail: bodyweight ? T.bodyweightNote : nil) {
                    Toggle(T.bodyweightToggle, isOn: $bodyweight).labelsHidden().tint(BrandColors.text).fixedSize()
                }
                DSLane(title: T.appliesTo) {
                    DSSegmentBar(options: C.scopeOptions, selection: $nextOnly, neutral: true).fixedSize()
                }
            }
            Button { onSend(bodyweight ? nil : weight, bodyweight, nextOnly) } label: {
                Text(T.sendToWatch)
            }
            .buttonStyle(.ds(.primary))
            .disabled(!connected)
            if !connected {
                Text(T.warningMark + T.disconnectedSingle).font(.footnote).foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, DSSpacing.s5)
        .padding(.top, DSSpacing.s6)
        .onAppear {
            weight = planned ?? exercise.last.compactMap(\.weight).last ?? 0
            bodyweight = exercise.bodyweight
        }
    }
}

struct StrengthLiveCorrectSheet: View {
    let exercise: LiveStrengthExercise
    let sets: [LiveStrengthSetResult]
    let onSave: (Int, Int?, Double?) -> Void
    @State private var index = 0
    @State private var reps = 0
    @State private var weight: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSAnswerHeadline(primary: exercise.name, secondary: T.correctionLine(set: index + 1, done: LiveStrengthLive.setText(sets[index], bodyweight: exercise.bodyweight)), size: C.sheetHeadlineSize)
            if sets.count > 1 {
                DSSegmentBar(options: sets.indices.map { DSSegmentOption(value: $0, title: "\($0 + 1)") }, selection: $index, neutral: true)
            }
            HStack(spacing: DSSpacing.s3) {
                StrengthLiveStepper(value: Double(reps), unit: T.repsUnit, format: { String(Int($0)) }, compact: true) { delta in
                    reps = max(reps + Int(delta), 0)
                }
                if !exercise.bodyweight {
                    StrengthLiveStepper(value: weight, unit: T.kilogramUnit, format: T.kilograms, compact: true) { delta in
                        weight = max(weight + delta * C.weightStep, 0)
                    }
                }
            }
            Button { onSave(index, reps, exercise.bodyweight ? nil : weight) } label: {
                Text(T.saveCorrection)
            }
            .buttonStyle(.ds(.primary))
            Text(T.correctionNote).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .padding(.horizontal, DSSpacing.s5)
        .padding(.top, DSSpacing.s6)
        .onAppear { load() }
        .onChange(of: index) { load() }
    }

    private func load() {
        reps = sets[index].reps ?? exercise.reps ?? 0
        weight = sets[index].weight ?? 0
    }
}

struct StrengthLiveStepper: View {
    let value: Double?
    let unit: String
    let format: (Double) -> String
    var compact = false
    let onStep: (Double) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            if compact { Text(unit).font(.caption).foregroundStyle(BrandColors.dim) }
            HStack {
                button(C.minusSymbol, delta: -1)
                Spacer(minLength: DSSpacing.s1)
                HStack(alignment: .lastTextBaseline, spacing: DSSpacing.s1) {
                    Text(value.map(format) ?? T.noLoad)
                        .font(BrandFonts.number(value == nil ? C.stepperUnitSize : compact ? C.compactValueSize : C.stepperValueSize))
                        .foregroundStyle(BrandColors.text)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if !compact, value != nil { Text(unit).font(.subheadline).foregroundStyle(BrandColors.dim) }
                }
                Spacer(minLength: DSSpacing.s1)
                button(C.plusSymbol, delta: 1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(value.map(format).map { $0 + " " + unit } ?? T.noLoad)
        .accessibilityAdjustableAction { direction in
            onStep(direction == .increment ? 1 : -1)
        }
    }

    private func button(_ symbol: String, delta: Double) -> some View {
        Button { onStep(delta) } label: {
            Image(systemName: symbol).font(.title3.weight(.semibold)).frame(width: C.stepperSize, height: C.stepperSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(BrandColors.text)
        .overlay(RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous).stroke(BrandColors.line, lineWidth: 1))
    }
}
