import Foundation

struct Ville: Decodable, Hashable, Identifiable {
    var id = UUID()
    var lat: String
    var lon: String
    var city: String

    private enum CodingKeys: String, CodingKey {
        case lat
        case lon
        case name
        case display_name
        case address
    }

    private struct Address: Decodable {
        let city: String?
        let village: String?
        let town: String?
        let municipality: String?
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
        
        let directName = try container.decodeIfPresent(String.self, forKey: .name)
        
        let address = try container.decodeIfPresent(Address.self, forKey: .address)
        let addressName = address?.city ?? address?.village ?? address?.town ?? address?.municipality
        let displayName = try container.decodeIfPresent(String.self, forKey: .display_name)
        
        city = directName ?? addressName ?? displayName ?? "Lieu inconnu"
    }
}
