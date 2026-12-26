"""Kusy stavebniho materialu (co se bere z hromady, nosi v ruce, vozi a lezi na stole) + paleta.

  B -b --factory-startup -t 6 --python-exit-code 1 --python materialy.py -- stavba [slozka na detaily]
  ... -- kontrola   znovu nacte vsechna GLB, porovna s JSON a s def.size

Zde (Blender): x doprava, y DOPREDU, z nahoru. V Robloxu (x, z, -y): predek = -Z.
POZOR: pocatek je STRED krabice def.size (ne zem). Kazdy kus se nakonec dorovna presne na def.size - 0.004.
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import X, Y, Z, deska, jed, kvadr, lezato, objekt, potah, slupka, v, zmer
from stroj import valec

VEN = os.path.join(T.KOREN, "materialy")
VULE = .004                                 # o kolik je kus mensi nez krabice, aby ji nikdy nepresahl
# id: (velikost v Robloxu x y z, nejvic trojuhelniku, nejvic dilu)
KUSY = {
    "prkna": ((.7, .2, 2.6), 260, 2), "drevo": ((.5, .5, 2.6), 260, 2), "kamen": ((.9, .6, .9), 260, 2),
    "kachle": ((1.1, .2, 1.1), 260, 2), "hlina": ((.9, .7, .9), 260, 2), "drny": ((1.2, .4, 1.2), 260, 3),
    "slama": ((.8, .6, 1.8), 260, 2), "koliky": ((.4, .4, 2.6), 260, 3), "latka": ((1.4, .3, 1.1), 260, 2),
    "raw_prkna": ((.8, .8, 2.6), 260, 2), "raw_drevo": ((.95, .95, 2.8), 260, 2), "raw_kamen": ((1.15, .95, 1.1), 260, 2),
    "paleta": ((4, .4, 3.6), 500, 2),
}
DILY = {  # dil: (material v Robloxu, RGB, drsnost, kovovost jen pro nahled)
    "prkna_drevo": ("Wood", (190, 134, 80), .75, 0), "prkna_tmava": ("SmoothPlastic", (112, 74, 44), .8, 0),
    "drevo_tram": ("Wood", (132, 88, 52), .8, 0), "drevo_svetla": ("Wood", (212, 160, 104), .75, 0),
    "kamen_kvadr": ("Slate", (150, 146, 140), .85, 0), "kamen_svetla": ("Slate", (188, 184, 176), .85, 0),
    "kachle_glazura": ("SmoothPlastic", (120, 204, 232), .22, 0), "kachle_svetla": ("SmoothPlastic", (240, 249, 250), .35, 0),
    "hlina_hrouda": ("SmoothPlastic", (196, 138, 92), .4, 0), "hlina_tahy": ("SmoothPlastic", (222, 168, 120), .3, 0),
    "drny_trava": ("Grass", (98, 150, 66), .9, 0), "drny_hlina": ("Ground", (116, 80, 52), .95, 0), "drny_stebla": ("SmoothPlastic", (134, 188, 80), .8, 0),
    "slama_snop": ("SmoothPlastic", (220, 184, 98), .85, 0), "slama_provaz": ("Fabric", (150, 98, 54), .9, 0),
    "koliky_drevo": ("Wood", (164, 110, 64), .75, 0), "koliky_hrot": ("SmoothPlastic", (54, 44, 40), .8, 0), "koliky_provaz": ("Fabric", (226, 202, 152), .9, 0),
    "latka_latka": ("Fabric", (205, 70, 62), .95, 0), "latka_pruhy": ("Fabric", (250, 241, 220), .95, 0),
    "raw_prkna_kura": ("Wood", (134, 90, 56), .9, 0), "raw_prkna_rez": ("Wood", (228, 184, 126), .75, 0),
    "raw_drevo_kura": ("Wood", (96, 66, 42), .9, 0), "raw_drevo_rez": ("Wood", (218, 168, 108), .75, 0),
    "raw_kamen_balvan": ("Slate", (118, 116, 114), .9, 0), "raw_kamen_mech": ("Grass", (108, 142, 70), .95, 0),
    "paleta_prkna": ("Wood", (172, 122, 74), .8, 0), "paleta_tmava": ("Wood", (110, 76, 48), .85, 0),
}

# ------------------------------------------------------------------ male tvary


def cocka(stred, smer, normala, delka, sirka, vyska):
    """Placata osmistena supinka (8 troj.): lezi na plose, vycniva o vysku."""
    s, d, n = v(*stred), jed(v(*smer)), v(*normala); n = jed(n - (n @ d) * d); b = np.cross(n, d)
    P = [s + d * delka / 2, s + b * sirka / 2, s - d * delka / 2, s - b * sirka / 2, s + n * vyska, s - n * max(vyska, .012)]
    return slupka(P, [(i, (i + 1) % 4, 4) for i in range(4)] + [((i + 1) % 4, i, 5) for i in range(4)])


def steblo(pata, spicka, sirka, bok):
    """Ctyrsten (4 troj.) od paty ke spicce."""
    p, q, b = v(*pata), v(*spicka), jed(v(*bok)); o = jed(q - p); h = np.cross(o, b)
    return slupka([p - b * sirka / 2, p + b * sirka / 2, p + h * sirka * .7, q], [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)])


def hrebik(p, r, h):
    """Nizky ctyrboky jehlan (6 troj.)."""
    p = v(*p); return slupka([p + X * r, p + Y * r, p - X * r, p - Y * r, p + Z * h], [(0, 1, 2, 3)] + [(i, (i + 1) % 4, 4) for i in range(4)])


def had(body, sirky, nahoru, vyska):
    """Hrebinek se stesnim prurezem po lomene care, konce do spicky."""
    B = [v(*b) for b in body]; m = len(B); V = [B[0]]; F = []
    for i in range(1, m - 1):
        t = jed(B[i + 1] - B[i - 1]); b = jed(np.cross(nahoru, t))
        V += [B[i] + b * sirky[i - 1] / 2, B[i] + v(*nahoru) * vyska, B[i] - b * sirky[i - 1] / 2]
    V.append(B[-1]); k = m - 2; konec = len(V) - 1
    for j in range(3):
        l = (j + 1) % 3
        F += [(0, 1 + j, 1 + l), (konec, 1 + (k - 1) * 3 + l, 1 + (k - 1) * 3 + j)]
        F += [(1 + a * 3 + j, 1 + a * 3 + l, 4 + a * 3 + l, 4 + a * 3 + j) for a in range(k - 1)]
    return slupka(V, F)


def obal(body, slouceni=0):
    """Konvexni obal bodu = fasetovany kamen."""
    bm = bmesh.new()
    for p in body: bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[q for q in bm.verts if not q.link_faces], context="VERTS")
    if slouceni: bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(slouceni), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    d = [tuple(q.co) for q in bm.verts], [tuple(q.index for q in f.verts) for f in bm.faces]
    bm.free(); return d


def vrstva(telo, vyber, ven, kraj=.35, zmensi=0.0):
    """Uzavrena tenka vrstva na vybranych plochach telesa; vyber(stred, normala) -> bool."""
    V, F = [v(*p) for p in telo[0]], telo[1]
    nor = [jed(np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])) for f in F]
    S = [f for f, n in zip(F, nor) if vyber((V[f[0]] + V[f[1]] + V[f[2]]) / 3, n)]
    # souvisle kusy, kazdy zvlast (spolecny jen roh by nebyl uzavrena sit)
    casti = []
    while S:
        c = [S.pop()]; pridano = True
        while pridano:
            pridano = False
            for f in S[:]:
                if any(len(set(f) & set(g)) == 2 for g in c): c.append(f); S.remove(f); pridano = True
        casti.append(c)
    ven_s = []
    for c in casti:
        hr = [(f[i], f[(i + 1) % 3]) for f in c for i in range(3)]; okraj = [e for e in hr if e[::-1] not in hr]; na_okraji = {a for e in okraj for a in e}
        ids = sorted({a for f in c for a in f}); st = np.mean([V[a] for a in ids], 0); W = []; m = {a: i for i, a in enumerate(ids)}; k = len(ids)
        N = {a: jed(sum(nor[i] for i, f in enumerate(F) if a in f and f in c)) for a in ids}
        for zn in (1, -1):
            for a in ids:
                p = V[a] + (st - V[a]) * (zmensi if a in na_okraji else 0)
                W.append(p + N[a] * (ven * (kraj if a in na_okraji else 1) if zn > 0 else -.02))
        G = [tuple(m[a] for a in f) for f in c] + [tuple(m[a] + k for a in f[::-1]) for f in c] + [(m[a], m[a] + k, m[b] + k, m[b]) for a, b in okraj]
        ven_s.append(slupka(W, G))
    return ven_s


def rez(stred, osa, R, n, tl=.03, prstenec=(.50, .66), hloubka=.0, fi=0.0, zplosti=1.0):
    """Svetly konec klady: terc + mezikruzi, mezi nimi zustane tmavy letokruh. Dva kusy, 3-hranny prurez."""
    s, o = v(*stred), jed(v(*osa)); a = X; b = np.cross(o, a)
    kr = lambda r, h: [s + a * r * math.cos(fi + 2 * math.pi * i / n) + b * r * math.sin(fi + 2 * math.pi * i / n) * zplosti + o * h for i in range(n)]
    p, q = prstenec
    me = potah([kr(R * q, -hloubka), kr(R, -hloubka), kr(R * (q + 1) / 2, -tl)], dokola=True)
    T_ = kr(R * p, 0) + [s - o * tl]
    te = slupka(T_, [tuple(range(n))] + [(i, (i + 1) % n, n) for i in range(n)])
    return [me, te]


def kmen(rady, n, rnd, hrbol, R):
    """Kura: prstence (y, polomer) s vroubky (stridave polomery) a nahodou."""
    vr = [1 - hrbol if i % 2 else 1 for i in range(n)]; P = []
    for k, (y, r) in enumerate(rady):
        kraj = k in (0, len(rady) - 1)
        P.append([v(math.cos(f) * r * q, y, math.sin(f) * r * q) for i in range(n) for f in [2 * math.pi * i / n + (0 if kraj else rnd.uniform(-.07, .07))] for q in [vr[i] * (1 if kraj else rnd.uniform(.95, 1.03))]])
    return potah(P)


# ------------------------------------------------------------------ kusy


def prkna():
    # obrys s vystipanymi konci; vystipnuti jsou na obou koncich jina
    o = [(-.35, -1.24), (-.29, -1.30), (-.05, -1.30), (.03, -1.16), (.12, -1.28), (.35, -1.26),
         (.35, 1.22), (.29, 1.30), (.15, 1.29), (.06, 1.14), (-.03, 1.30), (-.35, 1.26)]
    telo = deska(o, .19, .028, lezato(-.004))
    t = .091; D = []
    for x, y, d, s in ((-.17, .28, 1.15, .035), (.14, -.42, 1.0, .035), (.04, .62, .62, .026), (-.10, -.72, .55, .028)):
        D.append(cocka((x, y, t), (.03 if x > 0 else -.02, 1, 0), Z, d, s, .006))
    for sx in (-1, 1):
        for sy in (-1, 1): D.append(valec((sx * .20, sy * 1.03 - .02 * sx, t - .02), Z, [(.044, 0), (.032, .029)], 5))
    D.append(valec((.19, .36, t - .02), Z, [(.062, 0), (.050, .024)], 6))       # suk
    return dict(prkna_drevo=[telo], prkna_tmava=D)


def drevo():
    """Otesany tram: zkosene rohy ruzne siroke, na bocich svetle stopy po sekere."""
    r = random.Random(4); P = []
    for k, y in enumerate((-1.29, -1.24, -.42, .40, 1.24, 1.29)):
        a = .25 - (.03 if k in (0, 5) else 0); q = []
        for i, (sx, sy) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
            c, h = r.uniform(.06, .11), a - r.uniform(0, .014)
            roh = [(sx * (h - c), sy * h), (sx * h, sy * (h - c))]
            q += roh if sx * sy < 0 else roh[::-1]
        P.append([v(x, y, z) for x, z in q])
    S = []
    for s in (-1, 1): S += rez((0, s * 1.30, 0), Y * s, .205, 8, tl=.04, prstenec=(.44, .66), fi=math.pi / 8)
    for st, n, sm, dl in (((.04, .55, .245), Z, (.35, 1, 0), .46), ((-.05, -.62, .245), Z, (.3, 1, 0), .34),
                          ((-.245, .72, .02), -X, (0, 1, .28), .52), ((-.245, -.45, -.02), -X, (0, 1, .3), .36), ((.245, .15, 0), X, (0, 1, -.3), .5)):
        S.append(cocka(st, sm, n, dl, .06, .004))
    return dict(drevo_tram=[potah(P)], drevo_svetla=S)


def kamen_telo(vel, zkos, rnd, trs):
    """Kvadr z obalu: v kazdem rohu tri body, takze ma zkosene hrany i rohy, a nahodne posunuti."""
    a = v(*vel) / 2; B = []
    for s in ((x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)):
        for o in range(3):
            c = [a[i] - (0 if i == o else rnd.uniform(*zkos)) for i in range(3)]; c[o] -= rnd.uniform(0, trs)
            B.append([s[i] * c[i] for i in range(3)])
    return obal(B)


def kamen():
    telo = kamen_telo((.9, .9, .6), (.07, .13), random.Random(11), .025)
    S = vrstva(telo, lambda s, n: abs(n).max() < .9 and n[2] > -.35 and (s[0] * 7 + s[1] * 5) % 1 < .75, .007, kraj=1)
    for st, n, sm in (((.12, .10, .285), Z, (1, .7, 0)), ((-.14, -.10, .285), Z, (1, .7, 0)), ((.02, -.24, .285), Z, (1, .7, 0)), ((-.435, .1, .0), -X, (0, 1, .7)), ((-.435, -.16, -.06), -X, (0, 1, .7))):
        S.append(cocka(st, sm, n, .22, .045, .006))
    return dict(kamen_kvadr=[telo], kamen_svetla=S)


def zaobleny(a, c, z, n=3, b=None):
    """Zaobleny ctverec: pulka strany a, polomer rohu c, v kazdem rohu n bodu."""
    b = a if b is None else b
    return [v(sx * (a - c) + c * math.cos(f), sy * (b - c) + c * math.sin(f), z)
            for sx, sy, f0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)) for i in range(n) for f in [math.radians(f0 + 90 * i / (n - 1))]]


def kachle():
    glazura = potah([zaobleny(.535, .10, -.045, 4), zaobleny(.55, .115, -.01, 4), zaobleny(.55, .115, .045, 4), zaobleny(.515, .10, .082, 4), zaobleny(.44, .07, .093, 4)])
    S = [potah([zaobleny(.50, .09, -.10), zaobleny(.525, .10, -.04)])]
    # odlesk: dva sikme pruhy a tecka
    na = lezato(.090); s = lambda x, y, d, w: [(x - d / 2 - w / 2, y - d / 2 + w / 2), (x - d / 2 + w / 2, y - d / 2 - w / 2), (x + d / 2 + w / 2, y + d / 2 - w / 2), (x + d / 2 - w / 2, y + d / 2 + w / 2)]
    S += [deska(s(-.17, .17, .34, .10), .018, 0, na), deska(s(-.03, .03, .22, .045), .018, 0, na)]
    S.append(valec((.30, -.30, .08), Z, [(.045, 0), (.035, .019)], 6))
    return dict(kachle_glazura=[glazura], kachle_svetla=S)


def hlina():
    """Vlhka hrouda: hranata, oblych hran, po stranach a nahore siroke tahy lzici."""
    r = random.Random(8); n = 12; P = []
    for z, q in ((-.35, .84), (-.27, .97), (-.02, 1.0), (.20, .96), (.30, .86), (.345, .64)):
        rada = []
        for i in range(n):
            f = 2 * math.pi * (i + .5) / n; e = 2 / 4.6; k = q * .45 * r.uniform(.965, 1.02)
            rada.append(v(k * math.copysign(abs(math.cos(f)) ** e, math.cos(f)), k * math.copysign(abs(math.sin(f)) ** e, math.sin(f)), z + (r.uniform(-.02, .02) if -.3 < z < .29 else 0)))
        P.append(rada)
    telo = potah(P); S = []
    from mathutils.bvhtree import BVHTree
    B = BVHTree.FromPolygons(telo[0], telo[1])
    def tah(no, bo, a, b, prohnuti, sir):            # siroky plochy tah z a do b (souradnice bo, kolmo), promitnuty na povrch
        ko = np.cross(no, bo); body = []
        for q in (0, .22, .6, 1):
            c = v(*a) + (v(*b) - v(*a)) * q; o = no * 2 + bo * c[0] + ko * (c[1] + prohnuti * 4 * q * (1 - q)); h = B.ray_cast(Vector(o), Vector(-no))[0]; body.append(v(*h) + no * .001)
        return had(body, (sir, sir * .8), no, .014)
    for no in (X, Y, -X, -Y):
        bo = np.cross(Z, no); S.append(tah(no, bo, (-.29, -.04), (.27, .11), .05, .13))
        S.append(tah(no, bo, (.25, -.18), (-.20, -.17), -.03, .09))
    S += [tah(Z, Y, (-.27, -.10), (.25, -.05), .05, .13), tah(Z, Y, (.22, .13), (-.22, .10), .04, .10)]
    return dict(hlina_hrouda=[telo], hlina_tahy=S)


def drny():
    r = random.Random(5)
    def body(a, z):                                  # ctverec se seriznutymi rohy, 16 bodu rovnomerne po obvodu
        return [no * a + np.cross(Z, no) * a * f + Z * z for no in (X, Y, -X, -Y) for f in (-.80, -.27, .27, .80)]
    spod = [p + Z * ((-.075 if i % 2 else .045) * r.uniform(.75, 1.2)) for i, p in enumerate(body(.58, .0))]
    trava = potah([spod, [p + v(0, 0, r.uniform(-.012, .012)) for p in body(.59, .085)], body(.53, .125)])
    zem = potah([[p + v(*[r.uniform(-.015, .015) for _ in range(2)], 0) for p in zaobleny(.50, .14, -.20, 2)], [p + v(0, 0, r.uniform(-.03, .03)) for p in zaobleny(.56, .15, -.11, 2)], zaobleny(.545, .15, .06, 2)])
    S = []
    for i in range(24):                              # stebla po obvodu, spicky ven a nahoru
        q = (i + r.uniform(-.25, .25)) / 24 * 4; k, f = int(q) % 4, (q % 1) * 2 - 1
        no = [X, Y, -X, -Y][k]; b = np.cross(Z, no); p = (no + b * f) * .50 * (1 - .10 * abs(f) ** 6)
        t = p + no * r.uniform(.03, .085) + b * r.uniform(-.07, .07)
        S.append(steblo((p[0], p[1], .10), (t[0], t[1], r.uniform(.175, .20)), r.uniform(.09, .13), b))
    for x, y in ((.1, .14), (-.24, -.05), (.2, -.24)):
        for s in (-1, 1): S.append(steblo((x + s * .03, y, .115), (x + s * .08, y + .02 * s, .195), .09, (r.uniform(-.4, .4), 1, 0)))
    return dict(drny_trava=[trava], drny_hlina=[zem], drny_stebla=S)


def slama():
    r = random.Random(3); n = 14; P = []
    def prst(y, q, vr, tr=0):
        o = []
        for i in range(n):
            f = 2 * math.pi * i / n; e = 2 / 2.7; k = q * ((1 - vr) if i % 2 else 1)
            o.append(v(.40 * k * math.copysign(abs(math.cos(f)) ** e, math.cos(f)), y + (r.uniform(-tr, tr) if tr else 0), .30 * k * math.copysign(abs(math.sin(f)) ** e, math.sin(f))))
        return o
    P = [prst(-.80, .97, .16, .05), prst(-.16, .80, .08), prst(.16, .80, .08), prst(.80, .97, .16, .05)]
    S = [potah(P)]
    for s in (-1, 1):                                # rozcuchane konce
        for i in range(6):
            f = 2 * math.pi * (i + r.uniform(0, .5)) / 6; k = .72 if i % 3 else .30
            x, z = .40 * k * math.cos(f), .30 * k * math.sin(f)
            S.append(steblo((x, s * .70, z), (x * 1.2, s * r.uniform(.84, .90), z * 1.2), .13, (math.sin(f), 0, -math.cos(f) + .01)))
    pas = []
    for p in prst(0, .80, .04):
        o = jed(v(p[0], 0, p[2])); pas.append([p - o * .03 - Y * .075, p + o * .055, p - o * .03 + Y * .075])
    R = [potah(pas, dokola=True)]
    R.append(cocka((-.05, 0, .285), (1, .25, 0), Z, .17, .15, .018))
    for s in (-1, 1): R.append(steblo((-.05, s * .02, .27), (-.05 - .16, s * .17, .275), .05, (0, 0, 1)))
    return dict(slama_snop=S, slama_provaz=R)


def koliky():
    r = random.Random(2); n = 8; fi = math.pi / 8; P = []
    kr = lambda y, q, j=0: [v(math.cos(fi + 2 * math.pi * i / n) * q * k, y, math.sin(fi + 2 * math.pi * i / n) * q * k) for i in range(n) for k in [1 + r.uniform(-j, j)]]
    R = .2 / math.cos(fi)
    D = [potah([kr(-1.30, R * .84, .03), kr(-1.21, R, .02), kr(-1.02, R * .80, .02), kr(.62, R * .84), kr(.80, R * .74)])]
    H = [potah([kr(.70, R * .70), kr(.66, R * .87), kr(.80, R * .80, .03), kr(1.30, R * .12)])]
    L = []
    for y in (-.865, -.695):
        L.append(valec((0, y, 0), Y, [(.14, -.045), (R, .035), (.14, .115)], 8, True))
    L.append(cocka((-.03, -.72, .18), (1, .3, 0), Z, .17, .15, .018))
    for s in (-1, 1): L.append(steblo((-.03 + s * .02, -.66, .160), (-.03 + s * .07, -.36, .172), .06, (0, 0, 1)))
    return dict(koliky_drevo=D, koliky_hrot=H, koliky_provaz=L)


def latka():
    """Slozena latka: tri vrstvy, prehyby na bocich +-X (prave je hrac vidi v ruce)."""
    prof = [(-.62, -.145), (-.10, -.15), (.62, -.145), (.695, -.10), (.60, -.052), (.665, 0), (.60, .052), (.695, .098), (.61, .148), (.05, .136), (-.61, .148), (-.70, .075), (-.60, .0), (-.675, -.07)]
    m = lambda y, kx=1.0, kz=1.0, d=0.0: [v(x * kx + math.copysign(d, x), y, z * kz + math.copysign(d, z) if z else 0) for x, z in prof]
    D = [potah([m(-.55, .965, .84), m(-.50), m(0, .992, .97), m(.50), m(.55, .965, .84)])]
    S = [potah([m(a, d=-.012), m(a + .015, d=.007), m(b - .015, d=.007), m(b, d=-.012)][1:3]) for a, b in ((.17, .37), (.05, .11))]
    return dict(latka_latka=D, latka_pruhy=S)


def raw_prkna():
    r = random.Random(6)
    D = [kmen([(-1.285, .37), (-1.18, .40), (1.18, .40), (1.285, .37)], 14, r, .19, .4)]
    S = []
    for s in (-1, 1): S += rez((0, s * 1.30, 0), Y * s, .305, 8, tl=.05, prstenec=(.46, .62))
    # odrena kura: svetle sramy podel klady, na bocich +-X i nahore
    for f, y, d, w in ((180, .55, .66, .08), (77.1, -.1, .55, .07), (0, -.4, .60, .08)):
        n = v(math.cos(math.radians(f)), 0, math.sin(math.radians(f))); S.append(cocka(n * .385 + Y * y, (0, 1, 0), n, d, w, .012))
    return dict(raw_prkna_kura=D, raw_prkna_rez=S)


def raw_drevo():
    """Kmen: tlusta pata s rezem, druhy konec osekany sekerou do klinu, dva pahyly vetvi v rozich krabice."""
    r = random.Random(12)
    D = [kmen([(-1.385, .43), (-1.28, .475), (-.55, .41), (.35, .425), (1.03, .40)], 10, r, .12, .45)]
    S = rez((0, -1.40, 0), -Y, .375, 8, tl=.05, prstenec=(.46, .62))
    n = 6; kr = lambda y, q, dx=0, dz=0: [v(math.cos(2 * math.pi * i / n) * q * k + dx, y, math.sin(2 * math.pi * i / n) * q * k + dz) for i in range(n) for k in [r.uniform(.92, 1.06)]]
    S.append(potah([kr(1.0, .33), kr(1.23, .23, .02, .03), kr(1.40, .10, .04, .06)]))
    for y, a, b, d in ((.55, -.72, .70, .20), (-.30, .72, .70, -.12)):
        o = jed(v(a, d, b)); p = v(0, y, 0)
        D.append(valec(p + o * .30, o, [(.15, 0), (.10, .275)], 5)); S.append(valec(p + o * .54, o, [(.078, 0), (.06, .045)], 5))
    return dict(raw_drevo_kura=D, raw_drevo_rez=S)


def raw_kamen():
    r = random.Random(21); B = []; n = 60
    for i in range(n):                               # rovnomerne body po kouli -> superelipsoid
        z = 1 - 2 * (i + .5) / n; f = i * 2.39996 + r.uniform(-.25, .25); q = math.sqrt(1 - z * z); d = v(q * math.cos(f), q * math.sin(f), z)
        d = d / (abs(d) ** 6).sum() ** (1 / 6) * r.uniform(.94, 1.03)
        # orezani na strany krabice: ploche dno i vrsek, aby balvany na sobe sedely
        B.append([max(-1, min(1, a * k)) * h - r.uniform(0, .012) * (1 if a > 0 else -1) for a, k, h in zip(d, (1.05, 1.05, 1.16), (.575, .55, .475))])
    telo = obal(B, 7)
    return dict(raw_kamen_balvan=[telo], raw_kamen_mech=vrstva(telo, lambda s, n: (n[2] > .42 and s[0] < .34) or (s[2] > .10 and s[0] + s[1] * .5 < -.22), .022, kraj=.4, zmensi=.05))


def paleta():
    r = random.Random(9); D, S = [], []; n = 6; k = 3.6 / n
    for i in range(n):                               # vrsek vsech prken presne ve stejne vysce
        u = math.radians(r.uniform(-.5, .5)); O = np.array([[math.cos(u), -math.sin(u), 0], [math.sin(u), math.cos(u), 0], [0, 0, 1]])
        D.append(kvadr((r.uniform(-.02, .02), -1.8 + k * (i + .5), .125), (3.94, k - r.uniform(.07, .10), .14), .022, osy=O))
    for x in (-1.72, 0, 1.72):
        S.append(kvadr((x, 0, .0), (.34, 3.46, .13), 0))
        for y in ((-1.45, 1.45) if x == 0 else (-1.45, 0, 1.45)): S.append(kvadr((x, y, -.09), (.40, .56, .2), 0))
    for y in (-1.45, 1.45): D.append(kvadr((0, y, -.165), (3.9, .5, .07), 0))
    for i in range(n):
        for x in (-1.72, 1.72): S.append(hrebik((x + r.uniform(-.05, .05), -1.8 + k * (i + .5), .191), .06, .0075))
    return dict(paleta_prkna=D, paleta_tmava=S)


def postav(jm):
    """Postavi kus a dorovna ho presne na krabici; velka korekce = chyba v rozmerech."""
    D = globals()[jm](); (x, y, z), _, _ = KUSY[jm]; cil = v(x, z, y) - VULE
    P = np.array([p for s in D.values() for q in s for p in q[0]]); lo, hi = P.min(0), P.max(0); m = cil / (hi - lo)
    print(f"  {jm}: dorovnani {m.round(3)}"); assert (abs(m - 1) < .07).all(), (jm, m)
    return {k: [([tuple((v(*p) - (lo + hi) / 2) * m) for p in q[0]], q[1]) for q in s] for k, s in D.items()}


# ------------------------------------------------------------------ stavba


def stavba():
    os.makedirs(VEN, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    T.MATERIALY.update(DILY); kusy, zapis, spatne = {}, {}, []
    for jm, (vel, limit, max_dilu) in KUSY.items():
        sb = bpy.data.collections.new(jm); bpy.context.scene.collection.children.link(sb)
        obs = kusy[jm] = [objekt(k, s, T.material(k), sb) for k, s in postav(jm).items()]; bpy.context.view_layer.update()
        radky, L, H = [], [], []
        for o in obs:
            z = zmer(o); L.append(z["stred"] - z["velikost"] / 2); H.append(z["stred"] + z["velikost"] / 2)
            radky.append(dict(jmeno=o.name, rgb=list(DILY[o.name][1]), material=DILY[o.name][0], trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]]))
            if z["vady"] or z["prazdne"] or z["naruby"]: spatne.append((o.name, z["vady"], z["prazdne"], z["naruby"]))
        lo, hi = np.min(L, 0), np.max(H, 0); troj = sum(q["trojuhelniky"] for q in radky)
        print(f"KUS {jm:10} troj {troj:4}/{limit} dilu {len(obs)} velikost {(hi - lo).round(4)} stred {((lo + hi) / 2).round(4)}", [q["trojuhelniky"] for q in radky])
        if troj > limit or len(obs) > max_dilu: spatne.append((jm, "limit", troj))
        zapis[jm] = dict(krabice=list(vel), trojuhelniku_celkem=troj, dily=radky)
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, jm + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
    with open(os.path.join(VEN, "materialy.json"), "w", encoding="utf-8") as s:
        json.dump({"jednotka": "stud", "osy": "Roblox: Y nahoru, predek -Z, pocatek = STRED krabice def.size", "kusy": zapis}, s, indent=2, ensure_ascii=False)
    print("SPATNE", spatne)
    snimky(kusy)
    assert not spatne, spatne
    print("HOTOVO stavba")


ROB = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))   # Roblox -> Blender


def cf(x=0, y=0, z=0, rx=0, ry=0, rz=0):
    """CFrame.new(x,y,z) * CFrame.Angles(rx,ry,rz) ve stupnich."""
    r = [math.radians(a) for a in (rx, ry, rz)]
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(r[0], 4, "X") @ Matrix.Rotation(r[1], 4, "Y") @ Matrix.Rotation(r[2], 4, "Z")


def snimky(kusy):
    sc = bpy.context.scene
    for jm in kusy: bpy.data.collections[jm].hide_render = True
    sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    for uhel, sila in (((46, 0, -32), 2.5), ((60, 0, 150), .6)):
        l = bpy.data.lights.new("s", "SUN"); l.energy, l.angle = sila, .05
        o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in uhel]; sb.objects.link(o)
    def barva(jm, rgb):
        T.MATERIALY[jm] = ("", rgb, .9, 0); return T.material(jm)
    objekt("zem", [kvadr((0, 0, -.5), (160, 160, 1.0), .01)], barva("zem", (132, 158, 92)), sb)
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); sb.objects.link(cam); sc.camera = cam; cam.data.clip_start = .05
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    def dej(jm, M):                                  # M = CFrame v Robloxu
        r = []
        for o in kusy[jm]:
            k = bpy.data.objects.new("n_" + o.name, o.data); k.matrix_world = ROB @ M @ ROB.inverted(); sb.objects.link(k); r.append(k)
        return r
    def hromada(jm, x0, z0):                         # presne jako makePile
        s = KUSY[jm][0]; r = dej("paleta", cf(x0, .2, z0)); n = int(min(max(3.4 // s[0], 2), 5))
        for i in range(12): r += dej(jm, cf(x0 + (i % n - (n - 1) / 2) * 3.4 / n, .4 + s[1] * (i // n + .5), z0) @ cf(ry=(i * 37) % 9 - 4))
        return r
    def vyfot(cesta, odkud, cil, mm, wh):
        cam.location = odkud; cam.data.lens = mm; cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    def uklid(r):
        for o in r: bpy.data.objects.remove(o)
    # rada vsech kusu + hromada klad
    r = []; x = -7.2; poradi = [k for k in KUSY if k != "paleta"]
    for jm in poradi:
        s = KUSY[jm][0]; u = 32 if s[2] > 1.5 else 24; sir = s[0] * math.cos(math.radians(u)) + s[2] * math.sin(math.radians(u)) if s[2] > 1.5 else s[0] * 1.3
        r += dej(jm, cf(x + sir / 2, s[1] / 2, 0, ry=u)); x += sir + .10
    stred = (x - .10 - 7.2) / 2
    r += hromada("raw_prkna", stred - 2.9, -5.4) + dej("paleta", cf(stred + 2.9, .2, -5.4))
    vyfot(os.path.join(VEN, "nahled.png"), (stred, -15.5, 8.6), (stred, 1.7, .35), 28, (2600, 1150)); uklid(r)
    detail = sys.argv[-1] if os.path.isdir(sys.argv[-1]) else None
    if detail:
        for i, sk in enumerate((poradi[:4], poradi[4:8], poradi[8:])):
            r = []; x = 0
            for jm in sk:
                s = KUSY[jm][0]; r += dej(jm, cf(x, s[1] / 2, 0, ry=40)); x += 1.75
            vyfot(f"{detail}/d{i}.png", (x / 2 - .9, -5.0, 3.2), (x / 2 - .9, 0, .3), 38, (1800, 800)); uklid(r)
        for i, sk in enumerate((("prkna", "drevo", "kamen", "kachle"), ("hlina", "drny", "slama", "koliky"), ("latka", "raw_prkna", "raw_drevo", "raw_kamen"))):
            r = []
            for k, jm in enumerate(sk): r += hromada(jm, k * 4.8, 0)
            vyfot(f"{detail}/h{i}.png", (7.2, -13, 7), (7.2, 0, 1), 34, (2000, 800)); uklid(r)
    # v ruce: presne buildView a CARRY_REST z KopaniClient, zorny uhel 70 stupnu na vysku
    kuze = barva("kuze", (236, 196, 150)); W, H_ = 1700, 956; mm = 36 / 2 / (math.tan(math.radians(35)) * 16 / 9)
    KAM = cf(0, 4.6, 0, rx=-6); RUCE = KAM @ cf(0, -1.5, -2.9, rx=8); casti = []
    def v_ruce(jm, cesta):
        s = KUSY[jm][0]; r = []
        for i in range(1, 4): r += dej(jm, RUCE @ cf(0, (i - 1) * s[1], 0, ry=90 + (i * 5) % 9))
        for q in (-1, 1):
            o = objekt("ruka", [kvadr((0, 0, 0), (.7, 2.2, .7), .0)], kuze, sb); o.matrix_world = ROB @ RUCE @ cf(q * 1.05, -.5, 1, rx=-8, ry=q * 14) @ ROB.inverted(); r.append(o)
        cam.matrix_world = ROB @ KAM; cam.data.lens = mm; sc.render.resolution_x, sc.render.resolution_y = W, H_; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True); uklid(r)
        im = bpy.data.images.load(cesta); a = np.empty(W * H_ * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(H_, W, 4)[:int(H_ * .75), int(W * .22):int(W * .78)]   # vyrez, meritko z hry zustava
    def slozka(jmena, cesta, sloupcu=2):
        P = [v_ruce(jm, cesta) for jm in jmena]; radku = [np.hstack(P[i:i + sloupcu]) for i in range(0, len(P), sloupcu)][::-1]; A = np.vstack(radku)
        im = bpy.data.images.new("panely", A.shape[1], A.shape[0]); im.pixels.foreach_set(A.ravel()); im.filepath_raw = cesta; im.file_format = "PNG"; im.save(); bpy.data.images.remove(im)
    slozka(("prkna", "kachle", "drny", "hlina"), os.path.join(VEN, "nahled_ruce.png"))
    if detail: slozka(("drevo", "kamen", "slama", "koliky", "latka", "raw_prkna", "raw_drevo", "raw_kamen"), detail + "/ruce2.png")


# ------------------------------------------------------------------ kontrola exportu


def kontrola():
    with open(os.path.join(VEN, "materialy.json"), encoding="utf-8") as s: zapis = json.load(s)["kusy"]
    assert set(zapis) == set(KUSY); vse = True
    for jm, (vel, limit, max_dilu) in KUSY.items():
        c = os.path.join(VEN, jm + ".glb"); surove = T.surove_glb(c); dily = zapis[jm]["dily"]   # surove_glb overi i uzly bez transformaci
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
        obs = {o.name: o for o in bpy.data.objects}; ok = set(obs) == {q["jmeno"] for q in dily} == set(surove); d = 0; vady = 0; troj = 0
        for q in dily:
            z = zmer(obs[q["jmeno"]], svar=True); lo, hi = surove[q["jmeno"]]; troj += z["troj"]; vady += z["vady"] + z["prazdne"] + z["naruby"]
            d = max(d, np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max()); ok &= z["troj"] == q["trojuhelniky"]
        lo, hi = np.min([a for a, _ in surove.values()], 0), np.max([b for _, b in surove.values()], 0); pul = v(*vel) / 2
        ok = ok and d < 1e-3 and not vady and troj <= limit and len(dily) <= max_dilu and bool((hi <= pul + 1e-5).all() and (lo >= -pul - 1e-5).all() and ((hi - lo) >= v(*vel) * .95).all())
        vse &= ok; print(f"  {jm:10} troj {troj:4}/{limit} dilu {len(dily)} od {lo.round(3)} do {hi.round(3)} proti krabici {((hi - lo) / v(*vel)).round(3)} odchylka JSON {d:.5f} vady {vady} {'OK' if ok else 'CHYBA'}")
    print("VYSLEDEK", "VSE OK" if vse else "CHYBA"); assert vse


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
