import Foundation

public struct Commandes: Sendable { public var avant = 0.0, cote = 0.0, saut = false, course = false; public init() {} }
public let LARG = 0.3, HAUT = 1.7, OEIL = 1.55

/// Physique du personnage, indépendante de l'affichage pour être testable.
public final class Joueur {
    public enum Evenement { case souffle, atterrit, saute, plonge }
    public var x = 0.0, y = 0.0, z = 0.0, vx = 0.0, vy = 0.0, vz = 0.0
    public private(set) var auSol = false, plane = false, nage = false
    public var marche = 0.0
    /// Multiplie la vitesse au sol (guêtres de mousse).
    public var allure = 1.0
    /// Décalage de caméra résorbé après une montée automatique.
    public var lissage = 0.0
    var evenement: Evenement?
    private var tSol = 0.0
    public init() {}

    func occupe(_ m: Milieu) -> Bool { occupe(m, x, y, z) }
    func occupe(_ m: Milieu, _ x: Double, _ y: Double, _ z: Double) -> Bool {
        let y0 = y + 1e-4, y1 = y + HAUT, j0 = bas(y0)
        // Une case plus bas aussi : un palis dépasse d'un demi-bloc dans la case du dessus.
        for i in bas(x - LARG)...bas(x + LARG) { for k in bas(z - LARG)...bas(z + LARG) { for j in (j0 - 1)...bas(y1) {
            guard let bs = m.boites(i, j, k) else { if j >= j0 && m.solide(i, j, k) { return true }; continue }
            let X = Double(i), Y = Double(j), Z = Double(k)
            for b in bs where x + LARG > X + Double(b.x0) / 8 && x - LARG < X + Double(b.x1) / 8 && z + LARG > Z + Double(b.z0) / 8 && z - LARG < Z + Double(b.z1) / 8 && y1 > Y + Double(b.y0) / 8 && y0 < Y + Double(b.y1) / 8 { return true }
        } } }
        return false
    }
    func avance(_ dt: Double, _ c: Commandes, _ lacet: Double, _ m: Milieu) {
        evenement = nil
        let n = Int((dt / 0.012).rounded(.up))
        for _ in 0..<n { pas(dt / Double(n), c, lacet, m) }
        lissage *= exp(-dt * 14)
    }
    private func pas(_ dt: Double, _ c: Commandes, _ lacet: Double, _ m: Milieu) {
        let l = max(1, hypot(c.avant, c.cote)), s = sin(lacet), k = cos(lacet), a = c.avant / l, b = c.cote / l, nageait = nage
        nage = m.eau(x, y + 0.7, z)
        if nage && !nageait && vy < -4 { evenement = .plonge }
        let echelle = !nage && (m.grimpe(x, y - 0.2, z) || m.grimpe(x, y + 0.6, z))
        plane = !auSol && !nage && !echelle && !m.eau(x, y - 0.6, z) && c.saut && vy < 1.5
        let v = plane ? 11.5 : nage ? (c.course ? 4.6 : 3.4) : (c.course ? 7.4 : 4.7) * allure
        // En vol plané, la voile avance toujours un peu dans la direction du regard.
        let av = plane ? max(a, 0.35) : a, cx = (-s * av + k * b) * v, cz = (-k * av - s * b) * v
        let acc = 1 - exp(-dt * (auSol ? 13 : plane ? 2.2 : 3.5))
        vx += (cx - vx) * acc; vz += (cz - vz) * acc
        if nage { vy += ((c.saut ? 3.6 : -1.3) - vy) * (1 - exp(-dt * 6)) }
        // Sur une échelle : on monte en avançant ou en sautant, on descend en reculant, on tient sans rien faire.
        else if echelle { vy += ((c.saut || c.avant > 0 ? 3.4 : c.avant < 0 ? -3.4 : 0) - vy) * (1 - exp(-dt * 12)) }
        else if plane && vy < -1.9 { vy += (-1.9 - vy) * (1 - exp(-dt * 6)) }
        else { vy -= 24 * dt }
        vy = max(vy, -42)
        tSol = auSol ? 0.1 : tSol - dt
        if c.saut && tSol > 0 { vy = 8.6; tSol = 0; auSol = false; evenement = .saute }
        deplace(true, vx * dt, m); deplace(false, vz * dt, m)
        let avant = auSol, chute = vy, ny = y + vy * dt
        auSol = false
        if occupe(m, x, ny, z) {
            if vy < 0 {
                let demi = ny.rounded(.down) + 0.5
                y = demi > ny && !occupe(m, x, demi, z) ? demi : ny.rounded(.down) + 1
                if occupe(m) { y = (y * 2).rounded(.up) / 2; if occupe(m) { y = y.rounded(.up) } }
                auSol = true
                if !avant && chute < -5 { evenement = .atterrit }
            }
            vy = 0
        } else { y = ny }
        if auSol {
            marche += hypot(vx, vz) * dt
            if m.estSouffleur(x, y - 0.5, z) { vy = 31; auSol = false; tSol = 0; evenement = .souffle }
        }
    }
    private func deplace(_ surX: Bool, _ d: Double, _ m: Milieu) {
        if d == 0 { return }
        let nx = x + (surX ? d : 0), nz = z + (surX ? 0 : d)
        if !occupe(m, nx, y, nz) { x = nx; z = nz; return }
        // En nageant contre une berge, on s'y hisse.
        if m.eau(x, y + 0.2, z) && vy > 0 { vy = max(vy, 6.5) }
        // Enjambe un bloc sans avoir à sauter.
        let pied = ((y + 1e-3) * 2).rounded(.down) / 2
        for h in [0.5, 1.0] { let y1 = pied + h; if auSol && !occupe(m, nx, y1, nz) && !occupe(m, x, y1, z) { lissage += y - y1; x = nx; z = nz; y = y1; return } }
        if surX { vx = 0 } else { vz = 0 }
    }
}
