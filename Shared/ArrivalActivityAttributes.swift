import ActivityKit
import Foundation

struct ArrivalActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let expectedArrival: Date
        let scheduledDeparture: Date?
        let delayMinutes: Int?
        let statusText: String
        let lastUpdated: Date
        let showsRefreshProgress: Bool
    }

    let trainNumber: String
    let destinationName: String
    let stationName: String
    let destinationStopID: String
    let routeID: String
}
