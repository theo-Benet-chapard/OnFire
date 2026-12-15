import SwiftUI
import MapKit
import CoreLocation
import SwiftData

struct FeuxForet: View{
	private var estActif = false
	// Variable pour les favoris
    @Environment(\.modelContext) private var context
    @Query private var favoris: [VilleFavorite]
	
    @State private var vm_feux: FeuxForetViewModel

	@State private var mapPleinEcran = false

    init(storeD: VilleGlobal, estActif: Bool) {
        self.estActif = estActif
        _vm_feux = State(initialValue: FeuxForetViewModel(storeD: storeD))
    }

    var body: some View{
        VStack{
            Text("Feux de Forêt par satellite")
                .font(.title)
                .bold()
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            
            GeometryReader{ proxy in
                Divider()
                    .frame(width: proxy.size.width * 0.90)
                    .frame(maxWidth: .infinity)
            }
            .frame(height: 1)
            
            VStack(spacing: 16){
				
                HtmlFieldset{
					
                    Text("Rechercher")
					
                }content:{
					
                    HStack(spacing: 12){
						
                        Button{
							
                            vm_feux.showKeyboardSheet = true
							
                        }label:{
                            Label("Clavier", systemImage: "keyboard")
                                .accessibilityLabel(Text("Clavier"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button{
							
                            vm_feux.showMapSheet = true
							
                        }label:{
                            Label("Carte", systemImage: "map")
                                .accessibilityLabel(Text("Carte"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.bottom, 5)
                    .padding(.top, 15)
                    
                    DatePicker("Début", selection: $vm_feux.form.dateDebut, displayedComponents: .date)
						.padding(.leading, 5)
						
                    DatePicker("Fin", selection: $vm_feux.form.dateFin, displayedComponents: .date)
						.padding(.leading, 5)

                    Button{
						
                        vm_feux.villeDispo()
						
                    }label:{
						
                        Text("Rechercher")
                            .frame(maxWidth: .infinity)
							
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!vm_feux.form.isValid)
                    .padding(.bottom, 5)
					
                }

		
				HStack{

					Button{
						
                        let nouveauFavori = VilleFavorite(city: vm_feux.store.ville.city, lat: vm_feux.store.ville.lat, lon: vm_feux.store.ville.lon)
							context.insert(nouveauFavori) // Ajoute aux favoris
					}label:{
                        let estFavori = favoris.contains(where: { $0.city == vm_feux.store.ville.city })
						Image(systemName: estFavori ? "star.fill" : "star")
							.accessibilityLabel(Text("Étoile"))
							.foregroundStyle(estFavori ? .yellow : .gray)
							.font(.title3)
					}							
					
                    Text("Sélectionné: \(vm_feux.store.ville.city)")
						.font(.footnote)
						.foregroundStyle(.secondary)				
				}
				
			

            }
            .padding(.horizontal)
            .padding(.top)
            .sheet(isPresented: $vm_feux.showListSheet) {
                LocListSheet(vm_feux: vm_feux) { villeChoisie in
                    Task {
                        vm_feux.selectedVille(newVille: villeChoisie)
                    }
                }
            }
			//sheet 1: celle pour le clavier
            .sheet(isPresented: $vm_feux.showKeyboardSheet){
				
                LocKeyboardSheet(vm_feux: vm_feux){ textEmpl in
                    vm_feux.form.villeName = textEmpl
                }
				
            }
			 //sheet 2: celle pour la map
            .sheet(isPresented: $vm_feux.showMapSheet){
                LocMapSheet(ville: vm_feux.store.ville, userLocation: vm_feux.locationManager.userLocation){ newVille in
				
                    Task{
						
                        vm_feux.isLoading = true
						
                        defer { vm_feux.isLoading = false }
						
                        do{
                            await vm_feux.localisationUser(lat: Double(newVille.lat) ?? 47.902964,lon: Double(newVille.lon) ?? 1.909251)
                        }
						
                    }
                }
            }
            
            HtmlFieldset{
				
                Text("Résultats")
				
            }content:{
				
				let debut = vm_feux.form.dateDebut.formatted(date: .numeric, time: .omitted)
				let fin = vm_feux.form.dateFin.formatted(date: .numeric, time: .omitted)

				(
					Text("Nombre de feux sur la période\n")
					+ Text(debut).foregroundStyle(.blue)
					+ Text(" - ")
					+ Text(fin).foregroundStyle(.orange)
					+ Text(" : \(vm_feux.nbFeuxPeriode)")
				)
				.foregroundStyle(.primary)
				.multilineTextAlignment(.center)
				.lineLimit(nil)
				.fixedSize(horizontal: false, vertical: true)
				.frame(maxWidth: .infinity)
				.padding(.top, 10)
								
				
                carteFeux
					.overlay(alignment: .topTrailing){
						
						Button{
							
							figerCamera()
							mapPleinEcran = true
							
						}label:{
							
							Image(systemName: "arrow.up.left.and.arrow.down.right")
								.accessibilityLabel(Text("symbole plein écran"))
								.frame(width: 44, height: 44)
								.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
								.shadow(radius: 2)
						}
						.padding(8)
						.padding(.trailing, 2)
				}
				.fullScreenCover(isPresented: $mapPleinEcran, onDismiss: figerCamera){
					FullScreenChart(titre: "Feux de forêt par satellite"){
						carteFeux
					}
				}
                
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
			
            if vm_feux.isLoading{
				
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
					
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
					
            }
        }.task(id:estActif){
            guard estActif else{return}
            vm_feux.majCamera()
        }
    }
	
	//============================================ MAP FEUX ============================================
	
	//la carte des feux
	private var carteFeux: some View{
		Map(position: $vm_feux.cameraPosition){
                    
			UserAnnotation()
			
            Marker(vm_feux.store.ville.city, coordinate: CLLocationCoordinate2D(latitude: Double(vm_feux.store.ville.lat) ?? 47.902964, longitude: Double(vm_feux.store.ville.lon) ?? 1.909251))
				.tint(.red)
			
			ForEach(vm_feux.feux){ feu in
				
				Annotation(feu.acqDate, coordinate: CLLocationCoordinate2D(latitude: feu.latitude, longitude: feu.longitude)){
					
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
		//boutons pour recentrer la carte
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
		//boutons pour le zoom
		.overlay(alignment: .bottomTrailing){
			
			VStack(spacing: 0){
				
				Button{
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
		.onMapCameraChange{ context in
		
			vm_feux.currentCamera = context.camera
			
		}
	}
    
    private func zoom(factor: Double) {
            guard let cam = vm_feux.currentCamera else { return }
            withAnimation {
                vm_feux.cameraPosition = .camera(MapCamera(
                    centerCoordinate: cam.centerCoordinate,
                    distance: cam.distance * factor,
                    heading: cam.heading,
                    pitch: cam.pitch
                ))
            }
        }
        
        private func centerOnUser() {
            guard let user = vm_feux.locationManager.userLocation else { return }
            withAnimation {
                vm_feux.cameraPosition = .region(MKCoordinateRegion(
                    center: user,
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                ))
            }
        }
        
        private func centerOnSelection() {
            let coord = CLLocationCoordinate2D(
                latitude: Double(vm_feux.store.ville.lat) ?? 47.902964,
                longitude: Double(vm_feux.store.ville.lon) ?? 1.909251
            )
            withAnimation {
                vm_feux.cameraPosition = .region(MKCoordinateRegion(
                    center: coord,
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                ))
            }
        }
	
	//garde la meme vue quand on change fullscreen <-> normal
	private func figerCamera(){
		if let camera = vm_feux.currentCamera {
			vm_feux.cameraPosition = .camera(camera)
		}
	}
	
	
	//============================================ SHEETS ============================================
    
    struct LocListSheet: View {
        @Environment(\.dismiss) private var dismiss
        @Bindable var vm_feux: FeuxForetViewModel

        let onSelect: (Ville) -> Void

        var body: some View {
            NavigationStack {
                VStack {
                    if vm_feux.villesDisponibles.isEmpty {
                        ContentUnavailableView(
                            "Aucun résultat",
                            systemImage: "magnifyingglass",
                            description: Text("Essayez de modifier votre recherche.")
                        )
                    } else {
                        List(vm_feux.villesDisponibles, id: \.city) { ville in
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
        @State var vm_feux: FeuxForetViewModel

        let onValidate: (String) -> Void

        private var canValidate: Bool {
            !vm_feux.userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        var body: some View{
            VStack(spacing: 20){
                Text("Entrez une adresse")
                    .font(.headline)

                TextField("Ex : Orléans", text: $vm_feux.userInput)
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
            onValidate(vm_feux.userInput)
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

        init(ville: Ville, userLocation: CLLocationCoordinate2D?, onValidate: @escaping (Ville) -> Void){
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
                    
                    Button("Annuler", role: .cancel){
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
                .onMapCameraChange{ context in
				
                    currentCamera = context.camera
					
                }
                .overlay(alignment: .bottomLeading){
                    
                    VStack(spacing: 0) {
                        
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
                        
                        Button{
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
					
                    if isLoading{
						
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
        
        private func validate(){
            guard hasPicked else { return }
            print("la")
            print(selectedVille)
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
			
            withAnimation {
                cameraPosition = .region(MKCoordinateRegion(
                    center: coordinate(of: selectedVille),
                    span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
                ))
            }
			
        }
    }
	
}



