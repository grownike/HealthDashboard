import SwiftUI

struct DashboardSettingsView: View {
    @ObservedObject var settings: DashboardSettingsStore

    var body: some View {
        List {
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
        .navigationTitle(String(localized: "settings.dashboard.title"))
        .toolbar {
            EditButton()
        }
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
        DashboardSettingsView(settings: DashboardSettingsStore())
    }
}
