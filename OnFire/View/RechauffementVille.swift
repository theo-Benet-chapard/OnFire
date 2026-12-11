import SwiftUI
import MapKit
import CoreLocation
import Combine

// Choisir entre la Map ou le Graphic
/*
enum Visuel: String, CaseIterable, Identifiable {
    case map = "Maps", graph = "Graphics"
    var id: Self { self }
}
*/
enum Visuel: String, CaseIterable, Identifiable {
    case map = "carte", chart = "graphique"
    
	var id: Self { self }
	
	var icone: String{
		switch self{
			case .map: return "map.fill"
			case .chart: return "chart.bar.xaxis"
		}
	}
}

// Partie pour la localisation
class Location: NSObject, ObservableObject, CLLocationManagerDelegate {
    let manager = CLLocationManager()
    @Published var userLocation: CLLocationCoordinate2D?

    override init() {
        super.init()
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        userLocation = location.coordinate
        manager.stopUpdatingLocation()
    }
}

extension CLLocationCoordinate2D: Equatable {
    public static func == (lhs: CLLocationCoordinate2D, rhs: CLLocationCoordinate2D) -> Bool {
        return lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
    }
}

// La view du Graphic
struct BarsCanvas: View {
    let values: [Double]

    var body: some View {
        Canvas { context, size in
            guard !values.isEmpty else { return }
            
            let minVal = values.min() ?? 0
            let maxVal = values.max() ?? 1
            let range = max(maxVal - minVal, 0.001)
            
            let gap: CGFloat = 2
            let totalGaps = gap * CGFloat(max(0, values.count - 1))
            let width = max(1, (size.width - totalGaps) / CGFloat(values.count))
            
            for (i, v) in values.enumerated() {
                let normalized = (v - minVal) / range
                let h = max(4, size.height * CGFloat(normalized))
                
                let rect = CGRect(
                    x: CGFloat(i) * (width + gap),
                    y: size.height - h,
                    width: width,
                    height: h
                )
                
                let color: Color = normalized > 0.5 ? .orange : .blue
                
                context.fill(
                    Path(roundedRect: rect, cornerRadius: min(width / 3, 2)),
                    with: .color(color)
                )
            }
        }
        .frame(height: 180)
    }
}

struct GraphView: View {
    let temp: [(key: String, value: Double)]?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Évolution des températures (1981 - 2026)")
                    .font(.headline)
                    .foregroundColor(.secondary)
                
                if let tempValues = temp, !tempValues.isEmpty {
                    
                    // Nettoyage des données
                    let validData = tempValues.compactMap { item -> (year: Int, value: Double)? in
                        guard let year = Int(item.key) else { return nil }
                        return (year: year, value: item.value)
                    }.sorted(by: { $0.year < $1.year })
                    
                    // Graphique horizontal défilant pour voir toutes les données sans crash
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(alignment: .bottom, spacing: 6) {
                            ForEach(validData, id: \.year) { item in
                                VStack(spacing: 4) {
                                    // La barre de température
                                    Rectangle()
                                        .fill(item.value > 0 ? Color.orange : Color.blue)
                                        .frame(width: 12, height: max(10, CGFloat(abs(item.value) * 20))) // Ajustez le multiplicateur selon vos valeurs
                                        .cornerRadius(3)
                                    
                                    // Afficher l'année uniquement si c'est un multiple de 10 (ex: 1980, 1990...) ou la première
                                    if item.year % 10 == 0 || item.year == validData.first?.year {
                                        Text(String(item.year))
                                            .font(.system(size: 10))
                                            .foregroundColor(.secondary)
                                            .rotationEffect(.degrees(-45)) // Incline l'année pour qu'elle prenne moins de place
                                            .frame(width: 30)
                                    } else {
                                        Text("")
                                            .font(.system(size: 10))
                                            .frame(width: 30)
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.bottom, 20) // Espace pour l'inclinaison des textes
                    }
                    .frame(height: 220)
                    
                } else {
                    Text("Aucune donnée chargée. Effectuez une recherche.")
                        .foregroundColor(.secondary)
                        .frame(height: 180)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
            .padding(.horizontal)
        }
    }
}

// Page principale
struct RechauffementVille: View {
    
    private let nasafirm : NasaFirmService = NasaFirmService()
    
    //valeur par def si la loc echoue
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
    //var indisp pour la page
    @State private var select: Visuel = .map
    @State private var isLoading = false
    
    //struct et var pour affichage et recherche
    @State private var ville: Ville
    @State private var searchText: String = ""
    private let nasa = NasaService()
    private let nominatim = NominatimService()
    @State private var dif: Double = 0.0
    
    //var pour la localisation et map
    @StateObject private var locationManager = Location()
    @State private var cameraPosition: MapCameraPosition
    @State private var currentCamera: MapCamera?
    
    //var pour le graphique 
    @State private var progress = 0.0
    @State private var temp: [(key: String, value: Double)]? = nil
    
	//var pour les sheet
	@State private var showKeyboardSheet = false
	@State private var showMapSheet = false
	
    // Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", name: "Orléans")) {
        _ville = State(initialValue: ville)
        _searchText = State(initialValue: ville.name)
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
        VStack{
			
			//titre de la fonctionnalite
            Text("De combien votre ville s'est-elle réchauffée ?")
                .font(.title)
                .bold()
                .multilineTextAlignment(.center)
            
			//Divider() a 90% de la largeur de l'ecran
			GeometryReader { proxy in
				Divider()
					.frame(width: proxy.size.width * 0.90)
					.frame(maxWidth: .infinity)
			}
			.frame(height: 1)
			
            //Fieldset "Emplacement"
			//user clique sur 1 des 2 boutons pour la localisation
			VStack(spacing: 16){
				HtmlFieldset {
					Text("Emplacement")
				}content:{
					HStack(spacing: 12){
						Button{
							showKeyboardSheet = true
						}label:{
							Label("Clavier", systemImage: "keyboard")
								.accessibilityLabel(Text("Clavier"))
								.frame(maxWidth: .infinity)
						}
						.buttonStyle(.borderedProminent)

						Button{
							showMapSheet = true
						}label:{
							Label("Carte", systemImage: "map")
								.accessibilityLabel(Text("Carte"))
								.frame(maxWidth: .infinity)
						}
						.buttonStyle(.bordered)
						
						Button{
							rechercherLoc()
						}label:{
							Image(systemName: "magnifyingglass")
								.font(.system(size: 16, weight: .medium))
								.frame(width: 35, height: 35)
								.background(.thickMaterial, in: RoundedRectangle(cornerRadius: 75))
								.shadow(color: .black.opacity(0.15), radius: 2, y: 1)
						}
					}
					.padding(.bottom, 5)
					.padding(.top, 15)
				}

				Text("Sélectionné: \(ville.name)")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.padding()
			//sheet 1: celle pour le clavier
			.sheet(isPresented: $showKeyboardSheet){
				LocKeyboardSheet{ textEmpl in
					searchText = textEmpl
				}
			}
			//sheet 2: celle pour la map
			.sheet(isPresented: $showMapSheet){
				LocMapSheet(ville: ville, userLocation: locationManager.userLocation) { newVille in
					Task{
						isLoading = true
						defer { isLoading = false }
						do {
							ville = newVille
							searchText = newVille.name
							(temp, dif) = try await nasa.getRechauffementVille(ville: ville)
							MajCamera()
						} catch {
							print("Erreur sheet carte : \(error)")
						}
					}
				}
			}
			
			//Fieldset "Resultats"
			HtmlFieldset{
				Text("Résultats")
			}content:{
				
				//choix mode affichage resultat
				Picker("Niveau", selection: $select) {
					ForEach(Visuel.allCases) { visuel in
						Image(systemName: visuel.icone)
							.accessibilityLabel(Text(visuel.rawValue))
							.font(.system(size: 16, weight: .medium))
							.tag(visuel)
					}
				}
				.pickerStyle(.segmented)
				.padding(.horizontal)
				.padding(.top, 16)
									
				//Divider() a 90% de la largeur du conteneur
				GeometryReader { proxy in
					Divider()
						.frame(width: proxy.size.width * 0.90)
						.frame(maxWidth: .infinity)
				}
				.frame(height: 1)
				
				Text("A \(ville.name), il y a une différence de \(dif.formatted(.number.sign(strategy: .always()).precision(.fractionLength(2)))) degrés depuis 1981")
					//.font(.system(
				
				/*
				//affichage carte/graphique
				if select == .map {
					MapReader { proxy in
						Map(position: $cameraPosition) {
							UserAnnotation()
							Marker(ville.name, coordinate: CLLocationCoordinate2D(latitude: Double(ville.lat) ?? lat_def, longitude: Double(ville.lon) ?? lon_def))
								.tint(.red)
						}
						.onMapCameraChange { context in
							currentCamera = context.camera
						}
						//boutons pour recentrer la map sur l'emplacement choisi
						.overlay(alignment: .bottomLeading) {
							VStack(spacing: 0) {
								// button pour recentrer a la position du user
								Button { centerOnUser() } label: {
									Image(systemName: "person.badge.location")
										.frame(width: 44, height: 44)
								}
								// button pour recentrer sur l'endroit recherché
								Divider().frame(width: 44)
								Button { MajCamera() } label: {
									Image(systemName: "target")
										.frame(width: 44, height: 44)
								}
							}
							.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
							.shadow(radius: 2)
							.padding()
							.padding(.bottom, 10)
							.padding(.leading, -10)
						}
						//boutons pour zoomer et dezoomer
						.overlay(alignment: .bottomTrailing) {
							VStack(spacing: 0) {
								Button { zoom(factor: 0.5) } label: {
									Image(systemName: "plus.magnifyingglass")
										.frame(width: 44, height: 44)
								}
								Divider().frame(width: 44)
								Button { zoom(factor: 2) } label: {
									Image(systemName: "minus.magnifyingglass")
										.frame(width: 44, height: 44)
								}
							}
							.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
							.shadow(radius: 2)
							.padding()
							.padding(.bottom, 10)
							.padding(.trailing, -10)
						}
						//quand on appuie longtemps sur la map, ca selectionne l'endroit 
						.simultaneousGesture(
							LongPressGesture(minimumDuration: 0.8)
								.sequenced(before: DragGesture(minimumDistance: 0))
								.onEnded { value in
									guard case .second(_, let dragValue?) = value else { return }
									let location = dragValue.location
									
									if let coordinate = proxy.convert(location, from: .local) {
										Task {
											isLoading = true
											defer { isLoading = false }
											do {
												if let nouvelleVille = try await nominatim.getVilleParCoordonnees(lat: coordinate.latitude, lon: coordinate.longitude) {
													ville = nouvelleVille
													searchText = nouvelleVille.name
													(temp, dif) = try await nasa.getRechauffementVille(ville: ville)
													MajCamera()
												}
											} catch {
												print("Erreur appui long carte : \(error)")
											}
										}
									}
								}
						)
					}
			
							
				} else {
					GraphView(temp: temp)
				}
				*/
			}
			.padding()

			Spacer()
        }
		//.padding(.top, -50)
        .overlay {
            if isLoading {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
            }
        }
        .task() {
            await ChargerVille()
        }
    }
    
	//sheet 1 pour le keyboard
	struct LocKeyboardSheet: View {
		@Environment(\.dismiss) private var dismiss
		@State private var text = ""

		let onValidate: (String) -> Void

		private var canValidate: Bool {
			!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
		}

		var body: some View {
			VStack(spacing: 20) {
				Text("Entrez une adresse")
					.font(.headline)

				TextField("Ex : Orléans", text: $text)
					.textFieldStyle(.roundedBorder)
					.submitLabel(.done)
					.onSubmit(validate)

				HStack(spacing: 12) {
					Button("Annuler", role: .cancel) {
						dismiss()
					}
					.buttonStyle(.bordered)

					Button("Valider", action: validate)
						.buttonStyle(.borderedProminent)
						.disabled(!canValidate)
				}
			}
			.padding()
			.presentationDetents([.height(220)])
		}

		private func validate() {
			guard canValidate else { return }
			onValidate(text)
			dismiss()
		}
	}
	
	//sheet 2 pour la map
	struct LocMapSheet: View {
		@Environment(\.dismiss) private var dismiss

		private let nominatim = NominatimService()

		let userLocation: CLLocationCoordinate2D?
		let onValidate: (Ville) -> Void

		@State private var selectedVille: Ville
		@State private var hasPicked = false
		@State private var isLoading = false
		@State private var cameraPosition: MapCameraPosition
		@State private var currentCamera: MapCamera?

		init(ville: Ville,userLocation: CLLocationCoordinate2D?, onValidate: @escaping (Ville) -> Void){
			self.userLocation = userLocation
			self.onValidate = onValidate
			_selectedVille = State(initialValue: ville)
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
			VStack(spacing: 20){
				
				Text("Appuyez longuement sur la carte pour choisir un lieu")
					.font(.footnote)
					.foregroundStyle(.secondary)
				
				mapView
					.clipShape(RoundedRectangle(cornerRadius: 12))
				
				Text("Sélectionné : \(selectedVille.name)")
					.font(.headline)				

				HStack(spacing: 12) {
					Button("Annuler", role: .cancel) {
						dismiss()
					}
					.buttonStyle(.bordered)

					Button("Valider", action: validate)
						.buttonStyle(.borderedProminent)
						.disabled(!hasPicked || isLoading)
				}
			}
			.padding()
			.presentationDetents([.large])
		}


		//view de la carte
		private var mapView: some View{
			MapReader{ proxy in
				Map(position: $cameraPosition){
					UserAnnotation()
					Marker(selectedVille.name, coordinate: coordinate(of: selectedVille))
						.tint(.red)
				}
				.onMapCameraChange{ context in
					currentCamera = context.camera
				}
				.overlay(alignment: .bottomLeading){
					VStack(spacing: 0){
						
						Button{ 
							centerOnUser() 
						}label:{
							Image(systemName: "person.badge.location")
								.accessibilityLabel("Personne avec flèche")
								.frame(width: 44, height: 44)
						}
						
						Divider().frame(width: 44)						
						
						Button{ 
							centerOnSelection() 
						}label:{
							Image(systemName: "target")
								.accessibilityLabel("Cible")
								.frame(width: 44, height: 44)
						}
						
					}
					.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
					.shadow(radius: 2)
					.padding()
				}
				.overlay(alignment: .bottomTrailing){
					VStack(spacing: 0){
						
						Button{ zoom(factor: 0.5) } label: {
							Image(systemName: "plus.magnifyingglass")
								.accessibilityLabel("Loupe avec un plus à l'intérieur")
								.frame(width: 44, height: 44)
						}
						
						Divider().frame(width: 44)						
						
						Button{
							zoom(factor: 2)
						}label:{
							Image(systemName: "minus.magnifyingglass")
								.accessibilityLabel("Loupe avec un moins à l'intérieur")
								.frame(width: 44, height: 44)
						}
					}
					.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
					.shadow(radius: 2)
					.padding()
				}
				.overlay {
					if isLoading{
						ProgressView()
					}
				}
				.simultaneousGesture(
					LongPressGesture(minimumDuration: 0.8)
						.sequenced(before: DragGesture(minimumDistance: 0))
						.onEnded{ value in
							guard case .second(_, let dragValue?) = value,
								  let coord = proxy.convert(dragValue.location, from: .local)
							else{ return }
							pickLocation(coord)
						}
				)
			}
		}
		
		private func pickLocation(_ coord: CLLocationCoordinate2D){
			Task{
				isLoading = true
				defer{ isLoading = false }
				do{
					if let nouvelleVille = try await nominatim.getVilleParCoordonnees(
						lat: coord.latitude, lon: coord.longitude) {
						selectedVille = nouvelleVille
						hasPicked = true
						centerOnSelection()
					}
				}catch{
					print("Erreur appui long carte : \(error)")
				}
			}
		}
		
		private func validate() {
			guard hasPicked else { return }
			onValidate(selectedVille)
			dismiss()
		}
		
		private func zoom(factor: Double){
			guard let cam = currentCamera else { return }
			withAnimation{
				cameraPosition = .camera(MapCamera(
					centerCoordinate: cam.centerCoordinate,
					distance: cam.distance * factor,
					heading: cam.heading,
					pitch: cam.pitch
				))
			}
		}
		
		private func centerOnUser(){
			guard let user = userLocation else { return }
			withAnimation{
				cameraPosition = .region(MKCoordinateRegion(
					center: user,
					span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
				))
			}
		}
		
		private func coordinate(of ville: Ville) -> CLLocationCoordinate2D {
			CLLocationCoordinate2D(
				latitude: Double(ville.lat) ?? 47.902964,
				longitude: Double(ville.lon) ?? 1.909251
			)
		}

		private func centerOnSelection() {
			withAnimation {
				cameraPosition = .region(MKCoordinateRegion(
					center: coordinate(of: selectedVille),
					span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
				))
			}
		}		
	}
	
	/*
    // fonction pour recentrer la carte sur le user
    // a verifier
    private func centerOnUser() {
        withAnimation(.easeInOut(duration: 0.5)) {
            cameraPosition = .userLocation(fallback: .automatic)
        }
    }
    */
	/*
    // fonction pour zoomer ou dezoomer la carte
    private func zoom(factor: Double) {
        guard var camera = currentCamera else { return }
        camera.distance = min(max(camera.distance * factor, 200), 40_000_000)
        withAnimation(.easeInOut(duration: 0.3)) {
            cameraPosition = .camera(camera)
        }
    }
    */

    private func ChargerVille() async {
        isLoading = true
        defer { isLoading = false }
        do {
            (temp, dif) = try await nasa.getRechauffementVille(ville: ville)
        } catch {
            print("Erreur chargement initial NASA : \(error)")
        }
    }
    
    private func ChargerVilleCoordonnees(lat: Double, lon: Double) async {
        isLoading = true
        defer { isLoading = false }
        do {
            if let nouvelleVille = try await nominatim.getVilleParCoordonnees(lat: lat, lon: lon) {
                ville = nouvelleVille
                searchText = nouvelleVille.name
                (temp, dif) = try await nasa.getRechauffementVille(ville: ville)
            }
        } catch {
            print("Erreur chargement coordonnées : \(error)")
        }
    }
    
    private func rechercherLoc(){
        Task{
            isLoading = true
            defer{ isLoading = false }
            do{
                if let resultatVille = try await nominatim.getVille(ville: searchText) {
                    ville = resultatVille
                    (temp, dif) = try await nasa.getRechauffementVille(ville: ville)
                    try? await Task.sleep(for: .milliseconds(750))
                    guard !Task.isCancelled else { return }
                    MajCamera()
                }
            }catch{
                print("Error : \(error)")
            }
        }
    }
    
    private func MajCamera() {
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



