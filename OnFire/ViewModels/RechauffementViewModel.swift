import Foundation
import SwiftUI
import MapKit
import CoreLocation
import Observation

@MainActor
@Observable
final class RechauffementViewModel {
    
    // Sheets et Caméra
    var showKeyboardSheet = false
    var showMapSheet = false
    var showListSheet = false
    var cameraPosition: MapCameraPosition
    var currentCamera: MapCamera?
    
    //var pour le graphique
    var progress = 0.0
    var temp: [(key: String, value: Double)]? = nil
    
    //struct et var pour affichage et recherche
    var ville: Ville
    var searchText: String = ""
    private let nasa = NasaService()
    private let nominatim = NominatimService()
    var dif: Double = 0.0
    let locationManager = Location()
    var hasInitializedLocation = false
    
    //var indisp pour la page
    var select: Visuel = .card
    var isLoading = false
    
    //var pour le resultat sous forme de card
    var selectedYear = 2025
    
    var villesDisponibles: [Ville] = []
    

	//diff entre annee selectionne et 1981
	var ecartAnnee: Double?{
		guard let temp,
			  let premier = temp.first,
			  let choisi = temp.first(where: { $0.key.hasPrefix(String(selectedYear)) })
		else { return nil }

		return choisi.value - premier.value
	}
	
	//pour repondre a lq question "de combien ?"
	var phraseRechauffement: String?{
		guard let temp, temp.count >= 20 else { return nil }

		let debut = temp.prefix(10)
		let fin = temp.suffix(10)

		let moyenneDebut = debut.map(\.value).reduce(0, +) / 10
		let moyenneFin = fin.map(\.value).reduce(0, +) / 10

		let ecart = (moyenneFin - moyenneDebut).formatted(
			.number.precision(.fractionLength(1))
				.sign(strategy: .always(includingZero: false)))

		return "À \(ville.city), la température moyenne a évolué de \(ecart) °C entre la période \(debut.first!.key.prefix(4))–\(debut.last!.key.prefix(4)) et la période \(fin.first!.key.prefix(4))–\(fin.last!.key.prefix(4)). *"
	}
	
    //valeur par def si la loc echoue
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964

    // Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans")) {
        self.ville = ville
        self.searchText = ville.city
        self.cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(ville.lat) ?? 47.902964,
                    longitude: Double(ville.lon) ?? 1.909251
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        )
    }

    func chargerVille() async {
        isLoading = true
        defer { isLoading = false }
        do {
            (temp, dif) = try await nasa.getRechauffementVille(ville: ville, date: String(selectedYear))
        } catch {
            print("Erreur chargement initial NASA : \(error)")
        }
    }
    
    func villeDispo(){
        Task{
            defer{ isLoading = false }
            isLoading = true
            do{
                let resultats = try await nominatim.getVille(ville: searchText)
                if resultats.count > 1 {
                    villesDisponibles = resultats.compactMap { $0 }
                    showListSheet = true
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
                ville = fetchedVille
                (temp, dif) = try await nasa.getRechauffementVille(ville: ville, date: String(selectedYear))
                majCamera()
            }
        }catch{
            print("Erreur chargement coordonnées : \(error)")
        }
    }
    
    func selectedVille(newVille : Ville){
        
        Task{
            
            isLoading = true
            
            defer{ isLoading = false }
            
            do{
                ville = newVille
                (temp, dif) = try await nasa.getRechauffementVille(ville: ville, date: String(selectedYear))
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled else { return }
                majCamera()
                showListSheet = false
            }catch{
                print("Error : \(error)")
            }
            
        }
        
    }

    func majCamera() {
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
}
