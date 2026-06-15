import SwiftUI

struct ContentView: View {
    @StateObject private var healthManager = HealthManager()

    private func formatSleep(_ minutes: Int?) -> String {
        guard let minutes else {
            return "—"
        }

        let hours = minutes / 60
        let mins = minutes % 60

        return "\(hours)ч \(mins)м"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    NavigationLink {
                        StepsDetailView(healthManager: healthManager)
                    } label: {
                        DashboardCard(
                            title: "Шаги сегодня",
                            value: "\(healthManager.stepsToday)",
                            subtitle: "данные из Apple Health"
                        )
                    }
                    .buttonStyle(.plain)

                    DashboardCard(
                        title: "Пульс",
                        value: healthManager.averageHeartRateToday.map { "\($0)" } ?? "—",
                        subtitle: "средний за сегодня"
                    )

                    NavigationLink {
                        SleepDetailView(healthManager: healthManager)
                    } label: {
                        DashboardCard(
                            title: "Сон",
                            value: formatSleep(healthManager.sleepLastNightMinutes),
                            subtitle: "за последние 36 часов"
                        )
                    }
                    .buttonStyle(.plain)

                    if let errorMessage = healthManager.errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                }
                .padding()
            }
            .navigationTitle("Dashboard")
            .background(Color(.systemGroupedBackground))
            .task {
                await healthManager.requestAuthorization()
            }
        }
    }
}

#Preview {
    ContentView()
}
