import SwiftUI
import SwiftData

struct SideMenuView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \VilleFavorite.city) private var favoris: [VilleFavorite]
    
    @Binding var isShowing: Bool
    @Binding var selectedVille: Ville
    
    var body: some View {
        ZStack(alignment: .leading) {
            if isShowing {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            isShowing = false
                        }
                    }
                
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                        Text("Mes Favoris")
                            .font(.title2)
                            .bold()
                        Spacer()
                        Button {
                            withAnimation { isShowing = false }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    
                    if favoris.isEmpty {
                        VStack(spacing: 12) {
                            Spacer()
                            Image(systemName: "mappin.slash")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("Aucun lieu favori")
                                .font(.headline)
                            Text("Ajoutez une ville depuis l'écran principal avec l'étoile.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        List {
                            ForEach(favoris) { fav in
                                HStack {
                                    Button {
                                        selectedVille = Ville(lat: fav.lat, lon: fav.lon, city: fav.city)
                                        withAnimation { isShowing = false }
                                    } label: {
                                        VStack(alignment: .leading) {
                                            Text(fav.city)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            Text("Lat: \(fav.lat), Lon: \(fav.lon)")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    
                                    Spacer()
                                    
                                    Button(role: .destructive) {
                                        context.delete(fav)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(.red)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                            .onDelete(perform: supprimerFavori)
                        }
                        .listStyle(.plain)
                    }
                }
                .frame(width: 280)
                .background(Color(.systemBackground))
                .transition(.move(edge: .leading))
            }
        }
    }
    
    private func supprimerFavori(at offsets: IndexSet) {
        for index in offsets {
            context.delete(favoris[index])
        }
    }
}
