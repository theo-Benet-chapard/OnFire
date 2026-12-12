import SwiftUI
import MapKit
import CoreLocation
import Combine
import Charts

//============================================ GRAPHIQUE ============================================
//affichage du graphique des resultats


//===================================================================================================

//page principale
struct RendementToitSolaire: View {
    @State private var viewModel: RendementToitSolaireViewModel
    
    // Initialisation corrigée (toutes les propriétés sont initialisées avant d'utiliser des méthodes)
    init(ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans")) {
        _viewModel = State(initialValue: RendementToitSolaireViewModel(ville: ville))
    }
    
    var body: some View {
        
        ScrollView {
            
            VStack(spacing: 8) {
                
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
                    
                    Text("Prix de votre devis:")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 10)
                        
                    TextField("Le prix en euros", value: $viewModel.prixDevis, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                        .padding(.top, -10)
                            
                    Text("kWh autoconsommés:")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        
                    TextField("ex: 50", value: $viewModel.kwhConsommes, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                        .padding(.top, -10)
                            
                    Text("Kwh injectés:")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        
                    TextField("ex: 150", value: $viewModel.kwhInjectes, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.decimalPad)
                        .padding(.top, -10)
                                    
                    Button {
                                
                        viewModel.calculerRendement()
                        
                    } label: {
                        
                        Text("Calculer")
                            .frame(maxWidth: .infinity)
                            
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.bottom, 5)
                    
                }
                .padding(.horizontal)
                .padding(.top)
                
                /*
                //Fieldset "Resultats"
                HtmlFieldset{
                    
                    Text("Projections")
                    
                }content:{

                    

                        
                        //ProductionGraphView(data: mensuel)
                        
                        
                        Text("* Estimations pour un rendement de 20%")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            
                        Text("* Estimations pour des panneaux solaires posés a plat")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, -15)
                            
                        Text("* Les données sont tirées de l'API 'NASA FIRM'")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, -15)
                            .padding(.bottom, 3)
                        
                    
                    
                    
                }
                .padding(.horizontal)
                .padding(.bottom)
                */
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
}
