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
        #if os(macOS)
        if let i = a.firstIndex(of: "--essai-maj"), i + 2 < a.count { // contrôle automatique du remplacement sur place
            do { try MiseAJour.remplace(zip: URL(fileURLWithPath: a[i + 1]), empreinte: a[i + 2], app: Bundle.main.bundleURL); print("ok     remplacement sur place"); exit(0) } catch { print("refus :", error.localizedDescription); exit(3) }
        }
        let systeme = ProcessInfo.processInfo.operatingSystemVersionString
        Journal.note("Voilebrume \(MiseAJour.version) démarre sur macOS \(systeme), \(ProcessInfo.processInfo.activeProcessorCount) cœurs, \(ProcessInfo.processInfo.physicalMemory / 1_073_741_824) Go")
        #else
        Journal.note("Voilebrume démarre sur \(ProcessInfo.processInfo.operatingSystemVersionString)")
        #endif
        if let i = a.firstIndex(of: "--captures"), i + 1 < a.count { MainActor.assumeIsolated { Controle.lance(URL(fileURLWithPath: a[i + 1])) } }
        var m: Moteur?, e = ""
        do { m = try Moteur(format: .bgra8Unorm_srgb); Journal.note("Moteur graphique prêt : \(m?.device.name ?? "?")") } catch { e = error.localizedDescription; Journal.note("ERREUR moteur graphique : \(e)") }
        moteur = m; panne = e
        _session = StateObject(wrappedValue: { let s = Session(); if let m { s.branche(m) }; return s }())
    }
    var body: some Scene {
        WindowGroup {
            if let moteur { Racine(s: session, moteur: moteur)
                #if os(macOS)
                .frame(minWidth: 900, minHeight: 560).task { await Parcours.lance(session) }.onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in session.sauve() }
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
            j.ferme(); try vue(m, j, dossier, "animaux", 0.12, j.oeil, tangage: -0.14)
            j.exposeAteliers(); for _ in 0..<300 { j.monde.actualise(j.joueur.x, j.joueur.z); usleep(5000) }; try vue(m, j, dossier, "ateliers", 0.12, j.oeil, tangage: -0.32)
            // Les armes : le présentoir, puis trois gestes pris sur le vif.
            j.exposeArmes(); try vue(m, j, dossier, "armes", 0.3, j.oeil, tangage: 0.03); j.etal = nil
            func joue(_ n: Int, _ e: Entrees) { for _ in 0..<n { j.avance(1 / 60, e) } }
            var e = Entrees(); e.creuse = true
            j.galerie(); j.partie.ajoute(O.maillet2); j.partie.equipe(O.maillet2); joue(35, e); try vue(m, j, dossier, "arme-maillet", 0.3, j.oeil, tangage: -0.22)
            j.galerie(); j.partie.ajoute(O.harpe2); j.partie.equipe(O.harpe2); joue(50, e); try vue(m, j, dossier, "arme-harpe", 0.3, j.oeil, tangage: -0.05); joue(2, Entrees())
            j.galerie(); j.partie.ajoute(O.ecu); j.partie.ajoute(O.lame3); j.partie.equipe(O.lame3); e = Entrees(); e.pose = true; joue(20, e); try vue(m, j, dossier, "arme-pavois", 0.3, j.oeil, tangage: -0.08); joue(2, Entrees())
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
        for _ in 0..<2 { m.dessine(j, Vue(oeil: j.oeil, lacet: 0, tangage: tangage, roulis: 0, champ: 72, main: !["armes", "animaux", "ateliers"].contains(nom)), sortie: t, attends: true) }
        let tampon = m.device.makeBuffer(length: w * h * 4, options: .storageModeShared)!, q = m.device.makeCommandQueue()!, cb = q.makeCommandBuffer()!, bl = cb.makeBlitCommandEncoder()!
        bl.copy(from: t, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: w, height: h, depth: 1), to: tampon, destinationOffset: 0, destinationBytesPerRow: w * 4, destinationBytesPerImage: w * h * 4); bl.endEncoding(); cb.commit(); cb.waitUntilCompleted()
        let i = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: CGDataProvider(data: Data(bytes: tampon.contents(), count: w * h * 4) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let o = CGImageDestinationCreateWithURL(dossier.appendingPathComponent(nom + ".jpg") as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(o, i, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(o) else { throw CocoaError(.fileWriteUnknown) }; print("vue", nom, m.triangles, "triangles")
    }
}

#if os(macOS)
/// Parcours automatique dans la vraie fenêtre (`--parcours dossier`) : écrans, clavier et souris, avec une image de chaque étape.
@MainActor enum Parcours {
    static func lance(_ s: Session) async {
        let a = CommandLine.arguments; guard let i = a.firstIndex(of: "--parcours"), i + 1 < a.count else { return }
        let d = URL(fileURLWithPath: a[i + 1]); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        var fautes = 0; func verifie(_ ok: Bool, _ t: String) { print(ok ? "ok    " : "ÉCHEC ", t); if !ok { fautes += 1 } }
        func attends(_ t: Double) async { try? await Task.sleep(for: .seconds(t)) }
        await attends(4); guard let w = NSApp.windows.first(where: { $0.isVisible }) else { print("ÉCHEC  aucune fenêtre"); exit(1) }
        NSApp.activate(ignoringOtherApps: true); w.makeKeyAndOrderFront(nil)
        func image(_ n: String) async { let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", "-o", "-t", "jpg", "-l", "\(w.windowNumber)", d.appendingPathComponent(n + ".jpg").path]; try? p.run(); await attends(1.5) }
        func touche(_ c: UInt16, _ bas: Bool) { if let e = NSEvent.keyEvent(with: bas ? .keyDown : .keyUp, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: c) { w.sendEvent(e) } }
        func souris(_ t: NSEvent.EventType) { let c = CGPoint(x: w.frame.width / 2, y: w.frame.height / 2); if let e = NSEvent.mouseEvent(with: t, location: c, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) { w.sendEvent(e) } }
        await image("ecran-1-titre"); s.ecran = .creation; await attends(0.5); await image("ecran-2-creation")
        s.reglages.mesures = true; s.lance(Partie(nom: "Parcours", graine: graine("brise"), mode: .voyage, hostile: false))
        for _ in 0..<60 where s.ecran != .jeu { await attends(0.5) }
        verifie(s.ecran == .jeu, "le monde se charge"); await attends(3); await image("ecran-3-jeu")
        let x = s.jeu.joueur.x, z = s.jeu.joueur.z; touche(13, true); await attends(1.5); touche(13, false); verifie(hypot(s.jeu.joueur.x - x, s.jeu.joueur.z - z) > 1, "le clavier fait avancer")
        // Un sol naturel, à l'air libre, loin du phare.
        let m = s.jeu.monde, f = s.jeu.phares[0]
        sol: for d in 12..<40 { let px = f.x + d, pz = f.z + 3, h = m.gen.haut(px, pz); if h > MER + 1, m.bloc(px, h, pz) == B.mousse, (1...4).allSatisfy({ m.bloc(px, h + $0, pz) == 0 }) { s.jeu.joueur.x = Double(px) + 0.5; s.jeu.joueur.y = Double(h) + 1; s.jeu.joueur.z = Double(pz) + 0.5; break sol } }
        await attends(0.6); s.jeu.tangage = 0; s.jeu.tourne(0, 1.1); await attends(0.3); let c = s.jeu.cible; souris(.leftMouseDown); verifie(s.entrees.creuse, "le clic atteint la scène"); await attends(3); souris(.leftMouseUp)
        print("visé :", c.map { nomDe($0.b) } ?? "rien"); verifie(c.map { s.jeu.monde.bloc($0.x, $0.y, $0.z) == 0 } ?? false, "le clic maintenu creuse"); verifie(!s.jeu.partie.contenu.isEmpty, "la récolte arrive dans la besace")
        touche(18, true); s.jeu.partie.choix = 0; let n = s.jeu.partie.nb(s.jeu.partie.actif); s.jeu.tourne(0, -0.5); await attends(0.3); souris(.rightMouseDown); await attends(0.4); souris(.rightMouseUp); verifie(s.jeu.partie.nb(s.jeu.partie.actif) < n, "le clic droit pose")
        touche(14, true); touche(14, false); await attends(0.5); verifie(s.ecran == .sac, "E ouvre la besace"); await image("ecran-4-besace"); touche(53, true); touche(53, false); verifie(s.ecran == .jeu, "Échap referme la besace")
        // Une besace garnie, puis l'établi et la malle, pour juger les écrans.
        for (b, n) in [(B.tresse, 30), (B.ruban, 12), (B.cuivre, 6), (B.feuilletee, 20), (B.voile, 9), (B.ambre, 3), (O.fruit, 3), (O.dia1, 1), (O.lame1, 1), (O.mante1, 1), (O.capuchon, 1), (B.gradinRoche, 4), (B.fruitier, 2)] { s.jeu.partie.ajoute(b, n) }
        s.jeu.atelierOuvert = B.etabli; s.ecran = .sac; await attends(0.6); await image("ecran-4b-etabli"); s.joue()
        s.jeu.malleOuverte = "0,0,0"; s.jeu.range(B.feuilletee); s.jeu.range(B.ambre); s.ecran = .sac; await attends(0.6); await image("ecran-4c-malle"); s.jeu.reprend(B.feuilletee); s.jeu.reprend(B.ambre); s.joue()
        await attends(0.2); touche(53, true); touche(53, false); await attends(0.5); verifie(s.ecran == .pause, "Échap met en pause"); await image("ecran-5-pause"); s.ecran = .reglages(true); await attends(0.4); await image("ecran-6-reglages")
        print("mesures :", s.tableau.mesures.replacingOccurrences(of: "\n", with: ", ")); s.quitte(); verifie(s.parties.contains { $0.nom == "Parcours" }, "la partie est sauvegardée"); await attends(1); await image("ecran-7-titre-avec-partie")
        for p in s.parties where p.nom == "Parcours" { s.efface(p) }; exit(fautes == 0 ? 0 : 1)
    }
}
#endif
