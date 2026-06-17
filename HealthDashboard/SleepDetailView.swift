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
    @State private var selectedDate: Date = Date()
    @State private var isScoreChartExpanded = false

    private var sleepDays: [DailySleep] {
        healthManager.dailySleep.filter { $0.minutes > 0 }
    }

    private var selectedSleep: DailySleep? {
        let calendar = Calendar.current

        return sleepDays.first {
            calendar.isDate($0.date, inSameDayAs: selectedDate)
        } ?? sleepDays.last
    }

    private var sleepSegments: [SleepRangeSegment] {
        sleepDays.flatMap { day in
            SleepRangeSegment.makeSegments(for: day)
        }
    }

    private var averageBedTime: String {
        averageClockTime(for: sleepDays.compactMap(\.bedTime))
    }

    private var averageWakeTime: String {
        averageClockTime(for: sleepDays.compactMap(\.wakeTime))
    }

    private var averageSleepMinutes: Int {
        guard !sleepDays.isEmpty else {
            return 0
        }

        let total = sleepDays.reduce(0) { sum, item in
            sum + item.minutes
        }

        return total / sleepDays.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                filterPanel
                sleepTimeChart
                scoreChart
                summaryGrid
                selectedDayPanel
            }
            .padding(12)
        }
        .navigationTitle(String(localized: "details.sleep.title"))
        .background(Color(.systemGroupedBackground))
        .task {
            await fetchSleep()
        }
        .onChange(of: startDate) {
            Task {
                await fetchSleep()
            }
        }
        .onChange(of: endDate) {
            Task {
                await fetchSleep()
            }
        }
    }

    private var filterPanel: some View {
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
    }

    private var sleepTimeChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("details.sleep.chartTitle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Chart(sleepSegments) { segment in
                BarMark(
                    x: .value(String(localized: "chart.axis.date"), segment.date, unit: .day),
                    yStart: .value(String(localized: "chart.axis.sleepStart"), segment.startHour),
                    yEnd: .value(String(localized: "chart.axis.sleepEnd"), segment.endHour),
                    width: .ratio(0.42)
                )
                .foregroundStyle(.indigo.gradient)
            }
            .chartYScale(domain: 0...24)
            .chartYAxis {
                AxisMarks(values: [0, 6, 12, 18, 24]) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let hour = value.as(Int.self) {
                            Text(String(format: "%02d:00", hour))
                        }
                    }
                }
            }
            .frame(height: 230)
        }
        .panelStyle()
    }

    private var scoreChart: some View {
        DisclosureGroup(
            isExpanded: $isScoreChartExpanded
        ) {
            Chart(sleepDays) { item in
                LineMark(
                    x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                    y: .value(String(localized: "chart.axis.score"), sleepScore(for: item) ?? 0)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(.purple)

                PointMark(
                    x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                    y: .value(String(localized: "chart.axis.score"), sleepScore(for: item) ?? 0)
                )
                .foregroundStyle(.purple)
            }
            .chartYScale(domain: 0...100)
            .frame(height: 180)
            .padding(.top, 8)
        } label: {
            Text("details.sleep.scoreChart")
                .font(.subheadline.weight(.semibold))
        }
        .panelStyle()
    }

    private var summaryGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 10),
                GridItem(.flexible(), spacing: 10)
            ],
            spacing: 10
        ) {
            compactStat(
                title: String(localized: "details.sleep.average"),
                value: formatSleep(averageSleepMinutes)
            )

            compactStat(
                title: String(localized: "details.sleep.averageBedTime"),
                value: averageBedTime
            )

            compactStat(
                title: String(localized: "details.sleep.averageWakeTime"),
                value: averageWakeTime
            )

            compactStat(
                title: String(localized: "details.sleep.daysWithData"),
                value: "\(sleepDays.count)"
            )
        }
    }

    private var selectedDayPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker(
                String(localized: "details.sleep.selectedDay"),
                selection: $selectedDate,
                displayedComponents: .date
            )

            if let selectedSleep {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    compactStat(
                        title: String(localized: "details.sleep.bedTime"),
                        value: formatTime(selectedSleep.bedTime)
                    )

                    compactStat(
                        title: String(localized: "details.sleep.wakeTime"),
                        value: formatTime(selectedSleep.wakeTime)
                    )

                    compactStat(
                        title: String(localized: "details.sleep.duration"),
                        value: formatSleep(selectedSleep.minutes)
                    )

                    compactStat(
                        title: String(localized: "details.sleep.score"),
                        value: sleepScore(for: selectedSleep).map { "\($0)" } ?? noData
                    )

                    compactStat(
                        title: String(localized: "details.sleep.deep"),
                        value: formatSleep(selectedSleep.deepMinutes)
                    )

                    compactStat(
                        title: String(localized: "details.sleep.rem"),
                        value: formatSleep(selectedSleep.remMinutes)
                    )

                    compactStat(
                        title: String(localized: "details.sleep.core"),
                        value: formatSleep(selectedSleep.coreMinutes)
                    )

                    compactStat(
                        title: String(localized: "details.sleep.unspecified"),
                        value: formatSleep(selectedSleep.unspecifiedMinutes)
                    )
                }
            } else {
                Text("common.noData")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .panelStyle()
    }

    private func compactStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(value)
                .font(.system(.headline, design: .rounded, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func fetchSleep() async {
        await healthManager.fetchDailySleep(
            from: startDate,
            to: endDate
        )
    }

    private var noData: String {
        String(localized: "common.noData")
    }

    private func sleepScore(for day: DailySleep) -> Int? {
        DailySleep.score(for: day, in: sleepDays)
    }

    private func formatSleep(_ minutes: Int) -> String {
        guard minutes > 0 else {
            return noData
        }

        let hours = minutes / 60
        let mins = minutes % 60

        return String(
            format: String(localized: "format.sleep.hoursMinutes"),
            hours,
            mins
        )
    }

    private func formatTime(_ date: Date?) -> String {
        guard let date else {
            return noData
        }

        return timeFormatter.string(from: date)
    }

    private func averageClockTime(for dates: [Date]) -> String {
        guard !dates.isEmpty else {
            return noData
        }

        let calendar = Calendar.current
        let totalSeconds = dates.reduce(0) { sum, date in
            let components = calendar.dateComponents([.hour, .minute], from: date)
            return sum + (components.hour ?? 0) * 3600 + (components.minute ?? 0) * 60
        }

        let averageSeconds = totalSeconds / dates.count
        let hours = averageSeconds / 3600
        let minutes = averageSeconds % 3600 / 60

        return String(format: "%02d:%02d", hours, minutes)
    }

    private var timeFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }
}

private struct SleepRangeSegment: Identifiable {
    let id = UUID()
    let date: Date
    let startHour: Double
    let endHour: Double

    static func makeSegments(for day: DailySleep) -> [SleepRangeSegment] {
        guard let bedTime = day.bedTime,
              let wakeTime = day.wakeTime else {
            return []
        }

        let start = clockHour(for: bedTime)
        let end = clockHour(for: wakeTime)

        if start <= end {
            return [
                SleepRangeSegment(
                    date: day.date,
                    startHour: start,
                    endHour: end
                )
            ]
        }

        return [
            SleepRangeSegment(
                date: day.date,
                startHour: start,
                endHour: 24
            ),
            SleepRangeSegment(
                date: day.date,
                startHour: 0,
                endHour: end
            )
        ]
    }

    private static func clockHour(for date: Date) -> Double {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let hour = Double(components.hour ?? 0)
        let minute = Double(components.minute ?? 0) / 60

        return hour + minute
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
