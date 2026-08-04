import Foundation
import XCTest
@testable import MetraETA

final class MetraFeedClientTests: XCTestCase {
    func testRealtimeFeedRequiresAPIKey() async {
        let client = MetraFeedClient(
            configuration: MetraAPIConfiguration(apiKey: nil),
            httpClient: StubHTTPClient()
        )

        do {
            _ = try await client.fetchRealtimeFeed(.tripUpdates)
            XCTFail("Expected a missing-key error")
        } catch {
            XCTAssertEqual(error as? MetraFeedError, .missingAPIKey)
        }
    }

    func testRealtimeRequestUsesBearerToken() async throws {
        let stub = StubHTTPClient()
        let client = MetraFeedClient(
            configuration: MetraAPIConfiguration(apiKey: "secret"),
            httpClient: stub,
            minimumRequestInterval: 0
        )

        _ = try await client.fetchRealtimeFeed(.tripUpdates)
        let authorization = await stub.lastRequest?.value(forHTTPHeaderField: "Authorization")
        XCTAssertEqual(authorization, "Bearer secret")
    }
}

private actor StubHTTPClient: HTTPClient {
    private(set) var lastRequest: URLRequest?

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        lastRequest = request
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        return (Data([0x01]), response)
    }
}
