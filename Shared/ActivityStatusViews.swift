import SwiftUI

enum ActivityStatusStyle {
    static func color(delayMinutes: Int?) -> Color {
        guard let delayMinutes else { return .blue }
        return delayMinutes > 0 ? .red : .green
    }

    static func label(delayMinutes: Int?) -> String {
        guard let delayMinutes else { return "Scheduled" }
        return delayMinutes > 0 ? "\(delayMinutes) min late" : "On time"
    }
}

struct ActivityRefreshRing: View {
    let lastUpdated: Date
    let tint: Color
    let isEnabled: Bool
    var size: CGFloat = 30

    var body: some View {
        if isEnabled {
            ZStack {
                ProgressView(
                    timerInterval: lastUpdated...lastUpdated.addingTimeInterval(30),
                    countsDown: false
                )
                .progressViewStyle(.circular)
                .tint(tint)
                .scaleEffect(max(0.72, size / 24))
                Image(systemName: "tram.fill")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: size, height: size)
        } else {
            Image(systemName: "tram.fill")
                .font(.system(size: size * 0.52, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: size, height: size)
        }
    }

}

struct ActivityStatusBadge: View {
    let delayMinutes: Int?

    var body: some View {
        Text(ActivityStatusStyle.label(delayMinutes: delayMinutes))
            .font(.caption2.weight(.bold))
            .foregroundStyle(ActivityStatusStyle.color(delayMinutes: delayMinutes))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                ActivityStatusStyle.color(delayMinutes: delayMinutes).opacity(0.15),
                in: Capsule()
            )
    }
}

struct MinuteCountdown: View {
    let expectedArrival: Date
    let scheduledDeparture: Date?
    var compact = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            Text(label(at: timeline.date))
                .font(compact ? .caption.weight(.bold) : .title2.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func label(at date: Date) -> String {
        if let scheduledDeparture, scheduledDeparture > date {
            return compact ? "Wait" : "Train not started"
        }
        guard expectedArrival > date else { return "Arrived" }
        let minutes = max(1, Int(ceil(expectedArrival.timeIntervalSince(date) / 60)))
        return compact ? "\(minutes)m" : "\(minutes) min until arrival"
    }
}
