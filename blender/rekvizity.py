"""Rekvizity staveniste: plot, brana, lucerna, stul, stojan, striska, ohniste, sedaci kmen, bedna, sud, drevnik, spalek, molo.

  B -b --factory-startup -t 6 --python-exit-code 1 --python rekvizity.py -- stavba [slozka]   postavi, vyexportuje, vyfoti (slozka = pracovni detaily)
  ... -- kontrola   znovu nacte vsechny .glb, zmeri je, zkusi navazovani plotu a mola a naradi na stojanu

Zde (Blender): x doprava, y DOPREDU, z nahoru. V Robloxu (x, z, -y): predek = -Z. Pocatek = zem uprostred, 1 = 1 stud.
Barvy maji ve vsech modelech stejna jmena siti; kazda sit = jedna barva a jeden material.
"""
import json
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import X, Y, Z, jed, kvadr, objekt, potah, v, zmer
from stroj import nyt, tram, valec

VEN = os.path.join(T.KOREN, "rekvizity")
DILY = {  # jmeno site: (material v Robloxu, RGB, drsnost, kovovost jen pro nahled)
    "drevo_tmave": ("Wood", (110, 76, 48), .85, 0),
    "drevo_stredni": ("Wood", (142, 100, 62), .8, 0),
    "drevo": ("Wood", (176, 116, 62), .75, 0),
    "deska": ("Wood", (188, 128, 72), .7, 0),
    "rez": ("Wood", (212, 170, 114), .8, 0),
    "letokruhy": ("Wood", (164, 116, 70), .8, 0),
    "lano": ("Fabric", (208, 178, 126), .95, 0),
    "kov": ("Metal", (156, 166, 180), .42, .3),
    "kov_tmavy": ("Metal", (58, 62, 74), .6, .1),
    "akcent": ("SmoothPlastic", (222, 84, 44), .55, 0),
    "kamen": ("Slate", (150, 146, 140), .95, 0),
    "sindel_1": ("Wood", (200, 88, 60), .75, 0),
    "sindel_2": ("Wood", (172, 68, 48), .75, 0),
    "cedule": ("Wood", (250, 241, 220), .7, 0),
    "svetlo": ("Neon", (255, 206, 120), .4, 0),
    "uhliky": ("Neon", (255, 120, 40), .6, 0),
    "popel": ("Slate", (74, 68, 64), 1, 0),
    "ohorele": ("Wood", (56, 44, 38), 1, 0),
}

# ------------------------------------------------------------------ stavebni kameny


def _osy(t):
    """Stejne natoceni jako valec(): fazety klady, rezu i provazu jsou nad sebou."""
    a = jed(np.cross(t, Z if abs(t[2]) < .9 else X)); return a, np.cross(t, a)


def klada(body, r, seme, n=8, hrb=.06, zkos=(.06, .06), plocha=None):
    """Rucne otesana kulatina podel lomene cary, r = polomer (nebo jeden na bod). zkos = zkoseni koncu (0 = zadne). plocha = seriznuti nahore (z)."""
    R = random.Random(seme); B = [v(*b) for b in body]; m = len(B)
    r = list(r) if hasattr(r, "__len__") else [r] * m
    u = [1 + R.uniform(-hrb, hrb * .6) for _ in range(n)]
    def prst(p, t, q):
        a, b = _osy(t); P = []
        for j in range(n):
            f = 2 * math.pi * (j + .5) / n; P.append(p + (a * math.cos(f) + b * math.sin(f)) * q * u[j] * (1 + R.uniform(-hrb, hrb) * .35))
        if plocha is not None:
            for p_ in P: p_[2] = min(p_[2], plocha)
        return P
    S = []
    for i, p in enumerate(B):
        t = jed(B[min(i + 1, m - 1)] - B[max(i - 1, 0)])
        if i == 0 and zkos[0]: S.append(prst(p, t, r[0] - zkos[0])); p = p + t * zkos[0]
        if i == m - 1 and zkos[1]: S.append(prst(p - t * zkos[1], t, r[i])); S.append(prst(p, t, r[i] - zkos[1])); continue
        S.append(prst(p, t, r[i]))
    return potah(S)


def rez(p, osa, r, n=8):
    """Svetla rezna plocha na konci klady."""
    return valec(p, osa, [(r, -.04), (r * .9, .03)], n)


def rez_leta(D, p, osa, r, n=8):
    """Rezna plocha s jednim letokruhem a jadrem."""
    p, o = v(*p), jed(v(*osa)); D["rez"].append(valec(p, o, [(r, -.04), (r * .92, .03)], n))
    D["letokruhy"].append(valec(p + o * .02, o, [(r * .62, 0), (r * .62, .022), (r * .50, .022), (r * .50, 0)], n, True))
    D["letokruhy"].append(valec(p + o * .02, o, [(r * .17, 0), (r * .15, .022)], 6))


def omot(p, osa, R, sirka, zavitu, n=8, t=.058):
    """Provaz omotany kolem klady, p = stred omotavky."""
    w = sirka / zavitu; P = [(R - .03, 0)]
    for i in range(zavitu): P += [(R + t, (i + .5) * w), (R + (.015 if i < zavitu - 1 else -.03), (i + 1) * w)]
    return valec(v(*p) - jed(v(*osa)) * sirka / 2, osa, P, n)


def provaz(body, r, n=5):
    """Hladky provaz podel lomene cary, konce schovane ve dreve."""
    B = [v(*b) for b in body]; S = []; ref = None
    for i, p in enumerate(B):
        t = jed(B[min(i + 1, len(B) - 1)] - B[max(i - 1, 0)])
        if ref is None: ref = _osy(t)[0]
        ref = jed(ref - (ref @ t) * t); b = np.cross(t, ref)
        S.append([p + (ref * math.cos(2 * math.pi * j / n) + b * math.sin(2 * math.pi * j / n)) * r for j in range(n)])
    return potah(S)


def kamen(p, a, b, h, seme, n=6):
    """Zaobleny kamen, p = stred spodku."""
    R = random.Random(seme); f0 = R.uniform(0, 6.3); u = [R.uniform(.86, 1.1) for _ in range(n)]
    return potah([[v(*p) + v(a * q * u[j] * math.cos(f0 + 2 * math.pi * j / n), b * q * u[j] * math.sin(f0 + 2 * math.pi * j / n), h * z * R.uniform(.95, 1.05)) for j in range(n)]
                  for q, z in ((.82, 0), (1, .38), (.84, .80), (.42, 1))])


def prkno(stred, rozmer, zk=.045):
    """Prkno zkosene jen nahore (spodek nikdo nevidi)."""
    c, a = v(*stred), v(*rozmer) / 2
    return potah([[c + v(x * (a[0] - k), y * (a[1] - k), z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for k, z in ((0, -a[2]), (0, a[2] - zk), (zk, a[2]))])


def nat(uhel, osa="Z"):
    return np.array(Matrix.Rotation(math.radians(uhel), 3, osa))


def prazdno():
    return {k: [] for k in DILY}

# ------------------------------------------------------------------ modely


ROZTEC, PLOT_R = 7.2, .34
PRICKY = (1.18, 2.30)


def _sloupek(D, x, seme):
    D["drevo_tmave"].append(klada([(x, 0, -.35), (x + .02, .01, .7), (x - .01, -.01, 1.75), (x, 0, 3.04)], [PLOT_R + .03, PLOT_R, PLOT_R - .01, PLOT_R - .02], seme, zkos=(0, .09)))
    D["rez"].append(rez((x, 0, 3.03), Z, .24))
    for i, z in enumerate(PRICKY):
        D["lano"].append(omot((x, 0, z), jed(v(.05 * (-1) ** i, .04, 1)), PLOT_R + .02, .58, 4))
        D["lano"].append(provaz([(x + .05, PLOT_R + .05, z - .2), (x + .09, PLOT_R + .13, z - .38), (x + .05, PLOT_R + .09, z - .56)], .045, 4))


def plot_dil():
    """Sloupek vlevo; pricky zacinaji tlusteji a konci tenci ve stejne ose, takze konec zajede do dalsiho dilu i pri kratsi rozteci."""
    D = prazdno(); a, b = -ROZTEC / 2, ROZTEC / 2
    _sloupek(D, a, 3)
    for i, z in enumerate(PRICKY):
        s = (-1) ** i
        D["drevo_stredni"].append(klada([(a, 0, z), (a + .75, 0, z), (-1.2, .05 * s, z + .07 * s), (.9, -.05 * s, z - .05 * s), (b - .8, 0, z), (b, 0, z)], [.215, .215, .20, .20, .175, .165], 11 + i, hrb=.05, zkos=(0, 0)))
        x = -.7 if i else 1.5                         # pahyl po vetvi
        D["drevo_stredni"].append(klada([(x, .10, z), (x + .06, .27, z + .09)], [.10, .075], 5 + i, n=5, zkos=(0, 0)))
        D["rez"].append(valec((x + .06, .265, z + .087), (.06, .17, .09), [(.062, -.02), (.052, .02)], 5))
    return D


def plot_sloupek():
    D = prazdno(); _sloupek(D, 0, 8); return D


BRANA_CEDULE = dict(stred=(0, 0, 6.72), sirka=5.5, vyska=1.36, tl=.20)


def brana():
    D = prazdno(); r = .55
    for s in (-1, 1):
        x = 6 * s
        D["drevo_tmave"].append(klada([(x, 0, -.4), (x - .04 * s, .03, 2.4), (x + .03 * s, -.03, 5.2), (x, 0, 8.3)], [r + .06, r, r - .02, r - .03], 20 + s, n=10, hrb=.05, zkos=(0, 0)))
        D["lano"].append(omot((x, 0, 7.55), (.03, 0, 1), r - .01, .72, 4, 10))
        D["lano"].append(omot((x - .82 * s, 0, 8.6), X, .49, .40, 2, 10)); D["lano"].append(omot((x + .82 * s, 0, 8.6), X, .49, .40, 2, 10))
        for q in (-1, 1):                             # krizova vazba vpredu i vzadu
            for k in (-1, 1): D["lano"].append(provaz([(x - .56 * k, .30 * q, 7.85), (x - .05 * k, (.62 + .04 * k) * q, 8.42), (x + .60 * k, .30 * q, 9.02)], .075))
        D["drevo_stredni"].append(klada([(x - .30 * s, 0, 5.95), (x - 1.35 * s, .02, 7.15), (x - 2.45 * s, 0, 8.4)], .23, 30 + s, n=6, zkos=(0, 0)))
        D["lano"].append(omot((x, 0, 6.12), (-.04, .03, 1), r - .01, .40, 2, 10))
        for i, (dx, dy, m) in enumerate(((.10, .64, .46), (.05, -.64, .42))): D["kamen"].append(kamen((x + dx * s, dy, -.12), m, m * .85, m * 1.05, 40 + i + s))
        rez_leta(D, (8 * s, 0, 8.6), X * s, .40, 10)
    D["drevo_tmave"].append(klada([(-8, 0, 8.6), (-4.6, .03, 8.63), (-1.2, -.02, 8.57), (2.6, .02, 8.63), (8, 0, 8.6)], [.51, .49, .50, .48, .51], 25, n=10, hrb=.045, zkos=(.08, .08)))
    # cedule: hladka plocha je samostatna sit (rovny kvadr), okolo ram
    (cx, cy, cz), w, h, tl = (BRANA_CEDULE[k] for k in ("stred", "sirka", "vyska", "tl"))
    D["cedule"].append(kvadr((cx, cy, cz), (w, tl, h), 0))
    for s in (-1, 1):
        D["drevo"].append(kvadr((cx, cy, cz + s * (h / 2 + .14)), (w + .74, .34, .28), .05))
        D["drevo"].append(kvadr((cx + s * (w / 2 + .14), cy, cz), (.28, .30, h + .1), .04))
        for q in (-1, 1): D["kov_tmavy"].append(kvadr((cx + s * (w / 2 + .14), cy, cz + q * (h / 2 + .14)), (.13, .42, .13), 0, osy=nat(45, "Y")))      # hreb skrz
        D["lano"].append(omot((2.15 * s, 0, 8.6), X, .485, .36, 2, 10))
        for q in (-1, 1): D["lano"].append(provaz([(2.15 * s, .30 * q, 8.3), (2.15 * s, .12 * q, 7.52)], .06, 5))
    return D


def lucerna():
    D = prazdno(); x = 1.0
    D["drevo_tmave"].append(klada([(0, 0, -.3), (.02, 0, 1.6), (-.02, .01, 3.6), (0, 0, 5.6)], [.29, .26, .25, .25], 51, zkos=(0, .07)))
    D["rez"].append(rez((0, 0, 5.59), Z, .175))
    D["drevo_stredni"].append(klada([(-.42, 0, 5.24), (1.32, 0, 5.30)], [.145, .125], 52, zkos=(.04, .04)))
    D["drevo_stredni"].append(klada([(.15, 0, 4.42), (.66, 0, 5.2)], [.10, .09], 53, n=6, zkos=(0, 0)))
    D["lano"].append(omot((0, 0, 5.06), (.1, .05, 1), .265, .34, 3, 8, .06)); D["lano"].append(omot((x, 0, 5.29), X, .125, .16, 1, 8, .05))
    D["kov_tmavy"].append(provaz([(x, 0, 5.22), (x, 0, 4.98)], .045, 5))
    D["kov_tmavy"].append(potah([[v(x + a * sx, a * sy, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, z in ((.42, 4.80), (.46, 4.84), (.46, 4.90), (.15, 5.10), (.08, 5.12))]))
    D["kov_tmavy"].append(potah([[v(x + a * sx, a * sy, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, z in ((.24, 3.97), (.38, 4.03), (.38, 4.12), (.33, 4.15))]))
    for sx in (-1, 1):
        for sy in (-1, 1): D["kov_tmavy"].append(tram((x + .29 * sx, .29 * sy, 4.10), (x + .29 * sx, .29 * sy, 4.84), .085, .085))
    D["svetlo"].append(potah([[v(x + a * p, a * q, z) for p, q in ((-1, -.6), (-.6, -1), (.6, -1), (1, -.6), (1, .6), (.6, 1), (-.6, 1), (-1, .6))] for a, z in ((.20, 4.14), (.265, 4.24), (.265, 4.70), (.20, 4.81))]))
    for i, (f, m) in enumerate(((.5, .24), (2.7, .28), (4.6, .22))): D["kamen"].append(kamen((.34 * math.cos(f), .34 * math.sin(f), -.08), m, m * .85, m * 1.25, 60 + i))
    return D


STUL_VYSKA = 2.94


def stul():
    D = prazdno(); w = 3.2 / 4
    for i in range(4): D["deska"].append(kvadr((0, (-1.6 + w * (i + .5)) * (3.2 - w - .01) / (3.2 - w), STUL_VYSKA - .2), (7, w + .01, .4), .035))
    for s in (-1, 1):
        for q in (-1, 1):
            D["drevo_tmave"].append(kvadr((3.1 * s, 1.25 * q, 1.27), (.52, .52, 2.56), .06))
            for z in (.84, 2.32): D["kov_tmavy"].append(nyt((3.1 * s, 1.50 * q, z), Y * q, .085, .06))
        D["drevo_tmave"].append(kvadr((3.1 * s, 0, .80), (.30, 2.2, .34), .04)); D["drevo_tmave"].append(kvadr((3.1 * s, 0, 2.36), (.30, 2.2, .34), .04))
        # sikme vzpery vpredu i vzadu
        for q in (-1, 1): D["drevo_stredni"].append(tram((2.92 * s, 1.22 * q, 1.55), (2.05 * s, 1.22 * q, 2.42), .20, .22, Y))
    for q in (-1, 1): D["drevo_stredni"].append(kvadr((0, 1.25 * q, 2.37), (5.8, .22, .34), .04)); D["drevo_tmave"].append(kvadr((0, 1.05 * q, .82), (5.8, .22, .24), .03))
    for i in range(3): D["drevo"].append(kvadr((0, -.8 + .8 * i, .99), (6.0 - .12 * (i == 1), .77, .2), .03))
    # sverak vpravo vpredu, cely pod rovinou stolu
    x = 2.6
    D["kov"].append(kvadr((x, 1.72, 2.60), (.95, .30, .62), .05)); D["kov"].append(kvadr((x, 1.55, 2.33), (.60, .5, .36), .04))
    D["akcent"].append(potah([[v(x + a, 2.36 + y, z) for a, z in ((-.28, 2.12), (.28, 2.12), (.46, 2.36), (.46, 2.90), (-.46, 2.90), (-.46, 2.36))] for y in (-.15, .15)], zkos=.05))
    for y, d in ((1.90, 1), (2.19, -1)): D["kov_tmavy"].append(kvadr((x, y, 2.76), (.84, .07, .24), 0))
    D["kov"].append(valec((x, 1.6, 2.42), Y, [(.10, 0), (.10, 1.06)], 8)); D["kov"].append(valec((x, 2.50, 2.42), Y, [(.17, 0), (.17, .18), (.13, .22)], 8))
    for s in (-1, 1): D["kov"].append(valec((x + s * .28, 1.6, 2.42), Y, [(.05, 0), (.05, .70)], 6)); D["kov_tmavy"].append(valec((x + s * .40, 2.61, 2.42 + s * .10), v(s, 0, s * .25), [(.075, 0), (.085, .06), (.06, .13)], 6))
    D["kov_tmavy"].append(valec((x - .42, 2.61, 2.315), v(1, 0, .25), [(.042, 0), (.042, .866)], 6))
    # stoceny provaz na polici
    D["lano"].append(potah([[v(-1.75 + q * math.cos(f), .1 + q * math.sin(f), z + .015 * math.cos(2 * f)) for f in (2 * math.pi * i / 12 for i in range(12))]
                            for q, z in ((.36, 1.07), (.62, 1.07), (.70, 1.15), (.62, 1.22), (.68, 1.31), (.60, 1.38), (.63, 1.46), (.54, 1.53), (.42, 1.51), (.34, 1.40))], dokola=True))
    D["lano"].append(provaz([(-1.15, .15, 1.28), (-1.0, .45, 1.14), (-1.15, .85, 1.13), (-1.05, 1.12, 1.13)], .055, 5))
    return D


KOLIKY = [(-3.75 - .33, 5.98, .82), (-3.75 + .33, 5.98, .82), (-1.45 - .45, 5.38, .92), (-1.45 + .45, 5.38, .92), (.75 - .30, 4.76, .90), (.75 + .30, 4.76, .90),
          (2.86, 5.16, .82), (-6.21 - .32, 4.93, .92), (-6.21 + .32, 4.93, .92)]     # x, z, delka od lice prken


def stojan():
    D = prazdno(); R = random.Random(9)
    for s in (-1, 1):
        x = 7.55 * s
        D["drevo_tmave"].append(kvadr((x, 0, 3.37), (.62, .62, 7.34), .07))
        D["drevo_tmave"].append(tram((x, -.1, 4.9), (x, -.62, 7.08), .24, .24)) ; D["drevo_tmave"].append(tram((x, .15, 5.7), (x, 1.30, 6.96), .22, .24))
        D["drevo_tmave"].append(kvadr((x, .5, 7.02), (.30, 2.25, .24), .04, osy=nat(-7, "X")))
        for i, (dx, dy, m) in enumerate(((.34 * s, .32, .36), (-.12 * s, -.44, .40))): D["kamen"].append(kamen((x + dx, dy, -.1), m, m * .9, m * 1.1, 70 + i + s))
    D["drevo_tmave"].append(kvadr((0, 1.42, 6.93), (15.3, .20, .22), .04))
    for i, z in enumerate((2.14, 3.54, 4.94, 6.34)):      # lic prken presne y = .15, naradi se ho dotyka
        l, r = -7.25 - R.uniform(.02, .12), 7.25 + R.uniform(.02, .12)
        D["drevo_stredni" if i % 2 else "drevo"].append(kvadr(((l + r) / 2, 0, z), (r - l, .30, 1.31), .045))
        for s in (-1, 1):
            for q in (-.32, .32): D["kov_tmavy"].append(nyt((6.98 * s, .145, z + q), Y, .075, .05))
    for x in (-2.6, 1.95): D["drevo_tmave"].append(kvadr((x, -.24, 4.24), (.42, .20, 5.5), .04))      # svlaky vzadu
    # strecha z prken, mirne dolu dopredu
    n, w = 11, 16.5 / 11; o = nat(-7, "X")
    for i in range(n):
        l = 2.4 - R.uniform(0, .16); D["drevo_tmave" if i % 2 else "drevo_stredni"].append(kvadr(v(-8.25 + w * (i + .5), .5, 7.26) + o @ v(0, R.uniform(-.04, .04), R.uniform(-.015, .015)), (w - .05, l, .18), .035, osy=o))
    for x, z, d in KOLIKY:                               # koliky mirne vzhuru, na konci hlavicka
        D["rez"].append(valec((x, .05, z), (0, 1, .05), [(.085, 0), (.075, d - .16), (.115, d - .12), (.115, d - .03), (.08, d + .02)], 6))
    # zednicka lzice drzi v provazovem oku mezi dvema koliky
    x, z = 4.55, 4.80
    for s in (-1, 1): D["rez"].append(valec((x + .34 * s, .05, z), (0, 1, .05), [(.075, 0), (.07, .46), (.11, .50), (.11, .58), (.08, .62)], 6))
    D["lano"].append(provaz([(x - .34, .44, z - .02), (x - .29, .62, z - .02), (x - .14, .715, z - .02), (x + .14, .715, z - .02), (x + .29, .62, z - .02), (x + .34, .44, z - .02)], .045, 5))
    return D


STR = dict(x=(-9.5, 0, 9.5), y=2.6, sklon=28, hreben=10.65, delka=5.35)


def striska():
    D = prazdno(); R = random.Random(12); a = math.radians(STR["sklon"]); hr = STR["hreben"]; L = STR["delka"]
    bod = lambda s, x, t, h: v(x, s * (t * math.cos(a) + h * math.sin(a)), hr - t * math.sin(a) + h * math.cos(a))
    def kus(s, x0, x1, t0, t1, h0, h1):              # klin: h0 = (spodek, vrsek) u hrebene, h1 u okapu
        return potah([[bod(s, x, t, h) for t, h in ((t0, h0[0]), (t1, h1[0]), (t1, h1[1]), (t0, h0[1]))] for x in (x0, x1)])
    for i, x in enumerate(STR["x"]):
        for s in (-1, 1):
            D["drevo_tmave"].append(klada([(x, s * STR["y"], -.25), (x + .03, s * STR["y"], 3.9), (x, s * STR["y"], 8.35)], [.36, .32, .31], 80 + i * 2 + s, zkos=(0, 0)))
            D["lano"].append(omot((x, s * STR["y"], 7.72), (.04, .03 * s, 1), .325, .42, 3))
        D["drevo_stredni"].append(klada([(x, -3.55, 8.05), (x, 0, 8.09), (x, 3.55, 8.05)], .245, 90 + i, zkos=(.05, .05)))
        for s in (-1, 1): D["rez"].append(rez((x, 3.55 * s, 8.05), Y * s, .18))
        D["drevo_stredni"].append(klada([(x, 0, 8.15), (x, 0, 10.3)], .20, 95 + i, n=6, zkos=(0, 0)))
    for s in (-1, 1):
        D["drevo_stredni"].append(klada([(-10.7, s * STR["y"], 8.50), (-4, s * STR["y"], 8.53), (4, s * STR["y"], 8.47), (10.7, s * STR["y"], 8.50)], .26, 100 + s, zkos=(.05, .05)))
        for q in (-1, 1):
            D["rez"].append(rez((10.7 * q, s * STR["y"], 8.5), X * q, .19))
            D["drevo_stredni"].append(klada([(9.35 * q, s * STR["y"], 6.75), (8.0 * q, s * STR["y"], 8.35)], .15, 120 + s + 3 * q, n=6, zkos=(0, 0)))
        for x in (-10.3, -4.75, 0, 4.75, 10.3): D["drevo_stredni"].append(klada([bod(s, x, .05, -.25), bod(s, x, L - .05, -.25)], .165, int(130 + x * 3 + s), n=6, zkos=(0, 0)))
        for i in range(4): D["drevo"].append(kus(s, -11 + R.uniform(-.06, .06), 11 + R.uniform(-.06, .06), i * 1.32 + .02, i * 1.32 + 1.29, (-.10, 0), (-.10, 0)))   # bedneni, zespodu jsou videt prkna
        # sindele: radky pres sebe, vazba pres pulku
        n = 13; w = 22.4 / n; k = L / 5
        for r in range(5):
            H = [-11.2] + [-11.2 + w * (i + (.5 if r % 2 else 1)) for i in range(n - (0 if r % 2 else 1))] + [11.2]
            for x0, x1 in zip(H, H[1:]):
                t1 = (r + 1) * k + R.uniform(-.07, .05); d = R.uniform(-.02, .04)
                D["sindel_1" if (R.random() < .55) else "sindel_2"].append(kus(s, x0 + .025, x1 - .025, max(.02, t1 - 1.32), t1, (0, .07), (.05, .25 + d)))
    D["drevo_stredni"].append(klada([(-10.95, 0, 10.36), (0, 0, 10.36), (10.95, 0, 10.36)], .26, 110, zkos=(.05, .05)))
    for q in (-1, 1): D["rez"].append(rez((10.95 * q, 0, 10.36), X * q, .19))
    for s in (-1, 1): D["sindel_2"].append(kus(s, -11.3, 11.3, -.02, .52, (.12, .30), (.12, .26)))
    return D


def ohniste():
    D = prazdno(); R = random.Random(2)
    for i in range(9):
        f = 2 * math.pi * i / 9 + R.uniform(-.06, .06); m = R.uniform(.50, .60); o = v(math.cos(f), math.sin(f), 0)
        K = kamen((0, 0, 0), m * .82, m, m * 1.05, 140 + i); M = np.column_stack([o, np.cross(Z, o), Z])
        D["kamen"].append(([o * 1.72 + v(0, 0, -.08) + M @ v(*p) for p in K[0]], K[1]))
    D["popel"].append(valec((0, 0, 0), Z, [(1.62, -.05), (1.45, .10), (.70, .17)], 9))
    for i in range(5):                                  # pyramida: venku kura, uvnitr ohorele
        f = 2 * math.pi * (i + .2) / 5; o = v(math.cos(f), math.sin(f), 0); d = v(-o[1], o[0], 0) * .10
        p0, p1 = o * 1.12 + v(0, 0, .14) + d, o * -.10 + v(0, 0, 1.38 + .07 * (i % 3)) + d; ps = p0 + (p1 - p0) * .40
        D["drevo_tmave"].append(klada([p0, ps], .175, 150 + i, n=6, zkos=(0, 0))); D["ohorele"].append(klada([ps - (p1 - p0) * .03, p1], [.165, .12], 155 + i, n=6, zkos=(0, 0)))
    for i in range(4):
        f = 1.6 * i + .4; D["uhliky"].append(kvadr((.34 * math.cos(f), .34 * math.sin(f), .27), (.46, .38, .30), 0, (.7, .6), nat(50 * i) @ nat(12, "X")))
    return D


def kladovka():
    D = prazdno(); r = .60; n = 10
    D["drevo_tmave"].append(klada([(-1.9, 0, .56), (-.7, .02, .58), (.6, -.02, .56), (1.9, 0, .56)], [r, r * .97, r * .96, r * 1.02], 160, n=n, hrb=.05, zkos=(.07, .07), plocha=1.0))
    for s in (-1, 1):                                   # konce maji stejne sriznuty tvar jako kmen
        c = lambda q, x: [v(s * x, q * .5 * math.cos(2 * math.pi * (j + .5) / n), min(.56 + q * .5 * math.sin(2 * math.pi * (j + .5) / n), .955)) for j in range(n)]
        D["rez"].append(potah([c(1, 1.85), c(.94, 1.935)]))
        D["letokruhy"].append(potah([c(.66, 1.92), c(.66, 1.955), c(.54, 1.955), c(.54, 1.92)], dokola=True)); D["letokruhy"].append(valec((s * 1.92, 0, .56), X * s, [(.10, 0), (.09, .035)], 6))
    D["rez"].append(potah([[v(x, y * w, z) for x, y in ((-1.80, -1), (-.6, -1.06), (.7, -.95), (1.80, -1), (1.80, 1), (.6, .96), (-.7, 1.06), (-1.80, 1))] for w, z in ((.36, .96), (.36, 1.03), (.33, 1.055))]))
    D["drevo_tmave"].append(klada([(.9, .45, .70), (1.02, .78, .92)], [.16, .12], 163, n=6, zkos=(0, 0))); D["rez"].append(valec((1.02, .775, .917), (.12, .33, .22), [(.10, -.02), (.085, .02)], 6))
    for s in (-1, 1):
        for q in (-1, 1): D["kamen"].append(kamen((1.25 * s + .06 * q, .50 * q, -.06), .27, .20, .34, 165 + s + 3 * q))
    return D


def bedna():
    D = prazdno(); a = .95; t = .11
    D["drevo_tmave"].append(kvadr((0, 0, .95), (1.62, 1.62, 1.70), 0))      # tma ve sparach
    for i in range(3):
        z = .32 + .63 * i; D["drevo"].append(kvadr((0, 0, z), (1.74, 1.74, .60), .035))
    for i in range(3): D["drevo"].append(kvadr((-.56 + .56 * i, 0, 1.80), (.54, 1.70, .12), 0))
    for sx in (-1, 1):
        for sy in (-1, 1): D["drevo_stredni"].append(kvadr((sx * (a - .13), sy * (a - .13), .95), (.26, .26, 1.90), .035))
    for z in (.13, 1.77):
        for s in (-1, 1):
            D["drevo_stredni"].append(kvadr((0, s * (a - .075), z), (1.42, .15, .25), 0)); D["drevo_stredni"].append(kvadr((s * (a - .075), 0, z), (.15, 1.42, .25), 0))
    for o, b in ((Y, X), (-Y, -X), (X, -Y), (-X, Y)):       # sikma laf na kazdem boku
        D["drevo_stredni"].append(tram(o * .885 - b * .66 + Z * .27, o * .885 + b * .66 + Z * 1.63, .11, .23, o))
    return D


def sud():
    D = prazdno(); n = 10; H = 2.3
    pol = lambda z: .70 + .155 * (1 - ((z - H / 2) / (H / 2)) ** 2)
    def prst(q, z, spara=.045):
        P = []
        for i in range(n):
            f = 2 * math.pi * i / n; d = .075
            P += [v(q * math.cos(f - math.pi / n + d), q * math.sin(f - math.pi / n + d), z), v(q * math.cos(f + math.pi / n - d), q * math.sin(f + math.pi / n - d), z), v((q - spara) * math.cos(f + math.pi / n) * .97, (q - spara) * math.sin(f + math.pi / n) * .97, z)]
        return P
    D["drevo_stredni"].append(potah([prst(pol(0) - .03, 0), prst(pol(.6), .6), prst(pol(1.15), 1.15), prst(pol(1.7), 1.7), prst(pol(H), H)]))
    D["rez"].append(valec((0, 0, H), Z, [(.60, -.05), (.60, .012)], 10))
    for x, w in ((-.36, .012), (0, .012), (.36, .012)): D["drevo_tmave"].append(kvadr((x, 0, H + .008), (.035, 2 * math.sqrt(.57 ** 2 - x * x), .02), 0))
    for z in (.42, 1.15, 1.88):
        D["kov_tmavy"].append(_obruc(z, pol, n))
    D["rez"].append(valec((0, .80, 1.50), Y, [(.12, 0), (.10, .10)], 6))
    return D


def _obruc(z, pol, n):
    """Obruc kopiruje steny sudu (deseti uhelnik s lomem ve sparach)."""
    c = 1 / math.cos(math.pi / n) * math.cos(math.pi / n - .075)
    def prst(dr, dz): return [v((pol(z + dz) + dr) * c * math.cos(2 * math.pi * (i + .5) / n), (pol(z + dz) + dr) * c * math.sin(2 * math.pi * (i + .5) / n), z + dz) for i in range(n)]
    return potah([prst(-.06, -.11), prst(.045, -.10), prst(.045, .10), prst(-.06, .11)], dokola=True)


def drevnik():
    """Hranice stipanych polen: stridave spickou nahoru a dolu, po stranach kuly."""
    D = prazdno(); R = random.Random(31); r = .96; h = .70
    for rada, n in ((0, 6), (1, 5), (2, 4)):
        for i in range(n):
            x = (i - (n - 1) / 2) * .82 + R.uniform(-.02, .02); nahoru = (i + rada) % 2 == 0
            z = .10 + rada * .90 + (h + .10 if nahoru else .02); f0 = (-90 if nahoru else 90) + R.uniform(-5, 5)
            y0, y1 = -1.6 + R.uniform(0, .16), 1.6 - R.uniform(0, .16); q = r * R.uniform(.93, 1.0)
            U = [math.radians(f0 + d) for d in (-44, -15, 15, 44)]
            P = [(x, z)] + [(x + q * math.cos(f), z + q * math.sin(f)) for f in U]
            D["drevo" if (i * 2 + rada) % 5 in (1, 4) else "rez"].append(potah([[v(a, y, b) for a, b in P] for y in (y0, y1)]))
            K = [(x + (q + g) * math.cos(f), z + (q + g) * math.sin(f)) for g, W in ((-.035, U), (.06, U[::-1])) for f in W]
            D["drevo_tmave"].append(potah([[v(a, y, b) for a, b in K] for y in (y0 + .03, y1 - .03)]))
    for s in (-1, 1): D["drevo_stredni"].append(tram((-2.55, 1.05 * s, .05), (2.55, 1.05 * s, .05), .20, .16, Y))
    return D


def spalek():
    D = prazdno(); n = 12
    D["drevo_tmave"].append(klada([(0, 0, -.12), (0, 0, .22), (.02, 0, .80), (0, 0, 1.60)], [1.20, 1.05, .97, .99], 180, n=n, hrb=.07, zkos=(0, .08)))
    D["rez"].append(valec((0, 0, 1.55), Z, [(.90, 0), (.86, .10)], n))
    for q in (.70, .44): D["letokruhy"].append(valec((0, 0, 1.62), Z, [(q, 0), (q, .045), (q - .07, .045), (q - .07, 0)], 10, True))
    D["letokruhy"].append(valec((0, 0, 1.62), Z, [(.13, 0), (.11, .045)], 6))
    for f, d in ((2.2, .52), (2.55, .40)): o = v(math.cos(f), math.sin(f), 0); D["drevo_tmave"].append(kvadr(o * .58 + Z * 1.64, (d, .045, .06), 0, osy=nat(math.degrees(f))))   # praskliny
    for i, f in enumerate((.6, 2.6, 4.5)):                # korenove nabehy
        o = v(math.cos(f), math.sin(f), 0); D["drevo_tmave"].append(klada([o * .80 + Z * .62, o * 1.10 + Z * .20, o * 1.38 - Z * .08], [.16, .24, .17], 185 + i, n=6, zkos=(0, 0)))
    for i, (x, y, u) in enumerate(((1.45, .75, 20), (1.62, -.35, 75), (-.55, 1.42, 130))): D["rez"].append(kvadr((x, y, .045), (.42, .16, .09), 0, (.8, .5), nat(u)))     # trisky
    return D


MOLO = dict(sirka=7, delka=6, prken=5)


def molo_dil():
    """y=0 modelu = POCHOZI plocha. Podelne tramy konci presne na z = -3 a 3, prkna maji i pres spoj stejnou mezeru."""
    D = prazdno(); R = random.Random(41); k = MOLO["delka"] / MOLO["prken"]
    for i in range(MOLO["prken"]):
        y = -3 + k * (i + .5); w = 6.24 if i == 2 else 7 - R.uniform(0, .22)
        D["drevo" if i in (1, 4) else "drevo_stredni"].append(prkno((0 if i == 2 else R.uniform(-.05, .05) * (7 - w) * 4, y, -.15), (w, k - .10, .30), .045))
        for s in (-1, 1): D["kov_tmavy"].append(kvadr((2.6 * s, y, -.01), (.11, .11, .06), 0, osy=nat(20 * i)))
    for s in (-1, 1):
        D["drevo_tmave"].append(kvadr((2.6 * s, 0, -.49), (.40, 6.0, .40), 0))
        x = 3.5 * s
        D["drevo_tmave"].append(klada([(x, 0, -7.2), (x + .03, .02, -1.2), (x, 0, 1.70)], [.42, .39, .40], 190 + s, zkos=(0, .09)))
        D["rez"].append(rez((x, 0, 1.69), Z, .29))
        D["lano"].append(omot((x, 0, 1.02), (.05, .03, 1), .405, .46, 3))
    D["drevo_tmave"].append(klada([(-4.1, 0, -.88), (4.1, 0, -.88)], .22, 195, zkos=(.05, .05)))
    return D


LIMIT = dict(plot_dil=700, plot_sloupek=700, brana=2500, lucerna=900, stul=2500, stojan=2500, striska=4000, ohniste=700, kladovka=700, bedna=700, sud=700, drevnik=700, spalek=700, molo_dil=700)
MODELY = {k: globals()[k] for k in LIMIT}
INFO = {
    "plot_dil": "Sloupek je na x = -3.6, dalsi dil patri o 7.2 dal po +X. Skutecne rozestupy plotu jsou 6.55-6.95: zmensit jen X (Size.X i odsazeni stredu) na roztec / 7.2, viz umisteni.",
    "plot_sloupek": "Koncovy sloupek pro otevreny konec plotu, pocatek ve sloupku.",
    "brana": "Sloupy x = +-6. Sit 'cedule' je rovny kvadr, SurfaceGui na Front (-Z) i Back (+Z) vyplni presne psaci plochu.",
    "lucerna": "Pocatek ve sloupku, rameno po +X; 'svetlo' = sklo (sem patri PointLight).",
    "stul": "Sit 'deska' = pracovni deska, rovny vrsek 2.94 (stejne jako dil Deska). Sverak je pod rovinou desky.",
    "stojan": "Predek -Z = strana s naradim; v miste stoji otoceny o 180 stupnu. Lic prken z = -0.15 jako dnes.",
    "striska": "Sloupy x -9.5, 0, 9.5 a z -2.6, 2.6; hreben podel X.",
    "ohniste": "'uhliky' = zhave uhli (sem patri Fire a PointLight).",
    "kladovka": "Kmen na sezeni podel osy X, plocha na sezeni ve vysce 1.05.",
    "bedna": "Krychle 1.9; mensi bedny = stejny model zmenseny na 1.5 a 1.3.",
    "sud": "Vyska 2.3.",
    "drevnik": "Polena lezi podel osy Z, sirka hranice po X.",
    "spalek": "Vrsek 1.65 jako dnes, zaseknuta sekera muze zustat.",
    "molo_dil": "POZOR: y = 0 je pochozi plocha (ve hre y = -2.15), sloupky sahaji 7.2 pod ni. Dalsi dil o 6 dal po Z.",
}


def umisteni():
    """Kam modely patri ve hre dnes: pozice pocatku v Robloxu, otoceni kolem Y ve stupnich, meritko (x, y, z)."""
    U = {k: [] for k in MODELY}; pis = lambda k, p, o=0, m=(1, 1, 1): U[k].append(dict(pozice=[round(float(a), 4) for a in p], otoceni_y=o, meritko=[round(float(a), 5) for a in m]))
    for a, b, n, o in (((-34.5, -6), (-1, -6), 5, 0), ((11, -6), (37.5, -6), 4, 0), ((37.5, -6), (37.5, 56.5), 9, -90), ((37.5, 56.5), (-34.5, 56.5), 11, 180), ((-34.5, 56.5), (-34.5, -6), 9, 90)):
        a, b = np.array(a, float), np.array(b, float); d = (b - a) / n
        for i in range(n): c = a + d * (i + .5); pis("plot_dil", (c[0], 0, c[1]), o, (np.linalg.norm(d) / ROZTEC, 1, 1))
    pis("brana", (5, 0, -6)); pis("stul", (-1, 0, 51)); pis("stul", (9, 0, 51)); pis("stojan", (-21.4, 0, 46.5), 180); pis("striska", (4.1, 0, 51.1))
    for x, z in ((-14.4, 6.6), (25, 6.6), (-14.4, 38.2), (25, 38.2), (-3, -2.8), (13, -2.8)): pis("lucerna", (x, 0, z))
    pis("ohniste", (30, 0, 47.5))
    for x, z, o in ((33.76, 48.87, -109), (26.94, 50.07, 130), (29.31, 43.56, 10)): pis("kladovka", (x, 0, z), o)
    for x, y, z, o, m in ((29.5, 0, 0, 12, 1.9), (31.8, 0, .6, -19, 1.5), (29.9, 1.9, 0, 34, 1.3)): pis("bedna", (x, y, z), o, [m / 1.9] * 3)
    pis("sud", (26.4, 0, -.6)); pis("sud", (27, 0, 1.9), 70); pis("drevnik", (19.9, 0, 50.5)); pis("spalek", (17, 0, 45.6))
    for i in range(5): pis("molo_dil", (5, -2.15, -84.4 - 6 * i))
    return U

# ------------------------------------------------------------------ stavba, snimky


def stavba():
    os.makedirs(VEN, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    T.MATERIALY.update(DILY); mat = {k: T.material(k) for k in DILY}
    zapis = {"jednotka": "stud", "osy": "Roblox: Y nahoru, predek -Z, pocatek na zemi uprostred", "umisteni_poznamka": "dnesni mista ve hre: pozice = pocatek modelu, otoceni_y ve stupnich; stred site = pozice + otoceni * (stred * meritko)", "modely": {}}
    U = umisteni(); spatne = []; zdroje = {}
    for jm, f in MODELY.items():
        sb = bpy.data.collections.new(jm); bpy.context.scene.collection.children.link(sb)
        obs = [objekt(k, s, mat[k], sb) for k, s in f().items() if s]
        bpy.context.view_layer.update(); radky = []; lo, hi = np.full(3, 1e9), np.full(3, -1e9)
        for o in obs:
            z = zmer(o); k = o.name.split(".")[0]
            radky.append(dict(jmeno=k, rgb=list(DILY[k][1]), material=DILY[k][0], trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]]))
            lo, hi = np.minimum(lo, z["stred"] - z["velikost"] / 2), np.maximum(hi, z["stred"] + z["velikost"] / 2)
            if z["vady"] or z["prazdne"] or z["naruby"]: spatne.append((jm, k, z["vady"], z["prazdne"], z["naruby"]))
        n = sum(q["trojuhelniky"] for q in radky); print(f"MODEL {jm:13} troj {n:5} / {LIMIT[jm]} siti {len(obs)} od {lo.round(2)} do {hi.round(2)}")
        if n > LIMIT[jm]: spatne.append((jm, "troj", n))
        m = zapis["modely"][jm] = dict(soubor=jm + ".glb", poznamka=INFO[jm], trojuhelniku_celkem=n, limit=LIMIT[jm], velikost=[round(float(a), 4) for a in hi - lo], stred=[round(float(a), 4) for a in (lo + hi) / 2])
        if jm == "brana":
            (cx, cy, cz), w, h, tl = (BRANA_CEDULE[k] for k in ("stred", "sirka", "vyska", "tl"))
            m["psaci_plocha"] = {q: dict(stred=[cx, cz, s * tl / 2], normala=[0, 0, s], sirka=w, vyska=h, od=[cx - w / 2, cz - h / 2, s * tl / 2], do=[cx + w / 2, cz + h / 2, s * tl / 2]) for q, s in (("predni", -1), ("zadni", 1))}
        if jm == "stul": m["pracovni_deska"] = dict(vyska=STUL_VYSKA, od=[-3.5, -1.6], do=[3.5, 1.6])
        m["umisteni"] = U[jm]; m["dily"] = radky
        # v souboru maji site cista jmena, v pracovni scene s priponou modelu
        zbytek = [o for o in bpy.data.objects if o not in obs]
        for o in zbytek: o.name = "~" + o.name if not o.name.startswith("~") else o.name
        for o, q in zip(obs, radky): o.name = q["jmeno"]; o.data.name = q["jmeno"]
        assert [o.name for o in obs] == [q["jmeno"] for q in radky]
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, jm + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
        for o in obs: o.name = o.data.name = f"{jm}_{o.name}"
        zdroje[jm] = obs; sb.hide_render = sb.hide_viewport = True
    with open(os.path.join(VEN, "rekvizity.json"), "w", encoding="utf-8") as s: json.dump(zapis, s, indent=2, ensure_ascii=False)
    print("SPATNE", spatne)
    snimky(zdroje, U)
    assert not spatne, spatne
    print("HOTOVO stavba")


def rm(p, o=0, m=(1, 1, 1)):
    """Umisteni z Robloxu -> matice zde."""
    return Matrix.Translation((p[0], -p[2], p[1])) @ Matrix.Rotation(math.radians(o), 4, "Z") @ Matrix.Diagonal((m[0], m[2], m[1], 1))


def snimky(zdroje, U):
    sc = bpy.context.scene
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    m = bpy.data.materials["svetlo"].node_tree.nodes["Principled BSDF"]; m.inputs["Emission Color"].default_value = (1, .55, .15, 1); m.inputs["Emission Strength"].default_value = 1.0
    m = bpy.data.materials["uhliky"].node_tree.nodes["Principled BSDF"]; m.inputs["Emission Color"].default_value = (1, .2, .03, 1); m.inputs["Emission Strength"].default_value = 1.4
    def barva(jm, rgb):
        T.MATERIALY[jm] = ("", rgb, .9, 0); return T.material(jm)
    B = {k: barva(k, c) for k, c in dict(zem=(120, 146, 74), hlina=(150, 112, 74), voda=(70, 140, 170), nohy=(70, 78, 104), trup=(96, 168, 92), kuze=(236, 196, 150)).items()}
    def scena(jm):
        sb = bpy.data.collections.new(jm); sc.collection.children.link(sb); return sb
    def dej(sb, jm, M):
        for o in zdroje[jm]: k = bpy.data.objects.new("n_" + o.name, o.data); k.matrix_world = M; sb.objects.link(k)
    def figura(sb, p):
        p = v(*p)
        objekt("nohy", [kvadr(p + v(s * .5, 0, 1), (.96, .96, 2), .06) for s in (-1, 1)], B["nohy"], sb); objekt("trup", [kvadr(p + v(0, 0, 3), (2, .98, 2), .06)], B["trup"], sb)
        objekt("kuze", [kvadr(p + v(s * 1.5, 0, 3), (.96, .96, 2), .06) for s in (-1, 1)] + [valec(p + v(0, 0, 4), Z, [(.5, 0), (.6, .1), (.6, .9), (.5, 1)], 14)], B["kuze"], sb)
    svetla = scena("svetla"); slunce = []
    for uhel, sila in (((50, 0, 150), 3.0), ((60, 0, -30), .5)):
        l = bpy.data.lights.new("s", "SUN"); l.energy, l.angle = sila, .06; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in uhel]; svetla.objects.link(o); slunce.append(o)
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); svetla.objects.link(cam); sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    # A) vystavka: kamera kouka na predky
    A = scena("vystavka"); objekt("zem", [kvadr((0, 0, -.5), (300, 300, 1), .01)], B["zem"], A)
    M = lambda x, y, o=0: Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.radians(o), 4, "Z")
    dej(A, "striska", M(9, -12)); dej(A, "stul", M(14.2, -12)); dej(A, "stul", M(4.2, -12)); dej(A, "brana", M(-12.5, -14)); dej(A, "stojan", M(31, -10, 10))
    for i in range(3): dej(A, "plot_dil", M(-8 - 7.2 * i, -3.5))
    dej(A, "plot_sloupek", M(-8 + 3.6, -3.5))
    dej(A, "lucerna", M(-1.2, -4)); dej(A, "bedna", M(4.6, -3.2, 14)); dej(A, "sud", M(7.4, -3.4)); dej(A, "drevnik", M(12.2, -3.4)); dej(A, "spalek", M(17.4, -3.2)); dej(A, "ohniste", M(22, -2)); dej(A, "kladovka", M(22, 1.6, 8))
    dej(A, "molo_dil", M(-6, 7.5, 90) @ Matrix.Translation((0, 0, .7))); dej(A, "molo_dil", M(-12, 7.5, 90) @ Matrix.Translation((0, 0, .7))); figura(A, (1.5, -2.4, 0))
    # B) skutecne misto podle umisteni
    P = scena("misto"); J = lambda x0, x1, z0, z1, h: kvadr(((x0 + x1) / 2, -(z0 + z1) / 2, h - 5), (x1 - x0, z1 - z0, 10), 0)
    objekt("zem", [J(-90, -12.65, -78, 90, 0), J(23.35, 90, -78, 90, 0), J(-12.65, 23.35, -78, 8.35, 0), J(-12.65, 23.35, 36.35, 90, 0)], B["zem"], P); objekt("jama", [J(-13, 24, 8, 37, -8)], B["hlina"], P); objekt("voda", [J(-300, 300, -300, -78, -4)], B["voda"], P)
    for jm, L in U.items():
        for u in L: dej(P, jm, rm(u["pozice"], u["otoceni_y"], u["meritko"]))
    figura(P, (-7.6, -47.5, 0))
    def vyfot(cesta, sb, odkud, cil, mm, wh, smer=150):
        A.hide_render, P.hide_render = sb is not A, sb is not P; slunce[0].rotation_euler = [math.radians(a) for a in (50, 0, smer)]
        cam.location = odkud; cam.data.lens = mm; cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    R = lambda x, y, z: (x, -z, y)                        # Roblox -> zde
    vyfot(os.path.join(VEN, "nahled.png"), A, (7, 50, 16), (7.6, -4, 2.9), 33, (1920, 1000))
    vyfot(os.path.join(VEN, "nahled_detail.png"), P, R(2.2, 4.6, 40.5), R(4.6, 3.5, 51), 22, (1600, 1000), 165)
    vyfot(os.path.join(VEN, "nahled_misto.png"), P, R(5, 30, -36), R(5, 0, 22), 30, (1700, 1100))
    if len(sys.argv) > sys.argv.index("--") + 2:
        k = sys.argv[-1]
        for jm, a, b, mm, s in (("plot", R(-6, 4.6, -11.5), R(-11, 1.8, -6), 28, 150), ("brana", R(5, 4.6, -22), R(5, 5, -6), 28, 150), ("cedule", R(9, 5, -13), R(6, 7.5, -6), 40, 150), ("lucerna", R(-13, 4.6, 1.5), R(-13.7, 3.6, 6.6), 40, 150), ("stul", R(1.5, 4.6, 44.5), R(0, 2, 51), 35, 165),
                              ("sverak", R(3.5, 4.4, 46.2), R(1.4, 2.4, 49.3), 40, 165), ("strop", R(9, 4.6, 47), R(-2, 9.2, 53), 24, 165), ("ohniste", R(27.6, 4.6, 40.5), R(30.2, .5, 47.5), 35, 165), ("bedny", R(24.5, 4.6, 5), R(28.9, 1.2, .2), 30, -20),
                              ("drevnik", R(18.2, 4.6, 40.5), R(18.9, 1, 49), 32, 165), ("molo", R(5, 2.45, -80), R(5, -3, -95), 26, -20), ("molo_bok", R(-9, -1, -84), R(3, -3.5, -93), 30, 60), ("strecha", R(12, 14, 34), R(4, 7, 51), 32, 165)):
            vyfot(f"{k}/d_{jm}.png", P, a, b, mm, (1100, 760), s)
        for jm, o in naradi(rm((-21.4, 0, 46.5), 180)).items():
            if o.name not in P.objects: P.objects.link(o)
        vyfot(f"{k}/d_stojan.png", P, R(-21, 4.6, 57.5), R(-21.2, 3.9, 46.5), 24, (1400, 800), -20); vyfot(f"{k}/d_koliky.png", P, R(-18.5, 5.2, 51.2), R(-21, 4.8, 47), 28, (1300, 800), -20)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "rekvizity.blend"))


# poloha dilu drevo kazdeho naradi vuci pocatku stojanu (osy Robloxu), precteno ze hry
NARADI = {
    "lopata": (-3.75, 4.805, -.45, -1, 0, 0, 0, 0, -1, 0, -1, 0), "krumpac": (-1.45, 4.33, -.6, 0, -1, 0, 0, 0, 1, -1, 0, 0), "kladivo": (.75, 4.48, -.6, 0, -1, 0, 0, 0, 1, -1, 0, 0),
    "pila": (2.8564, 5.1638, -.5, 0, -1, 0, 0, 0, -1, 1, 0, 0), "zednicka_lzice": (4.55, 4.88, -.45, -1, 0, 0, 0, 0, -1, 0, -1, 0), "kbelik": (6.25, 1.54, -1.2, -1, 0, 0, 0, 1, 0, 0, 0, -1),
    "sekera": (-6.2139, 4.1815, -.6, 0, -1, 0, 0, 0, 1, -1, 0, 0)}


def naradi(zaklad=Matrix()):
    """Nacte hotove naradi a povesi ho tak, jak visi ve hre."""
    r = {}; C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))        # Roblox -> zde
    for jm, k in NARADI.items():
        pred = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(T.VEN, jm + ".glb")); nove = [o for o in bpy.data.objects if o not in pred]; bpy.context.view_layer.update()
        d = next(o for o in nove if "drevo" in o.name); q = np.array([o_ for o_ in (d.matrix_world @ u.co for u in d.data.vertices)]); s = C.inverted() @ Vector((q.min(0) + q.max(0)) / 2)
        M = Matrix((k[3:6] + k[0:1], k[6:9] + k[1:2], k[9:12] + k[2:3], (0, 0, 0, 1))) @ Matrix.Rotation(math.pi, 4, "Y")     # site ve Studiu jsou natocene o 180 kolem Y
        for o in nove:
            o.matrix_world = zaklad @ C @ M @ Matrix.Translation(-s) @ C.inverted() @ o.matrix_world; r[f"{jm}_{o.name}"] = o
            for c in o.users_collection: c.objects.unlink(o) if c.name != "Collection" and c is not bpy.context.scene.collection else None
    bpy.context.view_layer.update(); return r

# ------------------------------------------------------------------ kontrola exportu


def strom(obs, M=Matrix()):
    V, F = [], []
    for o in obs:
        n = len(V); V += [M @ o.matrix_world @ q.co for q in o.data.vertices]; F += [[n + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)


def kontrola():
    with open(os.path.join(VEN, "rekvizity.json"), encoding="utf-8") as s: zapis = json.load(s)["modely"]
    ok = set(zapis) == set(MODELY); schov = {}
    for jm, m in zapis.items():
        c = os.path.join(VEN, m["soubor"]); surove = T.surove_glb(c)       # zaroven overi, ze uzly nemaji transformace
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
        obs = {o.name: o for o in bpy.data.objects}; dobre = set(obs) == {q["jmeno"] for q in m["dily"]} == set(surove); horsi = n = slupek = 0
        for q in m["dily"]:
            z = zmer(obs[q["jmeno"]], svar=True); lo, hi = surove[q["jmeno"]]; n += z["troj"]; slupek += z["slupek"]
            d = max(np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max()); horsi = max(horsi, d)
            p = d < 1e-3 and z["troj"] == q["trojuhelniky"] and not (z["prazdne"] or z["naruby"] or z["vady"]); dobre &= bool(p)
            if not p: print("   CHYBA", jm, q["jmeno"], d, z)
        dobre &= n <= m["limit"] and n == m["trojuhelniku_celkem"]; ok &= bool(dobre)
        print(f"  {jm:13} siti {len(obs):2} troj {n:5} / {m['limit']:4} nejvetsi odchylka {horsi:.5f} uzavrenych slupek {slupek:3} {'OK' if dobre else 'CHYBA'}")
        if jm == "brana":
            q = next(q for q in m["dily"] if q["jmeno"] == "cedule"); p = m["psaci_plocha"]["predni"]
            sedi = np.allclose(q["velikost"], [p["sirka"], p["vyska"], .2], atol=1e-3) and np.allclose(q["stred"][:2], p["stred"][:2], atol=1e-3)
            t = strom(obs.values()); volno = all(t.ray_cast(Vector((p["stred"][0] + a * p["sirka"] * .499, 5 * s, p["stred"][1] + b * p["vyska"] * .499)), Vector((0, -s, 0)))[0].y * s > .0999 and abs(t.ray_cast(Vector((p["stred"][0] + a * p["sirka"] * .499, 5 * s, p["stred"][1] + b * p["vyska"] * .499)), Vector((0, -s, 0)))[0].y * s - .1) < 1e-3
                                                 for s in (1, -1) for a in np.linspace(-1, 1, 41) for b in np.linspace(-1, 1, 17))
            print("   cedule = kvadr psaci plochy", sedi, "| z obou stran nezakryta", volno); ok &= bool(sedi and volno)
        if jm == "stul":
            t = strom(obs.values()); H = [(h.z if h else -9) for h in (t.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0] for x in np.linspace(-3.45, 3.45, 60) for y in np.linspace(-1.55, 1.55, 200))]
            nej = max(q["stred"][1] + q["velikost"][1] / 2 for q in m["dily"]); print(f"   vrsek stolu {max(H):.4f}, nejnizsi mezi prkny {min(H):.4f}, nejvyssi bod modelu {nej:.4f}"); ok &= abs(nej - STUL_VYSKA) < 1e-3 and max(H) < STUL_VYSKA + 1e-3 and min(H) > STUL_VYSKA - .05
        if jm == "plot_dil":
            for k in (ROZTEC, 6.7, 6.625, 6.9444, 6.5455):      # 4 dily za sebou, paprsek zepredu i shora nesmi prolitnout mezerou
                T4 = [strom(obs.values(), Matrix.Translation((k * i, 0, 0)) @ Matrix.Diagonal((k / ROZTEC, 1, 1, 1))) for i in range(4)]
                mezer = sum(all(t.ray_cast(Vector((x, 5, z)), Vector((0, -1, 0)))[0] is None for t in T4) for z in PRICKY for x in np.linspace(-k / 2, k * 3.5 - .01, 1500)); print(f"   plot roztec {k}: mezer {mezer}"); ok &= mezer == 0
            # bez zmenseni, jen prekryte: konec pricky musi zustat uvnitr zacatku dalsi
            kon = [o for o in obs.values() if o.name == "drevo_stredni"][0]; print("   konec pricky x", round(max(q.co.x for q in kon.data.vertices), 4))
        if jm == "molo_dil":
            T3 = [strom(obs.values(), Matrix.Translation((0, -6 * i, 0))) for i in range(3)]; tr = [min((9 if h is None else -h.z) for h in (t.ray_cast(Vector((2.6, y, 5)), Vector((0, 0, -1)))[0] for t in T3)) for y in np.linspace(2.999, -14.999, 3000)]
            spary = sum(a < .29 <= b for a, b in zip(tr, tr[1:])); print(f"   molo 3 dily: nejhlubsi bod nad tramem {max(tr):.3f} (tram .29), spar {spary}, podil spar {np.mean(np.array(tr) > .2):.3f}"); ok &= max(tr) < .3
        if jm == "stojan":
            ko = strom([obs["rez"], obs["lano"]]); pr = strom([o for k, o in obs.items() if k not in ("rez", "lano")]); N = {}
            for k, o in naradi().items(): N.setdefault(next(j for j in NARADI if k.startswith(j)), []).append(o)
            for k, L in N.items():
                t = strom(L); vz = min((ko.find_nearest(o.matrix_world @ q.co)[3] for o in L for q in o.data.vertices)); print(f"   {k:15} prunik s koliky {len(t.overlap(ko)):3}  s prkny {len(t.overlap(pr)):3}  nejblizsi kolik {vz:.3f}")
                ok &= not t.overlap(ko)
    print("VYSLEDEK", "VSE OK" if ok else "CHYBA"); assert ok


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
