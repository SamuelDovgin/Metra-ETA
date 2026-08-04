import Foundation

enum FeedAvailability: Equatable, Sendable {
    case scheduledOnly
    case realtime
    case unavailable(message: String)

    var label: String {
        switch self {
        case .scheduledOnly: "Schedule mode"
        case .realtime: "Live data"
        case .unavailable: "Feed unavailable"
        }
    }
}

