import Insights
import SwiftUI
import LoopCore
import UIKit

struct ClaudeRequestSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let race: ClaudeRaceTarget?
    @State private var period: ClaudeRequestPeriod
    @State private var extra = ""
    @State private var copied = false

    init(race: ClaudeRaceTarget?) {
        self.race = race
        _period = State(initialValue: race == nil ? .nextWeek : .untilRace)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    if copied {
                        DSAnswerHeadline(primary: ClaudeText.copiedShort, secondary: ClaudeText.copiedNext)
                    }
                    DSLaneGroup(first: true) {
                        if let plan = app.trainer.claudeBuildingPlan {
                            DSLane(title: ClaudeText.periodLabel, value: ClaudeText.periodName(period, race: race?.name), style: .text)
                            DSLane(title: ClaudeText.strengthPlanLane, value: ClaudeText.planRange(plan), style: .text)
                        } else {
                            DSLane(title: ClaudeText.periodLabel) {
                                Menu {
                                    Picker(ClaudeText.periodLabel, selection: $period) {
                                        ForEach(ClaudeRequestPeriod.allCases) { Text(ClaudeText.periodName($0, race: race?.name)).tag($0) }
                                    }
                                } label: {
                                    Text(ClaudeText.periodName(period, race: race?.name) + ClaudeText.menuMark)
                                        .font(.subheadline).foregroundStyle(BrandColors.text)
                                }
                            }
                        }
                    }
                    DSLaneGroup(title: ClaudeText.includesTitle) {
                        ForEach(ClaudeText.includes, id: \.self) { line in
                            DSLane(title: line)
                        }
                    }
                    DSSectionTitle(ClaudeText.extraLabel).padding(.top, DSSpacing.s3)
                    TextField(ClaudeText.extraPlaceholder, text: $extra, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(DSSpacing.s3)
                        .background(BrandColors.track, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
                    Button(copied ? ClaudeText.copyAgain : ClaudeText.copy) {
                        UIPasteboard.general.string = ClaudeContextBuilder.text(app.trainer.claudeContextInput(period, race: race), extra: extra)
                        copied = true
                    }
                    .buttonStyle(.ds(copied ? .secondary : .primary))
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(ClaudeText.requestTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(ClaudeText.close) { dismiss() } }
            }
        }
    }
}
