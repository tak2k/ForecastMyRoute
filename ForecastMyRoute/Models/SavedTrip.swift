import Foundation
import SwiftData

@Model
final class SavedTrip {
    var id: UUID
    var title: String
    var originName: String
    var originSubtitle: String
    var originLatitude: Double
    var originLongitude: Double
    var destinationName: String
    var destinationSubtitle: String
    var destinationLatitude: Double
    var destinationLongitude: Double
    var isFavorite: Bool
    var lastUsedAt: Date
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        origin: RouteLocation,
        destination: RouteLocation,
        isFavorite: Bool = false,
        lastUsedAt: Date = Date(),
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.originName = origin.name
        self.originSubtitle = origin.subtitle
        self.originLatitude = origin.coordinate.latitude
        self.originLongitude = origin.coordinate.longitude
        self.destinationName = destination.name
        self.destinationSubtitle = destination.subtitle
        self.destinationLatitude = destination.coordinate.latitude
        self.destinationLongitude = destination.coordinate.longitude
        self.isFavorite = isFavorite
        self.lastUsedAt = lastUsedAt
        self.createdAt = createdAt
    }

    var originLocation: RouteLocation {
        RouteLocation(
            name: originName,
            subtitle: originSubtitle,
            coordinate: Coordinate(latitude: originLatitude, longitude: originLongitude)
        )
    }

    var destinationLocation: RouteLocation {
        RouteLocation(
            name: destinationName,
            subtitle: destinationSubtitle,
            coordinate: Coordinate(latitude: destinationLatitude, longitude: destinationLongitude)
        )
    }
}
