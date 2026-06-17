import SwiftUI
import Charts

struct NutritionDetailView: View {
    @ObservedObject var healthManager: HealthManager

    @State private var startDate: Date = Calendar.current.date(
        byAdding: .day,
        value: -7,
        to: Date()
    ) ?? Date()

    @State private var endDate: Date = Date()

    private var daysWithData: [DailyNutrition] {
        healthManager.dashboardNutritionTrend.filter(\.hasData)
    }

    private var averageCalories: Int {
        average(\.calories)
    }

    private var averageProtein: Int {
        average(\.protein)
    }

    private var bestProteinDay: DailyNutrition? {
        daysWithData.max { $0.protein < $1.protein }
    }

    private var worstProteinDay: DailyNutrition? {
        daysWithData.min { $0.protein < $1.protein }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                datePanel
                caloriesChart
                macrosChart
                summaryGrid
            }
            .padding(12)
        }
        .navigationTitle(String(localized: "dashboard.nutrition.title"))
        .background(Color(.systemGroupedBackground))
        .task {
            await fetchNutrition()
        }
        .onChange(of: startDate) {
            Task {
                await fetchNutrition()
            }
        }
        .onChange(of: endDate) {
            Task {
                await fetchNutrition()
            }
        }
    }

    private var datePanel: some View {
        VStack(spacing: 10) {
            DatePicker(String(localized: "common.from"), selection: $startDate, displayedComponents: .date)
            DatePicker(String(localized: "common.to"), selection: $endDate, displayedComponents: .date)
        }
        .panelStyle()
    }

    private var caloriesChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("details.nutrition.caloriesChart")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Chart(healthManager.dashboardNutritionTrend) { item in
                BarMark(
                    x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                    y: .value(String(localized: "dashboard.nutrition.calories"), item.calories)
                )
                .foregroundStyle(.mint.gradient)

                RuleMark(y: .value("Goal", healthManager.dashboardGoals.calories))
                    .foregroundStyle(.secondary.opacity(0.5))
            }
            .frame(height: 230)
        }
        .panelStyle()
    }

    private var macrosChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("details.nutrition.macrosChart")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Chart(macroChartItems) { item in
                BarMark(
                    x: .value(String(localized: "chart.axis.date"), item.date, unit: .day),
                    y: .value("g", item.value)
                )
                .foregroundStyle(by: .value("Macro", item.name))
            }
            .frame(height: 230)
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
            stat(
                title: String(localized: "details.nutrition.averageCalories"),
                value: "\(averageCalories) \(String(localized: "dashboard.nutrition.calories"))"
            )

            stat(
                title: String(localized: "details.nutrition.averageProtein"),
                value: "\(averageProtein) г"
            )

            stat(
                title: String(localized: "details.nutrition.bestProtein"),
                value: bestProteinDay.map { "\($0.protein) г" } ?? "—"
            )

            stat(
                title: String(localized: "details.nutrition.worstProtein"),
                value: worstProteinDay.map { "\($0.protein) г" } ?? "—"
            )

            stat(
                title: String(localized: "details.nutrition.calorieGoal"),
                value: goalPercent(
                    current: averageCalories,
                    goal: healthManager.dashboardGoals.calories
                )
            )

            stat(
                title: String(localized: "details.nutrition.proteinGoal"),
                value: goalPercent(
                    current: averageProtein,
                    goal: healthManager.dashboardGoals.protein
                )
            )
        }
    }

    private var macroChartItems: [MacroChartItem] {
        healthManager.dashboardNutritionTrend.flatMap { day in
            [
                MacroChartItem(date: day.date, name: String(localized: "dashboard.nutrition.protein"), value: day.protein),
                MacroChartItem(date: day.date, name: String(localized: "dashboard.nutrition.fat"), value: day.fat),
                MacroChartItem(date: day.date, name: String(localized: "dashboard.nutrition.carbs"), value: day.carbs)
            ]
        }
    }

    private func stat(title: String, value: String) -> some View {
        DashboardCard(
            title: title,
            value: value,
            subtitle: String(localized: "details.body.selectedPeriod"),
            size: .compact,
            accent: .mint
        )
    }

    private func average(_ keyPath: KeyPath<DailyNutrition, Int>) -> Int {
        guard !daysWithData.isEmpty else {
            return 0
        }

        return daysWithData.reduce(0) { $0 + $1[keyPath: keyPath] } / daysWithData.count
    }

    private func goalPercent(current: Int, goal: Int) -> String {
        guard goal > 0 else {
            return "—"
        }

        return "\(Int((Double(current) / Double(goal) * 100).rounded()))%"
    }

    private func fetchNutrition() async {
        await healthManager.fetchDailyNutrition(from: startDate, to: endDate)
    }
}

private struct MacroChartItem: Identifiable {
    let id = UUID()
    let date: Date
    let name: String
    let value: Int
}

private extension View {
    func panelStyle() -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}
