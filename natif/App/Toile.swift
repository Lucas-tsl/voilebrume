import Coeur
import MetalKit
import SwiftUI

/// Surface Metal qui reçoit aussi le clavier, la souris et les doigts.
@MainActor final class Toile: MTKView, MTKViewDelegate {
    private let session: Session, moteur: Moteur
    init(_ s: Session, _ m: Moteur) {
        session = s; moteur = m; super.init(frame: .zero, device: m.device)
        colorPixelFormat = .bgra8Unorm_srgb; framebufferOnly = true; preferredFramesPerSecond = 120; delegate = self
        #if os(iOS)
        isMultipleTouchEnabled = true
        #endif
        s.capture = { [weak self] in self?.capture($0) }
    }
    @available(*, unavailable) required init(coder: NSCoder) { fatalError() }
    func mtkView(_ v: MTKView, drawableSizeWillChange s: CGSize) {}
    func draw(in v: MTKView) {
        guard drawableSize.width > 1, let d = currentDrawable else { return }
        #if os(iOS)
        appuiLong()
        #endif
        let vue = session.image(CACurrentMediaTime())
        moteur.dessine(session.jeu, vue, sortie: d.texture, echelle: session.reglages.nettete) { $0.present(d) }
    }

    #if os(macOS)
    private var pris = false, molette = 0.0
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow(); guard let w = window else { return }
        w.acceptsMouseMovedEvents = true; w.makeFirstResponder(self); w.collectionBehavior.insert(.fullScreenPrimary)
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: w, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.session.pause() } }
    }
    private func capture(_ oui: Bool) {
        if oui { window?.makeFirstResponder(self) }
        if oui == pris { return }; pris = oui
        CGAssociateMouseAndMouseCursorPosition(oui ? 0 : 1)
        if oui {
            // Le curseur est placé au centre pour qu'un clic ne tombe pas sur une autre fenêtre.
            if let w = window, let h = NSScreen.screens.first?.frame.height { let f = w.frame; CGWarpMouseCursorPosition(CGPoint(x: f.midX, y: h - f.midY)) }
            NSCursor.hide()
        } else { NSCursor.unhide() }
    }
    private func regarde(_ e: NSEvent) { if session.ecran == .jeu { let s = 0.0021 * session.reglages.sensibilite; session.jeu.tourne(e.deltaX * s, e.deltaY * s) } }
    override func mouseMoved(with e: NSEvent) { regarde(e) }
    override func mouseDragged(with e: NSEvent) { regarde(e) }
    override func rightMouseDragged(with e: NSEvent) { regarde(e) }
    override func mouseDown(with e: NSEvent) { guard session.ecran == .jeu else { return }; if e.modifierFlags.contains(.control) { session.entrees.pose = true } else { session.entrees.creuse = true } }
    override func mouseUp(with e: NSEvent) { session.entrees.creuse = false; session.entrees.pose = false }
    override func rightMouseDown(with e: NSEvent) { if session.ecran == .jeu { session.entrees.pose = true } }
    override func rightMouseUp(with e: NSEvent) { session.entrees.pose = false }
    override func otherMouseDown(with e: NSEvent) { if session.ecran == .jeu, let c = session.jeu.cible, MATIERES[c.b].posable, session.jeu.partie.nb(c.b) > 0 { session.equipe(c.b) } }
    override func scrollWheel(with e: NSEvent) { molette += e.hasPreciseScrollingDeltas ? e.scrollingDeltaY / 12 : e.scrollingDeltaY; if abs(molette) >= 1 { session.choisis(session.jeu.partie.choix - (molette > 0 ? 1 : -1)); molette = 0 } }
    override func flagsChanged(with e: NSEvent) { if e.modifierFlags.contains(.shift) { session.touches.insert(56) } else { session.touches.remove(56) } }
    override func keyUp(with e: NSEvent) { session.touches.remove(e.keyCode) }
    override func keyDown(with e: NSEvent) {
        if e.modifierFlags.contains(.command) { super.keyDown(with: e); return }; if e.isARepeat { return }
        switch (session.ecran, e.keyCode) {
        case (.jeu, 53): session.pause()
        case (.jeu, 14), (.jeu, 48), (.sac, 14), (.sac, 48), (.sac, 53): session.sac()
        case (.pause, 53): session.joue()
        case (.jeu, 3): session.interagit()
        case (.jeu, 4): session.jeu.rentre()
        case (.jeu, 99): session.reglages.mesures.toggle()
        case (.jeu, 46): session.reglages.carte.toggle()
        case (.jeu, 40): session.reglages.touches.toggle()
        case (.jeu, let k): if let i = [18, 19, 20, 21, 23, 22, 26].firstIndex(of: k) { session.choisis(i) } else { session.touches.insert(k) }
        default: break
        }
    }
    #else
    // À gauche un manche apparaît sous le pouce ; à droite on regarde, on tape pour poser, on maintient pour creuser.
    private var manche: (UITouch, CGPoint)?, regard: (t: UITouch, debut: CGPoint, quand: Double, bouge: Bool)?
    private func capture(_ oui: Bool) { manche = nil; regard = nil; session.stick = .zero; UIApplication.shared.isIdleTimerDisabled = oui }
    override func touchesBegan(_ ts: Set<UITouch>, with e: UIEvent?) {
        guard session.ecran == .jeu else { return }
        for t in ts { let p = t.location(in: self); if p.x < bounds.width * 0.42 { if manche == nil { manche = (t, p) } } else if regard == nil { regard = (t, p, CACurrentMediaTime(), false) } }
    }
    override func touchesMoved(_ ts: Set<UITouch>, with e: UIEvent?) {
        for t in ts {
            let p = t.location(in: self), q = t.previousLocation(in: self)
            if let m = manche, m.0 === t { let d = CGSize(width: (p.x - m.1.x) / 52, height: (p.y - m.1.y) / 52), l = max(1, hypot(d.width, d.height)); session.stick = CGSize(width: d.width / l, height: d.height / l) }
            if let r = regard, r.t === t { if hypot(p.x - r.debut.x, p.y - r.debut.y) > 12 { regard?.bouge = true }; let s = 0.0052 * session.reglages.sensibilite; session.jeu.tourne((p.x - q.x) * s, (p.y - q.y) * s) }
        }
    }
    private func appuiLong() { if let r = regard, !session.entrees.creuse, !r.bouge, CACurrentMediaTime() - r.quand > 0.22 { session.entrees.creuse = true } }
    override func touchesEnded(_ ts: Set<UITouch>, with e: UIEvent?) {
        for t in ts {
            if let m = manche, m.0 === t { manche = nil; session.stick = .zero }
            if let r = regard, r.t === t {
                if !session.entrees.creuse && !r.bouge { session.entrees.pose = true; Task { try? await Task.sleep(for: .milliseconds(90)); session.entrees.pose = false } }
                session.entrees.creuse = false; regard = nil
            }
        }
    }
    override func touchesCancelled(_ ts: Set<UITouch>, with e: UIEvent?) { touchesEnded(ts, with: e) }
    #endif
}

#if os(macOS)
struct Scene3D: NSViewRepresentable {
    let session: Session, moteur: Moteur
    func makeNSView(context: Context) -> Toile { Toile(session, moteur) }
    func updateNSView(_ v: Toile, context: Context) {}
}
#else
struct Scene3D: UIViewRepresentable {
    let session: Session, moteur: Moteur
    func makeUIView(context: Context) -> Toile { Toile(session, moteur) }
    func updateUIView(_ v: Toile, context: Context) {}
}
#endif
