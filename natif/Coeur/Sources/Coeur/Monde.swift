import Foundation

public final class Parcelle {
    public let cx: Int, cz: Int
    var blocs: [UInt8]?
    var version = 1, faite = 0, enCours = false, urgent = false
    /// Dernière géométrie calculée ; `serie` change à chaque nouvelle version.
    public internal(set) var maillage: Maillage?
    public internal(set) var serie = 0
    /// Tampons graphiques, gérés par le moteur de rendu.
    public var gpu: AnyObject?
    /// Rend la mémoire une fois la géométrie copiée vers la carte graphique.
    public func libere() { maillage = nil }
    init(_ x: Int, _ z: Int) { cx = x; cz = z }
}
public struct Vise { public let x: Int, y: Int, z: Int, n: (Int, Int, Int), b: Int, t: Double }
public typealias Modifs = [String: [Int: Int]]
public protocol Milieu {
    func solide(_ x: Int, _ y: Int, _ z: Int) -> Bool
    func eau(_ x: Double, _ y: Double, _ z: Double) -> Bool
    func estSouffleur(_ x: Double, _ y: Double, _ z: Double) -> Bool
    /// Les boîtes qui arrêtent le joueur dans cette case, ou nil si elle est ordinaire (pleine ou vide, selon `solide`).
    func boites(_ x: Int, _ y: Int, _ z: Int) -> [Pave]?
    /// Peut-on grimper ici ?
    func grimpe(_ x: Double, _ y: Double, _ z: Double) -> Bool
}
public extension Milieu {
    func boites(_ x: Int, _ y: Int, _ z: Int) -> [Pave]? { nil }
    func grimpe(_ x: Double, _ y: Double, _ z: Double) -> Bool { false }
}

/// Un fil de calcul, avec son générateur et son mailleur.
private final class Ouvrier: @unchecked Sendable {
    let file: DispatchQueue, gen: Generateur, mailleur = Mailleur()
    var charge = 0 // lu et modifié uniquement par le fil principal
    init(_ i: Int, _ seed: Int) { file = DispatchQueue(label: "monde.\(i)", qos: .userInitiated); gen = Generateur(seed) }
}
private enum Resultat: Sendable { case blocs(Case, [UInt8], Int), maille(Case, Maillage, Int, Int) }
private final class Boite: @unchecked Sendable {
    private let verrou = NSLock(); private var liste: [Resultat] = []
    func met(_ r: Resultat) { verrou.lock(); liste.append(r); verrou.unlock() }
    func vide() -> [Resultat] { verrou.lock(); defer { verrou.unlock() }; let l = liste; liste.removeAll(keepingCapacity: true); return l }
}

/// Blocs chargés autour du joueur. Toutes ses méthodes s'appellent depuis le fil principal.
public final class Monde: Milieu {
    public let gen: Generateur
    public private(set) var modifs: Modifs
    private var parcelles: [Case: Parcelle] = [:], spirale: [(Int, Int)] = [], ouvriers: [Ouvrier], boite = Boite(), series = 0
    public private(set) var rayon = 8

    public init(_ seed: Int, _ modifs: Modifs = [:]) {
        gen = Generateur(seed); self.modifs = modifs
        let n = max(2, min(6, ProcessInfo.processInfo.activeProcessorCount - 2))
        ouvriers = (0..<n).map { Ouvrier($0, seed) }
        regle(rayon)
    }
    public func regle(_ r: Int) {
        rayon = r; spirale = []
        let lim = (Double(r) + 1.5) * (Double(r) + 1.5)
        for x in (-r - 1)...(r + 1) { for z in (-r - 1)...(r + 1) where Double(x * x + z * z) <= lim { spirale.append((x, z)) } }
        spirale.sort { $0.0 * $0.0 + $0.1 * $0.1 < $1.0 * $1.0 + $1.1 * $1.1 }
    }
    public var visibles: [Parcelle] { Array(parcelles.values) }

    @inline(__always) private static func div(_ v: Int) -> Int { v >= 0 ? v / T : -((T - 1 - v) / T) }
    private var derniere: Parcelle? // la plupart des lectures se suivent dans la même parcelle
    @inline(__always) private func parc(_ x: Int, _ z: Int) -> Parcelle? {
        let cx = Monde.div(x), cz = Monde.div(z)
        if let d = derniere, d.cx == cx, d.cz == cz { return d }
        guard let p = parcelles[Case(i: cx, j: cz)] else { return nil }
        derniere = p; return p
    }
    public func bloc(_ x: Int, _ y: Int, _ z: Int) -> Int {
        guard y >= 0, y < H, let p = parc(x, z), let b = p.blocs else { return 0 }
        return Int(b[idx(x - p.cx * T, y, z - p.cz * T)])
    }
    public func solide(_ x: Int, _ y: Int, _ z: Int) -> Bool { BLOQUE[bloc(x, y, z)] }
    public func boites(_ x: Int, _ y: Int, _ z: Int) -> [Pave]? {
        let b = bloc(x, y, z)
        return DEMI[b] || FACONNE[b] ? Coeur.boites(b, heurt: true) { self.bloc(x + $0, y + $1, z + $2) } : nil
    }
    public func grimpe(_ x: Double, _ y: Double, _ z: Double) -> Bool { bloc(bas(x), bas(y), bas(z)) == B.echelle }
    public func eau(_ x: Double, _ y: Double, _ z: Double) -> Bool { bloc(bas(x), bas(y), bas(z)) == B.eau }
    public func estSouffleur(_ x: Double, _ y: Double, _ z: Double) -> Bool { bloc(bas(x), bas(y), bas(z)) == B.souffleur }
    /// Pour les monstres, le rideau de brume et l'eau sont des murs.
    func mur(_ x: Int, _ y: Int, _ z: Int) -> Bool { let b = bloc(x, y, z); return b != 0 && stade(b) == 0 }
    public func charge(_ x: Double, _ z: Double) -> Bool { parc(bas(x), bas(z))?.blocs != nil }
    /// Un plafond opaque se trouve-t-il au-dessus ?
    public func couvert(_ x: Double, _ y: Double, _ z: Double) -> Bool {
        var k = bas(y); while k < H { if OPAQUE[bloc(bas(x), k, bas(z))] { return true }; k += 1 }; return false
    }
    /// Une lumière de sécurité (lanterne, cœur de phare) brille-t-elle à moins de r blocs ?
    func eclaire(_ x: Double, _ y: Double, _ z: Double, _ r: Int) -> Bool {
        for i in -r...r { for k in -r...r { for j in -4...5 { let b = bloc(bas(x) + i, bas(y) + j, bas(z) + k); if b == B.lanterne || b == B.coeurVif || b == B.fanal { return true } } } }
        return false
    }
    /// Premier sol sous un point, ou nil au-dessus du vide.
    public func solSous(_ x: Double, _ y: Double, _ z: Double) -> Double? {
        var k = min(H - 1, bas(y)); let fx = bas(x), fz = bas(z)
        while k > 0 { let b = bloc(fx, k, fz); if OPAQUE[b] { return Double(k + 1) }; if DEMI[b] { return Double(k) + 0.5 }; if b >= B.gradinTresse && b < B.palis || b == B.table { return Double(k + 1) }; k -= 1 }
        return nil
    }

    /// Libère un bloc ; l'eau voisine s'y engouffre et tombe jusqu'au fond.
    func creuse(_ x: Int, _ y: Int, _ z: Int) {
        let m = [(1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0)].contains { bloc(x + $0.0, y + $0.1, z + $0.2) == B.eau }
        pose(x, y, z, m ? B.eau : 0)
        var j = y - 1; while m && j > 1 && bloc(x, j, z) == 0 { pose(x, j, z, B.eau); j -= 1 }
    }
    @discardableResult func pose(_ x: Int, _ y: Int, _ z: Int, _ b: Int) -> Bool {
        guard y >= 1, y < H - 1, let p = parc(x, z), p.blocs != nil else { return false }
        let i = idx(x - p.cx * T, y, z - p.cz * T)
        p.blocs![i] = UInt8(b)
        modifs["\(p.cx),\(p.cz)", default: [:]][i] = b
        // La lumière porte à 10 blocs : on rafraîchit aussi les voisines touchées.
        for i in -1...1 { for j in -1...1 {
            let ox = x - (p.cx + i) * T, oz = z - (p.cz + j) * T
            if ox < -MB || oz < -MB || ox >= T + MB || oz >= T + MB { continue }
            if let v = parcelles[Case(i: p.cx + i, j: p.cz + j)] { v.version += 1; if ox >= -1 && oz >= -1 && ox <= T && oz <= T { v.urgent = true } }
        } }
        return true
    }

    /// À appeler à chaque image : charge, décharge et relance les calculs autour du joueur.
    public func actualise(_ px: Double, _ pz: Double) {
        for r in boite.vide() { recoit(r) }
        let cx = Monde.div(bas(px)), cz = Monde.div(bas(pz))
        for p in parcelles.values where p.urgent && !p.enCours { demande(p) }
        for (dx, dz) in spirale {
            let o = ouvriers.min { $0.charge < $1.charge }!
            if o.charge >= 2 { break }
            let k = Case(i: cx + dx, j: cz + dz)
            if let p = parcelles[k] {
                if p.faite < p.version && !p.enCours && Double(dx * dx + dz * dz) <= (Double(rayon) + 0.5) * (Double(rayon) + 0.5) { demande(p) }
            } else {
                parcelles[k] = Parcelle(k.i, k.j); o.charge += 1
                let n = ouvriers.firstIndex { $0 === o }!, boite = self.boite
                o.file.async { boite.met(.blocs(k, o.gen.parcelle(k.i, k.j), n)) }
            }
        }
        for (k, p) in parcelles where hypot(Double(p.cx - cx), Double(p.cz - cz)) > Double(rayon + 4) && !p.enCours && p.blocs != nil { parcelles[k] = nil; derniere = nil }
    }
    private func demande(_ p: Parcelle) {
        var v: [[UInt8]] = []
        for j in -1...1 { for i in -1...1 { guard let b = parcelles[Case(i: p.cx + i, j: p.cz + j)]?.blocs else { return }; v.append(b) } }
        p.enCours = true; p.urgent = false
        let n = ouvriers.indices.min { ouvriers[$0].charge < ouvriers[$1].charge }!, o = ouvriers[n], boite = self.boite, ver = p.version, k = Case(i: p.cx, j: p.cz)
        o.charge += 1
        let voisines = v
        o.file.async { boite.met(.maille(k, o.mailleur.maille(Monde.assemble(voisines), graine: k.i &* 7919 &+ k.j), ver, n)) }
    }
    static func assemble(_ v: [[UInt8]]) -> [UInt8] {
        var g = [UInt8](repeating: 0, count: W * W * H)
        for j in 0..<3 { for i in 0..<3 {
            let x0: Int = i == 0 ? T - MB : 0, x1: Int = i == 2 ? MB : T, z0: Int = j == 0 ? T - MB : 0, z1: Int = j == 2 ? MB : T
            let dx: Int = (i - 1) * T + MB, dz: Int = (j - 1) * T + MB, n = x1 - x0
            v[j * 3 + i].withUnsafeBufferPointer { b in g.withUnsafeMutableBufferPointer { g in
                for y in 0..<H { for z in z0..<z1 {
                    let vers: Int = x0 + dx + (z + dz) * W + y * W * W, de: Int = idx(x0, y, z)
                    (g.baseAddress! + vers).update(from: b.baseAddress! + de, count: n)
                } }
            } }
        } }
        return g
    }
    private func recoit(_ r: Resultat) {
        switch r {
        case let .blocs(k, b, n):
            ouvriers[n].charge -= 1
            guard let p = parcelles[k] else { return }
            var b = b
            for (i, v) in modifs["\(k.i),\(k.j)"] ?? [:] where i >= 0 && i < b.count && v >= 0 && v < NB { b[i] = UInt8(v) }
            p.blocs = b
        case let .maille(k, m, ver, n):
            ouvriers[n].charge -= 1
            guard let p = parcelles[k] else { return }
            p.enCours = false; p.faite = ver; p.maillage = m; series += 1; p.serie = series
        }
    }
    /// Part des parcelles proches déjà prêtes, de 0 à 1.
    public func avancement(_ px: Double, _ pz: Double, _ r: Int = 3) -> Double {
        let cx = Monde.div(bas(px)), cz = Monde.div(bas(pz)); var n = 0, t = 0
        for i in -r...r { for j in -r...r { t += 1; if (parcelles[Case(i: cx + i, j: cz + j)]?.faite ?? 0) > 0 { n += 1 } } }
        return Double(n) / Double(t)
    }

    /// Lancer de rayon bloc par bloc.
    public func vise(_ o: V3, _ d: V3, _ max: Double) -> Vise? {
        var p = [bas(o.x), bas(o.y), bas(o.z)], tm = [0.0, 0, 0], n = [0, 0, 0], t = 0.0
        let pas = [d.x, d.y, d.z].map { $0 > 0 ? 1 : $0 < 0 ? -1 : 0 }, dt = [d.x, d.y, d.z].map { $0 == 0 ? Double.infinity : abs(1 / $0) }
        for i in 0..<3 { tm[i] = dt[i] == .infinity ? .infinity : (d[i] > 0 ? Double(p[i]) + 1 - o[i] : o[i] - Double(p[i])) * dt[i] }
        while t <= max {
            let b = bloc(p[0], p[1], p[2])
            if b != 0 && b != B.eau { return Vise(x: p[0], y: p[1], z: p[2], n: (n[0], n[1], n[2]), b: b, t: t) }
            let i = tm[0] < tm[1] ? (tm[0] < tm[2] ? 0 : 2) : tm[1] < tm[2] ? 1 : 2
            t = tm[i]; tm[i] += dt[i]; p[i] += pas[i]; n = [0, 0, 0]; n[i] = -pas[i]
        }
        return nil
    }
}
