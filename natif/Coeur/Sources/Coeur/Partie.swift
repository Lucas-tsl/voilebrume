import Foundation

public enum Mode: String, Codable, Sendable { case voyage, atelier }
/// Tout ce qui est enregistré d'une partie.
public struct Partie: Codable, Identifiable {
    public struct Pose: Codable { var x: Double, y: Double, z: Double, lacet: Double, tangage: Double }
    public var id = UUID(), nom: String, graine: Int, mode: Mode, hostile: Bool
    public var creee = Date(), jouee = Date(), temps = 0.0, heure = 0.07, joueur: Pose?
    public var sac: [Int: Int] = [:], ceinture: [Int], choix = 0, eclats = 0, phares: [Int] = [], modifs: Modifs = [:]
    public var flamme = 100.0, nid: [Double]?, vaincus = 0
    /// Braises gagnées en chemin, et contenu des malles par position. Absents des anciennes sauvegardes.
    public var braises: Int?, malles: [String: [Int: Int]]?
    /// Avancement de chaque culture vers son prochain stade, de 0 à 1, par position. Absent des anciennes sauvegardes.
    public var cultures: [String: Double]?
    /// Chaque rang demande vingt braises de plus que le précédent.
    public var rang: Int { var r = 0; let b = braises ?? 0; while Partie.seuil(r + 1) <= b { r += 1 }; return r }
    public static func seuil(_ rang: Int) -> Int { 10 * rang * (rang + 1) }
    /// Braises qui manquent avant le rang suivant.
    public var resteAvantRang: Int { Partie.seuil(rang + 1) - (braises ?? 0) }
    /// Ce que l'on porte sur soi, par place. Absent des anciennes sauvegardes : la meilleure mante possédée est alors sur les épaules.
    public var tenue: [Int]?
    public var habits: [Int] {
        if let t = tenue, t.count == 3 { return t.map { $0 != 0 && (sac[$0] ?? 0) > 0 ? $0 : 0 } }
        return [0, [O.mante3, O.mante2, O.mante1].first { (sac[$0] ?? 0) > 0 } ?? 0, 0]
    }
    /// Revêt un élément de tenue, ou l'ôte s'il est déjà porté.
    public mutating func revet(_ id: Int) { guard let k = PLACE[id], nb(id) > 0 else { return }; var h = habits; h[k] = h[k] == id ? 0 : id; tenue = h }
    /// Part des coups qu'amortit la mante portée.
    public var protection: Double { (OBJETS[habits[1]]?.force ?? 0) / 100 }
    /// La besace porte 160 pièces, et 20 de plus par rang de flamme. Les éclats de lueur ne pèsent rien.
    public var capacite: Int { 160 + rang * 20 }
    public var charge: Int { sac.values.reduce(0, +) }
    public var pleine: Bool { !libre && charge >= capacite }
    public static let capaciteMalle = 120
    /// La flamme grandit de six points par rang.
    public var flammeMax: Double { 100 + Double(rang) * 6 }
    public init(nom: String, graine: Int, mode: Mode, hostile: Bool) {
        self.nom = nom; self.graine = graine; self.mode = mode; self.hostile = hostile
        ceinture = mode == .atelier ? [102, 1, 15, 16, 22, 11, 17] : Array(repeating: 0, count: 7)
    }
    // --- règles d'inventaire
    public var libre: Bool { mode == .atelier }
    public var actif: Int { ceinture[choix] }
    public func nb(_ b: Int) -> Int { libre ? 999 : sac[b] ?? 0 }
    public mutating func ajoute(_ b: Int, _ n: Int = 1) {
        if b == B.eclat { eclats += n; return }
        if libre { return }
        sac[b, default: 0] += n
        if !ceinture.contains(b), PLACE[b] == nil, let i = ceinture.firstIndex(of: 0) { ceinture[i] = b }
        // Une pièce de tenue se porte d'elle-même si sa place est libre.
        if let k = PLACE[b], habits[k] == 0 { var h = habits; h[k] = b; tenue = h }
    }
    @discardableResult public mutating func retire(_ b: Int, _ n: Int = 1) -> Bool {
        if libre { return true }
        guard nb(b) >= n else { return false }
        sac[b]! -= n
        if sac[b] == 0 { sac[b] = nil; if let i = ceinture.firstIndex(of: b) { ceinture[i] = 0 } }
        return true
    }
    /// Meilleur diapason possédé : il sert dès qu'on creuse, même rangé.
    public var diapason: (palier: Int, vitesse: Double) {
        var r = (0, 1.0); for (id, o) in OBJETS where o.genre == .diapason && nb(id) > 0 && o.palier > r.0 { r = (o.palier, o.vitesse) }; return r
    }
    public func possible(_ r: Recette) -> Bool { r.cout.allSatisfy { nb($0.0) >= $0.1 } }
    @discardableResult public mutating func faconne(_ r: Recette) -> Bool {
        guard possible(r) else { return false }
        for (b, n) in r.cout { retire(b, n) }
        ajoute(r.sortie, r.quantite); return true
    }
    /// Place une matière dans la perle choisie ; échange si elle est déjà à la ceinture.
    public mutating func equipe(_ b: Int) { if PLACE[b] != nil { revet(b); return }; if let j = ceinture.firstIndex(of: b) { ceinture[j] = ceinture[choix] }; ceinture[choix] = b }
    public var contenu: [Int] { (OBJETS.keys.sorted() + (1..<NB).filter { MATIERES[$0].posable }).filter { libre || nb($0) > 0 } }
}

/// Un fichier par partie, écrit en une fois pour ne jamais laisser une sauvegarde à moitié faite.
public struct Coffre: Sendable {
    public let dossier: URL
    public init(_ d: URL? = nil) throws {
        dossier = try d ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("Voilebrume/parties")
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
    }
    private func f(_ id: UUID) -> URL { dossier.appendingPathComponent("\(id.uuidString).json") }
    public func garde(_ p: Partie) throws { try JSONEncoder().encode(p).write(to: f(p.id), options: .atomic) }
    public func efface(_ id: UUID) throws { try FileManager.default.removeItem(at: f(id)) }
    public func liste() -> [Partie] {
        ((try? FileManager.default.contentsOfDirectory(at: dossier, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(Partie.self, from: Data(contentsOf: $0)) }.sorted { $0.jouee > $1.jouee }
    }
}
