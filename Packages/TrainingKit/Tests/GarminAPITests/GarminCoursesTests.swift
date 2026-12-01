import Foundation
import Testing
@testable import GarminAPI

private final class CoursesStore: GarminSessionStore {
    func load() throws -> GarminAccountSession? {
        GarminAccountSession(accessToken: "token", refreshToken: "refresh", clientId: "C", expiresAt: .distantFuture)
    }

    func save(_ session: GarminAccountSession) throws {}
}

@Suite struct GarminCoursesTests {
    private let detailJSON = #"{"courseName":"Volta <teste> & cia","geoPoints":[{"latitude":10.0,"longitude":20.0,"elevation":5.0,"distance":0},{"latitude":10.001,"longitude":20.0,"elevation":7.5,"distance":111},{"latitude":10.002,"longitude":20.0,"distance":222}]}"#

    @Test func convertsCourseToGPXWithElevation() throws {
        let detail = try JSONDecoder().decode(GarminCourses.Detail.self, from: Data(detailJSON.utf8))

        let xml = String(decoding: GarminCourses.gpx(from: detail), as: UTF8.self)

        #expect(xml.contains(#"<trkpt lat="10.0" lon="20.0"><ele>5.0</ele></trkpt>"#))
        #expect(xml.contains(#"<trkpt lat="10.002" lon="20.0"><ele>7.5</ele></trkpt>"#))
        #expect(xml.components(separatedBy: "<trkpt").count == 4)
        #expect(xml.contains("<name>Volta &lt;teste&gt; &amp; cia</name>"))
    }

    @Test func pointsAccumulateDistanceFromDetail() throws {
        let detail = try JSONDecoder().decode(GarminCourses.Detail.self, from: Data(detailJSON.utf8))

        let points = GarminCourses.points(from: detail)

        #expect(points.count == 3)
        #expect(points[0].distance == 0)
        #expect(abs(points[1].distance - 111.2) < 0.5)
        #expect(abs(points[2].distance - 222.4) < 1)
        #expect(points.map(\.altitude) == [5.0, 7.5, nil])
    }

    @Test func pointsFetchesDetailById() async throws {
        let stub = StubTransport([.ok(detailJSON)])
        let client = GarminAccountClient(transport: stub, store: CoursesStore())

        let points = try await GarminCourses.points(client: client, id: 42)

        #expect(points.count == 3)
        #expect(stub.requests.map { $0.url?.path ?? "" } == ["/course-service/course/42"])
    }

    @Test func payloadCarriesPointsBoundingBoxAndPrivateRunningCourse() throws {
        let points = GarminCourses.measured([(10.0, 20.0, 5.0), (10.001, 20.0, 8.0), (10.001, 20.001, 6.0)])

        let data = try GarminCourses.payload(name: "Volta teste", points: points)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let geoPoints = try #require(json["geoPoints"] as? [[String: Any]])
        let line = try #require((json["courseLines"] as? [[String: Any]])?.first)
        let box = try #require(json["boundingBox"] as? [String: Any])
        let start = try #require(json["startPoint"] as? [String: Any])

        #expect(json["courseName"] as? String == "Volta teste")
        #expect(json["activityTypePk"] as? Int == 1)
        #expect(json["rulePK"] as? Int == 2)
        #expect(json["sourceTypeId"] as? Int == 3)
        #expect(json["coordinateSystem"] as? String == "WGS84")
        #expect(abs((json["distanceMeter"] as? Double ?? 0) - points[2].distance) < 0.001)
        #expect(json["elevationGainMeter"] as? Double == 3)
        #expect(json["elevationLossMeter"] as? Double == 2)
        #expect(geoPoints.count == 3)
        #expect(geoPoints[1]["elevation"] as? Double == 8)
        #expect(abs((geoPoints[1]["distance"] as? Double ?? 0) - 111.2) < 0.5)
        #expect(line["numberOfPoints"] as? Int == 3)
        #expect((line["points"] as? [[String: Any]])?.count == 3)
        #expect((box["lowerLeft"] as? [String: Double])?["latitude"] == 10.0)
        #expect((box["upperRight"] as? [String: Double])?["longitude"] == 20.001)
        #expect(start["latitude"] as? Double == 10.0)
    }

    @Test func payloadRejectsSinglePoint() {
        #expect(throws: GarminCoursesError.tooFewPoints) {
            try GarminCourses.payload(name: "x", points: GarminCourses.measured([(10.0, 20.0, nil)]))
        }
    }

    @Test func createPostsPayloadAndReturnsSummary() async throws {
        let stub = StubTransport([.ok(#"{"courseId":555,"courseName":"Volta teste","distanceMeter":222.4,"elevationGainMeter":3}"#)])
        let client = GarminAccountClient(transport: stub, store: CoursesStore())
        let points = GarminCourses.measured([(10.0, 20.0, 5.0), (10.002, 20.0, 8.0)])

        let created = try await GarminCourses.create(client: client, name: "Volta teste", points: points)

        #expect(created == GarminCourseSummary(id: 555, name: "Volta teste", meters: 222.4, elevationGain: 3))
        #expect(stub.requests.map { $0.httpMethod ?? "" } == ["POST"])
        #expect(stub.requests.map { $0.url?.path ?? "" } == ["/course-service/course"])
    }

    @Test func gpxDataExportsTrackWithName() {
        let points = GarminCourses.measured([(10.0, 20.0, 5.0), (10.001, 20.0, nil)])

        let xml = String(decoding: GarminCourses.gpxData(name: "Volta", points: points), as: UTF8.self)

        #expect(xml.contains(#"<gpx version="1.1""#))
        #expect(xml.contains("<name>Volta</name>"))
        #expect(xml.contains(#"<trkpt lat="10.001" lon="20.0"><ele>5.0</ele></trkpt>"#))
    }

    @Test func gpxDataOmitsElevationWhenNoPointHasAltitude() {
        let points = GarminCourses.measured([(10.0, 20.0, nil), (10.001, 20.0, nil)])

        let xml = String(decoding: GarminCourses.gpxData(name: "Volta", points: points), as: UTF8.self)

        #expect(!xml.contains("<ele>"))
        #expect(xml.contains(#"<trkpt lat="10.001" lon="20.0"></trkpt>"#))
    }

    @Test func payloadInterpolatesMissingAltitudeByDistance() throws {
        let points = [
            GarminCoursePoint(latitude: 10.0, longitude: 20.0, altitude: nil, distance: 0),
            GarminCoursePoint(latitude: 10.001, longitude: 20.0, altitude: 10, distance: 100),
            GarminCoursePoint(latitude: 10.002, longitude: 20.0, altitude: nil, distance: 150),
            GarminCoursePoint(latitude: 10.003, longitude: 20.0, altitude: 20, distance: 300),
            GarminCoursePoint(latitude: 10.004, longitude: 20.0, altitude: nil, distance: 400),
        ]

        let data = try GarminCourses.payload(name: "Volta", points: points)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let geoPoints = try #require(json["geoPoints"] as? [[String: Any]])
        let start = try #require(json["startPoint"] as? [String: Any])

        #expect(geoPoints.map { $0["elevation"] as? Double } == [10, 10, 12.5, 20, 20])
        #expect(start["elevation"] as? Double == 10)
        #expect(json["elevationGainMeter"] as? Double == 10)
    }

    @Test func payloadOmitsElevationWhenNoPointHasAltitude() throws {
        let points = GarminCourses.measured([(10.0, 20.0, nil), (10.001, 20.0, nil)])

        let data = try GarminCourses.payload(name: "Volta", points: points)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let geoPoints = try #require(json["geoPoints"] as? [[String: Any]])
        let start = try #require(json["startPoint"] as? [String: Any])

        #expect(geoPoints.allSatisfy { $0["elevation"] == nil })
        #expect(start["elevation"] == nil)
    }
}
