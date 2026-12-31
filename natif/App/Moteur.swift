import Coeur
import Metal
import MetalKit
import QuartzCore

/// Valeurs communes à une image. Même disposition que `Cadre` dans Nuanceurs.metal.
struct Cadre {
    var vp = M4.un, ombre0 = M4.un, ombre1 = M4.un
    var oeil = SIMD4<Float>(), soleil = SIMD4<Float>(), lune = SIMD4<Float>(), zenith = SIMD4<Float>(), haze = SIMD4<Float>(), hazeSol = SIMD4<Float>(), lumiere = SIMD4<Float>(), ambHaut = SIMD4<Float>(), ambBas = SIMD4<Float>()
    var cible = SIMD4<Float>(0, -99, 0, 0), reglages = SIMD4<Float>(), droite = SIMD4<Float>(), haut = SIMD4<Float>(), avant = SIMD4<Float>(), lampe = SIMD4<Float>()
}
struct Vue { var oeil: V3, lacet: Double, tangage: Double, roulis: Double, champ: Double, main: Bool, blessure = 0.0, voile = 0.0, secousse = 0.0 }

private final class Tampons {
    let serie: Int, opaque: MTLBuffer?, profond: MTLBuffer?, clair: MTLBuffer?, brins: MTLBuffer?, nO: Int, nP: Int, nC: Int, nB: Int, yMin: Float, yMax: Float
    init(_ d: MTLDevice, _ m: Maillage, _ s: Int) {
        func b<E>(_ a: [E]) -> MTLBuffer? { a.isEmpty ? nil : a.withUnsafeBytes { d.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) } }
        serie = s; opaque = b(m.opaque); profond = b(m.profond); clair = b(m.clair); brins = b(m.brins); nO = m.opaque.count / 32; nP = m.profond.count / 32; nC = m.clair.count / 32; nB = m.brins.count; yMin = Float(m.yMin); yMax = Float(m.yMax)
    }
}

/// Moteur de rendu Metal. Une image : ombres, scène en haute dynamique, halo, puis finition.
final class Moteur {
    let device: MTLDevice
    private let file: MTLCommandQueue, attente = DispatchSemaphore(value: 3)
    private let pBloc, pClair, pBlocMain, pBrin, pPiece, pPieceClaire, pFaisceau, pCiel, pPoussiere, pOmbre, pPieceOmbre, pSeuil, pReduit, pEtend, pEtendAjoute, pFinition: MTLRenderPipelineState
    private let prof, profLecture, profAucune: MTLDepthStencilState
    private let couleurs, reliefs, ombres: MTLTexture, teintes: MTLBuffer, cube: MTLBuffer
    private let formes: [(MTLBuffer, Int)]
    private var indices: MTLBuffer, nIndices = 0, anneau: [[MTLBuffer?]] = Array(repeating: Array(repeating: nil, count: 32), count: 3), image = 0
    private var hdr: MTLTexture!, hdrMS: MTLTexture!, profMS: MTLTexture!, halos: [MTLTexture] = [], taille = (0, 0)
    private(set) var triangles = 0
    var ombresActives = true, halo = true, portee = 8
    let icones: [UInt8]
    private static let N = 4

    enum Panne: LocalizedError { case metal; var errorDescription: String? { "Ce Mac ou cet appareil ne prend pas en charge Metal." } }

    init(format: MTLPixelFormat) throws {
        guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue(), let lib = d.makeDefaultLibrary() else { throw Panne.metal }
        device = d; file = q
        enum Melange { case non, alpha, ajoute }
        func p(_ v: String, _ f: String?, _ c: MTLPixelFormat? = .rgba16Float, _ m: Melange = .non, ms: Int = Moteur.N, prof: Bool = true) throws -> MTLRenderPipelineState {
            let o = MTLRenderPipelineDescriptor(); o.label = v; o.vertexFunction = lib.makeFunction(name: v); o.fragmentFunction = f.flatMap { lib.makeFunction(name: $0) }
            o.rasterSampleCount = ms; if prof { o.depthAttachmentPixelFormat = .depth32Float }
            if let c, let a = o.colorAttachments[0] {
                a.pixelFormat = c
                if m != .non { a.isBlendingEnabled = true; a.sourceRGBBlendFactor = m == .alpha ? .sourceAlpha : .one; a.destinationRGBBlendFactor = m == .alpha ? .oneMinusSourceAlpha : .one; a.sourceAlphaBlendFactor = .zero; a.destinationAlphaBlendFactor = .one }
            }
            return try d.makeRenderPipelineState(descriptor: o)
        }
        pBloc = try p("blocV", "blocF"); pClair = try p("blocV", "clairF", .rgba16Float, .alpha); pBlocMain = try p("blocMainV", "blocF"); pBrin = try p("brinV", "brinF")
        pPiece = try p("pieceV", "pieceF"); pPieceClaire = try p("pieceV", "pieceF", .rgba16Float, .alpha); pFaisceau = try p("faisceauV", "faisceauF", .rgba16Float, .ajoute)
        pCiel = try p("ecranV", "cielF"); pPoussiere = try p("poussiereV", "poussiereF", .rgba16Float, .ajoute)
        pOmbre = try p("ombreV", nil, nil, ms: 1); pPieceOmbre = try p("pieceOmbreV", nil, nil, ms: 1)
        let fh = MTLPixelFormat.rg11b10Float
        pSeuil = try p("ecranV", "seuilF", fh, ms: 1, prof: false); pReduit = try p("ecranV", "reduitF", fh, ms: 1, prof: false); pEtend = try p("ecranV", "etendF", fh, ms: 1, prof: false); pEtendAjoute = try p("ecranV", "etendF", fh, .ajoute, ms: 1, prof: false)
        pFinition = try p("ecranV", "finitionF", format, ms: 1, prof: false)
        func z(_ c: MTLCompareFunction, _ e: Bool) -> MTLDepthStencilState { let o = MTLDepthStencilDescriptor(); o.depthCompareFunction = c; o.isDepthWriteEnabled = e; return d.makeDepthStencilState(descriptor: o)! }
        prof = z(.less, true); profLecture = z(.lessEqual, false); profAucune = z(.always, false)

        let tx = Textures(), n = Textures.cote
        func couche(_ o: [UInt8], _ f: MTLPixelFormat) -> MTLTexture {
            let t = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: n, height: n, mipmapped: true); t.textureType = .type2DArray; t.arrayLength = NT * Textures.faces
            let r = d.makeTexture(descriptor: t)!
            o.withUnsafeBytes { b in for k in 0..<NT * Textures.faces { r.replace(region: MTLRegionMake2D(0, 0, n, n), mipmapLevel: 0, slice: k, withBytes: b.baseAddress! + k * n * n * 4, bytesPerRow: n * 4, bytesPerImage: n * n * 4) } }
            return r
        }
        couleurs = couche(tx.couleur, .rgba8Unorm_srgb); reliefs = couche(tx.relief, .rgba8Unorm); icones = tx.couleur
        let cb = q.makeCommandBuffer()!, bl = cb.makeBlitCommandEncoder()!; bl.generateMipmaps(for: couleurs); bl.generateMipmaps(for: reliefs); bl.endEncoding(); cb.commit(); cb.waitUntilCompleted()
        let o = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 2048, height: 2048, mipmapped: false); o.textureType = .type2DArray; o.arrayLength = 2; o.usage = [.renderTarget, .shaderRead]; o.storageMode = .private
        ombres = d.makeTexture(descriptor: o)!
        let te = MATIERES.map { m -> SIMD4<Float> in let c = rvb(m.couleur); return [c.x, c.y, c.z, 1] }
        teintes = d.makeBuffer(bytes: te, length: te.count * 16, options: .storageModeShared)!
        // Cube tenu en main, au format des blocs du monde.
        let F: [([Int], [Int], [Int])] = [([1, 0, 0], [0, 1, 0], [0, 0, 1]), ([-1, 0, 0], [0, 0, 1], [0, 1, 0]), ([0, 1, 0], [0, 0, 1], [1, 0, 0]), ([0, -1, 0], [1, 0, 0], [0, 0, 1]), ([0, 0, 1], [1, 0, 0], [0, 1, 0]), ([0, 0, -1], [0, 1, 0], [1, 0, 0])]
        cube = d.makeBuffer(length: NB * 192, options: .storageModeShared)!
        let cp = cube.contents().bindMemory(to: UInt8.self, capacity: NB * 192)
        for m in 0..<NB { for f in 0..<6 { for c in 0..<4 { let u = c == 1 || c == 2 ? 1 : 0, v = c >= 2 ? 1 : 0, o = m * 192 + f * 32 + c * 8, (N, T, B) = F[f]
            for e in 0..<3 { cp[o + e] = UInt8((N[e] > 0 ? 1 : 0) + T[e] * u + B[e] * v) }; cp[o + 3] = UInt8(u | v << 1 | 12); cp[o + 4] = UInt8(apparence(m)); cp[o + 5] = 250; cp[o + 6] = 0; cp[o + 7] = UInt8(f | 15 << 3) } } }
        formes = Forme.allCases.map { let s = Moteur.maille($0); return (d.makeBuffer(bytes: s, length: s.count * 4, options: .storageModeShared)!, s.count / 6) }
        indices = d.makeBuffer(length: 4, options: .storageModeShared)!
        assureIndices(1 << 15)
    }
    private func assureIndices(_ quads: Int) {
        if quads <= nIndices { return }
        nIndices = max(quads, nIndices * 2); var a = [UInt32](); a.reserveCapacity(nIndices * 6)
        for v in stride(from: UInt32(0), to: UInt32(nIndices * 4), by: 4) { a += [v, v + 1, v + 2, v, v + 2, v + 3] }
        indices = device.makeBuffer(bytes: a, length: a.count * 4, options: .storageModeShared)!
    }

    /// Triangles des formes simples : position puis normale.
    private static func maille(_ f: Forme) -> [Float] {
        var o: [Float] = []
        func surface(_ nu: Int, _ nv: Int, _ p: (Float, Float) -> F3) { // surface paramétrée, normale par différences
            func n(_ u: Float, _ v: Float) -> F3 {
                let e: Float = 0.004, a = p(u + e, v) - p(u - e, v), b = p(u, min(1, v + e)) - p(u, max(0, v - e)); var c = F3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); let l = (c * c).sum().squareRoot()
                if l < 1e-9 { let q = p(u, v); let m = (q * q).sum().squareRoot(); return m > 0 ? q / m : [0, 1, 0] }; c /= l; return c }
            func s(_ i: Int, _ j: Int) { let u = Float(i) / Float(nu), v = Float(j) / Float(nv), q = p(u, v), m = n(u, v); o += [q.x, q.y, q.z, m.x, m.y, m.z] }
            for i in 0..<nu { for j in 0..<nv { s(i, j); s(i + 1, j); s(i + 1, j + 1); s(i, j); s(i + 1, j + 1); s(i, j + 1) } }
        }
        let tau = Float.pi * 2
        switch f {
        case .boule: surface(20, 12) { let a = $0 * tau, b = ($1 - 0.5) * .pi; return [cos(a) * cos(b), sin(b), sin(a) * cos(b)] }
        case .cone: surface(12, 1) { [cos($0 * tau) * (1 - $1), $1, sin($0 * tau) * (1 - $1)] }
        case .cylindre:
            surface(12, 1) { [cos($0 * tau), $1, sin($0 * tau)] }
            for y: Float in [0, 1] { for i in 0..<12 { let a = Float(i) / 12 * tau, b = Float(i + 1) / 12 * tau; for q: F3 in [[0, y, 0], [cos(a), y, sin(a)], [cos(b), y, sin(b)]] { o += [q.x, q.y, q.z, 0, y * 2 - 1, 0] } } }
        case .tore: surface(32, 10) { let a = $0 * tau, b = $1 * tau, r = 1 + 0.2 * cos(b); return [cos(a) * r, sin(a) * r, 0.2 * sin(b)] }
        case .cloche:
            let p: [(Float, Float)] = [(0.001, 0.42), (0.2, 0.4), (0.36, 0.28), (0.44, 0.08), (0.4, -0.06), (0.32, -0.02)]
            surface(28, 15) { let t = $1 * 5, i = min(4, Int(t)), k = t - Float(i), r = p[i].0 + (p[i + 1].0 - p[i].0) * k, y = p[i].1 + (p[i + 1].1 - p[i].1) * k; return [cos($0 * tau) * r, y, sin($0 * tau) * r] }
        case .plume: surface(4, 12) { let x = ($0 - 0.5) * 2, w = sin(min(1, $1 * 1.02) * .pi * 0.94 + 0.12) * 0.095 * (1 - $1 * 0.2); return [x * w + $1 * $1 * 0.03, $1 * 0.56, 0.014 * (1 - x * x) + $1 * $1 * 0.03] }
        case .octa:
            let s: [F3] = [[1, 0, 0], [0, 0, 1], [-1, 0, 0], [0, 0, -1]]
            for i in 0..<4 { for y: Float in [-1, 1] { let a = s[i], b = s[(i + 1) % 4], n = (a + b + [0, y, 0]) / Float(3).squareRoot(); for q in [a, b, F3(0, y, 0)] { o += [q.x, q.y, q.z, n.x, n.y, n.z] } } }
        case .aile: surface(24, 8) { let x = ($0 - 0.5) * 7, u = min(1, abs(x) / 3.5); return [x, (1 - u) * 0.12 * sin($1 * .pi), ($1 - 0.5) * 3.4 * (1 - pow(u, 1.5) * 0.92) + u * 1.1] }
        }
        return o
    }
    private func tampon(_ k: Int, _ n: Int) -> MTLBuffer {
        if let b = anneau[image][k], b.length >= n { return b }
        let b = device.makeBuffer(length: max(4096, n * 2), options: .storageModeShared)!; anneau[image][k] = b; return b
    }
    private func dimensionne(_ w: Int, _ h: Int) {
        if taille == (w, h) { return }; taille = (w, h)
        func t(_ f: MTLPixelFormat, _ w: Int, _ h: Int, ms: Bool = false) -> MTLTexture {
            let o = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: f, width: max(1, w), height: max(1, h), mipmapped: false); o.usage = ms ? .renderTarget : [.renderTarget, .shaderRead]; o.storageMode = .private
            if ms { o.textureType = .type2DMultisample; o.sampleCount = Moteur.N; if device.supportsFamily(.apple2) { o.storageMode = .memoryless } }
            return device.makeTexture(descriptor: o)!
        }
        hdr = t(.rgba16Float, w, h); hdrMS = t(.rgba16Float, w, h, ms: true); profMS = t(.depth32Float, w, h, ms: true)
        halos = (1...6).map { t(.rg11b10Float, w >> $0, h >> $0) }
    }

    // MARK: lumière du jour
    private static func ciel(_ c: inout Cadre, _ heure: Double, _ aurore: Double, _ sousEau: Bool) {
        let a = heure * .pi * 2, e = sin(a); func pas(_ p: Double, _ q: Double, _ v: Double) -> Double { let t = min(1, max(0, (v - p) / (q - p))); return t * t * (3 - 2 * t) }
        func u(_ v: V3) -> SIMD4<Float> { let l = (v * v).sum().squareRoot(); return [Float(v.x / l), Float(v.y / l), Float(v.z / l), 0] }
        let s = u([cos(a) * 0.86, e, 0.42]), l = u([Double(-s.x), Double(-s.y) + 0.25, Double(-s.z)]), jour = Float(pas(-0.12, 0.35, e)), rase = Float(exp(-(e / 0.24) * (e / 0.24))) * 0.8
        func m(_ n: UInt32, _ j: UInt32, _ r: UInt32, _ k: Float = 1) -> SIMD4<Float> { var c = rvb(n); c += (rvb(j) - c) * jour; c += (rvb(r) - c) * rase; c *= k; return [c.x, c.y, c.z, 1] }
        c.soleil = s; c.soleil.w = jour; c.lune = l; c.lune.w = 1 - jour
        c.zenith = m(0x0b1230, 0x3d7fc0, 0x5a5f9c); c.haze = m(0x1f2c55, 0xbcd6e6, 0xeda27c); c.hazeSol = m(0x33507a, 0xfff0cf, 0xffc070)
        let nuit = e < -0.06, k = nuit ? 0.24 * Float(pas(0.06, 0.3, -e)) : 1.05 * Float(pas(-0.06, 0.25, e))
        c.lumiere = m(0x7fa4e0, 0xfff1dc, 0xffb27a, k); let i = (0.95 + jour * 0.75) / .pi
        c.ambHaut = m(0x38508c, 0xb9dbe0, 0xc39ac4, i); c.ambBas = m(0x28345e, 0xbfa58a, 0xb87a80, i * 0.8); c.lampe = nuit ? l : s; c.lampe.w = 0
        c.reglages.y = Float(aurore); c.reglages.z = sousEau ? 1 : 0
    }

    /// Dessine une image dans `sortie`. `presente` est appelé juste avant l'envoi.
    func dessine(_ j: Jeu, _ v: Vue, sortie: MTLTexture, echelle: Double = 1, attends: Bool = false, presente: (MTLCommandBuffer) -> Void = { _ in }) {
        attente.wait()
        guard let cb = file.makeCommandBuffer() else { attente.signal(); return }
        cb.addCompletedHandler { [attente] _ in attente.signal() }
        image = (image + 1) % 3; triangles = 0
        dimensionne(Int(Double(sortie.width) * echelle), Int(Double(sortie.height) * echelle))

        // Caméra
        var c = Cadre(); let t = j.t, tr = v.secousse * 0.02, oe = v.oeil, asp = Float(taille.0) / Float(taille.1), fov = Float(v.champ * .pi / 180)
        let pose = M4.t(oe.x, oe.y, oe.z) * .ry(v.lacet + sin(t * 47) * tr) * .rx(v.tangage + cos(t * 53) * tr) * .rz(v.roulis)
        c.vp = M4.perspective(fov, asp, 0.08, 1200) * pose.inverseRigide
        c.oeil = [Float(oe.x), Float(oe.y), Float(oe.z), Float(t.truncatingRemainder(dividingBy: 3600))]
        let th = tan(fov / 2); c.droite = pose.a * (th * asp); c.haut = pose.b * th; c.avant = pose.c * -1
        Moteur.ciel(&c, j.partie.heure, Double(j.partie.phares.count) / 5, j.monde.eau(oe.x, oe.y, oe.z))
        c.reglages.x = Float(portee * T); c.reglages.w = ombresActives ? 1 : 0
        if let k = j.cible, v.main { c.cible = [Float(k.x) + 0.5, Float(k.y) + 0.5, Float(k.z) + 0.5, Float(j.progres)] }
        c.ombre0 = projOmbre(c, 20); c.ombre1 = projOmbre(c, 88)

        // Géométrie visible
        struct Lot { let t: Tampons, org: SIMD4<Float>, d: Float, vu: Bool }
        var lots: [Lot] = []; let plans = Moteur.plans(c.vp)
        for p in j.monde.visibles {
            if let m = p.maillage, (p.gpu as? Tampons)?.serie != p.serie { p.gpu = Tampons(device, m, p.serie); p.libere() }
            guard let b = p.gpu as? Tampons else { continue }
            let o = SIMD4<Float>(Float(p.cx * T), 0, Float(p.cz * T), c.oeil.w), hy = (b.yMax - b.yMin) / 2, m = SIMD4<Float>(o.x + 12, b.yMin + hy, o.z + 12, 1), r = (288 + hy * hy).squareRoot() + 1
            lots.append(Lot(t: b, org: o, d: hypot(m.x - c.oeil.x, m.z - c.oeil.z), vu: plans.allSatisfy { ($0 * m).sum() > -r }))
            assureIndices(max(b.nO, b.nP, b.nC))
        }
        lots.sort { $0.d < $1.d }
        var pieces = j.pieces()
        for g in j.grains { let s = 0.07 * g.vie; pieces.par[Forme.octa.rawValue].append(Piece(m: .t(g.p.x, g.p.y, g.p.z) * .rx(g.p.x * 9) * .ry(g.p.y * 9) * .e(s, s, s), couleur: SIMD4(g.couleur, 0.15), extra: [1, 1, 0, 0])) }
        let bCadre = tampon(0, MemoryLayout<Cadre>.stride); bCadre.contents().storeBytes(of: c, as: Cadre.self)
        func charge(_ p: Pieces, _ base: Int) -> [(MTLBuffer, Int)?] { p.par.enumerated().map { k, l in if l.isEmpty { return nil }; let b = tampon(base + k, l.count * MemoryLayout<Piece>.stride); l.withUnsafeBytes { b.contents().copyMemory(from: $0.baseAddress!, byteCount: $0.count) }; return (b, l.count) } }
        let bP = charge(pieces, 1)

        // 1. Ombres, en deux cartes : proche et précise, puis lointaine.
        if ombresActives {
            for k in 0..<2 {
                let r = MTLRenderPassDescriptor(); r.depthAttachment.texture = ombres; r.depthAttachment.slice = k; r.depthAttachment.loadAction = .clear; r.depthAttachment.storeAction = .store; r.depthAttachment.clearDepth = 1
                let e = cb.makeRenderCommandEncoder(descriptor: r)!; e.label = "Ombres \(k)"; e.setDepthStencilState(prof); e.setDepthBias(1.5, slopeScale: 2.2, clamp: 0.01); e.setDepthClipMode(.clamp)
                var m = k == 0 ? c.ombre0 : c.ombre1; e.setVertexBytes(&m, length: 64, index: 1); e.setRenderPipelineState(pOmbre)
                for l in lots where l.d < (k == 0 ? 60 : 128) { if let b = l.t.opaque { quads(e, b, l.t.nO, l.org) } }
                e.setRenderPipelineState(pPieceOmbre); e.setVertexBytes(&m, length: 64, index: 1); serie(e, bP)
                e.endEncoding()
            }
        }
        // 2. Scène
        let r = MTLRenderPassDescriptor(), a = r.colorAttachments[0]!; a.texture = hdrMS; a.resolveTexture = hdr; a.loadAction = .dontCare; a.storeAction = .multisampleResolve
        r.depthAttachment.texture = profMS; r.depthAttachment.loadAction = .clear; r.depthAttachment.storeAction = .dontCare; r.depthAttachment.clearDepth = 1
        let e = cb.makeRenderCommandEncoder(descriptor: r)!; e.label = "Scène"; e.setFrontFacing(.counterClockwise)
        e.setVertexBuffer(bCadre, offset: 0, index: 1); e.setFragmentBuffer(bCadre, offset: 0, index: 1); e.setFragmentTexture(couleurs, index: 0); e.setFragmentTexture(reliefs, index: 1); e.setFragmentTexture(ombres, index: 2)
        e.setDepthStencilState(prof); e.setRenderPipelineState(pBloc); e.setCullMode(.back)
        for l in lots where l.vu { if let b = l.t.opaque { quads(e, b, l.t.nO, l.org) }; if l.d < 84, let b = l.t.profond { quads(e, b, l.t.nP, l.org) } }
        e.setCullMode(.none); e.setRenderPipelineState(pBrin); e.setVertexBuffer(teintes, offset: 0, index: 3)
        for l in lots where l.vu && l.d < 92 { if let b = l.t.brins { var o = l.org; e.setVertexBuffer(b, offset: 0, index: 0); e.setVertexBytes(&o, length: 16, index: 2); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: l.t.nB); triangles += l.t.nB / 3 } }
        e.setRenderPipelineState(pPiece); serie(e, bP, claires: false)
        e.setDepthStencilState(profLecture); e.setRenderPipelineState(pCiel); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        e.setRenderPipelineState(pPieceClaire); serie(e, bP, claires: true)
        var ph = j.phares.filter { $0.n < 0 || j.partie.phares.contains($0.n) }.map { SIMD4<Float>(Float($0.x) + 0.5, Float($0.y) + 0.5, Float($0.z) + 0.5, 1) }
        if !ph.isEmpty { let f = formes[Forme.cylindre.rawValue]; e.setRenderPipelineState(pFaisceau); e.setVertexBuffer(f.0, offset: 0, index: 0); e.setVertexBytes(&ph, length: ph.count * 16, index: 2); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 72, instanceCount: ph.count) }
        e.setRenderPipelineState(pClair); for l in lots.reversed() where l.vu { if let b = l.t.clair { quads(e, b, l.t.nC, l.org) } }
        e.setRenderPipelineState(pPoussiere); e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 260)
        if v.main { // la main, toujours devant le décor
            e.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(taille.0), height: Double(taille.1), znear: 0, zfar: 0.02)); e.setDepthStencilState(prof)
            var m = j.main(); for k in m.par.indices { for i in m.par[k].indices { m.par[k][i].m = pose * m.par[k][i].m } }
            e.setRenderPipelineState(pPiece); serie(e, charge(m, 12), claires: false)
            let id = j.partie.actif; if id > 0 && id < NB { var q = pose * j.repereMain * .t(0.02, 0, 0) * .ry(0.55) * .rx(0.1) * .e(0.27, estDalle(id) ? 0.135 : 0.27, 0.27); e.setRenderPipelineState(pBlocMain); e.setCullMode(.back); e.setVertexBuffer(cube, offset: id * 192, index: 0); e.setVertexBytes(&q, length: 64, index: 2); e.drawIndexedPrimitives(type: .triangle, indexCount: 36, indexType: .uint32, indexBuffer: indices, indexBufferOffset: 0) }
        }
        e.endEncoding()
        // 3. Halo
        func plein(_ p: MTLRenderPipelineState, _ de: MTLTexture, _ vers: MTLTexture, _ garde: Bool = false) {
            let r = MTLRenderPassDescriptor(); r.colorAttachments[0].texture = vers; r.colorAttachments[0].loadAction = garde ? .load : .dontCare; r.colorAttachments[0].storeAction = .store
            let e = cb.makeRenderCommandEncoder(descriptor: r)!; e.setRenderPipelineState(p); e.setFragmentTexture(de, index: 0); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); e.endEncoding()
        }
        plein(pSeuil, hdr, halos[0]); for i in 1..<halos.count { plein(pReduit, halos[i - 1], halos[i]) }; for i in stride(from: halos.count - 1, to: 0, by: -1) { plein(pEtendAjoute, halos[i], halos[i - 1], true) }
        // 4. Finition
        let f = MTLRenderPassDescriptor(); f.colorAttachments[0].texture = sortie; f.colorAttachments[0].loadAction = .dontCare; f.colorAttachments[0].storeAction = .store
        let g = cb.makeRenderCommandEncoder(descriptor: f)!; g.label = "Finition"; g.setRenderPipelineState(pFinition)
        let sp = c.vp * SIMD4(c.oeil.x + c.soleil.x * 900, c.oeil.y + c.soleil.y * 900, c.oeil.z + c.soleil.z * 900, 1), vis: Float = sp.w > 0 && c.reglages.z < 0.5 ? max(0, 1 - max(abs(sp.x / sp.w), abs(sp.y / sp.w)) * 0.7) * c.soleil.w : 0
        var fi: [SIMD4<Float>] = [[sp.x / max(1e-3, sp.w) * 0.5 + 0.5, 0.5 - sp.y / max(1e-3, sp.w) * 0.5, vis, 0], [halo ? 1 : 0, Float(v.blessure), Float(v.voile), c.oeil.w]]
        g.setFragmentBytes(&fi, length: 32, index: 0); g.setFragmentTexture(hdr, index: 0); g.setFragmentTexture(halos[0], index: 1); g.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); g.endEncoding()
        presente(cb); cb.commit(); if attends { cb.waitUntilCompleted(); if let x = cb.error { print("Erreur Metal :", x) } }
    }
    private func quads(_ e: MTLRenderCommandEncoder, _ b: MTLBuffer, _ n: Int, _ org: SIMD4<Float>) {
        var o = org; e.setVertexBuffer(b, offset: 0, index: 0); e.setVertexBytes(&o, length: 16, index: 2); e.drawIndexedPrimitives(type: .triangle, indexCount: n * 6, indexType: .uint32, indexBuffer: indices, indexBufferOffset: 0); triangles += n * 2
    }
    /// Les cloches translucides se dessinent après le reste.
    private func serie(_ e: MTLRenderCommandEncoder, _ b: [(MTLBuffer, Int)?], claires: Bool? = nil) {
        for (k, x) in b.enumerated() { guard let x else { continue }; if let c = claires, (k == Forme.cloche.rawValue) != c { continue }
            e.setVertexBuffer(formes[k].0, offset: 0, index: 0); e.setVertexBuffer(x.0, offset: 0, index: 2); e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: formes[k].1, instanceCount: x.1); triangles += formes[k].1 / 3 * x.1 }
    }
    /// Projection de la lumière, calée sur les pixels de la carte pour que les ombres ne tremblent pas.
    private func projOmbre(_ c: Cadre, _ r: Float) -> M4 {
        let z = c.lampe, h: F3 = abs(z.y) > 0.98 ? [1, 0, 0] : [0, 1, 0]; func x(_ a: F3, _ b: F3) -> F3 { [a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x] }
        func u(_ a: F3) -> F3 { a / (a * a).sum().squareRoot() }
        let Z: F3 = [z.x, z.y, z.z], X = u(x(h, Z)), Y = x(Z, X), o: F3 = [c.oeil.x, c.oeil.y, c.oeil.z], pas = 2 * r / 2048
        let ox = ((o * X).sum() / pas).rounded() * pas, oy = ((o * Y).sum() / pas).rounded() * pas, oz = (o * Z).sum() + 140
        let vue = M4([X.x, Y.x, Z.x, 0], [X.y, Y.y, Z.y, 0], [X.z, Y.z, Z.z, 0], [-ox, -oy, -oz, 1])
        return .ortho(r, 1, 290) * vue
    }
    private static func plans(_ m: M4) -> [SIMD4<Float>] {
        func l(_ i: Int) -> SIMD4<Float> { [m.a[i], m.b[i], m.c[i], m.d[i]] }
        return [l(3) + l(0), l(3) - l(0), l(3) + l(1), l(3) - l(1), l(3) - l(2)].map { let n = ($0.x * $0.x + $0.y * $0.y + $0.z * $0.z).squareRoot(); return $0 / n }
    }
}
