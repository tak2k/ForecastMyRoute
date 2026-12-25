import Foundation

struct MinutePrecipitation: Hashable, Sendable {
    enum Kind: Sendable {
        case rain
        case snow
        case mix

        var name: String {
            switch self {
            case .rain: return "Rain"
            case .snow: return "Snow"
            case .mix: return "Wintry mix"
            }
        }
    }

    let date: Date
    /// 0...1
    let chance: Double
    let intensityMMPerHour: Double
    let kind: Kind

    var isWet: Bool { chance >= 0.3 && intensityMMPerHour >= 0.1 }
}

/// Puts the minute-by-minute forecast into one sentence.
struct RainOutlook: Equatable {
    let message: String
    let minutes: [MinutePrecipitation]
    let isDry: Bool

    /// Nil where Apple has no minute forecast, or once too little of it is left to be useful.
    init?(minutes: [MinutePrecipitation], now: Date) {
        let upcoming = minutes.filter { $0.date > now.addingTimeInterval(-60) && $0.date <= now.addingTimeInterval(3600) }
        guard upcoming.count >= 15, let first = upcoming.first, let last = upcoming.last else { return nil }

        func minutesAway(_ index: Int) -> Int {
            max(1, Int((upcoming[index].date.timeIntervalSince(now) / 60).rounded()))
        }
        /// Changes shorter than three minutes are skipped, so one odd minute doesn't change the message.
        func change(toWet wet: Bool, from start: Int) -> Int? {
            (start..<upcoming.count).first { index in
                index + 3 <= upcoming.count && upcoming[index..<(index + 3)].allSatisfy { $0.isWet == wet }
            }
        }
        func count(_ value: Int) -> String { value == 1 ? "1 minute" : "\(value) minutes" }

        let covered = Int((last.date.timeIntervalSince(now) / 60).rounded())
        let period = covered >= 55 ? "hour" : count(covered)
        self.minutes = upcoming

        if first.isWet {
            isDry = false
            message = change(toWet: false, from: 1).map { "\(first.kind.name) stopping in \(count(minutesAway($0)))" }
                ?? "\(first.kind.name) for the next \(period)"
        } else if let start = change(toWet: true, from: 0) {
            isDry = false
            var text = "\(upcoming[start].kind.name) starting in \(count(minutesAway(start)))"
            if let stop = change(toWet: false, from: start) {
                text += ", lasting about \(count(minutesAway(stop) - minutesAway(start)))"
            }
            message = text
        } else {
            isDry = true
            message = "No rain or snow expected in the next \(period)"
        }
    }
}
