import SwiftUI

import Foundation


class NasaService {
    private var nominatime = NominatimService()
    
    func getRechauffementVille(ville: Ville) async throws -> (donnees: [(key: String, value: Double)], difference: Double) {
                
        let url = URL(string: "https://power.larc.nasa.gov/api/temporal/monthly/point?parameters=T2M&community=RE&longitude=\(ville.lon)&latitude=\(ville.lat)&start=1981&end=2026&format=JSON")!
        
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
    
    func getEnsoleillement(ville: Ville,surfacePanneaux: Double, rendement: Double, facteurPerformance: Double, date_debut: String, date_fin: String) async throws -> (total: Double, mensuel: [String: Double]) {
        
        let url = URL(string: "https://power.larc.nasa.gov/api/temporal/daily/point?latitude=\(ville.lat)&longitude=\(ville.lon)&start=\(date_debut)&end=\(date_fin)&parameters=ALLSKY_SFC_SW_DWN&community=RE&format=JSON")!
        
        let (data, response) = try await URLSession.shared.data(from: url)

        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        
        let result =  try JSONDecoder().decode(Ensoleillement.self, from: data)
        
        guard let jours = result.properties.parameter["ALLSKY_SFC_SW_DWN"] else {
                throw URLError(.cannotParseResponse)
            }
            
        var mensuel: [String: Double] = [:]
        var totalAnnuel: Double = 0.0
        
        for (date, valeur) in jours {
            guard valeur >= 0 else { continue }
            
            let startIndex = date.index(date.startIndex, offsetBy: 4)
            let endIndex = date.index(startIndex, offsetBy: 2)
            let mois = String(date[startIndex..<endIndex])
            
            let productionJour = valeur * surfacePanneaux * rendement * facteurPerformance
            
            mensuel[mois, default: 0.0] += productionJour
            totalAnnuel += productionJour
        }
        
        return (totalAnnuel, mensuel)
    }
}
