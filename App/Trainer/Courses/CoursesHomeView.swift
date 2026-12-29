import SwiftUI

struct CoursesHomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            CourseListView()
        }
        .rootCornersClearance()
        .task { if !app.trainer.isLoaded { await app.trainer.load() } }
    }
}
