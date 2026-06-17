import SwiftUI

struct ContentView: View {
    @StateObject private var healthManager = HealthManager()
    @StateObject private var dashboardSettings = DashboardSettingsStore()
    @State private var selectedDate = Date()

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            dashboardScrollView
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(content: toolbarContent)
            .background(Color(.systemGroupedBackground))
            .gesture(dateSwipeGesture)
            .task {
                await healthManager.requestAuthorization()
                await healthManager.fetchDashboardData(for: selectedDate)
            }
            .onChange(of: selectedDate) {
                Task {
                    await healthManager.fetchDashboardData(for: selectedDate)
                }
            }
        }
    }

    private var dashboardScrollView: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(dashboardSettings.visibleTiles) { tile in
                    DashboardTileView(
                        config: tile,
                        healthManager: healthManager
                    )
                }

                if let errorMessage = healthManager.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(12)
        }
    }

    @ToolbarContentBuilder
    private func toolbarContent() -> some ToolbarContent {
        ToolbarItem(placement: .principal) {
            DashboardDateSelector(selectedDate: $selectedDate)
        }

        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink {
                DashboardSettingsView(settings: dashboardSettings)
            } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .accessibilityLabel(String(localized: "settings.dashboard.title"))
        }
    }

    private var dateSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 35)
            .onEnded { value in
                if value.translation.width < -35 {
                    moveSelectedDate(by: 1)
                } else if value.translation.width > 35 {
                    moveSelectedDate(by: -1)
                }
            }
    }

    private func moveSelectedDate(by value: Int) {
        selectedDate = Calendar.current.date(
            byAdding: .day,
            value: value,
            to: selectedDate
        ) ?? selectedDate
    }
}

#Preview {
    ContentView()
}

private struct DashboardDateSelector: View {
    @Binding var selectedDate: Date

    var body: some View {
        HStack(spacing: 8) {
            Button {
                moveDate(by: -1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(.plain)

            DatePicker(
                "",
                selection: $selectedDate,
                displayedComponents: .date
            )
            .labelsHidden()
            .datePickerStyle(.compact)
            .frame(maxWidth: 155)

            Button {
                moveDate(by: 1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .buttonStyle(.plain)
        }
        .font(.subheadline.weight(.semibold))
    }

    private func moveDate(by value: Int) {
        selectedDate = Calendar.current.date(
            byAdding: .day,
            value: value,
            to: selectedDate
        ) ?? selectedDate
    }
}
