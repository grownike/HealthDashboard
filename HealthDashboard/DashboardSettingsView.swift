import SwiftUI

struct DashboardSettingsView: View {
    @ObservedObject var settings: DashboardSettingsStore
    @ObservedObject var goalsStore: DashboardGoalsStore

    var body: some View {
        List {
            goalsSection
            tilesSection
        }
        .navigationTitle(String(localized: "settings.dashboard.title"))
        .toolbar {
            EditButton()
        }
    }

    private var goalsSection: some View {
        Section(String(localized: "settings.goals.title")) {
            goalStepper(
                title: String(localized: "settings.goals.steps"),
                value: $goalsStore.goals.steps,
                range: 0...100_000,
                step: 500,
                suffix: String(localized: "chart.axis.steps")
            )

            sleepGoalStepper

            goalStepper(
                title: String(localized: "settings.goals.calories"),
                value: $goalsStore.goals.calories,
                range: 0...10_000,
                step: 50,
                suffix: String(localized: "dashboard.nutrition.calories")
            )

            goalStepper(
                title: String(localized: "settings.goals.protein"),
                value: $goalsStore.goals.protein,
                range: 0...500,
                step: 5,
                suffix: String(localized: "format.macro.grams.short")
            )
        }
    }

    private var tilesSection: some View {
        Section(String(localized: "settings.tiles.title")) {
            ForEach($settings.tiles) { $tile in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Image(systemName: tile.id.symbolName)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(accent(for: tile.id))
                            .frame(width: 34, height: 34)
                            .background(accent(for: tile.id).opacity(0.14), in: Circle())

                        VStack(alignment: .leading, spacing: 3) {
                            Text(String(localized: String.LocalizationValue(tile.id.titleKey)))
                                .font(.headline)

                            Text(tile.isVisible ? String(localized: String.LocalizationValue(tile.id.subtitleKey)) : String(localized: "common.disabled"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Toggle("", isOn: $tile.isVisible)
                            .labelsHidden()
                    }

                    Picker("", selection: $tile.size) {
                        ForEach(DashboardTileSize.allCases) { size in
                            Text(String(localized: String.LocalizationValue(size.titleKey)))
                                .tag(size)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!tile.isVisible)
                }
                .padding(.vertical, 6)
            }
            .onMove(perform: settings.moveTiles)
        }
    }

    private var sleepGoalStepper: some View {
        Stepper(
            value: $goalsStore.goals.sleepMinutes,
            in: 0...(16 * 60),
            step: 15
        ) {
            HStack {
                Text("settings.goals.sleep")
                Spacer()
                Text(formatSleepGoal(goalsStore.goals.sleepMinutes))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func goalStepper(
        title: String,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int,
        suffix: String
    ) -> some View {
        Stepper(
            value: value,
            in: range,
            step: step
        ) {
            HStack {
                Text(title)
                Spacer()
                Text("\(value.wrappedValue) \(suffix)")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func formatSleepGoal(_ minutes: Int) -> String {
        String(
            format: String(localized: "format.sleep.hoursMinutes"),
            minutes / 60,
            minutes % 60
        )
    }

    private func accent(for metric: HealthMetricKind) -> Color {
        switch metric {
        case .steps:
            .green
        case .sleep:
            .indigo
        case .heartRate:
            .red
        case .weight:
            .teal
        case .bodyFat:
            .orange
        case .nutrition:
            .mint
        }
    }
}

#Preview {
    NavigationStack {
        DashboardSettingsView(
            settings: DashboardSettingsStore(),
            goalsStore: DashboardGoalsStore()
        )
    }
}
