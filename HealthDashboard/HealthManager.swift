import Foundation
import HealthKit
import Combine

@MainActor
final class HealthManager: ObservableObject {
    private let healthStore = HKHealthStore()

    @Published var stepsToday: Int = 0
    @Published var averageHeartRateToday: Int?
    @Published var sleepLastNightMinutes: Int?
    @Published var latestWeightKg: Double?
    @Published var latestBodyFatPercentage: Double?
    @Published var nutritionToday = NutritionSummary()
    @Published var dashboardSteps: Int?
    @Published var dashboardAverageHeartRate: Int?
    @Published var dashboardSleep: DailySleep?
    @Published var dashboardWeightKg: Double?
    @Published var dashboardBodyFatPercentage: Double?
    @Published var dashboardNutrition = NutritionSummary()

    @Published var dailySteps: [DailySteps] = []
    @Published var dailySleep: [DailySleep] = []
    @Published var weightHistory: [BodyMeasurement] = []
    @Published var bodyFatHistory: [BodyMeasurement] = []

    @Published var errorMessage: String?

    func requestAuthorization() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            errorMessage = String(localized: "health.error.noHealthKit")
            return
        }

        let readTypes = Self.readTypesForSupportedMetrics()

        guard !readTypes.isEmpty else {
            errorMessage = String(localized: "health.error.types")
            return
        }

        do {
            try await healthStore.requestAuthorization(
                toShare: [],
                read: readTypes
            )

            await fetchDashboardData(for: Date())
        } catch {
            errorMessage = Self.localizedError(
                key: "health.error.authorization",
                error: error
            )
        }
    }

    func fetchDashboardData(for date: Date = Date()) async {
        await fetchSteps(for: date)
        await fetchAverageHeartRate(for: date)
        await fetchSleep(for: date)
        await fetchWeight(asOf: date)
        await fetchBodyFatPercentage(asOf: date)
        await fetchNutrition(for: date)
    }

    func fetchStepsToday() async {
        await fetchSteps(for: Date())
    }

    func fetchSteps(for date: Date) async {
        guard let stepsType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: []
        )

        let query = HKStatisticsQuery(
            quantityType: stepsType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { _, result, error in
            if let error {
                print(Self.localizedError(key: "health.error.read.steps", error: error))
                return
            }

            let steps = result?
                .sumQuantity()?
                .doubleValue(for: HKUnit.count()) ?? 0

            Task { @MainActor in
                let intSteps = Int(steps)
                self.dashboardSteps = intSteps > 0 ? intSteps : nil

                if Calendar.current.isDateInToday(date) {
                    self.stepsToday = intSteps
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
                print(Self.localizedError(key: "health.error.history.steps", error: error))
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

    func fetchAverageHeartRateToday() async {
        await fetchAverageHeartRate(for: Date())
    }

    func fetchAverageHeartRate(for date: Date) async {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate) else {
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: []
        )

        let query = HKStatisticsQuery(
            quantityType: heartRateType,
            quantitySamplePredicate: predicate,
            options: .discreteAverage
        ) { _, result, error in
            if let error {
                print(Self.localizedError(key: "health.error.read.heartRate", error: error))
                return
            }

            let bpm = result?
                .averageQuantity()?
                .doubleValue(for: HKUnit.count().unitDivided(by: .minute()))

            Task { @MainActor in
                let value = bpm.map { Int($0) }
                self.dashboardAverageHeartRate = value

                if Calendar.current.isDateInToday(date) {
                    self.averageHeartRateToday = value
                }
            }
        }

        healthStore.execute(query)
    }

    func fetchSleepLastNight() async {
        await fetchSleep(for: Date())
    }

    func fetchSleep(for date: Date) async {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return
        }

        let calendar = Calendar.current
        let displayStart = calendar.startOfDay(for: date)
        let start = calendar.date(byAdding: .day, value: -1, to: displayStart) ?? displayStart

        guard let end = calendar.date(byAdding: .day, value: 1, to: displayStart) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: start,
            end: end,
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
                print(Self.localizedError(key: "health.error.read.sleep", error: error))
                return
            }

            let sleepSamples = samples as? [HKCategorySample] ?? []
            let sleepDay = Self.makeDailySleep(
                from: sleepSamples,
                start: displayStart,
                end: end
            ).first

            Task { @MainActor in
                if let sleepDay, sleepDay.minutes > 0 {
                    self.dashboardSleep = sleepDay
                } else {
                    self.dashboardSleep = nil
                }

                if Calendar.current.isDateInToday(date) {
                    self.sleepLastNightMinutes = sleepDay?.minutes
                }
            }
        }

        healthStore.execute(query)
    }

    func fetchDailySleep(from startDate: Date, to endDate: Date) async {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            return
        }

        let calendar = Calendar.current

        let displayStart = calendar.startOfDay(for: startDate)
        let start = calendar.date(byAdding: .day, value: -1, to: displayStart) ?? displayStart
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
                print(Self.localizedError(key: "health.error.history.sleep", error: error))
                return
            }

            let sleepSamples = samples as? [HKCategorySample] ?? []
            let collectedItems = Self.makeDailySleep(
                from: sleepSamples,
                start: displayStart,
                end: end
            )

            Task { @MainActor in
                self.dailySleep = collectedItems
            }
        }

        healthStore.execute(query)
    }

    func fetchLatestWeight() async {
        await fetchWeight(asOf: Date())
    }

    func fetchWeight(asOf date: Date) async {
        fetchLatestQuantity(
            identifier: .bodyMass,
            unit: .gramUnit(with: .kilo),
            errorKey: "health.error.read.weight",
            asOf: date
        ) { value in
            self.dashboardWeightKg = value
            self.latestWeightKg = value
        }
    }

    func fetchLatestBodyFatPercentage() async {
        await fetchBodyFatPercentage(asOf: Date())
    }

    func fetchBodyFatPercentage(asOf date: Date) async {
        fetchLatestQuantity(
            identifier: .bodyFatPercentage,
            unit: .percent(),
            errorKey: "health.error.read.bodyFat",
            asOf: date
        ) { value in
            let percent = value * 100
            self.dashboardBodyFatPercentage = percent
            self.latestBodyFatPercentage = percent
        }
    }

    func fetchNutritionToday() async {
        await fetchNutrition(for: Date())
    }

    func fetchNutrition(for date: Date) async {
        dashboardNutrition = NutritionSummary()

        fetchTodayCumulativeQuantity(
            identifier: .dietaryEnergyConsumed,
            unit: .kilocalorie(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let calories = Int(value.rounded())
            self.dashboardNutrition.calories = calories > 0 ? calories : nil

            if Calendar.current.isDateInToday(date) {
                self.nutritionToday.calories = self.dashboardNutrition.calories
            }
        }

        fetchTodayCumulativeQuantity(
            identifier: .dietaryProtein,
            unit: .gram(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let protein = Int(value.rounded())
            self.dashboardNutrition.protein = protein > 0 ? protein : nil

            if Calendar.current.isDateInToday(date) {
                self.nutritionToday.protein = self.dashboardNutrition.protein
            }
        }

        fetchTodayCumulativeQuantity(
            identifier: .dietaryCarbohydrates,
            unit: .gram(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let carbs = Int(value.rounded())
            self.dashboardNutrition.carbs = carbs > 0 ? carbs : nil

            if Calendar.current.isDateInToday(date) {
                self.nutritionToday.carbs = self.dashboardNutrition.carbs
            }
        }

        fetchTodayCumulativeQuantity(
            identifier: .dietaryFatTotal,
            unit: .gram(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let fat = Int(value.rounded())
            self.dashboardNutrition.fat = fat > 0 ? fat : nil

            if Calendar.current.isDateInToday(date) {
                self.nutritionToday.fat = self.dashboardNutrition.fat
            }
        }
    }

    func fetchWeightHistory(from startDate: Date, to endDate: Date) async {
        fetchBodyMeasurementHistory(
            identifier: .bodyMass,
            unit: .gramUnit(with: .kilo),
            from: startDate,
            to: endDate,
            errorKey: "health.error.read.weight"
        ) { measurements in
            self.weightHistory = measurements
        }
    }

    func fetchBodyFatHistory(from startDate: Date, to endDate: Date) async {
        fetchBodyMeasurementHistory(
            identifier: .bodyFatPercentage,
            unit: .percent(),
            from: startDate,
            to: endDate,
            errorKey: "health.error.read.bodyFat"
        ) { measurements in
            self.bodyFatHistory = measurements.map {
                BodyMeasurement(date: $0.date, value: $0.value * 100)
            }
        }
    }

    private nonisolated static var asleepValues: Set<Int> {
        [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]
    }

    private nonisolated static func readTypesForSupportedMetrics() -> Set<HKObjectType> {
        var types = Set<HKObjectType>()

        for metric in HealthMetricKind.allCases {
            switch metric {
            case .steps:
                insertQuantityType(.stepCount, into: &types)
            case .sleep:
                if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
                    types.insert(sleepType)
                }
            case .heartRate:
                insertQuantityType(.heartRate, into: &types)
            case .weight:
                insertQuantityType(.bodyMass, into: &types)
            case .bodyFat:
                insertQuantityType(.bodyFatPercentage, into: &types)
            case .nutrition:
                insertQuantityType(.dietaryEnergyConsumed, into: &types)
                insertQuantityType(.dietaryProtein, into: &types)
                insertQuantityType(.dietaryCarbohydrates, into: &types)
                insertQuantityType(.dietaryFatTotal, into: &types)
            }
        }

        return types
    }

    private nonisolated static func insertQuantityType(
        _ identifier: HKQuantityTypeIdentifier,
        into types: inout Set<HKObjectType>
    ) {
        if let quantityType = HKObjectType.quantityType(forIdentifier: identifier) {
            types.insert(quantityType)
        }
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

    private nonisolated static func makeDailySleep(
        from samples: [HKCategorySample],
        start: Date,
        end: Date
    ) -> [DailySleep] {
        let calendar = Calendar.current
        let sleepSamples = samples.filter { asleepValues.contains($0.value) }
        let groupedSamples = Dictionary(grouping: sleepSamples) { sample in
            calendar.startOfDay(for: sample.endDate)
        }

        var result: [DailySleep] = []
        var currentDay = calendar.startOfDay(for: start)

        while currentDay < end {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: currentDay) else {
                break
            }

            let daySamples = groupedSamples[currentDay] ?? []
            let stageSamples = daySamples.map { sample in
                (sample, sample.startDate, sample.endDate)
            }

            let totalSeconds = stageSamples.reduce(0.0) { sum, item in
                sum + item.2.timeIntervalSince(item.1)
            }

            result.append(
                DailySleep(
                    date: currentDay,
                    minutes: Int(totalSeconds / 60),
                    bedTime: stageSamples.map(\.1).min(),
                    wakeTime: stageSamples.map(\.2).max(),
                    coreMinutes: stageMinutes(
                        from: stageSamples,
                        matching: HKCategoryValueSleepAnalysis.asleepCore.rawValue
                    ),
                    deepMinutes: stageMinutes(
                        from: stageSamples,
                        matching: HKCategoryValueSleepAnalysis.asleepDeep.rawValue
                    ),
                    remMinutes: stageMinutes(
                        from: stageSamples,
                        matching: HKCategoryValueSleepAnalysis.asleepREM.rawValue
                    ),
                    unspecifiedMinutes: stageMinutes(
                        from: stageSamples,
                        matching: HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue
                    )
                )
            )

            currentDay = nextDay
        }

        return result
    }

    private nonisolated static func stageMinutes(
        from samples: [(HKCategorySample, Date, Date)],
        matching value: Int
    ) -> Int {
        let seconds = samples
            .filter { $0.0.value == value }
            .reduce(0.0) { sum, item in
                sum + item.2.timeIntervalSince(item.1)
            }

        return Int(seconds / 60)
    }

    private func fetchTodayCumulativeQuantity(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        errorKey: String,
        date: Date,
        assign: @escaping @MainActor (Double) -> Void
    ) {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else {
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return
        }

        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: endOfDay,
            options: []
        )

        let query = HKStatisticsQuery(
            quantityType: quantityType,
            quantitySamplePredicate: predicate,
            options: .cumulativeSum
        ) { _, result, error in
            if let error {
                print(Self.localizedError(key: errorKey, error: error))
                return
            }

            let value = result?
                .sumQuantity()?
                .doubleValue(for: unit) ?? 0

            Task { @MainActor in
                assign(value)
            }
        }

        healthStore.execute(query)
    }

    private func fetchLatestQuantity(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        errorKey: String,
        asOf date: Date,
        assign: @escaping @MainActor (Double) -> Void
    ) {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else {
            return
        }

        let sort = NSSortDescriptor(
            key: HKSampleSortIdentifierEndDate,
            ascending: false
        )

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)

        let predicate = HKQuery.predicateForSamples(
            withStart: nil,
            end: endOfDay,
            options: []
        )

        let query = HKSampleQuery(
            sampleType: quantityType,
            predicate: predicate,
            limit: 1,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if let error {
                print(Self.localizedError(key: errorKey, error: error))
                return
            }

            guard let sample = samples?.first as? HKQuantitySample else {
                return
            }

            let value = sample.quantity.doubleValue(for: unit)

            Task { @MainActor in
                assign(value)
            }
        }

        healthStore.execute(query)
    }

    private func fetchBodyMeasurementHistory(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        from startDate: Date,
        to endDate: Date,
        errorKey: String,
        assign: @escaping @MainActor ([BodyMeasurement]) -> Void
    ) {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else {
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
            key: HKSampleSortIdentifierEndDate,
            ascending: true
        )

        let query = HKSampleQuery(
            sampleType: quantityType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if let error {
                print(Self.localizedError(key: errorKey, error: error))
                return
            }

            let quantitySamples = samples as? [HKQuantitySample] ?? []
            let measurements = Self.makeDailyMeasurements(
                from: quantitySamples,
                unit: unit
            )

            Task { @MainActor in
                assign(measurements)
            }
        }

        healthStore.execute(query)
    }

    private nonisolated static func makeDailyMeasurements(
        from samples: [HKQuantitySample],
        unit: HKUnit
    ) -> [BodyMeasurement] {
        let calendar = Calendar.current
        let groupedSamples = Dictionary(grouping: samples) { sample in
            calendar.startOfDay(for: sample.endDate)
        }

        return groupedSamples
            .compactMap { date, samples -> BodyMeasurement? in
                guard let latestSample = samples.max(by: { $0.endDate < $1.endDate }) else {
                    return nil
                }

                return BodyMeasurement(
                    date: date,
                    value: latestSample.quantity.doubleValue(for: unit)
                )
            }
            .sorted { $0.date < $1.date }
    }

    private nonisolated static func localizedError(key: String, error: Error) -> String {
        String(
            format: String(localized: String.LocalizationValue(key)),
            error.localizedDescription
        )
    }
}
