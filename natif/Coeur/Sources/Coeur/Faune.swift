import Foundation

public final class Creature {
    public enum Espece: CaseIterable { case lampillon, dodeline, voilier }
    public let espece: Espece
    var x, y, z: Double, cap = alea() * 6.28, orient = 0.0, but = 0.0, suit = 0.0, don = false, roulis = 0.0, allure = 0.0
    let phase = alea() * 100, teinte = [0xffc37a, 0xff9f9a, 0x9ff0dc, 0xd3b1ff].randomElement()! as UInt32, cx, cy, cz: Double
    init(_ e: Espece, _ x: Double, _ y: Double, _ z: Double) { espece = e; self.x = x; self.y = y; self.z = z; cx = x; cy = y; cz = z; orient = cap }
    public var nom: String { switch espece { case .lampillon: "le lampillon"; case .dodeline: "la dodeline"; case .voilier: "le voilier des brumes" } }

    /// Assemble le corps, animé d'après le temps et l'allure.
    func pieces(_ t0: Double, _ o: inout Pieces) {
        let t = t0 + phase, base = M4.t(x, y, z) * .ry(orient) * .rz(roulis)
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
            let v = allure, c = base * .t(0, 0.48 + sin(t * (v > 0.1 ? 9 : 2)) * 0.03, 0) * .rz(sin(t * 9) * 0.035 * v)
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
    /// Peuple les alentours, hors du champ immédiat.
    private func peuple(_ px: Double, _ pz: Double) {
        func n(_ e: Creature.Espece) -> Int { liste.reduce(0) { $0 + ($1.espece == e ? 1 : 0) } }
        let a = alea() * 6.283, d = 22 + alea() * 45, x = Double(bas(px + cos(a) * d)) + 0.5, z = Double(bas(pz + sin(a) * d)) + 0.5
        if n(.voilier) < 3 { liste.append(Creature(.voilier, px + cos(a) * 70, 74 + alea() * 20, pz + sin(a) * 70)); return }
        guard monde.charge(x, z), let y = monde.solSous(x, 103, z), !monde.eau(x, y, z) else { return }
        if n(.dodeline) < 7 { liste.append(Creature(.dodeline, x, y, z)) } else if n(.lampillon) < 10 { liste.append(Creature(.lampillon, x, y + 2 + alea() * 3, z)) }
    }
    func actualise(_ t: Double, _ dt: Double, _ p: V3) {
        if liste.count < 20 && alea() < dt * 6 { peuple(p.x, p.z) }
        liste.removeAll { !bouge($0, t, dt, p) }
    }
    private func bouge(_ c: Creature, _ t: Double, _ dt: Double, _ p: V3) -> Bool {
        let dx = p.x - c.x, dz = p.z - c.z, dist = hypot(dx, dz)
        if dist > 130 { return false }
        c.suit = max(0, c.suit - dt)
        if t > c.but { c.but = t + 2 + alea() * 4; if c.espece != .voilier { c.cap += (alea() - 0.5) * 3 } }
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
        }
        let nx = c.x - sin(c.cap) * v * dt, nz = c.z - cos(c.cap) * v * dt
        if c.espece == .dodeline {
            // Une dodeline évite l'eau et les à-pics, et ne grimpe qu'un bloc.
            if let s = monde.solSous(nx, c.y + 1.2, nz), s >= c.y - 2.2, !monde.eau(nx, s, nz), !monde.solide(bas(nx), bas(s), bas(nz)) { c.x = nx; c.z = nz } else { c.cap += 2 * dt + (v > 0 ? 0.6 : 0) }
            if let sol = monde.solSous(c.x, c.y + 1.2, c.z) { c.y += (sol - c.y) * min(1, dt * 12) } else { c.y -= dt * 8; if c.y < 0 { return false } }
        } else { c.x = nx; c.z = nz }
        c.orient += angle(c.cap - c.orient) * min(1, dt * 5); c.allure += ((v > 0 ? 1 : 0) - c.allure) * min(1, dt * 6)
        return true
    }
    func proche(_ o: V3, _ d: V3, _ max: Double = 4.5) -> Creature? {
        var best: Creature?, bd = max
        for c in liste where c.espece != .voilier { let v = V3(c.x, c.y + (c.espece == .dodeline ? 0.5 : 0), c.z) - o, l = norme(v); if l < bd && pscal(v, d) / l > 0.9 { bd = l; best = c } }
        return best
    }
    func pieces(_ t: Double, _ p: V3, _ o: inout Pieces) { for c in liste where hypot(c.x - p.x, c.z - p.z) < 120 { o.ciel = c.espece == .voilier || !monde.couvert(c.x, c.y + 1, c.z) ? 1 : 0.35; c.pieces(t, &o) } }
}
