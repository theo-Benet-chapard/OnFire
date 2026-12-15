import Foundation
import CoreLocation

struct Feux: Identifiable {
    let id = UUID()
    let latitude: Double
    let longitude: Double
    let brightTi4: Double
    let scan: Double
    let track: Double
    let acqDate: String
    let acqTime: String
    let satellite: String
    let instrument: String
    let confidence: String
    let version: String
    let brightTi5: Double
    let frp: Double
    let daynight: String
    let type: Int?
}
