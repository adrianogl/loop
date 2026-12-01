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
        ScrollView {
            VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
                content
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
        }
        .background(BrandBackground())
        .navigationTitle(CourseText.importTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .alert(CourseText.nicknameLabel, isPresented: Binding(get: { picked != nil }, set: { if !$0 { picked = nil } })) {
            TextField(CourseText.nicknameLabel, text: $name)
            Button(CourseText.add) { if let picked { Task { await add(picked) } } }
            Button(CourseText.cancel, role: .cancel) {}
        }
        .alert(CourseText.importFailed, isPresented: $addFailed) {
            Button(CourseText.cancel, role: .cancel) {}
        }
    }

    @ViewBuilder
    private var content: some View {
        if app.garminAccount.client == nil {
            Text(CourseText.importNoAccount).font(.footnote).foregroundStyle(BrandColors.dim)
        } else if failed {
            Text(CourseText.importFailed).font(.footnote).foregroundStyle(BrandColors.dim)
        } else if let courses {
            let added = Set(model.courseLibrary.courses.compactMap(\.garminCourseId))
            let available = courses.filter { !added.contains($0.id) }
            if available.isEmpty {
                Text(CourseText.importEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(available.enumerated()), id: \.element.id) { index, course in
                        Button {
                            name = course.name
                            picked = course
                        } label: {
                            TrainerPlanRow(title: course.name, showsDivider: index > 0) {
                                Text(CourseText.garminSummary(meters: course.meters, gain: course.elevationGain))
                                    .font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                                Image(systemName: "plus.circle.fill").foregroundStyle(BrandColors.accent)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(adding)
                    }
                }
                .brandCard()
            }
        } else {
            ProgressView().frame(maxWidth: .infinity)
        }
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
