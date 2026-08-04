import Foundation

struct MetraLine: Identifiable, Hashable, Sendable {
    let id: String
    let name: String

    static let all: [MetraLine] = [
        MetraLine(id: "BNSF", name: "BNSF Railway"),
        MetraLine(id: "HC", name: "Heritage Corridor"),
        MetraLine(id: "ME", name: "Metra Electric"),
        MetraLine(id: "MD-N", name: "Milwaukee District North"),
        MetraLine(id: "MD-W", name: "Milwaukee District West"),
        MetraLine(id: "NCS", name: "North Central Service"),
        MetraLine(id: "RI", name: "Rock Island"),
        MetraLine(id: "SWS", name: "SouthWest Service"),
        MetraLine(id: "UP-N", name: "Union Pacific North"),
        MetraLine(id: "UP-NW", name: "Union Pacific Northwest"),
        MetraLine(id: "UP-W", name: "Union Pacific West")
    ]
}

