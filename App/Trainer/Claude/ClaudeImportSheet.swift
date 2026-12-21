import Insights
import SwiftUI
import LoopCore
import UIKit

struct ClaudeImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    let summary: String?
    let results: [ClaudeDayResult]
    let failure: String?
    var planNotice: String?
    let onApply: () -> Void
    @State private var message: String?

    private var validCount: Int { results.filter(\.isValid).count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    DSAnswerHeadline(primary: ClaudeText.importHeadline(valid: validCount, total: results.count, failed: failure != nil), secondary: ClaudeText.importDetail(results, failed: failure != nil))
                    if let failure {
                        Text(ClaudeText.errorMark + failure).font(.footnote).foregroundStyle(BrandColors.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let planNotice {
                        Text(ClaudeText.warningMark + planNotice).font(.footnote).foregroundStyle(BrandColors.attentionText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let summary {
                        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                            DSChip(text: ClaudeText.settingsTitle)
                            Text("\"\(summary)\"").font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if !results.isEmpty {
                        DSLaneGroup {
                            ForEach(Array(results.enumerated()), id: \.offset) { _, result in
                                row(result)
                            }
                        }
                        if validCount > 0 {
                            Button(ClaudeText.apply(validCount)) {
                                onApply()
                                message = ClaudeText.applied
                            }
                            .buttonStyle(.ds(.primary))
                            .disabled(message == ClaudeText.applied)
                        }
                    }
                    if failure != nil || results.contains(where: { !$0.errors.isEmpty }) {
                        Button(ClaudeText.copyErrors) {
                            UIPasteboard.general.string = failure ?? ClaudeContextBuilder.errorsMessage(results)
                            message = ClaudeText.errorsCopied
                        }
                        .buttonStyle(.ds(validCount == 0 ? .primary : .text))
                    }
                    if let message {
                        Text(message).font(.footnote).foregroundStyle(BrandColors.dim)
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(ClaudeText.importTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(ClaudeText.close) { dismiss() } }
            }
        }
    }

    private func row(_ result: ClaudeDayResult) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSLaneConstants.spacing) {
            Text(result.day.map(TrainerText.weekdayShort) ?? result.rawDay).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                .frame(width: ClaudeConstants.dayColumnWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                Text(result.workout.map { TrainerStrengthText.focusName($0.group) } ?? result.rawDay).font(.subheadline).foregroundStyle(BrandColors.text)
                ForEach(result.errors, id: \.self) { issue in
                    Text(ClaudeText.errorMark + ClaudeText.issue(issue)).font(.caption).foregroundStyle(BrandColors.danger)
                }
                ForEach(result.warnings, id: \.self) { issue in
                    Text(ClaudeText.warningMark + ClaudeText.issue(issue)).font(.caption).foregroundStyle(BrandColors.attentionText)
                }
                if result.errors.isEmpty, let workout = result.workout {
                    Text(ClaudeText.rowDetail(exercises: workout.exercises.count, replacesMFIT: result.replacesMFIT))
                        .font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            Spacer(minLength: DSSpacing.s2)
            if let workout = result.workout {
                Text(String(format: TrainerStrengthText.minutesFormat, Int(workout.estimatedMinutes.rounded())))
                    .font(.subheadline.monospacedDigit()).foregroundStyle(result.errors.isEmpty ? BrandColors.text : BrandColors.dim)
            }
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private func title(_ result: ClaudeDayResult) -> String {
        guard let day = result.day else { return result.rawDay }
        let focus = result.workout.map { TrainerStrengthText.focusName($0.group) } ?? ""
        return "\(TrainerText.weekdayShort(day)) \(TrainerText.dayMonth(day)) · \(focus)"
    }
}
