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
    @Published var previousDashboardSteps: Int?
    @Published var previousDashboardSleep: DailySleep?
    @Published var previousDashboardWeightKg: Double?
    @Published var previousDashboardBodyFatPercentage: Double?
    @Published var previousDashboardNutrition = NutritionSummary()
    @Published var dashboardStepsTrend: [DailySteps] = []
    @Published var dashboardSleepTrend: [DailySleep] = []
    @Published var dashboardWeightTrend: [BodyMeasurement] = []
    @Published var dashboardNutritionTrend: [DailyNutrition] = []
    @Published var dashboardGoals = DashboardGoals()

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
        await fetchDashboardComparisonData(for: date)
        await fetchDashboardTrendData(endingAt: date)
    }

    func fetchDashboardComparisonData(for date: Date) async {
        guard let previousDate = Calendar.current.date(byAdding: .day, value: -1, to: date) else {
            return
        }

        await fetchStepsValue(for: previousDate) { value in
            self.previousDashboardSteps = value
        }

        await fetchSleepValue(for: previousDate) { value in
            self.previousDashboardSleep = value
        }

        await fetchLatestQuantityValue(
            identifier: .bodyMass,
            unit: .gramUnit(with: .kilo),
            asOf: previousDate
        ) { value in
            self.previousDashboardWeightKg = value
        }

        await fetchLatestQuantityValue(
            identifier: .bodyFatPercentage,
            unit: .percent(),
            asOf: previousDate
        ) { value in
            self.previousDashboardBodyFatPercentage = value.map { $0 * 100 }
        }

        await fetchNutritionValue(for: previousDate) { value in
            self.previousDashboardNutrition = value
        }
    }

    func fetchDashboardTrendData(endingAt date: Date) async {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: date)
        let start = calendar.date(byAdding: .day, value: -6, to: end) ?? end

        fetchDailySteps(from: start, to: end) { items in
            self.dashboardStepsTrend = items
        }

        fetchDailySleep(from: start, to: end) { items in
            self.dashboardSleepTrend = items
        }

        fetchBodyMeasurementHistory(
            identifier: .bodyMass,
            unit: .gramUnit(with: .kilo),
            from: start,
            to: end,
            errorKey: "health.error.read.weight"
        ) { measurements in
            self.dashboardWeightTrend = measurements
        }

        fetchDailyNutrition(from: start, to: end) { items in
            self.dashboardNutritionTrend = items
        }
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
        fetchDailySteps(from: startDate, to: endDate) { items in
            self.dailySteps = items
        }
    }

    private func fetchDailySteps(
        from startDate: Date,
        to endDate: Date,
        assign: @escaping @MainActor ([DailySteps]) -> Void
    ) {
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
                assign(collectedItems)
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
        fetchDailySleep(from: startDate, to: endDate) { items in
            self.dailySleep = items
        }
    }

    private func fetchDailySleep(
        from startDate: Date,
        to endDate: Date,
        assign: @escaping @MainActor ([DailySleep]) -> Void
    ) {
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
                assign(collectedItems)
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

        fetchDayCumulativeQuantity(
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

        fetchDayCumulativeQuantity(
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

        fetchDayCumulativeQuantity(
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

        fetchDayCumulativeQuantity(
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

    func fetchDailyNutrition(from startDate: Date, to endDate: Date) async {
        fetchDailyNutrition(from: startDate, to: endDate) { items in
            self.dashboardNutritionTrend = items
        }
    }

    private func fetchDailyNutrition(
        from startDate: Date,
        to endDate: Date,
        assign: @escaping @MainActor ([DailyNutrition]) -> Void
    ) {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: startDate)
        let endStartOfDay = calendar.startOfDay(for: endDate)

        guard let end = calendar.date(byAdding: .day, value: 1, to: endStartOfDay) else {
            return
        }

        var summaries: [Date: NutritionSummary] = [:]
        let group = DispatchGroup()

        func fetch(
            identifier: HKQuantityTypeIdentifier,
            unit: HKUnit,
            update: @escaping (inout NutritionSummary, Int) -> Void
        ) {
            group.enter()
            fetchDailyCumulativeQuantity(
                identifier: identifier,
                unit: unit,
                from: start,
                to: end
            ) { values in
                for (date, value) in values {
                    var summary = summaries[date] ?? NutritionSummary()
                    update(&summary, Int(value.rounded()))
                    summaries[date] = summary
                }

                group.leave()
            }
        }

        fetch(identifier: .dietaryEnergyConsumed, unit: .kilocalorie()) { summary, value in
            summary.calories = value > 0 ? value : nil
        }

        fetch(identifier: .dietaryProtein, unit: .gram()) { summary, value in
            summary.protein = value > 0 ? value : nil
        }

        fetch(identifier: .dietaryCarbohydrates, unit: .gram()) { summary, value in
            summary.carbs = value > 0 ? value : nil
        }

        fetch(identifier: .dietaryFatTotal, unit: .gram()) { summary, value in
            summary.fat = value > 0 ? value : nil
        }

        group.notify(queue: .main) {
            var items: [DailyNutrition] = []
            var currentDay = start

            while currentDay < end {
                let summary = summaries[currentDay] ?? NutritionSummary()
                items.append(
                    DailyNutrition(
                        date: currentDay,
                        calories: summary.calories ?? 0,
                        protein: summary.protein ?? 0,
                        carbs: summary.carbs ?? 0,
                        fat: summary.fat ?? 0
                    )
                )

                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: currentDay) else {
                    break
                }

                currentDay = nextDay
            }

            assign(items)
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

    private func fetchStepsValue(
        for date: Date,
        assign: @escaping @MainActor (Int?) -> Void
    ) async {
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

            let steps = Int(result?.sumQuantity()?.doubleValue(for: HKUnit.count()) ?? 0)

            Task { @MainActor in
                assign(steps > 0 ? steps : nil)
            }
        }

        healthStore.execute(query)
    }

    private func fetchSleepValue(
        for date: Date,
        assign: @escaping @MainActor (DailySleep?) -> Void
    ) async {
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

        let query = HKSampleQuery(
            sampleType: sleepType,
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sortDescriptors: nil
        ) { _, samples, error in
            if let error {
                print(Self.localizedError(key: "health.error.read.sleep", error: error))
                return
            }

            let sleepSamples = samples as? [HKCategorySample] ?? []
            let sleep = Self.makeDailySleep(
                from: sleepSamples,
                start: displayStart,
                end: end
            ).first

            Task { @MainActor in
                assign((sleep?.minutes ?? 0) > 0 ? sleep : nil)
            }
        }

        healthStore.execute(query)
    }

    private func fetchNutritionValue(
        for date: Date,
        assign: @escaping @MainActor (NutritionSummary) -> Void
    ) async {
        var summary = NutritionSummary()

        fetchDayCumulativeQuantity(
            identifier: .dietaryEnergyConsumed,
            unit: .kilocalorie(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let calories = Int(value.rounded())
            summary.calories = calories > 0 ? calories : nil
            assign(summary)
        }

        fetchDayCumulativeQuantity(
            identifier: .dietaryProtein,
            unit: .gram(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let protein = Int(value.rounded())
            summary.protein = protein > 0 ? protein : nil
            assign(summary)
        }

        fetchDayCumulativeQuantity(
            identifier: .dietaryCarbohydrates,
            unit: .gram(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let carbs = Int(value.rounded())
            summary.carbs = carbs > 0 ? carbs : nil
            assign(summary)
        }

        fetchDayCumulativeQuantity(
            identifier: .dietaryFatTotal,
            unit: .gram(),
            errorKey: "health.error.read.nutrition",
            date: date
        ) { value in
            let fat = Int(value.rounded())
            summary.fat = fat > 0 ? fat : nil
            assign(summary)
        }
    }

    private func fetchLatestQuantityValue(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        asOf date: Date,
        assign: @escaping @MainActor (Double?) -> Void
    ) async {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else {
            return
        }

        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)

        let predicate = HKQuery.predicateForSamples(
            withStart: nil,
            end: endOfDay,
            options: []
        )

        let sort = NSSortDescriptor(
            key: HKSampleSortIdentifierEndDate,
            ascending: false
        )

        let query = HKSampleQuery(
            sampleType: quantityType,
            predicate: predicate,
            limit: 1,
            sortDescriptors: [sort]
        ) { _, samples, error in
            if let error {
                print(error.localizedDescription)
                return
            }

            let sample = samples?.first as? HKQuantitySample
            let value = sample?.quantity.doubleValue(for: unit)

            Task { @MainActor in
                assign(value)
            }
        }

        healthStore.execute(query)
    }

    private func fetchDailyCumulativeQuantity(
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        from start: Date,
        to end: Date,
        assign: @escaping ([Date: Double]) -> Void
    ) {
        guard let quantityType = HKQuantityType.quantityType(forIdentifier: identifier) else {
            assign([:])
            return
        }

        let query = HKStatisticsCollectionQuery(
            quantityType: quantityType,
            quantitySamplePredicate: HKQuery.predicateForSamples(
                withStart: start,
                end: end,
                options: []
            ),
            options: .cumulativeSum,
            anchorDate: start,
            intervalComponents: DateComponents(day: 1)
        )

        query.initialResultsHandler = { _, results, error in
            if let error {
                print(Self.localizedError(key: "health.error.read.nutrition", error: error))
                assign([:])
                return
            }

            var values: [Date: Double] = [:]

            results?.enumerateStatistics(from: start, to: end) { statistics, _ in
                values[statistics.startDate] = statistics
                    .sumQuantity()?
                    .doubleValue(for: unit) ?? 0
            }

            assign(values)
        }

        healthStore.execute(query)
    }

    private func fetchDayCumulativeQuantity(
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
