import Foundation

public final class Menace {
    public enum Sorte: CaseIterable { case rongelueur, echassier, crachesel }
    struct Fiche { let nom: String, vie: Double, force: Double, vitesse: Double, portee: Double, arme: Double, repos: Double, larg: Double, haut: Double, butin: (Int, Double) }
    /// Trois menaces propres à Voilebrume, chacune avec un geste d'attaque lisible.
    static let fiches: [Sorte: Fiche] = [
        .rongelueur: Fiche(nom: "Rongelueur", vie: 20, force: 11, vitesse: 3.9, portee: 1.9, arme: 0.42, repos: 1.1, larg: 0.45, haut: 0.8, butin: (B.eclat, 0.45)),
        .echassier: Fiche(nom: "Échassier de brume", vie: 34, force: 18, vitesse: 2.7, portee: 3.1, arme: 0.75, repos: 1.7, larg: 0.45, haut: 2.7, butin: (B.eclat, 1)),
        .crachesel: Fiche(nom: "Crachesel", vie: 16, force: 9, vitesse: 0, portee: 17, arme: 0.6, repos: 2.1, larg: 0.45, haut: 1.2, butin: (B.ambre, 1)),
    ]
    public let sorte: Sorte; let f: Fiche, phase = alea() * 50
    var x, y, z: Double, vx = 0.0, vy = 0.0, vz = 0.0, cap = alea() * 6.28, vie: Double, arme = 0.0, repos = 0.6, sonne = 0.0, blesse = 0.0, eveil = false, but = 0.0, fuite = 0.0, mort = 0.0
    init(_ s: Sorte, _ x: Double, _ y: Double, _ z: Double) { sorte = s; f = Menace.fiches[s]!; vie = f.vie; self.x = x; self.y = y; self.z = z }

    func pieces(_ t0: Double, _ o: inout Pieces) {
        let t = t0 + phase, m = min(1, hypot(vx, vz) / 1.5), a = arme / f.arme, k = max(0.01, 1 - mort * 2.4), oeil = Float(blesse > 0 ? 5 : 1.2 + a * 3)
        let g = M4.t(x, y + mort * 0.8, z) * .ry(cap) * .e(k, k, k)
        func c(_ h: UInt32) -> UInt32 { blesse > 0 ? 0xffb0a0 : h }
        switch sorte {
        case .rongelueur: // croissant de coquille rampant, gueule en anneau qui aspire la lumière
            for i in 0..<6 {
                let d = Double(i), q = g * .t(sin(t * 7 - d * 0.8) * 0.07 * m, 0.34 + sin(t * 14 - d) * 0.015 * m, d * 0.26 - 0.35)
                o.met(.boule, q * .e(0.46 - d * 0.055, 0.36 - d * 0.04, 0.24), c(i % 2 == 0 ? 0x4a2f52 : 0x5b3a62))
                if i < 5 { o.met(.cone, q * .t(0, 0.28 - d * 0.035, 0) * .rx(0.5) * .e(0.07, 0.34 - d * 0.04, 0.07), c(0xe7b7a0)) }
            }
            for i in 0..<8 {
                let s = i % 2 == 1 ? 1.0 : -1.0, p = g * .t(s * 0.38, 0.36, Double(i / 2) * 0.26 - 0.35) * .rx(sin(t * 16 + Double(i) * 1.7) * 0.5 * m) * .rz(s * 0.9)
                o.met(.cylindre, p * .rx(.pi) * .e(0.04, 0.24, 0.04), c(0x7d5a80)); o.met(.cone, p * .t(0, -0.22, 0) * .rz(-s * 0.9) * .rx(.pi) * .e(0.045, 0.24, 0.045), c(0xe7b7a0))
            }
            let r = 0.24 * (1 + a * 0.8), gueule = g * .t(0, 0.36, -0.62 - a * 0.15)
            o.met(.tore, gueule * .e(r, r, 0.3), 0xff6b5e, oeil)
            for i in 0..<7 { let w = Double(i) / 7 * 6.283 + t * 0.6; o.met(.cone, gueule * .rz(w) * .t(0, r, 0) * .rx(-0.5) * .rz(.pi) * .e(0.03, 0.13 + a * 0.05, 0.03), 0xf6e2cf) }
        case .echassier: // silhouette de voile sur trois échasses, un œil unique suspendu dedans
            for i in 0..<3 {
                let w = Double(i) / 3 * 6.283 + .pi / 2, j = g * .t(cos(w) * 0.18, 1.75, sin(w) * 0.18) * .rx(sin(t * 5 + Double(i) * 2.09) * 0.32 * m) * .rx(sin(w) * -0.24) * .rz(cos(w) * 0.24)
                o.met(.cylindre, j * .rx(.pi) * .e(0.045, 0.9, 0.045), c(0xcfd3e6))
                let genou = j * .t(0, -0.88, 0) * .rx(max(0, sin(t * 5 + Double(i) * 2.09 + 1)) * 0.4 * m)
                o.met(.boule, genou * .e(0.065, 0.065, 0.065), c(0xa9afca)); o.met(.cone, genou * .rx(.pi) * .e(0.045, 0.95, 0.045), c(0xcfd3e6))
            }
            let bras = g * .t(0, 1.95, -0.1)
            for s in [-1.0, 1] {
                let e = bras * .t(s * 0.3, 0.1, 0) * .rx(-0.4 - a * 1.6 + sin(t + s) * 0.1) * .rz(s * (0.7 - a * 0.5))
                o.met(.cylindre, e * .rx(.pi) * .e(0.04, 0.6, 0.04), c(0xcfd3e6)); let av = e * .t(0, -0.6, 0) * .rx(-0.7); o.met(.cylindre, av * .rx(.pi) * .e(0.034, 0.5, 0.034), c(0xcfd3e6))
                for k in -1...1 { o.met(.cone, av * .t(0, -0.48, 0) * .rz(Double(k) * 0.35) * .rx(.pi) * .e(0.022, 0.32, 0.022), c(0xeef0ff)) }
            }
            let ro = 0.13 + a * 0.08; o.met(.boule, g * .t(0, 2.12, -0.3) * .e(ro, ro, ro), 0xb48cff, oeil * 1.4)
            for i in 0..<9 { let w = Double(i) / 9 * 6.283; o.met(.plume, g * .t(cos(w) * 0.4, 1.62, sin(w) * 0.4) * .ry(-w) * .rz(.pi + 0.15 + sin(t * 2.2 + Double(i)) * 0.18) * .e(1.1, 1.0, 1), c(0x7483b8), 0.1) }
            o.met(.cloche, g * .t(0, 1.95, 0) * .ry(sin(t * 0.8) * 0.3) * .e(1.05, 2.1 * (1 + sin(t * 2) * 0.04 + a * 0.2), 1.05), c(0x6c7cb0), 0.12, a: 0.82)
        case .crachesel: // fleur minérale fixée au sol qui gonfle puis crache un éclat
            o.met(.cone, g * .e(0.38, 1.1, 0.38), c(0xb8707c)); let r = 0.27 + a * 0.16; o.met(.boule, g * .t(0, 0.78, 0) * .e(r, r, r), 0xffd1c4, oeil * 0.6)
            for i in 0..<7 { let p = g * .t(0, 0.55, 0) * .ry(Double(i) / 7 * 6.283) * .t(0, 0, 0.2) * .rx(0.4 + sin(t * 1.5 + Double(i)) * 0.08 + a * 0.55); o.met(.cone, p * .e(0.13, 0.75, 0.09), c(0xf0a3a8)); o.met(.octa, p * .t(0, 0.76, 0) * .e(0.05, 0.09, 0.05), 0xfff0ea, 0.5) }
            for i in 0..<5 { let w = Double(i) * 1.25; o.met(.cylindre, g * .ry(w) * .t(0, 0.06, 0.25) * .rx(1.75) * .e(0.05, 0.4, 0.05), c(0x8f5560)) }
        }
    }
}

final class Menaces {
    struct Tir { var p: V3, v: V3, vie = 4.0; let force: Double, joueur: Bool; var perce = false, teinte: UInt32 = 0xffb04d, deja: [ObjectIdentifier] = [] }
    enum Bruit { case alerte, crache, impact }
    private(set) var liste: [Menace] = [], tirs: [Tir] = []
    private var essai = 0.0
    private unowned let monde: Monde
    private let phares: [Phare]
    var touche: (_ force: Double, _ x: Double, _ z: Double, _ auteur: Menace?) -> Void = { _, _, _, _ in }
    var vaincu: (Menace) -> Void = { _ in }, son: (Bruit, Double) -> Void = { _, _ in }
    init(_ m: Monde, _ p: [Phare]) { monde = m; phares = p }

    @discardableResult func nait(_ s: Menace.Sorte, _ x: Double, _ y: Double, _ z: Double) -> Menace { let m = Menace(s, x, y, z); liste.append(m); return m }

    /// Cherche un point sombre où une menace peut apparaître.
    private func peuple(_ q: Joueur, _ nuit: Bool) {
        let a = alea() * 6.283, d = 13 + alea() * 19, x = bas(q.x + cos(a) * d), z = bas(q.z + sin(a) * d), X = Double(x) + 0.5, Z = Double(z) + 0.5
        guard monde.charge(X, Z) else { return }
        let dessous = monde.couvert(q.x, q.y + 3, q.z) || !nuit
        var sol: Int?
        if dessous { // sol de grotte à hauteur proche du joueur
            for k in stride(from: bas(q.y) + 8, to: bas(q.y) - 12, by: -1) where k > 1 && OPAQUE[monde.bloc(x, k - 1, z)] && !monde.mur(x, k, z) && !monde.mur(x, k + 1, z) && monde.couvert(X, Double(k + 2), Z) { sol = k; break }
            if let s = sol, monde.gen.haut(x, z) - s < 5 { return }
        } else { sol = monde.solSous(X, 103, Z).map { Int($0) } }
        guard let y = sol, !monde.mur(x, y, z), !monde.mur(x, y + 1, z), monde.bloc(x, y - 1, z) != B.souffleur else { return }
        if phares.contains(where: { hypot(Double($0.x - x), Double($0.z - z)) < 13 && abs($0.y - y) < 12 }) || monde.eclaire(X, Double(y), Z, 9) { return }
        let s: Menace.Sorte = dessous ? (alea() < 0.72 ? .rongelueur : .crachesel) : alea() < 0.8 ? .echassier : .crachesel
        if liste.filter({ $0.sorte == s }).count >= (s == .rongelueur ? 5 : 3) || (s == .echassier && monde.mur(x, y + 2, z)) { return }
        nait(s, X, Double(y), Z)
    }
    private func libre(_ m: Menace, _ x: Double, _ y: Double, _ z: Double) -> Bool {
        let l = m.f.larg
        for j in bas(y + 1e-3)...bas(y + m.f.haut) { for i in [-l, l] { for k in [-l, l] where monde.mur(bas(x + i), j, bas(z + k)) { return false } } }
        return true
    }
    private func vue(_ m: Menace, _ q: Joueur) -> Bool {
        let o = V3(m.x, m.y + m.f.haut * 0.75, m.z), d = V3(q.x, q.y + 1.2, q.z) - o, l = norme(d)
        guard l > 0.01, let v = monde.vise(o, d / l, l) else { return true }
        return v.t >= l - 0.3
    }
    func actualise(_ t: Double, _ dt: Double, _ q: Joueur, nuit: Bool, actif: Bool) {
        essai += dt
        if actif && liste.count < 9 && essai > 0.35 { essai = 0; peuple(q, nuit) }
        liste.removeAll { !vit($0, t, dt, q, nuit) }
        avanceTirs(dt, q)
    }
    private func vit(_ m: Menace, _ t: Double, _ dt: Double, _ q: Joueur, _ nuit: Bool) -> Bool {
        if m.mort > 0 { m.mort += dt; return m.mort < 0.4 }
        let dx = q.x - m.x, dz = q.z - m.z, dist = hypot(dx, dz), dy = abs(q.y - m.y), f = m.f
        // Le jour dissipe les échassiers, l'éloignement oublie les autres.
        if dist > 62 || m.y < 2 || (m.sorte == .echassier && !nuit && !monde.couvert(m.x, m.y + 3, m.z)) { m.mort = 0.001; return true }
        m.repos = max(0, m.repos - dt); m.sonne = max(0, m.sonne - dt); m.blesse = max(0, m.blesse - dt); m.fuite = max(0, m.fuite - dt)
        if t > m.but {
            m.but = t + 0.35 + alea() * 0.2
            let e = dist < (m.sorte == .crachesel ? 16 : 19) && dy < 9 && vue(m, q)
            if e && !m.eveil { son(.alerte, dist) }
            m.eveil = e || (m.eveil && dist < 24 && m.sorte != .crachesel)
            if !m.eveil && alea() < 0.3 { m.cap += (alea() - 0.5) * 2.5 }
            if m.sorte == .echassier && monde.eclaire(m.x, m.y + 1, m.z, 6) { m.fuite = 1.6; m.arme = 0 }
        }
        var v = 0.0
        if m.fuite > 0 { m.cap = atan2(dx, dz); v = f.vitesse }
        else if m.eveil && m.sonne <= 0 {
            m.cap += angle(atan2(-dx, -dz) - m.cap) * min(1, dt * 7)
            let aPortee = dist < f.portee * 0.85 && dy < (m.sorte == .crachesel ? 9 : 2.4)
            if m.arme > 0 {
                m.arme += dt
                if m.arme >= f.arme {
                    m.arme = 0; m.repos = f.repos
                    if m.sorte == .crachesel { crache(m, q) } else {
                        if m.sorte == .rongelueur { m.vx = -sin(m.cap) * 6; m.vz = -cos(m.cap) * 6 }
                        if dist < f.portee && dy < 2.6 && vue(m, q) { touche(f.force, m.x, m.z, m) }
                    }
                }
            } else if aPortee && m.repos <= 0 { m.arme = 0.001 } else if !aPortee || dist > 1.6 { v = f.vitesse }
        } else if !m.eveil { v = m.sorte == .crachesel ? 0 : f.vitesse * 0.3 }
        let k = min(1, dt * (m.sonne > 0 ? 2.5 : 8))
        m.vx += (-sin(m.cap) * v - m.vx) * k; m.vz += (-cos(m.cap) * v - m.vz) * k
        bouge(m, dt)
        return true
    }
    private func bouge(_ m: Menace, _ dt: Double) {
        m.vy = max(-25, m.vy - 24 * dt)
        let ny = m.y + m.vy * dt; var sol = false
        if libre(m, m.x, ny, m.z) { m.y = ny } else { if m.vy < 0 { m.y = ny.rounded(.down) + 1; sol = true }; m.vy = 0 }
        for (dx, dz) in [(m.vx * dt, 0.0), (0.0, m.vz * dt)] {
            let x = m.x + dx, z = m.z + dz, y1 = (m.y + 1e-3).rounded(.down) + 1
            if libre(m, x, m.y, z) {
                let s = monde.solSous(x, m.y + 0.5, z) // ne se jette pas dans le vide
                if sol && m.sonne <= 0 && (s == nil || s! < m.y - 4) { if !m.eveil { m.cap += 2 }; continue }
                m.x = x; m.z = z
            } else if sol && m.f.vitesse > 0 && libre(m, x, y1, z) { m.y = y1; m.x = x; m.z = z } else if !m.eveil { m.cap += dt * 4 }
        }
    }
    private func crache(_ m: Menace, _ q: Joueur) {
        let o = V3(m.x, m.y + 1, m.z), d = V3(q.x + q.vx * 0.3, q.y + 1.1, q.z + q.vz * 0.3) - o, l = norme(d)
        lance(o, unite(d) * 13 + V3(0, l * 0.12, 0), m.f.force, false); son(.crache, l)
    }
    func lance(_ o: V3, _ v: V3, _ force: Double, _ joueur: Bool, perce: Bool = false, teinte: UInt32 = 0xffb04d) { tirs.append(Tir(p: o, v: v, force: force, joueur: joueur, perce: perce, teinte: teinte)) }
    private func avanceTirs(_ dt: Double, _ q: Joueur) {
        // Un tir renvoyé par une parade s'ajoute pendant la boucle : on la fait sur une copie.
        var reste: [Tir] = []; let avant = tirs; tirs = []
        for var s in avant {
            s.vie -= dt; var fin = s.vie <= 0
            for _ in 0..<4 where !fin {
                s.p += s.v * (dt / 4)
                if monde.solide(bas(s.p.x), bas(s.p.y), bas(s.p.z)) { son(.impact, hypot(s.p.x - q.x, s.p.z - q.z)); fin = true }
                else if s.joueur { if let c = liste.first(where: { $0.mort == 0 && !s.deja.contains(ObjectIdentifier($0)) && hypot($0.x - s.p.x, $0.z - s.p.z) < $0.f.larg + 0.35 && s.p.y > $0.y - 0.2 && s.p.y < $0.y + $0.f.haut + 0.3 }) { frappe(c, s.force, s.v.x, s.v.z, 4); if s.perce { s.deja.append(ObjectIdentifier(c)) } else { fin = true } } }
                else if hypot(q.x - s.p.x, q.z - s.p.z) < 0.5 && s.p.y > q.y && s.p.y < q.y + 1.8 { touche(s.force, s.p.x - s.v.x, s.p.z - s.v.z, nil); fin = true }
            }
            s.v.y -= 5 * dt; if !fin { reste.append(s) }
        }
        tirs = reste + tirs
    }
    /// Menace touchée par un coup porté depuis o dans la direction d.
    func vise(_ o: V3, _ d: V3, _ portee: Double) -> Menace? {
        var best: Menace?, bd = portee
        for m in liste where m.mort == 0 {
            let y = min(m.y + m.f.haut, max(m.y, o.y + d.y * hypot(m.x - o.x, m.z - o.z))), v = V3(m.x - o.x, y - o.y, m.z - o.z), l = norme(v)
            if l - m.f.larg < bd && pscal(v, d) / l > cos(atan2(m.f.larg + 0.3, l)) { bd = l - m.f.larg; best = m }
        }
        return best
    }
    func frappe(_ m: Menace, _ force: Double, _ dx: Double, _ dz: Double, _ recul: Double) {
        if m.mort > 0 { return }
        let l = max(1e-6, hypot(dx, dz)); m.vie -= force; m.blesse = 0.16; m.eveil = true; m.arme = 0; m.repos = max(m.repos, 0.3)
        if m.f.vitesse > 0 { m.vx = dx / l * recul; m.vz = dz / l * recul; m.vy = 3; m.sonne = 0.3 }
        if m.vie <= 0 { m.mort = 0.001; vaincu(m) }
    }
    /// Menaces prises dans une onde de choc.
    func autour(_ p: V3, _ r: Double) -> [Menace] { liste.filter { $0.mort == 0 && hypot($0.x - p.x, $0.z - p.z) < r + $0.f.larg && abs($0.y - p.y) < 3 } }
    /// Menaces devant le joueur, pour les coups qui balaient.
    func devant(_ o: V3, _ d: V3, _ portee: Double) -> [Menace] {
        let h = max(1e-6, hypot(d.x, d.z))
        return liste.filter { m in
            let vx = m.x - o.x, vz = m.z - o.z, l = max(1e-6, hypot(vx, vz))
            return m.mort == 0 && l - m.f.larg < portee && (vx * d.x + vz * d.z) / (l * h) > 0.35 && m.y < o.y + 1 && m.y + m.f.haut > o.y - 3
        }
    }
    func proches(_ q: Joueur, _ r: Double) -> Bool { liste.contains { $0.mort == 0 && hypot($0.x - q.x, $0.z - q.z) < r && abs($0.y - q.y) < 8 } }
    func vide() { liste = []; tirs = [] }
    func pieces(_ t: Double, _ o: inout Pieces) {
        for m in liste { o.ciel = monde.couvert(m.x, m.y + 1, m.z) ? 0.3 : 1; m.pieces(t, &o) }
        for s in tirs { o.met(.octa, .t(s.p.x, s.p.y, s.p.z) * .rx(t * 9) * .ry(t * 7) * .e(0.15, 0.15, 0.15), s.joueur ? s.teinte : 0xffd9cf, s.perce ? 3.5 : 2) }
    }
}
