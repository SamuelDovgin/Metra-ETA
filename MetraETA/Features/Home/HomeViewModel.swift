import ActivityKit
import Foundation

@MainActor
final class HomeViewModel: ObservableObject {
    static let trackingLimit = 3

    @Published private(set) var preference: TripPreference
    @Published private(set) var arrivals: [TrainArrival] = []
    @Published private(set) var availability: FeedAvailability = .scheduledOnly
    @Published private(set) var realtimeTrips: [RealtimeTripUpdate] = []
    @Published private(set) var trackedTrains: [TrackedTrain] = []
    @Published private(set) var hiddenTrackingIDs: Set<String> = []
    @Published private(set) var showsRefreshProgress: Bool
    @Published private(set) var refreshingTrackingIDs: Set<String> = []
    @Published private(set) var trackingConfirmation: String?
    @Published private(set) var trackingSuccessCount = 0
    @Published private(set) var errorMessage: String?
    @Published private(set) var isLoading = false

    private let repository: any ArrivalProviding
    private let defaults: UserDefaults
    private let preferenceKey = "savedTripPreference"
    private let trackedTrainsKey = "trackedTrains"
    private let hiddenTrackingIDsKey = "hiddenTrackingIDs"
    private let refreshProgressKey = "showsRefreshProgress"
    private var confirmationTask: Task<Void, Never>?

    var visibleTrackedTrains: [TrackedTrain] {
        trackedTrains.filter { !hiddenTrackingIDs.contains($0.id) }
    }

    var hasHiddenTrackedTrains: Bool {
        trackedTrains.contains { hiddenTrackingIDs.contains($0.id) }
    }

    init(repository: any ArrivalProviding, defaults: UserDefaults = .standard) {
        self.repository = repository
        self.defaults = defaults
        if let data = defaults.data(forKey: preferenceKey),
           let saved = try? JSONDecoder().decode(TripPreference.self, from: data) {
            preference = Self.migratedPreference(saved)
        } else {
            preference = .defaultCommute
        }

        if let data = defaults.data(forKey: trackedTrainsKey),
           let saved = try? JSONDecoder().decode([TrackedTrain].self, from: data) {
            trackedTrains = saved
        }
        hiddenTrackingIDs = Set(defaults.stringArray(forKey: hiddenTrackingIDsKey) ?? [])
        showsRefreshProgress = defaults.object(forKey: refreshProgressKey) == nil
            ? true
            : defaults.bool(forKey: refreshProgressKey)
    }

    private static func migratedPreference(_ preference: TripPreference) -> TripPreference {
        let origin = preference.origin.id == "35TH-LOU-JONES"
            ? Station.louJones
            : preference.origin
        let destination = preference.destination.id == "TINLEY-80TH"
            ? Station.tinleyPark80th
            : preference.destination

        return TripPreference(
            origin: origin,
            destination: destination,
            preferredArrivalMinutes: preference.preferredArrivalMinutes,
            preferredTrainNumber: preference.preferredTrainNumber
        )
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        reconcileTrackingWithSystem()

        availability = await repository.availability()
        do {
            arrivals = try await repository.arrivals(for: preference)
            if availability == .realtime {
                realtimeTrips = (try? await repository.realtimeTrips()) ?? []
                await updateLiveActivities()
            } else {
                realtimeTrips = []
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func refreshRealtimeTrips() async {
        guard availability == .realtime else { return }
        realtimeTrips = (try? await repository.realtimeTrips()) ?? []
        await updateLiveActivities()
    }

    func refreshTracking(_ id: String) async {
        guard trackedTrains.contains(where: { $0.id == id }),
              !refreshingTrackingIDs.contains(id) else { return }

        refreshingTrackingIDs.insert(id)
        defer { refreshingTrackingIDs.remove(id) }
        let previousUpdate = trackedTrains.first { $0.id == id }?.lastUpdated

        do {
            realtimeTrips = try await repository.realtimeTrips(forceRefresh: true)
            await updateLiveActivities()
            let refreshed = trackedTrains.first { $0.id == id }
            if let previousUpdate,
               let refreshed,
               refreshed.lastUpdated > previousUpdate {
                showTrackingConfirmation(
                    "Updated \(refreshed.arrival.trainNumber) from Metra"
                )
            } else {
                errorMessage = "Metra’s current feed did not include a newer prediction for this train."
            }
        } catch {
            errorMessage = "Refresh failed: \(error.localizedDescription)"
        }
    }

    @discardableResult
    func selectAndTrack(_ trip: RealtimeTripUpdate) -> Bool {
        guard let prediction = trip.prediction(at: preference.destination) ?? trip.nextPrediction else {
            errorMessage = "This train does not currently include a usable stop prediction."
            return false
        }
        return selectAndTrack(trip, until: prediction)
    }

    @discardableResult
    func selectAndTrack(
        _ trip: RealtimeTripUpdate,
        until prediction: RealtimeTripUpdate.StopPrediction
    ) -> Bool {
        guard let expectedArrival = prediction.arrival ?? prediction.departure else {
            errorMessage = "That stop does not currently include a usable arrival prediction."
            return false
        }
        let delay = prediction.delaySeconds ?? 0
        let arrival = TrainArrival(
            id: trip.id,
            trainNumber: "#\(trip.trainNumber)",
            destination: stationName(for: prediction.stopID),
            scheduledDeparture: trip.predictions.first?.departure,
            scheduledArrival: expectedArrival.addingTimeInterval(TimeInterval(-delay)),
            predictedArrival: expectedArrival,
            source: .realtime
        )
        return selectAndTrack(
            arrival,
            destinationStopID: prediction.stopID,
            routeID: trip.routeID
        )
    }

    func updatePreference(_ newPreference: TripPreference) async {
        preference = newPreference
        if let data = try? JSONEncoder().encode(newPreference) {
            defaults.set(data, forKey: preferenceKey)
        }
        await load()
    }

    func restoreDefaultPreference() async {
        await updatePreference(.defaultCommute)
    }

    func clearError() {
        errorMessage = nil
    }

    @discardableResult
    func selectAndTrack(_ arrival: TrainArrival) -> Bool {
        selectAndTrack(
            arrival,
            destinationStopID: preference.destination.id,
            routeID: "RI"
        )
    }

    @discardableResult
    private func selectAndTrack(
        _ arrival: TrainArrival,
        destinationStopID: String,
        routeID: String
    ) -> Bool {
        guard trackedTrains.count < Self.trackingLimit else {
            errorMessage = "You can track up to \(Self.trackingLimit) trains at once. Stop one before adding another."
            return false
        }
        guard !trackedTrains.contains(where: {
            $0.arrival.trainNumber == arrival.trainNumber
                && $0.destinationStopID == destinationStopID
        }) else {
            errorMessage = "That train is already being tracked to this stop."
            return false
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            errorMessage = "Live Activities are disabled for this app."
            return false
        }

        let attributes = ArrivalActivityAttributes(
            trainNumber: arrival.trainNumber,
            destinationName: arrival.destination,
            stationName: arrival.destination,
            destinationStopID: destinationStopID,
            routeID: routeID
        )
        let now = Date()
        let state = ArrivalActivityAttributes.ContentState(
            expectedArrival: arrival.bestArrival,
            scheduledDeparture: arrival.scheduledDeparture,
            delayMinutes: arrival.delayMinutes,
            statusText: arrival.source.rawValue,
            lastUpdated: now,
            showsRefreshProgress: showsRefreshProgress
        )

        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: arrival.bestArrival),
                pushType: nil
            )
            trackedTrains.append(
                TrackedTrain(
                    id: activity.id,
                    arrival: arrival,
                    destinationStopID: destinationStopID,
                    routeID: routeID,
                    lastUpdated: now
                )
            )
            persistTracking()
            showTrackingConfirmation(
                "Tracking \(arrival.trainNumber) to \(arrival.destination)"
            )
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func hideTrackingCard(_ id: String) {
        hiddenTrackingIDs.insert(id)
        persistTracking()
    }

    func showAllTrackingCards() {
        hiddenTrackingIDs.removeAll()
        persistTracking()
    }

    func stopTracking(_ id: String) {
        trackedTrains.removeAll { $0.id == id }
        hiddenTrackingIDs.remove(id)
        persistTracking()
        Task {
            guard let activity = Activity<ArrivalActivityAttributes>.activities.first(where: {
                $0.id == id
            }) else { return }
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    func stopAllTracking() {
        trackedTrains.removeAll()
        hiddenTrackingIDs.removeAll()
        persistTracking()
        Task {
            for activity in Activity<ArrivalActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    func setRefreshProgressEnabled(_ enabled: Bool) {
        showsRefreshProgress = enabled
        defaults.set(enabled, forKey: refreshProgressKey)
        Task { await updateActivitySettings() }
    }

    private func updateActivitySettings() async {
        for activity in Activity<ArrivalActivityAttributes>.activities {
            let current = activity.content.state
            let state = ArrivalActivityAttributes.ContentState(
                expectedArrival: current.expectedArrival,
                scheduledDeparture: current.scheduledDeparture,
                delayMinutes: current.delayMinutes,
                statusText: current.statusText,
                lastUpdated: current.lastUpdated,
                showsRefreshProgress: showsRefreshProgress
            )
            await activity.update(
                ActivityContent(state: state, staleDate: current.expectedArrival)
            )
        }
    }

    private func showTrackingConfirmation(_ message: String) {
        confirmationTask?.cancel()
        trackingConfirmation = message
        trackingSuccessCount += 1
        confirmationTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.trackingConfirmation = nil
        }
    }

    private func updateLiveActivities() async {
        var endedIDs: Set<String> = []
        let now = Date()

        for activity in Activity<ArrivalActivityAttributes>.activities {
            let number = activity.attributes.trainNumber.filter(\.isNumber)
            guard let trip = realtimeTrips.first(where: {
                $0.trainNumber == number && $0.routeID == activity.attributes.routeID
            }),
            let prediction = trip.predictions.first(where: {
                $0.stopID == activity.attributes.destinationStopID
            }),
            let expectedArrival = prediction.arrival ?? prediction.departure else {
                continue
            }

            let delay = prediction.delaySeconds ?? 0
            let scheduledArrival = expectedArrival.addingTimeInterval(TimeInterval(-delay))
            let state = ArrivalActivityAttributes.ContentState(
                expectedArrival: expectedArrival,
                scheduledDeparture: trip.predictions.first?.departure,
                delayMinutes: max(0, delay / 60),
                statusText: "Live",
                lastUpdated: now,
                showsRefreshProgress: showsRefreshProgress
            )

            if let index = trackedTrains.firstIndex(where: { $0.id == activity.id }) {
                trackedTrains[index].arrival = TrainArrival(
                    id: trip.id,
                    trainNumber: "#\(trip.trainNumber)",
                    destination: activity.attributes.stationName,
                    scheduledDeparture: trip.predictions.first?.departure,
                    scheduledArrival: scheduledArrival,
                    predictedArrival: expectedArrival,
                    source: .realtime
                )
                trackedTrains[index].lastUpdated = now
            }

            if expectedArrival <= now {
                await activity.end(
                    ActivityContent(state: state, staleDate: nil),
                    dismissalPolicy: .default
                )
                endedIDs.insert(activity.id)
            } else {
                await activity.update(
                    ActivityContent(state: state, staleDate: expectedArrival)
                )
            }
        }

        if !endedIDs.isEmpty {
            trackedTrains.removeAll { endedIDs.contains($0.id) }
            hiddenTrackingIDs.subtract(endedIDs)
        }
        persistTracking()
    }

    private func persistTracking() {
        if let data = try? JSONEncoder().encode(trackedTrains) {
            defaults.set(data, forKey: trackedTrainsKey)
        }
        defaults.set(Array(hiddenTrackingIDs), forKey: hiddenTrackingIDsKey)
    }

    private func reconcileTrackingWithSystem() {
        let activeIDs = Set(
            Activity<ArrivalActivityAttributes>.activities.map(\.id)
        )
        trackedTrains.removeAll { !activeIDs.contains($0.id) }
        hiddenTrackingIDs.formIntersection(activeIDs)
        persistTracking()
    }

    private func stationName(for stopID: String) -> String {
        Station.rockIslandStops.first { $0.id == stopID }?.name ?? stopID
    }
}
