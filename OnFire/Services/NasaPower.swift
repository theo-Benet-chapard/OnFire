import SwiftUI
import Foundation

class NasaService{
    private var nominatime = NominatimService()
    
    func getRechauffementVille(ville: Ville, date: String) async throws -> (donnees: [(key: String, value: Double)], difference: Double) {
                
        let url = URL(string: "https://power.larc.nasa.gov/api/temporal/monthly/point?parameters=T2M&community=RE&longitude=\(ville.lon)&latitude=\(ville.lat)&start=1981&end=\(date)&format=JSON")!
        
        let (data, response) = try await URLSession.shared.data(from: url)

        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let result =  try JSONDecoder().decode(Temperature.self, from: data)
        
        let donneesTriees = result.properties.parameter.t2m
            .filter { $0.key.hasSuffix("13") && $0.value > -900 }
            .sorted { $0.key < $1.key }
        let dif = (donneesTriees.last?.value ?? 0.0) - (donneesTriees.first?.value ?? 0.0)
        
        return (donneesTriees,dif)
    }
    
	enum Installation{
		case surface(m2: Double, rendement: Double)   // ex: 3.0 m², 0.20
		case puissanceCrete(kWc: Double)              // ex: 3.0 kWc
	}

	func getEnsoleillement(ville: Ville,
						   installation: Installation,
						   facteurPerformance: Double = 0.75) async throws
						   -> (total: Double, mensuel: [String: Double]) {

		var components = URLComponents(string: "https://power.larc.nasa.gov/api/temporal/climatology/point")!
		components.queryItems = [
			URLQueryItem(name: "parameters", value: "ALLSKY_SFC_SW_DWN"),
			URLQueryItem(name: "community", value: "RE"),
			URLQueryItem(name: "longitude", value: ville.lon),
			URLQueryItem(name: "latitude", value: ville.lat),
			URLQueryItem(name: "format", value: "JSON")
		]
		guard let url = components.url else { throw URLError(.badURL) }

		let (data, response) = try await URLSession.shared.data(from: url)
		guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
			throw URLError(.badServerResponse)
		}

		let result = try JSONDecoder().decode(Ensoleillement.self, from: data)
		guard let moyennes = result.properties.parameter["ALLSKY_SFC_SW_DWN"] else {
			throw URLError(.cannotParseResponse)
		}

		// kWh/m²/day (moy) -> kWh par m² de surface de captage
		let facteurInstallation: Double
		switch installation{
			case .surface(let m2, let rendement): facteurInstallation = m2 * rendement
			case .puissanceCrete(let kWc):        facteurInstallation = kWc   // 1 kW/m² at STC
		}

		let mois = ["JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC"]
		let jours = [31,28,31,30,31,30,31,31,30,31,30,31]

		var mensuel: [String: Double] = [:]
		var total = 0.0

		for (i, nom) in mois.enumerated() {
			guard let h = moyennes[nom], h >= 0 else { continue }   // -999 = missing
			let kWh = h * Double(jours[i]) * facteurInstallation * facteurPerformance
			mensuel[String(format: "%02d", i + 1)] = kWh
			total += kWh
		}
		return (total, mensuel)
	}	
	
}
