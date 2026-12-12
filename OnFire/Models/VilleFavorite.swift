import Foundation
import SwiftData

@Model
class VilleFavorite {
    @Attribute(.unique) var city: String
    var lat: String
    var lon: String

    init(city: String, lat: String, lon: String) {
        self.city = city
        self.lat = lat
        self.lon = lon
    }
}
