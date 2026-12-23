import Foundation
import Observation

/// Weekly average pump prices from the US Energy Information Administration (EIA).
struct GasPrices: Decodable, Equatable, Sendable {
    struct AreaPrice: Equatable, Sendable {
        let area: String
        let dollarsPerGallon: Double
    }

    /// The Monday the averages are for, as yyyy-MM-dd.
    let week: String
    /// Area code, then fuel grade, then dollars per gallon.
    let prices: [String: [String: Double]]

    /// The state's own average when EIA publishes one, otherwise its region's.
    func average(for grade: FuelGrade, inState state: String) -> AreaPrice? {
        let candidates = [("S" + state, Self.stateNames[state]), Self.region(of: state)]
        for case let (code, name?) in candidates {
            if let price = prices[code]?[grade.rawValue] {
                return AreaPrice(area: name, dollarsPerGallon: price)
            }
        }
        return nil
    }

    var weekDate: Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: week)
    }

    private static let stateNames = [
        "CA": "California", "CO": "Colorado", "FL": "Florida", "MA": "Massachusetts", "MN": "Minnesota",
        "NY": "New York", "OH": "Ohio", "TX": "Texas", "WA": "Washington"
    ]

    private static func region(of state: String) -> (String, String?) {
        switch state {
        case "CT", "ME", "MA", "NH", "RI", "VT":
            return ("R1X", "New England")
        case "DE", "DC", "MD", "NJ", "NY", "PA":
            return ("R1Y", "Central Atlantic")
        case "FL", "GA", "NC", "SC", "VA", "WV":
            return ("R1Z", "Lower Atlantic")
        case "IL", "IN", "IA", "KS", "KY", "MI", "MN", "MO", "NE", "ND", "SD", "OH", "OK", "TN", "WI":
            return ("R20", "Midwest")
        case "AL", "AR", "LA", "MS", "NM", "TX":
            return ("R30", "Gulf Coast")
        case "CO", "ID", "MT", "UT", "WY":
            return ("R40", "Rocky Mountain")
        case "AK", "AZ", "CA", "HI", "NV", "OR", "WA":
            return ("R50", "West Coast")
        default:
            return ("", nil)
        }
    }
}

@MainActor
@Observable
final class GasPriceStore {
    // Updated every week by .github/workflows/gas-prices.yml, which keeps the EIA key out of the app.
    private static let url = URL(string: "https://raw.githubusercontent.com/tak2k/ForecastMyRoute/gas-prices/gas-prices.json")!

    private(set) var prices: GasPrices?
    private(set) var loadFailed = false

    func load() async {
        guard prices == nil else { return }
        loadFailed = false
        do {
            let (data, response) = try await URLSession.shared.data(from: Self.url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                loadFailed = true
                return
            }
            prices = try JSONDecoder().decode(GasPrices.self, from: data)
        } catch {
            if !Task.isCancelled { loadFailed = true }
        }
    }
}
