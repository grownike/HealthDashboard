import SwiftUI
import Charts

struct DashboardTileView: View {
    let config: DashboardTileConfig
    @ObservedObject var healthManager: HealthManager

    private var metric: HealthMetricKind {
        config.id
    }

    var body: some View {
        Group {
            switch metric {
            case .steps:
                NavigationLink {
                    StepsDetailView(healthManager: healthManager)
                } label: {
                    stepsCard
                }
                .buttonStyle(.plain)
            case .sleep:
                NavigationLink {
                    SleepDetailView(healthManager: healthManager)
                } label: {
                    sleepCard
                }
                .buttonStyle(.plain)
            case .heartRate:
                card(
                    value: formatInt(
                        healthManager.dashboardAverageHeartRate,
                        emptyText: String(localized: "empty.heartRate")
                    )
                )
            case .weight:
                NavigationLink {
                    BodyMeasurementDetailView(
                        healthManager: healthManager,
                        metric: .weight
                    )
                } label: {
                    weightCard
                }
                .buttonStyle(.plain)
            case .bodyFat:
                NavigationLink {
                    BodyMeasurementDetailView(
                        healthManager: healthManager,
                        metric: .bodyFat
                    )
                } label: {
                    bodyFatCard
                }
                .buttonStyle(.plain)
            case .nutrition:
                NavigationLink {
                    NutritionDetailView(healthManager: healthManager)
                } label: {
                    nutritionCard
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var nutritionCard: some View {
        DashboardCard(
            title: title,
            value: nutritionCalories,
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        ) {
            AnyView(
                VStack(alignment: .leading, spacing: 8) {
                    NutritionMacroLine(summary: healthManager.dashboardNutrition)
                    GoalLine(
                        current: healthManager.dashboardNutrition.calories,
                        goal: healthManager.dashboardGoals.calories,
                        unit: String(localized: "dashboard.nutrition.calories")
                    )

                    if config.size == .expanded {
                        NutritionProgressBars(
                            summary: healthManager.dashboardNutrition,
                            goals: healthManager.dashboardGoals
                        )
                    }
                }
            )
        }
    }

    private var stepsCard: some View {
        DashboardCard(
            title: title,
            value: formatInt(
                healthManager.dashboardSteps,
                emptyText: String(localized: "empty.steps")
            ),
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        ) {
            AnyView(
                VStack(alignment: .leading, spacing: 8) {
                    TrendLine(trend: percentTrend(
                        current: healthManager.dashboardSteps.map(Double.init),
                        previous: healthManager.previousDashboardSteps.map(Double.init)
                    ))
                    GoalLine(
                        current: healthManager.dashboardSteps,
                        goal: healthManager.dashboardGoals.steps,
                        unit: String(localized: "chart.axis.steps")
                    )

                    if config.size == .expanded {
                        SparklineChart(
                            values: healthManager.dashboardStepsTrend.map { Double($0.steps) },
                            accent: accent
                        )
                    }
                }
            )
        }
    }

    private var sleepCard: some View {
        DashboardCard(
            title: title,
            value: formatSleep(
                healthManager.dashboardSleep?.minutes,
                emptyText: String(localized: "empty.sleep")
            ),
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        ) {
            AnyView(
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2)

                        Text(sleepScoreText)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }

                    TrendLine(trend: absoluteTrend(
                        current: healthManager.dashboardSleep.map { Double($0.minutes) },
                        previous: healthManager.previousDashboardSleep.map { Double($0.minutes) },
                        suffix: String(localized: "format.minutes.short")
                    ))

                    GoalLine(
                        current: healthManager.dashboardSleep?.minutes,
                        goal: healthManager.dashboardGoals.sleepMinutes,
                        unit: String(localized: "format.minutes.short")
                    )

                    if config.size == .expanded {
                        SleepMiniTimeline(days: healthManager.dashboardSleepTrend)
                    }
                }
                .foregroundStyle(accent)
            )
        }
    }

    private var weightCard: some View {
        DashboardCard(
            title: title,
            value: formatWeight(
                healthManager.dashboardWeightKg,
                emptyText: String(localized: "empty.weight")
            ),
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        ) {
            AnyView(
                VStack(alignment: .leading, spacing: 8) {
                    TrendLine(trend: absoluteTrend(
                        current: healthManager.dashboardWeightKg,
                        previous: healthManager.previousDashboardWeightKg,
                        suffix: "кг"
                    ))

                    if config.size == .expanded {
                        SparklineChart(
                            values: healthManager.dashboardWeightTrend.map(\.value),
                            accent: accent
                        )
                    }
                }
            )
        }
    }

    private var bodyFatCard: some View {
        DashboardCard(
            title: title,
            value: formatPercent(
                healthManager.dashboardBodyFatPercentage,
                emptyText: String(localized: "empty.bodyFat")
            ),
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        ) {
            AnyView(
                TrendLine(trend: absoluteTrend(
                    current: healthManager.dashboardBodyFatPercentage,
                    previous: healthManager.previousDashboardBodyFatPercentage,
                    suffix: "%"
                ))
            )
        }
    }

    private func card(value: String) -> some View {
        DashboardCard(
            title: title,
            value: value,
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        )
    }

    private var title: String {
        String(localized: String.LocalizationValue(metric.titleKey))
    }

    private var subtitle: String {
        String(localized: String.LocalizationValue(metric.subtitleKey))
    }

    private var sleepScoreText: String {
        guard let sleep = healthManager.dashboardSleep,
              let score = DailySleep.score(for: sleep, in: healthManager.dashboardSleepTrend) else {
            return String(localized: "empty.sleep")
        }

        return String(
            format: String(localized: "dashboard.sleep.scoreInline"),
            score
        )
    }

    private var nutritionCalories: String {
        guard let calories = healthManager.dashboardNutrition.calories else {
            return String(localized: "empty.nutrition")
        }

        return "\(calories) \(String(localized: "dashboard.nutrition.calories"))"
    }

    private var accent: Color {
        switch metric {
        case .steps:
            .green
        case .sleep:
            .indigo
        case .heartRate:
            .red
        case .weight:
            .teal
        case .bodyFat:
            .orange
        case .nutrition:
            .mint
        }
    }

    private func formatSleep(_ minutes: Int?, emptyText: String) -> String {
        guard let minutes, minutes > 0 else {
            return emptyText
        }

        let hours = minutes / 60
        let mins = minutes % 60

        return String(
            format: String(localized: "format.sleep.hoursMinutes"),
            hours,
            mins
        )
    }

    private func formatWeight(_ weight: Double?, emptyText: String) -> String {
        guard let weight else {
            return emptyText
        }

        return String(
            format: String(localized: "format.weight.kg"),
            weight
        )
    }

    private func formatPercent(_ percent: Double?, emptyText: String) -> String {
        guard let percent else {
            return emptyText
        }

        return String(format: "%.1f%%", percent)
    }

    private func formatInt(_ value: Int?, emptyText: String) -> String {
        guard let value, value > 0 else {
            return emptyText
        }

        return "\(value)"
    }

    private func percentTrend(current: Double?, previous: Double?) -> MetricTrend? {
        guard let current, let previous, previous > 0 else {
            return nil
        }

        return MetricTrend(value: (current - previous) / previous * 100, isPercent: true)
    }

    private func absoluteTrend(current: Double?, previous: Double?, suffix: String) -> MetricTrend? {
        guard let current, let previous else {
            return nil
        }

        return MetricTrend(value: current - previous, isPercent: false, suffix: suffix)
    }
}

private struct NutritionMacroLine: View {
    let summary: NutritionSummary

    var body: some View {
        Group {
            if summary.protein != nil || summary.fat != nil || summary.carbs != nil {
                Text(
                    String(
                        format: String(localized: "dashboard.nutrition.macrosInline"),
                        summary.protein ?? 0,
                        summary.fat ?? 0,
                        summary.carbs ?? 0
                    )
                )
            } else {
                Text("—")
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}

private struct TrendLine: View {
    let trend: MetricTrend?

    var body: some View {
        Group {
            if let trend {
                HStack(spacing: 4) {
                    Image(systemName: trend.isPositive ? "arrow.up.right" : trend.isNeutral ? "minus" : "arrow.down.right")
                        .font(.caption2.weight(.bold))

                    Text(text(for: trend))
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(color(for: trend))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
        }
    }

    private func text(for trend: MetricTrend) -> String {
        if trend.isPercent {
            return String(format: "%+.0f%%", trend.value)
        }

        if trend.suffix == String(localized: "format.minutes.short") {
            return String(format: "%+.0f %@", trend.value, trend.suffix)
        }

        return String(format: "%+.1f%@", trend.value, trend.suffix)
    }

    private func color(for trend: MetricTrend) -> Color {
        if trend.isNeutral {
            return .secondary
        }

        return trend.isPositive ? .green : .orange
    }
}

private struct GoalLine: View {
    let current: Int?
    let goal: Int
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(goalText)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            ProgressView(value: Double(current ?? 0), total: Double(goal))
                .controlSize(.mini)
        }
    }

    private var goalText: String {
        guard let current else {
            return String(format: String(localized: "dashboard.goal.empty"), goal, unit)
        }

        return String(format: String(localized: "dashboard.goal.inline"), current, goal, unit)
    }
}

private struct SparklineChart: View {
    let values: [Double]
    let accent: Color

    var body: some View {
        Chart(Array(values.enumerated()), id: \.offset) { index, value in
            LineMark(
                x: .value("Day", index),
                y: .value("Value", value)
            )
            .interpolationMethod(.catmullRom)
            .foregroundStyle(accent)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 48)
    }
}

private struct SleepMiniTimeline: View {
    let days: [DailySleep]

    var body: some View {
        Chart(days.filter { $0.minutes > 0 }) { day in
            BarMark(
                x: .value("Day", day.date, unit: .day),
                y: .value("Hours", Double(day.minutes) / 60)
            )
            .foregroundStyle(.indigo.gradient)
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 48)
    }
}

private struct NutritionProgressBars: View {
    let summary: NutritionSummary
    let goals: DashboardGoals

    var body: some View {
        VStack(spacing: 8) {
            ProgressView(value: Double(summary.calories ?? 0), total: Double(goals.calories))
            ProgressView(value: Double(summary.protein ?? 0), total: Double(goals.protein))
        }
        .controlSize(.mini)
    }
}
