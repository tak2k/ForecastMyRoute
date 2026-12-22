import Foundation
import SwiftUI

enum AlertSeverity: String, Codable, Hashable, Comparable, Sendable {
    case unknown
    case minor
    case moderate
    case severe
    case extreme

    init(rawNWSValue: String?) {
        switch rawNWSValue?.lowercased() {
        case "minor": self = .minor
        case "moderate": self = .moderate
        case "severe": self = .severe
        case "extreme": self = .extreme
        default: self = .unknown
        }
    }

    private var rank: Int {
        switch self {
        case .unknown: return 0
        case .minor: return 1
        case .moderate: return 2
        case .severe: return 3
        case .extreme: return 4
        }
    }

    static func < (lhs: AlertSeverity, rhs: AlertSeverity) -> Bool {
        lhs.rank < rhs.rank
    }

    var bsVariant: BSVariant {
        switch self {
        case .extreme, .severe: return .danger
        case .moderate: return .warning
        case .minor: return .info
        case .unknown: return .secondary
        }
    }

    var color: Color {
        switch self {
        case .extreme: return BSColor.indigo
        case .severe: return BSColor.danger
        case .moderate: return BSColor.warning
        case .minor: return BSColor.info
        case .unknown: return BSColor.secondary
        }
    }
}

struct WeatherAlert: Identifiable, Hashable, Sendable {
    let id: String
    let event: String
    let severity: AlertSeverity
    let headline: String
    let descriptionText: String
    let instruction: String?
    let areaDescription: String
    let effective: Date?
    let expires: Date?

    func overlaps(start: Date, end: Date) -> Bool {
        if let effective, effective > end {
            return false
        }
        if let expires, expires < start {
            return false
        }
        return true
    }
}
