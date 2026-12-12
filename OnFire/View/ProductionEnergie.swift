import SwiftUI

struct ProductionEnergie: View {
    @State private var animationAmount = 1.0import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts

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

//============================================ GRAPHIQUE ============================================
//affichage du graphique des resultats

struct MoisPoint: Identifiable {
    let numero: Int        // 1...12
    let nom: String        // "janv."
    let kWh: Double
    var id: Int { numero }
}

//card affichee sur la page
struct ProductionGraphView: View{

    let data: [MoisPoint]
	
    @State private var showFullScreen = false

    var body: some View{
		
        VStack(alignment: .leading, spacing: 16){

            HStack{
				
                Text("Production mensuelle estimée (kWh)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)

                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .accessibilityLabel(Text("symbole plein écran"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
					
            }

            ProductionChart(data: data)
                .frame(height: 220)
				
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        .contentShape(Rectangle())
        .onTapGesture{ 
			showFullScreen = true
		}
        .fullScreenCover(isPresented: $showFullScreen) {
            FullScreenChart(titre: "Production mensuelle estimée") {
                ProductionChart(data: data)
            }
        }
    }
}

//le graphique en lui meme
struct ProductionChart: View{

    let data: [MoisPoint]

    private var maxKWh: Double { data.map(\.kWh).max() ?? 0 }
    private var minKWh: Double { data.map(\.kWh).min() ?? 0 }

    // meilleur mois en rouge, pire mois en bleu, les autres en orange
    private func barColor(for point: MoisPoint) -> Color {
        if point.kWh == maxKWh { return .red }
        if point.kWh == minKWh { return .blue }
        return .orange
    }
	
    var body: some View{
		
        Chart(data){ point in
		
            BarMark(
                x: .value("Mois", point.nom),
                y: .value("Production", point.kWh)     
            )
            .foregroundStyle(barColor(for: point))
            .cornerRadius(3)
			
        }
		//on force l'ordre janv. -> dec.
        .chartXScale(domain: data.map(\.nom))
		//on met les labels a la verticale
		.chartXAxis{
			AxisMarks{
				AxisValueLabel(orientation: .vertical)
			}
		}
        .chartYAxis{
            AxisMarks{ value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text("\(Int(v))")
                    }
                }
            }
        }
        .chartYAxisLabel("kWh", position: .top, alignment: .leading)
    }
}

//affichage plein ecran
struct FullScreenChart<Content: View>: View{
	
    let titre: String
	
    @ViewBuilder let content: () -> Content
	
    @Environment(\.dismiss) private var dismiss

    var body: some View{
		
        NavigationStack{
			
            content()
                .padding()
                .navigationTitle(titre)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar{
                    ToolbarItem(placement: .topBarTrailing){
                        Button("Fermer") { dismiss() }
                    }
                }
        }
    }
}

//===================================================================================================

//page principale
struct ProductionEnergie: View {
    
	//valeur par def si la loc echoue
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
	//var indispensables pour la page
    @State private var isLoading = false
    
	//struct et var pour affichage et recherche
    @State private var ville: Ville
    @State private var searchText: String = ""
    private let nasa = NasaService()
    private let nominatim = NominatimService()
    
	//var pour la localisation et map
    @StateObject private var locationManager = Location()
    @State private var cameraPosition: MapCameraPosition
    @State private var currentCamera: MapCamera?

    
	//var pour les calculs
	@State private var selectedInstallType: InstallType = .metre
	@State private var tailleInstallation: Double = 0.0
	@State private var tailleInputInstallation: String = ""
	
	//resultats
	@State private var totalKWh: Double? = nil
	@State private var mensuel: [MoisPoint] = []
	@State private var moyKWH: Double = 0.0
	@State private var erreur: String? = nil

	//hypothese: rendement d'un module ( que pour les m2 )
	//hypothese: les panneaux sont a plat ( pas d'inclinaison )
	private let rendementModule = 0.20
	
	//var pour les sheet
	@State private var showKeyboardSheet = false
    @State private var showMapSheet = false
	
	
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
				Text("Combien votre toit produirait - il en énergie ?")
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
				
				//Fieldset "Votre Installation"
				//user clique sur 1 des 2 boutons pour la localisation
					
				HtmlFieldset{
					
					Text("Votre Installation")
					
				}content:{
					
					Picker("typeInstal", selection: $selectedInstallType) {
						ForEach(InstallType.allCases){ visuel in
							Text(visuel.texte)
								.font(.system(size: 20, weight: .heavy))
								.tag(visuel)
						}
					}
					.pickerStyle(.segmented)
					.padding(.horizontal)
					.padding(.top, 16)
					
					//Divider() a 90% de la largeur du container
					GeometryReader{ proxy in
						Divider()
							.frame(width: proxy.size.width * 1)
							.frame(maxWidth: .infinity)
					}
					.frame(height: 1)
					
					//sheets pour que le user renseigne une location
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
					
					Text("Sélectionné: \(ville.city)")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.lineLimit(nil)
						.fixedSize(horizontal: false, vertical: true)
						.frame(maxWidth: .infinity)
						.padding(.top, -10)
						
					
					Text("Saisissez la taille de votre installation:")
						.font(.footnote)
						.foregroundStyle(.secondary)
						
					TextField("Vos \(selectedInstallType == .metre ? "m²" : "kWc")", text: $tailleInputInstallation)
						.textFieldStyle(.roundedBorder)
						.keyboardType(.decimalPad)
						.onChange(of: tailleInputInstallation){ _, newVal in
							let normalized = newVal.replacingOccurrences(of: ",", with: ".")
							//le ?? est un fallback quand ce qui est a gauche vaut nil
							tailleInstallation = Double(normalized) ?? 0.0
						}
						.padding(.top, -10)							
							
					Button{
								
						calculerRendement()
						
					}label:{
						
						Text("Calculer")
							.frame(maxWidth: .infinity)
							
					}
					.buttonStyle(.borderedProminent)
					.disabled(tailleInstallation == 0.0)
					.padding(.bottom, 5)					
					
				}
				.padding(.horizontal)
				.padding(.top)
				//sheet 1: celle pour le clavier
				.sheet(isPresented: $showKeyboardSheet){
					LocKeyboardSheet { textEmpl in
						ville.city = textEmpl
						rechercherLoc(textEmpl)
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
								ville.city = newVille.city
								searchText = newVille.city
								//(temp, dif) = try await nasa.getRechauffementVille(ville: ville)
								MajCamera()
							} catch {
								print("Erreur sheet carte : \(error)")
							}
						}
					}
				}
				
				
				//Fieldset "Resultats"
				HtmlFieldset{
					
					Text("Projections")
					
				}content:{

					if let total = totalKWh {

						Text("À \(ville.city), votre installation produirait environ")
							.multilineTextAlignment(.center)
							.frame(maxWidth: .infinity)
							.padding(.top, 15)

						Text("~ \(total.formatted(.number.precision(.fractionLength(0)))) kWh / an")
							.font(.title2.bold())
							.frame(maxWidth: .infinity)

						Text("~ \(moyKWH.formatted(.number.precision(.fractionLength(0))) ) kWh / mois")
							.font(.title2.bold())
							.frame(maxWidth: .infinity)

						ProductionGraphView(data: mensuel)
						
						Text("* Estimations pour un rendement de 20%")
							.font(.footnote)
							.foregroundStyle(.secondary)
							
						Text("* Estimations pour des panneaux solaires posés a plat")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.padding(.top, -15)
							
						Text("* Les données sont tirées de l'API 'NASA POWER'")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.padding(.top, -15)
							.padding(.bottom, 3)

					}else if let erreur{
						
						Text(erreur)
							.foregroundStyle(.red)
							.frame(maxWidth: .infinity)
							
					}else{
						Text("Saisissez la taille de votre installation puis cliquez sur Calculer.")
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
							.frame(maxWidth: .infinity)
							.padding(.top, 10)
							.padding(.bottom, 10)
					}
					
					
				}
				.padding(.horizontal)
				.padding(.bottom)	
				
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
	
	
	//============================================ SHEETS ============================================
	
	//sheet 1 pour le keyboard
    struct LocKeyboardSheet: View{
        @Environment(\.dismiss) private var dismiss
        @State private var userInput = ""

        let onValidate: (String) -> Void

        private var canValidate: Bool {
            !userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        var body: some View {
            VStack(spacing: 20) {
                Text("Entrez une adresse")
                    .font(.headline)

                TextField("Ex : Orléans", text: $userInput)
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

        private func validate(){
            guard canValidate else { return }
            onValidate(userInput)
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
        var body: some View{
			
            VStack(spacing: 20){
				
                Text("Appuyez longuement sur la carte pour choisir un lieu")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                
                mapView
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Text("Sélectionné : \(selectedVille.city)")
                    .font(.headline)

                HStack(spacing: 12){
					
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
					
                    Marker(selectedVille.city, coordinate: coordinate(of: selectedVille))
                        .tint(.red)
						
                }
                .onMapCameraChange { context in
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
					.padding(.bottom, 10)
					.padding(.leading, -5)
                }
                .overlay(alignment: .bottomTrailing){
					
                    VStack(spacing: 0){
						
                        Button {
							zoom(factor: 0.5)
						}label:{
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
                defer { isLoading = false }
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
        
        private func validate(){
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
        
        private func coordinate(of ville: Ville) -> CLLocationCoordinate2D{
            CLLocationCoordinate2D(
                latitude: Double(ville.lat) ?? 47.902964,
                longitude: Double(ville.lon) ?? 1.909251
            )
        }

        private func centerOnSelection(){
            withAnimation{
                cameraPosition = .region(MKCoordinateRegion(
                    center: coordinate(of: selectedVille),
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                ))
            }
        }
    }
	
	//================================================================================================
	    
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
	
	
	//calcule la prod pour l'emplacement choisi et la taille de l'installation
	private func calculerRendement() {
		Task {
			isLoading = true
			defer { isLoading = false }
			erreur = nil
			do {
				let installation: NasaService.Installation = selectedInstallType == .metre
					? .surface(m2: tailleInstallation, rendement: rendementModule)
					: .puissanceCrete(kWc: tailleInstallation)

				let resultat = try await nasa.getEnsoleillement(ville: ville, installation: installation)

				totalKWh = resultat.total
						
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

	// replaces nomDuMois
	private func nomCourtDuMois(_ numero: Int) -> String {
		var calendrier = Calendar(identifier: .gregorian)
		calendrier.locale = Locale(identifier: "fr_FR")
		return calendrier.shortStandaloneMonthSymbols[numero - 1]   // "janv.", "févr."...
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


    
    @State private var navigate = false

    private func startAnimation(){
        withAnimation(.easeInOut(duration:1).repeatForever(autoreverses: false)){
            animationAmount += 1
        }
    }
    
    let backgroundGradient = LinearGradient(
        colors: [Color.red, Color.blue],
        startPoint: .top, endPoint: .bottom)
    
    var body: some View {
        NavigationStack{
                Text("Prod_Energie")
                    .font(.title.bold())
                    .frame(width: 200, height: 200)
                    .background(.ultraThinMaterial,in: Circle())
                    .overlay { animatedRing }
                    .foregroundColor(.secondary)
                    .shadow(radius:7)
                    .onAppear(perform: startAnimation)
										
        }
    }
    
    private var animatedRing: some View {
        Circle().stroke().scaleEffect(animationAmount).opacity(2 - animationAmount)
    }
}

