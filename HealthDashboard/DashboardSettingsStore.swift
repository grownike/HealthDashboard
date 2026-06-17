import Foundation
import Combine

@MainActor
final class DashboardSettingsStore: ObservableObject {
    @Published var tiles: [DashboardTileConfig] {
        didSet {
            normalizeOrder()
            save()
        }
    }

    private let userDefaults: UserDefaults
    private let storageKey = "dashboard.tile.configs.v2"
    private var isNormalizing = false

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.tiles = Self.loadTiles(from: userDefaults, key: storageKey)
    }

    var visibleTiles: [DashboardTileConfig] {
        tiles
            .filter(\.isVisible)
            .sorted { $0.order < $1.order }
    }

    func moveTiles(from source: IndexSet, to destination: Int) {
        let movingTiles = source.sorted().map { tiles[$0] }
        var updatedTiles = tiles

        for index in source.sorted(by: >) {
            updatedTiles.remove(at: index)
        }

        let removedBeforeDestination = source.filter { $0 < destination }.count
        let adjustedDestination = destination - removedBeforeDestination

        updatedTiles.insert(contentsOf: movingTiles, at: adjustedDestination)
        tiles = updatedTiles
    }

    private func normalizeOrder() {
        guard !isNormalizing else {
            return
        }

        isNormalizing = true

        for index in tiles.indices {
            tiles[index].order = index
        }

        isNormalizing = false
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(tiles) else {
            return
        }

        userDefaults.set(data, forKey: storageKey)
    }

    private static func loadTiles(
        from userDefaults: UserDefaults,
        key: String
    ) -> [DashboardTileConfig] {
        let savedTiles: [DashboardTileConfig]

        if let data = userDefaults.data(forKey: key),
           let decodedTiles = try? JSONDecoder().decode([DashboardTileConfig].self, from: data) {
            savedTiles = decodedTiles
        } else {
            savedTiles = []
        }

        return mergedTiles(with: savedTiles)
    }

    private static func mergedTiles(with savedTiles: [DashboardTileConfig]) -> [DashboardTileConfig] {
        let savedByMetric = Dictionary(uniqueKeysWithValues: savedTiles.map { ($0.id, $0) })
        let savedOrder = savedTiles.sorted { $0.order < $1.order }.map(\.id)
        let orderedMetrics = savedOrder + HealthMetricKind.allCases.filter { !savedOrder.contains($0) }

        return orderedMetrics.enumerated().map { index, metric in
            if var savedTile = savedByMetric[metric] {
                savedTile.order = index
                return savedTile
            }

            return DashboardTileConfig(
                id: metric,
                isVisible: true,
                size: defaultSize(for: metric),
                order: index
            )
        }
    }

    private static func defaultSize(for metric: HealthMetricKind) -> DashboardTileSize {
        switch metric {
        case .nutrition:
            .expanded
        case .steps, .sleep, .heartRate, .weight, .bodyFat:
            .compact
        }
    }
}
