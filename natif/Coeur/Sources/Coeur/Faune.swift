import Foundation

public final class Creature {
    public enum Espece: CaseIterable { case lampillon, dodeline, voilier, mouton, vache, poule, cochon, chien }
    /// Les bêtes qui marchent au sol.
    public var terrestre: Bool { espece != .lampillon && espece != .voilier }
    public let espece: Espece
    var x, y, z: Double, cap = alea() * 6.28, orient = 0.0, but = 0.0, suit = 0.0, don = false, roulis = 0.0, allure = 0.0, pret = 0.0, veille = 0.0, alerte = 0.0
    let phase = alea() * 100, teinte = [0xffc37a, 0xff9f9a, 0x9ff0dc, 0xd3b1ff].randomElement()! as UInt32, cx, cy, cz: Double
    init(_ e: Espece, _ x: Double, _ y: Double, _ z: Double) { espece = e; self.x = x; self.y = y; self.z = z; cx = x; cy = y; cz = z; orient = cap }
    public var nom: String { switch espece { case .lampillon: "le lampillon"; case .dodeline: "la dodeline"; case .voilier: "le voilier des brumes"; case .mouton: "le mouton des brumes"; case .vache: "la vache des landes"; case .poule: "la poule rousse"; case .cochon: "le cochon fouisseur"; case .chien: "le chien de brume" } }
    /// Le geste proposé au joueur.
    public var geste: String { switch espece { case .mouton: "Peigner \(nom)"; case .vache: "Boire le lait de \(nom)"; case .cochon: "Flatter \(nom)"; case .chien: "Appeler \(nom)"; default: "Saluer \(nom)" } }

    /// Assemble le corps, animé d'après le temps et l'allure.
    func pieces(_ t0: Double, _ o: inout Pieces) {
        let t = t0 + phase, base = M4.t(x, y, z) * .ry(orient) * .rz(roulis)
        let v = allure, broute = v < 0.15 && sin(t * 0.37) > 0.25
        /// Quatre pattes qui vont par diagonales.
        func pattes(_ ex: Double, _ ez: Double, _ haut: Double, _ r: Double, _ c: UInt32, _ pied: UInt32, _ cadence: Double) {
            for i in 0..<4 {
                let gauche = i % 2 == 0, avant = i < 2
                let p = base * .t(gauche ? -ex : ex, haut, avant ? -ez : ez) * .rx(sin(t * cadence + (gauche == avant ? 0 : .pi)) * 0.55 * v)
                o.met(.cylindre, p * .rx(.pi) * .e(r, haut - 0.04, r), c); o.met(.boule, p * .t(0, -haut + 0.05, -0.01) * .e(r * 1.25, 0.05, r * 1.45), pied)
            }
        }
        func yeux(_ tete: M4, _ ex: Double, _ ey: Double, _ ez: Double, _ r: Double, _ c: UInt32 = 0x24304a) {
            let clin = sin(t * 0.9) > 0.985 ? 0.15 : 1.0
            for s in [-1.0, 1] { o.met(.boule, tete * .t(s * ex, ey, ez) * .e(r, r * clin, r * 0.8), c) }
        }
        switch espece {
        case .lampillon: // petite méduse-lanterne portée par l'air
            let p = sin(t * 2.6)
            o.met(.boule, base * .t(0, 0.12, 0) * .e(0.13, 0.13, 0.13), 0xfff2c4, 2.4)
            for i in 0..<6 {
                let a = Double(i) / 6 * 6.283, f = base * .t(cos(a) * 0.25, 0, sin(a) * 0.25)
                // Chaque filament ondule en trois segments.
                var m = f; for k in 0..<3 { m = m * .rx(sin(t * 2 + Double(i) - Double(k) * 0.7) * 0.28) * .rz(cos(t * 1.7 + Double(i) - Double(k)) * 0.22); o.met(.cylindre, m * .rx(.pi) * .e(0.02 - Double(k) * 0.004, 0.2, 0.02 - Double(k) * 0.004), teinte, 0.6); m = m * .t(0, -0.2, 0) }
            }
            o.met(.cloche, base * .e(1 + p * 0.09, 1 - p * 0.1, 1 + p * 0.09), teinte, 0.4, a: 0.8)
        case .dodeline: // dôme à six pattes couvert de mousse, avec deux antennes à bulle
            let c = base * .t(0, 0.48 + sin(t * (v > 0.1 ? 9 : 2)) * 0.03, 0) * .rz(sin(t * 9) * 0.035 * v)
            o.met(.boule, c * .t(0, 0.02, 0) * .e(0.62, 0.52, 0.74), 0x7fb383); o.met(.boule, c * .t(0, -0.1, 0) * .e(0.54, 0.24, 0.66), 0xf3dccb)
            for i in 0..<9 { let a = Double(i) * 0.7 + 0.2, r = 0.05 + Double(i % 3) * 0.025; o.met(.boule, c * .t(cos(a) * 0.38, 0.4 + sin(t * 2 + a) * 0.01, sin(a) * 0.46) * .e(r, r, r), i % 2 == 1 ? 0xf0b85a : 0xe98a78, 0.12) }
            for i in 0..<12 { let a = Double(i) * 2.4, r = 0.18 + Double(i % 4) * 0.1; o.met(.plume, c * .t(cos(a) * r, 0.47, sin(a) * r) * .ry(a) * .rz(sin(t * 1.6 + a) * 0.15) * .e(0.45, 0.45, 0.6), 0x6f9a5b) }
            let tete = c * .t(0, 0.06, -0.78) * .rz(sin(t * 1.3) * 0.2) * .rx(sin(t * 0.7) * 0.12), clin = sin(t * 0.9) > 0.985 ? 0.15 : 1.0
            o.met(.boule, tete * .e(0.3, 0.26, 0.28), 0xf3dccb)
            for s in [-1.0, 1] {
                o.met(.boule, tete * .t(s * 0.14, 0.06, -0.24) * .e(0.045, 0.05 * clin, 0.04), 0x24304a); o.met(.boule, tete * .t(s * 0.19, -0.05, -0.2) * .e(0.05, 0.035, 0.03), 0xeb9f91)
                let a = tete * .t(s * 0.1, 0.2, -0.04) * .rz(-s * (0.3 + sin(t * 2 + s) * 0.1)) * .rx(-0.2)
                o.met(.cylindre, a * .e(0.018, 0.34, 0.018), 0xf3dccb); o.met(.boule, a * .t(0, 0.38, 0) * .e(0.06, 0.06, 0.06), 0x9ff0dc, 1.2)
            }
            for i in 0..<6 {
                let p = base * .t(i % 2 == 1 ? 0.4 : -0.4, 0.42, (Double(i / 2) - 1) * 0.42) * .rx(sin(t * 9 + Double(i % 2 == 1 ? i : i + 3) * 2.1) * 0.6 * v)
                o.met(.cylindre, p * .rx(.pi) * .e(0.085, 0.3, 0.085), 0xd9b6a8); o.met(.boule, p * .t(0, -0.32, -0.03) * .e(0.11, 0.08, 0.13), 0xc49a8c)
            }
        case .mouton: // toison en nuage qui retient la brume, tête ardoise, cornes enroulées
            let c = base * .t(0, 0.62 + sin(t * 14) * 0.012 * v, 0)
            o.met(.boule, c * .e(0.34, 0.3, 0.46), 0xe9eff0, 0.06)
            for i in 0..<11 { let a = Double(i) * 0.9, r = 0.15 + Double(i % 3) * 0.02; o.met(.boule, c * .t(cos(a) * 0.24, 0.1 + Double(i % 4) * 0.05, sin(a) * 0.34) * .e(r, r, r), i % 2 == 0 ? 0xf4f7f7 : 0xdfe8ea, 0.06) }
            for i in 0..<6 { let a = Double(i) * 1.9 + 0.4, k = 0.5 + 0.5 * sin(t * 2.2 + a * 3); o.met(.boule, c * .t(cos(a) * 0.36, 0.18 + sin(a * 2) * 0.12, sin(a) * 0.44) * .e(0.022, 0.022, 0.022), 0x9ff0dc, Float(0.6 + k * 1.6)) }
            o.met(.boule, c * .t(0, 0.02, 0.5) * .e(0.08, 0.08, 0.08), 0xf4f7f7, 0.06)
            let tete = c * .t(0, 0.1, -0.5) * .rx(broute ? 0.95 + sin(t * 5) * 0.06 : sin(t * 0.8) * 0.1)
            o.met(.boule, tete * .t(0, 0, -0.06) * .e(0.12, 0.14, 0.19), 0x4b4a5e); o.met(.boule, tete * .t(0, 0.13, 0.02) * .e(0.13, 0.1, 0.12), 0xf4f7f7, 0.06)
            yeux(tete, 0.09, 0.04, -0.14, 0.03, 0xffd27a)
            for s in [-1.0, 1] {
                o.met(.boule, tete * .t(s * 0.16, 0.02, 0.02) * .rz(-s * 0.5) * .e(0.09, 0.028, 0.05), 0x4b4a5e)
                o.met(.tore, tete * .t(s * 0.13, 0.1, 0.06) * .ry(.pi / 2 + s * 0.25) * .e(0.085, 0.085, 0.11), 0xd8b48a)
            }
            pattes(0.16, 0.25, 0.36, 0.042, 0x4b4a5e, 0x2e2d3a, 14)
        case .vache: // grande bête rousse à longs poils, ceinture crème, cornes en lyre
            let c = base * .t(0, 0.98 + sin(t * 9) * 0.014 * v, 0)
            o.met(.boule, c * .e(0.42, 0.42, 0.74), 0xa8623a); o.met(.boule, c * .e(0.432, 0.432, 0.27), 0xf0e2c8)
            for i in 0..<12 { let s = i % 2 == 0 ? -1.0 : 1.0, z = (Double(i / 2) - 2.5) * 0.24; o.met(.boule, c * .t(s * 0.36, -0.22, z) * .rz(s * 0.25 + sin(t * 1.4 + z * 5) * 0.05) * .e(0.07, 0.2, 0.1), abs(z) < 0.2 ? 0xe6d5b8 : 0x8f4f2e) }
            let q = c * .t(0, 0.18, 0.72) * .rx(0.25) * .rz(sin(t * 1.7) * 0.3)
            o.met(.cylindre, q * .rx(.pi) * .e(0.025, 0.6, 0.025), 0x8f4f2e); o.met(.boule, q * .t(0, -0.64, 0) * .e(0.06, 0.1, 0.06), 0xf0e2c8)
            let tete = c * .t(0, 0.2, -0.84) * .rx(broute ? 1.0 + sin(t * 4) * 0.05 : sin(t * 0.6) * 0.08) * .rz(sin(t * 0.5) * 0.06)
            o.met(.boule, tete * .e(0.2, 0.2, 0.25), 0xa8623a); o.met(.boule, tete * .t(0, -0.07, -0.2) * .e(0.15, 0.12, 0.13), 0xe8b4a2)
            for s in [-1.0, 1] {
                o.met(.boule, tete * .t(s * 0.05, -0.06, -0.32) * .e(0.022, 0.03, 0.015), 0x7a4a4a)
                o.met(.boule, tete * .t(s * 0.24, 0.06, 0.06) * .rz(-s * 0.3) * .e(0.11, 0.035, 0.06), 0x8f4f2e)
                let k = tete * .t(s * 0.15, 0.16, 0.04) * .rz(-s * 1.2)
                o.met(.cylindre, k * .e(0.036, 0.3, 0.036), 0xf0e2c8); o.met(.cone, k * .t(0, 0.29, 0) * .rz(s * 1.0) * .e(0.036, 0.24, 0.036), 0xe6d5b8)
            }
            for i in 0..<5 { o.met(.boule, tete * .t((Double(i) - 2) * 0.07, 0.14 - abs(Double(i) - 2) * 0.02, -0.14) * .rx(0.5) * .e(0.05, 0.11, 0.05), 0xf0e2c8) }
            yeux(tete, 0.15, 0.02, -0.16, 0.032)
            pattes(0.24, 0.5, 0.56, 0.07, 0x8f4f2e, 0x3a3038, 9)
        case .poule: // boule rousse, queue en éventail bleu canard, crête de corail
            let saut = abs(sin(t * 11)) * 0.03 * v, c = base * .t(0, 0.3 + saut, 0) * .rx(-0.12)
            o.met(.boule, c * .e(0.17, 0.16, 0.21), 0xc5703f); o.met(.boule, c * .t(0, -0.03, -0.1) * .e(0.14, 0.13, 0.13), 0xe2a36a)
            for s in [-1.0, 1] { o.met(.boule, c * .t(s * 0.15, 0.02, 0.02) * .rz(s * (0.1 + v * abs(sin(t * 11)) * 0.5)) * .e(0.04, 0.1, 0.15), 0x9a5230) }
            for i in 0..<5 { o.met(.cone, c * .t(0, 0.06, 0.15) * .rx(0.75 + sin(t * 2 + Double(i)) * 0.05) * .rz((Double(i) - 2) * 0.3) * .e(0.04, 0.3, 0.02), i % 2 == 0 ? 0x2f6f73 : 0x8a4a2e) }
            let pique = v < 0.15 ? pow(max(0, sin(t * 2.3)), 6) * 1.2 : sin(t * 11) * 0.12
            let tete = c * .t(0, 0.17, -0.15) * .rx(pique) * .t(0, 0.08, -0.03)
            o.met(.cylindre, c * .t(0, 0.1, -0.14) * .rx(pique * 0.6 - 0.2) * .e(0.05, 0.14, 0.05), 0xc5703f)
            o.met(.boule, tete * .e(0.085, 0.085, 0.09), 0xd98a52)
            for i in 0..<3 { o.met(.boule, tete * .t(0, 0.085 - abs(Double(i) - 1) * 0.015, (Double(i) - 1) * 0.045) * .e(0.02, 0.04, 0.03), 0xe8605a) }
            o.met(.boule, tete * .t(0, -0.07, -0.06) * .e(0.02, 0.035, 0.02), 0xe8605a)
            o.met(.cone, tete * .t(0, -0.01, -0.07) * .rx(-.pi / 2) * .e(0.03, 0.09, 0.025), 0xf0b85a)
            yeux(tete, 0.06, 0.02, -0.05, 0.016)
            for s in [-1.0, 1] {
                let p = base * .t(s * 0.06, 0.17 + saut, 0.01) * .rx(sin(t * 11 + s * 1.57) * 0.7 * v)
                o.met(.cylindre, p * .rx(.pi) * .e(0.014, 0.16, 0.014), 0xf0b85a); o.met(.boule, p * .t(0, -0.16, -0.03) * .e(0.035, 0.012, 0.05), 0xf0b85a)
            }
        case .cochon: // fouisseur trapu, groin long, oreilles tombantes, dos tacheté
            let c = base * .t(0, 0.42 + sin(t * 13) * 0.012 * v, 0)
            o.met(.boule, c * .e(0.29, 0.26, 0.45), 0xe3a898)
            for i in 0..<5 { let a = Double(i) * 1.3 + phase; o.met(.boule, c * .t(cos(a) * 0.16, 0.17, sin(a) * 0.26) * .e(0.11, 0.08, 0.13), 0x6b5a5e) }
            o.met(.tore, c * .t(0, 0.1, 0.46) * .ry(.pi / 2) * .rx(sin(t * 3) * 0.3) * .e(0.055, 0.055, 0.08), 0xd58f84)
            let tete = c * .t(0, 0.0, -0.46) * .rx(v < 0.15 ? 0.55 + sin(t * 7) * 0.07 : 0.15)
            o.met(.boule, tete * .e(0.19, 0.18, 0.2), 0xe3a898)
            o.met(.cylindre, tete * .t(0, -0.03, -0.12) * .rx(-.pi / 2) * .e(0.085, 0.17, 0.07), 0xd58f84); o.met(.boule, tete * .t(0, -0.03, -0.3) * .e(0.09, 0.075, 0.03), 0xc97f78)
            for s in [-1.0, 1] {
                o.met(.boule, tete * .t(s * 0.035, -0.03, -0.325) * .e(0.016, 0.022, 0.01), 0x7a4a4a)
                o.met(.boule, tete * .t(s * 0.14, 0.13, -0.08) * .rx(0.7) * .rz(-s * 0.35) * .e(0.09, 0.028, 0.12), 0xd58f84)
            }
            yeux(tete, 0.11, 0.05, -0.15, 0.024)
            pattes(0.16, 0.27, 0.22, 0.058, 0xd99a8c, 0x5a4a50, 13)
        case .chien: // long museau, oreilles dressées, poitrail clair ; sa truffe luit quand il flaire la brume
            let aguet = alerte > t0, c = base * .t(0, 0.5 + sin(t * 16) * 0.015 * v, 0) * .rx(aguet ? -0.08 : 0)
            o.met(.boule, c * .e(0.16, 0.18, 0.42), 0x7f8ba3); o.met(.boule, c * .t(0, -0.03, -0.25) * .e(0.15, 0.17, 0.17), 0xf1f1ec); o.met(.boule, c * .t(0, 0.02, 0.26) * .e(0.14, 0.15, 0.17), 0x6c7890)
            var q = c * .t(0, 0.1, 0.4) * .rx(aguet ? -0.3 : -1.0)
            for k in 0..<4 { q = q * .rz(sin(t * (suit > 0 ? 13 : 3) - Double(k) * 0.5) * (suit > 0 ? 0.35 : 0.12)); let r = 0.05 - Double(k) * 0.006; o.met(.cylindre, q * .e(r, 0.13, r), k == 3 ? 0xf1f1ec : 0x7f8ba3); q = q * .t(0, 0.12, 0) }
            let tete = c * .t(0, 0.22, -0.46) * .rz(aguet ? 0 : sin(t * 1.1) * 0.18) * .rx(aguet ? -0.15 : sin(t * 0.7) * 0.1)
            o.met(.cylindre, c * .t(0, 0.05, -0.34) * .rx(-0.7) * .e(0.085, 0.22, 0.085), 0x7f8ba3)
            o.met(.boule, tete * .e(0.125, 0.12, 0.14), 0x7f8ba3)
            o.met(.cylindre, tete * .t(0, -0.03, -0.08) * .rx(-.pi / 2) * .e(0.055, 0.2, 0.048), 0xf1f1ec); o.met(.boule, tete * .t(0, -0.01, -0.29) * .e(0.032, 0.028, 0.03), 0x24304a, aguet ? 0 : 0); o.met(.boule, tete * .t(0, -0.01, -0.3) * .e(0.02, 0.018, 0.018), 0x9ff0dc, aguet ? 2.6 : 0.5)
            for s in [-1.0, 1] { o.met(.cone, tete * .t(s * 0.075, 0.08, 0.03) * .rz(-s * (aguet ? 0.1 : 0.35)) * .e(0.048, aguet ? 0.2 : 0.16, 0.028), 0x6c7890) }
            yeux(tete, 0.075, 0.03, -0.1, 0.022, 0xffb84a)
            if don { o.met(.tore, c * .t(0, 0.12, -0.36) * .rx(.pi / 2 - 0.7) * .e(0.105, 0.105, 0.09), 0x9ff0dc, 0.9) }
            pattes(0.1, 0.3, 0.34, 0.038, 0x7f8ba3, 0xf1f1ec, 16)
        case .voilier: // grande raie planante aux ailes souples
            o.met(.aile, base, 0x7d8fc9, 0.05, p: 1, q: Float(t.truncatingRemainder(dividingBy: 1000)))
            o.met(.boule, base * .t(0, 0.05, 0) * .e(0.62, 0.3, 1.7), 0x5a6bab, 0.03)
            var q = base * .t(0, 0, 1.4); for k in 0..<5 { q = q * .ry(sin(t * 1.2 - Double(k) * 0.6) * 0.16); let r = 0.13 - Double(k) * 0.023; o.met(.cylindre, q * .rx(.pi / 2) * .e(r, 0.85, r), 0xffc37a, 0.4); q = q * .t(0, 0, 0.8) }
        }
    }
}

public final class Faune {
    public private(set) var liste: [Creature] = []
    private unowned let monde: Monde
    init(_ m: Monde) { monde = m }

    func expose(_ x: Double, _ y: Double, _ z: Double) {
        liste = [Creature(.dodeline, x + 1.4, y, z - 2.6), Creature(.lampillon, x - 1.4, y + 1.7, z - 2.8), Creature(.voilier, x, y + 12, z - 22)]
        liste[0].orient = 2.4; liste[2].orient = 0.6
    }
    func vide() { liste.removeAll() }
    /// Range les animaux de ferme devant le joueur, pour contrôler leur dessin.
    func ferme(_ x: Double, _ y: Double, _ z: Double) {
        liste = [Creature(.vache, x - 2.9, y, z - 4.4), Creature(.mouton, x - 1.3, y, z - 3.4), Creature(.cochon, x + 0.1, y, z - 3.0), Creature(.poule, x + 1.0, y, z - 2.3), Creature(.chien, x + 2.1, y, z - 3.3)]
        for (i, c) in liste.enumerated() { c.orient = 2.5 + Double(i) * 0.12; c.cap = c.orient; c.but = 1e9 }
    }
    /// Peuple les alentours, hors du champ immédiat.
    private func peuple(_ px: Double, _ pz: Double) {
        func n(_ e: Creature.Espece) -> Int { liste.reduce(0) { $0 + ($1.espece == e ? 1 : 0) } }
        let a = alea() * 6.283, d = 22 + alea() * 45, x = Double(bas(px + cos(a) * d)) + 0.5, z = Double(bas(pz + sin(a) * d)) + 0.5
        if n(.voilier) < 3 { liste.append(Creature(.voilier, px + cos(a) * 70, 74 + alea() * 20, pz + sin(a) * 70)); return }
        guard monde.charge(x, z), let y = monde.solSous(x, 103, z), !monde.eau(x, y, z) else { return }
        if n(.dodeline) < 5 { liste.append(Creature(.dodeline, x, y, z)); return }
        if n(.lampillon) < 8 { liste.append(Creature(.lampillon, x, y + 2 + alea() * 3, z)); return }
        // Les bêtes de ferme vont par petits troupeaux.
        let troupeaux: [(Creature.Espece, Int, Int)] = [(.mouton, 6, 3), (.poule, 5, 3), (.vache, 4, 2), (.cochon, 4, 2), (.chien, 2, 1)]
        guard let (e, _, groupe) = troupeaux.filter({ n($0.0) + $0.2 <= $0.1 }).randomElement() else { return }
        for k in 0..<groupe {
            let gx = x + Double(k % 2) * 1.6, gz = z + Double(k / 2) * 1.6 + Double(k) * 0.3
            if let gy = monde.solSous(gx, y + 3, gz), abs(gy - y) < 2.5, !monde.eau(gx, gy, gz) { liste.append(Creature(e, gx, gy, gz)) }
        }
    }
    func actualise(_ t: Double, _ dt: Double, _ p: V3) {
        if liste.count < 38 && alea() < dt * 6 { peuple(p.x, p.z) }
        liste.removeAll { !bouge($0, t, dt, p) }
    }
    private func bouge(_ c: Creature, _ t: Double, _ dt: Double, _ p: V3) -> Bool {
        let dx = p.x - c.x, dz = p.z - c.z, dist = hypot(dx, dz)
        if dist > 130 { return false }
        c.suit = max(0, c.suit - dt)
        if t > c.but { c.but = t + 2 + alea() * 4; if c.espece != .voilier && c.alerte < t { c.cap += (alea() - 0.5) * 3 } }
        if c.suit > 0 && dist > 2.5 { c.cap = atan2(-dx, -dz) }
        var v = 0.0
        switch c.espece {
        case .voilier: // grands cercles autour de son territoire
            v = 6; let a = atan2(c.z - c.cz, c.x - c.cx) + 0.31, tx = c.cx + cos(a) * 34, tz = c.cz + sin(a) * 34, e = angle(atan2(-(tx - c.x), -(tz - c.z)) - c.cap)
            c.cap += e * dt * 0.8; c.roulis = e * 0.5; c.y = c.cy + sin(t * 0.3 + c.phase) * 4
        case .lampillon:
            v = c.suit > 0 ? (dist < 2.5 ? 0 : 3.4) : 0.7
            let s = monde.solSous(c.x, c.y + 3, c.z), h = (c.suit > 0 ? p.y + 1.8 : (s ?? c.cy) + 2.6) + sin(t * 0.8 + c.phase) * 0.6
            c.y += (h - c.y) * dt * 0.9
        case .dodeline: v = c.suit > 0 ? (dist < 2.5 ? 0 : 2.8) : sin(c.but * 7) > 0 ? 1.1 : 0
        case .mouton: v = c.suit > 0 ? (dist < 2.5 ? 0 : 2.3) : sin(c.but * 7) > 0.2 ? 0.8 : 0
        case .vache: v = c.suit > 0 ? (dist < 3 ? 0 : 1.8) : sin(c.but * 7) > 0.5 ? 0.6 : 0
        case .poule: v = c.suit > 0 ? (dist < 2 ? 0 : 2.5) : sin(c.but * 7) > 0.1 ? 1.4 : 0
        case .cochon: v = c.suit > 0 ? (dist < 2.5 ? 0 : 2.3) : sin(c.but * 7) > 0.3 ? 0.9 : 0
        case .chien: v = c.alerte > t ? 0 : c.suit > 0 ? (dist < 2.8 ? 0 : dist > 9 ? 6.5 : 4.2) : sin(c.but * 7) > -0.2 ? 1.7 : 0
        }
        let nx = c.x - sin(c.cap) * v * dt, nz = c.z - cos(c.cap) * v * dt
        if c.terrestre {
            // Une dodeline évite l'eau et les à-pics, et ne grimpe qu'un bloc.
            if let s = monde.solSous(nx, c.y + 1.2, nz), s >= c.y - 2.2, !monde.eau(nx, s, nz), !monde.solide(bas(nx), bas(s), bas(nz)) { c.x = nx; c.z = nz } else { c.cap += 2 * dt + (v > 0 ? 0.6 : 0) }
            if let sol = monde.solSous(c.x, c.y + 1.2, c.z) { c.y += (sol - c.y) * min(1, dt * 12) } else { c.y -= dt * 8; if c.y < 0 { return false } }
        } else { c.x = nx; c.z = nz }
        c.orient += angle(c.cap - c.orient) * min(1, dt * 5); c.allure += ((v > 0 ? 1 : 0) - c.allure) * min(1, dt * 6)
        return true
    }
    func proche(_ o: V3, _ d: V3, _ max: Double = 4.5) -> Creature? {
        var best: Creature?, bd = max
        for c in liste where c.espece != .voilier { let v = V3(c.x, c.y + (c.terrestre ? (c.espece == .vache ? 0.9 : c.espece == .poule ? 0.3 : 0.5) : 0), c.z) - o, l = norme(v); if l < bd && pscal(v, d) / l > 0.9 { bd = l; best = c } }
        return best
    }
    func pieces(_ t: Double, _ p: V3, _ o: inout Pieces) { for c in liste where hypot(c.x - p.x, c.z - p.z) < 120 { o.ciel = c.espece == .voilier || !monde.couvert(c.x, c.y + 1, c.z) ? 1 : 0.35; c.pieces(t, &o) } }
}
