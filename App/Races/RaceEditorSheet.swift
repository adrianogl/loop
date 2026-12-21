import GarminAPI
import Storage
import SwiftUI
import LoopCore
import UniformTypeIdentifiers

struct RaceEditorSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let raceId: UUID?
    var prefill: GarminRaceEvent?
    @State private var model: RaceEditorModel?
    @State private var importsGPX = false
    @State private var picksCourse = false
    @State private var confirmsDelete = false
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(RacesConstants.cancel) { dismiss() }
                }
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
        return Form {
            Section {
                TextField(RacesConstants.fieldName, text: $model.name)
                DatePicker(RacesConstants.fieldDate, selection: $model.date, displayedComponents: .date)
                Toggle(RacesConstants.fieldHasStart, isOn: $model.hasStartTime)
                if model.hasStartTime {
                    DatePicker(RacesConstants.fieldStart, selection: $model.startTime, displayedComponents: .hourAndMinute)
                }
                TextField(RacesConstants.fieldCity, text: $model.city)
            }
            Section(RacesConstants.fieldDistance) {
                Picker(RacesConstants.fieldDistance, selection: $model.distanceOption) {
                    ForEach(RaceDistanceOption.allCases) { option in
                        Text(RacesConstants.distanceTitles[option] ?? "").tag(option)
                    }
                }
                .pickerStyle(.segmented)
                if model.distanceOption == .other {
                    TextField(RacesConstants.fieldCustomKm, text: $model.customKm)
                        .keyboardType(.decimalPad)
                }
            }
            Section {
                TextField(RacesConstants.fieldGoal, text: $model.goalText)
                    .keyboardType(.numbersAndPunctuation)
                if let assessment = model.assessment {
                    Text(String(format: RacesConstants.targetPaceFormat, assessment.targetPaceText))
                        .font(.footnote)
                    if assessment.referenceSeconds > 0, let goal = model.goalSeconds {
                        Text(String(
                            format: RacesConstants.currentPredictionFormat,
                            TodayText.goalClock(assessment.referenceSeconds),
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
            }
            .task(id: model.evaluationKey) {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                await model.evaluate()
            }
            Section(RacesConstants.fieldPriority) {
                Picker(RacesConstants.fieldPriority, selection: $model.priority) {
                    ForEach(RacePriority.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section {
                if app.garminAccount.isSignedIn {
                    Button(RacesConstants.courseImport) { picksCourse = true }
                }
                Button(model.gpxData == nil ? RacesConstants.gpxImport : RacesConstants.gpxReplace) { importsGPX = true }
                if let summary = model.gpxSummary {
                    Text(summary).font(.footnote).foregroundStyle(BrandColors.dim)
                    Button(RacesConstants.gpxRemove, role: .destructive) { model.removeGPX() }
                }
                if let error = model.gpxError {
                    Text(RacesConstants.dangerMark + error).font(.footnote).foregroundStyle(BrandColors.danger)
                }
            }
            if let saveError {
                Text(RacesConstants.dangerMark + saveError).foregroundStyle(BrandColors.danger)
            }
            if !model.isNew {
                Section {
                    Button(RacesConstants.dangerMark + RacesConstants.delete, role: .destructive) { confirmsDelete = true }
                }
            }
        }
        .environment(\.locale, WorkoutConstants.locale)
        .tint(BrandColors.accent)
        .fileImporter(isPresented: $importsGPX, allowedContentTypes: [UTType(filenameExtension: "gpx") ?? .xml, .xml]) { result in
            if case .success(let url) = result { model.importGPX(from: url) }
        }
        .sheet(isPresented: $picksCourse) {
            CoursePickerSheet(client: app.garminAccount.client) { data in model.importGPX(data: data) }
        }
        .confirmationDialog(RacesConstants.deleteConfirm, isPresented: $confirmsDelete) {
            Button(RacesConstants.delete, role: .destructive) {
                try? model.delete()
                dismiss()
            }
        }
    }

    private func color(_ assessment: EditorAssessment) -> Color {
        switch assessment.level {
        case .easy: BrandColors.accent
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
