import Foundation

/// Bruits déterministes, identiques à ceux de la version web : une même graine donne le même pays.
@inline(__always) public func hash(_ seed: Int, _ x: Int, _ y: Int, _ z: Int = 0) -> Double {
    var h = (UInt32(truncatingIfNeeded: seed) ^ 0x9e37_79b9) &* 0x85eb_ca6b ^ UInt32(truncatingIfNeeded: x) &* 0x27d4_eb2f
    h = (h ^ (h >> 15)) &* 0x2c1b_3c6d ^ UInt32(truncatingIfNeeded: y) &* 0x1656_67b1
    h = (h ^ (h >> 13)) &* 0x297a_2d39 ^ UInt32(truncatingIfNeeded: z) &* 0x1b87_3593
    h = (h ^ (h >> 16)) &* 0x7feb_352d
    return Double(h ^ (h >> 14)) / 4294967296
}
@inline(__always) func lisse(_ t: Double) -> Double { t * t * t * (t * (t * 6 - 15) + 10) }
@inline(__always) func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

/// Bruit de valeur 2D dans [-1, 1].
public func bruit2(_ s: Int, _ x: Double, _ y: Double) -> Double {
    let fx = x.rounded(.down), fy = y.rounded(.down), xi = Int(fx), yi = Int(fy), u = lisse(x - fx), v = lisse(y - fy)
    return mix(mix(hash(s, xi, yi), hash(s, xi + 1, yi), u), mix(hash(s, xi, yi + 1), hash(s, xi + 1, yi + 1), u), v) * 2 - 1
}
/// Bruit de valeur 3D dans [-1, 1].
public func bruit3(_ s: Int, _ x: Double, _ y: Double, _ z: Double) -> Double {
    let fx = x.rounded(.down), fy = y.rounded(.down), fz = z.rounded(.down), xi = Int(fx), yi = Int(fy), zi = Int(fz)
    let u = lisse(x - fx), v = lisse(y - fy), w = lisse(z - fz)
    @inline(__always) func f(_ k: Int) -> Double {
        mix(mix(hash(s, xi, yi, k), hash(s, xi + 1, yi, k), u), mix(hash(s, xi, yi + 1, k), hash(s, xi + 1, yi + 1, k), u), v)
    }
    return mix(f(zi), f(zi + 1), w) * 2 - 1
}
public func fbm2(_ seed: Int, _ x0: Double, _ y0: Double, _ n: Int) -> Double {
    var s = 0.0, a = 1.0, t = 0.0, x = x0, y = y0
    for i in 0..<n { s += a * bruit2(seed + i * 131, x, y); t += a; a *= 0.5; x *= 2.03; y *= 2.03 }
    return s / t
}
/// Transforme un texte de graine en entier.
public func graine(_ s: String) -> Int {
    var h: UInt32 = 2166136261
    for c in s.unicodeScalars { h = (h ^ c.value) &* 16777619 }
    return Int(h)
}
/// Arrondi au plus proche, demi vers le haut.
@inline(__always) func arrondi(_ v: Double) -> Int { Int((v + 0.5).rounded(.down)) }
@inline(__always) func bas(_ v: Double) -> Int { Int(v.rounded(.down)) }
@inline(__always) func pente(_ a: Double, _ b: Double, _ v: Double) -> Double { let t = min(1, max(0, (v - a) / (b - a))); return t * t * (3 - 2 * t) }
