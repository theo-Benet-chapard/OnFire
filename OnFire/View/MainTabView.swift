import SwiftUI

enum AppTab: String, CaseIterable, Hashable{
	case home, production, rendement, feux
	
	var accessibility_lab: String{
		switch self{
			case .home: "Thermomètre avec horloge"
			case .production: "Soleil et brouillard"
			case .rendement: "Graphique qui fluctue"
			case .feux: "Flame"
		}		
	}
	
	var icon: String{
		switch self{
			case .home: "thermometer.variable.badge.clock"
			case .production: "sun.haze.fill"
			case .rendement: "chart.line.uptrend.xyaxis"
			case .feux: "flame.fill"
		}
	}	
}


struct MainTabView: View {
    @State private var selectedTab: AppTab = .home
    @State private var showMenu = false

	@State private var store = LienEnergie()
    @State private var storeVille = VilleGlobal()


    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HStack {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showMenu.toggle()
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.title2)
                            .bold()
                            .padding(.horizontal)
                            .padding(.top, 8)
                    }
                    Spacer()
                }
                
                ZStack {
                    RechauffementVille(storeD: storeVille).id(storeVille.ville.city).tabPage(selectedTab == .home)
                    ProductionEnergie(storeD: store,storeVille: storeVille).tabPage(selectedTab == .production)
                    RendementToitSolaire(storeD: store,storeVille: storeVille).tabPage(selectedTab == .rendement)
                    FeuxForet(storeD: storeVille).id(storeVille.ville.city).tabPage(selectedTab == .feux)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                
                NavBar(selectedTab: $selectedTab)
            }
            // Menu Hamburger avec les favories
            SideMenuView(isShowing: $showMenu, selectedVille: $storeVille.ville)
        }
    }
}


extension View {
    /// Keeps the page alive (state, map position, loaded data) but only shows it when selected.
    func tabPage(_ isVisible: Bool) -> some View {
        self
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
    }
}

struct NavBar: View{
	@Binding var selectedTab: AppTab
	
	var body: some View{
		HStack{
			ForEach(AppTab.allCases, id: \.self){ tab in
				Button{
					withAnimation(.spring(duration: 0.3)){
						selectedTab = tab
					}
				}
				label:{
					//si le tab selectionne est celui courant
					if tab == selectedTab{
						Image(systemName: tab.icon)
							.accessibilityLabel(Text(tab.accessibility_lab))
							.font(.title2)
							.foregroundStyle(.white)
							.frame(width: 50, height: 50)
							.background(Circle().fill(.red))
					}
					else{
						Image(systemName: tab.icon)
							.font(.title3)
							.foregroundStyle(.primary)
					}
				}
				.buttonStyle(.plain)
				.frame(maxWidth: .infinity)
			}
		}
		.padding(.top, 8)
		.padding(.bottom, -6)
		.padding(.horizontal)
		.background(.bar, ignoresSafeAreaEdges: .bottom)
	}	
}
