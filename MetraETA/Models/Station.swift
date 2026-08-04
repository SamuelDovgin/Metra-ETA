import CoreLocation
import Foundation

struct Station: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let name: String
    let latitude: Double?
    let longitude: Double?

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(id: String, name: String, latitude: Double? = nil, longitude: Double? = nil) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    static let louJones = Station(
        id: "35TH",
        name: "35th St. – Lou Jones/Bronzeville"
    )

    static let tinleyPark80th = Station(
        id: "TINLEY80TH",
        name: "80th Avenue/Tinley Park",
        latitude: 41.5649,
        longitude: -87.8177
    )

    /// Rock Island stops shown in route order in the supplied Metra schedule.
    static let rockIslandStops: [Station] = [
        Station(id: "LSS", name: "LaSalle Street"),
        louJones,
        Station(id: "GRESHAM", name: "Gresham"),
        Station(id: "LONGWOOD", name: "95th St. – Longwood"),
        Station(id: "WASHHGTS", name: "103rd St. – Washington Heights"),
        Station(id: "BRAINERD", name: "Brainerd"),
        Station(id: "91ST-BEV", name: "91st St. – Beverly Hills"),
        Station(id: "95TH-BEV", name: "95th St. – Beverly Hills"),
        Station(id: "99TH-BEV", name: "99th St. – Beverly Hills"),
        Station(id: "103RD-BEV", name: "103rd St. – Beverly Hills"),
        Station(id: "107TH-BEV", name: "107th St. – Beverly Hills"),
        Station(id: "111TH-BEV", name: "111th St. – Morgan Park"),
        Station(id: "115TH-BEV", name: "115th St. – Morgan Park"),
        Station(id: "119TH-BEV", name: "119th St."),
        Station(id: "123RD-BEV", name: "123rd St."),
        Station(id: "PRAIRIEST", name: "Prairie Street"),
        Station(id: "VERMONT", name: "Blue Island – Vermont Street"),
        Station(id: "ROBBINS", name: "Robbins"),
        Station(id: "MIDLOTHIAN", name: "Midlothian"),
        Station(id: "OAKFOREST", name: "Oak Forest"),
        Station(id: "TINLEYPARK", name: "Tinley Park"),
        tinleyPark80th,
        Station(id: "HICKORYCRK", name: "Hickory Creek"),
        Station(id: "MOKENA", name: "Mokena"),
        Station(id: "NEWLENOX", name: "New Lenox"),
        Station(id: "JOLIET", name: "Joliet")
    ]
}
