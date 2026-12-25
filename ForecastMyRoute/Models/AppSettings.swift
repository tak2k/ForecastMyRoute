import Foundation
import Observation

enum TemperatureUnit: String, CaseIterable, Identifiable, Sendable {
    case fahrenheit
    case celsius

    var id: String { rawValue }
    var symbol: String { self == .fahrenheit ? "°F" : "°C" }
    var title: String { self == .fahrenheit ? "Fahrenheit (°F)" : "Celsius (°C)" }
}

enum DistanceUnit: String, CaseIterable, Identifiable, Sendable {
    case miles
    case kilometers

    var id: String { rawValue }
    var shortLabel: String { self == .miles ? "mi" : "km" }
    var speedLabel: String { self == .miles ? "mph" : "km/h" }
    var title: String { self == .miles ? "Miles (mi / mph)" : "Kilometers (km / km/h)" }
}

enum PreferredMapsApp: String, CaseIterable, Identifiable, Sendable {
    case appleMaps
    case googleMaps

    var id: String { rawValue }
    var title: String { self == .appleMaps ? "Apple Maps" : "Google Maps" }
}

enum FuelGrade: String, CaseIterable, Identifiable, Sendable {
    case regular
    case midgrade
    case premium
    case diesel

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

@Observable
final class AppSettings {
    private enum Keys {
        static let temperatureUnit = "fmr_temperatureUnit"
        static let distanceUnit = "fmr_distanceUnit"
        static let maxDetourMiles = "fmr_maxDetourMiles"
        static let checkpointIntervalMinutes = "fmr_checkpointIntervalMinutes"
        static let preferredMapsApp = "fmr_preferredMapsApp"
        static let milesPerGallon = "sf_milesPerGallon"
        static let tankGallons = "sf_tankGallons"
        static let fuelGrade = "sf_fuelGrade"
    }

    var temperatureUnit: TemperatureUnit {
        didSet { UserDefaults.standard.set(temperatureUnit.rawValue, forKey: Keys.temperatureUnit) }
    }

    var distanceUnit: DistanceUnit {
        didSet { UserDefaults.standard.set(distanceUnit.rawValue, forKey: Keys.distanceUnit) }
    }

    var maxDetourMiles: Double {
        didSet { UserDefaults.standard.set(maxDetourMiles, forKey: Keys.maxDetourMiles) }
    }

    var checkpointIntervalMinutes: Int {
        didSet { UserDefaults.standard.set(checkpointIntervalMinutes, forKey: Keys.checkpointIntervalMinutes) }
    }

    var preferredMapsApp: PreferredMapsApp {
        didSet { UserDefaults.standard.set(preferredMapsApp.rawValue, forKey: Keys.preferredMapsApp) }
    }

    var milesPerGallon: Double {
        didSet { UserDefaults.standard.set(milesPerGallon, forKey: Keys.milesPerGallon) }
    }

    var tankGallons: Double {
        didSet { UserDefaults.standard.set(tankGallons, forKey: Keys.tankGallons) }
    }

    var fuelGrade: FuelGrade {
        didSet { UserDefaults.standard.set(fuelGrade.rawValue, forKey: Keys.fuelGrade) }
    }

    init() {
        let savedMileage = UserDefaults.standard.double(forKey: Keys.milesPerGallon)
        self.milesPerGallon = savedMileage > 0 ? savedMileage : 25
        let savedTank = UserDefaults.standard.double(forKey: Keys.tankGallons)
        self.tankGallons = savedTank > 0 ? savedTank : 14
        self.fuelGrade = UserDefaults.standard.string(forKey: Keys.fuelGrade).flatMap(FuelGrade.init) ?? .regular

        let usesMetric = Locale.current.measurementSystem == .metric

        if let storedTemp = UserDefaults.standard.string(forKey: Keys.temperatureUnit),
           let unit = TemperatureUnit(rawValue: storedTemp) {
            self.temperatureUnit = unit
        } else {
            self.temperatureUnit = usesMetric ? .celsius : .fahrenheit
        }

        if let storedDist = UserDefaults.standard.string(forKey: Keys.distanceUnit),
           let unit = DistanceUnit(rawValue: storedDist) {
            self.distanceUnit = unit
        } else {
            self.distanceUnit = usesMetric ? .kilometers : .miles
        }

        let savedDetour = UserDefaults.standard.double(forKey: Keys.maxDetourMiles)
        self.maxDetourMiles = savedDetour > 0 ? savedDetour : 3.0

        let savedInterval = UserDefaults.standard.integer(forKey: Keys.checkpointIntervalMinutes)
        self.checkpointIntervalMinutes = savedInterval > 0 ? savedInterval : 45

        if let storedMaps = UserDefaults.standard.string(forKey: Keys.preferredMapsApp),
           let app = PreferredMapsApp(rawValue: storedMaps) {
            self.preferredMapsApp = app
        } else {
            self.preferredMapsApp = .appleMaps
        }
    }

    var maxDetourMeters: Double {
        maxDetourMiles * 1609.344
    }

    func formatTemperature(_ celsius: Double) -> String {
        let value = temperatureUnit == .fahrenheit ? (celsius * 9.0 / 5.0) + 32.0 : celsius
        return "\(Int(value.rounded()))°"
    }

    func formatTemperatureRange(min minC: Double, max maxC: Double) -> String {
        "\(formatTemperature(minC)) – \(formatTemperature(maxC))"
    }

    func formatDistance(_ meters: Double) -> String {
        if distanceUnit == .miles {
            let miles = meters / 1609.344
            if miles < 0.2 {
                let feet = Int((meters * 3.28084).rounded())
                return "\(feet) ft"
            } else if miles < 10 {
                return String(format: "%.1f mi", miles)
            } else {
                return "\(Int(miles.rounded())) mi"
            }
        } else {
            let km = meters / 1000.0
            if km < 1.0 {
                return "\(Int(meters.rounded())) m"
            } else if km < 10 {
                return String(format: "%.1f km", km)
            } else {
                return "\(Int(km.rounded())) km"
            }
        }
    }

    func formatWindSpeed(kmh: Double) -> String {
        if distanceUnit == .miles {
            let mph = Int((kmh * 0.621371).rounded())
            return "\(mph) mph"
        } else {
            return "\(Int(kmh.rounded())) km/h"
        }
    }

    func formatDuration(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(1, Int((seconds / 60.0).rounded()))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return "\(minutes)m"
        } else if minutes == 0 {
            return "\(hours)h"
        } else {
            return "\(hours)h \(minutes)m"
        }
    }

    func formatPressure(hPa: Double) -> String {
        distanceUnit == .miles
            ? String(format: "%.2f inHg", hPa * 0.02953)
            : "\(Int(hPa.rounded())) hPa"
    }

    func formatPrecipitation(mm: Double) -> String {
        if distanceUnit == .miles {
            let inches = mm / 25.4
            return inches > 0 && inches < 0.01 ? "Under 0.01 in" : String(format: "%.2f in", inches)
        }
        return String(format: "%.1f mm", mm)
    }

    func formatLongDay(_ date: Date, in timeZone: TimeZone) -> String {
        format(date, template: "EEEEMMMd", in: timeZone)
    }

    func formatHour(_ date: Date, in timeZone: TimeZone) -> String {
        format(date, template: "j", in: timeZone)
    }

    func formatWeekday(_ date: Date, in timeZone: TimeZone) -> String {
        format(date, template: "EEE", in: timeZone)
    }

    private func format(_ date: Date, template: String, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }

    func formatTime(_ date: Date, in timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }

    func formatDayAndTime(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return formatTime(date)
        }
        return format(date, template: "EEEjmm", in: .current)
    }
}
