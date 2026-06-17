# HealthDashboard

HealthDashboard is a SwiftUI iOS app for a configurable personal health dashboard powered by Apple HealthKit.

## Features

- Configurable dashboard tiles for:
  - steps
  - sleep
  - heart rate
  - weight
  - body fat percentage
  - nutrition / calories / macros
- Two tile sizes:
  - compact: small two-column dashboard card
  - expanded: full-width card with richer context
- Custom dashboard settings:
  - show / hide tiles
  - reorder tiles
  - choose compact or expanded size
- Editable goals:
  - daily steps
  - sleep duration
  - calories
  - protein
- Date-based dashboard:
  - switch dates with arrows
  - swipe left / right to change date
  - quick Today action
- Metric context:
  - goal progress
  - trends versus the previous day
  - empty states for missing data
- Detail screens:
  - steps history
  - sleep timeline, score, phases, and selected day details
  - weight and body fat charts
  - nutrition charts with calories and macros
  - weekly review
- Russian and English localization through `Localizable.xcstrings`.

## Project Structure

- `HealthDashboardApp.swift`  
  App entry point.

- `ContentView.swift`  
  Main dashboard screen, date selector, tile layout, and navigation.

- `HealthManager.swift`  
  HealthKit authorization and data fetching.

- `Models.swift`  
  Shared models for metrics, tile settings, goals, nutrition, sleep, and trends.

- `DashboardTileView.swift`  
  Renders individual dashboard tiles.

- `DashboardCard.swift`  
  Shared card component used across dashboard and detail screens.

- `DashboardSettingsStore.swift`  
  Persists tile visibility, order, and size.

- `DashboardGoalsStore.swift`  
  Persists dashboard goals.

- `DashboardSettingsView.swift`  
  Settings UI for goals and dashboard tiles.

- `StepsDetailView.swift`  
  Steps history and period statistics.

- `SleepDetailView.swift`  
  Sleep timeline, sleep score, phases, and selected-day breakdown.

- `NutritionDetailView.swift`  
  Calories and macro charts with goal progress.

- `BodyMeasurementDetailView.swift`  
  Weight and body fat charts.

- `WeeklyReviewView.swift`  
  Weekly summary screen.

## HealthKit

The app reads supported HealthKit data types only. Current read metrics include:

- step count
- heart rate
- sleep analysis
- body mass
- body fat percentage
- dietary energy
- dietary protein
- dietary carbohydrates
- dietary fat

HealthKit permissions and entitlements are required for real device use.

## Localization

User-facing strings should be added to `HealthDashboard/Localizable.xcstrings`.

Current languages:

- English
- Russian

## Build

Open `HealthDashboard.xcodeproj` in Xcode and run the `HealthDashboard` scheme.

Command-line build:

```sh
xcodebuild -project HealthDashboard.xcodeproj -scheme HealthDashboard -configuration Debug -sdk iphonesimulator build
```

## Notes

- Dashboard layout is custom-built instead of using `LazyVGrid` so expanded tiles can occupy a full row while compact tiles flow in two columns.
- Goals and tile settings are stored in `UserDefaults`.
- Missing HealthKit samples are shown as quiet empty states rather than user-facing errors.
