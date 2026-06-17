import Foundation
import Combine

@MainActor
final class DashboardGoalsStore: ObservableObject {
    @Published var goals: DashboardGoals {
        didSet {
            sanitize()
            save()
        }
    }

    private let userDefaults: UserDefaults
    private let storageKey = "dashboard.goals.v1"
    private var isSanitizing = false

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults

        if let data = userDefaults.data(forKey: storageKey),
           let decodedGoals = try? JSONDecoder().decode(DashboardGoals.self, from: data) {
            self.goals = decodedGoals
        } else {
            self.goals = DashboardGoals()
        }
    }

    private func sanitize() {
        guard !isSanitizing else {
            return
        }

        isSanitizing = true
        goals.steps = max(0, goals.steps)
        goals.sleepMinutes = max(0, goals.sleepMinutes)
        goals.calories = max(0, goals.calories)
        goals.protein = max(0, goals.protein)
        isSanitizing = false
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(goals) else {
            return
        }

        userDefaults.set(data, forKey: storageKey)
    }
}
