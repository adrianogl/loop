import GarminAPI
import Storage
import SwiftUI
import LoopCore
import UniformTypeIdentifiers
import WorkoutAnalysis

struct RaceEditorSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let raceId: UUID?
    var prefill: GarminRaceEvent?
    @State private var model: RaceEditorModel?
    @State private var importsGPX = false
    @State private var picksCourse = false
    @State private var picksStravaRoute = false
    @State private var confirmsDelete = false
    @State private var saveError: String?

    var body: some View {
        DSModalStack {
            Group {
                if let model, model.isLoaded {
                    form(model)
                } else {
                    BrandLoader(size: .regular)
                }
            }
            .scrollContentBackground(.hidden)
            .background(BrandBackground())
            .navigationTitle(raceId == nil ? RacesConstants.editorTitleNew : RacesConstants.editorTitleEdit)
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(RacesConstants.cancel)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(RacesConstants.save) { save() }
                        .disabled(model?.canSave != true)
                }
            }
        }
        .task {
            let loaded = RaceEditorModel(container: app.container, raceId: raceId, today: Day.today(), onChange: { app.remoteSync.scheduleSync() })
            await loaded.load()
            if let prefill { await loaded.apply(prefill, client: app.garminAccount.client) }
            model = loaded
        }
    }

    private func form(_ model: RaceEditorModel) -> some View {
        @Bindable var model = model
        return ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSLaneGroup(first: true) {
                    DSFieldLane(placeholder: RacesConstants.fieldName, text: $model.name)
                    DSLaneDate(title: RacesConstants.fieldDate, selection: $model.date)
                    DSLaneToggle(title: RacesConstants.fieldHasStart, isOn: $model.hasStartTime)
                    if model.hasStartTime {
                        DSLaneDate(title: RacesConstants.fieldStart, selection: $model.startTime, components: .hourAndMinute)
                    }
                    DSFieldLane(placeholder: RacesConstants.fieldCity, text: $model.city)
                }
                DSLaneGroup(title: RacesConstants.fieldDistance) {
                    DSSegmentBar(options: RacesConstants.distanceOptions, selection: $model.distanceOption, neutral: true)
                        .padding(.vertical, DSSpacing.s2)
                    if model.distanceOption == .other {
                        DSFieldLane(placeholder: RacesConstants.fieldCustomKm, text: $model.customKm, keyboard: .decimalPad)
                    }
                }
                DSLaneGroup {
                    DSFieldLane(placeholder: RacesConstants.fieldGoal, text: $model.goalText, keyboard: .numbersAndPunctuation)
                }
                if let assessment = model.assessment {
                    VStack(alignment: .leading, spacing: DSSpacing.s1) {
                        Text(String(format: RacesConstants.targetPaceFormat, assessment.targetPaceText))
                            .font(.footnote)
                            .foregroundStyle(BrandColors.text)
                        if assessment.referenceSeconds > 0, let goal = model.goalSeconds {
                            Text(String(
                                format: RacesConstants.currentPredictionFormat,
                                WorkoutFormat.clock(assessment.referenceSeconds),
                                RacesText.signedClock(goal, minus: assessment.referenceSeconds) ?? ""
                            ))
                            .font(.footnote)
                            .foregroundStyle(BrandColors.dim)
                        }
                        Text(mark(assessment) + assessment.sentence)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(color(assessment))
                        if let compared = assessment.comparedText {
                            Text(compared)
                                .font(.caption2)
                                .foregroundStyle(BrandColors.dim)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                DSLaneGroup(title: RacesConstants.fieldPriority) {
                    DSSegmentBar(options: RacesConstants.priorityOptions, selection: $model.priority, neutral: true)
                        .padding(.vertical, DSSpacing.s2)
                }
                DSLaneGroup {
                    if app.garminAccount.isSignedIn {
                        DSLaneAction(title: RacesConstants.courseImport) { picksCourse = true }
                    }
                    if app.strava.isConnected {
                        DSLaneAction(title: RacesConstants.stravaRouteImport) { picksStravaRoute = true }
                    }
                    DSLaneAction(title: model.gpxData == nil ? RacesConstants.gpxImport : RacesConstants.gpxReplace, detail: model.gpxSummary) { importsGPX = true }
                    if model.gpxSummary != nil {
                        DSLaneAction(title: RacesConstants.gpxRemove, role: .destructive) { model.removeGPX() }
                    }
                }
                if let error = model.gpxError {
                    DSStatusLine(tone: .bad, text: error)
                }
                if let saveError {
                    DSStatusLine(tone: .bad, text: saveError)
                }
                if !model.isNew {
                    if confirmsDelete {
                        DSInlineConfirm(content: RacesConstants.deleteConfirmation, onKeep: { confirmsDelete = false }) {
                            try? model.delete()
                            dismiss()
                        }
                    } else {
                        DSLaneGroup {
                            DSLaneAction(title: RacesConstants.delete, role: .destructive) { confirmsDelete = true }
                        }
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, DSSpacing.s6)
        }
        .dsRevealsInlineConfirm(confirmsDelete)
        .task(id: model.evaluationKey) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await model.evaluate()
        }
        .environment(\.locale, WorkoutConstants.locale)
        .tint(BrandColors.accent)
        .fileImporter(isPresented: $importsGPX, allowedContentTypes: [UTType(filenameExtension: "gpx") ?? .xml, .xml]) { result in
            if case .success(let url) = result { model.importGPX(from: url) }
        }
        .dsModal(isPresented: $picksCourse) {
            CoursePickerSheet(client: app.garminAccount.client) { data in model.importGPX(data: data) }
        }
        .dsModal(isPresented: $picksStravaRoute) {
            StravaRouteSheet(client: app.strava.link?()) { data in Task { await model.importCourse(data: data) } }
        }
    }

    private func color(_ assessment: EditorAssessment) -> Color {
        switch assessment.level {
        case .easy: BrandColors.ready
        case .challenging: BrandColors.attentionText
        case .aggressive: BrandColors.danger
        case nil: BrandColors.dim
        }
    }

    private func mark(_ assessment: EditorAssessment) -> String {
        switch assessment.level {
        case .easy: RacesConstants.okMark + " "
        case .challenging: RacesConstants.attentionMark
        case .aggressive: RacesConstants.dangerMark
        case nil: ""
        }
    }

    private func save() {
        do {
            let saved = try model?.save()
            if let prefill, let saved { GarminRaceLinkStore().recordImport(prefill, raceId: saved) }
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
