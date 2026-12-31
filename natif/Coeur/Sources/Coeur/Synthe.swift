import Foundation

/// Synthétiseur du jeu : aucun fichier audio. `rend` s'appelle depuis le fil audio, le reste depuis le fil principal.
public final class Synthe: @unchecked Sendable {
    enum Onde { case sinus, triangle, scie, souffle }
    private struct Voix { var onde: Onde, f: Float, vers: Float, debut: Int, duree: Float, vol: Float, att: Float, q: Float, echo: Bool, musique: Bool, phase: Float = 0, b1: Float = 0, b2: Float = 0 }
    private let verrou = NSLock(), sr: Float
    private var voix: [Voix] = [], attente: [Voix] = [], temps = 0, graine: UInt32 = 0x1234567, pas = 0, prochaine = 0
    private var ventV: Float = 0, ventF: Float = 300, resoV: Float = 0, resoF: Float = 140, phaseR: Float = 0, bv1: Float = 0, bv2: Float = 0
    // Réverbération : quatre peignes croisés.
    private var peignes: [[Float]], tetes = [0, 0, 0, 0], amorti: [Float] = [0, 0, 0, 0]
    // Réglages écrits par le fil principal sous verrou.
    private var cible = (vent: Float(0), reso: Float(0), couches: 0, nuit: false, volume: Float(0.8), musique: Float(0.6))
    public init(frequence: Double) { sr = Float(frequence); peignes = [1557, 1617, 1491, 1422].map { Array(repeating: 0, count: Int(Float($0) * Float(frequence) / 22050)) }; prochaine = Int(sr) }

    private func alea01() -> Float { graine ^= graine << 13; graine ^= graine >> 17; graine ^= graine << 5; return Float(graine) / Float(UInt32.max) }
    private func note(_ f: Float, _ t: Float, _ d: Float, _ v: Float, _ o: Onde, att: Float = 0.01, vers: Float? = nil, q: Float = 1, echo: Bool = false) -> Voix {
        Voix(onde: o, f: f, vers: vers ?? f, debut: Int(t * sr), duree: d, vol: v, att: att, q: q, echo: echo, musique: false)
    }
    private func joue(_ v: [Voix]) { verrou.lock(); attente += v; verrou.unlock() }

    public func regle(vent: Double, reso: Double, couches: Int, nuit: Bool, volume: Double, musique: Double) {
        verrou.lock(); cible = (Float(vent), Float(reso), couches, nuit, Float(volume), Float(musique)); verrou.unlock()
    }
    public func matiere(_ s: Son, _ quoi: String) {
        let v: Float = quoi == "pas" ? 0.13 : 0.4, d: Float = quoi == "casse" ? 0.28 : 0.12, r = Float.random(in: 0.9...1.1)
        switch s {
        case .mou: joue([note(420 * r, 0, d, v, .souffle, vers: 200, q: 1.2)])
        case .sable: joue([note(2600 * r, 0, d * 1.3, v * 0.8, .souffle, vers: 1100, q: 0.8)])
        case .pierre: joue([note(900 * r, 0, d, v, .souffle, vers: 400, q: 2), note(170 * r, 0, d, v * 0.6, .sinus, att: 0.003, vers: 80)])
        case .bois: joue([note(310 * r, 0, d, v * 0.7, .triangle, att: 0.003, vers: 190), note(700, 0, d * 0.5, v * 0.5, .souffle, q: 3)])
        case .cristal: joue([1, 1.51, 2.27].map { note(880 * $0 * r, 0, d * 3, v * 0.22 / $0, .sinus, att: 0.003) })
        }
    }
    public func un(_ e: Effet, _ f: Double) {
        let g = Float(f), r = Float.random(in: 0...1)
        func suite(_ n: [Float], _ ecart: Float, _ d: Float, _ v: Float, _ o: Onde, echo: Bool = false) -> [Voix] { n.enumerated().map { note($1, Float($0) * ecart, d, v * g, o, echo: echo) } }
        switch e {
        case .saut: joue([note(500, 0, 0.15, 0.1, .souffle, vers: 900)])
        case .atterrit: joue([note(300, 0, 0.2, 0.3, .souffle, vers: 120)])
        case .plonge: joue([note(1400, 0, 0.5, 0.4, .souffle, vers: 260, q: 0.8), note(420, 0.05, 0.3, 0.12, .sinus, vers: 130)])
        case .souffleur: joue([note(300, 0, 1.4, 0.8, .souffle, vers: 2200, q: 1.5), note(130, 0, 1, 0.2, .sinus, att: 0.02, vers: 520)])
        case .eclat: joue(suite([784, 1175, 1568], 0.07, 0.7, 0.13, .sinus, echo: true))
        case .refus: joue([note(200, 0, 0.25, 0.15, .triangle, vers: 150)])
        case .facon: joue(suite([330, 440, 660], 0.05, 0.25, 0.13, .triangle))
        case .elan: joue([note(700 + r * 200, 0, 0.18, 0.2, .souffle, vers: 1700, q: 1.4)])
        case .coup: joue([note(500, 0, 0.12, 0.45, .souffle, vers: 180), note(150 + r * 30, 0, 0.16, 0.25, .triangle, att: 0.002, vers: 70)])
        case .blesse: joue([note(220, 0, 0.35, 0.22, .triangle, att: 0.005, vers: 90), note(400, 0, 0.25, 0.3, .souffle, vers: 150)])
        case .pare: joue(suite([1320, 1980, 2650], 0.01, 0.5, 0.09, .sinus, echo: true))
        case .parfait: joue(suite([1568, 2093, 2637, 3136], 0.035, 0.9, 0.1, .sinus, echo: true) + [note(2400, 0, 0.12, 0.25, .souffle, vers: 5000, q: 2)])
        case .cloche: joue([note(98, 0, 1.6, 0.4, .sinus, att: 0.002, echo: true), note(147 + r * 4, 0, 1.3, 0.22, .sinus, att: 0.002, echo: true), note(261, 0, 0.9, 0.12, .triangle, att: 0.002, echo: true), note(392, 0, 0.6, 0.07, .sinus, echo: true), note(700, 0, 0.22, 0.6, .souffle, vers: 90, q: 1.2)])
        case .rafale: joue([note(500, 0, 0.32, 0.5, .souffle, vers: 3200, q: 1.3), note(1900, 0.1, 0.3, 0.25, .souffle, vers: 500, q: 1.5)] + suite([880, 1320], 0.06, 0.4, 0.07, .sinus, echo: true))
        case .harpe: joue(suite([587, 880, 1175, 1760], 0.022, 0.8, 0.11, .triangle, echo: true) + [note(1500, 0, 0.2, 0.3 * g, .souffle, vers: 3800, q: 2)])
        case .tend: joue([note(294, 0, 0.9, 0.07, .sinus, att: 0.2, vers: 587), note(440, 0, 0.9, 0.04, .triangle, att: 0.3, vers: 880)])
        case .ramasse: joue([note(660 + r * 120, 0, 0.09, 0.07, .sinus, vers: 990)])
        case .crepuscule: joue([147, 139, 110].enumerated().map { note($1, Float($0) * 0.5, 2.6, 0.1, .triangle, att: 0.3, echo: true) } + [note(300, 0, 2.5, 0.25, .souffle, att: 0.8, vers: 140, q: 1.5)])
        case .aube: joue(suite([294, 440, 587, 740, 880], 0.16, 1.8, 0.09, .sinus, echo: true))
        case .alerte: joue([note(180, 0, 0.5, 0.16 * g, .scie, att: 0.06, vers: 320, echo: true), note(260, 0.1, 0.4, 0.1 * g, .triangle, vers: 140)])
        case .crache: joue([note(500, 0, 0.25, 0.4 * g, .souffle, vers: 1800, q: 2)])
        case .impact: joue([note(1200, 0, 0.15, 0.35 * g, .souffle, vers: 300, q: 2)])
        case .bele: joue([note(540, 0, 0.5, 0.12, .triangle, att: 0.05, vers: 455), note(548, 0.03, 0.42, 0.045, .scie, att: 0.05, vers: 470)])
        case .meugle: joue([note(152, 0, 1.0, 0.15, .scie, att: 0.14, vers: 116), note(304, 0.06, 0.8, 0.05, .triangle, att: 0.1, vers: 232)])
        case .caquette: joue(suite([700, 770, 720, 930, 640], 0.085, 0.06, 0.12, .triangle))
        case .grogne: joue([note(112, 0, 0.17, 0.17, .scie, vers: 88), note(124, 0.2, 0.24, 0.17, .scie, vers: 82), note(700, 0.2, 0.2, 0.12, .souffle, vers: 400, q: 2)])
        case .aboie: joue([note(340, 0, 0.11, 0.2, .scie, vers: 250), note(350, 0.19, 0.13, 0.2, .scie, vers: 235), note(900, 0, 0.08, 0.15, .souffle, vers: 500, q: 2)])
        case .mange: joue(suite([260, 310, 390], 0.09, 0.12, 0.13, .triangle))
        case .dissipe: joue([note(900, 0, 0.7, 0.35, .souffle, vers: 2600)] + suite([587, 440, 294], 0.09, 0.5, 0.09, .sinus, echo: true))
        case .ui: joue([note(620, 0, 0.08, 0.06, .sinus)])
        case .brume: joue([note(1400, 0, 2, 0.6, .souffle, vers: 160, q: 0.8)])
        case .creature: let b = 420 + r * 260; joue([1, 1.33, 1.12].enumerated().map { note(b * $1, Float($0) * 0.13, 0.22, 0.12, .sinus, att: 0.03, vers: b * $1 * 1.18, echo: true) })
        case .phare: joue([147, 220, 294, 370, 440, 587, 880].enumerated().map { note($1, Float($0) * 0.18, 4.5, 0.12, $0 % 2 == 1 ? .sinus : .triangle, att: 0.08, echo: true) })
        }
    }
    /// Mode de ré, sans tierce au début ; chaque phare ravivé ajoute une voix.
    private func compose(_ c: Int, _ nuit: Bool) {
        let n = pas; pas += 1
        let G: [Float] = [0, 2, 5, 7, 9, 12, 14, 17], R: Float = [0, -2, 3, -4][(n / 32) % 4]
        func hz(_ d: Float) -> Float { 146.83 * pow(2, (d + R) / 12) }
        func h() -> Float { G[min(7, Int(alea01() * 8))] }
        func m(_ f: Float, _ d: Float, _ v: Float, _ o: Onde, _ a: Float) { var x = note(f, 0, d, v, o, att: a, echo: true); x.musique = true; x.debut = temps; voix.append(x) }
        if n % 16 == 0 { for d: Float in [0, 7, c > 1 ? 14 : 12] { m(hz(d) * (nuit ? 0.5 : 1), 8, 0.045, .triangle, 2.5) } }
        if alea01() < 0.2 + Float(c) * 0.05 { m(hz(h() + 12), 2.4, 0.06, .sinus, 0.01) }
        if c >= 1 && n % 8 == 0 { m(hz(-12), 2.5, 0.12, .sinus, 0.05) }
        if c >= 2 && n % 4 == 2 && alea01() < 0.6 { m(hz(h() + 24), 1.2, 0.022, .triangle, 0.005) }
        if c >= 3 && n % 2 == 0 { m(hz(G[(n / 2) % 5]), 0.6, 0.035, .triangle, 0.01) }
        if c >= 4 && n % 16 == 8 { m(hz(h() + 12), 5, 0.035, .scie, 1.2) }
    }
    /// Remplit deux canaux.
    public func rend(_ g: UnsafeMutablePointer<Float>, _ d: UnsafeMutablePointer<Float>, _ n: Int) {
        verrou.lock(); let c = cible; for var v in attente where voix.count < 96 { v.debut += temps; voix.append(v) }; attente.removeAll(keepingCapacity: true); verrou.unlock()
        for i in 0..<n {
            if temps >= prochaine { prochaine += Int(sr * 0.42); compose(c.couches, c.nuit) }
            var sec: Float = 0, env: Float = 0
            for k in voix.indices {
                let t = Float(temps - voix[k].debut) / sr
                if t < 0 { continue }
                let u = min(1, t / voix[k].duree), a = t < voix[k].att ? t / voix[k].att : exp(-6 * max(0, t - voix[k].att) / max(0.01, voix[k].duree - voix[k].att))
                let f = voix[k].f * pow(voix[k].vers / voix[k].f, u); var s: Float
                if voix[k].onde == .souffle { // bruit filtré par un passe-bande à variable d'état
                    let w = 2 * sin(.pi * min(0.24, f / sr)), x = alea01() * 2 - 1
                    voix[k].b1 += w * voix[k].b2; let h = x - voix[k].b1 - voix[k].b2 / voix[k].q; voix[k].b2 += w * h; s = voix[k].b2 * 1.6
                } else {
                    voix[k].phase += f / sr; if voix[k].phase >= 1 { voix[k].phase -= 1 }
                    let p = voix[k].phase; s = voix[k].onde == .sinus ? sin(p * 2 * .pi) : voix[k].onde == .triangle ? 4 * abs(p - 0.5) - 1 : (2 * p - 1) * 0.6
                }
                s *= a * voix[k].vol * (voix[k].musique ? c.musique : 1); sec += s; if voix[k].echo { env += s }
            }
            // Vent et résonateur continus.
            ventV += (0.02 + c.vent * 0.24 - ventV) * 0.0002; ventF += (220 + c.vent * 900 - ventF) * 0.0002; resoV += ((c.reso > 0 ? 0.08 : 0) - resoV) * 0.002; resoF += (130 + c.reso * 260 - resoF) * 0.001
            let w = 2 * sin(.pi * ventF / sr), x = alea01() * 2 - 1; bv1 += w * bv2; bv2 += w * (x - bv1 - bv2 / 0.7); sec += bv2 * ventV
            phaseR += resoF / sr; if phaseR >= 1 { phaseR -= 1 }; sec += (4 * abs(phaseR - 0.5) - 1) * resoV
            var eg: Float = 0, ed: Float = 0
            for q in 0..<4 { let y = peignes[q][tetes[q]]; amorti[q] += (y - amorti[q]) * 0.6; peignes[q][tetes[q]] = env * 0.35 + amorti[q] * 0.84; tetes[q] = (tetes[q] + 1) % peignes[q].count; if q % 2 == 0 { eg += y } else { ed += y } }
            g[i] = tanh((sec + eg * 0.45) * c.volume); d[i] = tanh((sec + ed * 0.45) * c.volume)
            temps += 1
        }
        voix.removeAll { Float(temps - $0.debut) / sr > $0.duree + 0.05 }
    }
}
