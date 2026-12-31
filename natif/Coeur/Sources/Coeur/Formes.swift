import Foundation

/// Une boîte à l'intérieur d'une case, en huitièmes de bloc. `aspect` : la matière dont elle porte le dessin.
public struct Pave: Sendable, Equatable {
    public let x0: Int, y0: Int, z0: Int, x1: Int, y1: Int, z1: Int, aspect: Int
    init(_ x0: Int, _ y0: Int, _ z0: Int, _ x1: Int, _ y1: Int, _ z1: Int, _ aspect: Int) { self.x0 = x0; self.y0 = y0; self.z0 = z0; self.x1 = x1; self.y1 = y1; self.z1 = z1; self.aspect = aspect }
    /// Tourne une boîte dessinée contre le côté ouest (x = 0) vers l'un des quatre côtés : 0 ouest, 1 est, 2 nord (z = 0), 3 sud.
    func vers(_ d: Int) -> Pave {
        switch d {
        case 1: return Pave(8 - x1, y0, z0, 8 - x0, y1, z1, aspect)
        case 2: return Pave(z0, y0, x0, z1, y1, x1, aspect)
        case 3: return Pave(z0, y0, 8 - x1, z1, y1, 8 - x0, aspect)
        default: return self
        }
    }
}
/// Les quatre côtés d'une case, dans l'ordre de `Pave.vers`.
let COTES: [(Int, Int)] = [(-1, 0), (1, 0), (0, -1), (0, 1)]
/// Les blocs qui ne remplissent pas leur case.
let FACONNE: [Bool] = (0..<256).map { $0 >= B.gradinTresse && $0 < NB }
/// Un bloc auquel une pièce peut s'accrocher : tout ce qui arrête le joueur, sauf un autre vantail.
@inline(__always) func tient(_ id: Int) -> Bool { BLOQUE[id] && id != B.vantail && id != B.vantailOuvert }

/// Les boîtes qui composent une pièce, ou nil pour un bloc ordinaire. `v` lit un voisin de la case.
/// `heurt` : la forme qui arrête le joueur (un palis monte alors à un bloc et demi, une échelle ne retient rien).
func boites(_ id: Int, heurt: Bool, _ v: (Int, Int, Int) -> Int) -> [Pave]? {
    if DEMI[id] { return [Pave(0, 0, 0, 8, 4, 8, apparence(id))] }
    guard FACONNE[id] else { return nil }
    let a = apparence(id)
    switch id {
    case B.gradinTresse..<B.palis:
        // Une demi-marche basse, puis la haute du côté où le gradin monte.
        let haut = [Pave(4, 4, 0, 8, 8, 8, a), Pave(0, 4, 0, 4, 8, 8, a), Pave(0, 4, 4, 8, 8, 8, a), Pave(0, 4, 0, 8, 8, 4, a)]
        return [Pave(0, 0, 0, 8, 4, 8, a), haut[(id - B.gradinTresse) % 4]]
    case B.palis:
        // Un pieu, et deux lisses vers chaque voisin qui tient. Trop haut pour les bêtes, pas pour un bon saut.
        var r = [Pave(3, 0, 3, 5, heurt ? 12 : 8, 5, a)]
        for (d, c) in COTES.enumerated() where tient(v(c.0, 0, c.1)) {
            if heurt { r.append(Pave(0, 0, 3, 3, 12, 5, a).vers(d)) } else { r.append(Pave(0, 2, 3, 3, 3, 5, a).vers(d)); r.append(Pave(0, 5, 3, 3, 6, 5, a).vers(d)) }
        }
        return r
    case B.vantail, B.vantailOuvert:
        // Le vantail se tend entre ses appuis ; ouvert, il se plaque contre l'un d'eux.
        let ouest = tient(v(-1, 0, 0)), est = tient(v(1, 0, 0)), nord = tient(v(0, 0, -1)), sud = tient(v(0, 0, 1))
        let enX = ouest || est || !(nord || sud)
        if id == B.vantail { return [enX ? Pave(0, 0, 3, 8, 8, 5, a) : Pave(3, 0, 0, 5, 8, 8, a)] }
        return [Pave(0, 0, 0, 1, 8, 8, a).vers(enX ? (ouest || !est ? 0 : 1) : (nord || !sud ? 2 : 3))]
    case B.echelle:
        if heurt { return [] }
        let d = COTES.firstIndex { tient(v($0.0, 0, $0.1)) } ?? 0
        return ([Pave(0, 0, 1, 1, 8, 2, a), Pave(0, 0, 6, 1, 8, 7, a)] + [1, 3, 5, 7].map { Pave(0, $0, 2, 1, $0 + 1, 6, a) }).map { $0.vers(d) }
    case B.table:
        return [Pave(0, 6, 0, 8, 8, 8, a)] + [(1, 1), (6, 1), (1, 6), (6, 6)].map { Pave($0.0, 0, $0.1, $0.0 + 1, 6, $0.1 + 1, B.ruban) }
    case B.banc:
        // Les bancs voisins s'alignent pour n'en faire qu'un.
        let enZ = (v(0, 0, -1) == B.banc || v(0, 0, 1) == B.banc) && v(-1, 0, 0) != B.banc && v(1, 0, 0) != B.banc
        return [Pave(0, 3, 1, 8, 4, 7, a), Pave(1, 0, 2, 2, 3, 6, B.ruban), Pave(6, 0, 2, 7, 3, 6, B.ruban)].map { enZ ? $0.vers(2) : $0 }
    case B.fanal:
        return [Pave(3, 0, 3, 5, 5, 5, B.poli), Pave(2, 5, 2, 6, 8, 6, B.lanterne)]
    case B.veilleuse:
        return [Pave(2, 0, 2, 6, 1, 6, B.poli), Pave(3, 1, 3, 5, 4, 5, B.ambre)]
    default:
        return [] // les cultures : des brins, sans boîte
    }
}
