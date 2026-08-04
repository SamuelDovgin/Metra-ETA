import Foundation

struct TrackedTrain: Identifiable, Codable, Hashable, Sendable {
    let id: String
    var arrival: TrainArrival
    let destinationStopID: String
    let routeID: String
    var lastUpdated: Date
}
