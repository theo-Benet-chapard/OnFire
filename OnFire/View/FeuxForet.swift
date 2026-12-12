import SwiftUI
import MapKit
import CoreLocation

struct FeuxForet: View {
    @State private var viewModel: FeuxForetViewModel

    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans")) {
        _viewModel = State(initialValue: FeuxForetViewModel(ville: ville))
    }

    var body: some View {
        VStack {
            Text("Feux de Forêt par satellite")
                .font(.title)
                .bold()
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
            
            GeometryReader { proxy in
                Divider()
                    .frame(width: proxy.size.width * 0.90)
                    .frame(maxWidth: .infinity)
            }
            .frame(height: 1)
            
            VStack(spacing: 16) {
                HtmlFieldset {
                    Text("Rechercher")
                } content: {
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
                    .padding(.bottom, 5)
                    .padding(.top, 15)
                    
                    DatePicker("Début", selection: $viewModel.form.dateDebut, displayedComponents: .date)
                    DatePicker("Fin", selection: $viewModel.form.dateFin, displayedComponents: .date)

                    Button {
                        viewModel.rechercher()
                    } label: {
                        Text("Rechercher")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!viewModel.form.isValid)
                    .padding(.bottom, 5)
                }

                Text("Sélectionné: \(viewModel.ville.city)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.top)
            .sheet(isPresented: $viewModel.showKeyboardSheet) {
                LocKeyboardSheet { textEmpl in
                    viewModel.form.villeName = textEmpl
                }
            }
            .sheet(isPresented: $viewModel.showMapSheet) {
                LocMapSheet(ville: viewModel.ville, userLocation: viewModel.locationManager.userLocation) { newVille in
                    Task {
                        viewModel.isLoading = true
                        defer { viewModel.isLoading = false }
                        do {
                            viewModel.ville = newVille
                            viewModel.form.villeName = newVille.city
                            viewModel.majCamera()
                        } catch {
                            print("Erreur sheet carte : \(error)")
                        }
                    }
                }
            }
            
            HtmlFieldset {
                Text("Résultats")
            } content: {
                Map(position: $viewModel.cameraPosition) {
                    UserAnnotation()
                    
                    Marker(viewModel.ville.city, coordinate: CLLocationCoordinate2D(latitude: Double(viewModel.ville.lat) ?? 47.902964, longitude: Double(viewModel.ville.lon) ?? 1.909251))
                        .tint(.red)
                    
                    ForEach(viewModel.feux) { feu in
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
                    viewModel.currentCamera = context.camera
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
        .overlay {
            if viewModel.isLoading {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
            }
        }
        .onChange(of: viewModel.locationManager.userLocation) { oldLocation, newLocation in
            if let userLoc = newLocation, !viewModel.hasInitializedLocation {
                viewModel.hasInitializedLocation = true
                Task {
                    await viewModel.localisationUser(lat: userLoc.latitude, lon: userLoc.longitude)
                }
            }
        }
    }
}

// MARK: - Sheets (peuvent aussi être externalisées si besoin)
struct LocKeyboardSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    let onValidate: (String) -> Void

    private var canValidate: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Entrez une adresse").font(.headline)
            TextField("Ex : Orléans", text: $text)
                .textFieldStyle(.roundedBorder)
                .onSubmit(validate)

            HStack(spacing: 12) {
                Button("Annuler", role: .cancel) { dismiss() }.buttonStyle(.bordered)
                Button("Valider", action: validate).buttonStyle(.borderedProminent).disabled(!canValidate)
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
            
            MapReader { proxy in
                Map(position: $cameraPosition) {
                    UserAnnotation()
                    Marker(selectedVille.city, coordinate: CLLocationCoordinate2D(latitude: Double(selectedVille.lat) ?? 47.902964, longitude: Double(selectedVille.lon) ?? 1.909251))
                        .tint(.red)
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
            .clipShape(RoundedRectangle(cornerRadius: 12))
            
            Text("Sélectionné : \(selectedVille.city)").font(.headline)

            HStack(spacing: 12) {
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
}
