import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel: HomeViewModel
    @State private var showsTripEditor = false
    @State private var showsSettings = false
    @State private var navigationID = UUID()

    init(viewModel: HomeViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            List {
                stationCard
                    .homeListRow()

                ForEach(viewModel.visibleTrackedTrains) { trackedTrain in
                    trackingCard(trackedTrain)
                        .homeListRow()
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                viewModel.stopTracking(trackedTrain.id)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }

                feedNotice
                    .homeListRow()
                trainBrowserLink
                    .homeListRow()
                arrivalsSection
                    .homeListRow()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Metra ETA")
            .toolbar {
                if viewModel.hasHiddenTrackedTrains {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Show tracked trains", systemImage: "livephoto") {
                            viewModel.showAllTrackingCards()
                        }
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Settings", systemImage: "gearshape") {
                        showsSettings = true
                    }
                    Button("Edit trip", systemImage: "slider.horizontal.3") {
                        showsTripEditor = true
                    }
                }
            }
            .refreshable { await viewModel.load() }
            .task {
                await viewModel.load()
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 30_000_000_000)
                    guard !Task.isCancelled else { return }
                    await viewModel.refreshRealtimeTrips()
                }
            }
            .sheet(isPresented: $showsTripEditor) {
                TripEditorView(preference: viewModel.preference) { newPreference in
                    Task { await viewModel.updatePreference(newPreference) }
                }
            }
            .sheet(isPresented: $showsSettings) {
                TrackingSettingsView(viewModel: viewModel)
            }
            .alert("Couldn’t update", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "Unknown error")
            }
            .overlay(alignment: .top) {
                if let confirmation = viewModel.trackingConfirmation {
                    trackingConfirmationBanner(confirmation)
                        .padding(.horizontal)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.spring, value: viewModel.trackingConfirmation)
            .sensoryFeedback(.success, trigger: viewModel.trackingSuccessCount)
        }
        .id(navigationID)
    }

    private var stationCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Preferred trip", systemImage: "tram.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Change") { showsTripEditor = true }
                    .font(.subheadline.weight(.semibold))
            }

            routeRow(label: "FROM", station: viewModel.preference.origin)
            Divider()
            routeRow(label: "TO", station: viewModel.preference.destination)

            HStack {
                Label("Arrive by", systemImage: "clock")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(
                    viewModel.preference.nextPreferredArrival(after: .now),
                    style: .time
                )
                .font(.headline)
            }

            if viewModel.preference == .defaultCommute {
                Text("Default: train #305 · 5:12 PM departure · 5:50 PM arrival on the supplied weekday schedule")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private func routeRow(label: String, station: Station) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .leading)
            Text(station.name)
                .font(.headline)
        }
    }

    private var feedNotice: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: viewModel.availability == .realtime ? "dot.radiowaves.left.and.right" : "clock.badge.exclamationmark")
                .foregroundStyle(viewModel.availability == .realtime ? .green : .orange)
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.availability.label).font(.headline)
                Text(viewModel.availability == .realtime
                     ? "Arrival predictions are updating from Metra’s trip feed."
                     : "Times use the schedule until a key is added to Config/Local.xcconfig.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    private var arrivalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Closest trains to your arrival time").font(.title3.bold())

            if viewModel.isLoading && viewModel.arrivals.isEmpty {
                ProgressView().frame(maxWidth: .infinity)
            } else {
                ForEach(viewModel.arrivals) { arrival in
                    ArrivalRow(arrival: arrival) {
                        viewModel.selectAndTrack(arrival)
                    }
                }
            }
        }
    }

    private var trainBrowserLink: some View {
        NavigationLink {
            LineBrowserView(viewModel: viewModel) {
                navigationID = UUID()
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "list.bullet.indent")
                    .font(.title2)
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Browse lines and trains")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Choose a line, open a train, then track it")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .background(.background, in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private func trackingCard(_ trackedTrain: TrackedTrain) -> some View {
        let train = trackedTrain.arrival
        let tint = ActivityStatusStyle.color(delayMinutes: train.delayMinutes)

        return VStack(spacing: 16) {
            HStack(spacing: 12) {
                ActivityRefreshRing(
                    lastUpdated: trackedTrain.lastUpdated,
                    tint: tint,
                    isEnabled: viewModel.showsRefreshProgress,
                    size: 40
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text("Train \(train.trainNumber)")
                        .font(.headline)
                    Label(train.destination, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                ActivityStatusBadge(delayMinutes: train.delayMinutes)
                Menu("Tracking options", systemImage: "ellipsis.circle") {
                    Button("Hide from Home", systemImage: "eye.slash") {
                        viewModel.hideTrackingCard(trackedTrain.id)
                    }
                    Button("Stop Live Activity", systemImage: "stop.circle", role: .destructive) {
                        viewModel.stopTracking(trackedTrain.id)
                    }
                }
                .labelStyle(.iconOnly)
            }

            Divider()

            HStack(alignment: .lastTextBaseline) {
                MinuteCountdown(
                    expectedArrival: train.bestArrival,
                    scheduledDeparture: train.scheduledDeparture
                )
                .foregroundStyle(tint)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(train.bestArrival, style: .time)
                        .font(.headline)
                    Text("expected arrival")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Label("Updated", systemImage: "arrow.clockwise")
                Text(trackedTrain.lastUpdated, style: .relative)
                Spacer()
                Text("Live Activity \(viewModel.trackedTrains.firstIndex(of: trackedTrain).map { $0 + 1 } ?? 1) of \(viewModel.trackedTrains.count)")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            Divider()

            NavigationLink {
                TrackedTrainDetailView(
                    trackingID: trackedTrain.id,
                    viewModel: viewModel
                )
            } label: {
                HStack {
                    Label("View details and refresh", systemImage: "info.circle")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(.blue)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(tint.opacity(0.22), lineWidth: 1)
        )
    }

    private func trackingConfirmationBanner(_ message: String) -> some View {
        Label(message, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.green, in: Capsule())
            .shadow(radius: 8, y: 4)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.clearError() } }
        )
    }
}

private extension View {
    func homeListRow() -> some View {
        listRowInsets(
            EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        )
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}

private struct TrackedTrainDetailView: View {
    let trackingID: String
    @ObservedObject var viewModel: HomeViewModel

    private var trackedTrain: TrackedTrain? {
        viewModel.trackedTrains.first { $0.id == trackingID }
    }

    var body: some View {
        Group {
            if let trackedTrain {
                detailContent(trackedTrain)
            } else {
                ContentUnavailableView(
                    "Tracking ended",
                    systemImage: "checkmark.circle",
                    description: Text("This train is no longer an active Live Activity.")
                )
            }
        }
        .navigationTitle(trackedTrain.map { "Train \($0.arrival.trainNumber)" } ?? "Train details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detailContent(_ trackedTrain: TrackedTrain) -> some View {
        let arrival = trackedTrain.arrival
        let tint = ActivityStatusStyle.color(delayMinutes: arrival.delayMinutes)
        let isRefreshing = viewModel.refreshingTrackingIDs.contains(trackingID)

        return ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 16) {
                    HStack(spacing: 14) {
                        ActivityRefreshRing(
                            lastUpdated: trackedTrain.lastUpdated,
                            tint: tint,
                            isEnabled: viewModel.showsRefreshProgress,
                            size: 48
                        )
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Train \(arrival.trainNumber)")
                                .font(.title2.bold())
                            Text(MetraLine.all.first { $0.id == trackedTrain.routeID }?.name ?? trackedTrain.routeID)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        ActivityStatusBadge(delayMinutes: arrival.delayMinutes)
                    }

                    Divider()

                    MinuteCountdown(
                        expectedArrival: arrival.bestArrival,
                        scheduledDeparture: arrival.scheduledDeparture
                    )
                    .foregroundStyle(tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding()
                .background(.background, in: RoundedRectangle(cornerRadius: 22))

                VStack(spacing: 0) {
                    detailRow("Tracking until", value: arrival.destination)
                    Divider()
                    detailRow(
                        "Expected arrival",
                        value: arrival.bestArrival.formatted(date: .omitted, time: .shortened)
                    )
                    Divider()
                    detailRow(
                        "Last feed update",
                        value: trackedTrain.lastUpdated.formatted(date: .omitted, time: .standard)
                    )
                    Divider()
                    detailRow(
                        "Activity",
                        value: "\((viewModel.trackedTrains.firstIndex(of: trackedTrain) ?? 0) + 1) of \(viewModel.trackedTrains.count)"
                    )
                }
                .padding(.horizontal)
                .background(.background, in: RoundedRectangle(cornerRadius: 22))

                Button {
                    Task { await viewModel.refreshTracking(trackingID) }
                } label: {
                    HStack(spacing: 10) {
                        if isRefreshing {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(isRefreshing ? "Refreshing…" : "Refresh now")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(tint, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .disabled(isRefreshing)

                Text("Refresh now requests the latest trip update directly from Metra and resets the 30-second ring when a prediction is received.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    private func detailRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 14)
    }
}

private struct TrackingSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: HomeViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(
                        "30-second refresh ring",
                        isOn: Binding(
                            get: { viewModel.showsRefreshProgress },
                            set: { viewModel.setRefreshProgressEnabled($0) }
                        )
                    )
                    Label(
                        "Green means on time. Red means late.",
                        systemImage: "circle.lefthalf.filled"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                } header: {
                    Text("Dynamic Island")
                } footer: {
                    Text("Enabled by default. The ring fills between real Metra feed refreshes and stays full when iOS suspends network updates.")
                }

                Section {
                    LabeledContent(
                        "Active Live Activities",
                        value: "\(viewModel.trackedTrains.count) of \(HomeViewModel.trackingLimit)"
                    )
                    if viewModel.hasHiddenTrackedTrains {
                        Button("Show hidden tracking cards") {
                            viewModel.showAllTrackingCards()
                        }
                    }
                    if !viewModel.trackedTrains.isEmpty {
                        Button("Stop all Live Activities", role: .destructive) {
                            viewModel.stopAllTracking()
                        }
                    }
                } header: {
                    Text("Multiple trains")
                } footer: {
                    Text("iOS controls which activity is primary and lets you move among active activities in the Dynamic Island.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct LineBrowserView: View {
    @ObservedObject var viewModel: HomeViewModel
    let onTracked: () -> Void

    var body: some View {
        List {
            Section("Your default") {
                lineLink(MetraLine(id: "RI", name: "Rock Island"))
            }

            Section("All Metra lines") {
                ForEach(MetraLine.all.filter { $0.id != "RI" }) { line in
                    lineLink(line)
                }
            }
        }
        .navigationTitle("Train lines")
        .refreshable { await viewModel.refreshRealtimeTrips() }
        .task { await viewModel.refreshRealtimeTrips() }
    }

    private func lineLink(_ line: MetraLine) -> some View {
        NavigationLink {
            TrainBrowserView(line: line, viewModel: viewModel, onTracked: onTracked)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(line.name).font(.headline)
                    Text(line.id).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                let count = viewModel.realtimeTrips.filter { $0.routeID == line.id }.count
                Text(count == 1 ? "1 live" : "\(count) live")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(count > 0 ? .green : .secondary)
            }
        }
    }
}

private struct TrainBrowserView: View {
    let line: MetraLine
    @ObservedObject var viewModel: HomeViewModel
    let onTracked: () -> Void

    private var trips: [RealtimeTripUpdate] {
        viewModel.realtimeTrips
            .filter { $0.routeID == line.id }
            .sorted {
                ($0.nextPrediction?.arrival ?? $0.nextPrediction?.departure ?? .distantFuture)
                    < ($1.nextPrediction?.arrival ?? $1.nextPrediction?.departure ?? .distantFuture)
            }
    }

    var body: some View {
        Group {
            if trips.isEmpty {
                ContentUnavailableView(
                    "No live trains in the feed",
                    systemImage: "tram",
                    description: Text("Pull to refresh. Scheduled trains will appear here after the static GTFS browser is connected.")
                )
            } else {
                List(trips) { trip in
                    NavigationLink {
                        TrainDetailView(
                            trip: trip,
                            line: line,
                            viewModel: viewModel,
                            onTracked: onTracked
                        )
                    } label: {
                        RealtimeTrainRow(trip: trip)
                    }
                }
            }
        }
        .navigationTitle(line.name)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await viewModel.refreshRealtimeTrips() }
    }
}

private struct RealtimeTrainRow: View {
    let trip: RealtimeTripUpdate

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Train #\(trip.trainNumber)")
                    .font(.headline)
                if let prediction = trip.nextPrediction {
                    Text(stationName(for: prediction.stopID))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let time = trip.nextPrediction?.arrival ?? trip.nextPrediction?.departure {
                Text(time, style: .time)
                    .font(.subheadline.weight(.semibold))
            }
        }
    }

    private func stationName(for stopID: String) -> String {
        Station.rockIslandStops.first { $0.id == stopID }?.name ?? stopID
    }
}

private struct TrainDetailView: View {
    let trip: RealtimeTripUpdate
    let line: MetraLine
    @ObservedObject var viewModel: HomeViewModel
    let onTracked: () -> Void
    @State private var showsTrackingSetup = false

    var body: some View {
        List {
            Section {
                LabeledContent("Line", value: line.name)
                LabeledContent("Train", value: "#\(trip.trainNumber)")
                LabeledContent("Feed trip ID", value: trip.tripID)
            }

            Section("Stop predictions") {
                ForEach(Array(trip.predictions.enumerated()), id: \.offset) { _, prediction in
                    HStack {
                        Text(stationName(for: prediction.stopID))
                        Spacer()
                        if let time = prediction.arrival ?? prediction.departure {
                            Text(time, style: .time)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                Button {
                    showsTrackingSetup = true
                } label: {
                    PrimaryActionLabel(
                        title: "Set up Live Activity",
                        subtitle: "Choose a destination stop",
                        systemImage: "livephoto"
                    )
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .navigationTitle("Train #\(trip.trainNumber)")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsTrackingSetup) {
            TrackTrainSetupView(
                trip: trip,
                line: line,
                preferredStopID: viewModel.preference.destination.id
            ) { prediction in
                if viewModel.selectAndTrack(trip, until: prediction) {
                    showsTrackingSetup = false
                    onTracked()
                }
            }
        }
    }

    private func stationName(for stopID: String) -> String {
        Station.rockIslandStops.first { $0.id == stopID }?.name ?? stopID
    }
}

private struct TrackTrainSetupView: View {
    @Environment(\.dismiss) private var dismiss

    let trip: RealtimeTripUpdate
    let line: MetraLine
    let onConfirm: (RealtimeTripUpdate.StopPrediction) -> Void

    @State private var selectedStopID: String

    init(
        trip: RealtimeTripUpdate,
        line: MetraLine,
        preferredStopID: String,
        onConfirm: @escaping (RealtimeTripUpdate.StopPrediction) -> Void
    ) {
        self.trip = trip
        self.line = line
        self.onConfirm = onConfirm
        let upcoming = trip.predictions.filter {
            ($0.arrival ?? $0.departure ?? .distantPast) > Date().addingTimeInterval(-60)
        }
        let initial = upcoming.first { $0.stopID == preferredStopID }
            ?? upcoming.first
        _selectedStopID = State(initialValue: initial?.stopID ?? "")
    }

    private var predictions: [RealtimeTripUpdate.StopPrediction] {
        trip.predictions.filter {
            ($0.arrival ?? $0.departure ?? .distantPast) > Date().addingTimeInterval(-60)
        }
    }

    private var selectedPrediction: RealtimeTripUpdate.StopPrediction? {
        predictions.first { $0.stopID == selectedStopID }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Line", value: line.name)
                    LabeledContent("Train", value: "#\(trip.trainNumber)")
                    LabeledContent("Status", value: trainStatus)
                } header: {
                    Text("Train details")
                }

                Section {
                    Picker("Track until", selection: $selectedStopID) {
                        ForEach(predictions, id: \.stopID) { prediction in
                            Text(stationName(for: prediction.stopID))
                                .tag(prediction.stopID)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    if let prediction = selectedPrediction,
                       let arrival = prediction.arrival ?? prediction.departure {
                        LabeledContent("Expected arrival") {
                            Text(arrival, style: .time)
                        }
                        LabeledContent("Prediction", value: delayText(prediction))
                    }
                } header: {
                    Text("Destination stop")
                } footer: {
                    Text("The Dynamic Island will count down until this train reaches the selected stop.")
                }

                Section {
                    Button {
                        guard let selectedPrediction else { return }
                        onConfirm(selectedPrediction)
                    } label: {
                        PrimaryActionLabel(
                            title: "Start Live Activity",
                            subtitle: "Track until \(stationName(for: selectedStopID))",
                            systemImage: "checkmark.circle.fill"
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedPrediction == nil)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
            .navigationTitle("Track train #\(trip.trainNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var trainStatus: String {
        guard let firstDeparture = predictions.first?.departure else { return "Live" }
        return firstDeparture > .now ? "Train not started" : "In service"
    }

    private func delayText(_ prediction: RealtimeTripUpdate.StopPrediction) -> String {
        let minutes = max(0, (prediction.delaySeconds ?? 0) / 60)
        return minutes == 0 ? "On time" : "\(minutes) min late"
    }

    private func stationName(for stopID: String) -> String {
        Station.rockIslandStops.first { $0.id == stopID }?.name ?? stopID
    }
}

private struct PrimaryActionLabel: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .opacity(0.82)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .background(
            LinearGradient(
                colors: [Color.blue, Color.indigo],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .shadow(color: .blue.opacity(0.22), radius: 10, y: 5)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct ArrivalRow: View {
    let arrival: TrainArrival
    let onStartActivity: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(arrival.trainNumber).font(.headline)
                if let departure = arrival.scheduledDeparture {
                    Text("Departs \(departure.formatted(date: .omitted, time: .shortened))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("to \(arrival.destination)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 5) {
                Text(arrival.bestArrival, style: .time).font(.headline)
                Text(arrival.source.rawValue)
                    .font(.caption)
                    .foregroundStyle(arrival.source == .realtime ? .green : .secondary)
            }
            Button(action: onStartActivity) {
                Image(systemName: "livephoto")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Color.blue, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start Live Activity for \(arrival.trainNumber)")
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct TripEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var origin: Station
    @State private var destination: Station
    @State private var arrivalTime: Date

    let onSave: (TripPreference) -> Void

    init(preference: TripPreference, onSave: @escaping (TripPreference) -> Void) {
        _origin = State(initialValue: preference.origin)
        _destination = State(initialValue: preference.destination)
        let time = Calendar.current.date(
            bySettingHour: preference.preferredHour,
            minute: preference.preferredMinute,
            second: 0,
            of: Date()
        ) ?? Date()
        _arrivalTime = State(initialValue: time)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    Picker("Departure stop", selection: $origin) {
                        ForEach(Station.rockIslandStops) { station in
                            Text(station.name).tag(station)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    Picker("Destination", selection: $destination) {
                        ForEach(Station.rockIslandStops) { station in
                            Text(station.name).tag(station)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section {
                    DatePicker(
                        "Arrive by",
                        selection: $arrivalTime,
                        displayedComponents: .hourAndMinute
                    )
                } header: {
                    Text("Preferred time")
                } footer: {
                    Text("Metra ETA will select the trip closest to this arrival time when GTFS schedule matching is connected.")
                }

                Section {
                    Button("Restore Lou Jones → Tinley–80th at 5:50 PM") {
                        applyDefault()
                    }
                } footer: {
                    Text("The supplied schedule shows train #305 departing at 5:12 PM and arriving at 5:50 PM.")
                }
            }
            .navigationTitle("Preferred trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(origin == destination)
                }
            }
        }
    }

    private func applyDefault() {
        let preference = TripPreference.defaultCommute
        origin = preference.origin
        destination = preference.destination
        arrivalTime = Calendar.current.date(
            bySettingHour: preference.preferredHour,
            minute: preference.preferredMinute,
            second: 0,
            of: Date()
        ) ?? arrivalTime
    }

    private func save() {
        let components = Calendar.current.dateComponents([.hour, .minute], from: arrivalTime)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let isDefault = origin == TripPreference.defaultCommute.origin
            && destination == TripPreference.defaultCommute.destination
            && minutes == TripPreference.defaultCommute.preferredArrivalMinutes
        onSave(
            TripPreference(
                origin: origin,
                destination: destination,
                preferredArrivalMinutes: minutes,
                preferredTrainNumber: isDefault ? "305" : nil
            )
        )
        dismiss()
    }
}

#Preview {
    HomeView(viewModel: HomeViewModel(repository: ArrivalRepository.live))
}
