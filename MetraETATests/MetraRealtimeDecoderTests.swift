import Foundation
import XCTest
@testable import MetraETA

final class MetraRealtimeDecoderTests: XCTestCase {
    func testDecodesTripAndTinleyArrival() throws {
        let arrivalTime: UInt64 = 1_785_886_200
        let arrivalEvent = message([
            varintField(1, 120),
            varintField(2, arrivalTime)
        ])
        let stopUpdate = message([
            bytesField(2, arrivalEvent),
            stringField(4, "TINLEY80TH")
        ])
        let descriptor = message([
            stringField(1, "RI_RI305_V8_G"),
            stringField(5, "RI")
        ])
        let tripUpdate = message([
            bytesField(1, descriptor),
            bytesField(2, stopUpdate)
        ])
        let entity = message([
            stringField(1, "trip-305"),
            bytesField(3, tripUpdate)
        ])
        let feed = message([bytesField(2, entity)])

        let trips = try MetraRealtimeDecoder.decodeTripUpdates(feed)
        let trip = try XCTUnwrap(trips.first)
        let prediction = try XCTUnwrap(trip.predictions.first)

        XCTAssertEqual(trip.id, "trip-305")
        XCTAssertEqual(trip.routeID, "RI")
        XCTAssertEqual(trip.trainNumber, "305")
        XCTAssertEqual(prediction.stopID, "TINLEY80TH")
        XCTAssertEqual(prediction.delaySeconds, 120)
        XCTAssertEqual(prediction.arrival, Date(timeIntervalSince1970: TimeInterval(arrivalTime)))
    }

    private func message(_ fields: [Data]) -> Data {
        fields.reduce(into: Data()) { $0.append($1) }
    }

    private func stringField(_ number: UInt64, _ value: String) -> Data {
        bytesField(number, Data(value.utf8))
    }

    private func bytesField(_ number: UInt64, _ value: Data) -> Data {
        message([
            encodeVarint((number << 3) | 2),
            encodeVarint(UInt64(value.count)),
            value
        ])
    }

    private func varintField(_ number: UInt64, _ value: UInt64) -> Data {
        message([encodeVarint(number << 3), encodeVarint(value)])
    }

    private func encodeVarint(_ value: UInt64) -> Data {
        var remaining = value
        var bytes: [UInt8] = []
        repeat {
            var byte = UInt8(remaining & 0x7f)
            remaining >>= 7
            if remaining != 0 { byte |= 0x80 }
            bytes.append(byte)
        } while remaining != 0
        return Data(bytes)
    }
}
