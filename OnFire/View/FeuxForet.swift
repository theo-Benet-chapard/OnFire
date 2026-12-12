import SwiftUI
import MapKit
import CoreLocation
import Combine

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

struct FeuxForet: View
{
    @State private var form = Recherche()
    private let nasafirm: NasaFirmService = NasaFirmService()
    @State private var feux: [Feux] = []
    
	//valeur par def si la loc echoue
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
    @State private var isLoading = false
    @State private var ville: Ville
    private let nominatim = NominatimService()
    
    @StateObject private var locationManager = Location()
    @State private var cameraPosition: MapCameraPosition
    @State private var currentCamera: MapCamera?
		
    @State private var hasInitializedLocation = false
    
	//var pour les sheet
	@State private var showKeyboardSheet = false
    @State private var showMapSheet = false
	
	// Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans")) {
        _ville = State(initialValue: ville)
        _form = State(initialValue: Recherche(
            villeName: ville.city,
            dateDebut: Date(),
            dateFin: Date()
        ))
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
            Text("Feux de Forêt par satellite")
                .font(.title)
                .bold()
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            
			//Divider() a 90% de la largeur de l'ecran
            GeometryReader { proxy in
                Divider()
                    .frame(width: proxy.size.width * 0.90)
                    .frame(maxWidth: .infinity)
            }
            .frame(height: 1)
            
			
			//Fieldset "Recherche"
			
			VStack(spacing: 16){
				
				HtmlFieldset{
					
					Text("Rechercher")
					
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
						
					}
					.padding(.bottom, 5)
					.padding(.top, 15)
					
					DatePicker("Début", selection: $form.dateDebut, displayedComponents: .date)
						
					DatePicker("Fin", selection: $form.dateFin, displayedComponents: .date)

					Button{
									
						Rechercher()
						
					}label:{
						
						Text("Rechercher")
							.frame(maxWidth: .infinity)
							
					}
					.buttonStyle(.borderedProminent)
					.disabled(!form.isValid)
					.padding(.bottom, 5)
					
				}

				Text("Sélectionné: \(ville.city)")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal)
			.padding(.top)
			//sheet 1: celle pour le clavier
			.sheet(isPresented: $showKeyboardSheet){
				LocKeyboardSheet { textEmpl in
					form.villeName = textEmpl
				}
			}
			//sheet 2: celle pour la map			
			.sheet(isPresented: $showMapSheet){
				LocMapSheet(ville: ville, userLocation: locationManager.userLocation) { newVille in
					Task {
						isLoading = true
						defer { isLoading = false }
						do {
							ville = newVille
							form.villeName = newVille.city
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
				
				Map(position: $cameraPosition){
					
					UserAnnotation()
					
					Marker(ville.city, coordinate: CLLocationCoordinate2D(latitude: Double(ville.lat) ?? lat_def, longitude: Double(ville.lon) ?? lon_def))
						.tint(.red)
					
					ForEach(feux) { feu in
						Annotation(feu.acqDate, coordinate: CLLocationCoordinate2D(latitude: feu.latitude, longitude: feu.longitude)) {
							Image(systemName: "flame.fill")
								.font(.system(size: 14))
								.foregroundColor(.white)
								.padding(6)
								.background(Color.orange)
								.clipShape(Circle())
								.shadow(radius: 3)
						}
					}
					
				}
				.onMapCameraChange { context in
					currentCamera = context.camera
				}
				.overlay(alignment: .bottomLeading){
					
                    VStack(spacing: 0){
						
                        Button{
                            //centerOnUser()
                        }label:{
                            Image(systemName: "person.badge.location")
                                .accessibilityLabel("Personne avec flèche")
                                .frame(width: 44, height: 44)
                        }
                        
                        Divider().frame(width: 44)
                        
                        Button{
                            //centerOnSelection()
                        }label:{
                            Image(systemName: "target")
                                .accessibilityLabel("Cible")
                                .frame(width: 44, height: 44)
                        }
						
                    }
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .shadow(radius: 2)
                    .padding()
					.padding(.bottom, 10)
					.padding(.leading, -5)
                }
				.overlay(alignment: .bottomTrailing) {
					VStack(spacing: 0) {
						Button { zoom(factor: 0.5) } label: {
							Image(systemName: "plus.magnifyingglass")
								.accessibilityLabel("Loupe avec un plus à l'intérieur")
								.frame(width: 44, height: 44)
						}
						Divider().frame(width: 44)
						Button { zoom(factor: 2) } label: {
							Image(systemName: "minus.magnifyingglass")
								.accessibilityLabel("Loupe avec un moins à l'intérieur")
								.frame(width: 44, height: 44)
						}
					}
					.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
					.shadow(radius: 2)
					.padding()
					.padding(.bottom, 10)
					.padding(.trailing, -5)
				}
				.padding(.top, 15)
				
				Text("* Les données sont tirées de l'API 'NASA FIRMS'")
					.font(.footnote)
					.foregroundStyle(.secondary)
					.padding(.top, -10)
					.padding(.bottom, 3)
				
			}	
			.padding(.horizontal)
			.padding(.bottom)
			
        }
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay{
            if isLoading{
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
            }
        }
        .onChange(of: locationManager.userLocation){ oldLocation, newLocation in
            if let userLoc = newLocation, !hasInitializedLocation {
                hasInitializedLocation = true
                Task {
                    await LocalisationUser(lat: userLoc.latitude, lon: userLoc.longitude)
                }
            }
        }
        
				
    }
    
    private func zoom(factor: Double){
        guard var camera = currentCamera else { return }
        camera.distance = min(max(camera.distance * factor, 200), 40_000_000)
        withAnimation(.easeInOut(duration: 0.3)) {
            cameraPosition = .camera(camera)
        }
    }
    
    private func LocalisationUser(lat: Double, lon: Double) async{
        isLoading = true
        defer{ isLoading = false }
        do{
            if let fetchedVille = try await nominatim.getVilleParCoordonnees(lat: lat, lon: lon) {
                ville = fetchedVille
                form.villeName = fetchedVille.city
                form.dateDebut = Date()
                form.dateFin = Date()
                MajCamera()
            }
        }catch{
            print("Erreur chargement coordonnées : \(error)")
        }
    }
    
	//============================================ SHEETS ============================================
	
	//sheet 1 pour le keyboard
    struct LocKeyboardSheet: View{
        @Environment(\.dismiss) private var dismiss
        @State private var text = ""

        let onValidate: (String) -> Void

        private var canValidate: Bool{
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        var body: some View{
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
    struct LocMapSheet: View{
        @Environment(\.dismiss) private var dismiss
        private let nominatim = NominatimService()

        let userLocation: CLLocationCoordinate2D?
        let onValidate: (Ville) -> Void

        @State private var selectedVille: Ville
        @State private var hasPicked = false
        @State private var isLoading = false
        @State private var cameraPosition: MapCameraPosition
        @State private var currentCamera: MapCamera?

        init(ville: Ville, userLocation: CLLocationCoordinate2D?, onValidate: @escaping (Ville) -> Void) {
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
        
		//view de la sheet
        var body: some View {
            VStack(spacing: 20){
                Text("Appuyez longuement sur la carte pour choisir un lieu")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                
                mapView.clipShape(RoundedRectangle(cornerRadius: 12))
                
                Text("Sélectionné : \(selectedVille.city)").font(.headline)

                HStack(spacing: 12){
                    Button("Annuler", role: .cancel) { dismiss() }.buttonStyle(.bordered)
                    Button("Valider") {
                        onValidate(selectedVille)
                        dismiss()
                    }.buttonStyle(.borderedProminent)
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
					
                    Marker(selectedVille.city, coordinate: coordinate(of: selectedVille))
                        .tint(.red)
						
                }
                .onMapCameraChange{	context in 
					currentCamera = context.camera
				}
				.overlay(alignment: .bottomLeading){
					
                    VStack(spacing: 0){
						
                        Button{
                            //centerOnUser()
                        }label:{
                            Image(systemName: "person.badge.location")
                                .accessibilityLabel("Personne avec flèche")
                                .frame(width: 44, height: 44)
                        }
                        
                        Divider().frame(width: 44)
                        
                        Button{
                            //centerOnSelection()
                        }label:{
                            Image(systemName: "target")
                                .accessibilityLabel("Cible")
                                .frame(width: 44, height: 44)
                        }
						
                    }
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .shadow(radius: 2)
                    .padding()
					.padding(.bottom, 10)
					.padding(.leading, -5)
                }
                .overlay(alignment: .bottomTrailing){
					
                    VStack(spacing: 0){
						
                        Button {
							zoomMapRecherche(factor: 0.5)
						}label:{
                            Image(systemName: "plus.magnifyingglass")
                                .accessibilityLabel("Loupe avec un plus à l'intérieur")
                                .frame(width: 44, height: 44)
                        }
                        
                        Divider().frame(width: 44)
                        
                        Button{
                            zoomMapRecherche(factor: 2)
                        }label:{
                            Image(systemName: "minus.magnifyingglass")
                                .accessibilityLabel("Loupe avec un moins à l'intérieur")
                                .frame(width: 44, height: 44)
                        }
						
                    }
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                    .shadow(radius: 2)
                    .padding()
					.padding(.bottom, 10)
					.padding(.trailing, -5)
					
                }
                .overlay{
                    if isLoading {
                        ProgressView()
                    }
                }
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.8)
                        .sequenced(before: DragGesture(minimumDistance: 0))
                        .onEnded { value in
                            guard case .second(_, let dragValue?) = value,
                                  let coord = proxy.convert(dragValue.location, from: .local)
                            else { return }
                            pickLocation(coord)
                        }
                )
            }
        }
        
        private func pickLocation(_ coord: CLLocationCoordinate2D){
            Task {
                isLoading = true
                defer { isLoading = false }
                do {
                    if let nouvelleVille = try await nominatim.getVilleParCoordonnees(lat: coord.latitude, lon: coord.longitude) {
                        selectedVille = nouvelleVille
                        hasPicked = true
                    }
                } catch {
                    print("Erreur : \(error)")
                }
            }
        }
        
        private func coordinate(of ville: Ville) -> CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: Double(ville.lat) ?? 47.902964, longitude: Double(ville.lon) ?? 1.909251)
        }
		
		
				
		private func zoomMapRecherche(factor: Double){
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
		
		
    }
    
	/*
	private func centerOnSelection(){
		withAnimation{
			cameraPosition = .region(MKCoordinateRegion(
				center: coordinate(of: selectedVille),
				span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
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
	*/
	
    private func Rechercher(){
        Task{
            isLoading = true
            defer{ isLoading = false }
            do{
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                formatter.locale = Locale(identifier: "en_US_POSIX")
                
                let strDebut = formatter.string(from: form.dateDebut)
                let strFin = formatter.string(from: form.dateFin)
                
                if let resultatVille = try await nominatim.getVille(ville: form.villeName) {
                    ville = resultatVille
                    feux = try await nasafirm.getFeux(ville: ville, debut: strDebut, Fin: strFin)
                    try? await Task.sleep(for: .milliseconds(750))
                    guard !Task.isCancelled else { return }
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
