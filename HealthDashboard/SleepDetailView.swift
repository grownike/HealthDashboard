import SwiftUI
import Charts

struct SleepDetailView: View {
    @ObservedObject var healthManager: HealthManager

    @State private var startDate: Date = Calendar.current.date(
        byAdding: .day,
        value: -7,
        to: Date()
    ) ?? Date()

    @State private var endDate: Date = Date()

    private var averageSleepMinutes: Int {
        let nonZeroDays = healthManager.dailySleep.filter { $0.minutes > 0 }

        guard !nonZeroDays.isEmpty else {
            return 0
        }

        let total = nonZeroDays.reduce(0) { sum, item in
            sum + item.minutes
        }

        return total / nonZeroDays.count
    }

    private var maxSleepItem: DailySleep? {
        healthManager.dailySleep.max { first, second in
            first.minutes < second.minutes
        }
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }

    private func formatSleep(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60

        return "\(hours)ч \(mins)м"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    DatePicker(
                        "От",
                        selection: $startDate,
                        displayedComponents: .date
                    )

                    DatePicker(
                        "До",
                        selection: $endDate,
                        displayedComponents: .date
                    )
                }
                .padding(20)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))

                VStack(alignment: .leading, spacing: 16) {
                    Text("Сон по дням")
                        .font(.headline)
                        .foregroundStyle(.secondary)

                    Chart(healthManager.dailySleep) { item in
                        BarMark(
                            x: .value("Дата", item.date, unit: .day),
                            y: .value("Сон", Double(item.minutes) / 60.0)
                        )
                    }
                    .frame(height: 260)
                }
                .padding(20)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 24))

                DashboardCard(
                    title: "В среднем за период",
                    value: formatSleep(averageSleepMinutes),
                    subtitle: "за ночь"
                )

                if let maxSleepItem {
                    DashboardCard(
                        title: "Максимум за период",
                        value: formatSleep(maxSleepItem.minutes),
                        subtitle: dateFormatter.string(from: maxSleepItem.date)
                    )
                }
            }
            .padding()
        }
        .navigationTitle("Сон")
        .background(Color(.systemGroupedBackground))
        .task {
            await healthManager.fetchDailySleep(
                from: startDate,
                to: endDate
            )
        }
        .onChange(of: startDate) {
            Task {
                await healthManager.fetchDailySleep(
                    from: startDate,
                    to: endDate
                )
            }
        }
        .onChange(of: endDate) {
            Task {
                await healthManager.fetchDailySleep(
                    from: startDate,
                    to: endDate
                )
            }
        }
    }
}
