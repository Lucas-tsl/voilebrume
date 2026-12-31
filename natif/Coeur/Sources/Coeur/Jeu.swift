import Foundation

public enum Effet: Sendable { case saut, souffleur, atterrit, plonge, eclat, refus, facon, creature, brume, ui, elan, coup, blesse, pare, parfait, cloche, rafale, harpe, tend, ramasse, crepuscule, aube, alerte, crache, impact, mange, dissipe, phare, bele, meugle, caquette, grogne, aboie }
/// Ce que le jeu demande à l'interface et au son, vidé à chaque image.
public enum Signal: Sendable {
    case son(Effet, Double), matiere(Son, String), annonce(String, String), blessure, voileBlanc, sauve, secousse(Double), malle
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
    /// Ateliers à portée de main, et malle en cours de rangement.
    public private(set) var postes: Set<Int> = []
    public var malleOuverte: String?
    /// Atelier sur lequel on vient d'agir : la besace s'ouvre sur ce qu'il sait faire.
    public var atelierOuvert: Int?
    private var prochainPostes = 0.0, prochainePousse = 0.0, avertiPleine = 0.0
    public private(set) var t = 0.0, progres = 0.0, cible: Vise?, roulis = 0.0, signaux: [Signal] = [], garde = 0.0
    public let demo: Bool
    /// Tension de la harpe, de 0 à 1.
    public private(set) var tension = 0.0
    /// Présentoir des armes, pour les images de contrôle.
    public var etal: V3?
    /// Ondes de choc au sol.
    public struct Halo: Sendable { public var p: V3, age = 0.0; public let r: Double, couleur: UInt32 }
    public private(set) var halos: [Halo] = []
    private var arret = 0.0, abat: Double?, enchaine = 0, dernierCoup = -9.0, sens = 1.0, balaie = false, debutGarde = -9.0, tic = 0.0, faisaitNuit: Bool?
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
            // Butin assuré, propre à chaque menace, et braises pour la flamme.
            switch m.sorte {
            case .rongelueur: partie.ajoute(B.ambre); merite(6)
            case .crachesel: partie.ajoute(B.sel, 2); merite(8)
            case .echassier: if alea() < 0.35 { partie.ajoute(B.etoilite) } else { partie.ajoute(B.cuivre) }; merite(14)
            }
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
    public func avance(_ dt0: Double, _ e: Entrees) {
        // Un impact fort suspend le temps un instant : le coup se sent.
        var dt = dt0; if arret > 0 { arret -= dt0; dt *= 0.1 }
        t += dt; let q = joueur
        partie.temps += dt; partie.heure = (partie.heure + dt / Jeu.jour).truncatingRemainder(dividingBy: 1)
        let hb = partie.habits; q.allure = hb[2] == O.guetres ? 1.15 : 1
        if hb[0] == O.capuchon && partie.flamme > 0 && partie.flamme < partie.flammeMax { partie.flamme = min(partie.flammeMax, partie.flamme + dt / 5) }
        if t >= prochainePousse { pousse(t - prochainePousse + 1); prochainePousse = t + 1 }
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
        repit -= dt; if partie.flamme < partie.flammeMax && repit <= 0 { partie.flamme = min(partie.flammeMax, partie.flamme + dt * 3) }
        faune.actualise(t, dt, V3(q.x, q.y, q.z))
        if t >= prochainPostes { prochainPostes = t + 0.4; repereAteliers() }
        // Le chien de brume flaire les menaces bien avant qu'on les voie.
        for c in faune.liste where c.espece == .chien && c.suit > 0 && t > c.veille {
            guard let m = menaces.liste.filter({ $0.mort == 0 }).min(by: { hypot($0.x - c.x, $0.z - c.z) < hypot($1.x - c.x, $1.z - c.z) }) else { continue }
            let d = hypot(m.x - c.x, m.z - c.z); if d > 24 || abs(m.y - c.y) > 8 { continue }
            c.veille = t + 14; c.alerte = t + 3; c.cap = atan2(-(m.x - c.x), -(m.z - c.z)); son(.aboie); annonce("Le chien de brume gronde", "Une menace approche, à \(Int(d)) pas.")
        }
        let penche = q.plane ? min(0.15, max(-0.15, (q.vx * cos(lacet) - q.vz * sin(lacet)) * -0.02)) : 0
        roulis += (penche - roulis) * min(1, dt * 5)
        agit(dt, e); avanceGrains(dt)
        monde.actualise(q.x, q.z)
        let h = monde.gen.haut(bas(q.x), bas(q.z)), b = monde.gen.biome(bas(q.x), bas(q.z), h)
        if q.auSol && b != biome && t > dernierBiome + 20 { if biome >= 0 { annonce(BIOMES[b]) }; biome = b; dernierBiome = t }
        invite = trouveInvite()
        // Le soir prévient, l'aube rassure : la première nuit se prépare.
        let nuit = clarte < 0.3
        if let avant = faisaitNuit, avant != nuit {
            if nuit { son(.crepuscule); annonce("La nuit tombe", partie.hostile && !partie.libre ? "Les menaces sortent. Pose des lanternes ou rentre à l’abri." : "Les lampillons s’allument.") }
            else { son(.aube); annonce("L’aube se lève", partie.hostile && !partie.libre ? "Les échassiers se dissipent à la lumière." : "") }
        }
        faisaitNuit = nuit
        depuisSauve += dt; if depuisSauve > 20 { depuisSauve = 0; signaux.append(.sauve) }
    }
    /// Fait vivre le décor de l'écran titre.
    public func avanceDecor(_ dt: Double) { t += dt; let p = phares[0]; faune.actualise(t, dt, V3(Double(p.x), Double(p.y), Double(p.z))); monde.actualise(Double(p.x), Double(p.z)) }

    private func avanceGrains(_ dt: Double) {
        for i in grains.indices { grains[i].vie -= dt * 1.1; grains[i].v *= 1 - dt * 1.8; grains[i].v.y -= dt * 3; grains[i].p += grains[i].v * dt }
        grains.removeAll { $0.vie <= 0 }
        for i in halos.indices { halos[i].age += dt }; halos.removeAll { $0.age > 0.45 }
    }
    private func eclabousse(_ c: V3, _ b: Int, _ n: Int = 20) {
        let k = rvb(MATIERES[b].couleur)
        for _ in 0..<n where grains.count < 400 { grains.append(Grain(p: c + V3(alea() - 0.5, alea() - 0.5, alea() - 0.5) * 0.9, v: V3((alea() - 0.5) * 3, alea() * 3, (alea() - 0.5) * 3), vie: 0.6 + alea() * 0.4, couleur: k * Float(0.8 + alea() * 0.4))) }
    }

    // MARK: actions
    private func pare(_ e: Entrees) -> Bool {
        guard e.pose, let g = OBJETS[partie.actif]?.genre else { return false }
        return g == .lame || g == .ecu || ((g == .pique || g == .maillet) && partie.nb(O.ecu) > 0)
    }
    private func frappeMain(_ d: Double) { geste = 0; dureeGeste = d }
    private func agit(_ dt: Double, _ e: Entrees) {
        let p = pare(e); if p && !demandePose { debutGarde = t }; demandePose = p
        let bagarre = combat(dt, e), v = monde.vise(oeil, regard, 6)
        cible = v; progres = tension
        if e.creuse, let v, !bagarre {
            let m = MATIERES[v.b]
            if (creuse.x, creuse.y, creuse.z) != (v.x, v.y, v.z) { creuse = (v.x, v.y, v.z, 0) }
            if m.durete < .infinity {
                let d = partie.diapason
                if d.palier < m.palier && !partie.libre {
                    if t > averti { averti = t + 4; son(.refus); annonce("Trop dur pour ton outil", "Il faut un \(m.palier == 1 ? "diapason de roche" : "diapason de cuivre") pour l’extraire.") }
                } else {
                    // Chaque coup d'outil s'entend et se voit : un geste, un bruit, quelques éclats.
                    if t >= tic { tic = t + 0.24; frappeMain(0.24); signaux.append(.matiere(m.son, "pas")); eclabousse(V3(Double(v.x) + 0.5 + Double(v.n.0) * 0.55, Double(v.y) + 0.5 + Double(v.n.1) * 0.55, Double(v.z) + 0.5 + Double(v.n.2) * 0.55), v.b, 3) }
                    creuse.p += dt / (partie.libre ? min(0.12, m.durete) : m.durete * (m.son == .pierre && d.palier == 0 ? 1.6 : 1) / d.vitesse)
                }
                progres = min(1, creuse.p)
                if creuse.p >= 1 {
                    monde.creuse(v.x, v.y, v.z); signaux.append(.matiere(m.son, "casse")); eclabousse(V3(Double(v.x), Double(v.y), Double(v.z)) + 0.5, v.b)
                    if partie.pleine { if t > avertiPleine { avertiPleine = t + 6; son(.refus); annonce("Ta besace est pleine", "Ce que tu creuses est perdu. Range des matières dans une malle de brume.") } } else { partie.ajoute(enBesace(v.b)); son(.ramasse) }; if v.b == B.voile && alea() < 0.22 { partie.ajoute(O.fruit); son(.mange) }
                    // La bruyère cache parfois un plant de lin ; une culture mûre rend sa récolte avec son plant.
                    if v.b == B.lilas && alea() < 0.3 { partie.ajoute(B.lin); annonce("Un plant de lin de brume", "Repique-le sur du terreau ou de la mousse.") }
                    if stade(v.b) > 0 { partie.cultures?.removeValue(forKey: "\(v.x),\(v.y),\(v.z)"); if stade(v.b) == 3 { moissonne(v.b) } }
                    // Un plant ne tient pas sans sa terre.
                    let dessus = monde.bloc(v.x, v.y + 1, v.z)
                    if stade(dessus) > 0 { monde.creuse(v.x, v.y + 1, v.z); partie.cultures?.removeValue(forKey: "\(v.x),\(v.y + 1),\(v.z)"); partie.ajoute(enBesace(dessus)) }
                    if v.b == B.eclat { son(.eclat) }
                    if v.b == B.cuivre || v.b == B.etoilite { merite(2) }
                    // Une malle défaite rend tout ce qu'elle gardait.
                    if v.b == B.malle, let c = partie.malles?.removeValue(forKey: "\(v.x),\(v.y),\(v.z)") { for (b, n) in c { partie.ajoute(b, n) } }
                    creuse = (0, -1, 0, 0)
                }
            }
        } else { creuse = (0, -1, 0, 0) }
        geste = min(1, geste + dt / dureeGeste); if geste >= 1 { balaie = false }
        garde += ((demandePose ? 1 : 0) - garde) * min(1, dt * 14)
        delaiPose -= dt
        let id = partie.actif
        if !e.pose { delaiPose = 0 }
        else if OBJETS[id] != nil { if delaiPose <= 0 { utilise(id) }; delaiPose = 0.6 }
        else if let v, delaiPose <= 0, id != 0 {
            let x = v.x + v.n.0, y = v.y + v.n.1, z = v.z + v.n.2, ici = monde.bloc(x, y, z)
            // Un gradin monte dans le sens du regard ; un plant ne prend que sur du terreau ou de la mousse.
            var b = id
            if id >= B.gradinTresse && id < B.palis { let d = regard; b = id + (abs(d.x) > abs(d.z) ? (d.x > 0 ? 0 : 1) : (d.z > 0 ? 2 : 3)) }
            let sol = monde.bloc(x, y - 1, z), plant = stade(id) > 0
            if plant && sol != B.terreau && sol != B.mousse { if t > averti { averti = t + 3; son(.refus); annonce("Ce plant veut de la terre", "Repique-le sur du terreau ou de la mousse.") } }
            else if (!BLOQUE[id] || !gene(x, y, z)) && (ici == 0 || (ici == B.eau && !plant)) && partie.nb(id) > 0 && monde.pose(x, y, z, b) {
                partie.retire(id); signaux.append(.matiere(MATIERES[id].son, "pose")); frappeMain(0.2)
                if plant { var c = partie.cultures ?? [:]; c["\(x),\(y),\(z)"] = 0; partie.cultures = c }
            }
            delaiPose = 0.2
        }
    }
    private func gene(_ x: Int, _ y: Int, _ z: Int) -> Bool {
        let q = joueur, X = Double(x), Y = Double(y), Z = Double(z)
        return X + 1 > q.x - LARG && X < q.x + LARG && Z + 1 > q.z - LARG && Z < q.z + LARG && Y + 1 > q.y && Y < q.y + HAUT
    }
    private func onde(_ p: V3, _ r: Double, _ c: UInt32) { halos.append(Halo(p: p, r: r, couleur: c)) }
    private func combat(_ dt: Double, _ e: Entrees) -> Bool {
        recharge -= dt; invul = max(0, invul - dt)
        if let a = abat, t >= a { abat = nil; retombe() }
        let o = OBJETS[partie.actif], d = regard
        if let a = o, a.genre == .harpe { // la note se tend tant qu'on maintient, et part au relâchement
            if e.creuse { if recharge <= 0 { if tension == 0 { son(.tend) }; tension = min(1, tension + dt / 0.9) }; return true }
            if tension > 0 {
                let k = tension, plein = k >= 1; tension = 0; recharge = a.cadence; frappeMain(0.3); son(.harpe, 0.5 + k * 0.5)
                menaces.lance(oeil + d * 0.6, d * (20 + 18 * k) + V3(0, 0.8, 0), (a.force * (0.35 + 0.65 * k)).rounded(), true, perce: plein, teinte: a.couleur)
                if plein { signaux.append(.secousse(0.3)) }
            }
            return false
        }
        tension = 0
        guard e.creuse, !pare(e) else { return false }
        let arme = o.flatMap { [.lame, .pique, .maillet, .fronde, .diapason].contains($0.genre) ? $0 : nil }
        if let a = arme, a.genre == .fronde {
            if recharge <= 0 {
                if partie.nb(B.ambre) < 1 { son(.refus); annonce("Il te faut de l’ambre", "La fronde consomme un ambre par tir."); recharge = 1.5; return true }
                partie.retire(B.ambre); recharge = a.cadence; frappeMain(0.35); son(.elan); menaces.lance(oeil + d * 0.6, d * 27 + V3(0, 1.2, 0), a.force, true)
            }
            return true
        }
        if let a = arme, a.genre == .maillet { // l'élan d'abord, l'impact à mi-geste
            if recharge <= 0 { recharge = a.cadence; frappeMain(a.cadence * 0.85); son(.elan, 0.7); abat = t + a.cadence * 0.85 * 0.5 }
            return true
        }
        let mur = monde.vise(oeil, d, 6)
        let touche = menaces.vise(oeil, d, arme?.portee ?? 2.8).flatMap { m in mur == nil || mur!.t >= hypot(m.x - oeil.x, m.z - oeil.z) - 0.8 ? m : nil }
        let brandie = arme.map { $0.genre != .diapason } ?? false
        guard touche != nil || brandie else { return false }
        if recharge <= 0 {
            recharge = arme?.cadence ?? 0.5; frappeMain(recharge * 0.8)
            var rafale = false
            if let a = arme, a.genre == .lame {
                enchaine = t - dernierCoup < 0.95 ? enchaine + 1 : 1; dernierCoup = t; sens = -sens
                if enchaine >= 3 { enchaine = 0; rafale = true; balaie = true; recharge *= 1.5; frappeMain(recharge * 0.7) }
            }
            if rafale, let a = arme { // troisième coup : l'éventail balaie tout ce qui est devant
                let tous = menaces.devant(oeil, d, a.portee + 0.4); son(.rafale)
                for m in tous { menaces.frappe(m, (a.force * 1.5).rounded(), d.x, d.z, 8); eclabousse(V3(m.x, m.y + m.f.haut * 0.6, m.z), B.lilas, 12) }
                onde(V3(joueur.x + d.x * 1.6, joueur.y + 0.15, joueur.z + d.z * 1.6), 2.6, a.couleur)
                if !tous.isEmpty { arret = 0.07; signaux.append(.secousse(0.6)) }
            } else if let m = touche {
                var force = arme?.force ?? 3, recul = 5.0, plonge = false
                if arme?.genre == .pique { recul = 9; if !joueur.auSol && joueur.vy < -1.5 { plonge = true; force *= 2; recul = 12 } }
                son(.coup); if plonge { son(.rafale); onde(V3(m.x, m.y + 0.1, m.z), 2.2, arme!.couleur) }
                signaux.append(.secousse(plonge ? 0.7 : 0.25)); menaces.frappe(m, force, d.x, d.z, recul); eclabousse(V3(m.x, m.y + m.f.haut * 0.6, m.z), B.lilas, plonge ? 24 : 12)
                arret = plonge ? 0.08 : 0.035
            } else { son(.elan) }
        }
        return touche != nil || menaces.proches(joueur, 7)
    }
    /// Le maillet touche le sol : tout ce qui se trouve dans l'onde est frappé et repoussé.
    private func retombe() {
        guard let a = OBJETS[partie.actif], a.genre == .maillet else { return }
        let v = monde.vise(oeil, regard, a.portee), c = oeil + regard * (v.map { min($0.t, a.portee) } ?? a.portee), pris = menaces.autour(c, a.rayon)
        for m in pris {
            let dx = m.x - c.x, dz = m.z - c.z, coeur = hypot(dx, dz) < 1.2
            menaces.frappe(m, coeur ? a.force : (a.force * 0.6).rounded(), coeur ? regard.x : dx, coeur ? regard.z : dz, 10)
            eclabousse(V3(m.x, m.y + m.f.haut * 0.5, m.z), B.lilas, 10)
        }
        onde(V3(c.x, c.y + 0.12, c.z), a.rayon, a.couleur); son(.cloche); signaux.append(.secousse(pris.isEmpty ? 0.5 : 1)); eclabousse(c, v?.b ?? B.sel, 18)
        if !pris.isEmpty { arret = 0.08 }
    }
    private func utilise(_ id: Int) {
        guard let o = OBJETS[id] else { return }; let q = joueur
        if o.genre == .fruit { if partie.flamme >= partie.flammeMax { return }; partie.flamme = min(partie.flammeMax, partie.flamme + 35); partie.retire(id); son(.mange)
            // Une fois sur deux, le noyau est bon à repiquer.
            if alea() < 0.5 { partie.ajoute(B.fruitier); annonce("Tu gardes le noyau", "Un plant de fruit-voile : repique-le sur du terreau ou de la mousse.") } }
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
        if demandePose && (sin(lacet) * dx + cos(lacet) * dz) / l > 0.35 {
            // Le pavois arrête tout ; une parade au dernier instant étourdit l'assaillant et renvoie les tirs.
            let ecu = partie.nb(O.ecu) > 0, parfait = t - debutGarde < 0.3
            son(parfait ? .parfait : .pare); auteur?.sonne = parfait ? 2.4 : 1.1; auteur?.arme = 0
            let k = ecu ? 1.0 : 2.5; q.vx += dx / l * k; q.vz += dz / l * k
            if parfait {
                arret = 0.08; signaux.append(.secousse(0.5)); onde(V3(q.x - dx / l * 0.9, q.y + 0.9, q.z - dz / l * 0.9), 1.6, 0xffe3a1)
                if auteur == nil { menaces.lance(oeil + regard * 0.6, regard * 26, force * 2, true, teinte: 0xffe3a1) }
            }
            if !ecu && !parfait { perd((force * 0.2 * (1 - partie.protection)).rounded()) }
            return
        }
        q.vx += dx / l * 7; q.vz += dz / l * 7; if q.auSol { q.vy = 4.5 }
        perd((force * (1 - partie.protection)).rounded())
    }
    private func perd(_ n: Double) {
        if partie.libre { return }
        partie.flamme -= n; repit = 6; son(.blesse); signaux.append(.blessure); signaux.append(.secousse(1))
        if partie.flamme <= 0 {
            let perdu = partie.eclats / 2; partie.eclats -= perdu; partie.flamme = partie.flammeMax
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
        if let c = faune.proche(oeil, regard) { return c.geste }
        if let b = monde.vise(oeil, regard, 5)?.b {
            if b == B.malle { return "Ouvrir la malle de brume" }
            if b == B.etabli || b == B.atre { return "Façonner à l’\(b == B.etabli ? "établi" : "âtre")" }
            if b == B.vantail { return "Ouvrir le vantail" }; if b == B.vantailOuvert { return "Fermer le vantail" }
            if stade(b) == 3 { return "Cueillir" }
        }
        if let p = phareProche, p.n >= 0, !partie.phares.contains(p.n) { return "Raviver le phare (\(partie.eclats) éclat\(partie.eclats > 1 ? "s" : "") sur \(p.cout))" }
        return ""
    }
    /// Ce que rend une culture mûre.
    private func moissonne(_ b: Int) {
        if enBesace(b) == B.fruitier { partie.ajoute(O.fruit, 2) } else { partie.ajoute(B.voile, 3) }
        merite(1); son(.ramasse)
    }
    /// Les cultures poussent seules : un stade toutes les 80 secondes, deux fois plus vite avec de l'eau à trois blocs, et moitié plus vite la nuit, quand la brume les abreuve.
    private func pousse(_ dt: Double) {
        guard var c = partie.cultures, !c.isEmpty else { return }
        for (cle, p) in c {
            let q = cle.split(separator: ",").compactMap { Int($0) }; guard q.count == 3, monde.charge(Double(q[0]), Double(q[2])) else { continue }
            let b = monde.bloc(q[0], q[1], q[2]), st = stade(b)
            if st == 0 { c.removeValue(forKey: cle); continue }
            if st == 3 { continue }
            var eau = false
            for i in -3...3 { for k in -3...3 { for j in -1...0 where monde.bloc(q[0] + i, q[1] + j, q[2] + k) == B.eau { eau = true } } }
            let n = p + dt / 80 * (eau ? 2 : 1) * (clarte < 0.3 ? 1.5 : 1)
            if n >= 1 { monde.pose(q[0], q[1], q[2], b + 1); c[cle] = 0 } else { c[cle] = n }
        }
        partie.cultures = c
    }
    public func interagit() {
        if faune.proche(oeil, regard) == nil, let v = monde.vise(oeil, regard, 5) {
            if v.b == B.etabli || v.b == B.atre { atelierOuvert = v.b; son(.ui); signaux.append(.malle); return }
            // Un vantail s'ouvre et se ferme d'un geste, sur toute sa hauteur.
            if v.b == B.vantail || v.b == B.vantailOuvert {
                let n = v.b == B.vantail ? B.vantailOuvert : B.vantail
                var y = v.y; while monde.bloc(v.x, y - 1, v.z) == v.b { y -= 1 }
                while monde.bloc(v.x, y, v.z) == v.b { monde.pose(v.x, y, v.z, n); y += 1 }
                if joueur.occupe(monde) { y -= 1; while monde.bloc(v.x, y, v.z) == n { monde.pose(v.x, y, v.z, v.b); y -= 1 }; son(.refus) } else { signaux.append(.matiere(.bois, "pose")) }
                return
            }
            // Une culture mûre se cueille sans arracher le plant, qui repart du premier stade.
            if stade(v.b) == 3 { moissonne(v.b); monde.pose(v.x, v.y, v.z, enBesace(v.b)); var c = partie.cultures ?? [:]; c["\(v.x),\(v.y),\(v.z)"] = 0; partie.cultures = c; annonce(enBesace(v.b) == B.fruitier ? "Deux fruits-voiles cueillis" : "Trois feuilles-voiles cueillies", "Le plant repart de lui-même."); return }
            if stade(v.b) > 0 { annonce("Pas encore mûr", "Il pousse plus vite près de l’eau, et la nuit, quand la brume l’abreuve."); return }
        }
        if faune.proche(oeil, regard) == nil, let v = monde.vise(oeil, regard, 5), v.b == B.malle { malleOuverte = "\(v.x),\(v.y),\(v.z)"; son(.ui); signaux.append(.malle); return }
        if let c = faune.proche(oeil, regard) {
            c.suit = 25
            switch c.espece {
            case .dodeline, .lampillon, .voilier:
                son(.creature)
                if !c.don { c.don = true; if c.espece == .dodeline { partie.ajoute(B.eclat); son(.eclat); annonce("La dodeline t’offre un éclat", "Elle va te suivre un moment.") } else { partie.ajoute(B.ambre, 2); annonce("Le lampillon t’a adopté", "Il te laisse deux ambres.") } }
            case .mouton: // sa laine file la brume : on la peigne de temps en temps
                son(.bele)
                if t >= c.pret { c.pret = t + 300; merite(3); partie.ajoute(B.rideau); son(.ramasse); annonce("Tu peignes le mouton des brumes", "Sa laine a filé la brume : un rideau de brume.") }
            case .vache:
                son(.meugle)
                if t >= c.pret && partie.flamme < partie.flammeMax { c.pret = t + 240; merite(3); partie.flamme = min(partie.flammeMax, partie.flamme + 50); son(.mange); annonce("La vache des landes te laisse boire", "Son lait tiède ravive ta flamme.") }
            case .poule:
                son(.caquette)
                if !c.don { c.don = true; c.pret = t + 300; merite(3); partie.ajoute(B.nid); son(.ramasse); annonce("La poule rousse te cède son nid", "Un nid de mousse, pour dormir à l’abri.") }
                else if t >= c.pret { c.pret = t + 300; partie.ajoute(O.fruit); son(.ramasse); annonce("La poule rousse a déniché un fruit") }
            case .cochon:
                son(.grogne)
                if t >= c.pret { c.pret = t + 300; merite(3); partie.ajoute(O.fruit, 2); if !c.don { c.don = true; partie.ajoute(B.cuivre) }; son(.ramasse); annonce("Le cochon fouisseur déterre sa trouvaille", "Deux fruits, et parfois un éclat de cuivre-chant.") }
            case .chien:
                son(.aboie); c.suit = 300
                if !c.don { c.don = true; annonce("Le chien de brume t’accompagne", "Sa truffe luit et il gronde quand une menace approche.") }
            }
            return
        }
        if let v = monde.vise(oeil, regard, 5), v.b == B.nid {
            if menaces.proches(joueur, 14) { son(.refus); annonce("Impossible de dormir ici", "Une menace rôde tout près."); return }
            partie.nid = [Double(v.x) + 0.5, Double(v.y) + 1, Double(v.z) + 0.5]
            if clarte < 0.35 { partie.heure = 0.04; partie.flamme = partie.flammeMax; menaces.vide(); signaux.append(.voileBlanc); annonce("Une nouvelle aube", "Tu reviendras à ce nid si ta flamme s’éteint.") }
            else { annonce("Nid choisi", "Tu reviendras ici si ta flamme s’éteint. La nuit, tu pourras y dormir.") }
            signaux.append(.sauve); return
        }
        guard let p = phareProche, p.n >= 0, !partie.phares.contains(p.n) else { return }
        let manque = p.cout - partie.eclats
        if manque > 0 { son(.refus); annonce("Il manque \(manque) éclat\(manque > 1 ? "s" : "") de lueur", "On les trouve en surface, dans les grottes, ou auprès des dodelines."); return }
        partie.eclats -= p.cout; merite(25); partie.phares.append(p.n); monde.pose(p.x, p.y, p.z, B.coeurVif); son(.phare); signaux.append(.sauve)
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

    /// Range les animaux de ferme devant le joueur, pour contrôler leur dessin.
    public func ferme() { auPhare(phares[0]); joueur.z += 8; faune.ferme(joueur.x, joueur.y, joueur.z); menaces.vide() }

    // MARK: braises, ateliers et malles
    /// Pose les trois ateliers devant le joueur, pour contrôler leur dessin.
    public func exposeAteliers() {
        auPhare(phares[0]); joueur.z += 8; faune.vide(); menaces.vide()
        let x = bas(joueur.x), z = bas(joueur.z)
        func rang(_ dz: Int, _ piles: [[Int]]) {
            for (i, pile) in piles.enumerated() { let px = x - piles.count / 2 + i; if let s = monde.solSous(Double(px) + 0.5, joueur.y + 6, Double(z + dz) + 0.5) { for (h, b) in pile.enumerated() { monde.pose(px, Int(s) + h, z + dz, b) } } }
        }
        rang(-3, [[B.dalleTresse], [B.etabli], [B.atre], [B.malle], [B.dalleBrique], [B.table], [B.banc], [B.veilleuse], [B.fanal]])
        rang(-5, [[B.gradinRoche + 3], [B.feuilletee, B.echelle], [B.palis], [B.palis], [B.vantail, B.vantail], [B.palis], [B.terreau, B.fruitier + 2], [B.terreau, B.lin + 2], [B.terreau, B.fruitier]])
    }
    /// Ajoute des braises ; au passage d'un rang, la flamme grandit et se remplit.
    private func merite(_ n: Int) {
        let avant = partie.rang; partie.braises = (partie.braises ?? 0) + n
        if partie.rang > avant { partie.flamme = partie.flammeMax; son(.aube); annonce("Ta flamme grandit", "Rang \(partie.rang) : elle monte désormais jusqu’à \(Int(partie.flammeMax)).") }
    }
    /// Cherche les ateliers dans un rayon de quatre blocs.
    private func repereAteliers() {
        var o = Set<Int>(); let x = bas(joueur.x), y = bas(joueur.y), z = bas(joueur.z)
        for j in y - 2...y + 3 { for k in z - 4...z + 4 { for i in x - 4...x + 4 { let b = monde.bloc(i, j, k); if b == B.etabli || b == B.atre { o.insert(b) } } } }
        postes = o
    }
    /// Une recette d'atelier ne se fait que près de l'atelier voulu.
    public func faisable(_ r: Recette) -> Bool { partie.libre || r.poste == 0 || postes.contains(r.poste) }
    @discardableResult public func faconne(_ r: Recette) -> Bool { faisable(r) && partie.faconne(r) }
    /// Contenu de la malle ouverte, trié.
    public var contenuMalle: [(id: Int, n: Int)] { (malleOuverte.flatMap { partie.malles?[$0] } ?? [:]).sorted { $0.key < $1.key }.map { ($0.key, $0.value) } }
    public var chargeMalle: Int { contenuMalle.reduce(0) { $0 + $1.n } }
    /// Dépose dans la malle ouverte tout ce que la besace contient de cet élément.
    public func range(_ id: Int) {
        guard let k = malleOuverte, !partie.libre, id != B.eclat else { return }
        // Une malle garde 120 pièces : on y dépose ce qui tient encore.
        let n = min(partie.nb(id), Partie.capaciteMalle - chargeMalle); guard n > 0, partie.retire(id, n) else { son(.refus); return }
        var m = partie.malles ?? [:]; m[k, default: [:]][id, default: 0] += n; partie.malles = m
    }
    /// Reprend dans la besace tout ce que la malle ouverte contient de cet élément.
    public func reprend(_ id: Int) {
        guard let k = malleOuverte, var m = partie.malles, let n = m[k]?[id] else { return }
        m[k]?[id] = nil; if m[k]?.isEmpty == true { m[k] = nil }; partie.malles = m; partie.ajoute(id, n)
    }

    // MARK: dessin
    public func pieces() -> Pieces {
        var o = Pieces(); let c = demo ? V3(Double(phares[0].x), 60, Double(phares[0].z)) : oeil
        faune.pieces(t, c, &o); menaces.pieces(t, &o); o.ciel = 1
        for p in phares where p.n < 0 || partie.phares.contains(p.n) { o.met(.tore, .t(Double(p.x) + 0.5, Double(p.y) + 0.5, Double(p.z) + 0.5) * .rx(.pi / 2 + sin(t) * 0.3) * .rz(t) * .e(1.5, 1.5, 0.25), 0xffd9a0, 2.2) }
        for h in halos { // anneau qui s'élargit puis s'efface
            let k = h.age / 0.45, r = h.r * (0.15 + 0.85 * (1 - (1 - k) * (1 - k)))
            o.met(.tore, .t(h.p.x, h.p.y, h.p.z) * .rx(.pi / 2) * .e(r, r, 0.05 + 0.5 * (1 - k)), h.couleur, Float(3.2 * (1 - k)))
        }
        if let c = etal {
            let ids = [O.lame1, O.lame2, O.lame3, O.pique, O.pique2, O.maillet1, O.maillet2, O.harpe1, O.harpe2, O.ecu, O.fronde]
            for (i, id) in ids.enumerated() {
                let d = Double(i), haut: Double = OBJETS[id]?.genre == .pique ? 0.25 : 0
                piecesMain(id, .t(c.x + (d - 5) * 0.64, c.y + sin(t * 1.5 + d) * 0.04 + haut, c.z) * .ry(0.35 + sin(t * 0.6 + d) * 0.25) * .e(1.45, 1.45, 1.45), t, &o, tension: id == O.harpe2 ? 0.8 : 0)
            }
        }
        return o
    }
    /// Présente toutes les armes devant le premier phare.
    public func exposeArmes() { auPhare(phares[0]); menaces.vide(); etal = V3(joueur.x, joueur.y + 1.45, joueur.z - 3.5) }
    /// Position de la main dans le repère de la caméra, à un instant g du geste (0 début, 1 repos).
    private func repere(_ g: Double) -> M4 {
        let s = sin(g * .pi), genre = OBJETS[partie.actif]?.genre, cr = progres > 0, v = cr ? sin(t * 34) * 0.012 * (0.4 + progres) : 0
        let base = M4.t(0.4 - garde * 0.26 + v, -0.38 + garde * 0.12 + sin(joueur.marche * 3) * 0.012, -0.72 - (cr ? 0.08 : 0))
        func doux(_ x: Double) -> Double { let k = min(1, max(0, x)); return k * k * (3 - 2 * k) }
        switch genre {
        case .pique: return base * .t(0, 0.05, -s * 0.65) * .rx(-1.25) * .ry(0.12) * .rz(garde * 1.15)
        case .maillet: // lève, abat, puis revient
            let leve = doux(g / 0.35), choc = doux((g - 0.35) / 0.18), retour = doux((g - 0.62) / 0.38)
            let h = leve * (1 - choc), f = choc * (1 - retour)
            return base * .t(-0.05 * f, 0.22 * h - 0.12 * f, -0.3 * f) * .rx(-0.3 + 0.8 * h - 1.35 * f) * .ry(-0.3) * .rz(0.1 + garde * 1.15)
        case .harpe: return base * .t(-0.1 - tension * 0.06, 0.1, 0.05 + tension * 0.1) * .ry(-0.9 - tension * 0.25) * .rz(-0.12)
        case .lame where balaie:
            let tour: Double = sens * (1 - g * 2) * 1.5 * s
            return base * .t(-s * 0.45, s * 0.1, -s * 0.3) * .rx(-0.5 - s * 0.6) * .ry(-0.35) * .rz(0.12 + tour + garde * 1.15)
        case .lame:
            let cote: Double = sens > 0 ? 1 : 1.6
            return base * .t(-s * 0.22 * cote, s * 0.09, -s * 0.22) * .rx(-0.35 - s * 1.15) * .ry(-0.35 + s * 0.5 * sens) * .rz(0.12 + sens * s * 0.35 + garde * 1.15)
        default:
            let creuse: Double = cr ? 0.45 : 0
            return base * .t(-s * 0.22, s * 0.09, -s * 0.22) * .rx(-0.35 - s * 1.15 - creuse) * .ry(-0.35 + s * 0.5) * .rz(0.12 + garde * 1.15)
        }
    }
    public var repereMain: M4 { repere(geste) }
    public func main() -> Pieces {
        var o = Pieces(); o.ciel = monde.couvert(oeil.x, oeil.y, oeil.z) ? 0.45 : 1
        let id = partie.actif, q = OBJETS[id]
        if q?.genre == .ecu { piecesMain(id, .t(0.3 - garde * 0.3, -0.3 + garde * 0.06 + sin(joueur.marche * 3) * 0.012, -0.6) * .ry(-0.35 + garde * 0.35), t, &o); return o }
        // Traînée lumineuse derrière l'arme pendant le geste.
        if let q, geste < 1, geste > 0.08, [.lame, .pique, .maillet].contains(q.genre) {
            for i in 1...4 {
                let g = geste - Double(i) * 0.035; if g <= 0 { break }
                let m = repere(g), e = Float(1.6 - Double(i) * 0.35), k = 1 - Double(i) * 0.12
                switch q.genre {
                case .lame: o.met(.plume, m * .e(0.8 * k, 1.05, 1), q.couleur, e)
                case .pique: o.met(.cone, m * .t(0, 0.62, 0) * .e(0.03 * k, 0.4, 0.018), q.couleur, e)
                default: o.met(.boule, m * .t(0.06, 0.5, 0) * .e(0.11 * k, 0.1 * k, 0.1 * k), q.couleur, e)
                }
            }
        }
        piecesMain(id, repere(geste), t, &o, tension: tension)
        if q != nil, garde > 0.02, partie.nb(O.ecu) > 0 { piecesMain(O.ecu, .t(-0.46 + garde * 0.3, -0.85 + garde * 0.55, -0.62) * .ry(0.4 - garde * 0.3) * .rx(0.08), t, &o) }
        return o
    }
}
