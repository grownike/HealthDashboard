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
    case expanded

    var id: String {
        rawValue
    }

    var titleKey: String {
        switch self {
        case .compact:
            "settings.size.compact"
        case .expanded:
            "settings.size.expanded"
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)

        switch rawValue {
        case "expanded", "large":
            self = .expanded
        default:
            self = .compact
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

struct DailyNutrition: Identifiable {
    let id = UUID()
    let date: Date
    let calories: Int
    let protein: Int
    let carbs: Int
    let fat: Int

    var hasData: Bool {
        calories > 0 || protein > 0 || carbs > 0 || fat > 0
    }
}

struct DashboardGoals: Codable, Equatable {
    var steps: Int = 10_000
    var sleepMinutes: Int = 8 * 60
    var calories: Int = 2_300
    var protein: Int = 140
}

struct MetricTrend {
    let value: Double
    let isPercent: Bool
    var suffix: String = ""

    var isPositive: Bool {
        value > 0
    }

    var isNeutral: Bool {
        abs(value) < 0.05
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
        baseScore
    }

    var baseScore: Int? {
        guard minutes > 0 else {
            return nil
        }

        let durationScore = min(100, Double(minutes) / Double(DashboardGoals().sleepMinutes) * 100)
        let deepScore = min(100, Double(deepMinutes) / 90 * 100)
        let remScore = min(100, Double(remMinutes) / 100 * 100)
        let rawScore = durationScore * 0.55 + deepScore * 0.25 + remScore * 0.20

        return min(100, max(0, Int(rawScore.rounded())))
    }

    static func score(for day: DailySleep, in days: [DailySleep]) -> Int? {
        guard day.minutes > 0 else {
            return nil
        }

        let goals = DashboardGoals()
        let durationScore = min(100, Double(day.minutes) / Double(goals.sleepMinutes) * 100)
        let deepScore = min(100, Double(day.deepMinutes) / 90 * 100)
        let remScore = min(100, Double(day.remMinutes) / 100 * 100)
        let stageScore = deepScore * 0.55 + remScore * 0.45
        let consistencyScore = consistencyScore(for: day, in: days)
        let debtScore = debtScore(endingAt: day, in: days)
        let rawScore = durationScore * 0.40 + stageScore * 0.25 + consistencyScore * 0.20 + debtScore * 0.15

        return min(100, max(0, Int(rawScore.rounded())))
    }

    private static func consistencyScore(for day: DailySleep, in days: [DailySleep]) -> Double {
        let nearbyDays = days.filter { $0.minutes > 0 }
        let bedTimes = nearbyDays.compactMap { clockMinutes($0.bedTime) }
        let wakeTimes = nearbyDays.compactMap { clockMinutes($0.wakeTime) }

        guard let bedTime = clockMinutes(day.bedTime),
              let wakeTime = clockMinutes(day.wakeTime),
              !bedTimes.isEmpty,
              !wakeTimes.isEmpty else {
            return 70
        }

        let bedDeviation = abs(Double(bedTime - average(bedTimes)))
        let wakeDeviation = abs(Double(wakeTime - average(wakeTimes)))
        let deviation = (min(bedDeviation, 1440 - bedDeviation) + min(wakeDeviation, 1440 - wakeDeviation)) / 2

        return max(0, 100 - deviation / 90 * 35)
    }

    private static func debtScore(endingAt day: DailySleep, in days: [DailySleep]) -> Double {
        let calendar = Calendar.current
        let recentDays = days.filter {
            guard $0.minutes > 0,
                  let distance = calendar.dateComponents([.day], from: $0.date, to: day.date).day else {
                return false
            }

            return distance >= 0 && distance < 7
        }

        guard !recentDays.isEmpty else {
            return 70
        }

        let averageMinutes = recentDays.reduce(0) { $0 + $1.minutes } / recentDays.count
        return min(100, Double(averageMinutes) / Double(DashboardGoals().sleepMinutes) * 100)
    }

    private static func clockMinutes(_ date: Date?) -> Int? {
        guard let date else {
            return nil
        }

        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    private static func average(_ values: [Int]) -> Int {
        values.reduce(0, +) / values.count
    }
}

struct BodyMeasurement: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
}
