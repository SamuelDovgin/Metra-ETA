import Foundation

actor MetraFeedClient {
    enum RealtimeFeed {
        case tripUpdates
        case positions
        case alerts
    }

    private let configuration: MetraAPIConfiguration
    private let httpClient: any HTTPClient
    private let minimumRequestInterval: TimeInterval
    private var cachedResponses: [URL: (date: Date, data: Data)] = [:]

    init(
        configuration: MetraAPIConfiguration,
        httpClient: any HTTPClient = URLSessionHTTPClient(),
        minimumRequestInterval: TimeInterval = 30
    ) {
        self.configuration = configuration
        self.httpClient = httpClient
        self.minimumRequestInterval = minimumRequestInterval
    }

    var hasRealtimeAccess: Bool { configuration.apiKey != nil }

    func fetchScheduleArchive() async throws -> Data {
        try await fetch(configuration.scheduleURL, bearerToken: nil)
    }

    func fetchPublicationDate() async throws -> String {
        let data = try await fetch(configuration.publicationURL, bearerToken: nil)
        guard let value = String(data: data, encoding: .utf8) else {
            throw MetraFeedError.invalidResponse
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func fetchRealtimeFeed(
        _ feed: RealtimeFeed,
        forceRefresh: Bool = false
    ) async throws -> Data {
        guard let apiKey = configuration.apiKey else {
            throw MetraFeedError.missingAPIKey
        }

        let url: URL = switch feed {
        case .tripUpdates: configuration.tripUpdatesURL
        case .positions: configuration.positionsURL
        case .alerts: configuration.alertsURL
        }

        return try await fetch(
            url,
            bearerToken: apiKey,
            forceRefresh: forceRefresh
        )
    }

    private func fetch(
        _ url: URL,
        bearerToken: String?,
        forceRefresh: Bool = false
    ) async throws -> Data {
        if !forceRefresh,
           let cached = cachedResponses[url],
           Date().timeIntervalSince(cached.date) < minimumRequestInterval {
            return cached.data
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        if let bearerToken {
            request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await httpClient.data(for: request)
        guard 200..<300 ~= response.statusCode else {
            throw MetraFeedError.httpStatus(response.statusCode)
        }

        cachedResponses[url] = (Date(), data)
        return data
    }
}
