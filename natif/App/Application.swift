import Coeur
import CoreText
import ImageIO
import MetalKit
import SwiftUI
import UniformTypeIdentifiers

@main struct Application: App {
    @StateObject private var session: Session; private let moteur: Moteur?, panne: String
    init() {
        for f in ["Bellota-Bold", "BellotaText-Regular", "BellotaText-Bold"] { if let u = Bundle.main.url(forResource: f, withExtension: "ttf") { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) } }
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--captures"), i + 1 < a.count { MainActor.assumeIsolated { Controle.lance(URL(fileURLWithPath: a[i + 1])) } }
        var m: Moteur?, e = ""
        do { m = try Moteur(format: .bgra8Unorm_srgb) } catch { e = error.localizedDescription }
        moteur = m; panne = e
        _session = StateObject(wrappedValue: { let s = Session(); if let m { s.branche(m) }; return s }())
    }
    var body: some Scene {
        WindowGroup {
            if let moteur { Racine(s: session, moteur: moteur)
                #if os(macOS)
                .frame(minWidth: 900, minHeight: 560).onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in session.sauve() }
                #else
                .statusBarHidden().persistentSystemOverlays(.hidden)
                #endif
            } else { Text(panne).padding(40) }
        }
        #if os(macOS)
        .defaultSize(width: 1280, height: 800).windowStyle(.hiddenTitleBar)
        #endif
    }
}

/// Contrôle automatique : dessine des vues hors écran, mesure la cadence, puis quitte. Sert à la vérification sur GitHub.
@MainActor enum Controle {
    static func lance(_ dossier: URL) -> Never {
        do {
            try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
            let m = try Moteur(format: .bgra8Unorm_srgb); print("Carte graphique :", m.device.name)
            let j = Jeu(Partie(nom: "Contrôle", graine: graine("brise"), mode: .voyage, hostile: false)); j.monde.regle(7); m.portee = 7
            try vue(m, j, dossier, "01-depart", 0.1, nil, tangage: 0.06)
            for (b, nom, h) in [(0, "bocage", 0.1), (1, "foret", 0.16), (2, "lande", 0.44), (3, "dunes", 0.3), (4, "cretes", 0.12), (9, "rive", 0.05)] { if let p = cherche(j, b) { try vue(m, j, dossier, "paysage-" + nom, h, p, tangage: -0.1) } else { print("paysage absent :", nom) } }
            j.partie.phares = [0, 1, 2, 3, 4]; let p = j.phares[0]
            try vue(m, j, dossier, "nuit", 0.72, V3(Double(p.x) + 0.5, Double(p.y) - 1.4, Double(p.z) + 22), tangage: 0.18)
            j.partie.ajoute(O.lame2); j.partie.equipe(O.lame2); j.galerie(); try vue(m, j, dossier, "creatures", 0.12, j.oeil, tangage: -0.12)
            j.partie.ajoute(O.dia2); j.partie.equipe(O.dia2); var y = 4; while !(j.monde.solide(p.x, y - 1, p.z) && !j.monde.solide(p.x, y, p.z) && !j.monde.solide(p.x, y + 1, p.z)) { y += 1 }
            try vue(m, j, dossier, "grotte", 0.12, V3(Double(p.x) + 0.5, Double(y) + 1.55, Double(p.z) + 0.5), tangage: 0)
            // Cadence : une minute de jeu simulée au plus vite, à la taille d'un MacBook.
            let t = cible(m, 1728, 1080), d = CACurrentMediaTime(); for _ in 0..<120 { j.avance(1 / 60, Entrees()); m.dessine(j, Vue(oeil: j.oeil, lacet: j.lacet, tangage: 0, roulis: 0, champ: 72, main: true), sortie: t, attends: true) }
            print(String(format: "Cadence : %.1f ms par image, %d triangles", (CACurrentMediaTime() - d) / 120 * 1000, m.triangles)); exit(0)
        } catch { print("Échec :", error); exit(1) }
    }
    private static func cible(_ m: Moteur, _ w: Int, _ h: Int) -> MTLTexture { let o = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm_srgb, width: w, height: h, mipmapped: false); o.usage = [.renderTarget, .shaderRead]; return m.device.makeTexture(descriptor: o)! }
    private static func cherche(_ j: Jeu, _ b: Int) -> V3? {
        let g = j.monde.gen; var best: V3?, bs = 0
        for n in 0..<2500 {
            let a = Double(n) * 2.4, d = 20 + Double(n) * 0.35, x = Int(cos(a) * d), z = Int(sin(a) * d), h = g.haut(x, z); guard b == 9 ? h == MER + 1 : g.biome(x, z, h) == b else { continue }
            var s = 0; for i in stride(from: 6, to: 46, by: 8) { let k = g.haut(x, z - i); if b == 9 ? k < MER : g.biome(x, z - i, k) == b { s += 1 }; if k > h + 4 { s -= 1 } }
            if s > bs { bs = s; best = V3(Double(x) + 0.5, Double(h) + (b == 9 ? 3 : 5.5), Double(z) + 0.5) }; if bs >= 5 { break }
        }
        return best
    }
    private static func vue(_ m: Moteur, _ j: Jeu, _ dossier: URL, _ nom: String, _ heure: Double, _ oeil: V3?, tangage: Double) throws {
        j.partie.heure = heure; if let o = oeil { j.joueur.x = o.x; j.joueur.y = o.y - OEIL; j.joueur.z = o.z }
        let fin = Date() + 60; while j.monde.avancement(j.joueur.x, j.joueur.z, 5) < 1 && Date() < fin { j.monde.actualise(j.joueur.x, j.joueur.z); usleep(2000) }
        j.monde.actualise(j.joueur.x, j.joueur.z); if oeil == nil { _ = j.prepare() }
        // Se dégage des feuillages.
        if nom.hasPrefix("paysage") { var n = 0; while n < 14 && (0...8).contains(where: { k in (-1...1).contains { j.monde.bloc(Int((j.joueur.x + Double($0)).rounded(.down)), Int((j.oeil.y).rounded(.down)), Int((j.joueur.z - Double(k)).rounded(.down))) != 0 } }) { j.joueur.y += 1; n += 1 } }
        j.lacet = 0; let w = 1440, h = 900, t = cible(m, w, h)
        for _ in 0..<2 { m.dessine(j, Vue(oeil: j.oeil, lacet: 0, tangage: tangage, roulis: 0, champ: 72, main: true), sortie: t, attends: true) }
        let tampon = m.device.makeBuffer(length: w * h * 4, options: .storageModeShared)!, q = m.device.makeCommandQueue()!, cb = q.makeCommandBuffer()!, bl = cb.makeBlitCommandEncoder()!
        bl.copy(from: t, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: w, height: h, depth: 1), to: tampon, destinationOffset: 0, destinationBytesPerRow: w * 4, destinationBytesPerImage: w * h * 4); bl.endEncoding(); cb.commit(); cb.waitUntilCompleted()
        let i = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: CGDataProvider(data: Data(bytes: tampon.contents(), count: w * h * 4) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let o = CGImageDestinationCreateWithURL(dossier.appendingPathComponent(nom + ".jpg") as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(o, i, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(o) else { throw CocoaError(.fileWriteUnknown) }; print("vue", nom, m.triangles, "triangles")
    }
}
