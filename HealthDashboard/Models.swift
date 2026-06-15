import Foundation

struct DailySteps: Identifiable {
    let id = UUID()
    let date: Date
    let steps: Int
}

struct DailySleep: Identifiable {
    let id = UUID()
    let date: Date
    let minutes: Int
}
