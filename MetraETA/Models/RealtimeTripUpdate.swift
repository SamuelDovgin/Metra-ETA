import Foundation

struct RealtimeTripUpdate: Identifiable, Hashable, Sendable {
    struct StopPrediction: Hashable, Sendable {
        let stopID: String
        let arrival: Date?
        let departure: Date?
        let delaySeconds: Int?
    }

    let id: String
    let tripID: String
    let routeID: String
    let trainNumber: String
    let predictions: [StopPrediction]

    func prediction(at station: Station) -> StopPrediction? {
        predictions.first { $0.stopID == station.id }
    }

    var nextPrediction: StopPrediction? {
        predictions.first { ($0.arrival ?? $0.departure ?? .distantPast) > Date() }
            ?? predictions.last
    }
}

