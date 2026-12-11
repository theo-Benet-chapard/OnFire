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

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("", systemImage: "thermometer.variable.badge.clock", value: .home) {
                RechauffementVille()
            }
			Tab("", systemImage: "sun.haze.fill", value: .production) {
                ProductionEnergie()
            }
			Tab("", systemImage: "chart.line.uptrend.xyaxis", value: .rendement) {
                RendementToitSolaire()
            }
			Tab("", systemImage: "flame.fill", value: .feux) {
                FeuxForet()
            }
        }
		.toolbarVisibility(.hidden, for: .tabBar)
		.safeAreaInset(edge: .bottom){
			NavBar(selectedTab: $selectedTab)
		}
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
		.background(.bar)
	}	
}