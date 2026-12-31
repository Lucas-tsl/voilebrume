#if os(macOS)
import AppKit
import CryptoKit

/// Mise à jour sur place : lit la dernière version publiée sur GitHub, la vérifie, puis remplace l'application.
/// Aucun mot de passe ni jeton : le dépôt est public. Les mondes, rangés ailleurs, ne sont pas touchés.
@MainActor final class MiseAJour: ObservableObject {
    enum Etat: Equatable { case repos, cherche, aJour, disponible(String), telecharge, prete, echec(String) }
    struct Erreur: LocalizedError { let errorDescription: String?; init(_ t: String) { errorDescription = t } }
    private struct Version: Decodable { let tag_name: String, name: String?, assets: [Piece]; struct Piece: Decodable { let name: String, browser_download_url: URL, digest: String? } }
    nonisolated static let depot = "Lucas-tsl/voilebrume"
    nonisolated static var numero: Int { Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "") ?? 0 }
    nonisolated static var version: String { "\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?") (\(numero))" }
    @Published var etat = Etat.repos
    private var trouvee: (url: URL, empreinte: String)?

    func cherche() async {
        etat = .cherche
        do {
            var r = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.depot)/releases/latest")!); r.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept"); r.cachePolicy = .reloadIgnoringLocalCacheData
            let (d, rep) = try await URLSession.shared.data(for: r), code = (rep as? HTTPURLResponse)?.statusCode ?? 0
            if code == 404 { throw Erreur("Aucune version n’est encore publiée.") }
            guard code == 200 else { throw Erreur("GitHub a répondu \(code). Réessaie dans quelques minutes.") }
            let v = try JSONDecoder().decode(Version.self, from: d)
            guard let n = v.tag_name.split(separator: "-").last.flatMap({ Int($0) }), let f = v.assets.first(where: { $0.name == "Voilebrume-Mac.zip" }), let e = f.digest, e.hasPrefix("sha256:"), f.browser_download_url.scheme == "https", f.browser_download_url.host == "github.com"
            else { throw Erreur("La version publiée est incomplète.") }
            if n <= Self.numero { etat = .aJour; Journal.note("Mise à jour : déjà à jour (\(Self.numero))") }
            else { trouvee = (f.browser_download_url, String(e.dropFirst(7))); etat = .disponible(v.name ?? v.tag_name); Journal.note("Mise à jour : version \(n) disponible") }
        } catch { etat = .echec(error.localizedDescription); Journal.note("Mise à jour : recherche impossible, \(error.localizedDescription)") }
    }
    func installe() async {
        guard let t = trouvee else { return }; etat = .telecharge
        do {
            let (zip, _) = try await URLSession.shared.download(from: t.url), app = Bundle.main.bundleURL
            try await Task.detached { try Self.remplace(zip: zip, empreinte: t.empreinte, app: app) }.value
            etat = .prete; Journal.note("Mise à jour : installée, en attente de relance")
        } catch { etat = .echec(error.localizedDescription); Journal.note("Mise à jour : échec, \(error.localizedDescription)") }
    }
    func relance() {
        Journal.attends(); let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-n", Bundle.main.bundleURL.path]
        try? p.run(); NSApp.terminate(nil)
    }

    /// Vérifie l'archive puis échange l'application en une fois. Rien n'est remplacé si une vérification échoue.
    nonisolated static func remplace(zip: URL, empreinte: String, app: URL) throws {
        if app.path.contains("/AppTranslocation/") { throw Erreur("Déplace d’abord Voilebrume dans le dossier Applications, puis relance-la.") }
        let fm = FileManager.default
        let lue = try SHA256.hash(data: Data(contentsOf: zip, options: .mappedIfSafe)).map { String(format: "%02x", $0) }.joined()
        guard lue == empreinte.lowercased() else { throw Erreur("Le fichier téléchargé ne correspond pas à l’empreinte publiée. Rien n’a été modifié.") }
        let atelier = try fm.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? fm.removeItem(at: atelier) }
        func lance(_ outil: String, _ a: [String]) throws { let p = Process(); p.executableURL = URL(fileURLWithPath: outil); p.arguments = a; try p.run(); p.waitUntilExit(); if p.terminationStatus != 0 { throw Erreur("La nouvelle version n’a pas passé les vérifications. Rien n’a été modifié.") } }
        try lance("/usr/bin/ditto", ["-x", "-k", zip.path, atelier.path])
        let neuve = atelier.appendingPathComponent("Voilebrume.app")
        guard let id = Bundle(url: neuve)?.bundleIdentifier, id == Bundle.main.bundleIdentifier else { throw Erreur("L’archive ne contient pas Voilebrume. Rien n’a été modifié.") }
        try lance("/usr/bin/codesign", ["--verify", "--deep", "--strict", neuve.path])
        _ = try fm.replaceItemAt(app, withItemAt: neuve)
    }
}
#endif
