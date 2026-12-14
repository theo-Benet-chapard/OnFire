import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts

//============================================ GRAPHIQUE ============================================
//affichage du graphique des resultats

struct GainsGraphView: View{
	
    let data: [GainPoint]
	
    let cout: Double
	
	let retour: Double?
	
    @State private var showFullScreen = false

    var body: some View{
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Gains cumulés comparés au coût (€)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .accessibilityLabel(Text("symbole plein écran"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            GainsChart(data: data, cout: cout, retour: retour)
                .frame(height: 220)
        }
        .padding()
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
        .contentShape(Rectangle())
        .onTapGesture { showFullScreen = true }
        .fullScreenCover(isPresented: $showFullScreen) {
            FullScreenChart(titre: "Gains cumulés") {
                GainsChart(data: data, cout: cout, retour: retour)
            }
        }
    }
}

struct GainsChart: View {
    let data: [GainPoint]
    let cout: Double
    let retour: Double?

    // regular labels, minus those too close to the payback label
    private var graduations: [Double] {
        [0.0, 5, 10, 15, 20, 25].filter { valeur in
            guard let retour else { return true }
            return abs(valeur - retour) > 2
        }
    }

    var body: some View {
        Chart {
            ForEach(data) { point in
                LineMark(
                    x: .value("Année", Double(point.annee)),
                    y: .value("Gains", point.cumul)
                )
                .foregroundStyle(.green)
            }
            RuleMark(y: .value("Coût", cout))
                .foregroundStyle(.red)
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [5]))
                .annotation(position: .top, alignment: .leading) {
                    Text("Coût du devis")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
			if let retour {
				RuleMark(x: .value("Retour", retour))
					.foregroundStyle(.blue)
					.lineStyle(StrokeStyle(lineWidth: 2, dash: [5]))
					.annotation(position: .top,
								overflowResolution: .init(x: .fit(to: .chart))) {
						Text("\(retour.formatted(.number.precision(.fractionLength(1)))) ans")
							.font(.caption)
							.bold()
							.foregroundStyle(.blue)
					}
			}
        }
        .chartXScale(domain: 0.0...25.0)
        .chartXAxis {
			AxisMarks(values: [0.0, 5, 10, 15, 20, 25])
		}
        .chartXAxisLabel("Années")
        .chartYAxisLabel("€", position: .top, alignment: .leading)
    }
}

//on reutilise FullScreenChart

//===================================================================================================

//page principale
struct RendementToitSolaire: View {
    @State private var vm_RendTS: RendementToitSolaireViewModel
    
	@State private var showResults: Bool = false
	
    // Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans"), storeD: LienEnergie) {
        _vm_RendTS = State(initialValue: RendementToitSolaireViewModel(ville: ville, stored: storeD))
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
                GeometryReader { proxy in
                    Divider()
                        .frame(width: proxy.size.width * 0.90)
                        .frame(maxWidth: .infinity)
                }
                .frame(height: 1)
                
                //Fieldset "Vos Informations"
                //user clique sur 1 des 2 boutons pour la localisation
                    
                HtmlFieldset {
                    
                    Text("Vos Informations")
                    
                } content: {
                    
					
					VStack(alignment: .leading, spacing: 4){
						
						//prix moy constate en 2026 ~ 2500 euros / kWc
						//~ 7500 euros pour installation complete de 3 kWc
						Text("Prix de votre devis:")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.padding(.top, 15)
						
						TextField("Le prix en euros", text: $vm_RendTS.prixDevisInput)
							.textFieldStyle(.roundedBorder)
							.keyboardType(.decimalPad)
						
						Text("kWh simulés précédemment:")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.padding(.top, 10)
							
						TextField("nb kWh calculés", value: $vm_RendTS.kWhSimul, format: .number)
							.textFieldStyle(.roundedBorder)
							.keyboardType(.decimalPad)
							.onChange(of: vm_RendTS.totalKWH, initial: true) { _, total in
								if let total {
									vm_RendTS.kWhSimul = Int(total)
								}
							}							
							
                    }
					.padding(.top, -5)
							
					HStack(alignment: .top, spacing: 4){
							
						VStack(alignment: .leading, spacing: 4){ 

							Text("kWh autoconsommés:")
								.font(.footnote)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)								
								
							TextField("ex: 50", value: $vm_RendTS.kwhConsommes, format: .number)
								.textFieldStyle(.roundedBorder)
								.keyboardType(.decimalPad)
									
						}
						
						VStack(alignment: .leading, spacing: 4){
						
							 Text("Kwh injectés:")
								.font(.footnote)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
								
							TextField("ex: 150", value: $vm_RendTS.kwhInjectes, format: .number)
								.textFieldStyle(.roundedBorder)
								.keyboardType(.decimalPad)
								
						}
						
					}
					
					//HC HP
					HStack(alignment: .top, spacing: 4){
							
						VStack(alignment: .leading, spacing: 4){ 

							Text("% d'heures creuses:")
								.font(.footnote)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)								
								
							TextField("% HC", value: $vm_RendTS.pourcHC, format: .number)
								.textFieldStyle(.roundedBorder)
								.keyboardType(.decimalPad)
									
						}
						
						VStack(alignment: .leading, spacing: 4){
						
							 Text("% d'heures pleines:")
								.font(.footnote)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
								
							TextField("% HP", value: $vm_RendTS.pourcHP, format: .number)
								.textFieldStyle(.roundedBorder)
								.keyboardType(.decimalPad)
								
						}
						
					}
                                    
                    Button{
                                
                        vm_RendTS.calculerRendement()
						showResults = true
						                        
                    }label:{
                        
                        Text("Calculer")
                            .frame(maxWidth: .infinity)
                            
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.bottom, 5)
					.disabled(vm_RendTS.pourcHC > 1.0 || vm_RendTS.pourcHP > 1.0 || ( vm_RendTS.pourcHC + vm_RendTS.pourcHP > 1.0 ) ||
							vm_RendTS.kWhSimul != Int(vm_RendTS.kwhConsommes + vm_RendTS.kwhInjectes) || vm_RendTS.prixDevisInput.count == 0 || 
							( vm_RendTS.pourcHC + vm_RendTS.pourcHP ) <  1.0)
                    
                }
                .padding(.horizontal)
                .padding(.top)
				.padding(.bottom, 10)
                
				if showResults{
                
					//Fieldset "Resultats"
					HtmlFieldset{
						
						Text("Projections")
						
					}content:{
							
							//ProductionGraphView(data: mensuel)
							
							VStack(alignment: .leading, spacing: 8){
								
								Text("Économisé par autoconsommation: ~ \(vm_RendTS.economies_conso.formatted(.number.precision(.fractionLength(2))))€ par an")
									.multilineTextAlignment(.leading)
									.foregroundStyle(.primary)
									
								Text("Revenus de l'injection: ~ \(vm_RendTS.revenusInjection.formatted(.number.precision(.fractionLength(2))))€ par an")
									.multilineTextAlignment(.leading)
									.foregroundStyle(.primary)
								
								Text("Temps de retour: ~ \(vm_RendTS.temps_retour.formatted(.number.precision(.fractionLength(1)))) \(vm_RendTS.temps_retour == 1 ? "an" : "ans")")
									.multilineTextAlignment(.leading)
									.foregroundStyle(.primary)
								
							}
							.padding(.top, 15)
							
							GainsGraphView(data: vm_RendTS.gainsCumules, cout: vm_RendTS.prixDevis, retour: vm_RendTS.temps_retour)							
							
							VStack(alignment: .leading, spacing: 6){
								
								Text("* Pour une puissance entre 9 et 100 kWc, le tarif de vente est fixé à 0.011€/kWh HT ( + 2% / an ) 'https://dualsun.com/guides/autoconsommation/tarif-rachat-photovoltaique/'")
									.font(.footnote)
									.foregroundStyle(.secondary)
									
								Text("* Informations pour de l'autoconsommation AVEC vente du surplus")
									.font(.footnote)
									.foregroundStyle(.secondary)
									//.padding(.top, -15)
									
								Text("* Calculs fait sur la base d'une consommation moyenne de 30% d'heures creuse et 70% d'heures pleines")
									.font(.footnote)
									.foregroundStyle(.secondary)
									//.padding(.top, -15)	
								
								Text("* Calculs fait pour un prix à l'achat de 0.214€ ( heures pleines ) et 0.159€ ( heures creuses ). Source: data.gouv.fr/datasets")
									.font(.footnote)
									.foregroundStyle(.secondary)
									//.padding(.top, -15)
								
								Text("* Plafonnement à 1600 kWh/kWc par an en rachat, soit un plafond de  160 000 Kwh ( 100 Kwc * 1600 kWh ) 'https://dualsun.com/guides/autoconsommation/tarif-rachat-photovoltaique/'")
									.font(.footnote)
									.foregroundStyle(.secondary)
									//.padding(.top, -15)
									.padding(.bottom, 3)            
									
							}
							
					}
					.padding(.horizontal)
					.padding(.bottom)
                
				}
				
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay{
            if vm_RendTS.isLoading {
                Color.black.opacity(0.3).ignoresSafeArea()
                ProgressView("Chargement...")
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(12)
            }
        }
    }
}
