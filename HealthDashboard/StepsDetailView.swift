import SwiftUI
import Charts

struct StepsDetailView: View {
    @ObservedObject var healthManager: HealthManager

    @State private var startDate: Date = Calendar.current.date(
        byAdding: .day,
        value: -7,
        to: Date()
    ) ?? Date()

    @State private var endDate: Date = Date()

    private var averageSteps: Int {
        guard !healthManager.dailySteps.isEmpty else {
            return 0
        }

        let total = healthManager.dailySteps.reduce(0) { sum, item in
            sum + item.steps
        }

        return total / healthManager.dailySteps.count
    }

    private var totalSteps: Int {
        healthManager.dailySteps.reduce(0) { sum, item in
            sum + item.steps
        }
    }

    private var maxStepsItem: DailySteps? {
        healthManager.dailySteps.max { first, second in
            first.steps < second.steps
        }
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    DatePicker(
                        String(localized: "common.from"),
                        selection: $startDate,
                        displayedComponents: .date
                    )

                    DatePicker(
                        String(localized: "common.to"),
                        selection: $endDate,
                        displayedComponents: .date
                    )
                }
                .padding(20)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))

                VStack(alignment: .leading, spacing: 16) {
                    Text("details.steps.chartTitle")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Chart(healthManager.dailySteps) { item in
                        BarMark(
                            x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                            y: .value(String(localized: "chart.axis.steps"), item.steps)
                        )
                    }
                    .frame(height: 260)
                }
                .padding(20)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))

                DashboardCard(
                    title: String(localized: "details.steps.periodTotal"),
                    value: "\(totalSteps)",
                    subtitle: String(localized: "details.steps.periodTotalSubtitle"),
                    size: .compact
                )

                DashboardCard(
                    title: String(localized: "details.steps.average"),
                    value: "\(averageSteps)",
                    subtitle: String(localized: "details.steps.averageSubtitle"),
                    size: .compact
                )

                if let maxStepsItem {
                    DashboardCard(
                        title: String(localized: "details.steps.maximum"),
                        value: "\(maxStepsItem.steps)",
                        subtitle: dateFormatter.string(from: maxStepsItem.date),
                        size: .compact
                    )
                }
            }
            .padding()
        }
        .navigationTitle(String(localized: "details.steps.title"))
        .background(Color(.systemGroupedBackground))
        .task {
            await healthManager.fetchDailySteps(
                from: startDate,
                to: endDate
            )
        }
        .onChange(of: startDate) {
            Task {
                await healthManager.fetchDailySteps(
                    from: startDate,
                    to: endDate
                )
            }
        }
        .onChange(of: endDate) {
            Task {
                await healthManager.fetchDailySteps(
                    from: startDate,
                    to: endDate
                )
            }
        }
    }
}
