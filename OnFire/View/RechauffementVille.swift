import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts
import SwiftData

// Choisir entre la Map ou le Graphic
enum Visuel: String, CaseIterable, Identifiable {
    case card = "calendrier", chart = "graphique"
    
    var id: Self { self }
    
    var icone: String{
        switch self{
            case .card: return "calendar"
            case .chart: return "chart.bar.xaxis"
        }
    }
}

//============================================ GRAPHIQUE ============================================
//affichage du graphique des resultats

struct TempPoint: Identifiable{
    let year: Int
    let value: Double
    var id: Int { year }
}

//card affichee sur la page
struct GraphView: View{
    let temp: [(key: String, value: Double)]?

    @State private var showFullScreen = false

    private var data: [TempPoint]{
        let points = (temp ?? [])
            .compactMap{ item -> TempPoint? in
                guard item.key.count >= 4,
                      let year = Int(item.key.prefix(4)),
                      (1900...2100).contains(year),
                      item.value.isFinite
                else{ return nil }
                return TempPoint(year: year, value: item.value)
            }
            
            // one point per year (average if there are several)
            return Dictionary(grouping: points, by: \.year)
                .map { year, group in
                    TempPoint(year: year,
                              value: group.map(\.value).reduce(0, +) / Double(group.count))
            }
            .sorted{
                $0.year < $1.year
            }
    }

    var body: some View{
        
        VStack(alignment: .leading, spacing: 16){
            
            HStack{
                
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

            if data.isEmpty{
                Text("Aucune donnée chargée. Effectuez une recherche.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .frame(height: 180)
            }else{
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
        .onTapGesture{
            if !data.isEmpty { showFullScreen = true }
        }
        .fullScreenCover(isPresented: $showFullScreen){
            FullScreenGraph(data: data)
        }
    }
}

//le graphique en lui meme
struct TemperatureChart: View{
    
    let data: [TempPoint]

    // one label every 5 years (as strings, to match the category axis)
    private var xTicks: [String]{
        data.map(\.year).filter{
            $0 % 5 == 0
        }
        .map(String.init)
    }

    private var yTicks: [Double] {
        Array(stride(from: yDomain.lowerBound, through: yDomain.upperBound, by: 0.5))
    }

    private var average: Double{
        data.isEmpty ? 0 : data.map(\.value).reduce(0, +) / Double(data.count)
    }

    private func barColor(for point: TempPoint) -> Color {
        if point.id == data.first?.id{
            return Color(.purple)
        }else if point.id == data.last?.id{
            return Color(.red)
        }
        return point.value > average ? Color.orange : Color.blue
    }

    // Y range rounded to multiples of 2 (e.g. 9.1...13.0 becomes 8...14)
    private var yDomain: ClosedRange<Double> {
        let lo = data.map(\.value).min() ?? 0
        let hi = data.map(\.value).max() ?? 1
        return (floor(lo / 2) * 2)...(ceil(hi / 2) * 2)
    }

    var body: some View{
        
        Chart(data){ point in
        
            BarMark(
                x: .value("Année", String(point.year)),
                yStart: .value("Base", yDomain.lowerBound),
                yEnd: .value("Température", point.value)
            )
            .foregroundStyle(barColor(for: point))
            .cornerRadius(2)
        }
        .chartPlotStyle{ plot in
                    plot.clipped()
        }
        .chartXAxis{
            AxisMarks{ value in
                if let year = value.as(String.self), xTicks.contains(year){
                    AxisGridLine()
                    AxisValueLabel(orientation: .vertical)
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxis{
            AxisMarks(values: yTicks){ value in
                AxisGridLine()
                AxisValueLabel{
                    if let v = value.as(Double.self){
                        Text("\(v.formatted(.number.precision(.fractionLength(1))))°")
                    }
                }
            }
        }
        
    }
    
}

//affichage plein ecran
struct FullScreenGraph: View{
    
    let data: [TempPoint]
    
    @Environment(\.dismiss) private var dismiss

    var body: some View{
        
        NavigationStack{
            
            TemperatureChart(data: data)
                .padding()
                .navigationTitle("Évolution des températures")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar{
                    
                    ToolbarItem(placement: .topBarTrailing){
                        
                        Button("Fermer"){
                            dismiss()
                        }
                    }
                }
        }
    }
}

//===================================================================================================

// Page principale
struct RechauffementVille: View{
    @State private var vm_rechauff: RechauffementViewModel
    
    // Variable pour les favoris
    @Environment(\.modelContext) private var context
    @Query private var favoris: [VilleFavorite]

    // Définition des 3 colonnes pour la grille de cartes
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
    
    init(storeD: VilleGlobal) {
        _vm_rechauff = State(initialValue: RechauffementViewModel(storeD: storeD))
    }

    var body: some View{
        
        ScrollView{
        
            VStack{
        
                //titre de la fonctionnalite
                Text("Réchauffement de votre ville")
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
                
                //Fieldset "Emplacement"
                VStack(spacing: 16){
                    
                    HtmlFieldset{
                        Text("Emplacement")
                            .foregroundStyle(.secondary)
                    }content:{
                        HStack(spacing: 12){
                            Button{
                                vm_rechauff.showKeyboardSheet = true
                            }label:{
                                Label("Clavier", systemImage: "keyboard")
                                    .accessibilityLabel(Text("Clavier"))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)

                            Button{
                                vm_rechauff.showMapSheet = true
                            }label:{
                                Label("Carte", systemImage: "map")
                                    .accessibilityLabel(Text("Carte"))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding(.bottom, 5)
                        .padding(.top, 15)
                    }

                    HStack{
                        Button{
                            if let favori = favoris.first(where: {$0.city == vm_rechauff.store.ville.city}){
                                context.delete(favori)
                            }else{
                                let nouveauFavori = VilleFavorite(city: vm_rechauff.store.ville.city, lat: vm_rechauff.store.ville.lat, lon: vm_rechauff.store.ville.lon)
                                context.insert(nouveauFavori)
                            }
                        }label:{
                            let estFavori = favoris.contains(where: { $0.city == vm_rechauff.store.ville.city })
                            Image(systemName: estFavori ? "star.fill" : "star")
                                .accessibilityLabel(Text("Étoile"))
                                .foregroundStyle(estFavori ? .yellow : .gray)
                                .font(.title3)
                        }
                        
                        Text("Sélectionné: \(vm_rechauff.store.ville.city)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                .sheet(isPresented: $vm_rechauff.showListSheet) {
                    LocListSheet(vm_rechauff: vm_rechauff) { villeChoisie in
                        Task {
                            vm_rechauff.selectedVille(newVille: villeChoisie)
                        }
                    }
                }
                //sheet 1: celle pour le clavier
                .sheet(isPresented: $vm_rechauff.showKeyboardSheet){
                    LocKeyboardSheet{ textEmpl in
                        vm_rechauff.searchText = textEmpl
                        vm_rechauff.villeDispo()
                    }
                }
                //sheet 2: celle pour la map
                .sheet(isPresented: $vm_rechauff.showMapSheet){
                    LocMapSheet(ville: vm_rechauff.store.ville, userLocation: vm_rechauff.locationManager.userLocation) { newVille in
                        Task{
                            vm_rechauff.isLoading = true
                            defer { vm_rechauff.isLoading = false }
                            do {
                                await vm_rechauff.localisation(lat: Double(newVille.lat) ?? 47.902964,lon: Double(newVille.lon) ?? 1.909251)
                            }
                        }
                    }
                }
                
                //Fieldset "Resultats"
                HtmlFieldset{
                    Text("Résultats")
                        .foregroundStyle(.secondary)
                }content:{
                    
                    //choix mode affichage resultat
                    Picker("Niveau", selection: $vm_rechauff.select){
                        ForEach(Visuel.allCases){ visuel in
                            Image(systemName: visuel.icone)
                                .accessibilityLabel(Text(visuel.rawValue))
                                .font(.system(size: 16, weight: .medium))
                                .tag(visuel)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.top, 16)
                                        
                    GeometryReader{ proxy in
                        Divider()
                            .frame(width: proxy.size.width * 0.90)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(height: 1)
                            
                    if let phrase = vm_rechauff.phraseRechauffement {
                        Text(phrase)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.primary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                    }

                    GeometryReader{ proxy in
                        Divider()
                            .frame(width: proxy.size.width * 0.90)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(height: 1)
                            
                    //affichage carte/graphique
                    if vm_rechauff.select == .card{

                        GeometryReader { proxy in
                            Picker("SelectionAnneeCarte", selection: $vm_rechauff.selectedYear) {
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
                        
                        VStack(alignment: .center, spacing: 4){
                            
                            if let annee_selec = vm_rechauff.temp?.first(where: {
                                $0.key.hasPrefix(String(vm_rechauff.selectedYear))
                            }) {
                                Text("Température moyenne en \(String(vm_rechauff.selectedYear)): \(annee_selec.value.formatted(.number.precision(.fractionLength(1)))) °C")
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity)
                            }
                            
                            if let annee1981 = vm_rechauff.temp?.first {
                                Text("Température moyenne en 1981 : \(annee1981.value.formatted(.number.precision(.fractionLength(1)))) °C")
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(nil)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity)
                            }
                            
                        }
                        
                        if let ecart = vm_rechauff.ecartAnnee {
                            Text("À \(vm_rechauff.store.ville.city), l'écart entre 1981 et \(String(vm_rechauff.selectedYear)) est de \(ecart.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)))) °C")
                                .foregroundStyle(ecart > 0 ? .red : .blue)
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity)
                        }

                        // Grille de cartes sur 3 colonnes directement à partir de vm_rechauff.temp
                        if let tempList = vm_rechauff.temp, !tempList.isEmpty {
                            LazyVGrid(columns: columns, spacing: 10) {
                                ForEach(tempList, id: \.key) { item in
                                    let anneeTexte = String(item.key.prefix(4))
                                    let estSelectionnee = anneeTexte == String(vm_rechauff.selectedYear)
                                    
                                    VStack(spacing: 6) {
                                        Text(anneeTexte)
                                            .font(.caption)
                                            .fontWeight(.semibold)
                                            .foregroundStyle(.secondary)
                                        
                                        Text("\(item.value.formatted(.number.precision(.fractionLength(1)))) °C")
                                            .font(.subheadline)
                                            .fontWeight(.bold)
                                            .foregroundStyle(.primary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(estSelectionnee ? Color.accentColor.opacity(0.15) : Color(.secondarySystemBackground))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(estSelectionnee ? Color.accentColor : Color.clear, lineWidth: 1.5)
                                    )
                                    .onTapGesture {
                                        if let anneeInt = Int(anneeTexte) {
                                            vm_rechauff.selectedYear = anneeInt
                                        }
                                    }
                                }
                            }
                            .padding(.top, 8)
                        }
                        
                    }else{

                        Text("A \(vm_rechauff.store.ville.city), il y a une différence de \(vm_rechauff.dif.formatted(.number.sign(strategy: .always()).precision(.fractionLength(2))))° depuis 1981")
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.primary)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)

                        GraphView(temp: vm_rechauff.temp)

                    }
                    
                    Text("* Comparer deux moyennes sur dix ans limite l'effet des années exceptionnelles.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        
                    Text("* Les données sont tirées de l'API 'NASA POWER'")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 3)
                        .padding(.top, -15)
                    
                }
                .padding()
                .padding(.top, -30)

                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay{
            if vm_rechauff.isLoading{
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
            }
        }
        .onChange(of: vm_rechauff.locationManager.userLocation, initial: true) { _, newLocation in

            if let userLoc = newLocation, !vm_rechauff.hasInitializedLocation {
                    vm_rechauff.hasInitializedLocation = true
                    Task {
                        await vm_rechauff.localisation(lat: userLoc.latitude, lon: userLoc.longitude)
                    }
                }
            }
    }
    
    //============================================ SHEETS ============================================
    
    struct LocListSheet: View {
        @Environment(\.dismiss) private var dismiss
        @Bindable var vm_rechauff: RechauffementViewModel

        let onSelect: (Ville) -> Void

        var body: some View {
            NavigationStack {
                VStack {
                    if vm_rechauff.villesDisponibles.isEmpty {
                        ContentUnavailableView(
                            "Aucun résultat",
                            systemImage: "magnifyingglass",
                            description: Text("Essayez de modifier votre recherche.")
                        )
                    } else {
                        List(vm_rechauff.villesDisponibles, id: \.city) { ville in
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
        @State private var text = ""

        let onValidate: (String) -> Void

        private var canValidate: Bool{
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        var body: some View{
            VStack(spacing: 20){
                Text("Entrez une adresse")
                    .font(.headline)

                TextField("Ex : Orléans", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.done)
                    .onSubmit(validate)

                HStack(spacing: 12){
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
        
        private func coordinate(of ville: Ville) -> CLLocationCoordinate2D {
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
