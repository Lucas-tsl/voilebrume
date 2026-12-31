import Foundation

/// Ce que la besace explique de chaque matière et de chaque objet.
public struct Fiche: Sendable { public let genre: String, role: String, origine: String }

private let FICHES: [Int: (String, String)] = [
    B.mousse: ("Sol tendre des prairies. Idéale pour niveler un terrain ou couvrir un toit.", "Partout en surface, dans le bocage et la forêt."),
    B.terreau: ("Terre brune, vite creusée. Un bon remblai pour combler ou surélever.", "Juste sous la mousse."),
    B.feuilletee: ("La pierre commune du pays. Elle donne les premiers outils et des murs solides.", "Sous le terreau, dans les rochers et sur les crêtes."),
    B.basalte: ("Roche sombre et dure. Se polit en dalles pour les sols et les façades.", "Tout au fond des grottes, et dans les orgues de la lande."),
    B.sel: ("Argile claire et tendre. Se cuit en briques ondulées.", "Sur les rives, et en strates dans les dunes d’argile."),
    B.poudre: ("Sable fin. Se fond en verre-brume.", "Sur les rives et à la surface des dunes."),
    B.corail: ("Argile sombre, plus dense que la rose. Belle en parement.", "En strates dans les dunes d’argile."),
    B.lilas: ("Tapis de fleurs mauves. Teinte le verre en vitrail.", "À la surface de la lande rousse."),
    B.ruban: ("Le bois du pays. Sert aux manches, aux outils et au ruban tressé.", "Les troncs des arbres. Vise un tronc et maintiens l’action de creuser."),
    B.voile: ("Feuillage léger. Sert aux lanternes, aux rideaux et aux nids ; il cache parfois un fruit-voile.", "Les houppiers des arbres verts."),
    B.verre: ("Vitre légère qui laisse passer la lumière.", "Se façonne avec du sable."),
    B.ambre: ("Résine minérale qui luit. Alimente les lanternes, la fronde et les harpes.", "En filons dans les grottes, parfois sur les grands arbres. Les lampillons en offrent."),
    B.eclat: ("La lueur qui ravive les phares. Elle se range à part, pas dans la besace.", "Rares en surface, plus nombreux dans les grottes. Les dodelines en offrent, les menaces vaincues en laissent."),
    B.tresse: ("Planche souple et légère. La matière de construction par excellence.", "Se façonne avec du bois-ruban."),
    B.ondulee: ("Brique cuite, solide et chaleureuse.", "Se façonne avec de l’argile rose."),
    B.lanterne: ("Éclaire fort. Sa lumière tient les menaces à distance.", "Se façonne avec de l’ambre et de la feuille-voile."),
    B.vitrail: ("Verre teinté qui luit doucement.", "Se façonne avec du verre-brume et de la bruyère."),
    B.poli: ("Dalle sombre et lisse, pour les sols et les façades.", "Se façonne avec du basalte strié."),
    B.cuivre: ("Métal vert qui chante sous l’outil. Donne le deuxième palier d’outils et d’armes.", "En filons dans les grottes, à mi-profondeur. Demande un diapason de roche."),
    B.etoilite: ("Cristal violet des profondeurs. Donne les meilleurs outils et les meilleures armes.", "Tout au fond des grottes. Demande un diapason de cuivre."),
    B.rideau: ("Voile de brume qu’on traverse en marchant : une porte qui ne se ferme pas.", "Se façonne avec de la feuille-voile."),
    B.nid: ("Ton lit. Agis dessus pour en faire ton point de retour, et pour dormir la nuit.", "Se façonne avec de la mousse et de la feuille-voile."),
    B.rousse: ("Feuillage d’automne, pour les toits et les haies.", "Les houppiers roux de la lande."),
    B.neige: ("Neige tassée, froide et claire.", "Au sommet des crêtes."),
    B.dalleTresse: ("Demi-bloc de planches : pour les planchers fins, les marches douces et les rebords.", "Une planche de ruban tressé en donne deux."),
    B.dalleRoche: ("Demi-bloc de pierre : pour paver, border et monter en pente douce.", "Une roche feuilletée en donne deux."),
    B.dalleBrique: ("Demi-bloc de brique : pour les seuils, les appuis et les toits bas.", "Une brique ondulée en donne deux."),
    B.dallePoli: ("Demi-bloc sombre et lisse : pour les sols soignés.", "Un basalte poli en donne deux."),
    B.gradinTresse: ("Un gradin : deux demi-marches dans un bloc. Il monte dans le sens où tu regardes en le posant.", "Trois rubans tressés en donnent quatre."),
    B.gradinRoche: ("Un gradin de pierre : deux demi-marches dans un bloc. Il monte dans le sens où tu regardes en le posant.", "Trois roches feuilletées en donnent quatre."),
    B.gradinBrique: ("Un gradin de brique : deux demi-marches dans un bloc. Il monte dans le sens où tu regardes en le posant.", "Trois briques ondulées en donnent quatre."),
    B.palis: ("Un pieu qui se relie de lui-même à ses voisins. Haut d’un bloc et demi : les bêtes ne le passent pas, toi oui, d’un bon saut.", "Se façonne à mains nues, avec du bois-ruban et du ruban tressé."),
    B.vantail: ("Un panneau qui se tend entre deux appuis. Agis dessus pour l’ouvrir ou le fermer ; empiles-en deux pour une porte à ta taille.", "Se façonne à mains nues, avec du ruban tressé et du bois-ruban."),
    B.echelle: ("Se plaque contre un mur. Avance contre elle pour monter, recule pour descendre ; sans rien faire, tu tiens en place.", "Se façonne à mains nues, avec du bois-ruban et de la feuille-voile."),
    B.fruitier: ("Un plant à repiquer sur du terreau ou de la mousse. Il pousse seul, plus vite près de l’eau et la nuit ; mûr, il donne deux fruits-voiles et repart.", "Une fois sur deux, le noyau d’un fruit-voile que tu manges."),
    B.lin: ("Un plant à repiquer sur du terreau ou de la mousse. Il pousse seul, plus vite près de l’eau et la nuit ; mûr, il donne trois feuilles-voiles et repart.", "Caché parfois dans la bruyère que tu récoltes."),
    B.table: ("Un plateau sur quatre pieds, pour meubler un refuge.", "Se façonne à mains nues, avec du ruban tressé."),
    B.banc: ("Une assise basse ; deux bancs voisins n’en font qu’un.", "Se façonne à mains nues, avec du ruban tressé."),
    B.fanal: ("Une lanterne sur pied, presque aussi vive qu’une lanterne de brume, et qui tient les menaces à distance comme elle.", "Se façonne à l’établi, avec une lanterne de brume et un basalte poli."),
    B.veilleuse: ("Une petite lueur chaude à poser au sol ou sur une table.", "Se façonne à mains nues, avec un ambre et un basalte poli."),
    B.etabli: ("L’atelier où l’on accorde outils, armes et plans. Reste à quatre blocs de lui pour façonner ce qui demande du cuivre-chant ou de l’étoilite.", "Se façonne à mains nues, avec du bois-ruban et de la roche feuilletée."),
    B.atre: ("Un foyer qui éclaire et qui cuit. Près de lui, le sable devient verre, l’argile devient brique et le basalte se polit.", "Se façonne à mains nues, avec de la roche feuilletée et un ambre."),
    B.malle: ("Garde ce que ta besace n’a pas besoin de porter. Agis dessus pour l’ouvrir ; si tu la défais, elle te rend tout.", "Se façonne à mains nues, avec du ruban tressé et de la feuille-voile."),
]
public func fiche(_ id: Int) -> Fiche {
    if let o = OBJETS[id] {
        let genre: String
        switch o.genre {
        case .diapason: genre = "Outil"
        case .lame: genre = "Arme · lame rapide"
        case .pique: genre = "Arme · allonge"
        case .maillet: genre = "Arme lourde"
        case .harpe: genre = "Arme · tir chargé"
        case .fronde: genre = "Arme · tir rapide"
        case .ecu: genre = "Défense"
        case .mante: genre = "Tenue · \(PLACES[PLACE[id] ?? 1].lowercased())"
        case .fruit: genre = "Vivre"
        case .plan: genre = "Plan de construction"
        }
        return Fiche(genre: genre, role: o.aide, origine: o.genre == .fruit ? "Tombe parfois des feuilles-voiles que tu récoltes." : "Se façonne dans la besace.")
    }
    let m = MATIERES[id], f = FICHES[id]
    return Fiche(genre: m.lueur >= 6 ? "Matière · lumière" : RECETTES.contains { $0.sortie == id } ? "Matière façonnée" : "Matière brute", role: f?.0 ?? "Matière de construction.", origine: f?.1 ?? "Dans le pays.")
}
/// Ce que l'on peut façonner à partir de cet élément.
public func usages(_ id: Int) -> [Int] { RECETTES.filter { r in r.cout.contains { $0.0 == id } }.map(\.sortie) }
public func recette(_ id: Int) -> Recette? { RECETTES.first { $0.sortie == id } }
