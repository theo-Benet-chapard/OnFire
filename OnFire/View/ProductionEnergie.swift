import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts
import SwiftData

//============================================ GRAPHIQUE ============================================
//affichage du graphique des resultats

//card affichee sur la page
struct ProductionGraphView: View {

    let data: [MoisPoint]
    
    @State private var showFullScreen = false

    var body: some View {
        
        VStack(alignment: .leading, spacing: 16) {

            HStack {
                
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
        .onTapGesture {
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
struct ProductionChart: View {

    let data: [MoisPoint]

    private var maxKWh: Double { data.map(\.kWh).max() ?? 0 }
    private var minKWh: Double { data.map(\.kWh).min() ?? 0 }

    // meilleur mois en rouge, pire mois en bleu, les autres en orange
    private func barColor(for point: MoisPoint) -> Color {
        if point.kWh == maxKWh { return .red }
        if point.kWh == minKWh { return .blue }
        return .orange
    }
    
    var body: some View {
        
        Chart(data) { point in
        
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
        .chartXAxis {
            AxisMarks {
                AxisValueLabel(orientation: .vertical)
            }
        }
        .chartYAxis {
            AxisMarks { value in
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
struct FullScreenChart<Content: View>: View {
    
    let titre: String
    
    @ViewBuilder let content: () -> Content
    
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        
        NavigationStack {
            
            content()
                .padding()
                .navigationTitle(titre)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Fermer") { dismiss() }
                    }
                }
        }
    }
}

//===================================================================================================

//page principale
struct ProductionEnergie: View {
    @State private var viewModel: ProductionEnergieViewModel
    
	// Variable pour les favoris
    @Environment(\.modelContext) private var context
    @Query private var favoris: [VilleFavorite]
	
    // Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(storeD: LienEnergie, storeVille: VilleGlobal) {
        _viewModel = State(initialValue: ProductionEnergieViewModel(stored: storeD, storeVille: storeVille))
    }
    
    var body: some View {
        
        ScrollView{
            
            VStack(spacing: 8) {
                
                //titre de la fonctionnalite
                Text("Production d'énergie")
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
                
                //Fieldset "Votre Installation"
                //user clique sur 1 des 2 boutons pour la localisation
                    
                HtmlFieldset {
                    
                    Text("Votre Installation")
                    
                } content: {
                    
                    Picker("typeInstal", selection: $viewModel.selectedInstallType) {
                        ForEach(InstallType.allCases) { visuel in
                            Text(visuel.texte)
                                .font(.system(size: 20, weight: .heavy))
                                .tag(visuel)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.top, 16)
                    
                    //Divider() a 90% de la largeur du container
                    GeometryReader { proxy in
                        Divider()
                            .frame(width: proxy.size.width * 1)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(height: 1)
                    
                    //sheets pour que le user renseigne une location
                    HStack(spacing: 12) {
                        
                        Button {
                            
                            viewModel.showKeyboardSheet = true
                            
                        } label: {
                            
                            Label("Clavier", systemImage: "keyboard")
                                .accessibilityLabel(Text("Clavier"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            
                            viewModel.showMapSheet = true
                            
                        } label: {
                            Label("Carte", systemImage: "map")
                                .accessibilityLabel(Text("Carte"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        
                    }
                    
					
					HStack{

						Button{
                            let nouveauFavori = VilleFavorite(city: viewModel.storeVille.ville.city, lat: viewModel.storeVille.ville.lat, lon: viewModel.storeVille.ville.lon)
								context.insert(nouveauFavori) // Ajoute aux favoris
						}label:{
							
							let estFavori = favoris.contains(where: { $0.city == viewModel.storeVille.ville.city })
							
							Image(systemName: estFavori ? "star.fill" : "star")
								.accessibilityLabel(Text("Étoile"))
								.foregroundStyle(estFavori ? .yellow : .gray)
								.font(.title3)
								
						}							
						
						Text("Sélectionné: \(viewModel.storeVille.ville.city)")
							.font(.footnote)
							.foregroundStyle(.secondary)				
					}
					.multilineTextAlignment(.center)
					.lineLimit(nil)
					.fixedSize(horizontal: false, vertical: true)
					.frame(maxWidth: .infinity)
					.padding(.top, -10)
					
					
                    Text("Saisissez la taille de votre installation:")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    
					
                    TextField("Vos \(viewModel.selectedInstallType == .metre ? "m²" : "kWc")", text: $viewModel.tailleInputInstallation)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                        .onChange(of: viewModel.tailleInputInstallation) { _, newVal in
                            let normalized = newVal.replacingOccurrences(of: ",", with: ".")
                            //le ?? est un fallback quand ce qui est a gauche vaut nil
                            viewModel.tailleInstallation = Double(normalized) ?? 0.0
                        }
                        .padding(.top, -10)
                            
                    Button{
                                
                        viewModel.calculerRendement()
                        
                    }label:{
                        
                        Text("Calculer")
                            .frame(maxWidth: .infinity)
                            
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.tailleInstallation == 0.0)
                    .padding(.bottom, 5)
                    
                }
                .padding(.horizontal)
                .padding(.top)
                .sheet(isPresented: $viewModel.showListSheet) {
                    LocListSheet(viewModel: viewModel) { villeChoisie in
                        Task {
                            viewModel.selectedVille(newVille: villeChoisie)
                        }
                    }
                }
                //sheet 1: celle pour le clavier
                .sheet(isPresented: $viewModel.showKeyboardSheet){
					
                    LocKeyboardSheet { textEmpl in
                        viewModel.villeDispo(input: textEmpl)
                    }
                }
                //sheet 2: celle pour la map
                .sheet(isPresented: $viewModel.showMapSheet){
					
                    LocMapSheet(ville: viewModel.storeVille.ville, userLocation: viewModel.locationManager.userLocation) { newVille in
                        Task{
                            viewModel.isLoading = true
                            defer { viewModel.isLoading = false }
                            do {
                                await viewModel.localisation(lat: Double(newVille.lat) ?? 47.902964,lon: Double(newVille.lon) ?? 1.909251)
                            }
                        }                    }
                }
                
                
                //Fieldset "Resultats"
                HtmlFieldset {
                    
                    Text("Projections")
                    
                } content: {

                    if let total = viewModel.totalKWh {

                        Text("À \(viewModel.storeVille.ville.city), votre installation produirait environ")
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 15)

                        Text("~ \(total.formatted(.number.precision(.fractionLength(0)))) kWh / an")
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity)

                        Text("~ \(viewModel.moyKWH.formatted(.number.precision(.fractionLength(0))) ) kWh / mois")
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity)

                        ProductionGraphView(data: viewModel.mensuel)
                        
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

                    } else if let erreur = viewModel.erreur {
                        
                        Text(erreur)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            
                    } else {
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
        .overlay {
            if viewModel.isLoading {
                Color.black.opacity(0.3).ignoresSafeArea()
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
            }
        }
    }
    
    //============================================ SHEETS ============================================
    
    struct LocListSheet: View {
        @Environment(\.dismiss) private var dismiss
        @State var viewModel: ProductionEnergieViewModel

        let onSelect: (Ville) -> Void

        var body: some View {
            NavigationStack {
                VStack {
                    if viewModel.villesDisponibles.isEmpty {
                        ContentUnavailableView(
                            "Aucun résultat",
                            systemImage: "magnifyingglass",
                            description: Text("Essayez de modifier votre recherche.")
                        )
                    } else {
                        List(viewModel.villesDisponibles, id: \.city) { ville in
                            Button {
                                onSelect(ville)
                                dismiss()
                            } label: {
                                HStack {
                                    Image(systemName: "mappin.and.ellipse")
                                        .foregroundStyle(.red)
                                    Text(ville.city + ", Lat: " + ville.lat + " Lon: " + ville.lon)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        .listStyle(.plain)
                    }
                }
                .navigationTitle("Villes trouvées")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Annuler") {
                            dismiss()
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
    
    
    //sheet 1 pour le keyboard
    struct LocKeyboardSheet: View{
		
        @Environment(\.dismiss) private var dismiss
        @State private var userInput = ""

        let onValidate: (String) -> Void

        private var canValidate: Bool {
            !userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        var body: some View{
            VStack(spacing: 20){
                Text("Entrez une adresse")
                    .font(.headline)

                TextField("Ex : Orléans", text: $userInput)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.done)
                    .onSubmit(validate)

                HStack(spacing: 12){
                    Button("Annuler", role: .cancel){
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
        var body: some View {
            
            VStack(spacing: 20) {
                
                Text("Appuyez longuement sur la carte pour choisir un lieu")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                
                mapView
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Text("Sélectionné : \(selectedVille.city)")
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
        private var mapView: some View {
            
            MapReader { proxy in
            
                Map(position: $cameraPosition) {
                    
                    UserAnnotation()
                    
                    Marker(selectedVille.city, coordinate: coordinate(of: selectedVille))
                        .tint(.red)
                        
                }
                .onMapCameraChange { context in
                    currentCamera = context.camera
                }
                .overlay(alignment: .bottomLeading) {
                    
                    VStack(spacing: 0) {
                        
                        Button {
                            centerOnUser()
                        } label: {
                            Image(systemName: "person.badge.location")
                                .accessibilityLabel("Personne avec flèche")
                                .frame(width: 44, height: 44)
                        }
                        
                        Divider().frame(width: 44)
                        
                        Button {
                            centerOnSelection()
                        } label: {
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
                        
                        Button {
                            zoom(factor: 0.5)
                        } label: {
                            Image(systemName: "plus.magnifyingglass")
                                .accessibilityLabel("Loupe avec un plus à l'intérieur")
                                .frame(width: 44, height: 44)
                        }
                        
                        Divider().frame(width: 44)
                        
                        Button {
                            zoom(factor: 2)
                        } label: {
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
                .overlay {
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
        
        private func pickLocation(_ coord: CLLocationCoordinate2D) {
            Task {
                isLoading = true
                defer { isLoading = false }
                do {
                    if let nouvelleVille = try await nominatim.getVilleParCoordonnees(
                        lat: coord.latitude, lon: coord.longitude) {
                        selectedVille = nouvelleVille
                        hasPicked = true
                        centerOnSelection()
                    }
                } catch {
                    print("Erreur appui long carte : \(error)")
                }
            }
        }
        
        private func validate() {
            guard hasPicked else { return }
            onValidate(selectedVille)
            dismiss()
        }
        
        private func zoom(factor: Double) {
            guard let cam = currentCamera else { return }
            withAnimation {
                cameraPosition = .camera(MapCamera(
                    centerCoordinate: cam.centerCoordinate,
                    distance: cam.distance * factor,
                    heading: cam.heading,
                    pitch: cam.pitch
                ))
            }
        }
        
        private func centerOnUser() {
            guard let user = userLocation else { return }
            withAnimation {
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
}
