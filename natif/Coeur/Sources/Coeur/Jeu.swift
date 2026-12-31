import Foundation

public enum Effet: Sendable { case saut, souffleur, atterrit, plonge, eclat, refus, facon, creature, brume, ui, elan, coup, blesse, pare, alerte, crache, impact, mange, dissipe, phare }
/// Ce que le jeu demande à l'interface et au son, vidé à chaque image.
public enum Signal: Sendable {
    case son(Effet, Double), matiere(Son, String), annonce(String, String), blessure, voileBlanc, sauve, secousse(Double)
}
/// Commandes d'une image, quelle que soit leur source : clavier, manette ou écran tactile.
public struct Entrees: Sendable { public var marche = Commandes(), creuse = false, pose = false; public init() {} }

/// Une partie en cours, sans rien savoir de l'affichage : la même logique sert au Mac, à l'iPhone et aux tests.
public final class Jeu {
    public static let jour = 960.0
    public var partie: Partie
    public let monde: Monde, joueur = Joueur(), phares: [Phare], faune: Faune
    let menaces: Menaces
    public var lacet = 0.0, tangage = 0.06, invite = ""
    public private(set) var t = 0.0, progres = 0.0, cible: Vise?, roulis = 0.0, signaux: [Signal] = [], garde = 0.0
    public let demo: Bool
    private var geste = 1.0, dureeGeste = 0.3, creuse = (x: 0, y: -1, z: 0, p: 0.0), delaiPose = 0.0, recharge = 0.0, averti = 0.0, repit = 0.0, invul = 0.0, dernierPas = 0.0, biome = -1, dernierBiome = -99.0, depuisSauve = 0.0, demandePose = false

    /// Éclats de matière projetés quand un bloc se défait.
    public struct Grain: Sendable { public var p: V3, v: V3, vie: Double, couleur: F3 }
    public private(set) var grains: [Grain] = []

    public init(_ p: Partie, demo: Bool = false) {
        partie = p; self.demo = demo; monde = Monde(p.graine, p.modifs); phares = monde.gen.phares(); faune = Faune(monde); menaces = Menaces(monde, phares)
        if let q = p.joueur { joueur.x = q.x; joueur.y = q.y; joueur.z = q.z; lacet = q.lacet; tangage = q.tangage } else { auPhare(phares[0]) }
        menaces.touche = { [unowned self] in subit($0, $1, $2, $3) }
        menaces.vaincu = { [unowned self] m in
            partie.vaincus += 1; son(.dissipe); eclabousse(V3(m.x, m.y + 0.6, m.z), m.sorte == .crachesel ? B.sel : B.lilas, 34)
            if alea() < m.f.butin.1 { partie.ajoute(m.f.butin.0); son(.eclat) }
        }
        menaces.son = { [unowned self] q, d in son(q == .alerte ? .alerte : q == .crache ? .crache : .impact, max(0, 1 - d / 22)) }
    }
    public func videSignaux() -> [Signal] { defer { signaux.removeAll() }; return signaux }
    private func son(_ e: Effet, _ f: Double = 1) { signaux.append(.son(e, f)) }
    private func annonce(_ a: String, _ b: String = "") { signaux.append(.annonce(a, b)) }

    // MARK: ciel et caméra
    /// 0 la nuit, 1 en plein jour.
    public var clarte: Double { pente(-0.12, 0.35, sin(partie.heure * .pi * 2)) }
    public var oeil: V3 { V3(joueur.x, joueur.y + OEIL + joueur.lissage + (joueur.auSol ? sin(joueur.marche * 3) * 0.035 : 0), joueur.z) }
    public var regard: V3 { V3(-sin(lacet) * cos(tangage), sin(tangage), -cos(lacet) * cos(tangage)) }
    public func tourne(_ dx: Double, _ dy: Double) { lacet -= dx; tangage = min(1.55, max(-1.55, tangage - dy)) }

    public func prepare() -> Bool { // vrai quand les alentours sont prêts
        monde.actualise(joueur.x, joueur.z)
        guard monde.avancement(joueur.x, joueur.z, 2) >= 1 else { return false }
        while joueur.occupe(monde) { joueur.y += 1 }
        if partie.temps == 0 { annonce("Voilebrume", "Commence par récolter du bois-ruban : vise un tronc et maintiens l’action de creuser.") }
        return true
    }
    public func instantane() -> Partie {
        var p = partie; p.joueur = .init(x: joueur.x, y: joueur.y, z: joueur.z, lacet: lacet, tangage: tangage); p.modifs = monde.modifs; p.jouee = Date(); return p
    }

    // MARK: boucle
    public func avance(_ dt: Double, _ e: Entrees) {
        t += dt; let q = joueur
        partie.temps += dt; partie.heure = (partie.heure + dt / Jeu.jour).truncatingRemainder(dividingBy: 1)
        if monde.charge(q.x, q.z) { q.avance(dt, e.marche, lacet, monde) }
        switch q.evenement {
        case .souffle: son(.souffleur)
        case .saute: son(.saut)
        case .atterrit: son(.atterrit); signaux.append(.secousse(0.4))
        case .plonge: son(.plonge); eclabousse(V3(q.x, Double(MER) + 1, q.z), B.neige, 26)
        case nil: break
        }
        if q.auSol && q.marche - dernierPas > 2.1 { dernierPas = q.marche; let b = monde.bloc(bas(q.x), bas(q.y - 0.5), bas(q.z)); if b != 0 { signaux.append(.matiere(MATIERES[b].son, "pas")) } }
        if q.y < -4 { rentre("La brume te rejette", "La chute a entamé ta flamme."); if !partie.libre { partie.flamme = max(10, partie.flamme - 20); repit = 4 } }
        menaces.actualise(t, dt, q, nuit: clarte < 0.3, actif: partie.hostile)
        repit -= dt; if partie.flamme < 100 && repit <= 0 { partie.flamme = min(100, partie.flamme + dt * 3) }
        faune.actualise(t, dt, V3(q.x, q.y, q.z))
        let penche = q.plane ? min(0.15, max(-0.15, (q.vx * cos(lacet) - q.vz * sin(lacet)) * -0.02)) : 0
        roulis += (penche - roulis) * min(1, dt * 5)
        agit(dt, e); avanceGrains(dt)
        monde.actualise(q.x, q.z)
        let h = monde.gen.haut(bas(q.x), bas(q.z)), b = monde.gen.biome(bas(q.x), bas(q.z), h)
        if q.auSol && b != biome && t > dernierBiome + 20 { if biome >= 0 { annonce(BIOMES[b]) }; biome = b; dernierBiome = t }
        invite = trouveInvite()
        depuisSauve += dt; if depuisSauve > 20 { depuisSauve = 0; signaux.append(.sauve) }
    }
    /// Fait vivre le décor de l'écran titre.
    public func avanceDecor(_ dt: Double) { t += dt; let p = phares[0]; faune.actualise(t, dt, V3(Double(p.x), Double(p.y), Double(p.z))); monde.actualise(Double(p.x), Double(p.z)) }

    private func avanceGrains(_ dt: Double) {
        for i in grains.indices { grains[i].vie -= dt * 1.1; grains[i].v *= 1 - dt * 1.8; grains[i].v.y -= dt * 3; grains[i].p += grains[i].v * dt }
        grains.removeAll { $0.vie <= 0 }
    }
    private func eclabousse(_ c: V3, _ b: Int, _ n: Int = 20) {
        let k = rvb(MATIERES[b].couleur)
        for _ in 0..<n where grains.count < 400 { grains.append(Grain(p: c + V3(alea() - 0.5, alea() - 0.5, alea() - 0.5) * 0.9, v: V3((alea() - 0.5) * 3, alea() * 3, (alea() - 0.5) * 3), vie: 0.6 + alea() * 0.4, couleur: k * Float(0.8 + alea() * 0.4))) }
    }

    // MARK: actions
    private func pare(_ e: Entrees) -> Bool { e.pose && OBJETS[partie.actif]?.genre == .lame }
    private func frappeMain(_ d: Double) { geste = 0; dureeGeste = d }
    private func agit(_ dt: Double, _ e: Entrees) {
        demandePose = pare(e)
        let bagarre = combat(dt, e), v = monde.vise(oeil, regard, 6)
        cible = v; progres = 0
        if e.creuse, let v, !bagarre {
            let m = MATIERES[v.b]
            if (creuse.x, creuse.y, creuse.z) != (v.x, v.y, v.z) { creuse = (v.x, v.y, v.z, 0) }
            if m.durete < .infinity {
                let d = partie.diapason
                if d.palier < m.palier && !partie.libre {
                    if t > averti { averti = t + 4; son(.refus); annonce("Trop dur pour ton outil", "Il faut un \(m.palier == 1 ? "diapason de roche" : "diapason de cuivre") pour l’extraire.") }
                } else { creuse.p += dt / (partie.libre ? min(0.12, m.durete) : m.durete * (m.son == .pierre && d.palier == 0 ? 1.6 : 1) / d.vitesse) }
                progres = min(1, creuse.p)
                if creuse.p >= 1 {
                    monde.creuse(v.x, v.y, v.z); signaux.append(.matiere(m.son, "casse")); eclabousse(V3(Double(v.x), Double(v.y), Double(v.z)) + 0.5, v.b)
                    partie.ajoute(v.b); if v.b == B.voile && alea() < 0.22 { partie.ajoute(O.fruit); son(.mange) }
                    if v.b == B.eclat { son(.eclat) }
                    creuse = (0, -1, 0, 0)
                }
            }
        } else { creuse = (0, -1, 0, 0) }
        geste = min(1, geste + dt / dureeGeste); garde += ((demandePose ? 1 : 0) - garde) * min(1, dt * 14)
        delaiPose -= dt
        let id = partie.actif
        if !e.pose { delaiPose = 0 }
        else if OBJETS[id] != nil { if delaiPose <= 0 { utilise(id) }; delaiPose = 0.6 }
        else if let v, delaiPose <= 0, id != 0 {
            let x = v.x + v.n.0, y = v.y + v.n.1, z = v.z + v.n.2, ici = monde.bloc(x, y, z)
            if !gene(x, y, z) && (ici == 0 || ici == B.eau) && partie.nb(id) > 0 && monde.pose(x, y, z, id) { partie.retire(id); signaux.append(.matiere(MATIERES[id].son, "pose")); frappeMain(0.2) }
            delaiPose = 0.2
        }
    }
    private func gene(_ x: Int, _ y: Int, _ z: Int) -> Bool {
        let q = joueur, X = Double(x), Y = Double(y), Z = Double(z)
        return X + 1 > q.x - LARG && X < q.x + LARG && Z + 1 > q.z - LARG && Z < q.z + LARG && Y + 1 > q.y && Y < q.y + HAUT
    }
    private func combat(_ dt: Double, _ e: Entrees) -> Bool {
        recharge -= dt; invul = max(0, invul - dt)
        guard e.creuse, !pare(e) else { return false }
        let o = OBJETS[partie.actif], arme = o.flatMap { [.lame, .pique, .fronde, .diapason].contains($0.genre) ? $0 : nil }, d = regard
        if let a = arme, a.genre == .fronde {
            if recharge <= 0 {
                if partie.nb(B.ambre) < 1 { son(.refus); annonce("Il te faut de l’ambre", "La fronde consomme un ambre par tir."); recharge = 1.5; return true }
                partie.retire(B.ambre); recharge = a.cadence; frappeMain(0.35); son(.elan); menaces.lance(oeil + d * 0.6, d * 27 + V3(0, 1.2, 0), a.force, true)
            }
            return true
        }
        if let m = menaces.vise(oeil, d, arme?.portee ?? 2.8) {
            let v = monde.vise(oeil, d, 6)
            if v == nil || v!.t >= hypot(m.x - oeil.x, m.z - oeil.z) - 0.8 {
                if recharge <= 0 { recharge = arme?.cadence ?? 0.5; frappeMain(recharge * 0.8); son(.coup); signaux.append(.secousse(0.25)); menaces.frappe(m, arme?.force ?? 3, d.x, d.z, arme?.genre == .pique ? 9 : 5); eclabousse(V3(m.x, m.y + m.f.haut * 0.6, m.z), B.lilas, 12) }
                return true
            }
        }
        if let a = arme, a.genre != .diapason { if recharge <= 0 { recharge = a.cadence; frappeMain(recharge * 0.8); son(.elan) }; return menaces.proches(joueur, 7) }
        return false
    }
    private func utilise(_ id: Int) {
        guard let o = OBJETS[id] else { return }; let q = joueur
        if o.genre == .fruit { if partie.flamme >= 100 { return }; partie.flamme = min(100, partie.flamme + 35); partie.retire(id); son(.mange) }
        guard o.genre == .plan else { return }
        let d = regard, ax = abs(d.x) > abs(d.z), dx = ax ? (d.x > 0 ? 1 : -1) : 0, dz = ax ? 0 : (d.z > 0 ? 1 : -1), x = bas(q.x), y = bas(q.y + 0.01), z = bas(q.z)
        var plan = passerelle(x + dx, y - 1, z + dz, dx, dz)
        if id == O.refuge {
            let cx = x + dx * 6, cz = z + dz * 6
            guard let s = monde.solSous(Double(cx), Double(y + 4), Double(cz)), abs(Int(s) - y) <= 5 else { son(.refus); annonce("Il faut un sol devant toi"); return }
            plan = refuge(cx, Int(s), cz)
        }
        // Bâtit sans rien écraser ni enfermer le joueur dans un bloc.
        var n = 0; for c in plan { let ici = monde.bloc(c.x, c.y, c.z); if (ici == 0 || ici == B.eau) && !gene(c.x, c.y, c.z) && monde.pose(c.x, c.y, c.z, c.b) { n += 1 } }
        if n > 0 { partie.retire(id); son(.facon) } else { son(.refus) }
    }
    private func subit(_ force: Double, _ x: Double, _ z: Double, _ auteur: Menace?) {
        if invul > 0 { return }
        let q = joueur, dx = q.x - x, dz = q.z - z, l = max(1e-6, hypot(dx, dz)); invul = 0.5
        if demandePose && (sin(lacet) * dx + cos(lacet) * dz) / l > 0.35 { son(.pare); auteur?.sonne = 1.1; auteur?.arme = 0; q.vx += dx / l * 2.5; q.vz += dz / l * 2.5; perd((force * 0.2).rounded()); return }
        q.vx += dx / l * 7; q.vz += dz / l * 7; if q.auSol { q.vy = 4.5 }
        perd(force)
    }
    private func perd(_ n: Double) {
        if partie.libre { return }
        partie.flamme -= n; repit = 6; son(.blesse); signaux.append(.blessure); signaux.append(.secousse(1))
        if partie.flamme <= 0 {
            let perdu = partie.eclats / 2; partie.eclats -= perdu; partie.flamme = 100
            rentre("Ta flamme s’est éteinte", perdu > 0 ? "Tu te réveilles à l’abri, avec \(perdu) éclat\(perdu > 1 ? "s" : "") en moins." : "Tu te réveilles à l’abri, besace intacte.")
        }
    }
    private func auPhare(_ p: Phare) { let q = joueur; q.x = Double(p.x) + 0.5; q.y = Double(p.y) - 3; q.z = Double(p.z) + 10.5; q.vx = 0; q.vy = 0; q.vz = 0; q.lissage = 0; lacet = 0; tangage = 0.06 }
    public func rentre(_ raison: String = "Retour au phare", _ detail: String = "") {
        let n = partie.phares.last ?? -1; auPhare(phares.first { $0.n == n } ?? phares[0])
        if let c = partie.nid, c.count == 3 { joueur.x = c[0]; joueur.y = c[1]; joueur.z = c[2] }
        menaces.vide(); invul = 3; signaux.append(.voileBlanc); son(.brume); annonce(raison, detail)
    }
    private var phareProche: Phare? { phares.first { norme(V3(Double($0.x) + 0.5 - joueur.x, Double($0.y - 2) - joueur.y, Double($0.z) + 0.5 - joueur.z)) < 6.5 } }
    private func trouveInvite() -> String {
        if monde.vise(oeil, regard, 5)?.b == B.nid { return clarte < 0.35 ? "Dormir jusqu’à l’aube" : "Choisir ce nid comme refuge" }
        if let c = faune.proche(oeil, regard) { return "Saluer \(c.nom)" }
        if let p = phareProche, p.n >= 0, !partie.phares.contains(p.n) { return "Raviver le phare (\(partie.eclats) éclat\(partie.eclats > 1 ? "s" : "") sur \(p.cout))" }
        return ""
    }
    public func interagit() {
        if let c = faune.proche(oeil, regard) {
            c.suit = 25; son(.creature)
            if !c.don { c.don = true; if c.espece == .dodeline { partie.ajoute(B.eclat); son(.eclat); annonce("La dodeline t’offre un éclat", "Elle va te suivre un moment.") } else { partie.ajoute(B.ambre, 2); annonce("Le lampillon t’a adopté", "Il te laisse deux ambres.") } }
            return
        }
        if let v = monde.vise(oeil, regard, 5), v.b == B.nid {
            if menaces.proches(joueur, 14) { son(.refus); annonce("Impossible de dormir ici", "Une menace rôde tout près."); return }
            partie.nid = [Double(v.x) + 0.5, Double(v.y) + 1, Double(v.z) + 0.5]
            if clarte < 0.35 { partie.heure = 0.04; partie.flamme = 100; menaces.vide(); signaux.append(.voileBlanc); annonce("Une nouvelle aube", "Tu reviendras à ce nid si ta flamme s’éteint.") }
            else { annonce("Nid choisi", "Tu reviendras ici si ta flamme s’éteint. La nuit, tu pourras y dormir.") }
            signaux.append(.sauve); return
        }
        guard let p = phareProche, p.n >= 0, !partie.phares.contains(p.n) else { return }
        let manque = p.cout - partie.eclats
        if manque > 0 { son(.refus); annonce("Il manque \(manque) éclat\(manque > 1 ? "s" : "") de lueur", "On les trouve en surface, dans les grottes, ou auprès des dodelines."); return }
        partie.eclats -= p.cout; partie.phares.append(p.n); monde.pose(p.x, p.y, p.z, B.coeurVif); son(.phare); signaux.append(.sauve)
        if partie.phares.count == 5 { annonce("Le pays s’éveille", "Les cinq phares brillent. Cette nuit, regarde le ciel.") } else { annonce("Un phare se ravive", "Une nouvelle voix rejoint la musique. Tu reviendras ici si la brume t’emporte.") }
    }

    /// Le prochain pas utile, pour ne jamais laisser le joueur sans piste.
    public var objectif: String {
        let p = partie, n = p.phares.count, d = p.diapason.palier, armee = [O.lame1, O.lame2, O.lame3, O.pique].contains { p.nb($0) > 0 }
        if !p.libre && n == 0 {
            if d < 1 { return p.nb(B.ruban) < 3 ? "Récolte du bois-ruban sur un tronc" : p.nb(B.feuilletee) < 3 ? "Creuse sous le terreau pour trouver de la roche feuilletée" : "Façonne un diapason de roche dans ta besace" }
            if p.hostile && !armee { return "Façonne un éventail pour te défendre" }
            return d < 2 ? "Descends dans une grotte chercher du cuivre-chant" : "Rassemble des éclats et rejoins un phare endormi"
        }
        return n < 5 ? "\(n) phare\(n > 1 ? "s" : "") sur 5 ravivé\(n > 1 ? "s" : "")" : "Le pays est éveillé"
    }
    public struct Repere: Identifiable, Sendable { public let id: String, ecart: Double, vif: Bool, distance: Int, vent: Bool }
    /// Phares et souffleur le plus proche, par écart d'angle avec le regard.
    public var boussole: [Repere] {
        func e(_ x: Int, _ z: Int) -> Double { angle(lacet - atan2(-(Double(x) + 0.5 - joueur.x), -(Double(z) + 0.5 - joueur.z))) }
        func l(_ x: Int, _ z: Int) -> Double { hypot(Double(x) - joueur.x, Double(z) - joueur.z) }
        var o = phares.filter { $0.n >= 0 }.map { Repere(id: "p\($0.n)", ecart: e($0.x, $0.z), vif: partie.phares.contains($0.n), distance: Int(l($0.x, $0.z)), vent: false) }
        let v = monde.gen.sitesAutour(joueur.x, joueur.z).map { monde.gen.souffleur($0) }.min { l($0.x, $0.z) < l($1.x, $1.z) }
        if let v, l(v.x, v.z) < 60 { o.append(Repere(id: "vent", ecart: e(v.x, v.z), vif: false, distance: Int(l(v.x, v.z)), vent: true)) }
        return o.filter { abs($0.ecart) < 1.15 }
    }

    /// Réunit devant le joueur une créature et une menace de chaque sorte, pour contrôler leur dessin.
    public func galerie() {
        auPhare(phares[0]); joueur.z += 8; faune.expose(joueur.x, joueur.y, joueur.z); menaces.vide()
        for (i, s) in Menace.Sorte.allCases.enumerated() { let m = menaces.nait(s, joueur.x - 2.6 + Double(i) * 2.6, joueur.y, joueur.z - 4.6); m.cap = .pi + 0.5 }
    }

    // MARK: dessin
    public func pieces() -> Pieces {
        var o = Pieces(); let c = demo ? V3(Double(phares[0].x), 60, Double(phares[0].z)) : oeil
        faune.pieces(t, c, &o); menaces.pieces(t, &o); o.ciel = 1
        for p in phares where p.n < 0 || partie.phares.contains(p.n) { o.met(.tore, .t(Double(p.x) + 0.5, Double(p.y) + 0.5, Double(p.z) + 0.5) * .rx(.pi / 2 + sin(t) * 0.3) * .rz(t) * .e(1.5, 1.5, 0.25), 0xffd9a0, 2.2) }
        return o
    }
    /// Position de la main dans le repère de la caméra.
    public var repereMain: M4 {
        let s = sin(geste * .pi), pi = OBJETS[partie.actif]?.genre == .pique, cr = progres > 0, v = cr ? sin(t * 34) * 0.012 : 0
        return .t(0.4 - garde * 0.26 - (pi ? 0 : s * 0.22) + v, -0.38 + garde * 0.12 + sin(joueur.marche * 3) * 0.012 + (pi ? 0.05 : s * 0.09), -0.72 - s * (pi ? 0.65 : 0.22) - (cr ? 0.08 : 0))
            * .rx(pi ? -1.25 : -0.35 - s * 1.15 - (cr ? 0.45 : 0)) * .ry(pi ? 0.12 : -0.35 + s * 0.5) * .rz((pi ? 0 : 0.12) + garde * 1.15)
    }
    public func main() -> Pieces { var o = Pieces(); o.ciel = monde.couvert(oeil.x, oeil.y, oeil.z) ? 0.45 : 1; piecesMain(partie.actif, repereMain, t, &o); return o }
}
