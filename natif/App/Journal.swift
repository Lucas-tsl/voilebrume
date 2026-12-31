import Foundation

/// Journal de fonctionnement, écrit dans un fichier que l'on peut ouvrir depuis les réglages.
enum Journal {
    static let fichier: URL = {
        let d = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/Voilebrume")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); return d.appendingPathComponent("voilebrume.log")
    }()
    private static let file = DispatchQueue(label: "voilebrume.journal")
    static func note(_ texte: String) {
        let quand = Date(); print(texte)
        file.async {
            let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]; f.timeZone = .current
            guard let d = "\(f.string(from: quand))  \(texte)\n".data(using: .utf8) else { return }
            // Au-delà d'un mégaoctet, l'ancien journal est gardé à côté et un nouveau commence.
            if let t = (try? FileManager.default.attributesOfItem(atPath: fichier.path))?[.size] as? Int, t > 1_000_000 {
                let ancien = fichier.deletingLastPathComponent().appendingPathComponent("voilebrume.ancien.log")
                _ = try? FileManager.default.replaceItemAt(ancien, withItemAt: fichier)
            }
            if let h = try? FileHandle(forWritingTo: fichier) { defer { try? h.close() }; _ = try? h.seekToEnd(); try? h.write(contentsOf: d) } else { try? d.write(to: fichier) }
        }
    }
    static func attends() { file.sync {} }
}
