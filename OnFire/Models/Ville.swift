import Foundation

struct Ville: Decodable {
    var lat: String
    var lon: String
    var city: String

    private enum CodingKeys: String, CodingKey {
        case lat, lon, address
    }

    private struct Address: Decodable {
        let city: String?
        let village: String?
    }

    init(lat: String, lon: String, city: String) {
        self.lat = lat
        self.lon = lon
        self.city = city
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        lat = try container.decode(String.self, forKey: .lat)
        lon = try container.decode(String.self, forKey: .lon)
        
        let address = try container.decodeIfPresent(Address.self, forKey: .address)
        city = address?.city ?? address?.village ?? ""
    }
}
