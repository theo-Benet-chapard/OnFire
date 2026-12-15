import Foundation
import SwiftUI
import MapKit
import CoreLocation
import Combine
import Observation

struct GainPoint: Identifiable {
    let annee: Int
    let cumul: Double
    var id: Int { annee }
}

@MainActor
@Observable
final class RendementToitSolaireViewModel {
    
    // Valeur par défaut si la loc échoue
		private let lon_def: Double = 1.909251
		private let lat_def: Double = 47.902964
    
    // Variables indispensables pour la page
		var isLoading = false
    
    // Struct et variables pour affichage et recherche
        let storeVille: VilleGlobal
		var searchText: String = ""
		private let nominatim = NominatimService()
    
    // Variables pour la localisation et map
		let locationManager = Location()
		var cameraPosition: MapCameraPosition
		var currentCamera: MapCamera?

    // Variables pour les calculs
	
		//prix devis
			var prixDevis: Double = 0.0	

			var prixDevisInput: String = "" {
				didSet{
					prixDevis = Self.parseDecimal(prixDevisInput) ?? 0.0
				}
			}			
		
		//nb kWh simules dans la fonct 2
		
			private let store: LienEnergie
		
			var totalKWH: Double? { store.totalKWH }
		
			//pour display dans fonct 3
			var kWhSimul: Int = 0
		
		//kWh autoconsomme
			var kwhConsommes: Double = 0.0
		
		//kWh vendus
			var kwhInjectes: Double = 0.0
		
		//prix est revalorise de 2% par anniversaire de la signature du contrat
		//en % => 20% -> 0.2
			var evoAnnukwh: Double = 0.02 
			var prixBase: Double = 0.0 
		
			var gainAnnuel: Double {   // first year
				kwhConsommes * prixBase + kwhInjectes * prixVenteKWH
			}

			var gainsCumules: [GainPoint] {
				var cumul = 0.0
				return [GainPoint(annee: 0, cumul: 0)] + (1...25).map { annee in
					let prix = prixBase * pow(1 + evoAnnukwh, Double(annee - 1))
					cumul += economies_conso + revenusInjection
					return GainPoint(annee: annee, cumul: cumul)
				}
			}

			var temps_Retour: Double? {   // nil = not paid back within 25 years
				guard prixDevis > 0 else { return nil }
				var avant = 0.0
				for point in gainsCumules {
					if point.cumul >= prixDevis {
						return Double(point.annee - 1) + (prixDevis - avant) / (point.cumul - avant)
					}
					avant = point.cumul
				}
				return nil
			}
		
		//prix de vente du kWh ( injection )
			var prixVenteKWH: Double = 0.011
		
		//prix achat kWh heures creuses et pleines en euro
			var prixHC: Double = 0.159
			var prixHP: Double = 0.214
			
		//% du montant total de kWh consommes en HC ou HP
			var pourcHC: Double = 0.3
			var pourcHP: Double = 0.7
		
		//economies autoconsommation
			var economies_conso: Double = 0.0
		
		//revenus vente kWh
			var revenusInjection: Double = 0.0

		//temps de retour sur investissement
			var temps_retour: Double = 0.0

		

    // Initialisation corrigée
    init(stored: LienEnergie, storeD: VilleGlobal) {
        self.storeVille = storeD
        self.searchText = self.storeVille.ville.city
        self.cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(self.storeVille.ville.lat) ?? 47.902964,
                    longitude: Double(self.storeVille.ville.lon) ?? 1.909251
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        )
		self.store = stored
    }
    
	//formatage de l'input 
	private static func parseDecimal(_ raw: String) -> Double? {
		let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return 0.0 }

		//convertir point en virgule ou normaliser en utilisant le point
		let normalized = trimmed.replacingOccurrences(of: ",", with: ".")

		//si plusieurs points, ne pas les confondre les separateurs des miliers avec les decimales
		let parts = normalized.split(separator: ".", omittingEmptySubsequences: false)
		if parts.count > 2 {
			let joinedThousandsRemoved = normalized.replacingOccurrences(of: ".", with: "")
			return Double(joinedThousandsRemoved)
		}

		return Double(normalized)
	}
	/*
    func rechercherLoc(_ query: String){
        Task {
            isLoading = true
            defer { isLoading = false }
            do {
                
				if var resultat = try await nominatim.getVille(ville: query) {
                    if resultat.city.isEmpty { resultat.city = query }
                    ville = resultat
                    searchText = resultat.city
                    majCamera()
                }
				
            } catch {
                print("Error : \(error)")
            }
        }
    }
    */
	
    func calculerRendement(){
   		
		var conso_HC: Double = kwhConsommes * pourcHC
		var conso_HP: Double = kwhConsommes * pourcHP
		
		// = heures creuses + heures pleines
			economies_conso = ( conso_HC * prixHC ) + ( conso_HP * prixHP )	
		
		//revenus vente kWh
			revenusInjection = kwhInjectes * prixVenteKWH
			
		//temps retour = prix du devis / somme des economies et revenus generes
			temps_retour = prixDevis / ( economies_conso + revenusInjection )
				
    }
/*
    func majCamera(){
        cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(ville.lat) ?? lat_def,
                    longitude: Double(ville.lon) ?? lon_def
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        )
    }
	
	*/
	
}
