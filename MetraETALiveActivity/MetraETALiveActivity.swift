import ActivityKit
import SwiftUI
import WidgetKit

struct MetraETALiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ArrivalActivityAttributes.self) { context in
            lockScreenView(context)
                .activityBackgroundTint(Color(.systemBackground))
                .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            let tint = ActivityStatusStyle.color(
                delayMinutes: context.state.delayMinutes
            )

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        ActivityRefreshRing(
                            lastUpdated: context.state.lastUpdated,
                            tint: tint,
                            isEnabled: context.state.showsRefreshProgress,
                            size: 28
                        )
                        Text(context.attributes.trainNumber)
                            .font(.headline)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("ARRIVES")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(context.state.expectedArrival, style: .time)
                            .font(.headline)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 9) {
                        HStack(spacing: 8) {
                            Image(systemName: "mappin.and.ellipse")
                                .foregroundStyle(tint)
                            Text(context.attributes.stationName)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            ActivityStatusBadge(
                                delayMinutes: context.state.delayMinutes
                            )
                        }

                        Divider().opacity(0.45)

                        HStack(alignment: .lastTextBaseline) {
                            Text("Arrival countdown")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            MinuteCountdown(
                                expectedArrival: context.state.expectedArrival,
                                scheduledDeparture: context.state.scheduledDeparture
                            )
                        }

                        HStack {
                            Image(systemName: "arrow.clockwise")
                            Text("Updated")
                            Text(context.state.lastUpdated, style: .relative)
                            Spacer()
                            Text("30 sec refresh")
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)
                }
            } compactLeading: {
                ActivityRefreshRing(
                    lastUpdated: context.state.lastUpdated,
                    tint: tint,
                    isEnabled: context.state.showsRefreshProgress,
                    size: 19
                )
                .padding(.horizontal, 2)
            } compactTrailing: {
                MinuteCountdown(
                    expectedArrival: context.state.expectedArrival,
                    scheduledDeparture: context.state.scheduledDeparture,
                    compact: true
                )
                .foregroundStyle(tint)
                .frame(minWidth: 34)
            } minimal: {
                ActivityRefreshRing(
                    lastUpdated: context.state.lastUpdated,
                    tint: tint,
                    isEnabled: context.state.showsRefreshProgress,
                    size: 19
                )
                .padding(2)
            }
            .keylineTint(tint)
        }
    }

    private func lockScreenView(
        _ context: ActivityViewContext<ArrivalActivityAttributes>
    ) -> some View {
        let tint = ActivityStatusStyle.color(
            delayMinutes: context.state.delayMinutes
        )

        return VStack(spacing: 14) {
            HStack(spacing: 12) {
                ActivityRefreshRing(
                    lastUpdated: context.state.lastUpdated,
                    tint: tint,
                    isEnabled: context.state.showsRefreshProgress,
                    size: 38
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text("Train \(context.attributes.trainNumber)")
                        .font(.headline)
                    Label(context.attributes.stationName, systemImage: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                ActivityStatusBadge(delayMinutes: context.state.delayMinutes)
            }

            HStack(alignment: .lastTextBaseline) {
                MinuteCountdown(
                    expectedArrival: context.state.expectedArrival,
                    scheduledDeparture: context.state.scheduledDeparture
                )
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(context.state.expectedArrival, style: .time)
                        .font(.headline)
                    Text("expected arrival")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }
}
