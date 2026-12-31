import Foundation

public typealias V3 = SIMD3<Double>
public typealias F3 = SIMD3<Float>
@inline(__always) func pscal(_ a: V3, _ b: V3) -> Double { (a * b).sum() }
@inline(__always) func norme(_ a: V3) -> Double { pscal(a, a).squareRoot() }
func unite(_ a: V3) -> V3 { let l = norme(a); return l > 0 ? a / l : a }
func angle(_ a: Double) -> Double { atan2(sin(a), cos(a)) }
func alea() -> Double { Double.random(in: 0..<1) }

/// Matrice 4 × 4 rangée par colonnes, avec la même disposition mémoire que `float4x4` dans Metal.
public struct M4: Sendable {
    public var a, b, c, d: SIMD4<Float>
    public init(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ c: SIMD4<Float>, _ d: SIMD4<Float>) { self.a = a; self.b = b; self.c = c; self.d = d }
    public static let un = M4([1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1])
    public static func * (l: M4, r: SIMD4<Float>) -> SIMD4<Float> { l.a * r.x + l.b * r.y + l.c * r.z + l.d * r.w }
    public static func * (l: M4, r: M4) -> M4 { M4(l * r.a, l * r.b, l * r.c, l * r.d) }
    public static func t(_ x: Double, _ y: Double, _ z: Double) -> M4 { M4([1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [Float(x), Float(y), Float(z), 1]) }
    public static func e(_ x: Double, _ y: Double, _ z: Double) -> M4 { M4([Float(x), 0, 0, 0], [0, Float(y), 0, 0], [0, 0, Float(z), 0], [0, 0, 0, 1]) }
    public static func rx(_ a: Double) -> M4 { let c = Float(cos(a)), s = Float(sin(a)); return M4([1, 0, 0, 0], [0, c, s, 0], [0, -s, c, 0], [0, 0, 0, 1]) }
    public static func ry(_ a: Double) -> M4 { let c = Float(cos(a)), s = Float(sin(a)); return M4([c, 0, -s, 0], [0, 1, 0, 0], [s, 0, c, 0], [0, 0, 0, 1]) }
    public static func rz(_ a: Double) -> M4 { let c = Float(cos(a)), s = Float(sin(a)); return M4([c, s, 0, 0], [-s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]) }
    /// Inverse d'une rotation suivie d'une translation.
    public var inverseRigide: M4 {
        let r = M4([a.x, b.x, c.x, 0], [a.y, b.y, c.y, 0], [a.z, b.z, c.z, 0], [0, 0, 0, 1]), t = r * SIMD4(d.x, d.y, d.z, 0)
        return M4(r.a, r.b, r.c, [-t.x, -t.y, -t.z, 1])
    }
    /// Perspective main droite, profondeur de 0 à 1.
    public static func perspective(_ fovY: Float, _ aspect: Float, _ n: Float, _ f: Float) -> M4 {
        let y = 1 / tan(fovY / 2), k = f / (n - f)
        return M4([y / aspect, 0, 0, 0], [0, y, 0, 0], [0, 0, k, -1], [0, 0, k * n, 0])
    }
    public static func ortho(_ r: Float, _ n: Float, _ f: Float) -> M4 { M4([1 / r, 0, 0, 0], [0, 1 / r, 0, 0], [0, 0, 1 / (n - f), 0], [0, 0, n / (n - f), 1]) }
}
public func rvb(_ h: UInt32) -> F3 { // sRVB vers linéaire
    func l(_ v: UInt32) -> Float { let c = Float(v & 255) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return F3(l(h >> 16), l(h >> 8), l(h))
}

/// Forme simple dessinée en série : les créatures, les objets et les tirs en sont composés.
public enum Forme: Int, CaseIterable, Sendable { case boule, cone, cylindre, tore, cloche, plume, octa, aile }
public struct Piece: Sendable {
    public var m: M4
    /// Couleur linéaire et force d'émission.
    public var couleur: SIMD4<Float>
    /// Opacité, puis lumière reçue du ciel, puis deux paramètres d'animation (battement et phase des ailes).
    public var extra: SIMD4<Float>
    public init(m: M4, couleur: SIMD4<Float>, extra: SIMD4<Float>) { self.m = m; self.couleur = couleur; self.extra = extra }
}
/// Pièces d'une image, rangées par forme.
public struct Pieces: Sendable {
    public var par: [[Piece]] = Array(repeating: [], count: Forme.allCases.count)
    public var ciel: Float = 1
    public mutating func met(_ f: Forme, _ m: M4, _ c: UInt32, _ e: Float = 0, a: Float = 1, p: Float = 0, q: Float = 0) {
        let k = rvb(c); par[f.rawValue].append(Piece(m: m, couleur: SIMD4(k.x, k.y, k.z, e), extra: [a, ciel, p, q]))
    }
}
