import AVFoundation
import Coeur

/// Relie le synthétiseur du jeu à la sortie audio de l'appareil.
@MainActor final class HautParleur {
    private let moteur = AVAudioEngine(); private let synthe: Synthe
    init() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient); try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        let sr = moteur.outputNode.outputFormat(forBus: 0).sampleRate, f = sr > 0 ? sr : 44100
        let s = Synthe(frequence: f); synthe = s
        guard let format = AVAudioFormat(standardFormatWithSampleRate: f, channels: 2) else { return }
        let n = AVAudioSourceNode(format: format) { _, _, nb, l in
            let b = UnsafeMutableAudioBufferListPointer(l)
            if b.count >= 2, let g = b[0].mData?.assumingMemoryBound(to: Float.self), let d = b[1].mData?.assumingMemoryBound(to: Float.self) { s.rend(g, d, Int(nb)) }
            return noErr
        }
        moteur.attach(n); moteur.connect(n, to: moteur.mainMixerNode, format: format)
    }
    func reveille() { if !moteur.isRunning { do { try moteur.start() } catch { print("Son indisponible :", error.localizedDescription) } } }
    func pause() { moteur.pause() }
    func un(_ e: Effet, _ f: Double = 1) { synthe.un(e, f) }
    func matiere(_ s: Son, _ q: String) { synthe.matiere(s, q) }
    func regle(_ j: Jeu?, volume: Double, musique: Double, actif: Bool) {
        guard let j else { return }; let q = j.joueur
        synthe.regle(vent: actif ? min(1, (q.vx * q.vx + q.vy * q.vy + q.vz * q.vz).squareRoot() / 26) * (q.auSol ? 0.25 : 1) : 0, reso: actif ? j.progres : 0, couches: j.partie.phares.count, nuit: j.clarte < 0.5, volume: volume, musique: musique)
    }
}
