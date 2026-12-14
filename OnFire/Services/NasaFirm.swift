import Foundation


/*
class NasaFirmService{
    func getFeux(ville: Ville, debut: String, Fin: String) async throws -> [Feux]{
        let marge = 0.5
        
        guard let lat = Double(ville.lat),
              let lon = Double(ville.lon) else {
            throw URLError(.badURL)
        }
        
        let ouest = lon - marge
        let sud   = lat - marge
        let est   = lon + marge
        let nord  = lat + marge
        
        let boundingBox = "\(ouest),\(sud),\(est),\(nord)"
        
        guard let apiKey = Bundle.main.infoDictionary?["NASA_MAP_KEY"] as? String, !apiKey.isEmpty else {
            fatalError("La clé API NASA n'est pas définie dans le fichier de configuration ou le Info.plist")
        }
        
                
        let url = URL(string: "https://firms.modaps.eosdis.nasa.gov/api/area/csv/\(apiKey)/VIIRS_SNPP_SP/\(boundingBox)/5/\(debut)")!
                
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        
        guard let csvString = String(data: data, encoding: .utf8) else {
            throw URLError(.cannotParseResponse)
        }
        
        var lignes = csvString.components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        
        guard lignes.count > 1 else {
            print("Aucun feu détecté.")
            return []
        }
        
        lignes.removeFirst() // Retirer l'en-tête CSV
        
        // Pour mapper les lignes vers ta structure Feux existante :
        let listeFeux: [Feux] = lignes.compactMap { ligne in
            let colonnes = ligne.components(separatedBy: ",")
            
            guard colonnes.count >= 14,
                  let lat = Double(colonnes[0]),
                  let lon = Double(colonnes[1]),
                  let ti4 = Double(colonnes[2]),
                  let scanVal = Double(colonnes[3]),
                  let trackVal = Double(colonnes[4]),
                  let ti5 = Double(colonnes[11]),
                  let frpVal = Double(colonnes[12]) else {
                return nil
            }
            
            let typeVal = colonnes.count >= 15 ? Int(colonnes[14].trimmingCharacters(in: .whitespacesAndNewlines)) : nil
            
            return Feux(
                latitude: lat,
                longitude: lon,
                brightTi4: ti4,
                scan: scanVal,
                track: trackVal,
                acqDate: colonnes[5],
                acqTime: colonnes[6],
                satellite: colonnes[7],
                instrument: colonnes[8],
                confidence: colonnes[9],
                version: colonnes[10],
                brightTi5: ti5,
                frp: frpVal,
                daynight: colonnes[13].trimmingCharacters(in: .whitespacesAndNewlines),
                type: typeVal
            )
        }
        
        return listeFeux
    }
}
*/



class NasaFirmService {
    func getFeux(ville: Ville, debut: String, fin: String) async throws -> [Feux] {
        
        var tousLesFeux: [Feux] = []
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        
        guard let startDate = formatter.date(from: debut),
              let endDate = formatter.date(from: fin) else {
            return []
        }
        
        let components = Calendar.current.dateComponents([.day], from: startDate, to: endDate)
        let nbJours = (components.day ?? 0) + 1
        
        let nombreDeBlocs = nbJours / 5
        let joursRestants = nbJours % 5
                
        let marge = 0.5
        
        guard let lat = Double(ville.lat),
              let lon = Double(ville.lon) else {
            throw URLError(.badURL)
        }
        
        let ouest = lon - marge
        let sud   = lat - marge
        let est   = lon + marge
        let nord  = lat + marge
        
        let boundingBox = "\(ouest),\(sud),\(est),\(nord)"
        
        guard let apiKey = Bundle.main.infoDictionary?["NASA_MAP_KEY"] as? String, !apiKey.isEmpty else {
            fatalError("La clé API NASA n'est pas définie dans le fichier de configuration ou le Info.plist")
        }
        
        var dateCourante = startDate
        let calendar = Calendar.current
        
        if nombreDeBlocs > 0 {
            for _ in 1...nombreDeBlocs {
                let dateStr = formatter.string(from: dateCourante)
                let urlString = "https://firms.modaps.eosdis.nasa.gov/api/area/csv/\(apiKey)/VIIRS_SNPP_SP/\(boundingBox)/5/\(dateStr)"
                
                guard let url = URL(string: urlString) else { continue }
                
                // Avancer la date courante de 5 jours pour le prochain bloc
                if let nextDate = calendar.date(byAdding: .day, value: 5, to: dateCourante) {
                    dateCourante = nextDate
                }
                
                let (data, response) = try await URLSession.shared.data(from: url)
                
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode) else {
                    continue
                }
                
                guard let csvString = String(data: data, encoding: .utf8) else {
                    continue
                }
                
                var lignes = csvString.components(separatedBy: .newlines)
                    .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                
                guard lignes.count > 1 else { continue }
                lignes.removeFirst() // Retirer l'en-tête CSV
                
                let listeFeux: [Feux] = lignes.compactMap { ligne in
                    let colonnes = ligne.components(separatedBy: ",")
                    
                    guard colonnes.count >= 14,
                          let lat = Double(colonnes[0]),
                          let lon = Double(colonnes[1]),
                          let ti4 = Double(colonnes[2]),
                          let scanVal = Double(colonnes[3]),
                          let trackVal = Double(colonnes[4]),
                          let ti5 = Double(colonnes[11]),
                          let frpVal = Double(colonnes[12]) else {
                        return nil
                    }
                    
                    let typeVal = colonnes.count >= 15 ? Int(colonnes[14].trimmingCharacters(in: .whitespacesAndNewlines)) : nil
                    
                    return Feux(
                        latitude: lat,
                        longitude: lon,
                        brightTi4: ti4,
                        scan: scanVal,
                        track: trackVal,
                        acqDate: colonnes[5],
                        acqTime: colonnes[6],
                        satellite: colonnes[7],
                        instrument: colonnes[8],
                        confidence: colonnes[9],
                        version: colonnes[10],
                        brightTi5: ti5,
                        frp: frpVal,
                        daynight: colonnes[13].trimmingCharacters(in: .whitespacesAndNewlines),
                        type: typeVal
                    )
                }
                
                tousLesFeux.append(contentsOf: listeFeux)
            }
        }
        
        if joursRestants > 0 {
            let dateStr = formatter.string(from: dateCourante)
            let urlString = "https://firms.modaps.eosdis.nasa.gov/api/area/csv/\(apiKey)/VIIRS_SNPP_SP/\(boundingBox)/\(joursRestants)/\(dateStr)"
            
            if let url = URL(string: urlString),
               let (data, response) = try? await URLSession.shared.data(from: url),
               let http = response as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let csvString = String(data: data, encoding: .utf8) {
                
                var lignes = csvString.components(separatedBy: .newlines)
                    .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                
                if lignes.count > 1 {
                    lignes.removeFirst()
                    
                    let listeRestante: [Feux] = lignes.compactMap { ligne in
                        let colonnes = ligne.components(separatedBy: ",")
                        
                        guard colonnes.count >= 14,
                              let lat = Double(colonnes[0]),
                              let lon = Double(colonnes[1]),
                              let ti4 = Double(colonnes[2]),
                              let scanVal = Double(colonnes[3]),
                              let trackVal = Double(colonnes[4]),
                              let ti5 = Double(colonnes[11]),
                              let frpVal = Double(colonnes[12]) else {
                            return nil
                        }
                        
                        let typeVal = colonnes.count >= 15 ? Int(colonnes[14].trimmingCharacters(in: .whitespacesAndNewlines)) : nil
                        
                        return Feux(
                            latitude: lat,
                            longitude: lon,
                            brightTi4: ti4,
                            scan: scanVal,
                            track: trackVal,
                            acqDate: colonnes[5],
                            acqTime: colonnes[6],
                            satellite: colonnes[7],
                            instrument: colonnes[8],
                            confidence: colonnes[9],
                            version: colonnes[10],
                            brightTi5: ti5,
                            frp: frpVal,
                            daynight: colonnes[13].trimmingCharacters(in: .whitespacesAndNewlines),
                            type: typeVal
                        )
                    }
                    
                    tousLesFeux.append(contentsOf: listeRestante)
                }
            }
        }
        
        return tousLesFeux
    }
}