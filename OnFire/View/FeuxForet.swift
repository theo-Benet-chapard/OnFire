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

struct FeuxForet: View {
    @State private var form = Recherche()
    private let nasafirm: NasaFirmService = NasaFirmService()
    @State private var feux: [Feux] = []
    
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
    @State private var isLoading = false
    @State private var ville: Ville
    private let nominatim = NominatimService()
    
    @StateObject private var locationManager = Location()
    @State private var cameraPosition: MapCameraPosition
    @State private var currentCamera: MapCamera?
    @State private var showMapSheet = false
    @State private var hasInitializedLocation = false
    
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

    var body: some View {
        VStack {
            Text("Feux de Forêt")
                .font(.title)
                .bold()
                .multilineTextAlignment(.center)
            
            GeometryReader { proxy in
                Divider()
                    .frame(width: proxy.size.width * 0.90)
                    .frame(maxWidth: .infinity)
            }
            .frame(height: 1)
            
            HStack(spacing: 16) {
                HtmlFieldset {
                    Text("Emplacement")
                } content: {
                    VStack(spacing: 12) {
                        TextField("Ville", text: $form.villeName)
                            .textFieldStyle(.roundedBorder)
                            .textContentType(.givenName)
                        DatePicker("Date de Début", selection: $form.dateDebut, displayedComponents: .date)
                        DatePicker("Date de Fin", selection: $form.dateFin, displayedComponents: .date)
                        
                        HStack(spacing: 4) {
                            Button {
                                Rechercher()
                            } label: {
                                Text("Rechercher")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!form.isValid)
                            
                            Button {
                                showMapSheet = true
                            } label: {
                                Image(systemName: "map")
                                    .font(.system(size: 16, weight: .medium))
                                    .frame(width: 35, height: 35)
                                    .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 75))
                                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                            }
                            .buttonStyle(.borderless)
                            
                            Button {
                                if let userLoc = locationManager.userLocation {
                                    Task {
                                        await LocalisationUser(lat: userLoc.latitude, lon: userLoc.longitude)
                                    }
                                }
                            } label: {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 16, weight: .medium))
                                    .frame(width: 35, height: 35)
                                    .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 75))
                                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding()
            
            VStack(spacing: 16) {
                HtmlFieldset {
                    Text("Résultats")
                } content: {
                    GeometryReader { proxy in
                        Divider()
                            .frame(width: proxy.size.width * 0.90)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(height: 1)
                    
                    Map(position: $cameraPosition) {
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
                    .mapControls {
                        MapCompass()
                    }
                    .onMapCameraChange { context in
                        currentCamera = context.camera
                    }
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
                    }
                }
            }
            .padding()
        }
        .padding(.top, -50)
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
        .onChange(of: locationManager.userLocation) { oldLocation, newLocation in
            if let userLoc = newLocation, !hasInitializedLocation {
                hasInitializedLocation = true
                Task {
                    await LocalisationUser(lat: userLoc.latitude, lon: userLoc.longitude)
                }
            }
        }
        .sheet(isPresented: $showMapSheet) {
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
    }
    
    private func zoom(factor: Double) {
        guard var camera = currentCamera else { return }
        camera.distance = min(max(camera.distance * factor, 200), 40_000_000)
        withAnimation(.easeInOut(duration: 0.3)) {
            cameraPosition = .camera(camera)
        }
    }
    
    private func LocalisationUser(lat: Double, lon: Double) async {
        isLoading = true
        defer { isLoading = false }
        do {
            if let fetchedVille = try await nominatim.getVilleParCoordonnees(lat: lat, lon: lon) {
                ville = fetchedVille
                form.villeName = fetchedVille.city
                form.dateDebut = Date()
                form.dateFin = Date()
                MajCamera()
            }
        } catch {
            print("Erreur chargement coordonnées : \(error)")
        }
    }
    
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
        
        var body: some View {
            VStack(spacing: 20) {
                Text("Appuyez longuement sur la carte pour choisir un lieu")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                
                mapView.clipShape(RoundedRectangle(cornerRadius: 12))
                
                Text("Sélectionné : \(selectedVille.city)").font(.headline)

                HStack(spacing: 12) {
                    Button("Annuler", role: .cancel) { dismiss() }.buttonStyle(.bordered)
                    Button("Valider") {
                        onValidate(selectedVille)
                        dismiss()
                    }.buttonStyle(.borderedProminent)
                    .disabled(!hasPicked || isLoading)
                }
            }.padding()
        }

        private var mapView: some View {
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    UserAnnotation()
                    Marker(selectedVille.city, coordinate: coordinate(of: selectedVille)).tint(.red)
                }
                .onMapCameraChange { context in currentCamera = context.camera }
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
    }
    
    private func Rechercher() {
        Task {
            isLoading = true
            defer { isLoading = false }
            do {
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

#Preview {
    FeuxForet()
}
