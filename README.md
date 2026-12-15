# OnFire

Produit par Théo Benet-Chapard & Allan Thomas.

Voici notre application Swift. Sur cette app, vous pourrez voir de combien votre ville s'est réchauffée depuis 1981. Combien votre toit produirait-il d'énergie s'il comptait des panneaux solaires et leur rendement. Et enfin les différents feux de forêt par satellite.

---

## Sommaire

- [Lancer l'application](#lancer-lapplication)
- [Clé API NASA FIRMS](#clé-api-nasa-firms-map_key)
- [APIs et sources de données](#apis-et-sources-de-données)
- [Fonctionnalité 1 : réchauffement de la ville](#fonctionnalité-1--réchauffement-de-la-ville)
- [Fonctionnalité 2 : production solaire](#fonctionnalité-2--production-solaire)
- [Fonctionnalité 3 : rendement / retour sur investissement](#fonctionnalité-3--rendement--retour-sur-investissement)
- [Fonctionnalité 4 : feux de forêt par satellite](#fonctionnalité-4--feux-de-forêt-par-satellite)
- [Architecture du projet](#architecture-du-projet)

---

## Lancer l'application

### Prérequis

- Un Mac avec Xcode installé.
- Un simulateur iOS ou un appareil iOS (le projet cible aussi macOS ; `SUPPORTED_PLATFORMS` inclut `iphoneos`, `iphonesimulator`, `macosx` et `xros`).
- Une clé API NASA FIRMS gratuite pour la fonctionnalité 4 (voir la section suivante).

### Étapes

1. Cloner le dépôt et se placer dans le dossier du projet :

   ```bash
   git clone <url-du-depot>
   cd OnFire
   ```

2. Ouvrir le projet dans Xcode :

   ```bash
   open OnFire.xcodeproj
   ```

3. Fournir la clé NASA FIRMS (voir [Clé API NASA FIRMS](#clé-api-nasa-firms-map_key)).

4. Choisir la cible/schéma `OnFire` et une destination (simulateur iPhone, appareil connecté, ou « My Mac »).

5. Lancer l'application avec **Run** (`⌘R`).

En ligne de commande :

```bash
xcodebuild -project OnFire.xcodeproj -scheme OnFire \
  -destination 'platform=iOS Simulator,name=iPhone 16' build
```

> Au premier lancement, l'application demande l'autorisation d'accéder à la position pour pouvoir proposer un lieu par défaut.

---

## Clé API NASA FIRMS (MAP_KEY)

La fonctionnalité 4 (feux de forêt) interroge l'API NASA FIRMS, qui exige une clé gratuite (`MAP_KEY`). Pour l'obtenir :

1. Renseigner une adresse e-mail sur la page officielle : <https://firms.modaps.eosdis.nasa.gov/api/map_key/>
2. Récupérer la clé reçue par e-mail.

L'application lit la clé depuis `Info.plist` (clé `NASA_MAP_KEY`), elle-même alimentée par la variable de build `NASA_MAP_KEY` déclarée dans `OnFire/env.xcconfig` :

```text
NASA_MAP_KEY = votre_cle_ici
```

Pour fournir votre propre clé, au choix :

- modifier `OnFire/env.xcconfig` et remplacer la valeur de `NASA_MAP_KEY` ;
- ou renseigner la variable `NASA_MAP_KEY` dans les *Build Settings* de la cible `OnFire` dans Xcode ;
- ou la passer à la compilation :

  ```bash
  xcodebuild -project OnFire.xcodeproj -scheme OnFire \
    NASA_MAP_KEY=votre_cle_ici build
  ```

> Ne committez pas de clé personnelle dans le dépôt Git.

---

## APIs et sources de données

| Usage | API / source | Endpoint ou documentation | Format | Clé |
|---|---|---|---|---|
| Géocodage (adresse ↔ coordonnées) | Nominatim (OpenStreetMap) | <https://nominatim.openstreetmap.org/> · <https://operations.osmfoundation.org/policies/nominatim/> | JSON | Non |
| Températures annuelles (fonctionnalité 1) | NASA POWER — API `point`, temporalité `monthly`, paramètre `T2M` | <https://power.larc.nasa.gov/docs/services/api/> | JSON | Non |
| Ensoleillement (fonctionnalité 2) | NASA POWER — API `point`, temporalité `climatology`, paramètre `ALLSKY_SFC_SW_DWN` | <https://power.larc.nasa.gov/docs/services/api/> | JSON | Non |
| Feux actifs (fonctionnalité 4) | NASA FIRMS — API `area`, produit `VIIRS_SNPP_SP` | <https://firms.modaps.eosdis.nasa.gov/api/area/> | CSV | Oui (`MAP_KEY`) |
| Cartes | Apple MapKit | Framework iOS/macOS | — | Non |
| Position de l'appareil | CoreLocation | Framework iOS/macOS | — | Non |

### Valeurs de référence (prix de l'électricité et tarif de rachat)

Les prix utilisés dans les calculs de la fonctionnalité 3 sont des constantes de référence dans le code (ils ne sont pas récupérés dynamiquement au lancement) :

- prix des kWh heures creuses / heures pleines : 0,159 € et 0,214 € — source : [historique des tarifs réglementés de vente (data.gouv.fr)](https://www.data.gouv.fr/datasets/historique-des-tarifs-reglementes-de-vente-delectricite-pour-les-consommateurs-residentiels?resource_id=f7303b3a-93c7-4242-813d-84919034c416) ;
- tarif de rachat de l'électricité injectée : 0,011 €/kWh — source : [dualsun — tarif de rachat photovoltaïque](https://dualsun.com/guides/autoconsommation/tarif-rachat-photovoltaique/).

---

## Fonctionnalité 1 : réchauffement de la ville

L'application interroge l'API NASA POWER (temporalité `monthly`, paramètre `T2M`, de 1981 à l'année sélectionnée) pour le lieu choisi, puis affiche la température moyenne annuelle de chaque année sous forme de cartes ou de graphique.

- La réponse « de combien ? » est l'écart entre la moyenne des 10 premières années et la moyenne des 10 dernières années de la série.
- Un écart année par année (année sélectionnée par rapport à 1981) est également calculable.
- Les valeurs manquantes (`-999`) sont ignorées.

### Hypothèses et limites

- `T2M` est la température moyenne à 2 m du sol ; les valeurs utilisées sont les moyennes annuelles renvoyées par la temporalité `monthly` (`AAAAMM`, y compris la moyenne annuelle `AAAA13`).
- La série démarre en 1981 ; la dernière année disponible dépend des données renvoyées par l'API.
- Il s'agit d'une moyenne sur la maille du modèle NASA POWER au point demandé, pas d'une mesure de station météorologique.

---

## Fonctionnalité 2 : production solaire

Concernant la fonctionnalité 2:

- l'utilisateur peut choisir de rentrer la taille de son installation en m2 ou kWc.
- en fonction de l'input, l'application calcule une approximation de la production:
  - le nombre de kWh/an
  - le nombre de kWh/mois
  - donne un graphique des productions mensuelles estimées pour 1 an

### Source des données:

- API NASA POWER, endpoint "climatology" (moyennes sur plusieurs années, pas une année précise).
- paramètre demandé: ALLSKY_SFC_SW_DWN (rayonnement solaire reçu au sol par ciel réel, nuages inclus).
- la requête utilise la latitude et la longitude du lieu choisi.
- l'API renvoie, pour chaque mois (JAN à DEC, plus une moyenne annuelle ANN), l'ensoleillement moyen en kWh/m²/jour. La valeur -999 signifie que la donnée est manquante => on ignore le mois conserné.

### Formules:

**1) facteur d'installation:**

- si l'utilisateur donne une surface:  facteur = surface (m²) × rendement du module (0,20)
- si l'utilisateur donne une puissance: facteur = puissance (kWc)
- (1 kWc correspond à une puissance de 1 kW pour un ensoleillement de 1 kW/m², conditions standard STC)

**2) production d'un mois:**

```text
kWh_mois = ensoleillement (kWh/m²/jour) × nombre de jours du mois × facteur × facteur de performance (0,75)
```

**3) production annuelle:**

```text
kWh_an = somme des 12 valeurs mensuelles
```

**4) moyenne mensuelle affichée:**

```text
kWh/mois = kWh_an / 12
```

**exemple: installation de 3 kWc, juillet avec 5 kWh/m²/jour**

```text
5 × 31 × 3 × 0,75 = 348,75 kWh produits en juillet
```

### Hypothèses et limites:

- rendement d'un module: 20 % (utilisé seulement quand la taille est donnée en m²).
- facteur de performance: 0,75. Regroupe les pertes réelles (chaleur, onduleur, câbles, saleté, ombres...).
- les panneaux sont supposés à plat (sans inclinaison ni orientation optimisée), car l'API fournit le rayonnement reçu sur une surface horizontale. Une installation bien orientée et inclinée produirait donc en général un peu plus.
- février est compté avec 28 jours (pas d'année bissextile).
- il s'agit d'une estimation moyenne, la production réelle varie d'une année à l'autre selon la météo.

---

## Fonctionnalité 3 : rendement / retour sur investissement

Concernant la fonctionnalité 3:

- après avoir estimé la production de son installation grâce à la fonctionnalité 2, celle-ci transmet le total annuel estimé (kWh/an) à la fonctionnalité 3, grâce à une instance de "LienEnergie", une petite classe qui a pour seul attribut ce total. On donne la même instance aux fonctionnalités 2 et 3: la valeur est donc accessible par les deux.
- L'utilisateur peut cependant modifier cette valeur via l'interface.
- Il renseigne également:
  - le prix de son devis (€)
  - la part de kWh autoconsommés
  - la part de kWh injectés dans le réseau
  - le % d'heures creuses et le % d'heures pleines (pré-renseignés à 30 % et 70 %)
- L'application calcule ensuite:
  - le montant économisé par an grâce à l'autoconsommation
  - les revenus annuels de l'injection (*1)
  - le temps de retour sur investissement, en années
  - un graphique des gains cumulés comparés au coût du devis, avec une ligne verticale au moment du retour

### Formules:

**1) répartition de la consommation:**

```text
kWh_HC = kWh_autoconsommés × % heures creuses
kWh_HP = kWh_autoconsommés × % heures pleines
```

**2) économies par an (ce que l'utilisateur n'a pas eu à acheter au réseau):**

```text
économies = kWh_HC × prix_HC + kWh_HP × prix_HP
```

**3) revenus de l'injection par an:**

```text
revenus = kWh_injectés × tarif_de_rachat
```

**4) gain annuel:**

```text
gain = économies + revenus
```

**5) temps de retour (années):**

```text
temps_retour = prix_du_devis / gain
```

**6) gains cumulés à l'année n:**

```text
cumul(n) = gain × n   (cumul(0) = 0)
```

le graphique trace cumul(n) de 0 à 25 ans. Le temps de retour est le moment où cette courbe croise la ligne horizontale du coût du devis (interpolation linéaire entre deux années). Si le devis n'est pas amorti en 25 ans, la ligne verticale n'est pas affichée.

**exemple: devis de 7500 €, 2830 kWh autoconsommés, 0 kWh injectés, 30 % HC / 70 % HP**

```text
kWh_HC = 849 kWh, kWh_HP = 1981 kWh
économies = 849 × 0,159 + 1981 × 0,214 = 134,99 + 423,93 = 558,92 € par an
revenus = 0 €
temps_retour = 7500 / 558,92 = 13,4 ans
```

### Hypothèses et limites:

- prix du kWh: 0,159 € en heures creuses et 0,214 € en heures pleines (valeurs de référence, source: https://www.data.gouv.fr/datasets/historique-des-tarifs-reglementes-de-vente-delectricite-pour-les-consommateurs-residentiels?resource_id=f7303b3a-93c7-4242-813d-84919034c416).
- tarif de rachat de l'électricité injectée: 0,011 €/kWh (valeur de référence, source: https://dualsun.com/guides/autoconsommation/tarif-rachat-photovoltaique/).
- ^=> ici, nous n'avons pas prix en compte le fait de la potentielle impossibilité d'injecter des kWh si l'installation est plus petite que 9 kWc.
- les kWh autoconsommés sont répartis entre heures creuses et pleines selon les deux % saisis.
- le gain annuel est supposé constant d'une année sur l'autre: on ne tient pas compte de la dégradation des panneaux, de l'entretien, ni d'un éventuel remplacement de l'onduleur.
- pour l'injection, les calculs prennent en compte la revalorisation de 2% par anniversaire du contrat ( 0.011€ => ~0.016€ euros / kWh pour un contrat de 20 ans )
- le calcul ne prend ni les aides ni les subventions en compte: seul le coût du devis est comparé aux gains.
- il s'agit d'une estimation: la production, la consommation et les prix réels varient.

(*1) l'injection correspond aux kWh produits mais non consommés, revendus au réseau au tarif de rachat.

(*1) selon les conditions du guichet S21

---

## Fonctionnalité 4 : feux de forêt par satellite

L'application interroge l'API NASA FIRMS (produit `VIIRS_SNPP_SP`, archive standard) sur un rectangle géographique centré sur le lieu choisi et sur l'intervalle de dates sélectionné. Elle affiche le nombre de détections sur la période et leur position sur une carte.

### Méthode

- Le rectangle est construit avec une marge de 0,5° de latitude et de longitude autour du lieu (boîte englobante `ouest,sud,est,nord`).
- Les requêtes sont découpées en blocs de 5 jours, l'API `area` limitant la période couverte par requête à 5 jours.
- Les réponses CSV sont analysées pour extraire les coordonnées, la date/heure, le satellite, le niveau de confiance et l'intensité (`frp`).

### Hypothèses et limites

- Une « détection » est un pixel chaud, pas un incendie : un même feu peut produire plusieurs détections.
- La marge de 0,5° ne correspond pas à la même distance en latitude et en longitude ; la zone couverte est un rectangle, pas un cercle autour du lieu.
- Seul le produit `VIIRS_SNPP_SP` est interrogé.
- Une clé `MAP_KEY` NASA FIRMS est requise (voir [Clé API NASA FIRMS](#clé-api-nasa-firms-map_key)).

---

## Architecture du projet

- `OnFire/MyApp.swift` : point d'entrée SwiftUI et conteneur SwiftData pour les favoris.
- `OnFire/View/` : écrans de l'application (`MainTabView`, `RechauffementVille`, `ProductionEnergie`, `RendementToitSolaire`, `FeuxForet`, menu latéral et favoris).
- `OnFire/ViewModels/` : état et logique des écrans (`Observable`), dont `LienEnergie` partagé entre les fonctionnalités 2 et 3.
- `OnFire/Services/` : accès aux services externes (`NasaPower`, `NasaFirm`, `Nominatim`, `Localisation`).
- `OnFire/Models/` : modèles décodés (`Temperature`, `Ensoleillement`, `Feux`, `Ville`, `VilleFavorite`).

Les villes favorites sont persistées entre deux exécutions grâce à SwiftData et sont accessibles depuis le menu hamburger (`Drawer`).

Lien du projet github : https://github.com/theo-Benet-chapard/OnFire.git
