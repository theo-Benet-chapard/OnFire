import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts

//============================================ GRAPHIQUE ============================================
//affichage du graphique des resultats


//===================================================================================================

//page principale
struct RendementToitSolaire: View {
    
	//valeur par def si la loc echoue
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
	//var indispensables pour la page
    @State private var isLoading = false
    
	//struct et var pour affichage et recherche
    @State private var ville: Ville
    @State private var searchText: String = ""
    //private let nasa = NasaService()
    private let nominatim = NominatimService()
    
	//var pour la localisation et map
    @StateObject private var locationManager = Location()
    @State private var cameraPosition: MapCameraPosition
    @State private var currentCamera: MapCamera?

    
	//var pour les calculs
	@State private var prixDevis: Double = 0.0
	@State private var kwhConsommes: Double =  0.0 
	@State private var kwhInjectes: Double = 0.0 
	@State private var evoAnnukwh: Double = 0.0 	

	
	// Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans")) {
        _ville = State(initialValue: ville)
        _searchText = State(initialValue: ville.city)
        _cameraPosition = State(initialValue: .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(
                    latitude: Double(ville.lat) ?? 47.902964,
                    longitude: Double(ville.lon) ?? 1.909251
                ),
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            )
        ))
    }
	
	var body: some View{
		
		ScrollView{
			
			VStack(spacing: 8){
				
				//titre de la fonctionnalite
				Text("Quel serait le retour sur investissement de votre installation ?")
					.font(.title)
					.bold()
					.multilineTextAlignment(.center)
					.lineLimit(nil)
					.fixedSize(horizontal: false, vertical: true)
					.frame(maxWidth: .infinity)
				
				//Divider() a 90% de la largeur de l'ecran
				GeometryReader{ proxy in
					Divider()
						.frame(width: proxy.size.width * 0.90)
						.frame(maxWidth: .infinity)
				}
				.frame(height: 1)
				
				//Fieldset "Vos Informations"
				//user clique sur 1 des 2 boutons pour la localisation
					
				HtmlFieldset{
					
					Text("Vos Informations")
					
				}content:{
					
					Text("Prix de votre devis:")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.padding(.top, 10)
						
                    TextField("Le prix en euros", value: $prixDevis, format: .number)
						.textFieldStyle(.roundedBorder)
						.keyboardType(.decimalPad)
						.padding(.top, -10)							
							
					Text("kWh autoconsommés:")
						.font(.footnote)
						.foregroundStyle(.secondary)
						
					TextField("ex: 50", value: $kwhConsommes, format: .number)
						.textFieldStyle(.roundedBorder)
						.keyboardType(.decimalPad)
						.padding(.top, -10)	
							
					Text("Kwh injectés:")
						.font(.footnote)
						.foregroundStyle(.secondary)
						
					TextField("ex: 150", value: $kwhInjectes, format: .number)
						.textFieldStyle(.roundedBorder)
						.keyboardType(.decimalPad)
						.padding(.top, -10)			
									
					Button{
								
						//calculerRendement()
						
					}label:{
						
						Text("Calculer")
							.frame(maxWidth: .infinity)
							
					}
					.buttonStyle(.borderedProminent)
					.padding(.bottom, 5)					
					
				}
				.padding(.horizontal)
				.padding(.top)
				
				/*
				//Fieldset "Resultats"
				HtmlFieldset{
					
					Text("Projections")
					
				}content:{

					

						
						//ProductionGraphView(data: mensuel)
						
						
						Text("* Estimations pour un rendement de 20%")
							.font(.footnote)
							.foregroundStyle(.secondary)
							
						Text("* Estimations pour des panneaux solaires posés a plat")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.padding(.top, -15)
							
						Text("* Les données sont tirées de l'API 'NASA FIRM'")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.padding(.top, -15)
							.padding(.bottom, 3)
						
					
					
					
				}
				.padding(.horizontal)
				.padding(.bottom)	
				*/
			}
			.frame(maxWidth: .infinity)			
		}
		.scrollBounceBehavior(.basedOnSize)
		.overlay{
			if isLoading{
				Color.black.opacity(0.3).ignoresSafeArea()
				ProgressView("Chargement...")
					.padding()
					.background(.ultraThinMaterial)
					.cornerRadius(12)
			}
		}
		
	}
	
		    
	private func rechercherLoc(_ query: String) {
		Task{
			isLoading = true
			defer{ isLoading = false }
			do{
				if var resultat = try await nominatim.getVille(ville: query){
					if resultat.city.isEmpty { resultat.city = query }
					ville = resultat
					searchText = resultat.city
					MajCamera()
				}
			} catch {
				print("Error : \(error)")
			}
		}
	}
	
	

	
    private func MajCamera(){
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

