import GarminAPI

struct CourseStore: CourseStoring {
    let app: AppModel

    func store(_ course: SavedCourse, binding: CourseWorkoutType?) async -> CourseSaveResult {
        let result = await CourseSave.save(course, create: create)
        app.trainer.addSavedCourse(result.course, binding: binding)
        return result
    }

    private var create: CourseCreate? {
        guard let client = app.garminAccount.client else { return nil }
        return { name, points in try await GarminCourses.create(client: client, name: name, points: points) }
    }
}
