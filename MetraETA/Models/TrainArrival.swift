import Foundation

struct TrainArrival: Identifiable, Codable, Hashable, Sendable {
    enum Source: String, Codable, Sendable {
        case scheduled = "Scheduled"
        case realtime = "Live"
    }

    let id: String
    let trainNumber: String
    let destination: String
    let scheduledDeparture: Date?
    let scheduledArrival: Date
    let predictedArrival: Date?
    let source: Source

    var bestArrival: Date { predictedArrival ?? scheduledArrival }

    var delayMinutes: Int? {
        guard let predictedArrival else { return nil }
        return max(0, Int(predictedArrival.timeIntervalSince(scheduledArrival) / 60))
    }
}
