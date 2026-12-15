import Foundation
import SwiftUI
import MapKit
import CoreLocation
import Observation

struct Recherche {
    var villeName = ""
    var dateDebut = Date()
    var dateFin = Date()
    
    var isValid: Bool {
        let isVilleValid = !villeName.trimmingCharacters(in: .whitespaces).isEmpty
        let isDateValid = dateDebut <= dateFin
        return isVilleValid && isDateValid
    }
}

// s'execute sur le thread principal
@MainActor

//s'actualise que si le contenue de ce code change
@Observable
final class FeuxForetViewModel{
	
    var form = Recherche()
    var feux: [Feux] = []
	var nbFeuxPeriode: Int {
		feux.count
	}	
	
    let store: VilleGlobal
    var isLoading = false
    var villesDisponibles: [Ville] = []
    
    //etats pour les sheets et la camera
    var showKeyboardSheet = false
    var showMapSheet = false
    var showListSheet = false
    var cameraPosition: MapCameraPosition
    var currentCamera: MapCamera?
    var hasInitializedLocation = false

    private let nasaFirm = NasaFirmService()
    private let nominatim = NominatimService()
    let locationManager = Location()

    private let lat_def: Double = 47.902964
    private let lon_def: Double = 1.909251
    
    var userInput = ""


    init(storeD: VilleGlobal) {
        self.store = storeD
        self.form = Recherche(villeName: self.store.ville.city, dateDebut: Date(), dateFin: Date())
        self.cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(self.store.ville.lat) ?? 47.902964,
                    longitude: Double(self.store.ville.lon) ?? 1.909251
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        )
    }

    func villeDispo(){
        Task{
            defer{ isLoading = false }
            isLoading = true
            do{
                let resultats = try await nominatim.getVille(ville: userInput)
                if resultats.count > 1 {
                    villesDisponibles = resultats.compactMap { $0 }
                    showListSheet = true
                }else{
                    selectedVille(newVille: resultats.first.flatMap { $0 } ?? self.store.ville)
                }
            }catch{
                print("Error : \(error)")
            }
			
        }
		
    }
    
    func selectedVille(newVille : Ville){
        
        Task{
            
            isLoading = true
            
            defer{ isLoading = false }
            
            do{
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                formatter.locale = Locale(identifier: "en_US_POSIX")
                
                let strDebut = formatter.string(from: form.dateDebut)
                let strFin = formatter.string(from: form.dateFin)
                
                self.store.ville = newVille
                feux = try await nasaFirm.getFeux(ville: self.store.ville, debut: strDebut, fin: strFin)
                try? await Task.sleep(for: .milliseconds(750))
                guard !Task.isCancelled else { return }
                majCamera()
                showListSheet = false
            }catch{
                print("Error : \(error)")
            }
            
        }
        
    }

    func localisationUser(lat: Double, lon: Double) async{
		
        isLoading = true
		
        defer{ isLoading = false }
        do{
            if let fetchedVille = try await nominatim.getVilleParCoordonnees(lat: lat, lon: lon) {
                self.store.ville = fetchedVille
                form.villeName = fetchedVille.city
                form.dateDebut = Date()
                form.dateFin = Date()
                majCamera()
            }
        }catch{
            print("Erreur chargement coordonnées : \(error)")
        }
    }

    func majCamera(){
        cameraPosition = .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(self.store.ville.lat) ?? lat_def,
                    longitude: Double(self.store.ville.lon) ?? lon_def
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
			
        )
		
    }
}
