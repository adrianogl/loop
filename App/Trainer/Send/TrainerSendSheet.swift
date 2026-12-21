import GarminAPI
import MFIT
import SwiftUI
import LoopCore

struct TrainerSendSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var filter: TrainerSendFilter
    @State private var settings: TrainerSendSettings
    @State private var excluded: Set<String> = []
    @State private var sending = false
    @State private var message: String?
    @State private var revision = 0

    private let store = TrainerSendStore()

    init() {
        let settings = TrainerSendStore().settings()
        _settings = State(initialValue: settings)
        _filter = State(initialValue: settings.runFromTrainer ? .both : .strength)
    }

    var body: some View {
        let isApple = app.watchKind == .appleWatch
        let effective = TrainerSendSettings(runFromTrainer: isApple || settings.runFromTrainer, auto: settings.auto, includesMFIT: !isApple && settings.sendsMFIT)
        let program = StrengthProgramStore().load().program
        let weekStart = app.trainer.sendWeekStart
        let items = app.trainer.sendItems(filter, settings: effective)
        let records = store.records()
        let stale = app.trainer.staleSends(filter, items: items, store: store)
        let pending = items.filter { !excluded.contains($0.key) && TrainerSendBuilder.status($0, records: records) != .current }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    let statuses = items.filter { !excluded.contains($0.key) }.map { TrainerSendBuilder.status($0, records: records) }
                    let last = TrainerSendWindow.shownLast(weekStart: weekStart, days: items.map(\.day))
                    HStack(alignment: .lastTextBaseline) {
                        Text("\(pending.count)").font(BrandFonts.number(TrainerSendConstants.countSize)).foregroundStyle(BrandColors.text)
                        Spacer(minLength: DSSpacing.s2)
                        VStack(alignment: .trailing, spacing: DSSpacing.s1) {
                            Text(TrainerSendText.countCaption(pending.count))
                            Text(WeeklyPublishText.cardRange(app.trainer.currentDay, last))
                        }
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                    }
                    .accessibilityElement(children: .combine)
                    DSAnswerHeadline(
                        primary: TrainerSendText.headline(
                            new: statuses.filter { $0 == .new }.count, changed: statuses.filter { $0 == .changed }.count, removed: stale.count,
                            apple: isApple
                        ),
                        secondary: message
                    )
                    DSSegmentBar(options: TrainerSendConstants.filterOptions, selection: $filter)
                    if filter != .strength, !effective.runFromTrainer {
                        Text(TrainerSendText.runFromAdvisory).font(.footnote).foregroundStyle(BrandColors.dim)
                    }
                    DSLaneGroup {
                        ForEach(items) { item in
                            row(item, status: TrainerSendBuilder.status(item, records: records))
                        }
                    }
                    if items.isEmpty {
                        Text(TrainerSendText.empty).font(.footnote).foregroundStyle(BrandColors.dim)
                    }
                    if !stale.isEmpty {
                        Text(TrainerSendText.warningMark + TrainerSendText.removed(stale.count)).font(.footnote).foregroundStyle(BrandColors.attentionText)
                    }
                    Button(buttonTitle(pending.count + stale.count)) {
                        send(pending, stale: stale)
                    }
                    .buttonStyle(.ds(.primary))
                    .disabled(sending || app.trainer.isSendingToGarmin || (!isApple && (app.garminAccount.client == nil || !StrengthPlanEndNotifier.runsOnPhone)) || pending.count + stale.count == 0)
                    Text(isApple ? TrainerSendText.appleOnlyApp : !StrengthPlanEndNotifier.runsOnPhone ? TrainerSendText.phoneOnly : app.garminAccount.client == nil ? TrainerSendText.needsLogin : TrainerSendText.onlyApp)
                        .font(.caption).foregroundStyle(BrandColors.dim)
                    if app.watchKind != .appleWatch {
                        watchSettings(hasProgram: program != nil, mfitCount: items.filter(\.isMFIT).count)
                    }
                }
                .id(revision)
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(isApple ? TrainerSendText.appleTitle : TrainerSendText.title)
            .task {
                guard !isApple, let client = app.garminAccount.client else { return }
                await app.trainer.forgetDeletedOnGarmin(client: client, store: store)
                revision += 1
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(TrainerSendText.close) { dismiss() } }
            }
        }
    }

    private func row(_ item: TrainerSendItem, status: TrainerSendStatus) -> some View {
        let included = !excluded.contains(item.key)
        let statusText = !included ? TrainerSendText.excludedStatus
            : status == .current ? TrainerSendText.currentMark + (app.watchKind == .appleWatch ? TrainerSendText.appleStatusCurrent : TrainerSendText.statusCurrent)
            : TrainerSendText.status(status)
        return Button {
            if included { excluded.insert(item.key) } else { excluded.remove(item.key) }
        } label: {
            DSLane(title: TrainerText.weekdayName(item.day.isoWeekday - 1) + " " + item.title, dimmed: !included) {
                HStack(spacing: DSSpacing.s2) {
                    if item.isMFIT { DSChip(text: TrainerSendText.mfitChip) }
                    Text(statusText)
                        .font(.caption.weight(status == .current || !included ? .regular : .bold))
                        .foregroundStyle(status == .current || !included ? BrandColors.dim : BrandColors.text)
                }
            }
        }
        .buttonStyle(.cardLink)
        .disabled(status == .current)
        .accessibilityAddTraits(included && status != .current ? .isSelected : [])
    }

    private func watchSettings(hasProgram: Bool, mfitCount: Int) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSLaneGroup(title: TrainerSendText.settingsSection) {
                DSLane(title: TrainerSendText.runLane) {
                    Toggle(TrainerSendText.runToggle, isOn: Binding(get: { settings.runFromTrainer }, set: { value in
                        settings.runFromTrainer = value
                        store.save(settings)
                        Task { await app.trainer.checkWatchPending() }
                    }))
                    .labelsHidden()
                    .tint(BrandColors.text)
                    .fixedSize()
                }
                if hasProgram {
                    DSLane(title: TrainerSendText.mfitLane, detail: settings.sendsMFIT ? TrainerSendText.mfitCaption(count: mfitCount) : nil) {
                        Toggle(TrainerSendText.mfitToggle, isOn: Binding(get: { settings.sendsMFIT }, set: { value in
                            settings.includesMFIT = value
                            store.save(settings)
                            Task { await app.trainer.checkWatchPending() }
                        }))
                        .labelsHidden()
                        .tint(BrandColors.text)
                        .fixedSize()
                    }
                }
                Menu {
                    Picker(TrainerSendText.autoLabel, selection: Binding(get: { settings.auto }, set: { value in
                        settings.auto = value
                        store.save(settings)
                    })) {
                        Text(TrainerSendText.autoName(nil)).tag(TrainerSendFilter?.none)
                        ForEach(TrainerSendFilter.allCases) { Text(TrainerSendText.autoName($0)).tag(TrainerSendFilter?.some($0)) }
                    }
                } label: {
                    DSLane(title: TrainerSendText.autoLabel, value: TrainerSendText.autoName(settings.auto).lowercased(), style: .text, showsChevron: true)
                }
                .buttonStyle(.plain)
            }
            Text(TrainerSendText.runIgnoresAdvisory).font(.caption).foregroundStyle(BrandColors.dim)
            if hasProgram {
                Text(TrainerSendText.mfitHint).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Text(TrainerSendText.autoHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .padding(.top, DSSpacing.s3)
    }

    private func buttonTitle(_ count: Int) -> String {
        if sending { return TrainerSendText.sending }
        let done = app.watchKind == .appleWatch ? TrainerSendText.appleUpToDate : TrainerSendText.upToDate
        return count == 0 ? done : TrainerSendText.sendTitle(count)
    }

    private func send(_ items: [TrainerSendItem], stale: [(key: String, record: TrainerSentRecord)]) {
        let client = app.garminAccount.client
        guard app.watchKind == .appleWatch || client != nil else { return }
        sending = true
        Task {
            let outcome: TrainerSendResult?
            if app.watchKind == .appleWatch {
                outcome = await app.trainer.sendToAppleWatch(items, stale: stale)
            } else if let client {
                outcome = await app.trainer.sendToGarmin(items, stale: stale, client: client)
            } else {
                outcome = nil
            }
            guard let result = outcome else {
                sending = false
                return
            }
            var text = String(format: TrainerSendText.resultFormat, result.sent, result.removed)
            if result.failed > 0 {
                text += result.firstError.map { String(format: TrainerSendText.failedReasonFormat, result.failed, $0) }
                    ?? String(format: TrainerSendText.failedFormat, result.failed)
            }
            message = text
            sending = false
            revision += 1
            app.trainer.pulse(success: result.failed == 0)
        }
    }
}
