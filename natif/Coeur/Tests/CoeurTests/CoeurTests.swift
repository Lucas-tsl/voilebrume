import XCTest
@testable import Coeur

final class CoeurTests: XCTestCase {
    struct Ref: Codable { let s: Int, x: Int, z: Int, rle: [Int] }
    /// La version native doit produire exactement le même pays que la version web.
    func testMemePaysQueLeWeb() throws {
        let refs = try JSONDecoder().decode([Ref].self, from: Data(contentsOf: Bundle.module.url(forResource: "reference", withExtension: "json")!))
        XCTAssertEqual(refs.count, 18)
        for r in refs {
            var a: [UInt8] = []; for i in stride(from: 0, to: r.rle.count, by: 2) { a += Array(repeating: UInt8(r.rle[i]), count: r.rle[i + 1]) }
            let b = Generateur(r.s).parcelle(r.x, r.z), n = zip(a, b).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }
            XCTAssertEqual(a.count, b.count); XCTAssertEqual(n, 0, "graine \(r.s) parcelle \(r.x),\(r.z)")
        }
    }
    func testMaillage() {
        let g = Generateur(11), m = Mailleur(); var v: [[UInt8]] = []
        for j in -1...1 { for i in -1...1 { v.append(g.parcelle(i, j)) } }
        let b = Monde.assemble(v), r = m.maille(b, graine: 1)
        // Compte de référence : une face par contact entre un bloc opaque et un voisin qui ne l'est pas.
        var n = 0; for y in 1..<(H - 1) { for z in 0..<T { for x in 0..<T { let i = x + MB + (z + MB) * W + y * W * W; if OPAQUE[Int(b[i])] { for f in FACES where !OPAQUE[Int(b[i + f.n])] { n += 1 } } } } }
        XCTAssertEqual((r.opaque.count + r.profond.count) / 32, n); XCTAssertGreaterThan(r.brins.count, 100); XCTAssertEqual(r.brins.count % 3, 0)
        for o in stride(from: 0, to: r.opaque.count, by: 8) { XCTAssertLessThanOrEqual(r.opaque[o + 5], 250); XCTAssertLessThan(Int(r.opaque[o + 4]), NB) }
    }
    /// Attend que les fils de calcul aient fini d'entourer le joueur.
    func pret(_ p: Partie) -> Jeu { let j = Jeu(p); j.monde.regle(4); let fin = Date() + 60; while !j.prepare() && Date() < fin { usleep(2000) }; return j }
    func avance(_ j: Jeu, _ s: Double, _ e: Entrees = Entrees()) { for _ in 0..<Int(s * 60) { j.avance(1 / 60, e) } }
    func vers(_ j: Jeu, _ m: Menace) { let d = V3(m.x, m.y + m.f.haut * 0.6, m.z) - j.oeil; j.lacet = atan2(-d.x, -d.z); j.tangage = atan2(d.y, hypot(d.x, d.z)) }

    func testUnePartieComplete() throws {
        let j = pret(Partie(nom: "Essai", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 1)
        XCTAssertTrue(j.joueur.auSol)
        var e = Entrees(); e.marche.avant = -1; let z = j.joueur.z; avance(j, 0.6, e); XCTAssertGreaterThan(j.joueur.z, z + 1)
        // Creuser sous ses pieds, puis reposer le bloc à côté.
        j.tangage = -1.2; e = Entrees(); e.creuse = true; var i = 0; while j.partie.sac.isEmpty && i < 40 { avance(j, 0.1, e); i += 1 }
        let (b, n) = try XCTUnwrap(j.partie.sac.first); avance(j, 0.1); j.partie.equipe(b); j.tangage = -0.6; e = Entrees(); e.pose = true; avance(j, 0.05, e); XCTAssertEqual(j.partie.nb(b), n - 1)
        // Façonner.
        j.partie.ajoute(B.ruban, 5); j.partie.ajoute(B.feuilletee, 8)
        XCTAssertTrue(j.partie.faconne(RECETTES.first { $0.sortie == O.dia1 }!)); XCTAssertEqual(j.partie.diapason.palier, 1)
        // Sans éclats le phare refuse, avec il se ravive.
        let p = j.phares.first { $0.n == 0 }!; j.joueur.x = Double(p.x) + 0.5; j.joueur.z = Double(p.z) + 3.5; j.joueur.y = Double(p.y) - 3
        let fin = Date() + 60; while !j.prepare() && Date() < fin { usleep(2000) }
        j.partie.eclats = 0; j.interagit(); XCTAssertTrue(j.partie.phares.isEmpty); j.partie.eclats = 3; j.interagit(); XCTAssertEqual(j.partie.phares, [0]); XCTAssertEqual(j.partie.eclats, 0)
        XCTAssertEqual(j.monde.bloc(p.x, p.y, p.z), B.coeurVif)
        // Sauver et relire à l'identique.
        let d = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), c = try Coffre(d); try c.garde(j.instantane()); let r = try XCTUnwrap(c.liste().first)
        XCTAssertEqual(r.modifs, j.monde.modifs); XCTAssertEqual(r.sac, j.partie.sac); XCTAssertEqual(r.phares, [0])
        try c.efface(r.id); XCTAssertTrue(c.liste().isEmpty)
        // Tomber hors du monde ramène au phare.
        j.joueur.y = -10; avance(j, 0.05); XCTAssertGreaterThan(j.joueur.y, 20)
    }
    func testCombat() throws {
        let j = pret(Partie(nom: "", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 1); j.partie.heure = 0.75
        let q = j.joueur
        for s in Menace.Sorte.allCases {
            j.menaces.vide(); j.partie.flamme = 100; j.partie.vaincus = 0
            // L'échassier attend un peu plus loin ; la place du phare est plate.
            let m = j.menaces.nait(s, q.x, q.y, q.z + 5), f = Date() + 20; var i = 0
            while j.partie.flamme >= 100 && i < 900 && Date() < f { avance(j, 1 / 60); i += 1 }
            XCTAssertLessThan(j.partie.flamme, 100, "\(s) doit blesser")
            j.partie.ajoute(O.lame3); j.partie.equipe(O.lame3); i = 0
            var e = Entrees(); e.creuse = true
            while m.mort == 0 && i < 900 { if hypot(m.x - q.x, m.z - q.z) > 2.6 { q.x = m.x; q.z = m.z - 2; q.y = m.y }; vers(j, m); avance(j, 1 / 60, e); i += 1 }
            XCTAssertGreaterThanOrEqual(j.partie.vaincus, 1, "\(s) doit pouvoir être vaincu")
        }
        // La parade réduit le coup.
        j.menaces.vide(); j.partie.flamme = 100; avance(j, 1); let m = j.menaces.nait(.rongelueur, q.x, q.y, q.z - 3); var e = Entrees(); e.pose = true; var i = 0
        while j.partie.flamme >= 100 && i < 900 { vers(j, m); avance(j, 1 / 60, e); i += 1 }
        XCTAssertGreaterThan(j.partie.flamme, 95); XCTAssertLessThan(j.partie.flamme, 100)
    }
    func testArsenal() throws {
        let j = pret(Partie(nom: "", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 1); j.partie.heure = 0.75; let q = j.joueur
        // Maillet : une seule frappe touche deux menaces voisines.
        j.partie.ajoute(O.maillet2); j.partie.equipe(O.maillet2)
        let a = j.menaces.nait(.rongelueur, q.x - 0.7, q.y, q.z + 2.6), b = j.menaces.nait(.rongelueur, q.x + 0.7, q.y, q.z + 2.6)
        j.lacet = .pi; j.tangage = -0.3; var e = Entrees(); e.creuse = true; avance(j, 0.75, e)
        XCTAssertLessThan(a.vie, 20); XCTAssertLessThan(b.vie, 20)
        // Harpe : rien ne part tant qu'on tend, la note relâchée blesse à distance.
        j.menaces.vide(); j.partie.ajoute(O.harpe2); j.partie.equipe(O.harpe2)
        let c = j.menaces.nait(.crachesel, q.x, q.y, q.z + 8); avance(j, 0.3); vers(j, c); avance(j, 1, e); XCTAssertEqual(c.vie, 16); XCTAssertEqual(j.tension, 1)
        vers(j, c); avance(j, 0.6); XCTAssertLessThan(c.vie, 16); XCTAssertEqual(j.tension, 0)
        // Éventail : le troisième coup d'affilée balaie aussi le voisin.
        j.menaces.vide(); j.partie.ajoute(O.lame1); j.partie.equipe(O.lame1)
        let u = j.menaces.nait(.crachesel, q.x - 0.5, q.y, q.z + 2), w = j.menaces.nait(.crachesel, q.x + 0.5, q.y, q.z + 2)
        for _ in 0..<100 where u.mort == 0 { vers(j, u); avance(j, 1 / 60, e) }
        XCTAssertGreaterThan(u.mort, 0); XCTAssertLessThan(w.vie, 16)
        // Pavois : la garde de face annule le coup et sonne l'assaillant.
        j.menaces.vide(); avance(j, 1); j.partie.ajoute(O.ecu); j.partie.flamme = 100
        let r = j.menaces.nait(.rongelueur, q.x, q.y, q.z + 3); e = Entrees(); e.pose = true; var sonne = false
        for _ in 0..<600 { vers(j, r); avance(j, 1 / 60, e); if r.sonne > 1 { sonne = true } }
        XCTAssertEqual(j.partie.flamme, j.partie.flammeMax); XCTAssertTrue(sonne)
        // Chaque arme se façonne avec des matières du jeu.
        for id in OBJETS.keys where id != O.fruit { XCTAssertTrue(RECETTES.contains { $0.sortie == id }, nomDe(id)) }
    }
    func testFerme() throws {
        let j = pret(Partie(nom: "ferme", graine: graine("brise"), mode: .voyage, hostile: false)); j.ferme()
        XCTAssertEqual(Set(j.faune.liste.map { $0.espece }), [.vache, .mouton, .cochon, .poule, .chien])
        XCTAssertEqual(Set(Creature.Espece.allCases.map { Creature($0, 0, 0, 0).nom }).count, Creature.Espece.allCases.count)
        for c in j.faune.liste { var o = Pieces(); c.pieces(3, &o); XCTAssertGreaterThan(o.par.reduce(0) { $0 + $1.count }, 14, c.nom) }
        // Chaque bête rend un service : la vache ravive la flamme, le mouton donne un rideau de brume.
        func vers(_ e: Creature.Espece) { let c = j.faune.liste.first { $0.espece == e }!; j.joueur.x = c.x; j.joueur.z = c.z + 1.6; j.joueur.y = c.y; j.lacet = 0; j.tangage = e == .vache ? -0.35 : -0.55 }
        j.partie.flamme = 30; vers(.vache); j.interagit(); XCTAssertEqual(j.partie.flamme, 80)
        let avant = j.partie.nb(B.rideau); vers(.mouton); j.interagit(); XCTAssertEqual(j.partie.nb(B.rideau), avant + 1); j.interagit(); XCTAssertEqual(j.partie.nb(B.rideau), avant + 1)
        vers(.chien); j.interagit(); XCTAssertGreaterThan(j.faune.liste.first { $0.espece == .chien }!.suit, 100)
    }
    func testBraisesEtAteliers() throws {
        let j = pret(Partie(nom: "", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 0.5)
        // Les rangs : 20 braises pour le premier, 60 pour le deuxième ; la flamme grandit avec eux.
        var p = j.partie; XCTAssertEqual(p.rang, 0); p.braises = 19; XCTAssertEqual(p.rang, 0); p.braises = 20; XCTAssertEqual(p.rang, 1); p.braises = 59; XCTAssertEqual(p.rang, 1); p.braises = 60; XCTAssertEqual(p.rang, 2)
        XCTAssertEqual(p.flammeMax, 112); XCTAssertEqual(p.resteAvantRang, 60)
        // Une ancienne sauvegarde, sans braises ni malles, se relit.
        var vieux = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as? [String: Any]); vieux["braises"] = nil; vieux["malles"] = nil
        XCTAssertEqual(try JSONDecoder().decode(Partie.self, from: JSONSerialization.data(withJSONObject: vieux)).rang, 0)
        // L'établi : une arme de cuivre ne se façonne que près de lui.
        let r = try XCTUnwrap(recette(O.lame2)); XCTAssertEqual(r.poste, B.etabli); for (b, n) in r.cout { j.partie.ajoute(b, n) }
        XCTAssertFalse(j.faisable(r)); XCTAssertFalse(j.faconne(r)); XCTAssertEqual(j.partie.nb(O.lame2), 0)
        let x = bas(j.joueur.x), y = bas(j.joueur.y), z = bas(j.joueur.z)
        j.monde.pose(x + 2, y, z, B.etabli); avance(j, 0.6); XCTAssertTrue(j.faisable(r)); XCTAssertTrue(j.faconne(r)); XCTAssertEqual(j.partie.nb(O.lame2), 1)
        XCTAssertFalse(j.faisable(try XCTUnwrap(recette(B.verre))))
        // La malle : on range, on reprend, et le contenu survit à la sauvegarde.
        j.partie.ajoute(B.terreau, 7); j.malleOuverte = "1,2,3"; j.range(B.terreau); XCTAssertEqual(j.partie.nb(B.terreau), 0); XCTAssertEqual(j.contenuMalle.first?.n, 7)
        let relu = try JSONDecoder().decode(Partie.self, from: JSONEncoder().encode(j.instantane())); XCTAssertEqual(relu.malles?["1,2,3"]?[B.terreau], 7)
        j.reprend(B.terreau); XCTAssertEqual(j.partie.nb(B.terreau), 7); XCTAssertTrue(j.contenuMalle.isEmpty)
        // Les mantes : seule la meilleure compte, et elle amortit les coups.
        XCTAssertEqual(j.partie.protection, 0); j.partie.ajoute(O.mante1); XCTAssertEqual(j.partie.protection, 0.15); j.partie.ajoute(O.mante3); XCTAssertEqual(j.partie.protection, 0.45)
        XCTAssertEqual(recette(O.mante2)?.poste, B.etabli)
        for b in [B.etabli, B.atre, B.malle] { XCTAssertNotNil(recette(b)); XCTAssertFalse(fiche(b).role.isEmpty) }
    }
    func testDalles() throws {
        let j = pret(Partie(nom: "", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 0.5)
        let q = j.joueur, x = bas(q.x), z = bas(q.z), sol = bas(q.y + 0.01)
        // Un couloir dégagé, puis une dalle, puis un bloc plein : on monte par demi-marches sans sauter.
        for k in 1...4 { for h in 0...3 { j.monde.pose(x, sol + h, z - k, 0) }; j.monde.pose(x, sol - 1, z - k, B.feuilletee) }
        j.monde.pose(x, sol, z - 2, B.dalleRoche); j.monde.pose(x, sol, z - 3, B.feuilletee)
        XCTAssertEqual(j.monde.solSous(Double(x) + 0.5, Double(sol) + 2, Double(z) - 1.5), Double(sol) + 0.5)
        q.x = Double(x) + 0.5; q.z = Double(z) + 0.5; j.lacet = 0; var e = Entrees(); e.marche.avant = 1
        var surDalle = false; for _ in 0..<60 { avance(j, 0.05, e); if abs(q.y - (Double(sol) + 0.5)) < 0.01 && bas(q.z) == z - 2 { surDalle = true }; if bas(q.z) <= z - 3 { break } }
        XCTAssertTrue(surDalle, "le joueur doit se tenir à mi-hauteur sur la dalle"); XCTAssertEqual(q.y, Double(sol) + 1, accuracy: 0.01)
        // Le maillage d'une dalle porte le drapeau de demi-hauteur et l'aspect de sa matière d'origine.
        let g = Generateur(11), m = Mailleur(); var v: [[UInt8]] = []; for b in -1...1 { for a in -1...1 { v.append(g.parcelle(a, b)) } }
        var blocs = Monde.assemble(v); let i = 5 + MB + (5 + MB) * W + 100 * W * W; blocs[i] = UInt8(B.dalleBrique)
        let r = m.maille(blocs, graine: 1); var demi = 0, aspect = Set<UInt8>()
        for o in stride(from: 0, to: r.opaque.count, by: 8) where r.opaque[o + 3] & 32 != 0 { demi += 1; aspect.insert(r.opaque[o + 4]) }
        XCTAssertEqual(demi, 4 + 4 * 2); XCTAssertEqual(aspect, [UInt8(B.ondulee)])
        for b in DALLES.keys { XCTAssertNotNil(recette(b)); XCTAssertFalse(fiche(b).role.isEmpty); XCTAssertTrue(MATIERES[b].posable) }
    }
    func testPiecesEtCultures() throws {
        let j = pret(Partie(nom: "", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 0.5)
        let q = j.joueur, x = bas(q.x), z = bas(q.z), sol = bas(q.y + 0.01)
        // Un couloir dégagé vers le nord, remis à neuf avant chaque épreuve.
        func couloir(_ plancher: Int = B.feuilletee) {
            for k in 0...7 { for i in -1...1 { for h in 0...6 { j.monde.pose(x + i, sol + h, z - k, 0) }; j.monde.pose(x + i, sol - 1, z - k, plancher) } }
            q.x = Double(x) + 0.5; q.y = Double(sol); q.z = Double(z) + 0.5; q.vx = 0; q.vy = 0; q.vz = 0; j.lacet = 0; j.tangage = 0
        }
        var e = Entrees(); e.marche.avant = 1
        // Gradin : on monte d'un bloc entier par deux demi-marches, sans sauter.
        couloir(); j.monde.pose(x, sol, z - 2, B.gradinRoche + 3); j.monde.pose(x, sol, z - 3, B.feuilletee)
        var mi = false; for _ in 0..<80 { avance(j, 0.05, e); if abs(q.y - (Double(sol) + 0.5)) < 0.01 { mi = true }; if bas(q.z) <= z - 3 { break } }
        XCTAssertTrue(mi, "la demi-marche basse du gradin porte le joueur"); XCTAssertEqual(q.y, Double(sol) + 1, accuracy: 0.01)
        // Palis : on ne le franchit pas en marchant.
        couloir(); for i in -1...1 { j.monde.pose(x + i, sol, z - 2, B.palis) }
        avance(j, 3, e); XCTAssertGreaterThan(q.z, Double(z) - 1.5, "le palis arrête la marche")
        XCTAssertEqual(boites(B.palis, heurt: false) { dx, _, _ in dx == 0 ? 0 : B.palis }?.count, 5, "un pieu et deux lisses de chaque côté")
        // Vantail : fermé il barre le passage, un geste l'ouvre sur toute sa hauteur.
        couloir(); for h in 0...1 { j.monde.pose(x - 1, sol + h, z - 2, B.feuilletee); j.monde.pose(x + 1, sol + h, z - 2, B.feuilletee); j.monde.pose(x, sol + h, z - 2, B.vantail) }
        avance(j, 2, e); XCTAssertGreaterThan(q.z, Double(z) - 1.5, "le vantail fermé arrête")
        j.interagit(); XCTAssertEqual(j.monde.bloc(x, sol, z - 2), B.vantailOuvert); XCTAssertEqual(j.monde.bloc(x, sol + 1, z - 2), B.vantailOuvert)
        avance(j, 2, e); XCTAssertLessThanOrEqual(bas(q.z), z - 3, "le vantail ouvert laisse passer")
        // Échelle : en avançant contre elle, on grimpe un mur de quatre blocs.
        couloir(); for h in 0...3 { for i in -1...1 { j.monde.pose(x + i, sol + h, z - 2, B.feuilletee) }; j.monde.pose(x, sol + h, z - 1, B.echelle) }
        var sommet = 0.0; for _ in 0..<100 { avance(j, 0.05, e); sommet = max(sommet, q.y); if bas(q.z) <= z - 2 { break } }
        XCTAssertGreaterThanOrEqual(sommet, Double(sol) + 4, "arrivé en haut du mur"); XCTAssertEqual(bas(q.z), z - 2)
        e.marche.avant = 0; q.x = Double(x) + 0.5; q.y = Double(sol) + 2; q.z = Double(z) - 0.6; q.vy = 0; avance(j, 1, e); XCTAssertEqual(q.y, Double(sol) + 2, accuracy: 0.05, "sans rien faire, on tient sur l’échelle")
        // Le maillage d'une pièce : sommets en huitièmes de bloc, à l'aspect du bois-ruban.
        let g = Generateur(11), m = Mailleur(); var v: [[UInt8]] = []; for b in -1...1 { for a in -1...1 { v.append(g.parcelle(a, b)) } }
        var blocs = Monde.assemble(v); blocs[5 + MB + (5 + MB) * W + 100 * W * W] = UInt8(B.palis)
        let r = m.maille(blocs, graine: 1); var fins = 0
        for o in stride(from: 0, to: r.opaque.count, by: 8) where r.opaque[o + 3] & 16 != 0 { fins += 1; XCTAssertEqual(r.opaque[o + 4], UInt8(B.ruban)); XCTAssertEqual(Int(r.opaque[o]) / 8, 5) }
        XCTAssertEqual(fins, 24, "un pieu isolé : six faces")
        // Culture : un plant ne prend que sur la terre, pousse seul, se cueille et repart.
        couloir(); j.partie.ajoute(B.fruitier, 2); j.partie.equipe(B.fruitier); j.tangage = -1
        var pose = Entrees(); pose.pose = true; avance(j, 0.1, pose); XCTAssertEqual(j.monde.bloc(x, sol, z - 1), 0, "pas de plant sur la roche")
        couloir(B.terreau); j.tangage = -1; avance(j, 0.3, pose); XCTAssertEqual(j.monde.bloc(x, sol, z - 1), B.fruitier); XCTAssertEqual(j.partie.nb(B.fruitier), 1)
        avance(j, 100); XCTAssertEqual(stade(j.monde.bloc(x, sol, z - 1)), 2, "un stade toutes les 80 secondes au sec, en plein jour")
        j.interagit(); XCTAssertEqual(j.partie.nb(O.fruit), 0, "pas de cueillette avant maturité")
        avance(j, 80); XCTAssertEqual(stade(j.monde.bloc(x, sol, z - 1)), 3)
        j.interagit(); XCTAssertEqual(j.partie.nb(O.fruit), 2); XCTAssertEqual(j.monde.bloc(x, sol, z - 1), B.fruitier, "le plant repart du premier stade")
        for b in [B.gradinTresse, B.gradinRoche, B.gradinBrique, B.palis, B.vantail, B.echelle, B.table, B.banc, B.fanal, B.veilleuse] { XCTAssertNotNil(recette(b), nomDe(b)); XCTAssertNotEqual(fiche(b).role, "Matière de construction.", nomDe(b)) }
        for b in B.gradinTresse..<NB { XCTAssertLessThan(apparence(b), NT); XCTAssertTrue(MATIERES[enBesace(b)].posable) }
    }
    func testBesaceEtTenue() {
        var p = Partie(nom: "", graine: 1, mode: .voyage, hostile: true)
        XCTAssertEqual(p.capacite, 160); p.ajoute(B.mousse, 159); XCTAssertFalse(p.pleine); p.ajoute(B.mousse); XCTAssertTrue(p.pleine); XCTAssertEqual(p.charge, 160)
        p.braises = 20; XCTAssertEqual(p.capacite, 180); XCTAssertFalse(p.pleine)
        // Une pièce de tenue se porte d'elle-même si sa place est libre, sans prendre de perle à la ceinture.
        p.ajoute(O.mante1); XCTAssertEqual(p.habits, [0, O.mante1, 0]); XCTAssertEqual(p.protection, 0.15, accuracy: 1e-9); XCTAssertFalse(p.ceinture.contains(O.mante1))
        p.ajoute(O.capuchon); p.ajoute(O.guetres); XCTAssertEqual(p.habits, [O.capuchon, O.mante1, O.guetres])
        p.equipe(O.mante1); XCTAssertEqual(p.habits[1], 0); XCTAssertEqual(p.protection, 0); p.equipe(O.mante1); XCTAssertEqual(p.habits[1], O.mante1)
        // Ancienne sauvegarde, sans tenue : la meilleure mante possédée est sur les épaules.
        var a = Partie(nom: "", graine: 1, mode: .voyage, hostile: true); a.sac = [O.mante1: 1, O.mante2: 1]; XCTAssertEqual(a.habits[1], O.mante2); XCTAssertEqual(a.protection, 0.3, accuracy: 1e-9)
        // Les guêtres allongent le pas ; le capuchon ravive la flamme.
        let j = pret(Partie(nom: "", graine: graine("brise"), mode: .voyage, hostile: false)); avance(j, 0.2)
        j.partie.flamme = 20; avance(j, 5); let sans = j.partie.flamme - 20
        j.partie.ajoute(O.guetres); j.partie.ajoute(O.capuchon); j.partie.flamme = 20; avance(j, 5)
        XCTAssertEqual(j.joueur.allure, 1.15); XCTAssertEqual(j.partie.flamme - 20 - sans, 1, accuracy: 0.05)
    }
    /// Tient à jour le catalogue lisible du jeu, écrit à partir des tables elles-mêmes.
    func testCatalogue() throws {
        func cout(_ r: Recette) -> String { r.cout.map { "\($0.1) \(nomDe($0.0).lowercased())" }.joined(separator: ", ") + (r.poste == 0 ? "" : " — près d’un \(nomDe(r.poste).lowercased())") }
        func ligne(_ id: Int) -> String {
            let f = fiche(id), r = recette(id)
            return "| \(nomDe(id)) | \(f.role) | " + (r.map { "\($0.quantite) pour \(cout($0))" } ?? f.origine) + " |"
        }
        func table(_ titre: String, _ ids: [Int], _ derniere: String = "Comment l’obtenir") -> String { "## \(titre)\n\n| Nom | À quoi ça sert | \(derniere) |\n|---|---|---|\n" + ids.map(ligne).joined(separator: "\n") + "\n\n" }
        let posables = (1..<NB).filter { MATIERES[$0].posable && enBesace($0) == $0 }
        let brutes = posables.filter { recette($0) == nil && $0 < NT }, ateliers = [B.etabli, B.atre, B.malle, B.nid]
        let pieces = posables.filter { $0 >= B.dalleTresse && stade($0) == 0 }, cultures = [B.fruitier, B.lin]
        let faconnees = posables.filter { recette($0) != nil && $0 < NT && !ateliers.contains($0) }
        let objets = OBJETS.keys.sorted(), g = { (id: Int) in OBJETS[id]!.genre }
        var t = "# Catalogue de Voilebrume\n\nTout ce qui existe dans le jeu. Ce fichier est écrit par les tests à partir des tables du jeu : il ne peut pas s’en écarter.\n\n"
        t += "## Les règles en bref\n\n- **Besace** : 160 pièces, et 20 de plus par rang de flamme. Pleine, ce que tu creuses est perdu.\n- **Ceinture** : sept perles, touches 1 à 7. Elle ne range rien, elle garde sous la main ce qui est dans la besace.\n- **Tenue** : trois places (tête, épaules, jambes). Ce que tu portes agit tout seul.\n- **Malle de brume** : 120 pièces chacune. Défaite, elle rend tout.\n- **Ateliers** : reste à quatre blocs d’un établi ou d’un âtre pour façonner ce qui le demande.\n- **Braises** : chaque menace vaincue, chaque bête soignée, chaque filon en donne. Un rang de flamme coûte vingt braises de plus que le précédent et ajoute 6 points de flamme.\n- **Cultures** : un plant se repique sur du terreau ou de la mousse. Un stade toutes les 80 secondes, deux fois plus vite avec de l’eau à trois blocs, moitié plus vite la nuit. Mûr, il se cueille et repart.\n\n"
        t += table("Matières brutes", brutes, "Où la trouver") + table("Matières façonnées", faconnees) + table("Ateliers et repos", ateliers) + table("Pièces de construction, mobilier et lumières", pieces) + table("Cultures", cultures)
        t += table("Outils", objets.filter { g($0) == .diapason }) + table("Armes et défense", objets.filter { [.lame, .pique, .maillet, .harpe, .fronde, .ecu].contains(g($0)) }) + table("Tenue", objets.filter { g($0) == .mante }) + table("Vivres et plans", objets.filter { [.fruit, .plan].contains(g($0)) })
        t += "## Bêtes\n\n| Nom | Ce qu’elle t’apporte quand tu en prends soin |\n|---|---|\n| Mouton des brumes | Un rideau de brume, toutes les cinq minutes |\n| Vache des landes | Son lait rend 50 de flamme, toutes les quatre minutes |\n| Poule rousse | Un nid de mousse la première fois, puis un fruit-voile |\n| Cochon fouisseur | Deux fruits-voiles, et un cuivre-chant la première fois |\n| Chien de brume | Te suit cinq minutes et gronde quand une menace approche |\n| Dodeline | Un éclat de lueur, puis elle te suit |\n| Lampillon | Deux ambres |\n| Voilier | Deux ambres |\n\n"
        t += "## Menaces\n\n| Nom | Butin assuré |\n|---|---|\n| Rongelueur | Un ambre et 6 braises |\n| Crachesel | Deux argiles roses et 8 braises |\n| Échassier | Un cuivre-chant ou une étoilite, et 14 braises |\n"
        for id in posables + objets { XCTAssertFalse(fiche(id).role.isEmpty, nomDe(id)) }
        try t.write(toFile: "CATALOGUE.md", atomically: true, encoding: .utf8)
    }
    func testNage() {
        struct Lac: Milieu {
            func solide(_ x: Int, _ y: Int, _ z: Int) -> Bool { y < 5 || (z < -4 && y < 10) }
            func eau(_ x: Double, _ y: Double, _ z: Double) -> Bool { y >= 5 && y < 10 && z >= -4 }
            func estSouffleur(_ x: Double, _ y: Double, _ z: Double) -> Bool { false }
        }
        let q = Joueur(); q.x = 0.5; q.y = 6; q.z = 0.5; var c = Commandes(); c.avant = 1; c.saut = true
        for _ in 0..<300 { q.avance(1 / 60, c, 0, Lac()) }
        XCTAssertGreaterThanOrEqual(q.y, 10); XCTAssertLessThan(q.z, -4)
    }
    func testSonEtTextures() {
        let s = Synthe(frequence: 22050); for e in [Effet.phare, .coup, .souffleur, .creature, .alerte] { s.un(e, 1) }; for k in [Son.mou, .pierre, .cristal, .bois, .sable] { s.matiere(k, "casse") }
        s.regle(vent: 1, reso: 0.5, couches: 5, nuit: true, volume: 1, musique: 1)
        var g = [Float](repeating: 0, count: 512), d = g, max: Float = 0, somme: Float = 0
        for _ in 0..<180 { s.rend(&g, &d, 512); for v in g + d { XCTAssertTrue(v.isFinite); max = Swift.max(max, abs(v)); somme += abs(v) } }
        XCTAssertLessThanOrEqual(max, 1); XCTAssertGreaterThan(somme / 184320, 0.005)
        let x = Textures(), K = Textures.cote * Textures.cote * 4
        XCTAssertEqual(x.couleur.count, K * NT * Textures.faces)
        func tons(_ c: Int) -> Int { Set(stride(from: c * K, to: (c + 1) * K, by: 4).map { Int(x.couleur[$0]) << 8 | Int(x.couleur[$0 + 1]) }).count }
        for m in 1..<NT where m != B.eau { for f in 0..<Textures.faces { XCTAssertGreaterThan(tons(Textures.couche(m, f)), 1, MATIERES[m].nom) } }
        // Le dessus, le flanc et le dessous d'un bloc couvert ou d'un tronc ne se confondent pas.
        for m in [B.mousse, B.lilas, B.ruban, B.feuilletee] { XCTAssertNotEqual(Array(x.couleur[Textures.couche(m, 0) * K..<Textures.couche(m, 0) * K + K]), Array(x.couleur[Textures.couche(m, 1) * K..<Textures.couche(m, 1) * K + K]), MATIERES[m].nom) }
        if let dir = ProcessInfo.processInfo.environment["VB_PLANCHE"] { // planche de contrôle : une ligne par face
            let T = Textures.cote, W = T * (NT - 1), H = T * 3; var o = [UInt8](repeating: 0, count: W * H * 3)
            for m in 1..<NT { for f in 0..<3 { for j in 0..<T { for i in 0..<T {
                let s = (Textures.couche(m, f) * K / 4 + (T - 1 - j) * T + i) * 4, d = ((f * T + j) * W + (m - 1) * T + i) * 3
                for c in 0..<3 { o[d + c] = x.couleur[s + c] }
            } } } }
            var data = Data("P6 \(W) \(H) 255\n".utf8); data.append(contentsOf: o); try? data.write(to: URL(fileURLWithPath: dir + "/planche.ppm"))
        }
    }
}
