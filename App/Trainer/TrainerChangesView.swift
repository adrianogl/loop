import Insights
import SwiftUI

struct TrainerChangesView: View {
    @Environment(AppModel.self) private var app
    @State private var selected: Int?
    @State private var showsAllVersions = false

    private typealias T = TrainerChangesText

    var body: some View {
        let versions = Array((app.trainer.plan?.versions ?? []).reversed())
        let hidesChanges: (TrainerVersion) -> Bool = { app.trainer.visibleChanges($0.changes).count < $0.changes.count }
        let stored = versions.first { $0.number == selected } ?? versions.first
        let current = stored.map(app.trainer.visibleVersion)
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                if let current {
                    VStack(alignment: .leading, spacing: DSSpacing.s2) {
                        HStack(alignment: .lastTextBaseline) {
                            Text(T.count(current)).font(BrandFonts.number(TrainerChangesConstants.countSize)).foregroundStyle(BrandColors.text)
                            Spacer(minLength: DSSpacing.s2)
                            VStack(alignment: .trailing, spacing: DSSpacing.s1) {
                                Text(T.countCaption(current))
                                Text(TrainerPlanPageText.version(current))
                            }
                            .font(.footnote)
                            .foregroundStyle(BrandColors.dim)
                            .multilineTextAlignment(.trailing)
                        }
                        .accessibilityElement(children: .combine)
                        DSAnswerHeadline(primary: T.headline(current, plan: app.trainer.plan), secondary: current.summary, level: .subpage)
                        if case .request(let request) = current.trigger, !request.text.isEmpty {
                            Text(request.text)
                                .font(.footnote.italic())
                                .foregroundStyle(BrandColors.text)
                                .padding(.leading, DSSpacing.s3)
                                .overlay(alignment: .leading) { Rectangle().fill(BrandColors.line).frame(width: TrainerChangesConstants.quoteBar) }
                        }
                    }
                    if current.changes.isEmpty {
                        Text(stored.map(hidesChanges) == true ? TrainerVisibleWeekText.hiddenChanges : TrainerText.noChanges).font(.footnote).foregroundStyle(BrandColors.dim)
                    } else {
                        DSLaneGroup {
                            ForEach(Array(current.changes.enumerated()), id: \.offset) { _, change in
                                TrainerChangeRow(change: change)
                            }
                        }
                    }
                }
                if versions.count > 1 {
                    DSLaneGroup(title: TrainerText.versionsTitle) {
                        ForEach(showsAllVersions ? versions : Array(versions.prefix(TrainerChangesConstants.visibleVersions)), id: \.number) { version in
                            Button { selected = version.number } label: {
                                DSLane(
                                    title: T.versionLine(version, plan: app.trainer.plan),
                                    dimmed: version.number != current?.number,
                                    showsChevron: version.number != current?.number
                                ) {
                                    if version.number == versions.first?.number {
                                        Text(TrainerText.currentVersion).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.accent)
                                    }
                                }
                            }
                            .buttonStyle(.cardLink)
                        }
                        if !showsAllVersions && versions.count > TrainerChangesConstants.visibleVersions {
                            Button { showsAllVersions = true } label: {
                                DSLane(title: T.olderVersions(versions.count - TrainerChangesConstants.visibleVersions), dimmed: true) {
                                    Image(systemName: TrainerChangesConstants.expandIcon).font(.caption.weight(.semibold)).foregroundStyle(BrandColors.dim)
                                }
                            }
                            .buttonStyle(.cardLink)
                        }
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(TrainerText.changesTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { app.trainer.markSeen() }
    }
}

struct TrainerChangeRow: View {
    let change: TrainerChange

    var body: some View {
        DSLane(title: change.title, detail: change.reason) {
            if let after = change.after {
                (beforeText + Text(after).fontWeight(.semibold).foregroundStyle(BrandColors.text))
                    .font(.footnote)
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var beforeText: Text {
        guard let before = change.before else {
            return Text(TrainerConstants.style(for: change.kind).symbol + TrainerChangesConstants.space).foregroundStyle(BrandColors.dim)
        }
        return Text(before + TrainerChangesConstants.arrow).foregroundStyle(BrandColors.dim)
    }
}
