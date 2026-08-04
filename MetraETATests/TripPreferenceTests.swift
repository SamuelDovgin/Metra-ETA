import Foundation
import XCTest
@testable import MetraETA

final class TripPreferenceTests: XCTestCase {
    func testDefaultCommuteMatchesSuppliedSchedule() {
        let preference = TripPreference.defaultCommute

        XCTAssertEqual(preference.origin, .louJones)
        XCTAssertEqual(preference.destination, .tinleyPark80th)
        XCTAssertEqual(preference.preferredHour, 17)
        XCTAssertEqual(preference.preferredMinute, 50)
        XCTAssertEqual(preference.preferredTrainNumber, "305")
    }

    func testPreferredArrivalRollsToNextDayAfterTimePasses() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Chicago"))
        let date = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 8, day: 3, hour: 18))
        )

        let result = TripPreference.defaultCommute.nextPreferredArrival(
            after: date,
            calendar: calendar
        )
        let components = calendar.dateComponents([.day, .hour, .minute], from: result)

        XCTAssertEqual(components.day, 4)
        XCTAssertEqual(components.hour, 17)
        XCTAssertEqual(components.minute, 50)
    }
}

