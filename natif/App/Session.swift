import Coeur
import GameController
import CoreHaptics
import SwiftUI

struct Reglages: Codable, Equatable { var portee = 10, volume = 0.8, musique = 0.6, sensibilite = 1.0, carte = true, touches = true, halo = true, ombres = true, nettete = 1.0, mesures = false }

/// État de l'application : relie le jeu, le rendu, le son et l'interface.
@MainActor final class Session: ObservableObject {
    enum Ecran: Equatable { case titre, creation, chargement(Double), jeu, sac, pause, reglages(Bool), panne(String) }
    struct Annonce: Equatable { let id = UUID(), titre: String, detail: String }
    /// Copie légère de ce que l'interface affiche, rafraîchie quinze fois par seconde.
    struct Tableau: Equatable { var rang = 0; var flamme = 100, eclats = 0, objectif = "", invite = "", progres = 0.0, ceinture = [Int](), nombres = [Int](), choix = 0, libre = false, reperes = [String](), sousEau = false, mesures = "", px = 0.0, pz = 0.0, lacet = 0.0, lieu = "", actif = "" }

    @Published var ecran = Ecran.titre { didSet { if ecran != oldValue { entrees = Entrees(); touches.removeAll(); capture?(ecran == .jeu) } } }
    @Published var carte: CGImage?; private(set) var carteCentre = (x: 0, z: 0); private var carteEnCours = false, carteFaite = (x: 1e9, z: 1e9)
    @Published var tableau = Tableau(); @Published var annonce: Annonce?; @Published var parties: [Partie] = []; @Published var reperes: [Jeu.Repere] = []
    @Published var reglages = Reglages() { didSet { applique(); if let d = try? JSONEncoder().encode(reglages) { UserDefaults.standard.set(d, forKey: "reglages") } } }
    private(set) var jeu: Jeu!, moteur: Moteur?
    #if os(macOS)
    let maj = MiseAJour()
    #endif
    private var debutCharge = 0.0, ipsMin = 999.0, ipsSomme = 0.0, ipsN = 0, dernierBilan = 0.0
    let son = HautParleur(); private let coffre = try? Coffre()
    /// Commandes venues du clavier ou de l'écran ; la manette s'y ajoute à chaque image.
    var entrees = Entrees(), touches = Set<UInt16>(), stick = CGSize.zero, capture: ((Bool) -> Void)?
    private var precedent = 0.0, dernierTableau = 0.0, blessure = 0.0, voile = 0.0, secousse = 0.0, champ = 72.0, ips = 60.0, hautTitre = 90.0, boutons = Set<String>()
    private var icones: [Int: CGImage] = [:]

    init() {
        if let d = UserDefaults.standard.data(forKey: "reglages"), let r = try? JSONDecoder().decode(Reglages.self, from: d) { reglages = r }
        parties = coffre?.liste() ?? []; decor()
    }
    func branche(_ m: Moteur) { moteur = m; applique() }
    private func applique() { moteur?.halo = reglages.halo; moteur?.ombresActives = reglages.ombres; moteur?.portee = reglages.portee; if jeu != nil, jeu.monde.rayon != reglages.portee { jeu.monde.regle(reglages.portee) } }
    private func decor() { var p = Partie(nom: "", graine: 20260, mode: .voyage, hostile: false); p.heure = 0.1; jeu = Jeu(p, demo: true); applique() }

    // MARK: écrans
    func lance(_ p: Partie) { debutCharge = CACurrentMediaTime(); Journal.note("Monde ouvert : mode \(p.mode.rawValue), menaces \(p.hostile ? "oui" : "non"), graine \(p.graine), \(p.phares.count) phare(s), \(Int(p.temps / 60)) min de jeu"); carte = nil; carteFaite = (1e9, 1e9); son.reveille(); son.un(.ui); jeu = Jeu(p); applique(); ecran = .chargement(0) }
    func joue() { son.un(.ui); jeu.malleOuverte = nil; jeu.atelierOuvert = nil; ecran = .jeu }
    /// Choisit une perle de la ceinture depuis la besace.
    func perle(_ i: Int) { jeu.partie.choix = i; son.un(.ui); rafraichit(); objectWillChange.send() }
    func liberePerle() { jeu.partie.ceinture[jeu.partie.choix] = 0; son.un(.ui); rafraichit(); objectWillChange.send() }
    func pause() { if ecran == .jeu || ecran == .sac { sauve(); ecran = .pause } }
    func quitte() { sauve(); Journal.note("Retour au titre"); parties = coffre?.liste() ?? []; decor(); annonce = nil; ecran = .titre }
    func efface(_ p: Partie) { try? coffre?.efface(p.id); parties.removeAll { $0.id == p.id } }
    func sauve() {
        guard !jeu.demo, jeu.partie.temps > 0 else { return }
        do { guard let coffre else { throw CocoaError(.fileNoSuchFile) }; try coffre.garde(jeu.instantane()) } catch {
            Journal.note("ERREUR sauvegarde : \(error.localizedDescription)"); annonce = Annonce(titre: "Sauvegarde impossible", detail: error.localizedDescription) }
    }
    func choisis(_ i: Int) { guard ecran == .jeu else { return }; jeu.partie.choix = ((i % 7) + 7) % 7; son.un(.ui); let b = jeu.partie.actif; if b > 0 { dit(nomDe(b), OBJETS[b]?.aide ?? "") }; rafraichit() }
    func equipe(_ b: Int) { jeu.partie.equipe(b); son.un(.ui); rafraichit(); objectWillChange.send() }
    func range(_ b: Int) { jeu.range(b); son.un(.ui); rafraichit(); objectWillChange.send() }
    func reprend(_ b: Int) { jeu.reprend(b); son.un(.ui); rafraichit(); objectWillChange.send() }
    func faconne(_ r: Recette) { if jeu.faconne(r) { son.un(.facon); rafraichit(); objectWillChange.send() } }
    func interagit() { if ecran == .jeu { jeu.interagit() } }
    func sac() { if ecran == .jeu { son.un(.ui); ecran = .sac } else if ecran == .sac { joue() } }
    func dit(_ t: String, _ d: String) {
        let a = Annonce(titre: t, detail: d); withAnimation(.easeOut(duration: 0.25)) { annonce = a }
        Task { try? await Task.sleep(for: .seconds(d.isEmpty ? 2.2 : 4.5)); if annonce == a { withAnimation(.easeIn(duration: 0.5)) { annonce = nil } } }
    }

    // MARK: une image
    func image(_ maintenant: Double) -> Vue {
        let reel = max(0.0005, maintenant - precedent), dt = min(0.05, reel); precedent = maintenant; ips += (1 / reel - ips) * 0.05
        manette(dt)
        // Bilan de fluidité toutes les trente secondes de jeu.
        if ecran == .jeu { ipsMin = min(ipsMin, 1 / reel); ipsSomme += 1 / reel; ipsN += 1
            if maintenant - dernierBilan > 30 { if ipsN > 60 { Journal.note(String(format: "Fluidité : %.0f images/s en moyenne, %.0f au plus bas, %d triangles", ipsSomme / Double(ipsN), ipsMin, moteur?.triangles ?? 0)) }; dernierBilan = maintenant; ipsMin = 999; ipsSomme = 0; ipsN = 0 } }
        switch ecran {
        case .chargement:
            let a = jeu.monde.avancement(jeu.joueur.x, jeu.joueur.z, 2); if jeu.prepare() { ecran = .jeu; rafraichit(); Journal.note(String(format: "Monde prêt en %.1f s, distance de vue %d", CACurrentMediaTime() - debutCharge, reglages.portee)) } else if ecran != .chargement(a) { ecran = .chargement(a) }
        case .jeu:
            var e = entrees
            let k = { (a: UInt16, b: UInt16) in (self.touches.contains(a) || self.touches.contains(b)) ? 1.0 : 0 }
            e.marche.avant += k(13, 126) - k(1, 125) - stick.height; e.marche.cote += k(2, 124) - k(0, 123) + stick.width
            e.marche.saut = e.marche.saut || touches.contains(49); e.marche.course = e.marche.course || touches.contains(56) || hypot(stick.width, stick.height) > 0.95; e.pose = e.pose || touches.contains(15)
            e = plusManette(e); jeu.avance(dt, e)
        default: if jeu.demo { jeu.avanceDecor(dt) }
        }
        for s in jeu.videSignaux() {
            switch s {
            case let .son(q, f): son.un(q, f)
            case let .matiere(m, q): son.matiere(m, q)
            case let .annonce(a, b): dit(a, b); Journal.note("Annonce : \(a)")
            case .blessure: blessure = 1; vibre(1)
            case .voileBlanc: voile = 1
            case let .secousse(f): secousse = min(1, secousse + f); if f >= 0.25 { vibre(f) }
            case .sauve: sauve()
            case .malle: ecran = .sac
            }
        }
        blessure = max(0, blessure - dt * 1.8); voile = max(0, voile - dt * 0.9); secousse = max(0, secousse - dt * 4)
        son.regle(jeu, volume: reglages.volume, musique: reglages.musique, actif: ecran == .jeu)
        if maintenant - dernierTableau > 1 / 15 { dernierTableau = maintenant; rafraichit() }
        if jeu.demo { return vueTitre(dt) }
        let q = jeu.joueur; champ += ((q.plane ? 81 : hypot(q.vx, q.vz) > 6.2 ? 76 : 72) - champ) * min(1, dt * 4)
        return Vue(oeil: jeu.oeil, lacet: jeu.lacet, tangage: jeu.tangage, roulis: jeu.roulis, champ: champ, main: true, blessure: blessure, voile: voile, secousse: secousse)
    }
    private func vueTitre(_ dt: Double) -> Vue {
        let p = jeu.phares[0], a = jeu.t * 0.035 + 0.6, px = Double(p.x), pz = Double(p.z), X = px + cos(a) * 46, Z = pz + sin(a) * 46
        let sol = [0, 0.2, 0.4].map { k in Double(jeu.monde.gen.haut(Int(X + (px - X) * k), Int(Z + (pz - Z) * k))) }.max()!
        hautTitre += (min(116, max(Double(p.y) + 14, sol + 12)) - hautTitre) * min(1, dt * 1.5)
        let d = V3(px - X, Double(p.y) - 2 - hautTitre, pz - Z)
        return Vue(oeil: V3(X, hautTitre, Z), lacet: atan2(-d.x, -d.z), tangage: atan2(d.y, hypot(d.x, d.z)), roulis: 0, champ: 66, main: false)
    }
    func rafraichit() {
        let p = jeu.partie; var t = Tableau(); t.rang = p.rang; t.flamme = max(0, Int(p.flamme.rounded(.up))); t.eclats = p.eclats; t.objectif = jeu.objectif; t.invite = jeu.invite; t.progres = jeu.progres
        t.ceinture = p.ceinture; t.nombres = p.ceinture.map { $0 == 0 ? 0 : p.nb($0) }; t.choix = p.choix; t.libre = p.libre
        if reglages.mesures { t.mesures = String(format: "%.0f images/s\n%d triangles\n%.1f  %.1f  %.1f\ngraine %d", ips, moteur?.triangles ?? 0, jeu.joueur.x, jeu.joueur.y, jeu.joueur.z, p.graine) }
        let q = jeu.joueur, g = jeu.monde.gen, gx = Int(q.x.rounded(.down)), gz = Int(q.z.rounded(.down))
        t.px = q.x; t.pz = q.z; t.lacet = jeu.lacet; t.lieu = "\(BIOMES[g.biome(gx, gz, g.haut(gx, gz))]) · altitude \(Int(q.y) - MER)"; t.actif = p.actif == 0 ? "" : nomDe(p.actif)
        if ecran == .jeu, reglages.carte, !carteEnCours, hypot(q.x - carteFaite.x, q.z - carteFaite.z) > 4 { // redessinée hors du fil principal, tous les quatre pas
            carteEnCours = true; carteFaite = (q.x, q.z)
            Task.detached(priority: .utility) { let i = Carte.dessine(g, gx, gz); await MainActor.run { self.carte = i; self.carteCentre = (gx, gz); self.carteEnCours = false } }
        }
        if t != tableau { tableau = t }; if ecran == .jeu { reperes = jeu.boussole }
    }

    // MARK: manette (PlayStation, Xbox, Switch)
    private func manette(_ dt: Double) {
        guard let g = GCController.current?.extendedGamepad else { return }
        func appui(_ n: String, _ b: GCControllerButtonInput?, _ f: () -> Void) { if b?.isPressed == true { if boutons.insert(n).inserted { f() } } else { boutons.remove(n) } }
        appui("menu", g.buttonMenu) { if ecran == .jeu { pause() } else if ecran == .pause { joue() } }
        appui("sac", g.buttonY) { sac() }; appui("agir", g.buttonX) { interagit() }
        appui("g", g.leftShoulder) { choisis(jeu.partie.choix - 1) }; appui("d", g.rightShoulder) { choisis(jeu.partie.choix + 1) }
        if ecran == .jeu { let s = 3.0 * dt * reglages.sensibilite, x = Double(g.rightThumbstick.xAxis.value), y = Double(g.rightThumbstick.yAxis.value); jeu.tourne(x * abs(x) * s, -y * abs(y) * s * 0.75) }
    }
    private func plusManette(_ e0: Entrees) -> Entrees {
        guard let g = GCController.current?.extendedGamepad else { return e0 }; var e = e0
        e.marche.avant += Double(g.leftThumbstick.yAxis.value); e.marche.cote += Double(g.leftThumbstick.xAxis.value); if g.buttonA.isPressed { e.marche.saut = true }; if g.leftThumbstickButton?.isPressed == true || g.buttonB.isPressed { e.marche.course = true }
        if g.rightTrigger.isPressed { e.creuse = true }; if g.leftTrigger.isPressed { e.pose = true }; return e
    }
    /// Retour dans les mains : vibration de la manette, et de l'iPhone lui-même.
    private var haptique: CHHapticEngine?, manetteHaptique: GCController?
    private func vibre(_ f: Double) {
        #if os(iOS)
        if GCController.current == nil { UIImpactFeedbackGenerator(style: f > 0.6 ? .heavy : .light).impactOccurred(); return }
        #endif
        guard let c = GCController.current, let h = c.haptics else { return }
        if manetteHaptique !== c { manetteHaptique = c; haptique = h.createEngine(withLocality: .default) }
        guard let m = haptique, (try? m.start()) != nil else { return }
        let e = CHHapticEvent(eventType: .hapticTransient, parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(min(1, f))), CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4)], relativeTime: 0)
        if let p = try? CHHapticPattern(events: [e], parameters: []) { try? m.makePlayer(with: p).start(atTime: CHHapticTimeImmediate) }
    }

    // MARK: icônes des matières, tirées des mêmes textures que le monde
    func icone(_ m: Int) -> CGImage? {
        if let i = icones[m] { return i }; guard let px = moteur?.icones else { return nil }
        let n = 96, T = Textures.cote, ech = Double(Textures.cote) * 0.234; var o = [UInt8](repeating: 255, count: n * n * 4)
        for y in 0..<n { for x in 0..<n { // petite sphère éclairée du haut
            let u = Double(x) / 95 * 2 - 1, v = Double(y) / 95 * 2 - 1, z = max(0, 1 - u * u - v * v).squareRoot(), l = 0.5 + 0.75 * max(0, -v * 0.6 + z * 0.6 - u * 0.35)
            let s = (Textures.couche(apparence(m), Textures.flanc) * T * T + ((T - 1 - Int((v * (1.35 - 0.35 * z) + 1.4) * ech) % T)) * T + Int((u * (1.35 - 0.35 * z) + 1.4) * ech) % T) * 4, e = Double(px[s + 3]) / 255
            for c in 0..<3 { o[(y * n + x) * 4 + c] = UInt8(min(255, Double(px[s + c]) * (l + e * 0.6) + pow(max(0, -v * 0.5 + z * 0.8 - u * 0.3), 24) * 70)) }
        } }
        let i = CGDataProvider(data: Data(o) as CFData).flatMap { CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) }
        icones[m] = i; return i
    }
}
