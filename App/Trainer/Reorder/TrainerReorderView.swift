import Insights
import SwiftUI
import LoopCore

struct TrainerReorderView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dsCloseModal) private var closeModal
    var start: TrainerReorderStart?
    @State private var initial: TrainerReorderDraft?
    @State private var draft: TrainerReorderDraft?
    @State private var restored: TrainerReorderDraft?
    @State private var showsReview = false
    @State private var target: Day?

    private typealias T = TrainerReorderText
    private typealias C = TrainerReorderConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        content.sensoryFeedback(.selection, trigger: target) { _, new in new != nil }
    }

    private var content: some View {
        DSModalStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    Text(start == nil ? T.support : T.suggestionSupport).font(.subheadline).foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                    if let draft {
                        if draft == initial, let restored { restoreRow(restored) }
                        week(draft)
                        status(draft)
                        outside(draft)
                    } else {
                        Text(T.noDays).font(.subheadline).foregroundStyle(BrandColors.dim)
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.vertical, DSSpacing.s2)
            }
            .background(BrandBackground())
            .navigationTitle(T.title)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                if draft != nil {
                    Button(T.review) { showsReview = true }
                        .buttonStyle(.ds(.primary))
                        .disabled(draft == initial)
                        .padding(.horizontal, BrandConstants.screenPadding)
                        .padding(.vertical, DSSpacing.s2)
                        .background(BrandBackground())
                }
            }
            .dsModalCancel(start == nil ? T.cancel : T.back)
            .toolbar {
                if draft != initial {
                    ToolbarItem(placement: .primaryAction) { Button(T.undo) { draft = initial } }
                }
            }
            .navigationDestination(isPresented: $showsReview) {
                if let draft, let initial {
                    TrainerReorderReviewView(draft: draft, initial: initial) { closeModal() }
                }
            }
        }
        .onAppear {
            guard initial == nil else { return }
            initial = model.reorderDraft(allowsNoDays: start?.isDone == true)
            draft = initial
            restored = initial.flatMap(model.restoredReorder)
            switch start {
            case .missed(let fit): draft?.place(.planned(fit.workout.day), on: fit.target)
            case .done(let choice): draft = initial.flatMap { model.doneSwap(on: choice.day, choice: choice.choice, draft: $0)?.draft }
            case nil: break
            }
        }
    }

    private func restoreRow(_ restored: TrainerReorderDraft) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
            Text(T.alteredWeek).font(.footnote).foregroundStyle(BrandColors.dim)
            Spacer(minLength: DSSpacing.s2)
            Button { draft = restored } label: { Label(T.restore, systemImage: C.restoreSymbol) }
                .buttonStyle(.ds(.text))
                .fixedSize()
        }
    }

    private func week(_ draft: TrainerReorderDraft) -> some View {
        let warnings = model.reorderWarnings(draft)
        let flagged = Set(warnings.flatMap { [$0.first, $0.second] })
        return DSLaneGroup {
            ForEach(0..<TrainerAdjustConstants.daysPerWeek, id: \.self) { offset in
                let day = draft.week.adding(days: offset)
                row(day, draft: draft, flagged: flagged.contains(day))
            }
        }
    }

    @ViewBuilder
    private func row(_ day: Day, draft: TrainerReorderDraft, flagged: Bool) -> some View {
        let editable = draft.days.contains(day)
        let highlighted = target == day
        let source = draft.slots[day]
        let changed = editable && initial.map { TrainerReorderChange.changed(day, from: $0, to: draft) } == true
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
            Text(T.shortDay(day))
                .font(.subheadline.weight(day == draft.today ? .bold : .regular))
                .foregroundStyle(day == draft.today ? BrandColors.accent : BrandColors.dim)
                .frame(width: C.dayColumnWidth, alignment: .leading)
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                if editable {
                    slot(day, draft: draft, source: source, changed: changed, flagged: flagged)
                } else {
                    fixed(day, draft: draft)
                }
                let strength = draft.strength(on: day)
                if !strength.isEmpty {
                    HStack(spacing: DSSpacing.s2) {
                        ForEach(strength) { strengthChip($0, draft: draft) }
                    }
                }
            }
            Spacer(minLength: DSSpacing.s2)
            if editable, source != nil {
                Image(systemName: C.gripSymbol).foregroundStyle(BrandColors.dim).accessibilityHidden(true)
            }
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, DSSpacing.s2)
        .frame(minHeight: C.rowMinHeight)
        .background(changed ? BrandColors.track : Color.clear, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous).strokeBorder(BrandColors.text, lineWidth: C.dropHighlightWidth)
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .opacity(editable || day >= draft.today ? 1 : C.pastOpacity)
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { items, _ in
            drop(items, on: day)
        } isTargeted: { inside in
            target = inside ? day : (target == day ? nil : target)
        }
    }

    @ViewBuilder
    private func slot(_ day: Day, draft: TrainerReorderDraft, source: TrainerReorderSource?, changed: Bool, flagged: Bool) -> some View {
        if let workout = draft.workout(on: day), let source {
            let tags = [source.day != day ? T.origin(source.day) : nil, changed ? C.changedTag : nil].compactMap { $0 }
            (Text(flagged ? T.flagMark : "").foregroundStyle(BrandColors.attentionText)
                + Text(TrainerText.displayTitle(workout)).foregroundStyle(BrandColors.text)
                + Text(tags.isEmpty ? "" : C.tagSeparator + tags.joined(separator: C.tagSeparator)).font(.caption).foregroundStyle(BrandColors.dim))
                .font(.subheadline.weight(C.hardKinds.contains(workout.kind) ? .semibold : .regular))
                .draggable(TrainerReorderItem.workout(source).payload) {
                    Text(TrainerText.displayTitle(workout)).font(.subheadline.weight(.semibold)).padding(DSSpacing.s3)
                        .background(BrandColors.card, in: RoundedRectangle(cornerRadius: DSRadius.medium))
                }
                .contextMenu { workoutMenu(source, draft: draft) }
        } else {
            Text(T.rest).font(.subheadline).foregroundStyle(BrandColors.dim)
        }
    }

    private func fixed(_ day: Day, draft: TrainerReorderDraft) -> some View {
        let row = TrainerReorderChange.fixed(day, draft: draft, planned: model.plan?.workouts.first { $0.day == day }, done: model.doneDays.contains(day))
        return (Text(row.title) + Text(row.tag.map { C.tagSeparator + $0 } ?? "").font(.caption))
            .font(.subheadline)
            .foregroundStyle(BrandColors.dim)
    }

    @ViewBuilder
    private func workoutMenu(_ source: TrainerReorderSource, draft: TrainerReorderDraft) -> some View {
        Menu(T.moveTo) {
            ForEach(draft.days.filter { $0 != draft.slot(of: source) }, id: \.self) { day in
                Button(T.moveOption(day)) { self.draft?.place(source, on: day) }
            }
        }
        if draft.slot(of: source) != nil {
            Button(T.removeFromWeek, systemImage: C.traySymbol) { self.draft?.remove(source) }
        }
    }

    private func strengthChip(_ item: TrainerReorderStrength, draft: TrainerReorderDraft) -> some View {
        Text(T.strengthTitle(item.session.name, minutes: item.session.minutes))
            .font(.caption)
            .foregroundStyle(BrandColors.dim)
            .padding(.horizontal, DSSpacing.s2)
            .padding(.vertical, DSSpacing.s1)
            .overlay(Capsule().strokeBorder(BrandColors.line, lineWidth: 1))
            .draggable(TrainerReorderItem.strength(item.id).payload)
            .contextMenu {
                Menu(T.moveTo) {
                    ForEach(draft.strengthDays.filter { $0 != item.day }, id: \.self) { day in
                        Button(T.moveOption(day)) { self.draft?.placeStrength(item.id, on: day) }
                    }
                }
                if item.day != nil {
                    Button(T.removeFromWeek, systemImage: C.traySymbol) { self.draft?.placeStrength(item.id, on: nil) }
                }
            }
    }

    @ViewBuilder
    private func status(_ draft: TrainerReorderDraft) -> some View {
        let warnings = model.reorderWarnings(draft)
        if warnings.isEmpty {
            if draft != initial {
                Text(T.cleanLine).font(.footnote).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                ForEach(warnings) { warning in
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        (Text(T.flagMark + warning.title + ". ").fontWeight(.semibold).foregroundStyle(BrandColors.attentionText)
                            + Text(warning.text).foregroundStyle(BrandColors.text))
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                        if let fix = warning.fix {
                            Button(fix.label) { self.draft?.place(fix.source, on: fix.target) }
                                .buttonStyle(.ds(.text))
                        }
                    }
                }
                Text(T.warningFootnote).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
    }

    private func outside(_ draft: TrainerReorderDraft) -> some View {
        let strength = draft.strengthOutside
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSSectionTitle(T.outside)
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if draft.tray.isEmpty && strength.isEmpty {
                    Text(T.emptyOutside).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                ForEach(draft.tray, id: \.self) { source in
                    if let workout = draft.workouts[source] { trayTile(workout, source: source, draft: draft) }
                }
                if !strength.isEmpty {
                    DSFlowLayout(spacing: DSSpacing.s2) {
                        ForEach(strength) { strengthChip($0, draft: draft) }
                    }
                }
                Text(draft.tray.contains(where: draft.missed.contains) ? T.missedNote : T.outsideNote)
                    .font(.caption).foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: DSRadius.card).stroke(
                target == draft.week.adding(days: -1) ? BrandColors.text : BrandColors.line,
                style: StrokeStyle(lineWidth: C.trayLineWidth, dash: C.trayDash)
            ))
            .dropDestination(for: String.self) { items, _ in
                dropOutside(items)
            } isTargeted: { inside in
                let tray = draft.week.adding(days: -1)
                target = inside ? tray : (target == tray ? nil : target)
            }
        }
    }

    private func trayTile(_ workout: TrainerWorkout, source: TrainerReorderSource, draft: TrainerReorderDraft) -> some View {
        let detail = draft.missed.contains(source) ? T.missed(workout.day) : T.origin(workout.day)
        return HStack(spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: 0) {
                Text(TrainerText.displayTitle(workout)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Spacer(minLength: DSSpacing.s2)
            Image(systemName: C.gripSymbol).foregroundStyle(BrandColors.dim).accessibilityHidden(true)
        }
        .frame(minHeight: C.rowMinHeight)
        .contentShape(Rectangle())
        .draggable(TrainerReorderItem.workout(source).payload)
        .contextMenu { workoutMenu(source, draft: draft) }
    }

    private func drop(_ items: [String], on day: Day) -> Bool {
        guard let item = items.first.flatMap(TrainerReorderItem.init(payload:)) else { return false }
        switch item {
        case .workout(let source):
            guard draft?.days.contains(day) == true else { return false }
            draft?.place(source, on: day)
        case .strength(let id):
            guard draft?.strengthDays.contains(day) == true else { return false }
            draft?.placeStrength(id, on: day)
        }
        target = nil
        return true
    }

    private func dropOutside(_ items: [String]) -> Bool {
        guard let item = items.first.flatMap(TrainerReorderItem.init(payload:)) else { return false }
        switch item {
        case .workout(let source): draft?.remove(source)
        case .strength(let id): draft?.placeStrength(id, on: nil)
        }
        target = nil
        return true
    }
}
