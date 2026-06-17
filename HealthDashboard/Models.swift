import Foundation

enum HealthMetricKind: String, Codable, CaseIterable, Identifiable {
    case steps
    case sleep
    case heartRate
    case weight
    case bodyFat
    case nutrition

    var id: String {
        rawValue
    }

    var titleKey: String {
        switch self {
        case .steps:
            "dashboard.steps.title"
        case .sleep:
            "dashboard.sleep.title"
        case .heartRate:
            "dashboard.heartRate.title"
        case .weight:
            "dashboard.weight.title"
        case .bodyFat:
            "dashboard.bodyFat.title"
        case .nutrition:
            "dashboard.nutrition.title"
        }
    }

    var subtitleKey: String {
        switch self {
        case .steps:
            "dashboard.steps.subtitle"
        case .sleep:
            "dashboard.sleep.subtitle"
        case .heartRate:
            "dashboard.heartRate.subtitle"
        case .weight:
            "dashboard.weight.subtitle"
        case .bodyFat:
            "dashboard.bodyFat.subtitle"
        case .nutrition:
            "dashboard.nutrition.subtitle"
        }
    }

    var symbolName: String {
        switch self {
        case .steps:
            "figure.walk"
        case .sleep:
            "moon.zzz.fill"
        case .heartRate:
            "heart.fill"
        case .weight:
            "scalemass.fill"
        case .bodyFat:
            "percent"
        case .nutrition:
            "fork.knife"
        }
    }
}

enum DashboardTileSize: String, Codable, CaseIterable, Identifiable {
    case compact
    case regular
    case large

    var id: String {
        rawValue
    }

    var titleKey: String {
        switch self {
        case .compact:
            "settings.size.compact"
        case .regular:
            "settings.size.regular"
        case .large:
            "settings.size.large"
        }
    }
}

struct DashboardTileConfig: Identifiable, Codable, Equatable {
    var id: HealthMetricKind
    var isVisible: Bool
    var size: DashboardTileSize
    var order: Int
}

struct NutritionSummary: Equatable {
    var calories: Int?
    var protein: Int?
    var carbs: Int?
    var fat: Int?

    var hasData: Bool {
        calories != nil || protein != nil || carbs != nil || fat != nil
    }
}

struct DailySteps: Identifiable {
    let id = UUID()
    let date: Date
    let steps: Int
}

struct DailySleep: Identifiable {
    let id = UUID()
    let date: Date
    let minutes: Int
    let bedTime: Date?
    let wakeTime: Date?
    let coreMinutes: Int
    let deepMinutes: Int
    let remMinutes: Int
    let unspecifiedMinutes: Int

    var score: Int? {
        guard minutes > 0 else {
            return nil
        }

        let durationScore = min(100, Double(minutes) / Double(8 * 60) * 100)
        let deepScore = min(100, Double(deepMinutes) / 90 * 100)
        let remScore = min(100, Double(remMinutes) / 100 * 100)
        let rawScore = durationScore * 0.6 + deepScore * 0.2 + remScore * 0.2

        return min(100, max(0, Int(rawScore.rounded())))
    }
}

struct BodyMeasurement: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}
