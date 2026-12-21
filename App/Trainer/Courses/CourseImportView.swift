import GarminAPI
import SwiftUI

struct CourseImportView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var courses: [GarminCourseSummary]?
    @State private var failed = false
    @State private var picked: GarminCourseSummary?
    @State private var name = ""
    @State private var adding = false
    @State private var addFailed = false

    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanPageFrame(title: CourseText.importTitle) {
            content
            if addFailed {
                DSStatusLine(tone: .bad, text: CourseText.importFailed)
            }
        }
        .task { await load() }
        .sheet(item: $picked) { course in
            nicknameSheet(course)
        }
    }

    @ViewBuilder
    private var content: some View {
        if app.garminAccount.client == nil {
            DSStatusLine(tone: .attention, text: CourseText.importNoAccount)
        } else if failed {
            DSStatusLine(tone: .bad, text: CourseText.importFailed, actionTitle: CourseText.retry) {
                failed = false
                Task { await load() }
            }
        } else if let courses {
            let added = Set(model.courseLibrary.courses.compactMap(\.garminCourseId))
            let available = courses.filter { !added.contains($0.id) }
            if !available.isEmpty {
                DSLaneGroup(title: CourseText.importGroup, first: true) {
                    ForEach(available) { course in
                        Button {
                            name = course.name
                            picked = course
                        } label: {
                            DSLane(title: course.name, detail: CourseText.garminSummary(meters: course.meters, gain: course.elevationGain)) {
                                Text(CourseText.add).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                            }
                            .frame(minHeight: DSLaneConstants.minHeight)
                        }
                        .buttonStyle(.plain)
                        .disabled(adding)
                    }
                }
            }
            if available.isEmpty {
                Text(CourseText.importEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        } else {
            BrandLoader(size: .mini).frame(maxWidth: .infinity)
        }
    }

    private func nicknameSheet(_ course: GarminCourseSummary) -> some View {
        NavigationStack {
            TrainerPlanPageFrame(title: CourseText.nicknameSheetTitle) {
                Text(CourseText.garminSummary(meters: course.meters, gain: course.elevationGain)).font(.footnote).foregroundStyle(BrandColors.dim)
                DSLaneGroup {
                    DSFieldLane(placeholder: CourseText.nicknameLabel, text: $name)
                }
                Button(CourseText.add) {
                    picked = nil
                    Task { await add(course) }
                }
                .buttonStyle(.ds(.primary))
                .disabled(adding)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(CourseText.cancel) { picked = nil } }
            }
        }
        .presentationDetents([.medium])
    }

    private func load() async {
        guard let client = app.garminAccount.client, courses == nil else { return }
        do {
            let list = try await GarminCourses.list(client: client)
            await model.joinAppOnlyCourses(client: client, summaries: list)
            courses = list
        } catch {
            failed = true
        }
    }

    private func add(_ summary: GarminCourseSummary) async {
        guard let client = app.garminAccount.client else { return }
        adding = true
        addFailed = false
        defer { adding = false }
        let nickname = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await model.addGarminCourse(summary, name: nickname.isEmpty ? summary.name : nickname, client: client)
            dismiss()
        } catch {
            addFailed = true
        }
    }
}
