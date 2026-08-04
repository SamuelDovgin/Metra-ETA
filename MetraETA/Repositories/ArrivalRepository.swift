import Foundation

protocol ArrivalProviding: Sendable {
    func arrivals(for preference: TripPreference) async throws -> [TrainArrival]
    func realtimeTrips() async throws -> [RealtimeTripUpdate]
    func realtimeTrips(forceRefresh: Bool) async throws -> [RealtimeTripUpdate]
    func availability() async -> FeedAvailability
}

struct ArrivalRepository: ArrivalProviding {
    private let feedClient: MetraFeedClient
    private let now: @Sendable () -> Date

    static let live = ArrivalRepository(
        feedClient: MetraFeedClient(configuration: MetraAPIConfiguration())
    )

    init(
        feedClient: MetraFeedClient,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.feedClient = feedClient
        self.now = now
    }

    func availability() async -> FeedAvailability {
        await feedClient.hasRealtimeAccess ? .realtime : .scheduledOnly
    }

    func arrivals(for preference: TripPreference) async throws -> [TrainArrival] {
        let baseline = now()
        let preferredArrival = preference.nextPreferredArrival(after: baseline)
        let fallback = scheduledFallback(
            for: preference,
            preferredArrival: preferredArrival
        )

        guard await feedClient.hasRealtimeAccess else { return fallback }

        do {
            let liveTrips = try await realtimeTrips()
            let candidates = liveTrips.compactMap { trip -> (RealtimeTripUpdate, RealtimeTripUpdate.StopPrediction, Date)? in
                guard trip.routeID == "RI",
                      let prediction = trip.prediction(at: preference.destination),
                      let arrival = prediction.arrival ?? prediction.departure,
                      arrival > baseline.addingTimeInterval(-5 * 60),
                      abs(arrival.timeIntervalSince(preferredArrival)) <= 2 * 60 * 60 else {
                    return nil
                }
                return (trip, prediction, arrival)
            }
            .sorted { abs($0.2.timeIntervalSince(preferredArrival)) < abs($1.2.timeIntervalSince(preferredArrival)) }

            guard !candidates.isEmpty else { return fallback }
            return candidates.prefix(3).map { trip, prediction, predictedArrival in
                let delay = prediction.delaySeconds ?? 0
                let scheduledArrival = predictedArrival.addingTimeInterval(TimeInterval(-delay))
                let originPrediction = trip.prediction(at: preference.origin)
                return TrainArrival(
                    id: trip.id,
                    trainNumber: "#\(trip.trainNumber)",
                    destination: preference.destination.name,
                    scheduledDeparture: originPrediction?.departure ?? originPrediction?.arrival,
                    scheduledArrival: scheduledArrival,
                    predictedArrival: predictedArrival,
                    source: .realtime
                )
            }
        } catch {
            return fallback
        }
    }

    func realtimeTrips() async throws -> [RealtimeTripUpdate] {
        try await realtimeTrips(forceRefresh: false)
    }

    func realtimeTrips(forceRefresh: Bool) async throws -> [RealtimeTripUpdate] {
        let data = try await feedClient.fetchRealtimeFeed(
            .tripUpdates,
            forceRefresh: forceRefresh
        )
        return try MetraRealtimeDecoder.decodeTripUpdates(data)
    }

    private func scheduledFallback(
        for preference: TripPreference,
        preferredArrival: Date
    ) -> [TrainArrival] {
        return [0, 30, 60].enumerated().map { index, minuteOffset in
            let arrival = preferredArrival.addingTimeInterval(TimeInterval(minuteOffset * 60))
            let isSuppliedDefault = index == 0 && preference == .defaultCommute
            return TrainArrival(
                id: "preference-\(index)-\(Int(arrival.timeIntervalSince1970))",
                trainNumber: index == 0
                    ? (preference.preferredTrainNumber.map { "#\($0)" } ?? "Preferred")
                    : "Later +\(minuteOffset)m",
                destination: preference.destination.name,
                scheduledDeparture: isSuppliedDefault
                    ? arrival.addingTimeInterval(-38 * 60)
                    : nil,
                scheduledArrival: arrival,
                predictedArrival: nil,
                source: .scheduled
            )
        }
    }
}
