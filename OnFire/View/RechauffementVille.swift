import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts

enum Visuel: String, CaseIterable, Identifiable {
    case map = "carte", chart = "graphique"
    var id: Self { self }
    var icone: String {
        switch self {
            case .map: return "map.fill"
            case .chart: return "chart.bar.xaxis"
        }
    }
}

struct TempPoint: Identifiable {
    let year: Int
    let value: Double
    var id: Int { year }
}

struct GraphView: View {
    let temp: [(key: String, value: Double)]?
    @State private var showFullScreen = false

    private var data: [TempPoint] {
        let points = (temp ?? [])
            .compactMap { item -> TempPoint? in
                guard item.key.count >= 4,
                      let year = Int(item.key.prefix(4)),
                      (1900...2100).contains(year),
                      item.value.isFinite
                else { return nil }
                return TempPoint(year: year, value: item.value)
            }
            
            return Dictionary(grouping: points, by: \.year)
                .map { year, group in
                    TempPoint(year: year,
                              value: group.map(\.value).reduce(0, +) / Double(group.count))
            }
            .sorted {
                $0.year < $1.year
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Évolution des températures 1981 - 2025")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)

                if !data.isEmpty {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .accessibilityLabel(Text("symbole plein écran"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if data.isEmpty {
                Text("Aucune donnée chargée. Effectuez une recherche.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .frame(height: 180)
            } else {
                TemperatureChart(data: data)
                    .frame(height: 220)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        .padding(.horizontal)
        .contentShape(Rectangle())
        .onTapGesture {
            if !data.isEmpty { showFullScreen = true }
        }
        .fullScreenCover(isPresented: $showFullScreen) {
            FullScreenGraph(data: data)
        }
    }
}

struct TemperatureChart: View {
    let data: [TempPoint]

    private var xTicks: [String] {
        data.map(\.year).filter {
            $0 % 5 == 0
        }
        .map(String.init)
    }

    private var yTicks: [Double] {
        Array(stride(from: yDomain.lowerBound, through: yDomain.upperBound, by: 0.5))
    }

    private var average: Double {
        data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
    }

    private func barColor(for point: TempPoint) -> Color {
        if point.id == data.first?.id {
            return Color(.purple)
        } else if point.id == data.last?.id {
            return Color(.red)
        }
        return point.value > average ? Color.orange : Color.blue
    }

    private var yDomain: ClosedRange<Double> {
        let lo = data.map(\.value).min() ?? 0
        let hi = data.map(\.value).max() ?? 1
        return (floor(lo / 2) * 2)...(ceil(hi / 2) * 2)
    }

    var body: some View {
        Chart(data) { point in
            BarMark(
                x: .value("Année", String(point.year)),
                yStart: .value("Base", yDomain.lowerBound),
                yEnd: .value("Température", point.value)
            )
            .foregroundStyle(barColor(for: point))
            .cornerRadius(2)
        }
        .chartPlotStyle { plot in
            plot.clipped()
        }
        .chartXAxis {
            AxisMarks { value in
                if let year = value.as(String.self), xTicks.contains(year) {
                    AxisGridLine()
                    AxisValueLabel(orientation: .vertical)
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxis {
            AxisMarks(values: yTicks) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text("\(v.formatted(.number.precision(.fractionLength(1))))°")
                    }
                }
            }
        }
    }
}

struct FullScreenGraph: View {
    let data: [TempPoint]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TemperatureChart(data: data)
                .padding()
                .navigationTitle("Évolution des températures")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Fermer") {
                            dismiss()
                        }
                    }
                }
        }
    }
}

struct RechauffementVille: View {
    private let lon_def: Double = 1.909251
    private let lat_def: Double = 47.902964
    
    @State private var select: Visuel = .map
    @State private var isLoading = false
    
    @State private var ville: Ville
    @State private var searchText: String = ""
    private let nasa = NasaService()
    private let nominatim = NominatimService()
    @State private var dif: Double = 0.0
    
    @StateObject private var locationManager = Location()
    @State private var cameraPosition: MapCameraPosition
    @State private var currentCamera: MapCamera?
    
    @State private var temp: [(key: String, value: Double)]? = nil
    @State private var showKeyboardSheet = false
    @State private var showMapSheet = false
    @State private var selectedYear = 1981
    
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

    var body: some View {
        VStack {
            Text("De combien votre ville s'est-elle réchauffée ?")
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
                    Text("Emplacement")
                } content: {
                    HStack(spacing: 12) {
                        Button {
                            showKeyboardSheet = true
                        } label: {
                            Label("Clavier", systemImage: "keyboard")
                                .accessibilityLabel(Text("Clavier"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            showMapSheet = true
                        } label: {
                            Label("Carte", systemImage: "map")
                                .accessibilityLabel(Text("Carte"))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        
                        Button {
                            rechercherLoc()
                        } label: {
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

                Text("Sélectionné: \(ville.city)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .sheet(isPresented: $showKeyboardSheet) {
                LocKeyboardSheet { textEmpl in
                    searchText = textEmpl
                }
            }
            .sheet(isPresented: $showMapSheet) {
                LocMapSheet(ville: ville, userLocation: locationManager.userLocation) { newVille in
                    Task {
                        isLoading = true
                        defer { isLoading = false }
                        do {
                            ville = newVille
                            searchText = newVille.city
                            (temp, dif) = try await nasa.getRechauffementVille(ville: ville)
                            MajCamera()
                        } catch {
                            print("Erreur sheet carte : \(error)")
                        }
                    }
                }
            }
            
            HtmlFieldset {
                Text("Résultats")
            } content: {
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
                                    
                GeometryReader { proxy in
                    Divider()
                        .frame(width: proxy.size.width * 0.90)
                        .frame(maxWidth: .infinity)
                }
                .frame(height: 1)
                
                Text("A \(ville.city), il y a une différence de \(dif.formatted(.number.sign(strategy: .always()).precision(.fractionLength(2))))° depuis 1981")
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                                
                if select == .map {
                    GeometryReader { proxy in
                        Picker("SelectionAnneeCarte", selection: $selectedYear) {
                            ForEach(1981...2025, id: \.self) { year in
                                Text("Année \(year.formatted(.number.grouping(.never)))")
                                    .tag(year)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(width: proxy.size.width * 0.90)
                        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 15))
                        .shadow(color: .black.opacity(0.15), radius: 1, y: 0.5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(height: 44)
                } else {
                    GraphView(temp: temp)
                }
            }
            .padding()

            Spacer()
        }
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
        .task {
            await ChargerVille()
        }
    }
    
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
                }
                .overlay(alignment: .bottomTrailing) {
                    VStack(spacing: 0) {
                        Button { zoom(factor: 0.5) } label: {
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
    
    private func ChargerVille() async {
        isLoading = true
        defer { isLoading = false }
        do {
            (temp, dif) = try await nasa.getRechauffementVille(ville: ville)
        } catch {
            print("Erreur chargement initial NASA : \(error)")
        }
    }
    
    private func rechercherLoc() {
        Task {
            isLoading = true
            defer { isLoading = false }
            do {
                if let resultatVille = try await nominatim.getVille(ville: searchText) {
                    ville = resultatVille
                    (temp, dif) = try await nasa.getRechauffementVille(ville: ville)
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
