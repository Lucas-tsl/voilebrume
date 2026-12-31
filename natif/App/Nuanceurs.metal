#include <metal_stdlib>
using namespace metal;

/// Valeurs communes à une image. Même disposition que `Cadre` dans Moteur.swift.
struct Cadre {
    float4x4 vp, ombre0, ombre1;
    float4 oeil;      // position, temps
    float4 soleil;    // direction, jour
    float4 lune;      // direction, nuit
    float4 zenith, haze, hazeSol, lumiere, ambHaut, ambBas;
    float4 cible;     // bloc visé, progression
    float4 reglages;  // portée, aurore, sous l'eau, ombres
    float4 droite, haut, avant;
    float4 lampe;     // direction de la lumière portée, inutilisé
};
constant float3 FN[6] = { float3(1,0,0), float3(-1,0,0), float3(0,1,0), float3(0,-1,0), float3(0,0,1), float3(0,0,-1) };
constant float3 FT[6] = { float3(0,1,0), float3(0,0,1), float3(0,0,1), float3(1,0,0), float3(1,0,0), float3(0,1,0) };
constant float3 FB[6] = { float3(0,0,1), float3(0,1,0), float3(1,0,0), float3(0,0,1), float3(0,1,0), float3(1,0,0) };
constexpr sampler rep(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
constexpr sampler lin(filter::linear, address::clamp_to_edge);
constexpr sampler cmp(filter::linear, address::clamp_to_edge, compare_func::less_equal);

static float h1(float3 p) { p = fract(p * .3183099 + .1); p *= 17.; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
static float n3(float3 x) {
    float3 i = floor(x), f = fract(x); f = f * f * (3. - 2. * f);
    return mix(mix(mix(h1(i), h1(i + float3(1,0,0)), f.x), mix(h1(i + float3(0,1,0)), h1(i + float3(1,1,0)), f.x), f.y),
               mix(mix(h1(i + float3(0,0,1)), h1(i + float3(1,0,1)), f.x), mix(h1(i + float3(0,1,1)), h1(i + float3(1,1,1)), f.x), f.y), f.z);
}
/// Souffle qui traverse le pays : de grandes rafales et un frémissement.
static float3 vent(float3 p, float t) {
    float r = .55 + .45 * sin(p.x * .11 + p.z * .07 - t * .9);
    return float3(sin(t * 1.7 + p.x * .9 + p.z * .6), .35 * sin(t * 2.3 + p.x * 1.3), cos(t * 1.4 + p.z * .8 - p.x * .4)) * r;
}
static float3 fondCiel(float3 d, constant Cadre &c) {
    float s = max(dot(d, c.soleil.xyz), 0.);
    float3 bas = mix(c.haze.rgb, c.hazeSol.rgb, pow(s, 5.) * .7);
    return mix(bas, c.zenith.rgb, pow(smoothstep(-.02, .85, d.y), .62));
}
static float3 brume(float3 col, float3 p, constant Cadre &c) {
    float3 v = p - c.oeil.xyz; float d = length(v);
    if (c.reglages.z > .5) return mix(float3(.02, .11, .15) * (.25 + c.soleil.w), col * float3(.55, .85, .95), exp(-d * .09));
    float f = 1. - exp(-pow(d / c.reglages.x * 1.35, 3.2));
    // Un voile léger s'amasse dans les vallées.
    f = max(f, (1. - smoothstep(34., 52., p.y)) * smoothstep(30., 190., d) * .35 * step(33.5, c.oeil.y));
    float3 h = mix(c.haze.rgb, c.hazeSol.rgb, pow(max(dot(v / d, c.soleil.xyz), 0.), 5.) * .7);
    return mix(col, h, f);
}
static float ombre(float3 p, float3 n, constant Cadre &c, depth2d_array<float> t) {
    if (c.reglages.w < .5) return 1.;
    float d = length(p - c.oeil.xyz); int k = d < 20. ? 0 : 1; float pas = k == 0 ? .022 : .09;
    float4 q = (k == 0 ? c.ombre0 : c.ombre1) * float4(p + n * pas * 2.2, 1.);
    float2 uv = q.xy * float2(.5, -.5) + .5;
    if (any(uv < 0.) || any(uv > 1.) || q.z > 1.) return 1.;
    float s = 0., px = 1. / 2048.;
    for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) s += t.sample_compare(cmp, uv + float2(i, j) * px * 1.2, k, q.z - .0006);
    return mix(s / 9., 1., smoothstep(70., 86., d));
}
struct Matiere { float3 alb; float3 n; float brillance; float emi; float ciel; float halo; float ao; float transl; };
static float3 eclaire(Matiere m, float3 p, constant Cadre &c, depth2d_array<float> to) {
    float cl = m.ciel * m.ciel, o = mix(.4, 1., m.ao), nl = dot(m.n, c.lampe.xyz);
    float dir = max(nl, 0.) + m.transl * max(-nl, 0.) * .6 + m.transl * .12;
    float s = dir > 0. ? ombre(p, m.n, c, to) * smoothstep(.5, .9, m.ciel) : 0.;
    float3 v = normalize(c.oeil.xyz - p);
    float3 amb = mix(c.ambBas.rgb, c.ambHaut.rgb, m.n.y * .5 + .5) * o * mix(.075, 1., cl);
    float d = length(p - c.oeil.xyz);
    amb += o * (float3(1., .66, .34) * pow(max(m.halo, 0.), 1.7) * .95 + float3(.75, .9, 1.) * .2 * (1. - smoothstep(1., 15., d)) * (1. - cl * c.soleil.w));
    float3 l = m.alb * (c.lumiere.rgb * dir * s + amb);
    float3 h = normalize(v + c.lampe.xyz); float e = exp2(3. + m.brillance * 6.);
    float f = .04 + .96 * pow(1. - max(dot(v, h), 0.), 5.);
    l += c.lumiere.rgb * s * max(nl, 0.) * pow(max(dot(m.n, h), 0.), e) * (e + 2.) * .125 * f * m.brillance;
    // Reflet du ciel sur les matières polies.
    float fr = pow(1. - max(dot(v, m.n), 0.), 5.) * m.brillance * m.brillance;
    l += fondCiel(reflect(-v, m.n), c) * fr * cl * .5;
    return l;
}

// MARK: blocs
struct VB { float4 pos [[position]]; float3 monde, loc, lum; float2 uv; int face [[flat]]; int masque [[flat]]; int couche [[flat]]; };
/// Position d'un sommet dans sa parcelle. Bit 4 du coin : pièce façonnée, x et z en huitièmes de bloc et huitièmes de y dans les bits 5 à 7. Sinon le bit 5 seul lève d'un demi-bloc (dalles).
static float3 lieu(uchar4 a) {
    int coin = a.w; float3 p = float3(a.xyz);
    if (coin & 16) { p.x /= 8.; p.z /= 8.; p.y += float(coin >> 5) / 8.; } else if (coin & 32) p.y += .5;
    return p;
}
static VB sommetBloc(uchar4 a, uchar4 b) {
    VB o; int coin = a.w; o.face = b.w & 7; o.masque = b.w >> 3; o.couche = b.x;
    o.uv = float2(coin & 1, (coin >> 1) & 1); o.lum = float3(b.y / 250., b.z / 250., float((coin >> 2) & 3) / 3.); o.loc = lieu(a);
    return o;
}
static float3 anime(float3 p, int couche, int face, float t) {
    if (couche == 10 || couche == 27) p += vent(p, t) * .045;
    if (couche == 28 && face == 2) p.y += -.13 + .035 * sin(p.x * .9 + t * 1.3) + .03 * sin(p.z * 1.2 - t * 1.05);
    return p;
}
vertex VB blocV(uint id [[vertex_id]], const device uchar4 *v [[buffer(0)]], constant Cadre &c [[buffer(1)]], constant float4 &org [[buffer(2)]]) {
    VB o = sommetBloc(v[id * 2], v[id * 2 + 1]);
    o.loc += org.xyz; o.monde = anime(o.loc, o.couche, o.face, c.oeil.w); o.pos = c.vp * float4(o.monde, 1.);
    return o;
}
/// Bloc tenu en main : dessiné avec une matrice, la texture suit le bloc.
vertex VB blocMainV(uint id [[vertex_id]], const device uchar4 *v [[buffer(0)]], constant Cadre &c [[buffer(1)]], constant float4x4 &m [[buffer(2)]]) {
    VB o = sommetBloc(v[id * 2], v[id * 2 + 1]);
    o.monde = (m * float4(o.loc - .5, 1.)).xyz; o.pos = c.vp * float4(o.monde, 1.); o.masque = 15;
    return o;
}
static float4 fragBloc(VB i, constant Cadre &c, texture2d_array<float> tc, texture2d_array<float> tr, depth2d_array<float> to, bool clair) {
    int f = i.face; float2 uv = f < 2 ? i.loc.zy : f < 4 ? i.loc.xz : i.loc.xy;
    // Trois dessins par matière : dessus, flanc, dessous.
    int ct = i.couche * 3 + (f == 2 ? 0 : f == 3 ? 2 : 1);
    float3 U = f < 2 ? float3(0,0,1) : float3(1,0,0), V = f == 2 || f == 3 ? float3(0,0,1) : float3(0,1,0);
    float4 tx = tc.sample(rep, uv, ct), rl = tr.sample(rep, uv, ct);
    bool eau = i.couche == 28;
    Matiere m; m.alb = tx.rgb; m.brillance = rl.a; m.ciel = i.lum.x; m.halo = i.lum.y; m.ao = i.lum.z; m.transl = (i.couche == 10 || i.couche == 27) ? .5 : 0.;
    // Arêtes libres adoucies : chaque bloc exposé paraît poli par le vent.
    float4 bord = float4((i.masque & 1) ? i.uv.x : 1., (i.masque & 2) ? 1. - i.uv.x : 1., (i.masque & 4) ? i.uv.y : 1., (i.masque & 8) ? 1. - i.uv.y : 1.);
    float4 kb = eau ? float4(0.) : 1. - smoothstep(0., .0625, bord);
    float3 incl = FT[f] * (kb.y - kb.x) + FB[f] * (kb.w - kb.z); float ar = max(max(kb.x, kb.y), max(kb.z, kb.w));
    float2 pente = (rl.rg - .502) * 2.;
    m.n = normalize(FN[f] + incl * .45 + (U * pente.x + V * pente.y) * .75);
    m.alb *= (1. + ar * .1) * mix(.72, 1.08, rl.b);
    // De larges nuances à l'échelle du paysage : la répétition des dalles ne se voit plus.
    if (tx.a < .05 && !eau) m.alb *= .94 + .12 * n3(i.monde * .11 + float(i.couche) * 7.);
    // Grandes variations de teinte, pour que deux prairies ne se ressemblent pas.
    if ((i.couche == 1 && f == 2) || i.couche == 10 || i.couche == 27) { float g = n3(i.loc * .055); m.alb *= mix(float3(.86, .95, .82), float3(1.16, 1.06, .84), g); }
    float t = c.oeil.w, cl = m.ciel * m.ciel;
    if (eau) {
        float3 v = normalize(c.oeil.xyz - i.monde); float2 q = i.monde.xz;
        float2 g = float2(0.); // somme de vagues : la pente sert de normale
        for (int k = 0; k < 5; k++) { float a = 1.1 + k * 2.4, fr = .8 * pow(1.75, float(k)); float2 d = float2(cos(a), sin(a)); g += d * cos(dot(q, d) * fr + t * (.9 + k * .45)) * .055; }
        g += (float2(n3(float3(q * 3., t * .8)), n3(float3(q * 3. + 9., t * .8))) - .5) * .16;
        float3 n = f == 2 ? normalize(float3(-g.x, 1., -g.y)) : FN[f]; if (dot(n, v) < 0.) n = -n;
        float fre = .02 + .98 * pow(1. - max(dot(n, v), 0.), 5.), s = ombre(i.monde, n, c, to) * smoothstep(.5, .9, m.ciel);
        float3 r = reflect(-v, n); r.y = abs(r.y); float3 fond = float3(.012, .075, .085) * (c.ambHaut.rgb * 2.2 * cl + c.lumiere.rgb * .5 * s) + float3(1., .6, .3) * m.halo * .05;
        float3 col = mix(fond, fondCiel(r, c) * cl, fre) + c.lumiere.rgb * s * pow(max(dot(r, c.lampe.xyz), 0.), 420.) * 9.;
        float pail = smoothstep(.72, .95, n3(float3(q * 2.1, t * .6))) * .05; col += pail * c.lumiere.rgb * s;
        return float4(brume(col, i.monde, c), mix(.62, .97, fre));
    }
    float3 col = eclaire(m, i.monde, c, to);
    float pouls = i.couche >= 12 && i.couche <= 24 ? .88 + .12 * sin(t * 1.8 + i.loc.x + i.loc.z) : 1.;
    col += tx.rgb * tx.a * mix(1.9, 1.0, c.soleil.w * cl) * pouls;
    float3 dc = abs(i.loc - FN[f] * .01 - c.cible.xyz);
    if (max(dc.x, max(dc.y, dc.z)) < .5) { float on = .5 + .5 * sin(length(i.uv - .5) * 22. - t * 14.); col += float3(.3, .7, .62) * (ar * .16 + .02 + c.cible.w * (.16 + on * .4)); }
    return float4(brume(col, i.monde, c), clair ? clamp(.36 + ar * .45 + pow(1. - abs(dot(m.n, normalize(c.oeil.xyz - i.monde))), 3.) * .4, 0., .95) : 1.);
}
fragment float4 blocF(VB i [[stage_in]], constant Cadre &c [[buffer(1)]], texture2d_array<float> tc [[texture(0)]], texture2d_array<float> tr [[texture(1)]], depth2d_array<float> to [[texture(2)]]) { return fragBloc(i, c, tc, tr, to, false); }
fragment float4 clairF(VB i [[stage_in]], constant Cadre &c [[buffer(1)]], texture2d_array<float> tc [[texture(0)]], texture2d_array<float> tr [[texture(1)]], depth2d_array<float> to [[texture(2)]]) { return fragBloc(i, c, tc, tr, to, true); }
struct VO { float4 pos [[position]]; };
vertex VO ombreV(uint id [[vertex_id]], const device uchar4 *v [[buffer(0)]], constant float4x4 &vp [[buffer(1)]], constant float4 &org [[buffer(2)]]) {
    uchar4 a = v[id * 2], b = v[id * 2 + 1]; return { vp * float4(anime(lieu(a) + org.xyz, b.x, b.w & 7, org.w), 1.) };
}

// MARK: herbes et feuilles
struct Brin { short x, y, z; ushort souple; uchar matiere, ciel, halo, alea; };
struct VH { float4 pos [[position]]; float3 monde, coul, n; float ciel, halo, pied; };
vertex VH brinV(uint id [[vertex_id]], const device Brin *v [[buffer(0)]], constant Cadre &c [[buffer(1)]], constant float4 &org [[buffer(2)]], constant float4 *coul [[buffer(3)]]) {
    Brin b = v[id]; VH o; float3 p = float3(b.x, b.y, b.z) / 256. + org.xyz; float s = b.souple / 255., al = b.alea / 255., t = c.oeil.w;
    bool feuille = b.matiere == 10 || b.matiere == 27;
    float d = length(p.xz - c.oeil.xz);
    o.pied = feuille ? 1. : s;
    p += vent(p, t) * (feuille ? .045 + s * .07 : s * .13);
    p += float3(sin(t * 5. + al * 40.), 0., cos(t * 4.3 + al * 40.)) * s * .018;
    // L'herbe s'écarte des pas du joueur.
    float3 q = p - (c.oeil.xyz - float3(0, 1.4, 0)); float l = length(q);
    if (!feuille && l < 1.1) p += float3(q.x, -.25, q.z) / max(l, .1) * (1.1 - l) * s * .45;
    o.monde = p; o.pos = c.vp * float4(p, 1.);
    // Trop loin : le sommet passe derrière le plan éloigné sans bouger à l'écran, pour ne jamais étirer un brin à demi masqué.
    if (al > 1. - smoothstep(46., 74., d)) o.pos.z = o.pos.w * 2.;
    float g = n3(p * .055); float3 k = coul[b.matiere].rgb; if (b.matiere != 8) k *= mix(float3(.86, .95, .82), float3(1.16, 1.06, .84), g);
    o.coul = k * (feuille ? .72 + al * .6 : mix(.62, 1.25, s) * (.85 + al * .3)); o.n = feuille ? normalize(float3(cos(al * 40.), .9, sin(al * 40.))) : float3(0, 1, 0);
    o.ciel = b.ciel / 250.; o.halo = b.halo / 250.;
    return o;
}
fragment float4 brinF(VH i [[stage_in]], constant Cadre &c [[buffer(1)]], depth2d_array<float> to [[texture(2)]]) {
    Matiere m; m.alb = i.coul; m.n = normalize(i.n); m.brillance = .1; m.emi = 0.; m.ciel = i.ciel; m.halo = i.halo; m.ao = mix(.45, 1., i.pied); m.transl = .75;
    return float4(brume(eclaire(m, i.monde, c, to), i.monde, c), 1.);
}

// MARK: créatures et objets, dessinés en série
struct Sommet { packed_float3 p, n; };
struct Piece { float4x4 m; float4 couleur, extra; };
struct VP { float4 pos [[position]]; float3 monde, n, coul, loc; float emi, alpha, ciel; };
static float3 bat(float3 p, constant Piece &k) {
    if (k.extra.z > .5) { float u = abs(p.x) / 3.5; p.y += sin(k.extra.w * 1.6 - u * 1.8) * u * 1.1; p.x *= 1. - .08 * u * (1. + sin(k.extra.w * 1.6 - u * 1.8)); }
    return p;
}
vertex VP pieceV(uint id [[vertex_id]], uint in [[instance_id]], const device Sommet *v [[buffer(0)]], constant Cadre &c [[buffer(1)]], constant Piece *ps [[buffer(2)]]) {
    constant Piece &k = ps[in]; VP o; float3 l = bat(float3(v[id].p), k), n = float3(v[id].n);
    float3 a = k.m[0].xyz, b = k.m[1].xyz, d = k.m[2].xyz;
    o.loc = l; o.monde = (k.m * float4(l, 1.)).xyz; o.n = a * n.x / dot(a, a) + b * n.y / dot(b, b) + d * n.z / dot(d, d);
    o.pos = c.vp * float4(o.monde, 1.); o.coul = k.couleur.rgb; o.emi = k.couleur.a; o.alpha = k.extra.x; o.ciel = k.extra.y;
    return o;
}
fragment float4 pieceF(VP i [[stage_in]], bool face [[front_facing]], constant Cadre &c [[buffer(1)]], depth2d_array<float> to [[texture(2)]]) {
    float3 v = normalize(c.oeil.xyz - i.monde); Matiere m; m.n = normalize(i.n); if (dot(m.n, v) < 0.) m.n = -m.n;
    m.alb = i.coul * (.9 + .2 * n3(i.loc * 9.)); m.brillance = .3; m.emi = 0.; m.ciel = i.ciel; m.halo = 0.; m.ao = .92; m.transl = i.alpha < 1. ? .8 : .15;
    float bord = pow(1. - max(dot(m.n, v), 0.), 3.);
    float3 col = eclaire(m, i.monde, c, to) + i.coul * i.emi + i.coul * bord * .22 * (c.ambHaut.rgb * 2. * i.ciel);
    return float4(brume(col, i.monde, c), mix(i.alpha, 1., bord * .6));
}
vertex VO pieceOmbreV(uint id [[vertex_id]], uint in [[instance_id]], const device Sommet *v [[buffer(0)]], constant float4x4 &vp [[buffer(1)]], constant Piece *ps [[buffer(2)]]) {
    return { vp * ps[in].m * float4(bat(float3(v[id].p), ps[in]), 1.) };
}
/// Colonne de lumière au-dessus d'un phare vivant.
vertex VP faisceauV(uint id [[vertex_id]], uint in [[instance_id]], const device Sommet *v [[buffer(0)]], constant Cadre &c [[buffer(1)]], constant float4 *ph [[buffer(2)]]) {
    VP o; float3 l = float3(v[id].p), n = float3(v[id].n); float r = mix(1.1, .35, l.y); o.loc = l; o.n = n;
    o.monde = ph[in].xyz + float3(l.x * r, l.y * 90., l.z * r); o.pos = c.vp * float4(o.monde, 1.); o.coul = 0.; o.emi = 0.; o.alpha = 1.; o.ciel = 1.; return o;
}
fragment float4 faisceauF(VP i [[stage_in]], constant Cadre &c [[buffer(1)]]) {
    float r = abs(dot(normalize(i.n.xz), normalize((c.oeil.xyz - i.monde).xz))), o = .7 + .3 * sin(i.loc.y * 40. - c.oeil.w * 3.), y = i.loc.y;
    return float4(mix(float3(1., .55, .16), float3(.25, 1., .75), y) * r * r * o * pow(max(1. - y, 0.), 1.6) * smoothstep(0., .1, y) * .42, 0.);
}

// MARK: ciel et poussières
struct VE { float4 pos [[position]]; float2 uv; };
vertex VE ecranV(uint id [[vertex_id]]) { float2 p = float2((id << 1) & 2, id & 2); VE o; o.uv = float2(p.x, 1. - p.y); o.pos = float4(p * 2. - 1., 1., 1.); return o; }
fragment float4 cielF(VE i [[stage_in]], constant Cadre &c [[buffer(1)]]) {
    float2 p = float2(i.uv.x, 1. - i.uv.y) * 2. - 1.; float3 d = normalize(c.avant.xyz + c.droite.xyz * p.x + c.haut.xyz * p.y); float t = c.oeil.w, nuit = c.lune.w;
    if (c.reglages.z > .5) return float4(float3(.02, .11, .15) * (.25 + c.soleil.w), 1.);
    float s = max(dot(d, c.soleil.xyz), 0.); float3 col = fondCiel(d, c);
    // Nuages d'altitude, étirés par le vent et bordés de lumière.
    float2 q = d.xz / (max(d.y, 0.) + .16);
    float r = n3(float3(q.x * .9 + t * .012, q.y * 2.6, 2.)) * .5 + n3(float3(q.x * 2.4 + t * .02, q.y * 7., 5.)) * .3 + n3(float3(q * 9. + t * .03, 8.)) * .2;
    float nu = smoothstep(.5, .78, r) * smoothstep(.01, .22, d.y);
    float3 cn = mix(c.haze.rgb, c.hazeSol.rgb, .35 + .5 * pow(s, 3.)) * 1.18; col = mix(col, cn, nu * .72);
    col += c.hazeSol.rgb * (smoothstep(.9988, .9993, s) * 9. + pow(s, 260.) * .9 + pow(s, 12.) * .09) * smoothstep(-.12, .02, c.soleil.y) * (1. - nu * .7);
    float l = dot(d, c.lune.xyz), an = smoothstep(.9935, .9940, l) * (1. - smoothstep(.9952, .9957, l));
    col += float3(.6, .85, .95) * (smoothstep(.9975, .9979, l) * 1.3 + an * .5 + pow(max(l, 0.), 60.) * .07) * nuit * (1. - nu * .6);
    float3 g = floor(d * 190.); float e = h1(g); float2 loin = abs(fract(d.xy * 190.) - .5);
    col += step(.9965, e) * nuit * smoothstep(.02, .3, d.y) * (.5 + .5 * sin(t * 2. + e * 9000.)) * (1. - nu) * (1. - smoothstep(.1, .5, max(loin.x, loin.y))) * float3(1.1, 1.2, 1.4);
    float a = n3(float3(q * .8, t * .05)), b = (1. - smoothstep(0., .16, abs(a - .5))) * smoothstep(.08, .35, d.y) * (1. - smoothstep(.6, .95, d.y));
    col += mix(float3(.04, 1., .5), float3(.65, .12, 1.), n3(float3(q, 3.))) * b * c.reglages.y * (.05 + .55 * nuit);
    return float4(col, 1.);
}
struct VPt { float4 pos [[position]]; float2 uv; float a; };
vertex VPt poussiereV(uint id [[vertex_id]], uint in [[instance_id]], constant Cadre &c [[buffer(1)]]) {
    float3 r = float3(h1(float3(in, 1, 7)), h1(float3(in, 5, 3)), h1(float3(in, 9, 2))), b = float3(44., 26., 44.); float t = c.oeil.w;
    float3 p = r * b + float3(sin(t * .3 + r.y * 20.), t * .3, cos(t * .25 + r.x * 20.)); float3 w = p - c.oeil.xyz; w = w - b * floor(w / b) - b * .5;
    float2 k = float2(id & 1, id >> 1) * 2. - 1.; float d = length(w), sz = .022 + .02 * c.lune.w;
    VPt o; o.uv = k; o.a = (.4 + .6 * sin(t * 1.5 + r.z * 50.)) * (1. - smoothstep(9., 20., d)) * smoothstep(.8, 2., d);
    o.pos = c.vp * float4(c.oeil.xyz + w + (normalize(c.droite.xyz) * k.x + normalize(c.haut.xyz) * k.y) * sz, 1.); return o;
}
fragment float4 poussiereF(VPt i [[stage_in]], constant Cadre &c [[buffer(1)]]) {
    return float4(mix(c.hazeSol.rgb * .5, float3(.5, 1.9, 1.2), c.lune.w) * (1. - smoothstep(0., 1., length(i.uv))) * max(i.a, 0.) * mix(.35, 1., c.lune.w), 0.);
}

// MARK: finition
fragment float4 seuilF(VE i [[stage_in]], texture2d<float> t [[texture(0)]]) {
    float2 px = 1. / float2(t.get_width(), t.get_height()); float3 s = 0.; float w = 0.;
    for (int k = 0; k < 4; k++) { float3 c = min(t.sample(lin, i.uv + (float2(k & 1, k >> 1) * 2. - 1.) * px).rgb, 30.); float m = max(c.r, max(c.g, c.b)), p = 1. / (1. + m); s += c * smoothstep(.85, 1.6, m) * p; w += p; }
    return float4(s / w, 1.);
}
fragment float4 reduitF(VE i [[stage_in]], texture2d<float> t [[texture(0)]]) {
    float2 px = 1. / float2(t.get_width(), t.get_height()); float3 s = t.sample(lin, i.uv).rgb * 4.;
    for (int k = 0; k < 4; k++) s += t.sample(lin, i.uv + (float2(k & 1, k >> 1) * 2. - 1.) * px).rgb; return float4(s / 8., 1.);
}
fragment float4 etendF(VE i [[stage_in]], texture2d<float> t [[texture(0)]]) {
    float2 px = 1. / float2(t.get_width(), t.get_height()); float3 s = 0.;
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) s += t.sample(lin, i.uv + float2(x, y) * px).rgb * (2 - abs(x)) * (2 - abs(y)); return float4(s / 16., 1.);
}
struct Finition { float4 soleil; float4 effets; }; // position écran, visibilité, - | halo, blessure, voile, temps
fragment float4 finitionF(VE i [[stage_in]], constant Finition &f [[buffer(0)]], texture2d<float> t [[texture(0)]], texture2d<float> b [[texture(1)]]) {
    float2 uv = i.uv; float3 c = t.sample(lin, uv).rgb + b.sample(lin, uv).rgb * f.effets.x * .16;
    if (f.soleil.z > 0.) { // rayons du soleil entre les feuillages
        float2 p = uv, d = (f.soleil.xy - uv) / 20.; float3 r = 0.; float w = 1., j = fract(52.98 * fract(dot(i.pos.xy, float2(.067, .0058)))); p += d * j;
        for (int k = 0; k < 20; k++) { r += min(b.sample(lin, p).rgb, 4.) * w; w *= .93; p += d; } c += r / 20. * f.soleil.z * f.effets.x * .22;
    }
    c *= 1.08 / .6;
    const float3x3 A = float3x3(float3(.59719, .076, .0284), float3(.35458, .90834, .13383), float3(.04823, .01566, .83777)), B = float3x3(float3(1.60475, -.10208, -.00327), float3(-.53108, 1.10813, -.07276), float3(-.07367, -.00605, 1.07602));
    c = A * c; c = (c * (c + .0245786) - .000090537) / (c * (.983729 * c + .432951) + .238081); c = saturate(B * c);
    float2 k = uv - .5; float vi = dot(k, k); c *= 1. - vi * .42;
    c = mix(c, float3(.55, .05, .06), f.effets.y * smoothstep(.12, .5, vi)); c = mix(c, float3(.93, .96, .97), f.effets.z);
    c += (fract(52.9829 * fract(dot(i.pos.xy, float2(.06711, .00584)))) - .5) / 255.;
    return float4(c, 1.);
}
