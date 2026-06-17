import SwiftUI

struct ContentView: View {
    @StateObject private var healthManager = HealthManager()
    @StateObject private var dashboardSettings = DashboardSettingsStore()
    @State private var selectedDate = Date()
    @State private var isLoading = false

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
                await refreshDashboard()
            }
            .onChange(of: selectedDate) {
                Task {
                    await refreshDashboard()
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
                    .gridCellColumns(tile.size == .expanded ? 2 : 1)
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
        ToolbarItem(placement: .topBarLeading) {
            NavigationLink {
                WeeklyReviewView(healthManager: healthManager)
            } label: {
                Image(systemName: "calendar.badge.clock")
            }
            .accessibilityLabel(String(localized: "weekly.title"))
        }

        ToolbarItem(placement: .principal) {
            DashboardDateSelector(
                selectedDate: $selectedDate,
                isLoading: isLoading
            )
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

    private func refreshDashboard() async {
        isLoading = true
        await healthManager.fetchDashboardData(for: selectedDate)

        try? await Task.sleep(for: .milliseconds(350))
        isLoading = false
    }
}

#Preview {
    ContentView()
}

private struct DashboardDateSelector: View {
    @Binding var selectedDate: Date
    let isLoading: Bool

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

            if isLoading {
                ProgressView()
                    .controlSize(.mini)
            } else if !Calendar.current.isDateInToday(selectedDate) {
                Button(String(localized: "common.today")) {
                    selectedDate = Date()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderless)
            }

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
