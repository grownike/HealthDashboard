import SwiftUI
import Charts

struct BodyMeasurementDetailView: View {
    enum Metric {
        case weight
        case bodyFat

        var titleKey: String {
            switch self {
            case .weight:
                "dashboard.weight.title"
            case .bodyFat:
                "dashboard.bodyFat.title"
            }
        }

        var axisKey: String {
            switch self {
            case .weight:
                "chart.axis.weight"
            case .bodyFat:
                "chart.axis.bodyFat"
            }
        }

        var accent: Color {
            switch self {
            case .weight:
                .teal
            case .bodyFat:
                .orange
            }
        }
    }

    @ObservedObject var healthManager: HealthManager
    let metric: Metric

    @State private var startDate: Date = Calendar.current.date(
        byAdding: .month,
        value: -1,
        to: Date()
    ) ?? Date()

    @State private var endDate: Date = Date()

    private var measurements: [BodyMeasurement] {
        switch metric {
        case .weight:
            healthManager.weightHistory
        case .bodyFat:
            healthManager.bodyFatHistory
        }
    }

    private var latestMeasurement: BodyMeasurement? {
        measurements.max { $0.date < $1.date }
    }

    private var averageValue: Double? {
        guard !measurements.isEmpty else {
            return nil
        }

        let total = measurements.reduce(0.0) { sum, item in
            sum + item.value
        }

        return total / Double(measurements.count)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                VStack(spacing: 10) {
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
                .panelStyle()

                VStack(alignment: .leading, spacing: 10) {
                    Text(String(localized: String.LocalizationValue(metric.titleKey)))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Chart(measurements) { item in
                        LineMark(
                            x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                            y: .value(String(localized: String.LocalizationValue(metric.axisKey)), item.value)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(metric.accent)

                        PointMark(
                            x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                            y: .value(String(localized: String.LocalizationValue(metric.axisKey)), item.value)
                        )
                        .foregroundStyle(metric.accent)
                    }
                    .frame(height: 230)
                }
                .panelStyle()

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    DashboardCard(
                        title: String(localized: "details.body.latest"),
                        value: format(latestMeasurement?.value),
                        subtitle: latestMeasurement.map { dateFormatter.string(from: $0.date) } ?? "—",
                        size: .compact,
                        accent: metric.accent
                    )

                    DashboardCard(
                        title: String(localized: "details.body.average"),
                        value: format(averageValue),
                        subtitle: String(localized: "details.body.selectedPeriod"),
                        size: .compact,
                        accent: metric.accent
                    )
                }
            }
            .padding(12)
        }
        .navigationTitle(String(localized: String.LocalizationValue(metric.titleKey)))
        .background(Color(.systemGroupedBackground))
        .task {
            await fetchData()
        }
        .onChange(of: startDate) {
            Task {
                await fetchData()
            }
        }
        .onChange(of: endDate) {
            Task {
                await fetchData()
            }
        }
    }

    private func fetchData() async {
        switch metric {
        case .weight:
            await healthManager.fetchWeightHistory(from: startDate, to: endDate)
        case .bodyFat:
            await healthManager.fetchBodyFatHistory(from: startDate, to: endDate)
        }
    }

    private func format(_ value: Double?) -> String {
        guard let value else {
            return "—"
        }

        switch metric {
        case .weight:
            return String(format: String(localized: "format.weight.kg"), value)
        case .bodyFat:
            return String(format: "%.1f%%", value)
        }
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }
}

private extension View {
    func panelStyle() -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}
