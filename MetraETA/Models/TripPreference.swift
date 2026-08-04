import Foundation

struct TripPreference: Codable, Equatable, Sendable {
    let origin: Station
    let destination: Station
    /// Local wall-clock time represented as minutes after midnight.
    let preferredArrivalMinutes: Int
    let preferredTrainNumber: String?

    static let defaultCommute = TripPreference(
        origin: .louJones,
        destination: .tinleyPark80th,
        preferredArrivalMinutes: (17 * 60) + 50,
        preferredTrainNumber: "305"
    )

    var preferredHour: Int { preferredArrivalMinutes / 60 }
    var preferredMinute: Int { preferredArrivalMinutes % 60 }

    func nextPreferredArrival(after date: Date, calendar: Calendar = .current) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        let today = calendar.date(
            byAdding: .minute,
            value: preferredArrivalMinutes,
            to: startOfDay
        ) ?? date

        if today > date { return today }
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today
    }
}

