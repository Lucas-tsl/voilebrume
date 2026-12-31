import Foundation

public let T = 24, H = 104, MER = 34, MAILLE = 84.0
@inline(__always) public func idx(_ x: Int, _ y: Int, _ z: Int) -> Int { x + z * T + y * T * T }
public let BIOMES = ["Bocage", "Forêt des fuseaux", "Lande rousse", "Dunes d’argile", "Crêtes"]

public struct Site: Sendable { public let ci: Int, cj: Int, x: Int, z: Int, alt: Int, phare: Int?; let r = 34.0 }
public struct Phare: Sendable { public let n: Int, x: Int, y: Int, z: Int, cout: Int }
struct Case: Hashable { let i: Int, j: Int }
struct Colonne { let haut: Int, biome: Int, site: Site }
private struct Gouffre { let a: Double, haut: Int, ouvert: Bool }

/// Crée le pays à partir d'une graine. Une instance par fil d'exécution : ses mémoires ne sont pas partagées.
public final class Generateur {
    public let seed: Int
    private var memoSites: [Case: Site] = [:], memoGouffres: [Case: Gouffre] = [:], reperes: [(Case, Int)] = [], plateaux: [Site] = []
    private let couts = [3, 4, 5, 6, 8]

    public init(_ seed: Int) {
        self.seed = seed
        reperes = [(Case(i: 0, j: 0), -1)]
        let a0 = hash(seed, 7, 7) * .pi * 2, dist = [1.5, 2, 2.6, 3.1, 3.8]
        for n in 0..<5 {
            let a = a0 + (Double(n) * 2 * .pi * 2) / 5 + (hash(seed, n, 91) - 0.5) * 0.5
            let c = Case(i: arrondi(cos(a) * dist[n]), j: arrondi(sin(a) * dist[n]))
            if let k = reperes.firstIndex(where: { $0.0 == c }) { reperes[k].1 = n } else { reperes.append((c, n)) }
        }
        plateaux = reperes.map { site($0.0.i, $0.0.j) }
    }

    func site(_ ci: Int, _ cj: Int) -> Site {
        let k = Case(i: ci, j: cj)
        if let v = memoSites[k] { return v }
        let phare = reperes.first { $0.0 == k }?.1, j = phare == -1 ? 0 : MAILLE * 0.2
        let x = arrondi(Double(ci) * MAILLE + (hash(seed, ci, cj, 2) - 0.5) * 2 * j), z = arrondi(Double(cj) * MAILLE + (hash(seed, ci, cj, 3) - 0.5) * 2 * j)
        let h = arrondi(relief(Double(x), Double(z)))
        let v = Site(ci: ci, cj: cj, x: x, z: z, alt: phare != nil ? min(64, max(MER + 8, h)) : h, phare: phare)
        memoSites[k] = v
        return v
    }
    func sitesAutour(_ x: Double, _ z: Double) -> [Site] {
        let ci = arrondi(x / MAILLE), cj = arrondi(z / MAILLE)
        var out: [Site] = []; out.reserveCapacity(9)
        for i in -1...1 { for j in -1...1 { out.append(site(ci + i, cj + j)) } }
        return out
    }
    private func proche(_ x: Int, _ z: Int) -> Site {
        let ci = arrondi(Double(x) / MAILLE), cj = arrondi(Double(z) / MAILLE)
        var best = site(ci - 1, cj - 1), d = Int.max
        for i in -1...1 { for j in -1...1 { let s = site(ci + i, cj + j), l = (s.x - x) * (s.x - x) + (s.z - z) * (s.z - z); if l < d { d = l; best = s } } }
        return best
    }

    /// Relief brut : collines, chaînes de montagnes, vallées de rivières.
    private func relief(_ x: Double, _ z: Double) -> Double {
        let s = seed
        let monts = pente(0.02, 0.42, fbm2(s + 301, x * 0.0052, z * 0.0052, 2))
        let crete = 1 - abs(fbm2(s + 311, x * 0.016, z * 0.016, 3)) * 1.7
        let val = abs(fbm2(s + 321, x * 0.0048 + 9, z * 0.0048, 2))
        let c = max(0, crete)
        var h = 42 + fbm2(s + 331, x * 0.011, z * 0.011, 4) * 13 + monts * (c * c) * 44
        let lit = 1 - pente(0.012, 0.085 + monts * 0.02, val)
        h += (Double(MER) - 5 + bruit2(s + 341, x * 0.05, z * 0.05) * 1.5 - h) * lit
        return min(92, h)
    }
    public func haut(_ x: Int, _ z: Int) -> Int {
        var h = relief(Double(x), Double(z))
        for p in plateaux { let d = hypot(Double(x - p.x), Double(z - p.z)); if d < 34 { h += (Double(p.alt) - h) * (1 - pente(9, 34, d)) } }
        return arrondi(h)
    }
    public func biome(_ xi: Int, _ zi: Int, _ h: Int) -> Int {
        let s = seed, x = Double(xi), z = Double(zi)
        if Double(h) > 66 + bruit2(s + 351, x * 0.08, z * 0.08) * 4 { return 4 }
        let chaud = fbm2(s + 361, x * 0.0058, z * 0.0058, 2), humide = fbm2(s + 371, x * 0.0065, z * 0.0065, 2)
        // Le départ se fait toujours dans le bocage, où le bois est à portée de main.
        let k = pente(45, 110, hypot(x, z))
        if chaud * k > 0.27 { return 3 }
        return humide * k > 0.12 ? 1 : humide * k < -0.17 ? 2 : 0
    }
    func sol(_ x: Int, _ z: Int) -> Colonne { let h = haut(x, z); return Colonne(haut: h, biome: biome(x, z, h), site: proche(x, z)) }

    private func souffleurXZ(_ i: Site) -> (x: Int, z: Int) {
        let a = hash(seed, i.ci, i.cj, 8) * .pi * 2, r = i.r * 0.5
        return (arrondi(Double(i.x) + cos(a) * r), arrondi(Double(i.z) + sin(a) * r))
    }
    public func souffleur(_ i: Site) -> (x: Int, y: Int, z: Int) { let p = souffleurXZ(i); return (p.x, max(MER + 1, haut(p.x, p.z)), p.z) }
    private func gouffre(_ i: Site) -> Gouffre {
        let k = Case(i: i.ci, j: i.cj)
        if let g = memoGouffres[k] { return g }
        let v = souffleurXZ(i), a = atan2(Double(i.z - v.z), Double(i.x - v.x)), R = i.r * 0.46
        let h = haut(arrondi(Double(i.x) + cos(a) * R), arrondi(Double(i.z) + sin(a) * R)), g = Gouffre(a: a, haut: h, ouvert: h > MER + 5)
        memoGouffres[k] = g
        return g
    }
    public func phares() -> [Phare] {
        reperes.map { k, n in let s = site(k.i, k.j); return Phare(n: n, x: s.x, y: haut(s.x, s.z) + 4, z: s.z, cout: n < 0 ? 0 : couts[n]) }.sorted { $0.n < $1.n }
    }

    /// Écrit dans une seule parcelle ; ce qui déborde sera posé par la voisine, qui refait le même calcul.
    private struct Ardoise {
        var out: [UInt8]; let ox: Int, oz: Int
        mutating func pose(_ x: Double, _ y: Double, _ z: Double, _ b: Int, _ force: Bool = false) { pose(arrondi(x), arrondi(y), arrondi(z), b, force) }
        mutating func pose(_ x: Int, _ y: Int, _ z: Int, _ b: Int, _ force: Bool = false) {
            let lx = x - ox, lz = z - oz
            if lx < 0 || lz < 0 || lx >= T || lz >= T || y < 1 || y >= H { return }
            let i = idx(lx, y, lz)
            if force || out[i] == 0 { out[i] = UInt8(b) }
        }
    }

    public func parcelle(_ cx: Int, _ cz: Int) -> [UInt8] {
        let ox = cx * T, oz = cz * T, M = 2, L = T + 2 * M
        var out = [UInt8](repeating: 0, count: T * T * H), hs = [Int](repeating: 0, count: L * L)
        for z in 0..<L { for x in 0..<L { hs[x + z * L] = haut(ox + x - M, oz + z - M) } }
        for z in 0..<T { for x in 0..<T {
            let wx = ox + x, wz = oz + z, h = hs[x + M + (z + M) * L], c = Colonne(haut: h, biome: biome(wx, wz, h), site: proche(wx, wz))
            var fond = H // lit le plus bas sous une eau voisine : rien ne s'ouvre au-dessus
            for i in -M...M { for j in -M...M { let k = hs[x + M + i + (z + M + j) * L]; if k < MER { fond = min(fond, k) } } }
            for y in 0...max(h, MER) { out[idx(x, y, z)] = UInt8(y > h ? B.eau : matiere(c, wx, y, wz, y > fond - 3 && y <= MER + 1)) }
            for y in 5..<(H - 1) {
                let i = idx(x, y, z)
                if out[i] == B.feuilletee && out[i - T * T] == 0 && hash(seed + 51, wx, y, wz) < 0.012 { out[i - T * T] = UInt8(B.eclat) }
            }
        } }
        var a = Ardoise(out: out, ox: ox, oz: oz)
        vegetation(ox, oz, &a)
        for i in sitesAutour(Double(ox) + Double(T) / 2, Double(oz) + Double(T) / 2) {
            let v = souffleur(i)
            for p in -1...1 { for q in -1...1 {
                a.pose(v.x + p, v.y, v.z + q, p != 0 || q != 0 ? B.socle : B.souffleur, true)
                for h in 1..<14 { a.pose(v.x + p, v.y + h, v.z + q, 0, true) }
            } }
            if i.phare != nil { tour(i, &a) }
        }
        return a.out
    }

    private func matiere(_ c: Colonne, _ x: Int, _ y: Int, _ z: Int, _ etanche: Bool) -> Int {
        let s = seed, p = c.haut - y, X = Double(x), Y = Double(y), Z = Double(z)
        if y < 2 { return B.socle }
        if y > 3 && !etanche && creux(c, x, y, z, p) { return 0 }
        if p > 7 { // filons : le cuivre-chant à mi-profondeur, l'étoilite tout au fond
            if p > 19 && bruit3(s + 85, X * 0.29, Y * 0.29, Z * 0.29) > 0.63 { return B.etoilite }
            if bruit3(s + 83, X * 0.24, Y * 0.24, Z * 0.24) > 0.64 { return B.cuivre }
            if bruit3(s + 81, X * 0.21, Y * 0.21, Z * 0.21) > 0.66 { return B.ambre }
            if y < 14 && bruit3(s + 87, X * 0.06, Y * 0.1, Z * 0.06) > 0.1 { return B.basalte }
        }
        if c.haut <= MER + 1 && p < 4 { return bruit2(s + 91, X * 0.1, Z * 0.1) > 0.45 ? B.sel : B.poudre }
        switch c.biome {
        case 2: return p == 0 ? (bruit2(s + 91, X * 0.07, Z * 0.07) > 0.02 ? B.lilas : B.mousse) : p < 3 ? B.terreau : B.feuilletee
        case 3:
            if p < 3 { return B.poudre }
            let b = bas((Y + bruit2(s + 93, X * 0.05, Z * 0.05) * 2) / 3) % 3
            return p < 13 ? (b != 0 ? B.sel : B.corail) : B.feuilletee
        case 4: return p < 2 && Double(c.haut) > 77 + bruit2(s + 95, X * 0.1, Z * 0.1) * 4 ? B.neige : B.feuilletee
        default: return p == 0 ? B.mousse : p < 4 ? B.terreau : B.feuilletee
        }
    }

    /// Galeries et salles. Un gouffre en spirale par site y descend depuis la surface.
    private func creux(_ c: Colonne, _ xi: Int, _ yi: Int, _ zi: Int, _ p: Int) -> Bool {
        let s = seed, i = c.site, v = souffleurXZ(i), x = Double(xi), y = Double(yi), z = Double(zi), ix = Double(i.x), iz = Double(i.z), dc = hypot(x - ix, z - iz)
        if p < 6 && (hypot(Double(xi - v.x), Double(zi - v.z)) < 5 || (i.phare != nil && dc < 12)) { return false }
        if dc < 24 {
            let g = gouffre(i)
            if g.ouvert {
                let t = Double(g.haut + 3 - yi), q = max(0, t)
                if t > -8 && t < 28 {
                    let R = i.r * 0.46 * (1 - q * 0.032), w = g.a + q * 0.075
                    if hypot(x - ix - cos(w) * R, z - iz - sin(w) * R) < 2.7 { return true }
                }
                let hy = Double(yi - max(11, g.haut - 25)), rs = 12 * (1 + 0.25 * bruit3(s + 65, x * 0.15, y * 0.15, z * 0.15))
                if p > 5 && (dc * dc) / (rs * rs) + (hy * hy) / 30 < 1 { return true }
            }
        }
        // Quelques galeries débouchent à flanc de colline.
        if p < (c.haut > MER + 6 && bruit2(s + 67, x * 0.02, z * 0.02) > 0.3 ? 0 : 6) { return false }
        if p > 9 && bruit3(s + 63, x * 0.05, y * 0.11, z * 0.05) > 0.45 { return true }
        return abs(bruit3(s + 61, x * 0.055, y * 0.085, z * 0.055)) < 0.15 && abs(bruit3(s + 71, x * 0.055, y * 0.085, z * 0.055)) < 0.18
    }

    private func vegetation(_ ox: Int, _ oz: Int, _ a: inout Ardoise) {
        let s = seed, G = 5, M = 7
        func f(_ v: Int) -> Int { bas(Double(v) / Double(G)) }
        for gi in f(ox - M)...f(ox + T + M) { for gj in f(oz - M)...f(oz + T + M) {
            let x = gi * G + bas(hash(s, gi, gj, 101) * Double(G)), z = gj * G + bas(hash(s, gi, gj, 102) * Double(G)), h = hash(s, gi, gj, 103)
            if h > 0.42 && h < 0.975 { continue }
            let c = sol(x, z), i = c.site, v = souffleurXZ(i), g = gouffre(i), y = c.haut, R = i.r * 0.46
            if y <= MER + 1 || hypot(Double(x - v.x), Double(z - v.z)) < 7 || (i.phare != nil && hypot(Double(x - i.x), Double(z - i.z)) < 11) { continue }
            if g.ouvert && hypot(Double(x - i.x) - cos(g.a) * R, Double(z - i.z) - sin(g.a) * R) < 7 { continue }
            if creux(c, x, y, z, 0) || creux(c, x, y - 1, z, 1) { continue } // rien ne pousse au-dessus d'un trou
            let r: (Int) -> Double = { hash(s + 200 + $0, gi, gj, 104) }
            if h >= 0.975 { a.pose(x, y + 1, z, B.eclat); continue }
            let bois = bruit2(s + 111, Double(x) * 0.03, Double(z) * 0.03) // les arbres se regroupent en bosquets
            switch c.biome {
            case 0: if h < 0.06 + max(0, bois) * 0.25 { houppier(x, y, z, r, B.voile, &a) } else if h > 0.415 { rocher(x, y, z, r, &a) }
            case 1: if h < 0.34 + bois * 0.08 { if r(9) > 0.42 { fuseau(x, y, z, r, &a) } else { parasol(x, y, z, r, &a) } }
            case 2: if h < 0.07 + max(0, bois) * 0.22 { houppier(x, y, z, r, B.rousse, &a) } else if h > 0.39 { rocher(x, y, z, r, &a) } else if h > 0.375 { orgues(x, z, r, &a) }
            case 3: if h < 0.05 { cheminee(x, y, z, r, &a) }
            default: if h < 0.05 && y < 74 { fuseau(x, y, z, r, &a) }
            }
        } }
    }

    /// Arbre large : pied évasé, trois houppiers ronds décalés portés par des branches.
    private func houppier(_ x: Int, _ y: Int, _ z: Int, _ r: (Int) -> Double, _ f: Int, _ p: inout Ardoise) {
        let h = 4 + bas(r(1) * 3), a = r(2) * 6.283, X0 = Double(x), Y0 = Double(y), Z0 = Double(z)
        for i in 0...(h + 1) { p.pose(x, y + i, z, B.ruban) }
        for (n, d) in [(1, 0), (-1, 0), (0, 1), (0, -1)].enumerated() where r(3 + n) > 0.5 { p.pose(x + d.0, y + 1, z + d.1, B.ruban) }
        for k in 0..<3 {
            let w = a + Double(k) * 2.1, e = 1.7 + r(10 + k), X = X0 + cos(w) * e, Z = Z0 + sin(w) * e, Y = Y0 + Double(h) + 1 + Double(k) * 0.8, R = 2.1 + r(20 + k) * 0.8
            var t = 0.0
            while t < 1 { p.pose(X0 + cos(w) * e * t, Y0 + Double(h) - 0.5 + t * 1.4, Z0 + sin(w) * e * t, B.ruban); t += 0.34 }
            for i in -3...3 { for j in -2...2 { for l in -3...3 where (Double(i * i + l * l) + Double(j * j) * 1.5625).squareRoot() <= R { p.pose(X + Double(i), Y + Double(j), Z + Double(l), f) } } }
        }
    }
    /// Arbre élancé en forme de flamme.
    private func fuseau(_ x: Int, _ y: Int, _ z: Int, _ r: (Int) -> Double, _ p: inout Ardoise) {
        let h = 8 + bas(r(1) * 7)
        for i in 0..<(h - 1) { p.pose(x, y + i, z, B.ruban) }
        for t in 2...(h + 1) {
            let u = Double(t - 2) / Double(h - 1), R = sin(min(1, u * 1.6 + 0.25) * 1.57) * pow(max(0, 1 - u), 0.55) * 2.35 + 0.25
            for i in -2...2 { for l in -2...2 where hypot(Double(i), Double(l)) <= R { p.pose(x + i, y + t, z + l, B.voile) } }
        }
    }
    private func rocher(_ x: Int, _ y: Int, _ z: Int, _ r: (Int) -> Double, _ p: inout Ardoise) {
        let R = 1.2 + r(1) * 1.5, k = 0.8 + r(2) * 0.4
        for i in -3...3 { for j in -1...2 { for l in -3...3 {
            let a = Double(i) * k, b = Double(j) * 1.3, c = Double(l)
            if (a * a + b * b + c * c).squareRoot() <= R { p.pose(x + i, y + j, z + l, B.feuilletee) }
        } } }
    }
    /// Colonne d'argile rongée par le vent, coiffée d'une dalle.
    private func cheminee(_ x: Int, _ y: Int, _ z: Int, _ r: (Int) -> Double, _ p: inout Ardoise) {
        let h = 5 + bas(r(1) * 8)
        for t in 0...h {
            let R = t == h ? 2.3 : 1.1 + abs(sin(Double(t) * 0.9 + r(2) * 6)) * 0.8 + (1 - Double(t) / Double(h)) * 0.7
            for i in -2...2 { for l in -2...2 where hypot(Double(i), Double(l)) <= R { p.pose(x + i, y + t, z + l, ((y + t) / 2) % 2 != 0 ? B.sel : B.corail) } }
        }
    }
    /// Tronc penché coiffé d'ombrelles superposées.
    private func parasol(_ x: Int, _ y: Int, _ z: Int, _ r: (Int) -> Double, _ p: inout Ardoise) {
        let h = 6 + bas(r(1) * 7), a = r(2) * 6.283, pli = r(3) * 2.6, Y = Double(y)
        var tx = Double(x), tz = Double(z)
        for i in 0...h {
            let c = sin((Double(i) / Double(h)) * .pi * 0.6) * pli
            tx = Double(x) + cos(a) * c; tz = Double(z) + sin(a) * c
            p.pose(tx, Y + Double(i), tz, B.ruban); p.pose(tx, Y + Double(i) + 1, tz, B.ruban)
        }
        let R = 3.2 + r(4) * 1.4
        for (cy, q) in [(y + h + 1, R), (y + h + 3, R * 0.6)] {
            for i in -5...5 { for j in -5...5 { let d = hypot(Double(i), Double(j)); if d <= q { p.pose(tx + Double(i), Double(cy - (d > q - 0.9 ? 1 : 0)), tz + Double(j), B.voile) } } }
        }
        p.pose(tx, Double(y + h + 2), tz, B.ruban); p.pose(tx, Double(y + h + 4), tz, B.voile)
        if r(5) > 0.6 { p.pose(tx + 2, Double(y + h), tz, B.ambre) }
    }
    /// Faisceau de colonnes de basalte de hauteurs inégales.
    private func orgues(_ x: Int, _ z: Int, _ r: (Int) -> Double, _ p: inout Ardoise) {
        for i in -2...2 { for j in -2...2 {
            let q = r(5 + (i + 2) * 5 + j + 2), d = hypot(Double(i), Double(j))
            if q < 0.25 + d * 0.12 { continue }
            let c = haut(x + i, z + j), h = arrondi((9 - d * 2.6) * q)
            if h >= 1 { for t in 1...h { p.pose(x + i, c + t, z + j, B.basalte) } }
            if h > 3 && q > 0.8 { p.pose(x + i, c + h + 1, z + j, B.ambre) }
        } }
    }
    /// Phare : cœur posé sur un pied, encadré de six griffes courbes.
    private func tour(_ s: Site, _ p: inout Ardoise) {
        let y = haut(s.x, s.z)
        for i in -5...5 { for j in -5...5 where hypot(Double(i), Double(j)) <= 5.3 {
            p.pose(s.x + i, y, s.z + j, B.socle, true)
            for h in 1..<14 { p.pose(s.x + i, y + h, s.z + j, 0, true) }
        } }
        for h in 1..<4 { p.pose(s.x, y + h, s.z, B.socle, true) }
        p.pose(s.x, y + 4, s.z, s.phare == -1 ? B.coeurVif : B.coeur, true)
        for k in 0..<6 { for u in 0...18 {
            let t = Double(u) * 0.5, a = (Double(k) / 6) * 6.283, R = 4.4 - 2.6 * (t / 9) * (t / 9)
            p.pose(Double(s.x) + cos(a) * R, Double(y) + 1 + t, Double(s.z) + sin(a) * R, B.socle, true)
        } }
    }
}
