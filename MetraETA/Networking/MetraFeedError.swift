import Foundation

enum MetraFeedError: LocalizedError, Equatable {
    case missingAPIKey
    case invalidResponse
    case httpStatus(Int)
    case decoderNotConfigured

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "A Metra API key is required for real-time updates."
        case .invalidResponse:
            "The feed returned an invalid response."
        case .httpStatus(let status):
            "The feed returned HTTP \(status)."
        case .decoderNotConfigured:
            "GTFS Realtime protobuf decoding has not been connected yet."
        }
    }
}

