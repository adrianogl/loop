import FITReader
import SwiftUI

struct CourseMarksView: View {
    @Environment(AppModel.self) private var app
    @Bindable var model: CourseEditorModel
    let onClose: () -> Void
    @State private var kind = CourseMarkKind.water
    @FocusState private var isTyping: Bool

    var body: some View {
        Group {
            if case .appOnly(let course) = model.saved {
                TrainerPlanPageFrame(title: CourseEditorText.marksTitle) {
                    CourseSaveFailureView(course: course, bindings: CourseResolver.bindingLabels(course, library: app.trainer.courseLibrary)) { model.close() }
                }
            } else {
                CourseEditorFrame(isTyping: isTyping) { map } panel: { panel }
                    .scrollDismissesKeyboard(.interactively)
            }
        }
        .navigationTitle(CourseEditorText.marksTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(model.isLocked)
        .modifier(CourseSketchMenu(model: model, onClose: onClose))
        .task { await model.loadCrossings() }
        .onChange(of: model.phase) { _, phase in if phase == .closed { onClose() } }
    }

    private var map: some View {
        CourseEditorMap(model: model, marks: model.marks, label: CourseMarkText.mapLabel) { point, metersPerPoint in
            model.toggleMark(kind: kind, near: point, reach: metersPerPoint * CourseMarksConstants.tapReachPoints)
        }
        .overlay(alignment: .topTrailing) {
            CourseEditorTools {
                tool(CourseMarkText.water, kind: .water)
                tool(CourseMarkText.crossing, kind: .crossing)
            }
        }
        .sensoryFeedback(.selection, trigger: model.marks.map(\.id)) { _, _ in model.crossingState != .loading }
    }

    private func tool(_ title: String, kind: CourseMarkKind) -> some View {
        Button(title) { self.kind = kind }
            .buttonStyle(CourseEditorToolStyle(tone: self.kind == kind ? .chosen : .plain))
            .accessibilityAddTraits(self.kind == kind ? .isSelected : [])
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            CourseEditorSummary(model: model, marks: model.markPositions)
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                marks
                Text(CourseMarkText.hint)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            DSLaneGroup {
                CourseNameLane(name: $model.name).focused($isTyping)
                CourseBindingLane(binding: $model.binding, types: app.trainer.planCourseTypes)
            }
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                if let notice = CourseMarkText.saveNotice(model.marks, state: model.crossingState), !model.isLocked {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button(model.isSaving ? CourseSaveText.saving : CourseMarkText.save) { save() }
                    .buttonStyle(.ds(.primary))
                    .disabled(model.isLocked || !CourseSave.isNamed(model.name))
                CourseSketchButton(model: model, onClose: onClose)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .disabled(model.isLocked)
    }

    private var marks: some View {
        VStack(alignment: .leading, spacing: 0) {
            CourseMarkLane(
                kind: .crossing, value: CourseMarkText.crossings(model.marks, state: model.crossingState, hasChanged: model.hasChangedCrossings),
                note: CourseMarkText.credit, showsLine: false
            )
            if let notice = CourseMarkText.notice(model.crossingState) {
                DSStatusLine(
                    tone: .attention, text: notice, actionTitle: model.crossingState == .done(.failed) ? CourseText.retry : nil,
                    action: { Task { await model.loadCrossings(retrying: true) } }
                )
                .padding(.bottom, DSSpacing.s2)
            }
            CourseMarkLane(kind: .water, value: CourseMarkText.water(model.drawnPositions))
        }
        .padding(.vertical, -DSLaneConstants.verticalPadding)
        .brandCard()
    }

    private func save() {
        isTyping = false
        Task { _ = await model.save(name: model.name, binding: model.binding) }
    }
}
