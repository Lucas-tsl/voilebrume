import Foundation

typealias Bati = [(x: Int, y: Int, z: Int, b: Int)]
/// Refuge rond en ruban tressé, avec une porte fermée par un rideau de brume.
func refuge(_ x: Int, _ y: Int, _ z: Int) -> Bati {
    var o: Bati = []
    for i in -3...3 { for k in -3...3 { for j in -1...4 {
        let p = hypot(Double(i), Double(k)), d = hypot(p, Double(max(0, j)) * 0.82)
        guard j == -1 ? p <= 3.4 : d > 2.65 && d <= 3.55 else { continue }
        o.append((x + i, y + j, z + k, k == 3 && i == 0 && (j == 0 || j == 1) ? B.rideau : j == 1 && abs(i) == 3 && k == 0 ? B.verre : B.tresse))
    } } }
    o.append((x, y + 2, z, B.lanterne)); return o
}
func passerelle(_ x: Int, _ y: Int, _ z: Int, _ dx: Int, _ dz: Int) -> Bati {
    (0..<14).flatMap { i in [0, 1].map { c in (x + dx * i + (dz != 0 ? c : 0), y, z + dz * i + (dx != 0 ? c : 0), i % 5 == 4 && c == 1 ? B.verre : B.tresse) } }
}

/// Objet tenu en main, posé dans le repère de la caméra.
func piecesMain(_ id: Int, _ m: M4, _ t: Double, _ o: inout Pieces) {
    guard let q = OBJETS[id] else {
        guard id > 0, id < NB else { return }
        return // les blocs tenus sont dessinés par le moteur de rendu, avec leur texture
    }
    let bois: UInt32 = 0x8a5f45
    switch q.genre {
    case .diapason:
        o.met(.cylindre, m * .t(0, -0.21, 0) * .e(0.027, 0.42, 0.027), bois)
        for k in 0..<4 { o.met(.tore, m * .t(0, -0.05 + Double(k) * 0.035, 0) * .rx(.pi / 2) * .e(0.028, 0.028, 0.03), 0xd8b48a) }
        for s in [-1.0, 1] {
            o.met(.cylindre, m * .t(0, 0.2, 0) * .rz(-s * 0.95) * .e(0.027, 0.15, 0.027), q.couleur, 0.15); o.met(.boule, m * .t(s * 0.122, 0.287, 0) * .e(0.03, 0.03, 0.03), q.couleur, 0.15)
            o.met(.cylindre, m * .t(s * 0.122, 0.287, 0) * .rz(s * 0.03) * .e(0.026, 0.27, 0.026), q.couleur, 0.15); o.met(.boule, m * .t(s * 0.115, 0.56, 0) * .e(0.034, 0.034, 0.034), q.couleur, 0.6)
        }
    case .lame:
        for a in [-0.55, -0.27, 0, 0.27, 0.55] { o.met(.plume, m * .t(0, 0, a * 0.04) * .rz(a) * .e(0.85, 1 - abs(a) * 0.25, 1), a == 0 ? q.couleur : q.couleur, 0.12) }
        o.met(.cylindre, m * .t(0, -0.2, 0) * .e(0.026, 0.22, 0.026), bois); o.met(.boule, m * .e(0.05, 0.05, 0.035), 0xd8b48a); o.met(.boule, m * .t(0, -0.21, 0) * .e(0.034, 0.034, 0.034), 0xd8b48a)
    case .pique:
        o.met(.cylindre, m * .t(0, -0.65, 0) * .e(0.02, 1.3, 0.02), bois)
        for s in [-1.0, 1] { for k in 0..<5 { let a = Double(k) * 0.32; o.met(.boule, m * .t(s * sin(a) * 0.15, 0.62 + (1 - cos(a)) * 0.17, 0) * .rz(s * (1.57 - a)) * .e(0.024 - Double(k) * 0.003, 0.045, 0.018), q.couleur, 0.2) } }
        o.met(.cone, m * .t(0, 0.62, 0) * .e(0.035, 0.36, 0.02), q.couleur, 0.25); o.met(.tore, m * .t(0, 0.58, 0) * .rx(.pi / 2) * .e(0.032, 0.032, 0.05), 0xffc98a, 0.3)
    case .fronde:
        o.met(.cylindre, m * .t(0, -0.26, 0) * .e(0.028, 0.32, 0.028), bois)
        for s in [-1.0, 1] { o.met(.cylindre, m * .t(0, 0.04, 0) * .rz(-s * 0.6) * .e(0.022, 0.27, 0.022), bois); o.met(.cylindre, m * .t(s * 0.152, 0.262, 0) * .rz(s * 1.85) * .e(0.006, 0.16, 0.006), 0xf6efe4) }
        o.met(.boule, m * .t(0, 0.21, 0) * .e(0.055, 0.055, 0.055), q.couleur, 1.4 + Float(sin(t * 3)) * 0.4)
    case .fruit:
        o.met(.boule, m * .e(0.1, 0.125, 0.1), q.couleur, 0.15); o.met(.plume, m * .t(0, 0.1, 0) * .rz(-0.7) * .e(0.5, 0.3, 1), 0x7fa050)
    case .plan: o.met(.cylindre, m * .rz(1.2) * .t(0, -0.21, 0) * .e(0.045, 0.42, 0.045), 0xf6efe4); o.met(.tore, m * .rz(1.2) * .rx(.pi / 2) * .e(0.043, 0.043, 0.06), q.couleur)
    }
}
