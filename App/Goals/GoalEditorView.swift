import Storage
import SwiftData
import SwiftUI
import LoopCore

struct GoalEditorView: View {
    let goalId: UUID?
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft = GoalDraft()
    @State private var loaded = false
    @State private var error: String?
    @State private var confirmsDelete = false

    private typealias C = GoalsConstants

    private var goal: GoalRecord? {
        guard let goalId else { return nil }
        var descriptor = FetchDescriptor<GoalRecord>(predicate: #Predicate { $0.id == goalId })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                if goalId == nil {
                    DSLaneGroup(title: C.kindLabel, first: true) {
                        DSSegmentBar(options: C.kindOptions, selection: $draft.kind, neutral: true)
                            .padding(.vertical, DSSpacing.s2)
                    }
                    Text(C.kindHints[draft.kind] ?? "").font(.footnote).foregroundStyle(BrandColors.dim)
                }
                fields
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(C.kindScopes[draft.kind] ?? "")
                    if draft.kind == .time { Text(C.derivedHints[draft.targetMode] ?? "") }
                }
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
                if let error { DSStatusLine(tone: .bad, text: error) }
                Button(C.save) { save() }
                    .buttonStyle(.ds(.primary))
                    .padding(.top, DSSpacing.s4)
                if let goal {
                    DSLaneGroup {
                        DSLaneAction(title: goal.archived ? C.unarchive : C.archive) { toggleArchive(goal) }
                        if !confirmsDelete {
                            DSLaneAction(title: C.delete, role: .destructive) { confirmsDelete = true }
                        }
                    }
                    if confirmsDelete {
                        DSInlineConfirm(content: C.deleteConfirmation, onKeep: { confirmsDelete = false }, onConfirm: delete)
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, DSSpacing.s6)
        }
        .dsRevealsInlineConfirm(confirmsDelete)
        .environment(\.locale, WorkoutConstants.locale)
        .background(BrandBackground())
        .navigationTitle(goalId == nil ? C.editorTitleNew : C.editorTitleEdit)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            draft = GoalDraftParser.draft(goal)
        }
    }

    @ViewBuilder
    private var fields: some View {
        switch draft.kind {
        case .time:
            DSLaneGroup(title: C.distanceLabel, first: goalId != nil) {
                DSSegmentBar(options: C.distanceOptions, selection: $draft.distanceKm, neutral: true)
                    .padding(.vertical, DSSpacing.s2)
            }
            DSLaneGroup(title: C.targetLabel) {
                DSSegmentBar(options: C.targetModeOptions, selection: $draft.targetMode, neutral: true)
                    .padding(.vertical, DSSpacing.s2)
                switch draft.targetMode {
                case .time:
                    DSFieldLane(label: C.timeLabel, placeholder: C.timePlaceholder, text: $draft.time, keyboard: .numbersAndPunctuation)
                case .pace:
                    DSFieldLane(label: C.paceLabel, placeholder: C.pacePlaceholder, text: $draft.targetPace, keyboard: .numbersAndPunctuation)
                }
                if let derived = GoalDraftParser.derived(draft) {
                    DSLane(title: draft.targetMode == .time ? C.derivedPaceLabel : C.derivedTimeLabel, value: derived)
                }
                DSLaneToggle(title: C.hasDeadline, isOn: $draft.hasDeadline)
                if draft.hasDeadline {
                    DSLaneDate(title: C.deadlineLabel, selection: $draft.deadline, range: Date.now...)
                }
            }
        case .continuousLong:
            DSLaneGroup(first: goalId != nil) {
                DSFieldLane(label: C.longDistanceLabel, placeholder: C.longDistancePlaceholder, text: $draft.longDistance, keyboard: .decimalPad)
                DSFieldLane(label: C.paceLabel, placeholder: C.pacePlaceholder, text: $draft.pace, keyboard: .numbersAndPunctuation)
            }
        }
    }

    private func save() {
        switch GoalDraftParser.values(draft, today: Day.today()) {
        case .failure(let failure):
            error = GoalDraftParser.message(failure)
        case .success(let values):
            let now = Date.now
            let target = goal ?? {
                let created = GoalRecord(kind: values.kind, distanceKm: values.distanceKm, createdAt: now, updatedAt: now)
                context.insert(created)
                return created
            }()
            GoalDraftParser.apply(values, to: target, now: now)
            commit()
        }
    }

    private func toggleArchive(_ goal: GoalRecord) {
        goal.archived.toggle()
        goal.updatedAt = .now
        commit()
    }

    private func delete() {
        guard let goal else { return }
        let now = Date.now
        goal.deletedAt = now
        goal.updatedAt = now
        commit()
    }

    private func commit() {
        guard (try? context.save()) != nil else { return }
        app.remoteSync.scheduleSync()
        dismiss()
    }
}
