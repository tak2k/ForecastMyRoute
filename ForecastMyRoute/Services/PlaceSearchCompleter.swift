import Foundation
import MapKit
import Observation

@MainActor
@Observable
final class PlaceSearchCompleter: NSObject, MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()

    var queryFragment: String = "" {
        didSet {
            let trimmed = queryFragment.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                suggestions = []
            } else {
                completer.queryFragment = trimmed
            }
        }
    }

    var suggestions: [MKLocalSearchCompletion] = []

    init(resultTypes: MKLocalSearchCompleter.ResultType = [.address, .pointOfInterest, .query]) {
        super.init()
        completer.delegate = self
        completer.resultTypes = resultTypes
    }

    func clear() {
        completer.cancel()
        queryFragment = ""
        suggestions = []
    }

    func resolve(_ completion: MKLocalSearchCompletion) async throws -> RouteLocation {
        let request = MKLocalSearch.Request(completion: completion)
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else {
            throw NSError(
                domain: "ForecastMyRoute.PlaceSearch",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Could not find coordinates for \(completion.title)."]
            )
        }

        let name = completion.title.isEmpty ? (item.name ?? "Selected Place") : completion.title
        let subtitle = completion.subtitle.isEmpty
            ? RouteService.formatLocality(from: item.placemark)
            : completion.subtitle

        return RouteLocation(
            name: name,
            subtitle: subtitle,
            coordinate: Coordinate(item.placemark.coordinate)
        )
    }

    func search(query: String) async throws -> RouteLocation {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else {
            throw NSError(
                domain: "ForecastMyRoute.PlaceSearch",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "No matching location found for \"\(query)\"."]
            )
        }

        let name = item.name ?? query
        let subtitle = RouteService.formatLocality(from: item.placemark)
        return RouteLocation(
            name: name,
            subtitle: subtitle,
            coordinate: Coordinate(item.placemark.coordinate)
        )
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        Task { @MainActor in
            // Results can still arrive after the field was cleared or a place was picked.
            guard !self.queryFragment.isEmpty else { return }
            self.suggestions = Array(results.prefix(8))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            self.suggestions = []
        }
    }
}
