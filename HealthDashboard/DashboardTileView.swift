import SwiftUI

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
                    card(value: formatInt(healthManager.dashboardSteps))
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
                card(value: formatInt(healthManager.dashboardAverageHeartRate))
            case .weight:
                NavigationLink {
                    BodyMeasurementDetailView(
                        healthManager: healthManager,
                        metric: .weight
                    )
                } label: {
                    card(value: formatWeight(healthManager.dashboardWeightKg))
                }
                .buttonStyle(.plain)
            case .bodyFat:
                NavigationLink {
                    BodyMeasurementDetailView(
                        healthManager: healthManager,
                        metric: .bodyFat
                    )
                } label: {
                    card(value: formatPercent(healthManager.dashboardBodyFatPercentage))
                }
                .buttonStyle(.plain)
            case .nutrition:
                nutritionCard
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
                NutritionMacroLine(summary: healthManager.dashboardNutrition)
            )
        }
    }

    private var sleepCard: some View {
        DashboardCard(
            title: title,
            value: formatSleep(healthManager.dashboardSleep?.minutes),
            subtitle: subtitle,
            symbolName: metric.symbolName,
            size: config.size,
            accent: accent
        ) {
            AnyView(
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.caption2)

                    Text(sleepScoreText)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(accent)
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

    private var noData: String {
        "—"
    }

    private var sleepScoreText: String {
        guard let score = healthManager.dashboardSleep?.score else {
            return noData
        }

        return String(
            format: String(localized: "dashboard.sleep.scoreInline"),
            score
        )
    }

    private var nutritionCalories: String {
        guard let calories = healthManager.dashboardNutrition.calories else {
            return noData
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

    private func formatSleep(_ minutes: Int?) -> String {
        guard let minutes, minutes > 0 else {
            return noData
        }

        let hours = minutes / 60
        let mins = minutes % 60

        return String(
            format: String(localized: "format.sleep.hoursMinutes"),
            hours,
            mins
        )
    }

    private func formatWeight(_ weight: Double?) -> String {
        guard let weight else {
            return noData
        }

        return String(
            format: String(localized: "format.weight.kg"),
            weight
        )
    }

    private func formatPercent(_ percent: Double?) -> String {
        guard let percent else {
            return noData
        }

        return String(format: "%.1f%%", percent)
    }

    private func formatInt(_ value: Int?) -> String {
        guard let value, value > 0 else {
            return noData
        }

        return "\(value)"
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
