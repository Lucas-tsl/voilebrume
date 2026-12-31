import Foundation

/// Bruit périodique : les textures se raccordent sur `per` cases.
private func bp(_ s: Int, _ x: Double, _ y: Double, _ per: Int) -> Double {
    let fx = x.rounded(.down), fy = y.rounded(.down), xi = Int(fx), yi = Int(fy), u = x - fx, v = y - fy
    func h(_ a: Int, _ b: Int) -> Double { hash(s, ((a % per) + per) % per, ((b % per) + per) % per) }
    let su = u * u * (3 - 2 * u), sv = v * v * (3 - 2 * v)
    return mix(mix(h(xi, yi), h(xi + 1, yi), su), mix(h(xi, yi + 1), h(xi + 1, yi + 1), su), sv)
}

/// Un carreau de matière : couleur de base, ton (de -3 à 3), émission, brillance, creux.
private struct Carreau {
    var c: UInt32, t: Int, em = 0.0, br = 0.1, h = 0.0
    init(_ c: UInt32, _ t: Int, em: Double = 0, br: Double = 0.1, h: Double = 0) { self.c = c; self.t = t; self.em = em; self.br = br; self.h = h }
}

/// Matières peintes par calcul, carreau par carreau : une grille de 32 carreaux par bloc, la même pour toutes,
/// et trois dessins par matière (dessus, flanc, dessous) pour que chaque bloc se lise d'un coup d'œil.
public struct Textures: Sendable {
    /// Carreaux par côté de bloc.
    public static let grille = 32
    /// Points par côté : chaque carreau est agrandi net, puis filtré seulement au loin.
    public static let cote = 128
    public static let faces = 3
    public static let dessus = 0, flanc = 1, dessous = 2
    public static func couche(_ m: Int, _ face: Int) -> Int { m * faces + face }
    /// RVBA par couche : couleur sRVB, émission dans l'alpha.
    public let couleur: [UInt8]
    /// Pente x, pente y, creux, brillance.
    public let relief: [UInt8]

    /// Dessins simples sur une trame de 16, pour les matières façonnées ; chaque case couvre 2 × 2 carreaux.
    private static func motif16(_ m: Int, _ face: Int, _ x: Int, _ y: Int) -> Carreau {
        let G = 16, base = MATIERES[m].couleur
        func al(_ s: Int, _ a: Int, _ b: Int) -> Double { hash(m * 131 + s, ((a % G) + G) % G, ((b % G) + G) % G) }
        func nb(_ f: Int, _ s: Int) -> Double { bp(m * 97 + s, (Double(x) + 0.5) / Double(G) * Double(f), (Double(y) + 0.5) / Double(G) * Double(f), f) }
        func paliers(_ v: Double, _ a: Double, _ b: Double) -> Int { v < a ? -1 : v > b ? 1 : 0 }
        let a = al(2, x, y), bord = x == 0 || y == 0 || x == G - 1 || y == G - 1
        let dx = Double(x) - 7.5, dy = Double(y) - 7.5, rayon = hypot(dx, dy), carre = max(abs(dx), abs(dy))

        func terre(_ c: UInt32 = MATIERES[B.terreau].couleur) -> Carreau {
            var t = paliers(bp(B.terreau * 97 + 1, (Double(x) + 0.5) / 16 * 3, (Double(y) + 0.5) / 16 * 3, 3), 0.36, 0.66)
            let p = hash(B.terreau * 131 + 2, x, y); if p > 0.93 { t = 2 } else if p < 0.08 { t = -2 }
            return Carreau(c, t, br: 0.05, h: p > 0.93 ? 0.5 : 0)
        }
        func herbe(_ fleur: Bool) -> Carreau {
            var t = paliers(nb(3, 1), 0.36, 0.64)
            if a > 0.9 { t = fleur ? 3 : 2 } else if a < 0.1 { t = -2 }
            return Carreau(base, t, br: 0.05, h: a > 0.9 ? 0.6 : 0)
        }
        /// Couverture posée sur la terre : une frange irrégulière descend sur le flanc.
        func couvert(_ fleur: Bool) -> Carreau {
            if face == dessus { return herbe(fleur) }; if face == dessous { return terre() }
            let d = G - 1 - y, f = 3 + Int(al(3, x, 0) * 3.2)
            if d < f { var c = herbe(fleur); if d == f - 1 { c.t = min(c.t, 0) - 1 }; c.h += 0.5; return c }
            var c = terre(); if d == f { c.t = min(c.t, -1) }; return c
        }
        /// Cellules de roche : des plaques unies séparées par des joints sombres.
        func plaques(_ f: Int, _ s: Int, _ c: UInt32, joint: Int = -2, br: Double = 0.16) -> Carreau {
            // Cellules autour de germes posés sur une trame de 4 carreaux : des pavés irréguliers qui se raccordent d'un bloc à l'autre.
            func q(_ i: Int, _ j: Int) -> Int {
                var mieux = 1e9, id = 0; let gi = Int((Double(i) / 4).rounded(.down)), gj = Int((Double(j) / 4).rounded(.down))
                for b in gj - 1...gj + 1 { for a in gi - 1...gi + 1 {
                    let ka = ((a % 4) + 4) % 4, kb = ((b % 4) + 4) % 4
                    let d = hypot(Double(a * 4) + 0.5 + hash(m * 97 + s, ka, kb) * 3 - Double(i), Double(b * 4) + 0.5 + hash(m * 97 + s + 1, ka, kb) * 3 - Double(j))
                    if d < mieux { mieux = d; id = ka + kb * 4 }
                } }
                return id
            }
            _ = f
            let k = q(x, y); if k != q(x + 1, y) || k != q(x, y + 1) { return Carreau(c, joint, br: br * 0.5, h: -1) }
            return Carreau(c, Int(hash(m * 97 + s + 2, k, 0) * 3) - 1 + (a > 0.93 ? 1 : 0), br: br)
        }
        /// Veines de minerai dans une roche hôte.
        func minerai(_ hote: Carreau, _ seuil: Double, em: Double) -> Carreau {
            let v = nb(3, 5) * 0.75 + al(6, x / 2, y / 2) * 0.25
            if v > seuil { return Carreau(base, v > seuil + 0.07 ? 3 : 1, em: em, br: 0.9, h: 0.8) }
            if v > seuil - 0.05 { var c = hote; c.t = -2; c.h = -0.5; return c }
            return hote
        }

        switch m {
        case B.mousse: return couvert(false)
        case B.lilas: return couvert(true)
        case B.terreau: return terre(base)
        case B.feuilletee:
            if face != flanc { return plaques(3, 3, base) }
            // Strates horizontales, joints décalés d'une strate à l'autre.
            let hauteurs = [3, 2, 4, 3, 4]; var bas = 0, rang = 0
            for (i, hh) in hauteurs.enumerated() where y >= bas + hh { bas += hh; rang = i + 1 }
            let lit = y == bas, pas = 5 + rang % 3, joint = (x + rang * 3) % pas == 0 && rang % 2 == 0
            if lit || joint { return Carreau(base, -2, br: 0.08, h: -1) }
            return Carreau(base, Int(al(4, rang, 0) * 3) - 1 + (a > 0.92 ? 1 : a < 0.06 ? -1 : 0), br: 0.16)
        case B.basalte:
            if face != flanc { return plaques(4, 3, base, joint: -3, br: 0.3) }
            // Orgues : colonnes verticales serrées.
            let cols = [0, 0, 0, 1, 1, 2, 2, 2, 3, 3, 4, 4, 4, 5, 5, 5], col = cols[x]
            if x == 0 || cols[x - 1] != col { return Carreau(base, -3, br: 0.1, h: -1) }
            return Carreau(base, Int(al(4, col, 0) * 3) - 1 + (al(5, col, y / 5) > 0.8 ? 1 : 0), br: 0.3)
        case B.sel, B.corail:
            // Argile : lits doux et rares fentes de retrait.
            if face == flanc { let lit = (y + Int(nb(2, 3) * 3)) / 4 % 2; return Carreau(base, a < 0.05 ? -2 : lit == 0 ? 0 : 1, br: 0.1) }
            return Carreau(base, a < 0.05 ? -2 : paliers(nb(2, 1), 0.4, 0.7), br: 0.1)
        case B.poudre:
            let ride = face == flanc ? 0 : ((x + y * 2 + Int(nb(2, 3) * 4)) % 8 < 2 ? -1 : 0)
            return Carreau(base, a > 0.9 ? 1 : a < 0.07 ? -1 : ride, br: 0.12)
        case B.neige: return Carreau(base, a > 0.93 ? 1 : nb(4, 1) < 0.3 ? -1 : 0, br: 0.35)
        case B.ruban:
            if face != flanc { // bout coupé : écorce autour, cernes au cœur
                if carre > 6.4 { return Carreau(base, a > 0.5 ? -1 : -2, br: 0.08) }
                return Carreau(0xc9a878, Int(rayon * 0.85) % 2 == 0 ? 1 : -1, br: 0.14, h: 0.4)
            }
            // Écorce : sillons verticaux, quelques gerçures.
            let ton = Int(al(1, x, 0) * 3) - 1, fente = al(3, x, y / 4) < 0.14
            return Carreau(base, fente ? -3 : ton + (al(4, x, y / 2) > 0.85 ? 1 : 0), br: 0.1, h: fente ? -1 : Double(ton) * 0.4)
        case B.voile, B.rousse:
            let n = nb(4, 1) * 0.7 + a * 0.3, t = n > 0.62 ? 2 : n > 0.5 ? 1 : n > 0.38 ? 0 : n > 0.3 ? -2 : -3
            return Carreau(base, t, em: 0.02, br: 0.18, h: Double(t) * 0.4)
        case B.verre:
            if bord { return Carreau(base, 2, em: 0.08, br: 0.9, h: 0.5) }
            let reflet = (x + y == 9 || x + y == 10) && x > 2 && x < 8
            return Carreau(base, reflet ? 3 : 0, em: 0.08, br: 0.9)
        case B.ambre: let n = nb(3, 1); return Carreau(base, a > 0.9 ? 3 : paliers(n, 0.38, 0.62), em: 0.3 + n * 0.6, br: 0.8)
        case B.eclat: return Carreau(base, (x + y * 2) % 6 < 2 ? 2 : 0, em: 0.7 + a * 0.3, br: 0.9)
        case B.souffleur: let o = Int(carre) % 3 == 0; return Carreau(base, o ? 1 : -1, em: o ? 0.7 : 0.1, br: 0.4)
        case B.tresse:
            // Brins croisés : chaque maille de 4 carreaux alterne le sens du brin.
            let cx = x / 4, cy = y / 4, horiz = (cx + cy) % 2 == 0, k = horiz ? y % 4 : x % 4
            return Carreau(base, k == 0 ? -2 : k == 3 ? -1 : k == 1 ? 1 : 0, br: 0.14, h: k == 0 ? -1 : 0.3)
        case B.ondulee:
            // Briques : joints creux, rangs décalés d'une demi-brique.
            let rang = y / 4, dec = rang % 2 == 0 ? 0 : 4
            if y % 4 == 0 || (x + dec) % 8 == 0 { return Carreau(0xd8c4ae, -2, br: 0.05, h: -1) }
            return Carreau(base, Int(al(4, (x + dec) / 8, rang) * 3) - 1 + (a > 0.92 ? 1 : 0), br: 0.12)
        case B.lanterne:
            if carre > 5.6 || x == 7 || x == 8 || y == 7 || y == 8 { return Carreau(0x6b5a48, bord ? -2 : -1, br: 0.5, h: 0.6) }
            return Carreau(base, 2, em: 1, br: 0.6)
        case B.vitrail:
            if (x + y) % 8 == 0 || (x - y + 16) % 8 == 0 { return Carreau(0x4a4458, -2, br: 0.6, h: 0.6) }
            return Carreau(base, Int(al(4, (x + y) / 8, (x - y + 16) / 8) * 3) - 1, em: 0.25, br: 0.9)
        case B.socle:
            // Pierre de taille : grands blocs dressés, arêtes marquées.
            if x == 0 || y == 0 { return Carreau(base, -2, br: 0.2, h: -1) }; if x == 1 || y == 1 { return Carreau(base, 1, br: 0.3) }
            return Carreau(base, a < 0.07 ? -1 : paliers(nb(2, 1), 0.3, 0.8), br: 0.3)
        case B.coeur: let o = abs(dx) + abs(dy); return Carreau(base, o < 4 ? 2 : Int(o) % 4 == 0 ? 1 : -1, em: o < 4 ? 0.25 : 0, br: 0.8)
        case B.coeurVif: let o = abs(dx) + abs(dy); return Carreau(base, o < 4 ? 3 : Int(o) % 4 == 0 ? 2 : 0, em: 0.85 + a * 0.15, br: 0.9)
        case B.poli:
            if bord { return Carreau(base, -2, br: 0.5, h: -0.6) }
            return Carreau(base, carre > 5.4 && carre < 6.6 ? 2 : a > 0.94 ? 1 : 0, br: 0.7)
        case B.cuivre: return minerai(plaques(3, 3, MATIERES[B.feuilletee].couleur), 0.6, em: 0.24)
        case B.etoilite: return minerai(plaques(4, 3, MATIERES[B.basalte].couleur, joint: -3, br: 0.3), 0.64, em: 0.45)
        case B.rideau: return Carreau(base, x % 4 == 0 ? -1 : x % 4 == 2 ? 1 : 0, em: 0.2, br: 0.3)
        case B.nid: let cerne = Int(rayon * 1.1) % 2 == 0; return Carreau(base, cerne ? 1 : a > 0.9 ? -2 : -1, br: 0.08, h: cerne ? 0.4 : -0.4)
        case B.eau: return Carreau(base, 0, br: 1)
        case B.etabli:
            // Plateau de planches, un diapason incrusté dessus ; flancs à montants sombres.
            if face == dessus {
                if bord { return Carreau(0x6b4a34, -1, br: 0.2) }
                let fourche = (x == 5 || x == 10) && y >= 7 && y <= 12 || y == 7 && x >= 5 && x <= 10 || (x == 7 || x == 8) && y >= 2 && y <= 7
                if fourche { return Carreau(0x4f9d8f, 2, em: 0.2, br: 0.9, h: 0.6) }
                return Carreau(base, x % 4 == 0 ? -2 : Int(al(4, x / 4, 0) * 3) - 1, br: 0.2, h: x % 4 == 0 ? -1 : 0)
            }
            if face == dessous { return Carreau(0x6b4a34, x % 4 == 0 ? -2 : 0) }
            if y >= 12 { return Carreau(base, y == 12 ? -2 : y == 15 ? 1 : 0, br: 0.2) }
            if x < 3 || x > 12 { return Carreau(0x6b4a34, x == 2 || x == 13 ? -2 : 0) }
            return Carreau(0x3a3038, y == 6 || y == 7 ? 1 : -1, br: 0.05, h: -1)
        case B.atre:
            // Pierres appareillées ; une gueule où rougeoie la braise ; un lit de braises sur le dessus.
            if face == dessus {
                if carre > 5.5 { return plaques(4, 3, base) }
                return Carreau(a > 0.6 ? 0xffb347 : 0xe2572b, a > 0.6 ? 2 : 0, em: 0.5 + a * 0.5, br: 0.4, h: -1)
            }
            if face == flanc && x >= 4 && x <= 11 && y >= 2 && y <= 9 && !(y == 9 && (x == 4 || x == 11)) {
                if y <= 4 { return Carreau(a > 0.5 ? 0xffb347 : 0xe2572b, a > 0.5 ? 2 : 0, em: 0.6 + a * 0.4, br: 0.4, h: -1) }
                return Carreau(0x2a2226, a > 0.85 ? 1 : -1, em: a > 0.93 ? 0.5 : 0.04, br: 0.05, h: -1)
            }
            return plaques(4, 3, base)
        case B.malle:
            // Vannerie de ruban tressé, ceinte d'une bande claire ; un fermoir qui luit comme une goutte de brume.
            if face == flanc && (y == 10 || y == 11) {
                if x == 7 || x == 8 { return Carreau(0xd9f2e6, 3, em: 0.6, br: 0.9, h: 0.8) }
                return Carreau(0xd8c4ae, y == 10 ? -1 : 1, br: 0.5, h: 0.5)
            }
            if face != flanc && (bord || x == 7 || x == 8) { return Carreau(0xd8c4ae, bord ? -1 : 1, br: 0.5, h: 0.5) }
            let horiz = (x / 2 + y / 2) % 2 == 0, k = horiz ? y % 2 : x % 2
            return Carreau(base, k == 0 ? -1 : 1, br: 0.14, h: k == 0 ? -0.5 : 0.3)
        default: return Carreau(base, paliers(nb(3, 1), 0.36, 0.64))
        }
    }

    /// Le carreau (x, y) de la matière m ; y monte avec la hauteur du bloc sur les flancs.
    private static func carreau(_ m: Int, _ face: Int, _ x: Int, _ y: Int) -> Carreau {
        let G = grille, base = MATIERES[m].couleur
        func al(_ s: Int, _ a: Int, _ b: Int) -> Double { hash(m * 131 + s, ((a % G) + G) % G, ((b % G) + G) % G) }
        func nbp(_ f: Int, _ s: Int, _ i: Int, _ j: Int) -> Double { bp(m * 97 + s, (Double(i) + 0.5) / Double(G) * Double(f), (Double(j) + 0.5) / Double(G) * Double(f), f) }
        func nb(_ f: Int, _ s: Int) -> Double { nbp(f, s, x, y) }
        let a = al(2, x, y), dx = Double(x) - 15.5, dy = Double(y) - 15.5, rayon = hypot(dx, dy), carre = max(abs(dx), abs(dy))
        /// Cellule la plus proche sur une trame de 8 : numéro, écart au germe, distance au joint.
        func cellule(_ s: Int, _ i: Int, _ j: Int) -> (id: Int, ex: Double, ey: Double, joint: Double) {
            var d1 = 1e9, d2 = 1e9, id = 0, ex = 0.0, ey = 0.0; let gi = Int((Double(i) / 8).rounded(.down)), gj = Int((Double(j) / 8).rounded(.down))
            for b in gj - 1...gj + 1 { for c in gi - 1...gi + 1 {
                let ka = ((c % 4) + 4) % 4, kb = ((b % 4) + 4) % 4
                let px = Double(c * 8) + 1.5 + hash(m * 97 + s, ka, kb) * 5 - Double(i), py = Double(b * 8) + 1.5 + hash(m * 97 + s + 1, ka, kb) * 5 - Double(j), d = hypot(px, py)
                if d < d1 { d2 = d1; d1 = d; id = ka + kb * 4; ex = px; ey = py } else if d < d2 { d2 = d }
            } }
            return (id, ex, ey, d2 - d1)
        }
        func terre(_ c: UInt32 = MATIERES[B.terreau].couleur) -> Carreau {
            let n = bp(B.terreau * 97 + 1, (Double(x) + 0.5) / 32 * 4, (Double(y) + 0.5) / 32 * 4, 4)
            var t = n < 0.36 ? -1 : n > 0.66 ? 1 : 0
            // Petits cailloux de deux carreaux, ombrés dessous.
            let p = hash(B.terreau * 131 + 2, x / 2, y), q = hash(B.terreau * 131 + 2, x / 2, (y + 1) % 32)
            if p > 0.95 { t = 2 } else if q > 0.95 { t = -2 } else if hash(B.terreau * 131 + 3, x, y) < 0.06 { t -= 1 }
            return Carreau(c, t, br: 0.05, h: p > 0.95 ? 0.5 : 0)
        }
        /// Coussins de mousse : des dômes serrés, clairs au sommet, sombres dans les creux.
        func coussin(_ fleur: Bool) -> Carreau {
            let c = cellule(3, x, y), d = hypot(c.ex, c.ey)
            if fleur && a > 0.9 { return Carreau(0xe6b4dc, 2, br: 0.1, h: 0.8) }
            return Carreau(base, c.joint < 0.55 ? -1 : d < 1.3 ? 2 : d < 2.6 ? 1 : a < 0.08 ? -1 : a > 0.94 ? 1 : 0, br: 0.05, h: c.joint < 0.55 ? -0.3 : 0.3)
        }
        /// La mousse déborde du dessus en lobes ronds ; par endroits un filament pend, perlé de rosée.
        func couvert(_ fleur: Bool) -> Carreau {
            if face == dessus { return coussin(fleur) }; if face == dessous { return terre() }
            let d = G - 1 - y, lobe = x / 8, lx = Double(x % 8) - 3.5
            let prof = 3 + Int(al(3, lobe, 0) * 3) + Int(max(0, 16 - lx * lx).squareRoot() * 1.3)
            if d < prof {
                if fleur && a > 0.9 { return Carreau(0xe6b4dc, 2, br: 0.1, h: 0.8) }
                return Carreau(base, d >= prof - 1 ? -2 : d < 2 ? 1 : a > 0.88 ? 2 : a < 0.1 ? -1 : 0, br: 0.05, h: 0.6)
            }
            let fil = al(4, lobe, 1) > 0.45 && x % 8 == 3 + lobe % 2, bout = prof + 4 + Int(al(5, lobe, 2) * 7)
            if fil && d < bout { return Carreau(base, -1, br: 0.05, h: 0.4) }
            if fil && d == bout { return Carreau(0xd9f2e6, 3, em: 0.55, br: 0.9, h: 0.8) }
            var c = terre(); if d == prof { c.t = min(c.t, -1) }; return c
        }
        /// Roche feuilletée : de fines strates ondulées sur le flanc, des feuillets en courbes de niveau sur le dessus.
        func feuillets(_ c: UInt32) -> Carreau {
            if face != flanc {
                func k(_ i: Int, _ j: Int) -> Int { Int(nbp(3, 3, i, j) * 8) }
                let v = k(x, y); if v != k(x + 1, y) || v != k(x, y + 1) { return Carreau(c, -2, br: 0.08, h: -1) }
                return Carreau(c, v % 3 - 1 + (a > 0.94 ? 1 : 0), br: 0.16)
            }
            let yy = (y + Int(nbp(2, 7, x, 0) * 2.4)) % G, hauteurs = [3, 2, 4, 2, 3, 5, 2, 3, 4, 4]; var bas = 0, rang = 0
            for (i, hh) in hauteurs.enumerated() where yy >= bas + hh { bas += hh; rang = i + 1 }
            if yy == bas { return Carreau(c, -2, br: 0.08, h: -1) }
            if rang % 3 == 1 && al(7, x, rang) > 0.93 { return Carreau(c, -2, br: 0.08, h: -0.6) }
            return Carreau(c, Int(al(4, rang, 0) * 3) - 1 + (a > 0.93 ? 1 : a < 0.05 ? -1 : 0), br: 0.16)
        }
        /// Basalte : des orgues sur le flanc, leurs têtes à pans sur le dessus.
        func orgues(_ c: UInt32) -> Carreau {
            if face != flanc {
                let q = cellule(3, x, y); if q.joint < 0.8 { return Carreau(c, -3, br: 0.1, h: -1) }
                return Carreau(c, Int(hash(m * 97 + 9, q.id, 0) * 3) - 1 + (hypot(q.ex, q.ey) < 1.5 ? 1 : 0), br: 0.3)
            }
            let largeurs = [5, 4, 6, 5, 4, 4, 4]; var g = 0, col = 0
            for (i, l) in largeurs.enumerated() where x >= g + l { g += l; col = i + 1 }
            if x == g { return Carreau(c, -3, br: 0.1, h: -1) }; if x == g + 1 { return Carreau(c, 1, br: 0.3) }
            return Carreau(c, Int(al(4, col, 0) * 3) - 1 + (al(5, col, y / 9) > 0.8 ? 1 : 0) + (a < 0.04 ? -1 : 0), br: 0.3)
        }
        /// Cristaux en éclats dressés, qui luisent dans leur roche.
        func cristaux(_ hote: Carreau, em: Double) -> Carreau {
            let q = cellule(11, x, y); if hash(m * 97 + 13, q.id, 0) < 0.42 { return hote }
            let e = abs(q.ex) * 1.7 + abs(q.ey) * 0.62
            if e < 1.0 { return Carreau(base, 3, em: min(1, em * 1.6), br: 0.95, h: 1) }
            if e < 2.5 { return Carreau(base, q.ex > 0 ? 1 : -1, em: em, br: 0.9, h: 0.7) }
            if e < 3.3 { var c = hote; c.t = -3; c.h = -0.6; return c }
            return hote
        }
        switch m {
        case B.mousse: return couvert(false)
        case B.lilas: return couvert(true)
        case B.terreau: return terre(base)
        case B.feuilletee: return feuillets(base)
        case B.basalte: return orgues(base)
        case B.cuivre: return cristaux(feuillets(MATIERES[B.feuilletee].couleur), em: 0.3)
        case B.etoilite: return cristaux(orgues(MATIERES[B.basalte].couleur), em: 0.5)
        case B.ruban:
            if face != flanc { // bout coupé : écorce autour, cernes au cœur
                if carre > 13.4 { return Carreau(base, a > 0.5 ? -1 : -2, br: 0.08) }
                return Carreau(0xc9a878, rayon < 1.6 ? -2 : Int(rayon * 0.62) % 2 == 0 ? 1 : -1, br: 0.14, h: 0.4)
            }
            // Le bois-ruban s'enroule : des rubans d'écorce en biais, un clair, un sombre, cousus d'un liseré.
            let k = (x + y) % 8, clair = ((x + y) / 8) % 2 == 0, fibre = al(3, (x + y) % G, (x - y + G) / 3) > 0.86
            return Carreau(clair ? 0x9a7352 : base, [-3, -1, 1, 2, 1, 0, 0, -1][k] + (fibre && k > 1 ? -1 : 0), br: 0.1, h: k == 0 ? -1 : k < 4 ? 0.5 : 0)
        case B.voile, B.rousse:
            // Feuilles-voiles : des écailles qui se recouvrent, bord éclairé, nervure au milieu.
            let rang = y / 8, cx = Double((x + (rang % 2) * 4) % 8) - 3.5, r = hypot(cx, 7.5 - Double(y % 8))
            let t = r > 7.2 ? -3 : r > 6.2 ? 2 : abs(cx) < 0.6 && r > 1.5 ? -1 : r < 3 ? -1 : a > 0.9 ? 1 : 0
            return Carreau(base, t, em: 0.02, br: 0.18, h: r > 7.2 ? -1 : r > 6.2 ? 0.6 : 0)
        default:
            // Matières façonnées : le dessin sur 16, affiné d'un grain discret.
            var c = motif16(m, face, x / 2, y / 2)
            if c.em < 0.5 && m != B.eau && m != B.verre && al(8, x, y) > 0.93 { c.t += c.t < 2 ? 1 : -1 }
            return c
        }
    }

    public init() {
        let N = Textures.cote, G = Textures.grille, E = N / G, K = N * N, C = NB * Textures.faces
        nonisolated(unsafe) let c = UnsafeMutablePointer<UInt8>.allocate(capacity: K * 4 * C), r = UnsafeMutablePointer<UInt8>.allocate(capacity: K * 4 * C)
        c.initialize(repeating: 0, count: K * 4 * C); r.initialize(repeating: 0, count: K * 4 * C)
        DispatchQueue.concurrentPerform(iterations: C) { k in
            let m = k / Textures.faces, face = k % Textures.faces
            if m == 0 { return }
            let grille = (0..<G * G).map { Textures.carreau(m, face, $0 % G, $0 / G) }
            func ca(_ x: Int, _ y: Int) -> Carreau { grille[((y + G) % G) * G + (x + G) % G] }
            func haut(_ x: Int, _ y: Int) -> Double { let q = ca(x, y); return Double(q.t) * 0.5 + q.h }
            for j in 0..<N { for i in 0..<N {
                let o = (k * K + j * N + i) * 4, x = i / E, y = j / E, q = ca(x, y), t = Double(q.t)
                // Les clairs tirent vers le chaud, les sombres vers le froid : la matière garde du relief sans bruit.
                let R = Double((q.c >> 16) & 255), Gv = Double((q.c >> 8) & 255), Bl = Double(q.c & 255), f = max(0.2, 1 + t * 0.085)
                c[o] = UInt8(min(255, R * f * (1 + t * 0.014))); c[o + 1] = UInt8(min(255, Gv * f)); c[o + 2] = UInt8(min(255, Bl * f * (1 - t * 0.022))); c[o + 3] = UInt8(min(1, q.em) * 255)
                // Un fin biseau au bord de chaque carreau : la lumière accroche les marches entre deux tons.
                let u = i % E, v = j % E
                let px = u == 0 ? haut(x, y) - haut(x - 1, y) : u == E - 1 ? haut(x + 1, y) - haut(x, y) : 0
                let py = v == 0 ? haut(x, y) - haut(x, y - 1) : v == E - 1 ? haut(x, y + 1) - haut(x, y) : 0
                r[o] = UInt8(min(255, max(0, 128 - px * 46))); r[o + 1] = UInt8(min(255, max(0, 128 - py * 46))); r[o + 2] = 200; r[o + 3] = UInt8(min(1, max(0, q.br)) * 255)
            } }
        }
        couleur = Array(UnsafeBufferPointer(start: c, count: K * 4 * C)); relief = Array(UnsafeBufferPointer(start: r, count: K * 4 * C))
        c.deallocate(); r.deallocate()
    }
}
