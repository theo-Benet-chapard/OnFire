import Foundation

struct Ensoleillement: Decodable {
    let properties: Properties
    struct Properties: Decodable {
        let parameter: [String: [String: Double]]
    }
}
