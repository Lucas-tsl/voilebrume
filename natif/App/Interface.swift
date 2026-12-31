import Coeur
import SwiftUI

private let nuit = Color(red: 0.07, green: 0.13, blue: 0.2), creme = Color(red: 0.965, green: 0.937, blue: 0.894), abricot = Color(red: 1, green: 0.69, blue: 0.44), menthe = Color(red: 0.5, green: 0.96, blue: 0.886)
private func titreP(_ t: CGFloat) -> Font { .custom("Bellota-Bold", size: t) }
private func texteP(_ t: CGFloat, gras: Bool = false) -> Font { .custom(gras ? "BellotaText-Bold" : "BellotaText-Regular", size: t) }

/// Goutte aux coins inégaux, forme signature des boutons et des panneaux.
private struct Galet: Shape { var r: CGFloat = 18; func path(in q: CGRect) -> Path { UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: r * 0.35, bottomTrailingRadius: r, topTrailingRadius: r).path(in: q) } }
private struct Bouton: ButtonStyle {
    var fort = true
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(texteP(16, gras: true)).padding(.horizontal, 20).padding(.vertical, 11).foregroundStyle(fort ? nuit : creme)
            .background(fort ? creme : creme.opacity(0.14), in: Galet()).scaleEffect(c.isPressed ? 0.97 : 1).contentShape(Galet())
    }
}

struct Racine: View {
    @ObservedObject var s: Session; let moteur: Moteur
    @Environment(\.scenePhase) private var phase
    var body: some View {
        ZStack {
            Scene3D(session: s, moteur: moteur).ignoresSafeArea()
            switch s.ecran {
            case .titre: Titre(s: s)
            case .creation: Panneau(largeur: 460) { Creation(s: s) }
            case let .chargement(a): Chargement(a: a)
            case .jeu:
                Tableau(s: s)
                #if os(macOS)
                .allowsHitTesting(false) // la souris est captée : tout clic va à la scène
                #endif
            case .sac: Tableau(s: s).opacity(0.25).allowsHitTesting(false); Panneau(largeur: 1090) { Besace(s: s) }
            case .pause: Panneau(largeur: 480) { Pause(s: s) }
            case let .reglages(jeu): Panneau(largeur: 460) { PageReglages(s: s, retour: jeu ? .pause : .titre) }
            case let .panne(m): Panneau(largeur: 420) { Text(m).font(texteP(17)) }
            }
        }
        .foregroundStyle(creme).preferredColorScheme(.dark)
        .onChange(of: phase) { _, p in if p != .active { s.pause(); s.sauve() } }
    }
}

private struct Panneau<C: View>: View {
    let largeur: CGFloat; @ViewBuilder var contenu: C
    private var page: some View { VStack(alignment: .leading, spacing: 16) { contenu }.padding(26).frame(maxWidth: .infinity, alignment: .leading) }
    var body: some View {
        ZStack { Color.black.opacity(0.35).ignoresSafeArea()
            ViewThatFits(in: .vertical) { page; ScrollView { page } }
                .frame(maxWidth: largeur).background(nuit.opacity(0.9), in: Galet(r: 28)).padding(18) }
    }
}
private struct Titre: View {
    @ObservedObject var s: Session; @State private var aEffacer: Partie?
    var body: some View {
        ZStack(alignment: .leading) {
            LinearGradient(colors: [nuit.opacity(0.86), nuit.opacity(0.35), .clear], startPoint: .leading, endPoint: .trailing).ignoresSafeArea().allowsHitTesting(false)
            ScrollView { VStack(alignment: .leading, spacing: 16) {
                Text("Voilebrume").font(titreP(68)).minimumScaleFactor(0.6).lineLimit(1)
                Text("Un vaste pays de forêts, de crêtes et de grottes, dont les phares se sont endormis. Récolte, bâtis, défends-toi et ravive-les.").font(texteP(17)).lineSpacing(4).frame(maxWidth: 440, alignment: .leading)
                ForEach(s.parties.prefix(6)) { p in
                    HStack {
                        Button { s.lance(p) } label: { VStack(alignment: .leading, spacing: 2) { Text(p.nom); Text("\(p.phares.count) phare\(p.phares.count > 1 ? "s" : "") sur 5, \(Int(p.temps / 60)) min").font(texteP(13)).opacity(0.75) }.frame(width: 230, alignment: .leading) }.buttonStyle(Bouton(fort: false))
                        Button { aEffacer = p } label: { Image(systemName: "trash") }.buttonStyle(.plain).opacity(0.7).accessibilityLabel("Supprimer \(p.nom)")
                    }
                }
                HStack { Button("Nouveau monde") { s.ecran = .creation }.buttonStyle(Bouton()); Button("Réglages") { s.ecran = .reglages(false) }.buttonStyle(Bouton(fort: false)) }
                #if os(macOS)
                Avis(m: s.maj) { s.ecran = .reglages(false) }
                #endif
            }.padding(.vertical, 30) }.scrollBounceBehavior(.basedOnSize).defaultScrollAnchor(.center).padding(.leading, 56)
        }
        .confirmationDialog("Supprimer « \(aEffacer?.nom ?? "") » ? Ce monde sera perdu.", isPresented: Binding(get: { aEffacer != nil }, set: { if !$0 { aEffacer = nil } }), titleVisibility: .visible) { Button("Supprimer", role: .destructive) { if let p = aEffacer { s.efface(p) } } }
    }
}
private struct Creation: View {
    @ObservedObject var s: Session; @State private var nom = "Mon pays"; @State private var texte = ""
    private func part(_ m: Mode, _ h: Bool) { let n = nom.trimmingCharacters(in: .whitespaces), g = texte.trimmingCharacters(in: .whitespaces); s.lance(Partie(nom: n.isEmpty ? "Mon pays" : n, graine: g.isEmpty ? Int(UInt32.random(in: 0...UInt32.max)) : graine(g), mode: m, hostile: h)) }
    private func choix(_ t: String, _ d: String, fort: Bool = false, _ f: @escaping () -> Void) -> some View { Button(action: f) { VStack(alignment: .leading, spacing: 3) { Text(t); Text(d).font(texteP(14)).opacity(0.8) }.frame(maxWidth: .infinity, alignment: .leading) }.buttonStyle(Bouton(fort: fort)) }
    var body: some View {
        Text("Nouveau monde").font(titreP(30))
        champ("Nom", $nom, ""); champ("Graine du monde (facultatif)", $texte, "Au hasard")
        choix("Partir en voyage", "Récolte, façonne et défends-toi. Des menaces rôdent dans les grottes et la nuit.", fort: true) { part(.voyage, true) }
        choix("Voyage paisible", "La même aventure, sans menaces.") { part(.voyage, false) }
        choix("Atelier libre", "Toutes les matières et tous les objets, sans limite.") { part(.atelier, false) }
        Button("Retour") { s.ecran = .titre }.buttonStyle(Bouton(fort: false))
    }
    private func champ(_ t: String, _ v: Binding<String>, _ p: String) -> some View { VStack(alignment: .leading, spacing: 5) { Text(t).font(texteP(14)); TextField(p, text: v).textFieldStyle(.plain).font(texteP(17)).padding(10).background(creme.opacity(0.12), in: Galet(r: 12)) } }
}
private struct Chargement: View {
    let a: Double
    var body: some View { ZStack { nuit.ignoresSafeArea(); VStack(spacing: 18) { Text("Le pays s’éveille").font(titreP(30)); Capsule().fill(creme.opacity(0.18)).frame(width: 240, height: 6).overlay(alignment: .leading) { Capsule().fill(abricot).frame(width: 240 * a) } } } }
}

/// Matière ou objet, présenté comme une perle.
struct Perle: View {
    @ObservedObject var s: Session; let id: Int, n: Int; var taille: CGFloat = 46, choisie = false
    private var symbole: String { switch id { case O.dia1, O.dia2, O.dia3: "tuningfork"; case O.lame1, O.lame2, O.lame3: "laurel.leading"; case O.pique, O.pique2: "moon.stars.fill"; case O.maillet1, O.maillet2: "bell.fill"; case O.harpe1, O.harpe2: "music.quarternote.3"; case O.ecu: "shield.lefthalf.filled"; case O.mante1, O.mante2, O.mante3: "wind"; case O.capuchon: "light.beacon.max.fill"; case O.guetres: "shoeprints.fill"; case O.fronde: "smallcircle.filled.circle"; case O.fruit: "leaf.fill"; case O.refuge: "house.fill"; default: "road.lanes" } }
    var body: some View {
        ZStack {
            Circle().fill(nuit.opacity(id == 0 ? 0.4 : 0.85))
            if let o = OBJETS[id] { Image(systemName: symbole).font(.system(size: taille * 0.46, weight: .semibold)).foregroundStyle(Color(cgColor: CGColor(srgbRed: CGFloat(o.couleur >> 16 & 255) / 255, green: CGFloat(o.couleur >> 8 & 255) / 255, blue: CGFloat(o.couleur & 255) / 255, alpha: 1))) }
            else if id > 0, let i = s.icone(id) { Image(decorative: i, scale: 1).resizable().clipShape(Circle()).padding(2) }
            Circle().strokeBorder(choisie ? menthe : creme.opacity(0.35), lineWidth: choisie ? 3 : 1.5)
        }
        .frame(width: taille, height: taille)
        .overlay(alignment: .bottomTrailing) { if id > 0 && n < 999 && n > (OBJETS[id] == nil ? 0 : 1) { Text("\(n)").font(texteP(12, gras: true)).padding(.horizontal, 5).background(nuit, in: Capsule()).offset(x: 4, y: 2) } }
        .accessibilityLabel(id == 0 ? "Vide" : "\(nomDe(id)), \(n)")
    }
}
private struct Tableau: View {
    @ObservedObject var s: Session
    var body: some View {
        let t = s.tableau
        ZStack {
            ZStack { Circle().fill(creme).frame(width: 4, height: 4); Circle().trim(from: 0, to: t.progres).stroke(menthe, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).frame(width: 30, height: 30) }.shadow(radius: 2).allowsHitTesting(false)
            VStack(spacing: 8) {
                Boussole(r: s.reperes).frame(width: 380, height: 44).allowsHitTesting(false)
                Text(t.objectif).font(texteP(15)).padding(.horizontal, 14).padding(.vertical, 5).background(nuit.opacity(0.5), in: Capsule()).allowsHitTesting(false)
                if let a = s.annonce { VStack(spacing: 3) { Text(a.titre).font(titreP(23)); if !a.detail.isEmpty { Text(a.detail).font(texteP(15)).multilineTextAlignment(.center) } }.padding(.horizontal, 24).padding(.vertical, 12).background(nuit.opacity(0.72), in: Galet()).frame(maxWidth: 480).transition(.opacity.combined(with: .offset(y: -8))).allowsHitTesting(false) }
                Spacer()
                if !t.invite.isEmpty {
                    Button { s.interagit() } label: { HStack(spacing: 8) {
                        #if os(macOS)
                        Text("F").font(texteP(14, gras: true)).padding(.horizontal, 7).background(creme.opacity(0.25), in: RoundedRectangle(cornerRadius: 5))
                        #endif
                        Text(t.invite) } }.buttonStyle(Bouton(fort: false))
                }
                if !t.actif.isEmpty { Text(t.actif).font(texteP(13, gras: true)).padding(.horizontal, 11).padding(.vertical, 3).background(nuit.opacity(0.5), in: Capsule()).allowsHitTesting(false) }
                HStack(spacing: 7) { ForEach(Array(t.ceinture.enumerated()), id: \.offset) { i, b in Perle(s: s, id: b, n: t.nombres[i], choisie: i == t.choix).scaleEffect(i == t.choix ? 1.14 : 1).onTapGesture { s.choisis(i) }.overlay(alignment: .top) { Text("\(i + 1)").font(texteP(10, gras: true)).shadow(color: .black.opacity(0.6), radius: 2).offset(y: -14).opacity(i == t.choix ? 1 : 0.65) } } }.padding(.bottom, 14)
            }.padding(.top, 10)
            VStack { Spacer(); HStack { VStack(alignment: .leading, spacing: 6) { if !t.libre { HStack(spacing: 8) { jauge("flame.fill", t.flamme, t.flamme <= 30 ? .red : abricot); if t.rang > 0 { Text("rang \(t.rang)").font(texteP(13, gras: true)).foregroundStyle(abricot).shadow(color: .black.opacity(0.5), radius: 2) } } }; jauge("sparkle", t.eclats, menthe) }; Spacer() } }.padding(20).allowsHitTesting(false)
            if !t.mesures.isEmpty { VStack { HStack { Text(t.mesures).font(.system(size: 12, design: .monospaced)).padding(8).background(.black.opacity(0.4)); Spacer() }; Spacer() }.padding(12).allowsHitTesting(false) }
            if s.reglages.carte { VStack { HStack { Spacer(); MiniCarte(s: s) }; Spacer() }.padding(16).padding(.top, haut).allowsHitTesting(false) }
            #if os(macOS)
            if s.reglages.touches { VStack { Spacer(); HStack { Spacer(); Touches() } }.padding(18).allowsHitTesting(false) }
            #endif
            #if os(iOS)
            Tactile(s: s)
            #endif
        }
    }
    #if os(iOS)
    private let haut: CGFloat = 58
    #else
    private let haut: CGFloat = 0
    #endif
    private func jauge(_ i: String, _ v: Int, _ c: Color) -> some View { HStack(spacing: 7) { Image(systemName: i).foregroundStyle(c).font(.system(size: 21)).frame(width: 26); Text("\(v)").font(texteP(20, gras: true)).contentTransition(.numericText()) }.shadow(color: .black.opacity(0.5), radius: 2) }
}
/// Carte ronde centrée sur le joueur, le nord en haut ; les phares hors champ restent visibles sur le bord.
private struct MiniCarte: View {
    @ObservedObject var s: Session
    var body: some View {
        let t = s.tableau, d: CGFloat = 150, e = d / 104, c = s.carteCentre, cote = CGFloat(Carte.cote) * e
        VStack(spacing: 5) {
            ZStack {
                Circle().fill(nuit.opacity(0.7))
                if let i = s.carte { Image(decorative: i, scale: 1).resizable().interpolation(.medium).frame(width: cote, height: cote).offset(x: -CGFloat(t.px - Double(c.x)) * e, y: -CGFloat(t.pz - Double(c.z)) * e) }
            }
            .frame(width: d, height: d).clipShape(Circle())
            .overlay {
                ForEach(s.jeu.phares.filter { $0.n >= 0 }, id: \.n) { p in
                    let x = CGFloat(Double(p.x) + 0.5 - t.px) * e, y = CGFloat(Double(p.z) + 0.5 - t.pz) * e, l = max(1, hypot(x, y)), k = min(1, (d / 2 - 5) / l), vif = s.jeu.partie.phares.contains(p.n)
                    Circle().fill(vif ? abricot : nuit).frame(width: 9, height: 9).overlay(Circle().strokeBorder(abricot, lineWidth: 2)).offset(x: x * k, y: y * k)
                }
                Image(systemName: "location.north.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(creme).shadow(color: .black.opacity(0.7), radius: 2).rotationEffect(.radians(-t.lacet))
                Circle().strokeBorder(creme.opacity(0.55), lineWidth: 2)
                Text("N").font(texteP(11, gras: true)).padding(.horizontal, 4).background(nuit, in: Capsule()).offset(y: -d / 2)
            }
            Text(t.lieu).font(texteP(12, gras: true)).padding(.horizontal, 9).padding(.vertical, 2).background(nuit.opacity(0.5), in: Capsule())
        }.accessibilityLabel("Mini-carte. \(t.lieu)")
    }
}
/// Rappel des touches utiles, dans le coin de l'écran.
private struct Touches: View {
    private let lignes = [("E", "Besace"), ("F", "Agir"), ("1–7", "Ceinture"), ("H", "Retour au phare"), ("M", "Carte"), ("K", "Masquer ce rappel"), ("Échap", "Pause")]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) { ForEach(lignes, id: \.0) { l in HStack(spacing: 7) {
            Text(l.0).font(texteP(11, gras: true)).frame(minWidth: 20).padding(.horizontal, 5).padding(.vertical, 1).background(creme.opacity(0.22), in: RoundedRectangle(cornerRadius: 5))
            Text(l.1).font(texteP(12)) } } }
        .padding(10).background(nuit.opacity(0.5), in: Galet(r: 14))
    }
}
private struct Boussole: View {
    let r: [Jeu.Repere]
    var body: some View {
        Canvas { g, t in
            var p = Path(); p.move(to: CGPoint(x: 0, y: 16)); p.addQuadCurve(to: CGPoint(x: t.width, y: 16), control: CGPoint(x: t.width / 2, y: -4)); g.stroke(p, with: .color(creme.opacity(0.55)), lineWidth: 1.5)
            for q in r {
                let u = q.ecart / 1.15, x = t.width * (0.5 + u * 0.5), y = 6 + u * u * 10
                if !q.vent { g.fill(Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10)), with: .color(q.vif ? abricot : nuit)); g.stroke(Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10)), with: .color(abricot), lineWidth: 2) }
                if !q.vif { g.draw(Text(q.vent ? "souffleur" : "\(q.distance) m").font(texteP(12)), at: CGPoint(x: x, y: y + 16)) }
            }
        }.shadow(color: .black.opacity(0.5), radius: 1.5)
    }
}
#if os(iOS)
/// Boutons du pouce droit ; le déplacement et le regard passent directement par la scène.
private struct Tactile: View {
    @ObservedObject var s: Session
    private func rond(_ i: String, _ t: CGFloat = 58, _ nom: String) -> some View { Image(systemName: i).font(.system(size: t * 0.4, weight: .semibold)).frame(width: t, height: t).background(nuit.opacity(0.5), in: Circle()).overlay(Circle().strokeBorder(creme.opacity(0.4), lineWidth: 1.5)).accessibilityLabel(nom) }
    private func tenu(_ i: String, _ t: CGFloat, _ nom: String, _ f: @escaping (Bool) -> Void) -> some View { rond(i, t, nom).gesture(DragGesture(minimumDistance: 0).onChanged { _ in f(true) }.onEnded { _ in f(false) }) }
    var body: some View {
        VStack { HStack { Spacer(); Button { s.sac() } label: { rond("bag.fill", 46, "Besace") }; Button { s.pause() } label: { rond("pause.fill", 46, "Pause") } }.buttonStyle(.plain); Spacer()
            HStack(alignment: .bottom, spacing: 14) { Spacer(); tenu("hand.raised.fill", 54, "Poser ou parer") { s.entrees.pose = $0 }; tenu("arrow.up", 72, "Sauter et planer") { s.entrees.marche.saut = $0 } } }.padding(20).padding(.bottom, 46)
    }
}
#endif
private struct Besace: View {
    @ObservedObject var s: Session
    /// Élément dont la fiche est affichée : celui que survole la souris, ou le dernier touché.
    @State private var vu: Int?
    var body: some View {
        let p = s.jeu.partie, c = p.contenu, id = vu ?? (p.actif != 0 ? p.actif : c.first)
        HStack { Text(titre).font(titreP(28)); if !p.libre { Text("Flamme de rang \(p.rang) · encore \(p.resteAvantRang) braises avant le suivant").font(texteP(13)).opacity(0.8) }; Spacer(); Button("Refermer") { s.joue() }.buttonStyle(Bouton()) }
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 24) { contenu(p, c).frame(width: 310); fiche(p, id).frame(width: 270); atelier(p).frame(width: 400) }
            // Fenêtre étroite : l'atelier sur lequel on vient d'agir passe en premier.
            VStack(alignment: .leading, spacing: 20) { if s.jeu.atelierOuvert != nil { atelier(p) }; contenu(p, c); fiche(p, id); if s.jeu.atelierOuvert == nil { atelier(p) } }
        }
    }
    private var titre: String {
        if s.jeu.malleOuverte != nil { return "Besace et malle" }
        if let a = s.jeu.atelierOuvert { return nomDe(a) }
        return "Besace"
    }
    private func survol(_ id: Int) -> some ViewModifier { Survol(vu: $vu, id: id) }
    private func entete(_ t: String, _ d: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) { Text(t).font(texteP(14, gras: true)).foregroundStyle(c); Text(d).font(texteP(12)).opacity(0.82).fixedSize(horizontal: false, vertical: true) }
    }
    private func cadre<V: View>(_ c: Color, @ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 8) { v() }.padding(11).frame(maxWidth: .infinity, alignment: .leading).background(c.opacity(0.1), in: Galet(r: 14))
    }
    private func rayon(_ titre: String, _ ids: [Int], _ p: Partie) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(titre).font(texteP(12, gras: true)).foregroundStyle(abricot)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 50))], spacing: 8) { ForEach(ids, id: \.self) { b in
                Button { vu = b; if s.jeu.malleOuverte != nil { s.range(b) } else { s.equipe(b) } } label: { Perle(s: s, id: b, n: p.nb(b), choisie: p.ceinture.contains(b) || p.habits.contains(b)) }.buttonStyle(.plain).modifier(survol(b))
            } }
        }
    }
    /// En main : les sept perles de la ceinture, numérotées comme leurs touches.
    private func ceinture(_ p: Partie) -> some View {
        let plein: Bool = p.actif != 0
        return cadre(menthe) {
            entete("En main · la ceinture", "Sept perles, touches 1 à 7. Elle ne range rien : elle garde sous la main ce qui est dans ta besace.", menthe)
            HStack(spacing: 5) { ForEach(0..<7, id: \.self) { i in
                Button { s.perle(i); if p.ceinture[i] != 0 { vu = p.ceinture[i] } } label: { VStack(spacing: 2) { Perle(s: s, id: p.ceinture[i], n: p.nb(p.ceinture[i]), taille: 38, choisie: i == p.choix); Text("\(i + 1)").font(texteP(11, gras: true)).opacity(i == p.choix ? 1 : 0.6) } }.buttonStyle(.plain)
            } }
            HStack(spacing: 8) {
                Text(plein ? "Perle \(p.choix + 1) : \(nomDe(p.actif))" : "Perle \(p.choix + 1) : libre").font(texteP(12))
                Spacer(minLength: 0)
                if plein { Button("La libérer") { s.liberePerle() }.buttonStyle(.plain).font(texteP(12, gras: true)).foregroundStyle(abricot) }
            }
        }
    }
    /// Sur soi : trois places, chacune avec son effet.
    private func tenue(_ p: Partie) -> some View {
        let h: [Int] = p.habits
        return cadre(abricot) {
            entete("Sur toi · la tenue", "Trois places. Ce que tu portes agit tout seul, sans occuper de perle.", abricot)
            ForEach(0..<3, id: \.self) { k in
                Button { if h[k] != 0 { vu = h[k]; s.equipe(h[k]) } } label: { HStack(spacing: 9) {
                    Perle(s: s, id: h[k], n: 1, taille: 34)
                    VStack(alignment: .leading, spacing: 0) { Text(PLACES[k]).font(texteP(11, gras: true)).opacity(0.7); Text(h[k] == 0 ? "Rien" : nomDe(h[k])).font(texteP(13, gras: true)) }
                    Spacer(minLength: 0)
                    Text(effet(h[k], k)).font(texteP(11)).opacity(0.85).multilineTextAlignment(.trailing)
                } }.buttonStyle(.plain).accessibilityHint(h[k] == 0 ? "" : "Ôter")
            }
        }
    }
    private func effet(_ id: Int, _ k: Int) -> String {
        if id == 0 { return k == 0 ? "à porter : capuchon de veille" : k == 1 ? "à porter : une mante" : "à porter : guêtres de mousse" }
        if id == O.capuchon { return "ravive la flamme" }
        if id == O.guetres { return "pas 15 % plus vif" }
        return "amortit \(Int(OBJETS[id]?.force ?? 0)) % des coups"
    }
    private func contenu(_ p: Partie, _ c: [Int]) -> some View {
        let habits: [Int] = c.filter { PLACE[$0] != nil }
        let armes: [Int] = c.filter { (b: Int) -> Bool in guard let o = OBJETS[b] else { return false }; return o.genre != .fruit && o.genre != .plan && o.genre != .mante }
        let objets: [Int] = c.filter { (b: Int) -> Bool in guard let o = OBJETS[b] else { return false }; return o.genre == .fruit || o.genre == .plan }
        let matieres: [Int] = c.filter { OBJETS[$0] == nil }
        let aide: String = s.jeu.malleOuverte != nil ? "Clique un élément pour le ranger dans la malle." : c.isEmpty ? "Elle est vide. Creuse quelques blocs pour la remplir." : "Clique un élément pour le mettre dans la perle \(p.choix + 1), ou pour le porter si c’est une pièce de tenue. Cerclé de vert : déjà en main ou porté."
        return VStack(alignment: .leading, spacing: 12) {
            if s.jeu.malleOuverte != nil { malle(p) }
            ceinture(p)
            tenue(p)
            cadre(creme) {
                entete("Dans la besace", aide, creme)
                if !p.libre { mesure("Place", Double(p.charge) / Double(p.capacite), "\(p.charge) pièces sur \(p.capacite)") }
                if p.pleine { Text("Pleine : ce que tu creuses est perdu. Range des matières dans une malle de brume.").font(texteP(12, gras: true)).foregroundStyle(abricot).fixedSize(horizontal: false, vertical: true) }
                if !armes.isEmpty { rayon("Outils et armes", armes, p) }
                if !habits.isEmpty { rayon("Tenue", habits, p) }
                if !objets.isEmpty { rayon("Vivres et plans", objets, p) }
                if !matieres.isEmpty { rayon("Matières et pièces", matieres, p) }
            }
        }
    }
    /// Ce que garde la malle ouverte : un clic reprend l'élément dans la besace.
    private func malle(_ p: Partie) -> some View {
        let c = s.jeu.contenuMalle, n: Int = s.jeu.chargeMalle
        return cadre(menthe) {
            entete("Malle de brume", c.isEmpty ? "Elle est vide. Clique un élément de ta besace pour l’y ranger." : "Clique un élément pour le reprendre dans ta besace.", menthe)
            mesure("Place", Double(n) / Double(Partie.capaciteMalle), "\(n) pièces sur \(Partie.capaciteMalle)")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 50))], spacing: 8) { ForEach(c.map { $0.id }, id: \.self) { b in
                Button { vu = b; s.reprend(b) } label: { Perle(s: s, id: b, n: c.first { $0.id == b }?.n ?? 0) }.buttonStyle(.plain).modifier(survol(b)).accessibilityHint("Reprendre dans la besace")
            } }
        }
    }
    @ViewBuilder private func fiche(_ p: Partie, _ id: Int?) -> some View {
        if let id, id != 0 {
            let f = Coeur.fiche(id), o = OBJETS[id], m = o == nil ? MATIERES[id] : nil, r = recette(id), u = usages(id)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 12) { Perle(s: s, id: id, n: p.nb(id), taille: 62); VStack(alignment: .leading, spacing: 2) { Text(nomDe(id)).font(titreP(21)); Text(f.genre).font(texteP(13, gras: true)).foregroundStyle(abricot) } }
                Text(f.role).font(texteP(15)).fixedSize(horizontal: false, vertical: true)
                if let o, [.lame, .pique, .maillet, .harpe, .fronde].contains(o.genre) {
                    mesure("Force", o.force / 30, "\(Int(o.force))")
                    if o.portee < 10 { mesure("Allonge", o.portee / 6, String(format: "%.1f m", o.portee)) }
                    mesure("Cadence", min(1, 0.36 / o.cadence), String(format: "%.1f par seconde", 1 / o.cadence))
                }
                if let o, o.genre == .mante { mesure("Protection", o.force / 60, "\(Int(o.force)) % des coups amortis") }
                if let o, o.genre == .diapason { mesure("Vitesse de creusage", o.vitesse / 5, "× \(String(format: "%.1f", o.vitesse))") }
                if let m {
                    if m.durete.isFinite { mesure("Dureté", min(1, m.durete / 2.4), String(format: "%.1f s à mains nues", m.durete * (m.son == .pierre ? 1.6 : 1))) }
                    if m.lueur > 0 { mesure("Lumière", Double(m.lueur) / 10, "\(m.lueur) sur 10") }
                    if m.palier > 0 { ligne("Outil requis", m.palier == 1 ? "Diapason de roche" : "Diapason de cuivre") }
                }
                ligne("Où le trouver", f.origine)
                if let r { ligne("Se façonne avec", r.cout.map { "\($0.1) \(nomDe($0.0).lowercased())" }.joined(separator: ", ")) }
                if !u.isEmpty { ligne("Sert à façonner", u.map { nomDe($0) }.joined(separator: ", ")) }
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(creme.opacity(0.08), in: Galet(r: 18))
        }
    }
    private func ligne(_ t: String, _ d: String) -> some View { VStack(alignment: .leading, spacing: 1) { Text(t).font(texteP(12, gras: true)).foregroundStyle(menthe); Text(d).font(texteP(14)).fixedSize(horizontal: false, vertical: true) } }
    private func mesure(_ t: String, _ k: Double, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack { Text(t).font(texteP(12, gras: true)).foregroundStyle(menthe); Spacer(); Text(v).font(texteP(12)) }
            Capsule().fill(creme.opacity(0.16)).frame(height: 5).overlay(alignment: .leading) { GeometryReader { g in Capsule().fill(abricot).frame(width: g.size.width * min(1, max(0.04, k))) } }
        }.accessibilityElement(children: .ignore).accessibilityLabel("\(t) : \(v)")
    }
    /// Ce que coûte une recette : ce que l'on a sur ce qu'il faut.
    private func detail(_ r: Recette, _ p: Partie) -> String {
        r.cout.map { (c: (Int, Int)) -> String in "\(min(p.nb(c.0), 99))/\(c.1) \(nomDe(c.0).lowercased())" }.joined(separator: " · ")
    }
    /// Ce qui manque encore pour une recette, en clair.
    private func manque(_ r: Recette, _ p: Partie, _ pres: Bool) -> String {
        var m: [String] = r.cout.compactMap { (c: (Int, Int)) -> String? in p.nb(c.0) >= c.1 ? nil : "\(c.1 - p.nb(c.0)) \(nomDe(c.0).lowercased())" }
        if !pres { m.append("être près d’un \(nomDe(r.poste).lowercased())") }
        return m.isEmpty ? "" : "Il manque : " + m.joined(separator: ", ")
    }
    private func carte(_ r: Recette, _ p: Partie) -> some View {
        let pres: Bool = s.jeu.faisable(r), ok: Bool = p.libre || (p.possible(r) && pres), m: String = p.libre ? "" : manque(r, p, pres)
        return Button { vu = r.sortie; s.faconne(r) } label: { HStack(spacing: 9) {
            Perle(s: s, id: r.sortie, n: r.quantite, taille: 38)
            VStack(alignment: .leading, spacing: 1) {
                Text(nomDe(r.sortie)).font(texteP(14, gras: true))
                Text(detail(r, p)).font(texteP(12)).opacity(0.85)
                if !m.isEmpty { Text(m).font(texteP(11, gras: true)).foregroundStyle(abricot) }
            }
            Spacer(minLength: 0)
        }.padding(8).background(creme.opacity(ok ? 0.17 : 0.06), in: Galet(r: 14)).opacity(ok ? 1 : 0.78) }.buttonStyle(.plain).modifier(survol(r.sortie)).accessibilityHint(ok ? "Façonner" : m)
    }
    private func groupe(_ poste: Int, _ p: Partie) -> some View {
        let pres: Bool = poste == 0 || p.libre || s.jeu.postes.contains(poste)
        let toutes: [Recette] = RECETTES.filter { $0.poste == poste }
        let pretes: [Recette] = toutes.filter { p.possible($0) }, autres: [Recette] = toutes.filter { !p.possible($0) }
        let nom: String = poste == 0 ? "À mains nues" : "Avec l’" + nomDe(poste).lowercased()
        let etat: String = poste == 0 ? "partout, sans atelier" : pres ? "à portée : tu peux façonner" : "hors de portée : approche-toi à quatre blocs, ou façonnes-en un"
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) { Text(nom).font(texteP(14, gras: true)).foregroundStyle(pres ? menthe : abricot); Text(etat).font(texteP(12)).opacity(0.8) }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) { ForEach(pretes + autres) { r in carte(r, p) } }
        }
    }
    private func atelier(_ p: Partie) -> some View {
        // L'atelier sur lequel on vient d'agir passe en tête.
        let o: Int = s.jeu.atelierOuvert ?? 0
        let ordre: [Int] = o == 0 ? [0, B.etabli, B.atre] : [o] + [0, B.etabli, B.atre].filter { $0 != o }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Façonner").font(titreP(22))
            Text("En clair : ce que tu peux faire tout de suite. Estompé : ce qui manque est écrit dessous.").font(texteP(12)).opacity(0.8)
            ForEach(ordre, id: \.self) { k in groupe(k, p) }
        }
    }
}
/// Affiche la fiche de l'élément survolé (souris) ; au doigt, c'est le toucher qui la choisit.
private struct Survol: ViewModifier {
    @Binding var vu: Int?; let id: Int
    func body(content: Content) -> some View { content.onHover { if $0 { vu = id } } }
}
private struct Pause: View {
    @ObservedObject var s: Session
    #if os(macOS)
    private let aide = [("Z Q S D ou W A S D", "se déplacer"), ("Espace", "sauter, planer en restant appuyé, remonter dans l’eau"), ("Maj", "courir"), ("Clic gauche", "frapper, ou creuser en restant appuyé"), ("Clic droit ou R", "poser, parer ou utiliser l’objet"), ("Harpe", "maintenir le clic gauche pour tendre, relâcher pour tirer"), ("F", "raviver un phare, saluer une créature, dormir"), ("E", "besace et façonnage"), ("1 à 7, molette", "choisir une perle"), ("H", "rentrer au dernier phare"), ("M, K", "afficher ou masquer la carte, le rappel des touches"), ("F3", "mesures techniques")]
    #else
    private let aide = [("Pouce gauche", "se déplacer, pousser à fond pour courir"), ("Pouce droit", "regarder"), ("Toucher bref", "poser ou utiliser l’objet"), ("Toucher maintenu", "frapper ou creuser ; avec la harpe, tendre puis relâcher"), ("Flèche", "sauter, planer en restant appuyé")]
    #endif
    var body: some View {
        Text("Pause").font(titreP(30))
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 7) { ForEach(aide, id: \.0) { a in GridRow { Text(a.0).font(texteP(14, gras: true)).foregroundStyle(abricot); Text(a.1).font(texteP(15)) } } }
        Text("Une manette PlayStation, Xbox ou Switch fonctionne aussi.").font(texteP(14)).opacity(0.75)
        HStack { Button("Reprendre") { s.joue() }.buttonStyle(Bouton()); Button("Réglages") { s.ecran = .reglages(true) }.buttonStyle(Bouton(fort: false)) }
        Button("Sauver et quitter") { s.quitte() }.buttonStyle(Bouton(fort: false))
    }
}
private struct PageReglages: View {
    @ObservedObject var s: Session; let retour: Session.Ecran
    private func ligne(_ t: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ p: Double) -> some View { VStack(alignment: .leading, spacing: 2) { Text(t).font(texteP(15)); Slider(value: v, in: r, step: p).tint(abricot).labelsHidden().accessibilityLabel(t) } }
    var body: some View {
        Text("Réglages").font(titreP(30))
        ligne("Distance de vue", Binding(get: { Double(s.reglages.portee) }, set: { s.reglages.portee = Int($0) }), 4...14, 1); ligne("Netteté de l’image", $s.reglages.nettete, 0.5...1, 0.1); ligne("Sensibilité du regard", $s.reglages.sensibilite, 0.3...2.5, 0.1)
        ligne("Volume général", $s.reglages.volume, 0...1, 0.05); ligne("Musique", $s.reglages.musique, 0...1, 0.05)
        Group { Toggle("Halo lumineux et rayons", isOn: $s.reglages.halo); Toggle("Ombres portées", isOn: $s.reglages.ombres); Toggle("Mini-carte", isOn: $s.reglages.carte); Toggle("Rappel des touches", isOn: $s.reglages.touches); Toggle("Mesures techniques", isOn: $s.reglages.mesures) }.font(texteP(15)).tint(abricot)
        #if os(macOS)
        BlocMaj(m: s.maj)
        Button("Ouvrir le journal de fonctionnement") { Journal.attends(); NSWorkspace.shared.open(Journal.fichier) }.buttonStyle(Bouton(fort: false))
        #else
        ShareLink("Envoyer le journal de fonctionnement", item: Journal.fichier).buttonStyle(Bouton(fort: false))
        #endif
        Button("Retour") { s.ecran = retour }.buttonStyle(Bouton())
    }
}
#if os(macOS)
/// Sur l'écran titre : cherche une fois au lancement, et signale une nouvelle version.
private struct Avis: View {
    @ObservedObject var m: MiseAJour; let ouvre: () -> Void
    var body: some View {
        Group { if case let .disponible(nom) = m.etat { Button("Mise à jour disponible : \(nom)", action: ouvre).buttonStyle(Bouton(fort: false)) } else { Text("Version \(MiseAJour.version)").font(texteP(12)).opacity(0.7) } }
            .task { if m.etat == .repos { await m.cherche(); if case .echec = m.etat { m.etat = .repos } } }
    }
}
/// Version installée et bouton de mise à jour.
private struct BlocMaj: View {
    @ObservedObject var m: MiseAJour
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Version \(MiseAJour.version)").font(texteP(14, gras: true)).foregroundStyle(abricot)
            switch m.etat {
            case .repos: Button("Chercher une mise à jour") { Task { await m.cherche() } }.buttonStyle(Bouton(fort: false))
            case .cherche: Text("Recherche en cours…").font(texteP(14))
            case .aJour: Text("Tu as la dernière version.").font(texteP(14))
            case let .disponible(nom): Text("Nouvelle version : \(nom). Tes mondes sont conservés.").font(texteP(14)).fixedSize(horizontal: false, vertical: true); Button("Installer la mise à jour") { Task { await m.installe() } }.buttonStyle(Bouton())
            case .telecharge: Text("Téléchargement et vérification…").font(texteP(14))
            case .prete: Text("Mise à jour installée.").font(texteP(14)); Button("Relancer Voilebrume") { m.relance() }.buttonStyle(Bouton())
            case let .echec(t): Text(t).font(texteP(14)).fixedSize(horizontal: false, vertical: true); Button("Réessayer") { Task { await m.cherche() } }.buttonStyle(Bouton(fort: false))
            }
        }
    }
}
#endif
