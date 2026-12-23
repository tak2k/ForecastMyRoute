import Foundation
import Observation

@MainActor
@Observable
final class HomeWeatherViewModel {
    private static let freshSeconds: TimeInterval = 10 * 60

    private let service: any LocalWeatherProviding

    private(set) var weather: LocalWeather?
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    private var loadedKey: String?
    private var latestRequest = 0

    init(service: any LocalWeatherProviding = WeatherKitService()) {
        self.service = service
    }

    /// Reuses a recent forecast for the same place unless `force` is set.
    func load(_ coordinate: Coordinate, force: Bool = false) async {
        let key = coordinate.weatherKey
        if key != loadedKey {
            // Never leave one place's weather under another place's name.
            weather = nil
            loadedKey = nil
        } else if !force, let weather, Date().timeIntervalSince(weather.fetchedAt) < Self.freshSeconds {
            return
        }

        latestRequest += 1
        let request = latestRequest
        isLoading = true
        errorMessage = nil

        do {
            let result = try await service.fetchLocalWeather(at: coordinate)
            guard request == latestRequest else { return }
            weather = result
            loadedKey = key
        } catch {
            guard request == latestRequest else { return }
            if !Task.isCancelled {
                errorMessage = error.localizedDescription
            }
        }
        isLoading = false
    }
}
