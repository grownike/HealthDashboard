# HealthDashboard

HealthDashboard is a SwiftUI iOS app for a personal Apple Health dashboard.

## Project Shape

- Health data comes from HealthKit.
- `HealthManager` is the main data access layer.
- `ContentView` renders the configurable dashboard.
- `StepsDetailView` and `SleepDetailView` show metric detail screens.
- `DashboardCard` is the shared card surface for dashboard-style content.
- Dashboard metric definitions and tile settings live in `Models.swift`.
- User dashboard preferences are stored separately from HealthKit logic.

## Working Rules

- New user-facing text must be localized through `Localizable.xcstrings`.
- Keep Russian and English translations in sync.
- Add new supported metrics through `HealthMetricKind`.
- Keep tile visibility, order, and size in dashboard settings, not in `HealthManager`.
- Request HealthKit permissions only for metrics supported by the app.
- Prefer focused SwiftUI components over growing `ContentView` into a large file.
