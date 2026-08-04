import Foundation

struct MetraAPIConfiguration: Sendable {
    let scheduleURL = URL(string: "https://schedules.metrarail.com/gtfs/schedule.zip")!
    let publicationURL = URL(string: "https://schedules.metrarail.com/gtfs/published.txt")!
    let tripUpdatesURL = URL(string: "https://gtfspublic.metrarr.com/gtfs/public/tripupdates")!
    let positionsURL = URL(string: "https://gtfspublic.metrarr.com/gtfs/public/positions")!
    let alertsURL = URL(string: "https://gtfspublic.metrarr.com/gtfs/public/alerts")!

    let apiKey: String?

    init(bundle: Bundle = .main) {
        let value = bundle.object(forInfoDictionaryKey: "METRA_API_KEY") as? String
        apiKey = value?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    init(apiKey: String?) {
        self.apiKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

