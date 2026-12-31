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
func piecesMain(_ id: Int, _ m: M4, _ t: Double, _ o: inout Pieces, tension: Double = 0) {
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
    case .lame: // éventail de plumes minérales ; l'étoilite luit et porte deux plumes de plus
        let fin = id == O.lame3, angles: [Double] = fin ? [-0.78, -0.52, -0.26, 0, 0.26, 0.52, 0.78] : [-0.55, -0.27, 0, 0.27, 0.55]
        for a in angles { o.met(.plume, m * .t(0, 0, a * 0.04) * .rz(a) * .e(0.85, 1 - abs(a) * 0.25, 1), q.couleur, fin ? 0.45 : 0.12) }
        if id != O.lame1 { for a in angles.dropFirst().dropLast() { o.met(.octa, m * .rz(a) * .t(0, 0.2, 0.012) * .e(0.012, 0.03, 0.008), 0xfff0d0, fin ? 1.4 : 0.5) } }
        o.met(.cylindre, m * .t(0, -0.2, 0) * .e(0.026, 0.22, 0.026), bois); o.met(.boule, m * .e(0.05, 0.05, 0.035), 0xd8b48a); o.met(.boule, m * .t(0, -0.21, 0) * .e(0.034, 0.034, 0.034), 0xd8b48a)
    case .pique:
        let fin = id == O.pique2
        o.met(.cylindre, m * .t(0, -0.65, 0) * .e(0.02, 1.3, 0.02), bois)
        for s in [-1.0, 1] { for k in 0..<5 { let a = Double(k) * 0.32; o.met(.boule, m * .t(s * sin(a) * 0.15, 0.62 + (1 - cos(a)) * 0.17, 0) * .rz(s * (1.57 - a)) * .e(0.024 - Double(k) * 0.003, 0.045, 0.018), q.couleur, fin ? 0.6 : 0.2) } }
        o.met(.cone, m * .t(0, 0.62, 0) * .e(0.035, fin ? 0.44 : 0.36, 0.02), q.couleur, fin ? 0.7 : 0.25); o.met(.tore, m * .t(0, 0.58, 0) * .rx(.pi / 2) * .e(0.032, 0.032, 0.05), 0xffc98a, 0.3)
        if fin { o.met(.octa, m * .t(0, 0.74, 0) * .ry(t * 2) * .e(0.03, 0.05, 0.03), 0xfff0ff, 2.2) }
    case .maillet: // une cloche montée en marteau, dont le battant luit
        let fin = id == O.maillet2, tete = m * .t(0, 0.5, 0), lueur: Float = 1.3 + Float(sin(t * 4)) * 0.3
        o.met(.cylindre, m * .t(0, -0.32, 0) * .e(0.03, 0.84, 0.03), bois)
        for k in 0..<3 { o.met(.tore, m * .t(0, -0.2 + Double(k) * 0.05, 0) * .rx(.pi / 2) * .e(0.031, 0.031, 0.04), 0xd8b48a) }
        o.met(.cloche, tete * .rz(.pi / 2) * .t(0, -0.13, 0) * .e(0.42, 0.56, 0.42), q.couleur, fin ? 0.35 : 0.1)
        o.met(.tore, tete * .t(0.155, 0, 0) * .ry(.pi / 2) * .e(0.15, 0.15, 0.14), 0xd8b48a, 0.1)
        o.met(.boule, tete * .t(0.12, 0, 0) * .e(0.055, 0.055, 0.055), 0xffe3a1, lueur)
        o.met(.boule, tete * .t(-0.13, 0, 0) * .e(0.075, 0.075, 0.075), q.couleur, 0.1); o.met(.cone, tete * .t(-0.18, 0, 0) * .rz(.pi / 2) * .e(0.05, 0.14, 0.05), 0xd8b48a)
        if fin { for k in 0..<3 { o.met(.octa, tete * .rx(Double(k) * 2.09 + t) * .t(0.02, 0.2, 0) * .e(0.018, 0.035, 0.018), 0xfff0ff, 1.8) } }
    case .harpe: // croissant tendu de cordes de lumière
        let fin = id == O.harpe2, k = Float(tension)
        for i in 0..<11 { let a = -1.25 + Double(i) * 0.25; o.met(.boule, m * .t(0.1 - cos(a) * 0.17, 0.1 + sin(a) * 0.31, 0) * .rz(a) * .e(0.03 - abs(a) * 0.008, 0.05, 0.022), i % 2 == 0 ? bois : 0xd8b48a) }
        for i in 0..<(fin ? 5 : 4) {
            let x = Double(i) * 0.032, h = 0.5 - Double(i) * 0.075, vib = sin(t * 30 + Double(i)) * 0.004 * tension
            o.met(.cylindre, m * .t(x + vib, 0.1 - h / 2, 0) * .e(0.0045, h, 0.0045), q.couleur, 0.7 + k * 3)
        }
        o.met(.octa, m * .t(0.046, 0.434, 0) * .e(0.022, 0.04, 0.022), q.couleur, 1 + k * 2)
        if tension > 0 { let r = 0.015 + tension * 0.045; o.met(.boule, m * .t(0.05, 0.1, 0) * .e(r, r, r), 0xffffff, 1.5 + k * 3) }
    case .ecu: // pavois rond, lanterne au centre et pétales de cuivre
        let lueur: Float = 1.7 + Float(sin(t * 2.5)) * 0.3
        o.met(.boule, m * .e(0.25, 0.3, 0.035), 0x3f6f78); o.met(.tore, m * .e(0.212, 0.255, 0.16), q.couleur, 0.1)
        for k in 0..<6 { o.met(.plume, m * .t(0, 0, 0.03) * .rz(Double(k) * 1.047 + 0.5) * .t(0, 0.05, 0) * .e(0.95, 0.36, 1), k % 2 == 0 ? 0x5fc2ae : 0x8fd8d2, 0.15) }
        o.met(.boule, m * .t(0, 0, 0.04) * .e(0.062, 0.062, 0.05), 0xffe3a1, lueur); o.met(.tore, m * .t(0, 0, 0.04) * .e(0.07, 0.07, 0.1), 0xd8b48a)
    case .mante: // mante pliée sur le bras, fermoir en goutte
        for k in 0..<4 { o.met(.boule, m * .t(0, 0.02 + Double(k) * 0.05, 0) * .rz(sin(t * 1.3 + Double(k)) * 0.05) * .e(0.2 - Double(k) * 0.025, 0.045, 0.13), k % 2 == 0 ? q.couleur : 0xd8f0f4, 0.05) }
        o.met(.tore, m * .t(0, 0.22, 0.02) * .e(0.05, 0.05, 0.08), 0xd8b48a); o.met(.boule, m * .t(0, 0.22, 0.03) * .e(0.03, 0.03, 0.03), 0xd9f2e6, 1.2)
    case .fronde:
        o.met(.cylindre, m * .t(0, -0.26, 0) * .e(0.028, 0.32, 0.028), bois)
        for s in [-1.0, 1] { o.met(.cylindre, m * .t(0, 0.04, 0) * .rz(-s * 0.6) * .e(0.022, 0.27, 0.022), bois); o.met(.cylindre, m * .t(s * 0.152, 0.262, 0) * .rz(s * 1.85) * .e(0.006, 0.16, 0.006), 0xf6efe4) }
        o.met(.boule, m * .t(0, 0.21, 0) * .e(0.055, 0.055, 0.055), q.couleur, 1.4 + Float(sin(t * 3)) * 0.4)
    case .fruit:
        o.met(.boule, m * .e(0.1, 0.125, 0.1), q.couleur, 0.15); o.met(.plume, m * .t(0, 0.1, 0) * .rz(-0.7) * .e(0.5, 0.3, 1), 0x7fa050)
    case .plan: o.met(.cylindre, m * .rz(1.2) * .t(0, -0.21, 0) * .e(0.045, 0.42, 0.045), 0xf6efe4); o.met(.tore, m * .rz(1.2) * .rx(.pi / 2) * .e(0.043, 0.043, 0.06), q.couleur)
    }
}
