import Observation


@MainActor
@Observable
final class LienEnergie{
    var totalKWH: Double?
}

@MainActor
@Observable
final class VilleGlobal{
    var ville: Ville = Ville(lat: "47.902964", lon: "1.909251", city: "Orléans")
}


