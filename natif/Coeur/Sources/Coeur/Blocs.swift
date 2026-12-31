import Foundation

public enum Son: String, Sendable { case mou, pierre, cristal, bois, sable }
/// Catalogue des matières de Voilebrume. L'identifiant est aussi l'indice de texture.
public struct Matiere: Sendable {
    public let nom: String, couleur: UInt32
    /// Secondes pour la dissoudre. L'infini signifie inaltérable.
    public let durete: Double
    public let son: Son
    /// Lumière émise, de 0 à 10.
    public let lueur: UInt8
    public let transparent: Bool
    /// Palier de diapason requis.
    public let palier: Int
    public let posable: Bool
    init(_ nom: String, _ couleur: UInt32, _ durete: Double, _ son: Son, lueur: UInt8 = 0, transparent: Bool = false, palier: Int = 0, posable: Bool = true) {
        self.nom = nom; self.couleur = couleur; self.durete = durete; self.son = son; self.lueur = lueur; self.transparent = transparent; self.palier = palier; self.posable = posable
    }
}
public enum B {
    public static let vide = 0, mousse = 1, terreau = 2, feuilletee = 3, basalte = 4, sel = 5, poudre = 6, corail = 7, lilas = 8, ruban = 9, voile = 10, verre = 11, ambre = 12, eclat = 13, souffleur = 14, tresse = 15, ondulee = 16, lanterne = 17, vitrail = 18, socle = 19, coeur = 20, coeurVif = 21, poli = 22, cuivre = 23, etoilite = 24, rideau = 25, nid = 26, rousse = 27, eau = 28, neige = 29, etabli = 30, atre = 31, malle = 32, dalleTresse = 33, dalleRoche = 34, dalleBrique = 35, dallePoli = 36
    // Pièces de construction, cultures, mobilier : chacune a sa forme (voir Formes.swift).
    public static let gradinTresse = 37, gradinRoche = 41, gradinBrique = 45, palis = 49, vantail = 50, vantailOuvert = 51, echelle = 52
    public static let fruitier = 53, lin = 56, table = 59, banc = 60, fanal = 61, veilleuse = 62
}
public let MATIERES: [Matiere] = [
    Matiere("Vide", 0x000000, .infinity, .mou, transparent: true, posable: false),
    Matiere("Mousse", 0x87965a, 0.35, .mou),
    Matiere("Terreau", 0x76553c, 0.4, .mou),
    Matiere("Roche feuilletée", 0x908c84, 0.9, .pierre),
    Matiere("Basalte strié", 0x4c4b4e, 1.1, .pierre),
    Matiere("Argile rose", 0xcf9a80, 0.6, .pierre),
    Matiere("Sable", 0xdcc796, 0.3, .sable),
    Matiere("Argile rouge", 0xb2603e, 0.55, .pierre),
    Matiere("Bruyère", 0x94789c, 0.35, .mou),
    Matiere("Bois-ruban", 0x7d5a41, 0.6, .bois),
    Matiere("Feuille-voile", 0x687f50, 0.2, .mou),
    Matiere("Verre-brume", 0xbfe8e6, 0.4, .cristal, transparent: true),
    Matiere("Ambre luisant", 0xf59a3c, 0.8, .cristal, lueur: 6),
    Matiere("Éclat de lueur", 0x7ff5e2, 0.5, .cristal, lueur: 8, posable: false),
    Matiere("Souffleur", 0xd9f2e6, .infinity, .pierre, lueur: 4, posable: false),
    Matiere("Ruban tressé", 0xb98a5c, 0.5, .bois),
    Matiere("Brique ondulée", 0xbd6a50, 0.8, .pierre),
    Matiere("Lanterne de brume", 0xffe3a1, 0.4, .cristal, lueur: 10),
    Matiere("Vitrail lilas", 0xc9a0f0, 0.4, .cristal, lueur: 2, transparent: true),
    Matiere("Pierre de phare", 0xd9d3c4, .infinity, .pierre, posable: false),
    Matiere("Cœur endormi", 0x54607a, .infinity, .cristal, posable: false),
    Matiere("Cœur ravivé", 0xfff0b8, .infinity, .cristal, lueur: 10, posable: false),
    Matiere("Basalte poli", 0x565c78, 0.9, .pierre),
    Matiere("Cuivre-chant", 0x4f9d8f, 1.6, .pierre, palier: 1),
    Matiere("Étoilite", 0x8a7bff, 2.4, .cristal, lueur: 3, palier: 2),
    Matiere("Rideau de brume", 0xd8f0f4, 0.3, .mou, transparent: true),
    Matiere("Nid de mousse", 0xe9c46a, 0.4, .mou),
    Matiere("Feuille rousse", 0xb5804f, 0.2, .mou),
    Matiere("Eau", 0x3f7f96, .infinity, .mou, transparent: true, posable: false),
    Matiere("Neige", 0xe4ebef, 0.25, .sable),
    Matiere("Établi d’accordeur", 0xa97c52, 0.7, .bois),
    Matiere("Âtre à braise", 0x8a8078, 1.2, .pierre, lueur: 5),
    Matiere("Malle de brume", 0x9c7a5a, 0.7, .bois),
    Matiere("Dalle de ruban tressé", 0xb98a5c, 0.4, .bois, transparent: true),
    Matiere("Dalle de roche", 0x908c84, 0.8, .pierre, transparent: true),
    Matiere("Dalle de brique", 0xbd6a50, 0.7, .pierre, transparent: true),
    Matiere("Dalle de basalte poli", 0x565c78, 0.8, .pierre, transparent: true),
    Matiere("Gradin de ruban tressé", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Gradin de ruban tressé", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Gradin de ruban tressé", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Gradin de ruban tressé", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Gradin de roche", 0x908c84, 0.9, .pierre, transparent: true),
    Matiere("Gradin de roche", 0x908c84, 0.9, .pierre, transparent: true),
    Matiere("Gradin de roche", 0x908c84, 0.9, .pierre, transparent: true),
    Matiere("Gradin de roche", 0x908c84, 0.9, .pierre, transparent: true),
    Matiere("Gradin de brique", 0xbd6a50, 0.8, .pierre, transparent: true),
    Matiere("Gradin de brique", 0xbd6a50, 0.8, .pierre, transparent: true),
    Matiere("Gradin de brique", 0xbd6a50, 0.8, .pierre, transparent: true),
    Matiere("Gradin de brique", 0xbd6a50, 0.8, .pierre, transparent: true),
    Matiere("Palis de ruban", 0x7d5a41, 0.5, .bois, transparent: true),
    Matiere("Vantail tressé", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Vantail tressé", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Échelle de liane", 0x8a6a48, 0.3, .bois, transparent: true),
    Matiere("Plant de fruit-voile", 0xf08a5c, 0.15, .mou, transparent: true),
    Matiere("Plant de fruit-voile", 0xf08a5c, 0.15, .mou, transparent: true),
    Matiere("Plant de fruit-voile", 0xf08a5c, 0.15, .mou, transparent: true),
    Matiere("Plant de lin de brume", 0xbfe0ea, 0.15, .mou, transparent: true),
    Matiere("Plant de lin de brume", 0xbfe0ea, 0.15, .mou, transparent: true),
    Matiere("Plant de lin de brume", 0xbfe0ea, 0.15, .mou, transparent: true),
    Matiere("Table de ruban", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Banc de ruban", 0xb98a5c, 0.5, .bois, transparent: true),
    Matiere("Fanal sur pied", 0xffe3a1, 0.5, .cristal, lueur: 9, transparent: true),
    Matiere("Veilleuse d’ambre", 0xf59a3c, 0.4, .cristal, lueur: 6, transparent: true),
]

/// Objets tenus en main. Leurs identifiants commencent à 100 pour ne jamais croiser une matière.
public enum Genre: Sendable { case diapason, lame, pique, maillet, harpe, ecu, mante, fronde, fruit, plan }
public struct Objet: Sendable {
    public let nom: String, genre: Genre, couleur: UInt32, aide: String
    public let palier: Int, force: Double, portee: Double, cadence: Double, vitesse: Double
    /// Rayon de l'onde de choc, pour les armes lourdes.
    public let rayon: Double
    init(_ nom: String, _ genre: Genre, _ couleur: UInt32, _ aide: String, palier: Int = 0, force: Double = 3, portee: Double = 3, cadence: Double = 0.5, vitesse: Double = 1, rayon: Double = 0) {
        self.nom = nom; self.genre = genre; self.couleur = couleur; self.aide = aide; self.palier = palier; self.force = force; self.portee = portee; self.cadence = cadence; self.vitesse = vitesse; self.rayon = rayon
    }
}
public enum O { public static let dia1 = 100, dia2 = 101, dia3 = 102, lame1 = 103, lame2 = 104, lame3 = 105, pique = 106, fronde = 107, fruit = 108, refuge = 109, passerelle = 110, maillet1 = 111, maillet2 = 112, pique2 = 113, harpe1 = 114, harpe2 = 115, ecu = 116, mante1 = 117, mante2 = 118, mante3 = 119, capuchon = 120, guetres = 121 }
public let OBJETS: [Int: Objet] = [
    O.dia1: Objet("Diapason de roche", .diapason, 0xa99bb8, "Creuse deux fois plus vite, extrait le cuivre-chant", palier: 1, force: 4, vitesse: 2),
    O.dia2: Objet("Diapason de cuivre", .diapason, 0x5fc2ae, "Creuse trois fois plus vite, extrait l’étoilite", palier: 2, force: 5, vitesse: 3.2),
    O.dia3: Objet("Diapason d’étoilite", .diapason, 0x9d8fff, "Creuse cinq fois plus vite", palier: 3, force: 6, vitesse: 5),
    O.lame1: Objet("Éventail de roche", .lame, 0xa99bb8, "Lame rapide. Le troisième coup d’affilée balaie tout ce qui est devant. Parer : bouton de pose", force: 7, portee: 3.4, cadence: 0.42),
    O.lame2: Objet("Éventail de cuivre", .lame, 0x5fc2ae, "Lame rapide. Le troisième coup d’affilée balaie tout ce qui est devant. Parer : bouton de pose", force: 11, portee: 3.4, cadence: 0.4),
    O.lame3: Objet("Éventail d’étoilite", .lame, 0x9d8fff, "Lame rapide. Le troisième coup d’affilée balaie tout ce qui est devant. Parer : bouton de pose", force: 17, portee: 3.6, cadence: 0.36),
    O.pique: Objet("Pique-lune", .pique, 0x5fc2ae, "Touche de loin et repousse. Frappe en retombant d’un saut ou d’un vol : coup double", force: 14, portee: 5.4, cadence: 0.85),
    O.pique2: Objet("Pique-aurore", .pique, 0x9d8fff, "Touche de loin et repousse. Frappe en retombant d’un saut ou d’un vol : coup double", force: 22, portee: 5.7, cadence: 0.8),
    O.maillet1: Objet("Maillet-cloche", .maillet, 0x5fc2ae, "Arme lourde : s’abat après un élan, et son onde frappe tout autour du point d’impact", force: 20, portee: 3.4, cadence: 1.1, rayon: 3.2),
    O.maillet2: Objet("Maillet-carillon", .maillet, 0x9d8fff, "Arme lourde : s’abat après un élan, et son onde frappe tout autour du point d’impact", force: 30, portee: 3.4, cadence: 1.05, rayon: 4),
    O.harpe1: Objet("Harpe de brume", .harpe, 0x8fd8d2, "Maintiens pour tendre la note, relâche pour tirer. À pleine tension, la note traverse", force: 16, portee: 40, cadence: 0.35),
    O.harpe2: Objet("Harpe d’aurore", .harpe, 0xb9a8ff, "Maintiens pour tendre la note, relâche pour tirer. À pleine tension, la note traverse", force: 28, portee: 40, cadence: 0.3),
    O.ecu: Objet("Pavois-lanterne", .ecu, 0xe9c46a, "Se porte à l’autre main : le bouton de pose pare tout coup de face. Paré au dernier instant, l’assaillant est étourdi et les tirs repartent"),
    O.mante1: Objet("Mante de feuilles", .mante, 0x7f9a5f, "Tenue, sur les épaules : amortit 15 % des coups", force: 15),
    O.mante2: Objet("Mante de cuivre-chant", .mante, 0x5fc2ae, "Tenue, sur les épaules : amortit 30 % des coups", force: 30),
    O.mante3: Objet("Mante d’étoilite", .mante, 0x9d8fff, "Tenue, sur les épaules : amortit 45 % des coups", force: 45),
    O.capuchon: Objet("Capuchon de veille", .mante, 0xe9c46a, "Tenue, sur la tête : sa veilleuse ravive ta flamme d’un point toutes les cinq secondes", force: 0),
    O.guetres: Objet("Guêtres de mousse", .mante, 0x87965a, "Tenue, aux jambes : tu marches et cours 15 % plus vite", force: 0),
    O.fronde: Objet("Fronde à ambre", .fronde, 0xf59a3c, "Tire à distance, consomme un ambre par tir", force: 10, portee: 40, cadence: 0.6),
    O.fruit: Objet("Fruit-voile", .fruit, 0xf08a5c, "Bouton de pose : rend 35 de flamme"),
    O.refuge: Objet("Plan de refuge", .plan, 0xc98e6a, "Bouton de pose : bâtit un abri rond et éclairé"),
    O.passerelle: Objet("Plan de passerelle", .plan, 0xc98e6a, "Bouton de pose : déroule un pont de 14 blocs"),
]
public func nomDe(_ id: Int) -> String { OBJETS[id]?.nom ?? MATIERES[id].nom }

/// `poste` : l'atelier qui doit se trouver à portée de main (0 : rien, la recette se fait à mains nues).
public struct Recette: Sendable, Identifiable { public let sortie: Int, quantite: Int, cout: [(Int, Int)]; public var poste = 0; public var id: Int { sortie } }
public let RECETTES: [Recette] = [
    Recette(sortie: O.dia1, quantite: 1, cout: [(B.ruban, 3), (B.feuilletee, 3)]),
    Recette(sortie: O.lame1, quantite: 1, cout: [(B.ruban, 2), (B.feuilletee, 5)]),
    Recette(sortie: B.lanterne, quantite: 2, cout: [(B.ambre, 1), (B.voile, 2)]),
    Recette(sortie: B.nid, quantite: 1, cout: [(B.mousse, 6), (B.voile, 4)]),
    Recette(sortie: B.rideau, quantite: 2, cout: [(B.voile, 3)]),
    Recette(sortie: O.refuge, quantite: 1, cout: [(B.tresse, 24), (B.lanterne, 1)], poste: B.etabli),
    Recette(sortie: O.passerelle, quantite: 1, cout: [(B.tresse, 14)], poste: B.etabli),
    Recette(sortie: O.dia2, quantite: 1, cout: [(B.cuivre, 5), (B.tresse, 4)], poste: B.etabli),
    Recette(sortie: O.lame2, quantite: 1, cout: [(B.cuivre, 7), (B.ruban, 2)], poste: B.etabli),
    Recette(sortie: O.pique, quantite: 1, cout: [(B.cuivre, 4), (B.tresse, 6)], poste: B.etabli),
    Recette(sortie: O.maillet1, quantite: 1, cout: [(B.cuivre, 8), (B.ruban, 4)], poste: B.etabli),
    Recette(sortie: O.ecu, quantite: 1, cout: [(B.cuivre, 6), (B.tresse, 6), (B.lanterne, 1)], poste: B.etabli),
    Recette(sortie: O.harpe1, quantite: 1, cout: [(B.ruban, 6), (B.tresse, 8), (B.cuivre, 3)], poste: B.etabli),
    Recette(sortie: O.fronde, quantite: 1, cout: [(B.ruban, 4), (B.voile, 6), (B.ambre, 2)], poste: B.etabli),
    Recette(sortie: O.dia3, quantite: 1, cout: [(B.etoilite, 4), (B.cuivre, 4)], poste: B.etabli),
    Recette(sortie: O.lame3, quantite: 1, cout: [(B.etoilite, 6), (B.cuivre, 3)], poste: B.etabli),
    Recette(sortie: O.pique2, quantite: 1, cout: [(B.etoilite, 5), (B.tresse, 6)], poste: B.etabli),
    Recette(sortie: O.maillet2, quantite: 1, cout: [(B.etoilite, 7), (B.cuivre, 4)], poste: B.etabli),
    Recette(sortie: O.harpe2, quantite: 1, cout: [(B.etoilite, 5), (B.ambre, 4), (B.cuivre, 3)], poste: B.etabli),
    Recette(sortie: B.tresse, quantite: 4, cout: [(B.ruban, 2)]),
    Recette(sortie: O.mante1, quantite: 1, cout: [(B.voile, 8), (B.tresse, 4)]),
    Recette(sortie: O.capuchon, quantite: 1, cout: [(B.voile, 4), (B.tresse, 2), (B.ambre, 2)]),
    Recette(sortie: O.guetres, quantite: 1, cout: [(B.mousse, 6), (B.tresse, 3)]),
    Recette(sortie: O.mante2, quantite: 1, cout: [(O.mante1, 1), (B.cuivre, 6)], poste: B.etabli),
    Recette(sortie: O.mante3, quantite: 1, cout: [(O.mante2, 1), (B.etoilite, 6)], poste: B.etabli),
    Recette(sortie: B.dalleTresse, quantite: 2, cout: [(B.tresse, 1)]),
    Recette(sortie: B.dalleRoche, quantite: 2, cout: [(B.feuilletee, 1)]),
    Recette(sortie: B.dalleBrique, quantite: 2, cout: [(B.ondulee, 1)]),
    Recette(sortie: B.dallePoli, quantite: 2, cout: [(B.poli, 1)]),
    Recette(sortie: B.gradinTresse, quantite: 4, cout: [(B.tresse, 3)]),
    Recette(sortie: B.gradinRoche, quantite: 4, cout: [(B.feuilletee, 3)]),
    Recette(sortie: B.gradinBrique, quantite: 4, cout: [(B.ondulee, 3)]),
    Recette(sortie: B.palis, quantite: 4, cout: [(B.ruban, 2), (B.tresse, 1)]),
    Recette(sortie: B.vantail, quantite: 2, cout: [(B.tresse, 3), (B.ruban, 1)]),
    Recette(sortie: B.echelle, quantite: 4, cout: [(B.ruban, 1), (B.voile, 2)]),
    Recette(sortie: B.table, quantite: 1, cout: [(B.tresse, 3)]),
    Recette(sortie: B.banc, quantite: 2, cout: [(B.tresse, 2)]),
    Recette(sortie: B.fanal, quantite: 1, cout: [(B.lanterne, 1), (B.poli, 1)], poste: B.etabli),
    Recette(sortie: B.veilleuse, quantite: 2, cout: [(B.ambre, 1), (B.poli, 1)]),
    Recette(sortie: B.etabli, quantite: 1, cout: [(B.ruban, 4), (B.feuilletee, 2)]),
    Recette(sortie: B.atre, quantite: 1, cout: [(B.feuilletee, 8), (B.ambre, 1)]),
    Recette(sortie: B.malle, quantite: 1, cout: [(B.tresse, 6), (B.voile, 2)]),
    Recette(sortie: B.ondulee, quantite: 3, cout: [(B.sel, 2)], poste: B.atre),
    Recette(sortie: B.poli, quantite: 2, cout: [(B.basalte, 2)], poste: B.atre),
    Recette(sortie: B.verre, quantite: 2, cout: [(B.poudre, 3)], poste: B.atre),
    Recette(sortie: B.vitrail, quantite: 2, cout: [(B.verre, 1), (B.lilas, 1)], poste: B.atre),
    Recette(sortie: B.voile, quantite: 2, cout: [(B.mousse, 2), (B.ruban, 1)]),
]
/// La tenue : trois places sur soi (0 tête, 1 épaules, 2 jambes), et ce qui peut s'y porter.
public let PLACES = ["Tête", "Épaules", "Jambes"]
public let PLACE: [Int: Int] = [O.capuchon: 0, O.mante1: 1, O.mante2: 1, O.mante3: 1, O.guetres: 2]
public let NB = MATIERES.count
/// Nombre de matières qui ont leur propre dessin ; les suivantes empruntent celui d'une autre.
public let NT = 33
/// Les dalles : des demi-blocs, qui prennent l'aspect de leur matière d'origine.
public let DALLES: [Int: Int] = [B.dalleTresse: B.tresse, B.dalleRoche: B.feuilletee, B.dalleBrique: B.ondulee, B.dallePoli: B.poli]
let DEMI: [Bool] = (0..<256).map { DALLES[$0] != nil }
/// Matière dont un bloc emprunte les textures.
public func apparence(_ id: Int) -> Int {
    if let d = DALLES[id] { return d }
    switch id {
    case B.gradinTresse..<B.gradinRoche, B.vantail, B.vantailOuvert, B.table, B.banc: return B.tresse
    case B.gradinRoche..<B.gradinBrique: return B.feuilletee
    case B.gradinBrique..<B.palis: return B.ondulee
    case B.palis, B.echelle: return B.ruban
    case B.fruitier..<B.lin: return B.voile
    case B.lin..<B.table: return B.lilas
    case B.fanal: return B.lanterne
    case B.veilleuse: return B.ambre
    default: return id
    }
}
public func estDalle(_ id: Int) -> Bool { DALLES[id] != nil }
/// Ce que l'on tient en besace pour un bloc donné : un gradin tourné, un vantail ouvert ou un plant grandi se rangent sous leur forme de base.
public func enBesace(_ id: Int) -> Int {
    switch id {
    case B.gradinTresse..<B.palis: return B.gradinTresse + (id - B.gradinTresse) / 4 * 4
    case B.vantailOuvert: return B.vantail
    case B.fruitier..<B.lin: return B.fruitier
    case B.lin..<B.table: return B.lin
    default: return id
    }
}
/// Stade d'une culture, de 1 (jeune plant) à 3 (mûre) ; 0 pour tout le reste.
public func stade(_ id: Int) -> Int { id >= B.fruitier && id < B.table ? (id - B.fruitier) % 3 + 1 : 0 }
let OPAQUE: [Bool] = MATIERES.map { !$0.transparent } + Array(repeating: false, count: 256 - MATIERES.count)
/// Ce qui arrête le joueur : le rideau de brume, l'eau, les échelles et les cultures le laissent passer.
let BLOQUE: [Bool] = (0..<256).map { $0 < NB && $0 != B.vide && $0 != B.rideau && $0 != B.eau && $0 != B.echelle && stade($0) == 0 }
let LUEUR: [UInt8] = MATIERES.map(\.lueur) + Array(repeating: 0, count: 256 - MATIERES.count)
