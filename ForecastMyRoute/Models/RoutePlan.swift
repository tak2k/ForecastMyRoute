import Foundation
import MapKit

struct RouteLocation: Codable, Hashable, Sendable {
    let name: String
    let subtitle: String
    let coordinate: Coordinate

    var displayTitle: String {
        name.isEmpty ? subtitle : name
    }
}

struct RouteSegment: Identifiable, Hashable, Sendable {
    let id: Int
    let coordinates: [Coordinate]
    let severity: WeatherSeverity
}

struct DepartureComparison: Identifiable, Hashable, Sendable {
    let id: UUID
    let offsetHours: Int
    let departureDate: Date
    let arrivalDate: Date
    let safetyScore: Int
    let worstSeverity: WeatherSeverity
    let maxPrecipitationProbability: Int
    let minTempCelsius: Double
    let maxTempCelsius: Double
    let dominantCondition: WeatherCondition
    let summary: String

    init(
        id: UUID = UUID(),
        offsetHours: Int,
        departureDate: Date,
        arrivalDate: Date,
        safetyScore: Int,
        worstSeverity: WeatherSeverity,
        maxPrecipitationProbability: Int,
        minTempCelsius: Double,
        maxTempCelsius: Double,
        dominantCondition: WeatherCondition,
        summary: String
    ) {
        self.id = id
        self.offsetHours = offsetHours
        self.departureDate = departureDate
        self.arrivalDate = arrivalDate
        self.safetyScore = safetyScore
        self.worstSeverity = worstSeverity
        self.maxPrecipitationProbability = maxPrecipitationProbability
        self.minTempCelsius = minTempCelsius
        self.maxTempCelsius = maxTempCelsius
        self.dominantCondition = dominantCondition
        self.summary = summary
    }
}

struct RoutePlan: Identifiable, Sendable {
    let id: UUID
    let origin: RouteLocation
    let destination: RouteLocation
    let departureDate: Date
    let totalDistanceMeters: Double
    let expectedTravelTimeSeconds: TimeInterval
    let polylineCoordinates: [Coordinate]
    let segments: [RouteSegment]
    let forecasts: [WaypointForecast]
    let alerts: [WeatherAlert]
    let alertCheckFailed: Bool
    let departureComparisons: [DepartureComparison]

    init(
        id: UUID = UUID(),
        origin: RouteLocation,
        destination: RouteLocation,
        departureDate: Date,
        totalDistanceMeters: Double,
        expectedTravelTimeSeconds: TimeInterval,
        polylineCoordinates: [Coordinate],
        segments: [RouteSegment],
        forecasts: [WaypointForecast],
        alerts: [WeatherAlert],
        alertCheckFailed: Bool = false,
        departureComparisons: [DepartureComparison]
    ) {
        self.id = id
        self.origin = origin
        self.destination = destination
        self.departureDate = departureDate
        self.totalDistanceMeters = totalDistanceMeters
        self.expectedTravelTimeSeconds = expectedTravelTimeSeconds
        self.polylineCoordinates = polylineCoordinates
        self.segments = segments
        self.forecasts = forecasts
        self.alerts = alerts
        self.alertCheckFailed = alertCheckFailed
        self.departureComparisons = departureComparisons
    }

    var arrivalDate: Date {
        departureDate.addingTimeInterval(expectedTravelTimeSeconds)
    }

    var overallSeverity: WeatherSeverity {
        let forecastMax = forecasts.map(\.effectiveSeverity).max() ?? .clear
        if alerts.contains(where: { $0.severity >= .severe }) {
            return .severe
        }
        return forecastMax
    }

    var minTempCelsius: Double? {
        forecasts.map(\.temperatureCelsius).min()
    }

    var maxTempCelsius: Double? {
        forecasts.map(\.temperatureCelsius).max()
    }

    var maxPrecipitationProbability: Int {
        forecasts.map(\.precipitationProbability).max() ?? 0
    }

    var boundingRegion: MKCoordinateRegion {
        guard !polylineCoordinates.isEmpty else {
            return MKCoordinateRegion(
                center: origin.coordinate.clCoordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
            )
        }
        var minLat = Double.greatestFiniteMagnitude
        var maxLat = -Double.greatestFiniteMagnitude
        var minLon = Double.greatestFiniteMagnitude
        var maxLon = -Double.greatestFiniteMagnitude

        for coord in polylineCoordinates {
            minLat = min(minLat, coord.latitude)
            maxLat = max(maxLat, coord.latitude)
            minLon = min(minLon, coord.longitude)
            maxLon = max(maxLon, coord.longitude)
        }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0,
            longitude: (minLon + maxLon) / 2.0
        )
        let latDelta = max((maxLat - minLat) * 1.38, 0.08)
        let lonDelta = max((maxLon - minLon) * 1.38, 0.08)
        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    func nearestForecast(forDistanceAlongRoute meters: Double) -> WaypointForecast? {
        forecasts.min { lhs, rhs in
            abs(lhs.waypoint.distanceFromStartMeters - meters) < abs(rhs.waypoint.distanceFromStartMeters - meters)
        }
    }
}
