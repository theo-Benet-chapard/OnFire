import Foundation
import SwiftUI
import MapKit
import CoreLocation
import Combine
import Observation

//pour choisir entre les m2 ou kWc
enum InstallType: String, CaseIterable, Identifiable{
    
    case metre = "m2", kiloWC = "kWc"
    
    var id: Self { self }
    
    var texte: String{
        switch self{
            case .metre: return "m²"
            case .kiloWC: return "kWc"
        }
    }
    
}

struct MoisPoint: Identifiable {
    let numero: Int        // 1...12
    let nom: String        // "janv."
    let kWh: Double
    var id: Int { numero }
}

@MainActor
@Observable
final class ProductionEnergieViewModel {
    
    //valeur par def si la loc echoue
		private let lon_def: Double = 1.909251
		private let lat_def: Double = 47.902964
    
    //var indispensables pour la page
		var isLoading = false
    
    //struct et var pour affichage et recherche
        let storeVille: VilleGlobal
        var villesDisponibles: [Ville] = []
		var searchText: String = ""
		private let nasa = NasaService()
		private let nominatim = NominatimService()
    
    //var pour la localisation et map
		let locationManager = Location()
		var cameraPosition: MapCameraPosition
		var currentCamera: MapCamera?

    //var pour les calculs
		var selectedInstallType: InstallType = .metre
		var tailleInstallation: Double = 0.0
		var tailleInputInstallation: String = ""
    
    //resultats
		private let store: LienEnergie
		var totalKWh: Double? = nil
		
		var mensuel: [MoisPoint] = []
		var moyKWH: Double = 0.0
		var erreur: String? = nil

    //hypothese: rendement d'un module ( que pour les m2 )
    //hypothese: les panneaux sont a plat ( pas d'inclinaison )
    private let rendementModule = 0.20
    
    //var pour les sheet
    var showKeyboardSheet = false
    var showMapSheet = false
    var showListSheet = false
    
    
    // Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(stored: LienEnergie, storeVille: VilleGlobal) {
        self.storeVille = storeVille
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

    func selectedVille(newVille : Ville){
        
        Task{
            
            isLoading = true
            
            defer{ isLoading = false }
            
            do{
                self.storeVille.ville = newVille
                calculerRendement()
                showListSheet = false
            }catch{
                print("Error : \(error)")
            }
            
        }
        
    }
    func villeDispo(input: String){
        Task{
            defer{ isLoading = false }
            isLoading = true
            do{
                let resultats = try await nominatim.getVille(ville: input)
                if resultats.count > 1 {
                    villesDisponibles = resultats.compactMap { $0 }
                    showListSheet = true
                }else{
                    selectedVille(newVille: resultats.first.flatMap { $0 } ?? self.storeVille.ville)
                }
            }catch{
                print("Error : \(error)")
            }
            
        }
        
    }
    
    func localisation(lat: Double, lon: Double) async{
        
        isLoading = true
        
        defer{ isLoading = false }
        do{
            if let fetchedVille = try await nominatim.getVilleParCoordonnees(lat: lat, lon: lon) {
                self.storeVille.ville = fetchedVille
                calculerRendement()
            }
        }catch{
            print("Erreur chargement coordonnées : \(error)")
        }
    }
    
    
    //calcule la prod pour l'emplacement choisi et la taille de l'installation
    func calculerRendement() {
        Task {
            isLoading = true
            defer { isLoading = false }
            erreur = nil
            do {
                let installation: NasaService.Installation = selectedInstallType == .metre
                    ? .surface(m2: tailleInstallation, rendement: rendementModule)
                    : .puissanceCrete(kWc: tailleInstallation)

                let resultat = try await nasa.getEnsoleillement(ville: self.storeVille.ville, installation: installation)

                totalKWh = resultat.total
                store.totalKWH = totalKWh
                        
                mensuel = resultat.mensuel
                    .sorted{ $0.key < $1.key }
                    .compactMap{ cle, kWh in
                        guard let n = Int(cle), (1...12).contains(n) else { return nil }
                        return MoisPoint(numero: n, nom: nomCourtDuMois(n), kWh: kWh)
                }
                
                moyKWH = mensuel.isEmpty ? 0 : mensuel.map(\.kWh).reduce(0, +) / Double(mensuel.count)
                
            } catch {
                totalKWh = nil
                erreur = "Impossible de calculer la production pour ce lieu."
                print("Erreur calcul : \(error)")
            }
        }
    }

    private func nomCourtDuMois(_ numero: Int) -> String {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.locale = Locale(identifier: "fr_FR")
        return calendrier.shortStandaloneMonthSymbols[numero - 1]   // "janv.", "févr."...
    }
    
    func majCamera(){
        cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(self.storeVille.ville.lat) ?? lat_def,
                    longitude: Double(self.storeVille.ville.lon) ?? lon_def
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        )
    }
}
