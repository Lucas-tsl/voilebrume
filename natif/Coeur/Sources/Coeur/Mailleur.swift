import Foundation

/// Marge copiée autour de la parcelle : égale à la portée maximale de la lumière.
let MB = 10, W = T + 2 * MB
private let A = W * W, VOL = A * H

/// Axes tangents de chaque face, avec T × B = N. Repris tels quels dans le nuanceur.
struct Face { let n: Int, t: Int, b: Int, N: (Int, Int, Int), T: (Int, Int, Int), B: (Int, Int, Int) }
let FACES: [Face] = [
    Face(n: 1, t: A, b: W, N: (1, 0, 0), T: (0, 1, 0), B: (0, 0, 1)),
    Face(n: -1, t: W, b: A, N: (-1, 0, 0), T: (0, 0, 1), B: (0, 1, 0)),
    Face(n: A, t: W, b: 1, N: (0, 1, 0), T: (0, 0, 1), B: (1, 0, 0)),
    Face(n: -A, t: 1, b: W, N: (0, -1, 0), T: (1, 0, 0), B: (0, 0, 1)),
    Face(n: W, t: 1, b: A, N: (0, 0, 1), T: (1, 0, 0), B: (0, 1, 0)),
    Face(n: -W, t: A, b: 1, N: (0, 0, -1), T: (0, 1, 0), B: (1, 0, 0)),
]

/// Un sommet de brin d'herbe ou de feuille : 12 octets. Positions en 1/256 de bloc.
public struct Brin: Sendable {
    public var x: Int16, y: Int16, z: Int16
    /// Souplesse au vent, de 0 à 255.
    public var souple: UInt16
    public var matiere: UInt8, ciel: UInt8, halo: UInt8, alea: UInt8
}
public struct Maillage: Sendable {
    /// Quatre sommets de 8 octets par face : x y z coin | matière ciel halo face+masque.
    public var opaque: [UInt8], profond: [UInt8], clair: [UInt8], brins: [Brin], yMin: Int, yMax: Int
}

/// Calcule lumière et géométrie. Une instance par fil : elle réutilise ses tampons.
final class Mailleur {
    private var ciel = [UInt8](repeating: 0, count: VOL), halo = [UInt8](repeating: 0, count: VOL)
    private var filesC = [[Int]](repeating: [], count: 11), filesH = [[Int]](repeating: [], count: 11)

    private static func propage(_ v: UnsafeMutablePointer<UInt8>, _ b: UnsafePointer<UInt8>, _ files: inout [[Int]]) {
        for L in stride(from: 10, to: 1, by: -1) {
            let l = UInt8(L), f = files[L]
            for i in f where v[i] == l {
                let x = i % W, z = (i / W) % W, y = i / A
                func va(_ j: Int) { if !OPAQUE[Int(b[j])] && v[j] < l - 1 { v[j] = l - 1; files[L - 1].append(j) } }
                if x > 0 { va(i - 1) }; if x < W - 1 { va(i + 1) }
                if z > 0 { va(i - W) }; if z < W - 1 { va(i + W) }
                if y > 0 { va(i - A) }; if y < H - 1 { va(i + A) }
            }
        }
    }
    private func eclaire(_ b: UnsafePointer<UInt8>) {
        for i in 0...10 { filesC[i].removeAll(keepingCapacity: true); filesH[i].removeAll(keepingCapacity: true) }
        ciel.withUnsafeMutableBufferPointer { cp in halo.withUnsafeMutableBufferPointer { hp in
            let c = cp.baseAddress!, h = hp.baseAddress!
            c.update(repeating: 0, count: VOL); h.update(repeating: 0, count: VOL)
            for k in 0..<A { var i = k + (H - 1) * A; while i >= 0 && !OPAQUE[Int(b[i])] { c[i] = 10; i -= A } }
            for i in 0..<VOL {
                if c[i] == 10 {
                    let x = i % W, z = (i / W) % W
                    if (x > 0 && c[i - 1] < 9) || (x < W - 1 && c[i + 1] < 9) || (z > 0 && c[i - W] < 9) || (z < W - 1 && c[i + W] < 9) { filesC[10].append(i) }
                }
                let e = LUEUR[Int(b[i])]
                if e > 0 { h[i] = e; filesH[Int(e)].append(i) }
            }
            Mailleur.propage(c, b, &filesC); Mailleur.propage(h, b, &filesH)
        } }
    }

    func maille(_ blocs: [UInt8], graine s: Int) -> Maillage {
        blocs.withUnsafeBufferPointer { bp in
            let b = bp.baseAddress!
            eclaire(b)
            var yMin = H, yMax = 0
            var opaque: [UInt8] = [], profond: [UInt8] = [], clair: [UInt8] = [], brins: [Brin] = []
            opaque.reserveCapacity(1 << 17)
            for y in 1..<(H - 1) { for z in 0..<T { for x in 0..<T {
                let i = x + MB + (z + MB) * W + y * A, m = Int(b[i])
                if m == 0 { continue }
                if DEMI[m] { dalle(b, i, x, y, z, m, &opaque); yMin = min(yMin, y); yMax = max(yMax, y); continue }
                if FACONNE[m] { piece(b, i, x, y, z, m, s, &opaque, &brins); yMin = min(yMin, y); yMax = max(yMax, y); continue }
                let transp = !OPAQUE[m]
                for f in 0..<6 {
                    let F = FACES[f], j = i + F.n, vo = Int(b[j])
                    if OPAQUE[vo] || (transp && vo == m) { continue }
                    // La nappe d'eau et le verre n'ont pas besoin de face contre l'eau, sinon elle se verrait double.
                    if m == B.eau && vo != 0 { continue }
                    yMin = min(yMin, y); yMax = max(yMax, y)
                    @inline(__always) func op(_ k: Int) -> Int { OPAQUE[Int(b[k])] ? 1 : 0 }
                    let masque = (1 - op(i - F.t)) | ((1 - op(i + F.t)) << 1) | ((1 - op(i - F.b)) << 2) | ((1 - op(i + F.b)) << 3)
                    var ao = (0, 0, 0, 0), lc = (UInt8(0), UInt8(0), UInt8(0), UInt8(0)), lh = lc
                    withUnsafeMutableBytes(of: &ao) { ap in let ap = ap.bindMemory(to: Int.self); withUnsafeMutableBytes(of: &lc) { lc in withUnsafeMutableBytes(of: &lh) { lh in
                        for c in 0..<4 {
                            let st = c == 1 || c == 2 ? F.t : -F.t, sb = c >= 2 ? F.b : -F.b, p = op(j + st), q = op(j + sb), r = p + q == 2 ? 1 : op(j + st + sb)
                            ap[c] = 3 - p - q - r
                            var n = 1, sc = Int(ciel[j]), sh = Int(halo[j])
                            if p == 0 { n += 1; sc += Int(ciel[j + st]); sh += Int(halo[j + st]) }
                            if q == 0 { n += 1; sc += Int(ciel[j + sb]); sh += Int(halo[j + sb]) }
                            if r == 0 { n += 1; sc += Int(ciel[j + st + sb]); sh += Int(halo[j + st + sb]) }
                            lc[c] = UInt8(sc * 25 / n); lh[c] = UInt8(sh * 25 / n)
                        }
                    } } }
                    let aos = [ao.0, ao.1, ao.2, ao.3], cs = [lc.0, lc.1, lc.2, lc.3], hs = [lh.0, lh.1, lh.2, lh.3], d = aos[0] + aos[2] < aos[1] + aos[3] ? 1 : 0
                    func ecrit(_ o: inout [UInt8]) {
                        for k in 0..<4 {
                            let c = (k + d) & 3, u = c == 1 || c == 2 ? 1 : 0, v = c >= 2 ? 1 : 0
                            o.append(UInt8(x + (F.N.0 > 0 ? 1 : 0) + F.T.0 * u + F.B.0 * v))
                            o.append(UInt8(y + (F.N.1 > 0 ? 1 : 0) + F.T.1 * u + F.B.1 * v))
                            o.append(UInt8(z + (F.N.2 > 0 ? 1 : 0) + F.T.2 * u + F.B.2 * v))
                            o.append(UInt8(u | (v << 1) | (aos[c] << 2)))
                            o.append(UInt8(m)); o.append(cs[c]); o.append(hs[c]); o.append(UInt8(f | (masque << 3)))
                        }
                    }
                    if transp { ecrit(&clair) } else if ciel[j] == 0 { ecrit(&profond) } else {
                        ecrit(&opaque)
                        if ciel[j] > 3 { pousse(m, f, x, y, z, vo, ciel[j], halo[j], s, &brins) }
                    }
                }
            } } }
            return Maillage(opaque: opaque, profond: profond, clair: clair, brins: brins, yMin: yMin, yMax: yMax + 1)
        }
    }

    /// Une dalle : la moitié basse d'un bloc. Les sommets du haut portent un drapeau « demi-hauteur » (bit 5 du coin).
    private func dalle(_ b: UnsafePointer<UInt8>, _ i: Int, _ x: Int, _ y: Int, _ z: Int, _ m: Int, _ o: inout [UInt8]) {
        let aspect = UInt8(apparence(m)), lc = UInt8(Int(ciel[i]) * 25), lh = UInt8(Int(halo[i]) * 25)
        for f in 0..<6 {
            let F = FACES[f], vo = Int(b[i + F.n])
            // Le dessus reste toujours visible ; un flanc ou le dessous disparaît contre un bloc plein ou une autre dalle.
            if f != 2 && (OPAQUE[vo] || (f != 3 && DEMI[vo])) { continue }
            for c in 0..<4 {
                let u = c == 1 || c == 2 ? 1 : 0, v = c >= 2 ? 1 : 0
                let dy = (F.N.1 > 0 ? 1 : 0) + F.T.1 * u + F.B.1 * v
                o.append(UInt8(x + (F.N.0 > 0 ? 1 : 0) + F.T.0 * u + F.B.0 * v)); o.append(UInt8(y)); o.append(UInt8(z + (F.N.2 > 0 ? 1 : 0) + F.T.2 * u + F.B.2 * v))
                o.append(UInt8(u | (v << 1) | (3 << 2) | (dy > 0 ? 32 : 0)))
                o.append(aspect); o.append(lc); o.append(lh); o.append(UInt8(f | (15 << 3)))
            }
        }
    }

    /// Une pièce façonnée : ses boîtes, en huitièmes de bloc (bit 4 du coin : x et z sont en huitièmes, les bits 5 à 7 portent les huitièmes de y).
    private func piece(_ b: UnsafePointer<UInt8>, _ i: Int, _ x: Int, _ y: Int, _ z: Int, _ m: Int, _ s: Int, _ o: inout [UInt8], _ brins: inout [Brin]) {
        let lc = UInt8(Int(ciel[i]) * 25), lh = UInt8(Int(halo[i]) * 25)
        if stade(m) > 0 { culture(m, x, y, z, ciel[i], halo[i], s, &brins); return }
        guard let bs = boites(m, heurt: false, { Int(b[i + $0 + $1 * A + $2 * W]) }) else { return }
        for q in bs {
            let lo = [q.x0, q.y0, q.z0], hi = [q.x1, q.y1, q.z1]
            for f in 0..<6 {
                let F = FACES[f], N = [F.N.0, F.N.1, F.N.2], Tg = [F.T.0, F.T.1, F.T.2], Bi = [F.B.0, F.B.1, F.B.2]
                // Une face plaquée contre un bloc plein ne se voit pas.
                let e = N[0] != 0 ? 0 : N[1] != 0 ? 1 : 2
                if (N[e] > 0 ? hi[e] == 8 : lo[e] == 0) && OPAQUE[Int(b[i + F.n])] { continue }
                for c in 0..<4 {
                    let u = c == 1 || c == 2 ? 1 : 0, v = c >= 2 ? 1 : 0
                    var p = [0, 0, 0]
                    for k in 0..<3 { let w: Int = Tg[k] * u + Bi[k] * v; if N[k] > 0 { p[k] = hi[k] } else if N[k] < 0 { p[k] = lo[k] } else { p[k] = lo[k] + (hi[k] - lo[k]) * w } }
                    let yy = y * 8 + p[1]
                    o.append(UInt8(x * 8 + p[0])); o.append(UInt8(yy / 8)); o.append(UInt8(z * 8 + p[2]))
                    let coin: Int = u + v * 2 + 12 + 16 + (yy % 8) * 32
                    o.append(UInt8(coin))
                    o.append(UInt8(q.aspect)); o.append(lc); o.append(lh); o.append(UInt8(f | (15 << 3)))
                }
            }
        }
    }
    /// Une culture : quelques tiges qui s'allongent à chaque stade, et des bourgeons de la couleur du fruit quand elle est mûre.
    private func culture(_ m: Int, _ x: Int, _ y: Int, _ z: Int, _ c: UInt8, _ h: UInt8, _ s: Int, _ o: inout [Brin]) {
        let st = stade(m), k = Double(c) / 10
        func ajoute(_ p: SIMD3<Double>, _ souple: Double, _ mt: Int, _ al: Double) {
            func e(_ v: Double) -> Int16 { Int16(max(-32000, min(32000, v * 256))) }
            o.append(Brin(x: e(p.x), y: e(p.y), z: e(p.z), souple: UInt16(souple * 255), matiere: UInt8(mt), ciel: UInt8(k * 250), halo: h * 25, alea: UInt8(al * 255)))
        }
        for n in 0..<(4 + st * 3) {
            func r(_ q: Int) -> Double { hash(s &+ 91 &+ q, x &* 5 &+ n, y, z &* 3) }
            let base = SIMD3(Double(x) + 0.12 + r(1) * 0.76, Double(y), Double(z) + 0.12 + r(2) * 0.76), a = r(3) * 6.283
            let cote = SIMD3(cos(a), 0, sin(a)), ht = (0.14 + r(4) * 0.1) * Double(st) + 0.1, l = 0.03 + 0.012 * Double(st)
            let som = base + SIMD3(-sin(a) * 0.1, ht, cos(a) * 0.1)
            ajoute(base - cote * l, 0, B.mousse, r(5)); ajoute(base + cote * l, 0, B.mousse, r(5)); ajoute(som, 1, st == 3 ? m : B.voile, r(5))
            if st == 3 && n % 2 == 0 { ajoute(som - cote * 0.07, 1, m, 1); ajoute(som + cote * 0.07, 1, m, 1); ajoute(som + SIMD3(0, 0.14, 0), 1, m, 1) }
        }
    }

    /// Herbes sur la mousse, fleurs sur la bruyère, feuilles qui débordent des houppiers.
    private func pousse(_ m: Int, _ f: Int, _ x: Int, _ y: Int, _ z: Int, _ vo: Int, _ c: UInt8, _ h: UInt8, _ s: Int, _ o: inout [Brin]) {
        let feuille = m == B.voile || m == B.rousse
        guard feuille || (f == 2 && vo == 0 && (m == B.mousse || m == B.lilas)) else { return }
        let g = hash(s &+ 71, x &+ f &* 31, y, z), k = Double(c) / 10
        let n = feuille ? 4 : g < 0.62 ? 5 + Int(g * 10) : 0
        if n == 0 { return }
        let F = FACES[f], N = SIMD3(Double(F.N.0), Double(F.N.1), Double(F.N.2)), Tg = SIMD3(Double(F.T.0), Double(F.T.1), Double(F.T.2)), Bi = SIMD3(Double(F.B.0), Double(F.B.1), Double(F.B.2))
        let O = SIMD3(Double(x) + (F.N.0 > 0 ? 1 : 0), Double(y) + (F.N.1 > 0 ? 1 : 0), Double(z) + (F.N.2 > 0 ? 1 : 0))
        func ajoute(_ p: SIMD3<Double>, _ souple: Double, _ mt: Int, _ al: Double) {
            func e(_ v: Double) -> Int16 { Int16(max(-32000, min(32000, v * 256))) }
            o.append(Brin(x: e(p.x), y: e(p.y), z: e(p.z), souple: UInt16(souple * 255), matiere: UInt8(mt), ciel: UInt8(k * 250), halo: h * 25, alea: UInt8(al * 255)))
        }
        for i in 0..<n {
            func r(_ q: Int) -> Double { hash(s &+ 73 &+ q, x &* 7 &+ i, y &* 6 &+ f, z) }
            let base = O + Tg * r(1) + Bi * r(2), a = r(3) * 6.283
            let cote = Tg * cos(a) + Bi * sin(a), al = r(4)
            if feuille {
                // Deux triangles repliés le long d'une nervure : une feuille en losange.
                let dir = N * (0.55 + r(5) * 0.5) + (Bi * cos(a) - Tg * sin(a)) * 0.6 + SIMD3(0, -0.15, 0), L = 0.26 + r(6) * 0.2, l = 0.09 + r(7) * 0.05
                let p0 = base - N * 0.04, p1 = p0 + dir * (L * 0.55) + cote * l, p2 = p0 + dir * L + SIMD3(0, -0.05, 0), p3 = p0 + dir * (L * 0.55) - cote * l
                ajoute(p0, 0.1, m, al); ajoute(p1, 0.45, m, al); ajoute(p2, 0.8, m, al)
                ajoute(p0, 0.1, m, al); ajoute(p2, 0.8, m, al); ajoute(p3, 0.45, m, al)
            } else {
                let ht = (m == B.lilas ? 0.22 : 0.18) + r(5) * 0.34, l = 0.028 + r(6) * 0.022, pli = (Bi * cos(a) - Tg * sin(a)) * (0.06 + r(7) * 0.16)
                let p0 = base - cote * l, p1 = base + cote * l, som = base + N * ht + pli
                ajoute(p0, 0, B.mousse, al); ajoute(p1, 0, B.mousse, al); ajoute(som, 1, m, al)
                if m == B.lilas && r(8) > 0.4 { // clochette
                    ajoute(som - cote * 0.05, 1, B.lilas, 1); ajoute(som + cote * 0.05, 1, B.lilas, 1); ajoute(som + N * 0.12, 1, B.lilas, 1)
                }
            }
        }
    }
}
