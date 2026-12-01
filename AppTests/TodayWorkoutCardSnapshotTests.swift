import Foundation
import GarminAPI
import Insights
import SwiftUI
import Testing
import TrainingCore
@testable import trAIning

@MainActor
@Suite struct TodayWorkoutCardSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static let plan = PlannedWorkout(id: 1, day: "2026-12-01", title: "Limiar 11 km", estimatedSeconds: nil, estimatedMeters: 11_000, steps: [
        PlannedStep(kind: .warmup, meters: 3_000, target: .pace(fastest: 304, slowest: 315)),
        PlannedStep(kind: .other, repeats: 8, children: [
            PlannedStep(kind: .active, meters: 1_000, target: .pace(fastest: 244, slowest: 250)),
            PlannedStep(kind: .rest, seconds: 60),
        ]),
    ])

    private static let forecast = [
        HourlyWeather(hour: 6, temperature: 23.6, dewPoint: 20.8), HourlyWeather(hour: 7, temperature: 25.2, dewPoint: 21.1),
    ]

    private static func card(_ context: TodayWorkoutContext?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                DSCardLabel(String(format: TodayConstants.workoutTitleFormat, TodayConstants.planTitle, TodayConstants.workoutSourceTrainer))
                Spacer()
                if let estimate = PlanText.estimate(plan, fallback: PaceBand(fastest: 330, slowest: 350)) {
                    Text(estimate).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                TodayGarminPlanContent(plan: plan)
                if let context { TodayWorkoutContextView(context: context) }
                CardLinkFooter(title: CardLinkConstants.workout)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    @Test func contextShowsReadinessAndWeatherAtTheUsualHour() throws {
        let context = try #require(TodayWorkoutContextBuilder.make(score: 56, forecast: Self.forecast, hour: 7))
        #expect(context == TodayWorkoutContext(readiness: "56", weatherTitle: "Clima às 7h", weather: "25 °C · orvalho 21°"))
        let readinessOnly = try #require(TodayWorkoutContextBuilder.make(score: 44, forecast: [], hour: 7))
        #expect(readinessOnly == TodayWorkoutContext(readiness: "44", weatherTitle: nil, weather: nil))
        let weatherOnly = TodayWorkoutContextBuilder.make(score: nil, forecast: [HourlyWeather(hour: 8, temperature: 18, dewPoint: nil)], hour: 7)
        #expect(weatherOnly == TodayWorkoutContext(readiness: nil, weatherTitle: "Clima às 7h", weather: "18 °C"))
        #expect(TodayWorkoutContextBuilder.make(score: nil, forecast: [], hour: 7) == nil)
    }

    @Test func prescribedCard() throws {
        let cases: [(String, TodayWorkoutContext?)] = [
            ("today-workout-card", TodayWorkoutContextBuilder.make(score: 56, forecast: Self.forecast, hour: 7)),
            ("today-workout-card-low-readiness", TodayWorkoutContextBuilder.make(score: 44, forecast: [], hour: 7)),
            ("today-workout-card-no-context", nil),
        ]
        for (name, context) in cases {
            for (scheme, suffix) in [(ColorScheme.dark, ""), (.light, "-light")] {
                let content = Self.card(context)
                    .padding(16)
                    .frame(width: 390)
                    .background(BrandColors.background)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: content)
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                #expect(image.size.width == 390)
                if let output = Self.output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                    try data.write(to: output.appending(path: "\(name)\(suffix).png"))
                }
            }
        }
    }
}
