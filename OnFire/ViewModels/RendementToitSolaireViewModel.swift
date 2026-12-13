import Foundation
import SwiftUI
import MapKit
import CoreLocation
import Combine
import Observation

@MainActor
@Observable
final class RendementToitSolaireViewModel {
    
    // Valeur par défaut si la loc échoue
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
    // Variables indispensables pour la page
    var isLoading = false
    
    // Struct et variables pour affichage et recherche
    var ville: Ville
    var searchText: String = ""
    private let nominatim = NominatimService()
    
    // Variables pour la localisation et map
    let locationManager = Location()
    var cameraPosition: MapCameraPosition
    var currentCamera: MapCamera?

    // Variables pour les calculs
    var prixDevis: Double = 0.0
    var kwhConsommes: Double = 0.0
    var kwhInjectes: Double = 0.0
    var evoAnnukwh: Double = 0.0

    // Initialisation corrigée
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
    
    func rechercherLoc(_ query: String) {
        Task {
            isLoading = true
            defer { isLoading = false }
            do {
                //if var resultat = try await nominatim.getVille(ville: query) {
                    //if resultat.city.isEmpty { resultat.city = query }
                    //ville = resultat
                    //searchText = resultat.city
                    //majCamera()
                //}
            } catch {
                print("Error : \(error)")
            }
        }
    }
    
    func calculerRendement() {
        // Logique de calcul à implémenter ici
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
