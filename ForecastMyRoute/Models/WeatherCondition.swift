import SwiftUI

enum WeatherSeverity: Int, Codable, Hashable, Comparable, Sendable, CaseIterable {
    case clear = 0
    case moderate = 1
    case caution = 2
    case severe = 3

    static func < (lhs: WeatherSeverity, rhs: WeatherSeverity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var label: String {
        switch self {
        case .clear: return "Clear"
        case .moderate: return "Fair"
        case .caution: return "Caution"
        case .severe: return "Hazardous"
        }
    }

    var shortLabel: String {
        switch self {
        case .clear: return "Good"
        case .moderate: return "Fair"
        case .caution: return "Caution"
        case .severe: return "Alert"
        }
    }

    var bsVariant: BSVariant {
        switch self {
        case .clear: return .primary
        case .moderate: return .success
        case .caution: return .warning
        case .severe: return .danger
        }
    }

    var color: Color {
        switch self {
        case .clear: return BSColor.primary
        case .moderate: return BSColor.success
        case .caution: return BSColor.warning
        case .severe: return BSColor.danger
        }
    }

    var badgeIcon: String {
        switch self {
        case .clear: return "checkmark.seal.fill"
        case .moderate: return "cloud.sun.fill"
        case .caution: return "exclamationmark.triangle.fill"
        case .severe: return "exclamationmark.octagon.fill"
        }
    }
}

enum WeatherCondition: String, Codable, Hashable, Sendable {
    case clearSky
    case mainlyClear
    case partlyCloudy
    case overcast
    case fog
    case drizzle
    case freezingDrizzle
    case lightRain
    case heavyRain
    case freezingRain
    case lightSnow
    case heavySnow
    case rainShowers
    case snowShowers
    case thunderstorm
    case thunderstormHail
    case unknown

    init(wmoCode: Int) {
        switch wmoCode {
        case 0: self = .clearSky
        case 1: self = .mainlyClear
        case 2: self = .partlyCloudy
        case 3: self = .overcast
        case 45, 48: self = .fog
        case 51, 53, 55: self = .drizzle
        case 56, 57: self = .freezingDrizzle
        case 61, 63: self = .lightRain
        case 65: self = .heavyRain
        case 66, 67: self = .freezingRain
        case 71, 73, 77: self = .lightSnow
        case 75: self = .heavySnow
        case 80, 81, 82: self = .rainShowers
        case 85, 86: self = .snowShowers
        case 95: self = .thunderstorm
        case 96, 99: self = .thunderstormHail
        default: self = .unknown
        }
    }

    var title: String {
        switch self {
        case .clearSky: return "Clear"
        case .mainlyClear: return "Mostly Clear"
        case .partlyCloudy: return "Partly Cloudy"
        case .overcast: return "Overcast"
        case .fog: return "Fog"
        case .drizzle: return "Drizzle"
        case .freezingDrizzle: return "Freezing Drizzle"
        case .lightRain: return "Rain"
        case .heavyRain: return "Heavy Rain"
        case .freezingRain: return "Freezing Rain"
        case .lightSnow: return "Snow"
        case .heavySnow: return "Heavy Snow"
        case .rainShowers: return "Rain Showers"
        case .snowShowers: return "Snow Showers"
        case .thunderstorm: return "Thunderstorm"
        case .thunderstormHail: return "Severe Storm & Hail"
        case .unknown: return "Variable"
        }
    }

    func sfSymbol(isDay: Bool) -> String {
        switch self {
        case .clearSky, .mainlyClear:
            return isDay ? "sun.max.fill" : "moon.stars.fill"
        case .partlyCloudy:
            return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case .overcast, .unknown:
            return "cloud.fill"
        case .fog:
            return "cloud.fog.fill"
        case .drizzle:
            return "cloud.drizzle.fill"
        case .freezingDrizzle, .freezingRain:
            return "cloud.sleet.fill"
        case .lightRain, .rainShowers:
            return "cloud.rain.fill"
        case .heavyRain:
            return "cloud.heavyrain.fill"
        case .lightSnow, .heavySnow, .snowShowers:
            return "cloud.snow.fill"
        case .thunderstorm:
            return "cloud.bolt.rain.fill"
        case .thunderstormHail:
            return "cloud.hail.fill"
        }
    }

    var baseSeverity: WeatherSeverity {
        switch self {
        case .clearSky, .mainlyClear, .partlyCloudy:
            return .clear
        case .overcast, .unknown:
            return .moderate
        case .fog, .drizzle, .lightRain, .rainShowers, .lightSnow, .snowShowers:
            return .caution
        case .freezingDrizzle, .heavyRain, .freezingRain, .heavySnow, .thunderstorm, .thunderstormHail:
            return .severe
        }
    }

    var roadAdvisory: String? {
        switch self {
        case .fog:
            return "Reduced visibility expected — allow extra following distance."
        case .freezingDrizzle, .freezingRain:
            return "Icy road hazard — bridges and overpasses may freeze."
        case .heavyRain:
            return "Heavy rain — watch for hydroplaning and standing water."
        case .lightSnow, .snowShowers:
            return "Snowy roads possible — reduce speed and check tire traction."
        case .heavySnow:
            return "Heavy snowfall — hazardous travel conditions expected."
        case .thunderstorm, .thunderstormHail:
            return "Thunderstorms en route — expect heavy downpours and gusty winds."
        case .lightRain, .rainShowers, .drizzle:
            return "Wet pavement expected along this stretch."
        default:
            return nil
        }
    }
}
