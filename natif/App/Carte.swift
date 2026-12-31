import Coeur
import CoreGraphics
import SwiftUI

/// Mini-carte : le relief et les paysages vus du ciel, un point par mètre, le nord en haut.
enum Carte {
    static let cote = 144
    static func dessine(_ g: Generateur, _ cx: Int, _ cz: Int) -> CGImage? {
        let n = cote, m = n + 1, x0 = cx - n / 2, z0 = cz - n / 2
        var h = [Int](repeating: 0, count: m * m)
        for j in 0..<m { for i in 0..<m { h[j * m + i] = g.haut(x0 + i - 1, z0 + j - 1) } }
        var px = [UInt8](repeating: 255, count: n * n * 4)
        for j in 0..<n { for i in 0..<n {
            let a = h[(j + 1) * m + i + 1]; var c: SIMD3<Double>
            if a < MER { let d = min(1, Double(MER - a) / 9); c = [0.34 - d * 0.18, 0.6 - d * 0.25, 0.7 - d * 0.2] } else {
                switch g.biome(x0 + i, z0 + j, a) {
                case 1: c = [0.3, 0.44, 0.26]
                case 2: c = [0.6, 0.47, 0.6]
                case 3: c = [0.84, 0.73, 0.55]
                case 4: c = a > 77 ? [0.9, 0.93, 0.95] : [0.56, 0.55, 0.52]
                default: c = [0.5, 0.6, 0.34]
                }
                if a <= MER + 1 { c = [0.86, 0.79, 0.62] }
                // Ombrage du relief, éclairé du nord-ouest, et courbes de niveau tous les huit mètres.
                let pente = Double(a - h[j * m + i]), courbe = a % 8 == 0 && h[(j + 1) * m + i] != a ? 0.88 : 1
                c *= (1 + max(-0.32, min(0.3, pente * 0.11)) + Double(a - MER) * 0.003) * courbe
            }
            let o = (j * n + i) * 4; for k in 0..<3 { px[o + k] = UInt8(max(0, min(255, c[k] * 255))) }
        } }
        return CGDataProvider(data: Data(px) as CFData).flatMap { CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
    }
}
