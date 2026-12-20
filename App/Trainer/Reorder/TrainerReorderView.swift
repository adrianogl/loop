import Insights
import SwiftUI
import LoopCore

struct TrainerReorderView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var initial: TrainerReorderDraft?
    @State private var draft: TrainerReorderDraft?
    @State private var showsReview = false
    @State private var target: Day?

    private typealias T = TrainerReorderText
    private typealias C = TrainerReorderConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        content.sensoryFeedback(.selection, trigger: target) { _, new in new != nil }
    }

    private var content: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DSSpacing.s4) {
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        Text(T.title).font(.title.bold()).foregroundStyle(BrandColors.text)
                        Text(T.support).font(.subheadline).foregroundStyle(BrandColors.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let draft {
                        week(draft)
                        status(draft)
                        outside(draft)
                    } else {
                        DSNotice(tone: .info, text: T.noDays)
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.vertical, DSSpacing.s2)
            }
            .background(BrandBackground())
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(T.cancel) { dismiss() } }
                if draft != initial {
                    ToolbarItem(placement: .primaryAction) { Button(T.undoAll) { draft = initial } }
                }
            }
            .navigationDestination(isPresented: $showsReview) {
                if let draft, let initial {
                    TrainerReorderReviewView(draft: draft, initial: initial) { dismiss() }
                }
            }
        }
        .onAppear {
            guard initial == nil else { return }
            initial = model.reorderDraft()
            draft = initial
        }
    }

    private func week(_ draft: TrainerReorderDraft) -> some View {
        let warnings = model.reorderWarnings(draft)
        let flagged = Set(warnings.flatMap { [$0.first, $0.second] })
        return VStack(spacing: 0) {
            ForEach(Array((0..<TrainerAdjustConstants.daysPerWeek).enumerated()), id: \.offset) { index, offset in
                let day = draft.week.adding(days: offset)
                if index > 0 { Divider().overlay(BrandColors.line) }
                row(day, draft: draft, flagged: flagged.contains(day), warning: warnings.first { $0.first == day })
            }
        }
        .brandCard()
    }

    @ViewBuilder
    private func row(_ day: Day, draft: TrainerReorderDraft, flagged: Bool, warning: TrainerReorderWarning?) -> some View {
        let editable = draft.days.contains(day)
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(T.shortDay(day)).font(.subheadline.bold())
                        .foregroundStyle(day == draft.today ? BrandColors.accent : BrandColors.text)
                    Text(day == draft.today ? T.today : TrainerText.dayMonth(day)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                .frame(width: C.dayColumnWidth, alignment: .leading)
                if editable {
                    slot(day, draft: draft, flagged: flagged)
                } else {
                    fixed(day, draft: draft)
                }
            }
            ForEach(draft.strength(on: day)) { item in
                strengthChip(item, draft: draft).padding(.leading, C.dayColumnWidth + DSSpacing.s3)
            }
            if let warning {
                Label(warning.title, systemImage: C.warningSymbol)
                    .font(.footnote).foregroundStyle(BrandColors.attentionText)
                    .padding(.leading, C.dayColumnWidth + DSSpacing.s3)
            }
        }
        .padding(.vertical, DSSpacing.s2)
        .opacity(editable || day >= draft.today ? 1 : C.pastOpacity)
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { items, _ in
            drop(items, on: day)
        } isTargeted: { inside in
            target = inside ? day : (target == day ? nil : target)
        }
    }

    @ViewBuilder
    private func slot(_ day: Day, draft: TrainerReorderDraft, flagged: Bool) -> some View {
        let highlighted = target == day
        if let workout = draft.workout(on: day), let source = draft.slots[day] {
            workoutTile(workout, source: source, changed: initial?.slots[day] != source, flagged: flagged, highlighted: highlighted, draft: draft)
        } else {
            Text(T.rest).font(.subheadline).foregroundStyle(BrandColors.dim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DSSpacing.s3)
                .overlay(RoundedRectangle(cornerRadius: DSRadius.medium).stroke(
                    highlighted ? BrandColors.accent : BrandColors.line, style: StrokeStyle(lineWidth: C.trayLineWidth, dash: C.trayDash)
                ))
        }
    }

    private func fixed(_ day: Day, draft: TrainerReorderDraft) -> some View {
        let workout = model.plan?.workouts.first { $0.day == day }
        let done = model.doneDays.contains(day)
        return HStack {
            Text(workout.map { draft.missed.contains(day) && draft.slot(of: day) != nil ? T.rest : $0.title } ?? T.rest)
                .font(.subheadline).foregroundStyle(done ? BrandColors.text : BrandColors.dim)
            Spacer()
            if done {
                Label(T.done, systemImage: C.doneSymbol).font(.caption).foregroundStyle(BrandColors.accent)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func workoutTile(
        _ workout: TrainerWorkout, source: Day, changed: Bool, flagged: Bool, highlighted: Bool, draft: TrainerReorderDraft
    ) -> some View {
        let hard = C.hardKinds.contains(workout.kind)
        let detail = [hard ? T.hard : T.light, source != workout.day ? T.origin(source) : nil].compactMap { $0 }.joined(separator: " · ")
        let stroke = flagged ? BrandColors.attention : highlighted || changed ? BrandColors.accent : Color.clear
        return HStack(spacing: DSSpacing.s3) {
            RoundedRectangle(cornerRadius: C.kindBarWidth / 2)
                .fill(hard ? BrandColors.race : BrandColors.zone(2))
                .frame(width: C.kindBarWidth, height: C.kindBarHeight)
            VStack(alignment: .leading, spacing: 0) {
                Text(workout.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Spacer(minLength: DSSpacing.s2)
            if changed {
                Text(C.changedTag).font(.caption2.weight(.semibold)).foregroundStyle(BrandColors.onAccent)
                    .padding(.horizontal, DSSpacing.s2).padding(.vertical, 2)
                    .background(BrandColors.accentFill, in: RoundedRectangle(cornerRadius: DSRadius.small))
            }
            Image(systemName: C.gripSymbol).foregroundStyle(BrandColors.dim).accessibilityHidden(true)
        }
        .padding(DSSpacing.s3)
        .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.medium))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.medium).stroke(stroke, lineWidth: C.dropHighlightWidth))
        .draggable(TrainerReorderItem.workout(source).payload) {
            Text(workout.title).font(.subheadline.weight(.semibold)).padding(DSSpacing.s3)
                .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.medium))
        }
        .contextMenu { workoutMenu(source, draft: draft) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func workoutMenu(_ source: Day, draft: TrainerReorderDraft) -> some View {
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
        HStack(spacing: DSSpacing.s2) {
            Text(T.strengthTitle(item.session.name, minutes: item.session.minutes))
            Image(systemName: C.gripSymbol).font(.caption).accessibilityHidden(true)
        }
        .font(.footnote)
        .foregroundStyle(BrandColors.strength)
        .padding(.horizontal, DSSpacing.s3).padding(.vertical, DSSpacing.s2)
        .background(BrandColors.strengthGlow, in: RoundedRectangle(cornerRadius: DSRadius.control))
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
            if draft != initial { DSNotice(tone: .success, text: T.clean) }
        } else {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                ForEach(warnings) { warning in
                    VStack(alignment: .leading, spacing: DSSpacing.s2) {
                        (Text(warning.title + ". ").bold().foregroundColor(BrandColors.attentionText) + Text(warning.text))
                            .font(.subheadline).foregroundStyle(BrandColors.text)
                            .fixedSize(horizontal: false, vertical: true)
                        if let fix = warning.fix {
                            Button(fix.label) { self.draft?.place(fix.source, on: fix.target) }
                                .buttonStyle(.ds(.secondary))
                        }
                    }
                }
                Text(T.warningFootnote).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandColors.attention.opacity(C.warningOpacity), in: RoundedRectangle(cornerRadius: DSRadius.card))
        }
    }

    private func outside(_ draft: TrainerReorderDraft) -> some View {
        let workouts = draft.trayWorkouts()
        let strength = draft.strengthOutside
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSCardLabel(T.outside)
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                if workouts.isEmpty && strength.isEmpty {
                    Text(T.emptyOutside).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                ForEach(workouts) { workout in
                    trayTile(workout, draft: draft)
                }
                if !strength.isEmpty {
                    DSFlowLayout(spacing: DSSpacing.s2) {
                        ForEach(strength) { strengthChip($0, draft: draft) }
                    }
                }
                Text(workouts.contains { draft.missed.contains($0.day) } ? T.missedNote : T.outsideNote)
                    .font(.caption).foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(BrandConstants.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: DSRadius.card).stroke(
                target == draft.week.adding(days: -1) ? BrandColors.accent : BrandColors.line,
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

    private func trayTile(_ workout: TrainerWorkout, draft: TrainerReorderDraft) -> some View {
        let hard = C.hardKinds.contains(workout.kind)
        let detail = draft.missed.contains(workout.day) ? T.missed(workout.day) : T.origin(workout.day)
        return HStack(spacing: DSSpacing.s3) {
            RoundedRectangle(cornerRadius: C.kindBarWidth / 2)
                .fill(hard ? BrandColors.race : BrandColors.zone(2))
                .frame(width: C.kindBarWidth, height: C.kindBarHeight)
            VStack(alignment: .leading, spacing: 0) {
                Text(workout.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Spacer(minLength: DSSpacing.s2)
            Image(systemName: C.gripSymbol).foregroundStyle(BrandColors.dim).accessibilityHidden(true)
        }
        .padding(DSSpacing.s3)
        .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.medium))
        .draggable(TrainerReorderItem.workout(workout.day).payload)
        .contextMenu { workoutMenu(workout.day, draft: draft) }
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
