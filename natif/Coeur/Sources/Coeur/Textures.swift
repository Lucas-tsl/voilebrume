import Foundation

/// Bruit périodique : les textures se raccordent sur `per` cases.
private func bp(_ s: Int, _ x: Double, _ y: Double, _ per: Int) -> Double {
    let fx = x.rounded(.down), fy = y.rounded(.down), xi = Int(fx), yi = Int(fy), u = x - fx, v = y - fy
    func h(_ a: Int, _ b: Int) -> Double { hash(s, ((a % per) + per) % per, ((b % per) + per) % per) }
    let su = u * u * (3 - 2 * u), sv = v * v * (3 - 2 * v)
    return mix(mix(h(xi, yi), h(xi + 1, yi), su), mix(h(xi, yi + 1), h(xi + 1, yi + 1), su), sv)
}
private func onde(_ v: Double) -> Double { 0.5 + 0.5 * sin(v * .pi * 2) }

/// Matières peintes par calcul sur des dalles de 4 × 4 blocs : couleur et émission, puis relief.
public struct Textures: Sendable {
    public static let cote = 256
    /// RVBA par couche : couleur sRVB, émission dans l'alpha.
    public let couleur: [UInt8]
    /// Pente x, pente y, creux, brillance.
    public let relief: [UInt8]

    /// Clarté, émission et brillance d'un point ; x et y vont de 0 à 1.
    private static func motif(_ m: Int, _ x: Double, _ y: Double) -> (Double, Double, Double) {
        func n(_ f: Int, _ s: Int = 1) -> Double { bp(m * 97 + s, x * Double(f), y * Double(f), f) }
        let u = (x * 4).truncatingRemainder(dividingBy: 1) - 0.5, v = (y * 4).truncatingRemainder(dividingBy: 1) - 0.5, d = hypot(u, v)
        switch m {
        case B.mousse: return ((n(16) > 0.6 ? 0.1 : 0) + n(5) * 0.26 + n(32, 3) * 0.2 + n(90, 4) * 0.2 - 0.36, 0, 0.05)
        case B.terreau: let c = n(22, 4); return (n(7) * 0.3 + (c > 0.72 ? 0.2 : 0) + n(64, 3) * 0.18 - 0.29, 0, 0.05)
        case B.feuilletee: return (onde(y * 8 + n(4) * 1.6) * 0.16 + n(24, 2) * 0.2 + n(7, 5) * 0.14 + n(72, 6) * 0.14 - 0.32, 0, 0.16)
        case B.basalte: return (pow(onde(x * 12 + n(4) * 0.7), 3) * 0.3 + n(16, 2) * 0.12 + n(80, 3) * 0.1 - 0.19, 0, 0.3)
        case B.sel: return (abs(onde((x + y) * 5 + n(5) * 1.2) - 0.5) * 0.3 + n(24, 2) * 0.12 + n(80, 3) * 0.1 - 0.22, 0, 0.1)
        case B.poudre: return (onde(y * 9 + x * 2 + n(3) * 1.5) * 0.11 + n(100, 2) * 0.16 - 0.13, 0, 0.12)
        case B.corail: return ((abs(n(9) - 0.5) < 0.04 ? -0.2 : 0) + n(5, 2) * 0.22 + n(60, 3) * 0.14 - 0.14, 0, 0.1)
        case B.lilas: return ((n(26) > 0.62 ? 0.24 : 0) + n(6, 2) * 0.3 + n(40, 4) * 0.16 - 0.32, 0, 0.05)
        case B.ruban: return (onde(x * 12 + sin(y * .pi * 4) * 0.15 + n(3) * 0.5) * 0.2 + n(20, 3) * 0.16 + bp(m * 97 + 6, x * 64, y * 8, 8) * 0.2 - 0.27, 0, 0.12)
        case B.voile, B.rousse: return ((n(14) > 0.56 ? 0.16 : 0) + (n(22, 5) < 0.36 ? -0.2 : 0) + n(5, 3) * 0.26 + n(34, 2) * 0.16 + n(80, 7) * 0.12 - 0.3, 0.02, 0.18)
        case B.verre: return (n(4) * 0.2 - 0.05, 0.08, 0.9)
        case B.ambre: return (n(6) * 0.4 + (n(30, 2) > 0.75 ? 0.2 : 0) - 0.24, 0.25 + n(6) * 0.75, 0.8)
        case B.eclat: return (onde((x + y * 2) * 8) * 0.25, 0.65 + n(8) * 0.35, 0.9)
        case B.souffleur: let o = onde(d * 4); return (o * 0.2 - 0.1, o * 0.7, 0.4)
        case B.tresse:
            let a = onde(x * 16), b = onde(y * 16), c = (Int(x * 16) + Int(y * 16)) % 2
            return ((c == 1 ? a : b) * 0.36 + bp(m * 97 + 2, x * (c == 1 ? 96 : 12), y * (c == 1 ? 12 : 96), 12) * 0.1 - 0.25, 0, 0.14)
        case B.ondulee: let l = onde(y * 12 + sin(x * .pi * 8) * 0.3); return ((l < 0.12 ? -0.3 : l * 0.12) + n(16) * 0.08 + n(64, 2) * 0.1 - 0.1, 0, 0.12)
        case B.lanterne: return ((d > 0.4 ? -0.3 : 0) + n(20) * 0.12, d < 0.38 ? 1 - d : 0.12, 0.6)
        case B.vitrail: let k = abs(((x + y) * 8).truncatingRemainder(dividingBy: 1) - 0.5) + abs(((x - y + 2) * 8).truncatingRemainder(dividingBy: 1) - 0.5); return (k * 0.35 - 0.2, 0.25, 0.9)
        case B.socle: return (onde(x * 4 + sin(y * 12.566) * 0.2) * 0.1 + n(20) * 0.08 + n(90, 2) * 0.08 - 0.14, 0, 0.3)
        case B.coeur: return (n(8) * 0.3 - 0.1, n(8) > 0.7 ? 0.25 : 0, 0.8)
        case B.coeurVif: return (0.05, 0.8 + n(8) * 0.2, 0.9)
        case B.poli: let q = max(abs(u), abs(v)); return ((q > 0.36 && q < 0.4 ? 0.2 : 0) + n(12) * 0.07 - 0.04, 0, 0.7)
        case B.cuivre: let k = onde(hypot(n(4), n(4, 7)) * 7 + x * 2 + y); return (k > 0.7 ? 0.45 : -0.2 + n(16) * 0.2, k > 0.7 ? 0.24 : 0, k > 0.7 ? 0.9 : 0.2)
        case B.etoilite: let a = atan2(v, u), e = d < 0.2 + 0.17 * cos(a * 6); return ((e ? 0.15 : -0.3) + n(12) * 0.1, e ? 0.45 : 0, e ? 0.9 : 0.4)
        case B.rideau: return (onde(x * 12 + n(3)) * 0.12 - 0.04, 0.2, 0.3)
        case B.nid: let a = atan2(v, u); return (onde(d * 7 + a / 6.283) * 0.4 + n(48) * 0.12 - 0.3, 0, 0.08)
        case B.eau: return (0, 0, 1)
        case B.neige: return (n(8) * 0.06 + n(100, 2) * 0.07 - 0.09, 0, 0.35)
        default: return (n(8) * 0.3 + n(24, 2) * 0.15 - 0.2, 0, 0.1)
        }
    }
    public init() {
        let N = Textures.cote, K = N * N
        nonisolated(unsafe) let c = UnsafeMutablePointer<UInt8>.allocate(capacity: K * 4 * NB), r = UnsafeMutablePointer<UInt8>.allocate(capacity: K * 4 * NB)
        c.initialize(repeating: 0, count: K * 4 * NB); r.initialize(repeating: 0, count: K * 4 * NB)
        DispatchQueue.concurrentPerform(iterations: NB) { m in
            if m == 0 { return }
            var h = [Double](repeating: 0, count: K), b = h; let base = MATIERES[m].couleur
            let R = Double((base >> 16) & 255), G = Double((base >> 8) & 255), Bl = Double(base & 255)
            for j in 0..<N { for i in 0..<N {
                let (l, e, br) = Textures.motif(m, (Double(i) + 0.5) / Double(N), (Double(j) + 0.5) / Double(N)), o = (m * K + j * N + i) * 4
                h[j * N + i] = l; b[j * N + i] = br
                // Les clairs tirent vers le chaud, les sombres vers le froid.
                let k = max(0.08, 1 + l * 1.1)
                c[o] = UInt8(min(255, max(0, R * k * (1 + l * 0.1)))); c[o + 1] = UInt8(min(255, G * k)); c[o + 2] = UInt8(min(255, max(0, Bl * k * (1 - l * 0.16)))); c[o + 3] = UInt8(min(1, e) * 255)
            } }
            for j in 0..<N { for i in 0..<N {
                func a(_ x: Int, _ y: Int) -> Double { h[((y + N) % N) * N + (x + N) % N] }
                let o = (m * K + j * N + i) * 4, dx = (a(i + 1, j) - a(i - 1, j)) * 2.2, dy = (a(i, j + 1) - a(i, j - 1)) * 2.2
                r[o] = UInt8(min(255, max(0, 128 - dx * 127))); r[o + 1] = UInt8(min(255, max(0, 128 - dy * 127))); r[o + 2] = UInt8(min(255, max(0, 200 + a(i, j) * 200))); r[o + 3] = UInt8(b[j * N + i] * 255)
            } }
        }
        couleur = Array(UnsafeBufferPointer(start: c, count: K * 4 * NB)); relief = Array(UnsafeBufferPointer(start: r, count: K * 4 * NB))
        c.deallocate(); r.deallocate()
    }
}
