import Foundation
import Insights
import LoopCore
import Metrics
import Testing
@testable import loop

@Suite struct CourseBindingsTests {
    private let saturday = Day(iso: "2026-12-05")!
    private let tuesday = Day(iso: "2026-12-01")!

    private func course(_ name: String, kind: CourseKind = .loop, meters: Double) -> SavedCourse {
        CourseRouteFixtures.course(name, kind: kind, meters: meters)
    }

    private func workout(_ kind: TrainerDayKind, day: Day, meters: Double) -> TrainerWorkout {
        TrainerWorkout(
            day: day, kind: kind, title: "Treino", totalMeters: meters,
            steps: [TrainerStep(kind: .steady, meters: meters, paceLow: 290, paceHigh: 304)], rationale: "r"
        )
    }

    private var courses: [SavedCourse] {
        [course("Lagoa", meters: 18_000), course("Casa", kind: .pointToPoint, meters: 10_000), course("Parque", meters: 9_500), course("Lago", meters: 5_000)]
    }

    private var library: CourseLibrary {
        CourseLibrary(courses: courses, typeBindings: [.long: ["lagoa", "casa", "parque"], .easy: ["casa", "parque"]])
    }

    @Test(arguments: [(20_000.0, "lagoa"), (15_000, "lagoa"), (12_000, "casa"), (9_800, "casa"), (9_700, "parque"), (4_000, "parque")])
    func typeWithSeveralCoursesUsesTheClosestSize(meters: Double, expected: String) {
        let resolved = CourseResolver.resolve(workout(.long, day: saturday, meters: meters), library: library, overrides: [:])

        #expect(resolved?.course.id == expected)
        #expect(resolved?.source == .type(.long))
        #expect(resolved?.options == 3)
    }

    @Test func tieGoesToTheFirstInTheListOfCourses() {
        let twins = [course("B", meters: 12_000), course("A", meters: 8_000), course("C", meters: 8_000)]
        let library = CourseLibrary(courses: twins, typeBindings: [.long: ["c", "a", "b"]])

        #expect(CourseResolver.resolve(workout(.long, day: saturday, meters: 8_000), library: library, overrides: [:])?.course.id == "a")
        #expect(CourseResolver.resolve(workout(.long, day: saturday, meters: 9_000), library: library, overrides: [:])?.course.id == "a")
        #expect(CourseResolver.closest([twins[2], twins[1]], to: 8_000)?.id == "c")
    }

    @Test func sizeOfTheChoiceCountsTheReturnOnlyInTheRoundTrip() {
        let both = [course("Ida", kind: .outAndBack, meters: 5_000), course("Ponto", kind: .pointToPoint, meters: 5_000)]

        #expect(CourseResolver.closest(both, to: 10_000)?.id == "ida")
        #expect(CourseResolver.closest(both, to: 6_000)?.id == "ponto")
    }

    @Test func choiceIsTheSameEveryTime() {
        let long = workout(.long, day: saturday, meters: 13_900)
        let first = CourseResolver.resolve(long, library: library, overrides: [:])

        #expect((0..<20).allSatisfy { _ in CourseResolver.resolve(long, library: library, overrides: [:]) == first })
    }

    @Test func dayBindingWithSeveralCoursesWinsOverTheType() {
        var library = library
        library.dayBindings = [CourseDayBinding(weekday: 6, type: .long, courseIds: ["parque", "lago"])]

        let resolved = CourseResolver.resolve(workout(.long, day: saturday, meters: 20_000), library: library, overrides: [:])

        #expect(resolved?.course.id == "parque")
        #expect(resolved?.options == 2)
        if case .day(let binding) = resolved?.source { #expect(binding.weekday == 6) } else { Issue.record("fonte errada") }
        #expect(CourseResolver.resolve(workout(.long, day: tuesday, meters: 20_000), library: library, overrides: [:])?.course.id == "lagoa")
    }

    @Test func explicitNoneOnTheDayStillClearsTheCourse() {
        var library = library
        library.dayBindings = [CourseDayBinding(weekday: 6, type: .long, courseIds: [])]

        #expect(CourseResolver.resolve(workout(.long, day: saturday, meters: 20_000), library: library, overrides: [:]) == nil)
    }

    @Test func libraryWithoutBindingsGivesNoCourseToAnyType() {
        let library = CourseLibrary(courses: courses)
        let workouts = [TrainerDayKind.long, .easy, .optionalEasy, .threshold, .vo2max].map { workout($0, day: saturday, meters: 10_000) }
            + [TrainerVariant.mediumLong, .hillSprints].map { variant in
                TrainerWorkout(day: saturday, kind: .easy, title: "Treino", totalMeters: 10_000, steps: [], rationale: "r", variant: variant)
            }
            + [TrainerWorkout(day: saturday, kind: .vo2max, title: "Treino", totalMeters: 10_000, steps: [], rationale: "r", variant: .hills)]

        #expect(Set(workouts.compactMap(CourseResolver.type)) == Set(CourseWorkoutType.allCases))
        #expect(workouts.allSatisfy { CourseResolver.resolve($0, library: library, overrides: [:]) == nil })
    }

    @Test func overrideOfTheDayWinsOverEveryBinding() {
        var library = library
        library.dayBindings = [CourseDayBinding(weekday: 6, type: .long, courseIds: ["parque", "lago"])]
        let long = workout(.long, day: saturday, meters: 20_000)

        let chosen = CourseResolver.resolve(long, library: library, overrides: [saturday: .course("lago")])

        #expect(chosen?.course.id == "lago")
        #expect(chosen?.source == .override)
        #expect(chosen?.options == 1)
        #expect(CourseResolver.resolve(long, library: library, overrides: [saturday: CourseChoice.none]) == nil)
    }

    @Test func bindingToADeletedCourseIsIgnored() {
        let library = CourseLibrary(courses: courses, typeBindings: [.long: ["sumiu", "lago"]])

        let resolved = CourseResolver.resolve(workout(.long, day: saturday, meters: 20_000), library: library, overrides: [:])

        #expect(resolved?.course.id == "lago")
        #expect(resolved?.options == 1)
    }

    @Test func togglingKeepsTheOrderOfTheListAndDropsEmptyTypes() {
        var library = CourseLibrary(courses: courses)

        library = CourseBindings.toggled("parque", type: .long, in: library)
        library = CourseBindings.toggled("lagoa", type: .long, in: library)
        #expect(library.typeBindings[.long] == ["lagoa", "parque"])

        library = CourseBindings.toggled("parque", type: .long, in: library)
        library = CourseBindings.toggled("lagoa", type: .long, in: library)
        #expect(library.typeBindings[.long] == nil)
    }

    @Test func dayBindingTogglesAndKeepsNoneAndDefaultApart() {
        var library = CourseLibrary(courses: courses)

        library = CourseBindings.toggled("parque", weekday: 7, type: .long, in: library)
        library = CourseBindings.toggled("casa", weekday: 7, type: .long, in: library)
        #expect(library.dayBindings == [CourseDayBinding(weekday: 7, type: .long, courseIds: ["casa", "parque"])])

        library = CourseBindings.bound([], weekday: 7, type: .long, in: library)
        #expect(library.dayBindings == [CourseDayBinding(weekday: 7, type: .long, courseIds: [])])

        library = CourseBindings.unbound(weekday: 7, type: .long, in: library)
        #expect(library.dayBindings.isEmpty)
    }

    @Test func removingACourseTakesOnlyItOutOfTheLists() {
        var library = library
        library.dayBindings = [
            CourseDayBinding(weekday: 2, type: .easy, courseIds: ["casa"]),
            CourseDayBinding(weekday: 4, type: .easy, courseIds: []),
            CourseDayBinding(weekday: 6, type: .long, courseIds: ["casa", "lago"]),
        ]
        library.typeBindings[.threshold] = ["casa"]

        let removed = CourseBindings.removed("casa", from: library)

        #expect(removed.courses.map(\.id) == ["lagoa", "parque", "lago"])
        #expect(removed.typeBindings == [.long: ["lagoa", "parque"], .easy: ["parque"]])
        #expect(removed.dayBindings == [
            CourseDayBinding(weekday: 4, type: .easy, courseIds: []),
            CourseDayBinding(weekday: 6, type: .long, courseIds: ["lago"]),
        ])
    }

    @Test func cardLabelsShowEveryTypeAndDayOfTheCourse() {
        var library = library
        library.dayBindings = [CourseDayBinding(weekday: 7, type: .long, courseIds: ["casa", "lago"])]

        #expect(CourseResolver.bindingLabels(courses[1], library: library) == ["Longão", "Rodagem", "Longão · domingo"])
        #expect(CourseResolver.bindingLabels(courses[0], library: library) == ["Longão"])
        #expect(CourseResolver.bindingLabels(courses[3], library: library) == ["Longão · domingo"])
    }

    @Test func listRowShowsNameCountOrNone() {
        #expect(CourseText.bindingValue([]) == "nenhum")
        #expect(CourseText.bindingValue([courses[0]]) == "Lagoa")
        #expect(CourseText.bindingValue(Array(courses.prefix(3))) == "3 percursos")
    }

    @Test func noteAgreesWithEachType() {
        #expect(CourseText.bindingNote(.long) == "Marque os percursos em que você faz o longão. O app usa o de tamanho mais perto do treino.")
        #expect(CourseText.bindingNote(.easy) == "Marque os percursos em que você faz a rodagem. O app usa o de tamanho mais perto do treino. Se houver strides, o que termina mais plano.")
        #expect(CourseText.bindingNote(.mediumLong).contains("faz a média-longa."))
        #expect(CourseText.bindingNote(.threshold).contains("faz o limiar."))
        #expect(CourseText.bindingNote(.vo2max).contains("faz o VO2 máx."))
        #expect(CourseText.bindingNote(.optionalEasy).contains("faz o opcional."))
        #expect(CourseText.bindingNote(.hills) == "Marque os percursos em que você faz as subidas. O app usa o que tem a subida mais perto da largada.")
        #expect(CourseText.bindingNote(.hillRun).contains("faz a rodagem com subidas."))
        #expect(CourseText.bindingNote(.long, weekday: 7).contains("faz o longão de domingo."))
    }

    @Test func captionSaysHowManyTheTypeHas() {
        let long = workout(.long, day: saturday, meters: 20_000)
        let several = CourseResolver.resolve(long, library: library, overrides: [:])
        let single = CourseResolver.resolve(long, library: CourseLibrary(courses: courses, typeBindings: [.long: ["lagoa"]]), overrides: [:])
        var byDay = library
        byDay.dayBindings = [CourseDayBinding(weekday: 6, type: .long, courseIds: ["lagoa", "lago"])]
        let easy = CourseResolver.resolve(workout(.easy, day: tuesday, meters: 8_000), library: library, overrides: [:])

        #expect(several.map(CourseRouteText.caption) == "1 de 3 do longão · 18 km")
        #expect(single.map(CourseRouteText.caption) == "padrão do longão · 18 km")
        #expect(CourseResolver.resolve(long, library: byDay, overrides: [:]).map(CourseRouteText.caption) == "1 de 2 do longão de sábado · 18 km")
        #expect(easy.map(CourseRouteText.caption) == "1 de 2 da rodagem · 8 de 9,5 km")
        #expect(CourseText.source(.type(.easy)) == "padrão da rodagem")
        #expect(CourseText.source(.type(.mediumLong)) == "padrão da média-longa")
        #expect(CourseText.source(.type(.vo2max)) == "padrão do VO2 máx")
        #expect(CourseText.source(.day(CourseDayBinding(weekday: 2, type: .easy, courseIds: ["casa"]))) == "padrão da rodagem de terça")
        #expect(CourseText.source(.override, options: 3) == "escolhido para este dia")
    }

    @Test func swapShowsTheBoundCoursesFirstAndNamesTheClosest() throws {
        let long = workout(.long, day: saturday, meters: 20_000)
        let options = try #require(CourseResolver.options(for: long, library: library))
        let bound = try #require(CoursePicker.bound(options, meters: long.totalMeters))

        let groups = CoursePicker.groups(courses: courses, bound: bound)

        #expect(groups.map(\.title) == ["Do longão", "Outros"])
        #expect(groups[0].courses.map(\.id) == ["lagoa", "casa", "parque"])
        #expect(groups[1].courses.map(\.id) == ["lago"])
        #expect(CoursePicker.detail(courses[0], in: groups[0]) == "Volta · 18 km · o mais perto dos 20 km")
        #expect(CoursePicker.detail(courses[1], in: groups[0]) == "Ponto a ponto · 10 km")
        #expect(CoursePicker.detail(courses[3], in: groups[1]) == "Volta · 5 km")
    }

    @Test func swapGroupsFollowTheSourceOfTheDay() throws {
        var library = library
        library.dayBindings = [CourseDayBinding(weekday: 6, type: .long, courseIds: ["lago"])]
        let long = workout(.long, day: saturday, meters: 20_000)
        let byDay = CoursePicker.bound(CourseResolver.options(for: long, library: library), meters: 20_000)
        let easy = CoursePicker.bound(CourseResolver.options(for: workout(.easy, day: tuesday, meters: 8_000), library: library), meters: 8_000)
        let unbound = CoursePicker.bound(CourseResolver.options(for: workout(.threshold, day: tuesday, meters: 8_000), library: library), meters: 8_000)

        #expect(byDay?.title == "Do longão de sábado")
        #expect(byDay.map { CoursePicker.detail(courses[3], in: $0) } == "Volta · 5 km")
        #expect(easy?.title == "Da rodagem")
        #expect(CoursePicker.groups(courses: courses, bound: unbound).map(\.title) == [""])
        #expect(CoursePicker.groups(courses: [], bound: nil).isEmpty)
    }

    @Test func pickingTheAutomaticChoiceClearsTheSwapOfTheDay() {
        #expect(CoursePicker.choice(.course("lagoa"), standard: "lagoa") == nil)
        #expect(CoursePicker.choice(.course("casa"), standard: "lagoa") == .course("casa"))
        #expect(CoursePicker.choice(.none, standard: "lagoa") == CourseChoice.none)
        #expect(CoursePicker.choice(.none, standard: nil) == nil)
    }

    @Test func oldDocumentWithOneCoursePerBindingIsRead() throws {
        let old = """
        {"library":{"courses":[],"typeBindings":{"long":"lagoa","easy":"casa"},
        "dayBindings":[{"weekday":2,"type":"easy","courseId":"parque"},{"weekday":4,"type":"easy"}]},"updatedAt":1000}
        """

        let library = try JSONDecoder().decode(CourseLibraryDocument.self, from: Data(old.utf8)).library

        #expect(library.typeBindings == [.long: ["lagoa"], .easy: ["casa"]])
        #expect(library.dayBindings == [
            CourseDayBinding(weekday: 2, type: .easy, courseIds: ["parque"]),
            CourseDayBinding(weekday: 4, type: .easy, courseIds: []),
        ])
    }

    @Test func newDocumentStillDecodesInTheOldShape() throws {
        var library = library
        library.courses = library.courses.filter { $0.kind != .pointToPoint }
        library.dayBindings = [
            CourseDayBinding(weekday: 2, type: .easy, courseIds: ["parque", "lago"]),
            CourseDayBinding(weekday: 4, type: .easy, courseIds: []),
        ]
        let document = CourseLibraryDocument(library: library, updatedAt: Date(timeIntervalSince1970: 1_000))

        let data = try JSONEncoder().encode(document)
        let old = try JSONDecoder().decode(OldDocument.self, from: data).library

        #expect(old.courses.map(\.id) == ["lagoa", "parque", "lago"])
        #expect(old.typeBindings == [.long: "lagoa", .easy: "casa"])
        #expect(old.dayBindings.map(\.courseId) == ["parque", nil])
        #expect(try JSONDecoder().decode(CourseLibraryDocument.self, from: data) == document)
    }

    @Test func singleBindingsAreWrittenExactlyAsBefore() throws {
        let library = CourseLibrary(
            courses: [], typeBindings: [.long: ["lagoa"]], dayBindings: [CourseDayBinding(weekday: 2, type: .easy, courseIds: ["parque"])]
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]

        let json = String(decoding: try encoder.encode(library), as: UTF8.self)

        #expect(json == #"{"courses":[],"dayBindings":[{"courseId":"parque","type":"easy","weekday":2}],"typeBindings":{"long":"lagoa"}}"#)
    }

    @Test func courseOfAnUnknownKindDoesNotEmptyTheLibrary() throws {
        let known = String(decoding: try JSONEncoder().encode(courses[0]), as: UTF8.self)
        let unknown = known.replacingOccurrences(of: #""kind":"loop""#, with: #""kind":"figureEight""#).replacingOccurrences(of: #""id":"lagoa""#, with: #""id":"oito""#)
        let json = """
        {"courses":[\(known),\(unknown)],"typeBindings":{"long":"oito","swim":"lagoa"},"typeCourses":{"easy":["oito","lagoa"]},
        "dayBindings":[{"weekday":2,"type":"swim","courseId":"lagoa"},{"weekday":3,"type":"easy","courseId":"lagoa"}]}
        """

        let library = try JSONDecoder().decode(CourseLibrary.self, from: Data(json.utf8))

        #expect(library.courses.map(\.id) == ["lagoa"])
        #expect(library.typeBindings == [.long: ["oito"], .easy: ["oito", "lagoa"]])
        #expect(library.dayBindings == [CourseDayBinding(weekday: 3, type: .easy, courseIds: ["lagoa"])])
        #expect(CourseResolver.resolve(workout(.easy, day: saturday, meters: 8_000), library: library, overrides: [:])?.course.id == "lagoa")
        #expect(CourseResolver.resolve(workout(.long, day: saturday, meters: 8_000), library: library, overrides: [:]) == nil)
    }

    @Test func storeKeepsTheListsAcrossSaveAndMerge() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "course-library-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = CourseLibraryStore(url: url, stamps: nil)

        try store.save(library, at: Date(timeIntervalSince1970: 1_000))

        #expect(store.library() == library)
        #expect(store.library().typeBindings[.long] == ["lagoa", "casa", "parque"])
    }
}

private struct OldDocument: Decodable {
    let library: OldLibrary
}

private struct OldLibrary: Decodable {
    let courses: [OldCourse]
    let typeBindings: [CourseWorkoutType: String]
    let dayBindings: [OldDayBinding]
}

private struct OldCourse: Decodable {
    enum Kind: String, Decodable {
        case loop, outAndBack
    }

    let id: String
    let kind: Kind
}

private struct OldDayBinding: Decodable {
    let weekday: Int
    let type: CourseWorkoutType
    let courseId: String?
}
