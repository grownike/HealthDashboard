import Foundation
import HealthKit
import Combine

@MainActor
final class HealthManager: ObservableObject {
    private let healthStore = HKHealthStore()

    @Published var stepsToday: Int = 0
    @Published var averageHeartRateToday: Int?
    @Published var sleepLastNightMinutes: Int?

    @Published var dailySteps: [DailySteps] = []
    @Published var dailySleep: [DailySleep] = []

    @Published var errorMessage: String?

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            errorMessage = "HealthKit недоступен на этом устройстве"
            return
        }

        guard let stepsType = HKObjectType.quantityType(forIdentifier: .stepCount),
              let heartRateType = HKObjectType.quantityType(forIdentifier: .heartRate),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            errorMessage = "Не удалось получить типы данных HealthKit"
            return
        }

        do {
            try await healthStore.requestAuthorization(
                toShare: [],
                read: [
                    stepsType,
                    heartRateType,
                    sleepType
                ]
            )

            await fetchStepsToday()
            await fetchAverageHeartRateToday()
            await fetchSleepLastNight()
        } catch {
            errorMessage = "Ошибка доступа к HealthKit: \(error.localizedDescription)"
        }
    }

    func fetchStepsToday() async {
        guard let stepsType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: Date(),
            options: []
        )

        let query = HKStatisticsQuery(
            quantityType: stepsType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { _, result, error in
            let steps = result?
                .sumQuantity()?
                .doubleValue(for: HKUnit.count()) ?? 0

            Task { @MainActor in
                self.stepsToday = Int(steps)

                if let error {
                    print("Steps query error:", error.localizedDescription)
                }
            }
        }

        healthStore.execute(query)
    }

    func fetchDailySteps(from startDate: Date, to endDate: Date) async {
        guard let stepsType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            return
        }

        let calendar = Calendar.current

        let start = calendar.startOfDay(for: startDate)
        let endStartOfDay = calendar.startOfDay(for: endDate)

        guard let end = calendar.date(byAdding: .day, value: 1, to: endStartOfDay) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: end,
            options: []
        )

        let query = HKStatisticsCollectionQuery(
            quantityType: stepsType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )

        query.initialResultsHandler = { _, results, error in
            if let error {
                Task { @MainActor in
                    self.errorMessage = "Ошибка чтения истории шагов: \(error.localizedDescription)"
                }
                return
            }

            let collectedItems = Self.makeDailySteps(
                from: results,
                start: start,
                end: end
            )

            Task { @MainActor in
                self.dailySteps = collectedItems
            }
        }

        healthStore.execute(query)
    }

    private nonisolated static func makeDailySteps(
        from results: HKStatisticsCollection?,
        start: Date,
        end: Date
    ) -> [DailySteps] {
        var items: [DailySteps] = []

        results?.enumerateStatistics(from: start, to: end) { statistics, _ in
            let steps = statistics
                .sumQuantity()?
                .doubleValue(for: HKUnit.count()) ?? 0

            items.append(
                DailySteps(
                    date: statistics.startDate,
                    steps: Int(steps)
                )
            )
        }

        return items
    }

    func fetchAverageHeartRateToday() async {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else {
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: Date(),
            options: []
        )

        let query = HKStatisticsQuery(
            quantityType: heartRateType,
            quantitySamplePredicate: predicate,
            options: .discreteAverage
        ) { _, result, error in
            if let error {
                Task { @MainActor in
                    self.errorMessage = "Ошибка чтения пульса: \(error.localizedDescription)"
                }
                return
            }

            let bpm = result?
                .averageQuantity()?
                .doubleValue(for: HKUnit.count().unitDivided(by: .minute()))

            Task { @MainActor in
                self.averageHeartRateToday = bpm.map { Int($0) }
            }
        }

        healthStore.execute(query)
    }

    func fetchSleepLastNight() async {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return
        }

        let calendar = Calendar.current
        let now = Date()

        guard let start = calendar.date(byAdding: .hour, value: -36, to: now) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: now,
            options: []
        )

        let sort = NSSortDescriptor(
            key: HKSampleSortIdentifierStartDate,
            ascending: false
        )

        let query = HKSampleQuery(
            sampleType: sleepType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if let error {
                Task { @MainActor in
                    self.errorMessage = "Ошибка чтения сна: \(error.localizedDescription)"
                }
                return
            }

            let sleepSamples = samples as? [HKCategorySample] ?? []

            let asleepValues: Set<Int> = [
                HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                HKCategoryValueSleepAnalysis.asleepREM.rawValue
            ]

            let totalSeconds = sleepSamples
                .filter { asleepValues.contains($0.value) }
                .reduce(0.0) { sum, sample in
                    sum + sample.endDate.timeIntervalSince(sample.startDate)
                }

            Task { @MainActor in
                self.sleepLastNightMinutes = Int(totalSeconds / 60)
            }
        }

        healthStore.execute(query)
    }

    func fetchDailySleep(from startDate: Date, to endDate: Date) async {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return
        }

        let calendar = Calendar.current

        let start = calendar.startOfDay(for: startDate)
        let endStartOfDay = calendar.startOfDay(for: endDate)

        guard let end = calendar.date(byAdding: .day, value: 1, to: endStartOfDay) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: end,
            options: []
        )

        let sort = NSSortDescriptor(
            key: HKSampleSortIdentifierStartDate,
            ascending: true
        )

        let query = HKSampleQuery(
            sampleType: sleepType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if let error {
                Task { @MainActor in
                    self.errorMessage = "Ошибка чтения истории сна: \(error.localizedDescription)"
                }
                return
            }

            let sleepSamples = samples as? [HKCategorySample] ?? []

            let collectedItems = Self.makeDailySleep(
                from: sleepSamples,
                start: start,
                end: end
            )

            Task { @MainActor in
                self.dailySleep = collectedItems
            }
        }

        healthStore.execute(query)
    }

    private nonisolated static func makeDailySleep(
        from samples: [HKCategorySample],
        start: Date,
        end: Date
    ) -> [DailySleep] {
        let calendar = Calendar.current

        let asleepValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]

        let sleepSamples = samples.filter { asleepValues.contains($0.value) }

        var result: [DailySleep] = []
        var currentDay = calendar.startOfDay(for: start)

        while currentDay < end {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: currentDay) else {
                break
            }

            let totalSeconds = sleepSamples.reduce(0.0) { sum, sample in
                let overlapStart = max(sample.startDate, currentDay)
                let overlapEnd = min(sample.endDate, nextDay)

                if overlapEnd > overlapStart {
                    return sum + overlapEnd.timeIntervalSince(overlapStart)
                } else {
                    return sum
                }
            }

            result.append(
                DailySleep(
                    date: currentDay,
                    minutes: Int(totalSeconds / 60)
                )
            )

            currentDay = nextDay
        }

        return result
    }
}
