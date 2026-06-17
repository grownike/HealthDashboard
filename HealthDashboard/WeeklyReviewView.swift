import SwiftUI

struct WeeklyReviewView: View {
    @ObservedObject var healthManager: HealthManager

    private var calendar: Calendar {
        .current
    }

    private var endDate: Date {
        Date()
    }

    private var currentWeekStart: Date {
        calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: endDate)) ?? endDate
    }

    private var previousWeekStart: Date {
        calendar.date(byAdding: .day, value: -13, to: calendar.startOfDay(for: endDate)) ?? endDate
    }

    private var currentSteps: [DailySteps] {
        healthManager.dailySteps.filter { $0.date >= currentWeekStart }
    }

    private var previousSteps: [DailySteps] {
        healthManager.dailySteps.filter { $0.date < currentWeekStart }
    }

    private var currentSleep: [DailySleep] {
        healthManager.dailySleep.filter { $0.date >= currentWeekStart && $0.minutes > 0 }
    }

    private var currentWeight: [BodyMeasurement] {
        healthManager.weightHistory.filter { $0.date >= currentWeekStart }
    }

    private var averageSleep: Int {
        guard !currentSleep.isEmpty else {
            return 0
        }

        return currentSleep.reduce(0) { $0 + $1.minutes } / currentSleep.count
    }

    private var stepsChange: Int? {
        let current = currentSteps.reduce(0) { $0 + $1.steps }
        let previous = previousSteps.reduce(0) { $0 + $1.steps }

        guard previous > 0 else {
            return nil
        }

        return Int((Double(current - previous) / Double(previous) * 100).rounded())
    }

    private var weightChange: Double? {
        guard let first = currentWeight.first?.value,
              let last = currentWeight.last?.value else {
            return nil
        }

        return last - first
    }

    private var bestStepsDay: DailySteps? {
        currentSteps.max { $0.steps < $1.steps }
    }

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 10
            ) {
                reviewCard(
                    title: String(localized: "weekly.averageSleep"),
                    value: formatSleep(averageSleep)
                )

                reviewCard(
                    title: String(localized: "weekly.stepsChange"),
                    value: stepsChange.map { String(format: "%+d%%", $0) } ?? "—"
                )

                reviewCard(
                    title: String(localized: "weekly.weightChange"),
                    value: weightChange.map { String(format: "%+.1f кг", $0) } ?? "—"
                )

                reviewCard(
                    title: String(localized: "weekly.bestDay"),
                    value: bestStepsDay.map { weekdayFormatter.string(from: $0.date) } ?? "—"
                )
            }
            .padding(12)
        }
        .navigationTitle(String(localized: "weekly.title"))
        .background(Color(.systemGroupedBackground))
        .task {
            await fetchReview()
        }
    }

    private func reviewCard(title: String, value: String) -> some View {
        DashboardCard(
            title: title,
            value: value,
            subtitle: String(localized: "weekly.lastSevenDays"),
            size: .compact,
            accent: .blue
        )
    }

    private func fetchReview() async {
        await healthManager.fetchDailySteps(from: previousWeekStart, to: endDate)
        await healthManager.fetchDailySleep(from: previousWeekStart, to: endDate)
        await healthManager.fetchWeightHistory(from: previousWeekStart, to: endDate)
    }

    private func formatSleep(_ minutes: Int) -> String {
        guard minutes > 0 else {
            return "—"
        }

        return String(
            format: String(localized: "format.sleep.hoursMinutes"),
            minutes / 60,
            minutes % 60
        )
    }

    private var weekdayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE"
        return formatter
    }
}
