"""Nabytek, vybava a priroda pro dzunglovou zakladnu (druha a treti skupina v ReplicatedStorage.Zakladna.Dily).

  B -b --factory-startup -t 6 --python-exit-code 1 --python zakladna_vybaveni.py -- stavba [slozka na detaily] [jen,tyhle,kusy]
  ... -- kontrola   znovu nacte vybaveni.glb, porovna s JSON a s krabicemi

Zde (Blender): x doprava, y DOPREDU, z nahoru. V Robloxu (x, z, -y): predek = -Z. Kresli se od zeme (z = 0),
postav() pak kus dorovna na krabici a posune pocatek do jejiho STREDU.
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
from materialy import cocka, had, hrebik, obal, steblo, vrstva
from nastroje import X, Y, Z, deska, jed, kvadr, objekt, potah, slupka, v, zmer
from stroj import celni, tram, valec

VEN = os.path.join(T.KOREN, "zakladna", "vybaveni")
POMER = .995                                # kus je o 0.5 % mensi nez krabice
BAMBUS, DREVO, DOSEK, LIST, KAMEN, HLINA, KREM = (222, 178, 92), (150, 98, 54), (214, 176, 96), (86, 158, 62), (150, 146, 140), (190, 104, 66), (232, 206, 164)
KUSY = {  # id: (krabice v Robloxu, hlavni barva z Dily.LIST, nejvic trojuhelniku)
    "bed": ((4, 2.2, 7), (176, 58, 48), 400), "sleeping_mat": ((3, .4, 6.4), DOSEK, 400), "hammock": ((8, 3.4, 2.4), KREM, 400),
    "bench": ((4, 1.6, 1.3), DREVO, 400), "chair": ((1.6, 3, 1.6), DREVO, 400), "table": ((5, 2.6, 3), DREVO, 400),
    "sofa": ((6, 2.6, 2.8), BAMBUS, 400), "lounger": ((2.4, 2.2, 6), BAMBUS, 400), "rug": ((6, .12, 4), (196, 84, 58), 400),
    "chest": ((3, 2.2, 2), DREVO, 400), "crate": ((2, 2, 2), DREVO, 400), "barrel": ((1.9, 2.6, 1.9), DREVO, 400),
    "basket": ((1.6, 1.5, 1.6), DOSEK, 200), "shelf": ((4, 5, 1.2), DREVO, 400), "pot": ((1.4, 1.8, 1.4), HLINA, 200),
    "planter": ((4, 2.4, 1.4), DREVO, 400), "torch": ((.6, 3.2, .6), DREVO, 400), "lantern": ((.9, 1.5, .9), (255, 206, 96), 400),
    "brazier": ((2.4, 3.4, 2.4), KAMEN, 400), "campfire": ((5, 1.8, 5), KAMEN, 400), "spit": ((5, 3.4, 1), DREVO, 400),
    "furnace": ((5, 7.6, 5), HLINA, 500), "rain_barrel": ((3, 3.4, 3), DREVO, 400), "leaf_funnel": ((7, 2.4, 7), LIST, 400),
    "water_wheel": ((3, 12, 12), DREVO, 600), "water_chute": ((2.4, 1.2, 8), BAMBUS, 400), "fishing_rod": ((.6, 6, 4), BAMBUS, 400),
    "boat": ((4, 2.2, 10), DREVO, 500), "diving_board": ((2.2, 2.6, 8), BAMBUS, 400), "canopy": ((8, 1.2, 5), KREM, 400),
    "parasol": ((7, 7, 7), DOSEK, 400), "totem": ((2.6, 9, 2.6), DREVO, 500), "statue": ((4, 9, 4), KAMEN, 500),
    "scarecrow": ((4, 5.6, 1.4), DOSEK, 400), "crop_corn": ((1.4, 4, 1.4), LIST, 200), "crop_pumpkin": ((2, 1.4, 2), (232, 128, 44), 200),
    "crop_carrot": ((1, 1.2, 1), LIST, 200),
    "palm": ((12, 16, 12), LIST, 520), "bush": ((4, 3, 4), LIST, 400), "fern": ((3, 1.8, 3), LIST, 400), "flower": ((1.6, 1.6, 1.6), (232, 78, 62), 200),
    "vine": ((1.4, 5, .5), LIST, 400),
}
SVETLA = {"torch": (0, 1.3, 0), "lantern": (0, 0, 0), "brazier": (0, 1.6, 0), "campfire": (0, .2, 0), "furnace": (0, -1.9, -2.2)}   # z Dily.LIGHTS
BARVY = {  # klic: (material, RGB nebo None = hlavni barva kusu)
    "drevo": ("Wood", (150, 98, 54)), "drevo_t": ("Wood", (104, 68, 40)), "drevo_s": ("Wood", (206, 154, 92)),
    "bambus": ("SmoothPlastic", BAMBUS), "bambus_t": ("SmoothPlastic", (174, 126, 60)), "provaz": ("Fabric", (212, 180, 122)), "provaz_t": ("Fabric", (132, 90, 50)),
    "dosek": ("SmoothPlastic", DOSEK), "dosek_t": ("SmoothPlastic", (168, 126, 60)),
    "list": ("SmoothPlastic", LIST), "list_s": ("SmoothPlastic", (128, 192, 72)), "list_t": ("SmoothPlastic", (56, 116, 52)),
    "kamen": ("Slate", KAMEN), "kamen_t": ("Slate", (104, 102, 104)), "hlina": ("SmoothPlastic", HLINA), "hlina_t": ("SmoothPlastic", (132, 66, 44)), "saze": ("SmoothPlastic", (58, 34, 30)), "hlina_s": ("SmoothPlastic", (226, 160, 108)),
    "latka": ("Fabric", None), "krem": ("Fabric", (240, 226, 196)), "cervena": ("Fabric", (190, 62, 48)), "zem": ("Ground", (92, 62, 42)),
    "kov": ("Metal", (62, 60, 66)), "mosaz": ("Metal", (222, 170, 78)), "ohen": ("Neon", (255, 168, 52)), "sklo": ("Neon", (255, 206, 96)),
    "voda": ("SmoothPlastic", (64, 200, 204)), "tyrkys": ("SmoothPlastic", (64, 200, 190)), "plod": ("SmoothPlastic", (238, 132, 44)), "zluta": ("SmoothPlastic", (250, 204, 68)),
    "kvet": ("SmoothPlastic", (232, 78, 62)), "maso": ("SmoothPlastic", (188, 66, 48)), "kokos": ("SmoothPlastic", (120, 78, 44)), "kmen": ("Wood", (166, 112, 66)), "splavek": ("SmoothPlastic", (226, 62, 48)),
}

# ------------------------------------------------------------------ tvary


def loft(rady, zac=None, kon=None):
    """Prstence bodu; na konci vicko, nebo spicka v bode zac / kon."""
    n, m = len(rady[0]), len(rady); V = [p for r in rady for p in r]
    F = [(a * n + i, a * n + (i + 1) % n, (a + 1) * n + (i + 1) % n, (a + 1) * n + i) for a in range(m - 1) for i in range(n)]
    for bod, o in ((zac, 0), (kon, (m - 1) * n)):
        if bod is None: F.append(tuple(range(o, o + n)))
        else: V.append(v(*bod)); F += [(o + i, o + (i + 1) % n, len(V) - 1) for i in range(n)]
    return slupka(V, F)


def hul(a, b, r, r2=None, n=6):
    a, b = v(*a), v(*b); return valec(a, b - a, [(r, 0), (r if r2 is None else r2, np.linalg.norm(b - a))], n)


def uzly(a, b, r, kde, n=6, sirka=.12, k=1.16):
    """Kolinka bambusu / omotavky provazem na tyci a-b v podilech kde."""
    a, b = v(*a), v(*b); o = jed(b - a); return [hul(a + (b - a) * q - o * sirka / 2, a + (b - a) * q + o * sirka / 2, r * k, n=n) for q in kde]


def lst(body, sirky, tl=.05, prohnuti=.28, nahoru=Z):
    """Silny list: prvni a posledni bod jsou spicky, uprostred hreben, kraje svesene. 8 * (pocet sirek) troj."""
    B = [v(*b) for b in body]; R = []
    for i in range(1, len(B) - 1):
        t = jed(B[i + 1] - B[i - 1]); b = np.cross(v(*nahoru), t); b = jed(b) if np.linalg.norm(b) > 1e-3 else X; h = np.cross(t, b); w = sirky[i - 1] / 2
        R.append([B[i] + b * w - h * w * prohnuti, B[i] + h * tl, B[i] - b * w - h * w * prohnuti, B[i] - h * tl])
    return loft(R, B[0], B[-1])


def trs(p, pocet, delka, sirka, zdvih, pokles, dil, r, fi0=0.0, rozptyl=.12, tl=.05, prohnuti=.28, pata=.0):
    """Ruzice listu z bodu p: kazdy jde po parabole ven, dil = pocet mezilehlych bodu."""
    S = []
    for i in range(pocet):
        f = fi0 + 2 * math.pi * i / pocet + r.uniform(-rozptyl, rozptyl); q = r.uniform(.9, 1.08); o = v(math.cos(f), math.sin(f), 0); B = []
        for k in range(dil + 2):
            t = k / (dil + 1); B.append(v(*p) + o * (pata + delka * q * t) + Z * (zdvih * t - pokles * t * t) * q)
        W = [sirka * {1: (1,), 2: (.95, .85), 3: (.7, 1, .72), 4: (.62, 1, .95, .6), 5: (.5, .92, 1, .84, .52)}[dil][k] for k in range(dil)]
        S.append(lst(B, W, tl, prohnuti))
    return S


def kam(p, rozmer, seme, n=13):
    """Hranaty fasetovany kamen."""
    r = random.Random(seme); B = []
    for i in range(n):
        z = 1 - 2 * (i + .5) / n; f = i * 2.39996 + r.uniform(-.3, .3); q = math.sqrt(1 - z * z); d = v(q * math.cos(f), q * math.sin(f), z)
        d = d / (abs(d) ** 4).sum() ** .25 * r.uniform(.9, 1.05); B.append(v(*p) + d * v(*rozmer) / 2)
    return obal(B)


def plamen(p, r, h, n=6, naklon=(0, 0), fi=0.0, plocho=1.0):
    p = v(*p); kr = lambda q, z, o: [p + v(math.cos(fi + o + 2 * math.pi * i / n) * r * q + naklon[0] * (z / h) ** 2, math.sin(fi + o + 2 * math.pi * i / n) * r * q * plocho + naklon[1] * (z / h) ** 2, z) for i in range(n)]
    return loft([kr(.62, 0, 0), kr(1, h * .26, .25), kr(.62, h * .62, .5)], None, p + v(naklon[0], naklon[1], h))


def sud(R, r, h, n=12, dno=.15):
    """Soudek nahore otevreny (vika jsou zapustena o dno)."""
    return valec((0, 0, 0), Z, [(r, 0), (R, h * .32), (R, h * .68), (r, h), (r * .86, h), (r * .84, h - dno)], n)


def plachta(stanice, sir, n=5, tl=.06):
    """Latka: stanice = [(x, pulka sirky, z(t))], t = -1..1 pres sirku."""
    R = []
    for x, w, z in stanice:
        t = [-1 + 2 * i / (n - 1) for i in range(n)]
        R.append([v(x, w * a, z(a)) for a in t] + [v(x, w * a * .98, z(a) - tl) for a in t[::-1]])
    return loft(R)


# ------------------------------------------------------------------ nabytek. Kazda funkce vraci {dil: (barva, slupky)}, prvni dil = hlavni barva


def bed():
    D = [hul((s * 1.82, -3.32, 0), (s * 1.82, -3.32, 2.2), .18, n=8) for s in (-1, 1)] + [hul((s * 1.82, 3.32, 0), (s * 1.82, 3.32, 1.35), .18, n=8) for s in (-1, 1)]
    D += [tram((s * 1.80, -3.3, .72), (s * 1.80, 3.3, .72), .20, .42) for s in (-1, 1)] + [tram((-1.8, 3.34, .78), (1.8, 3.34, .78), .22, .50, Y)]
    D.append(kvadr((0, -3.34, 1.36), (3.5, .22, 1.05), .06))
    K = [kvadr((0, -.02, .98), (3.42, 6.3, .46), .09), kvadr((0, -2.38, 1.36), (2.5, 1.15, .38), .13, (.86, .8))]
    L = [kvadr((0, .92, 1.10), (3.62, 4.42, .52), .10), kvadr((0, -1.20, 1.17), (3.66, .62, .50), .09)]
    return dict(deka=("latka", L), ram=("drevo", D), polstar=("krem", K))


def sleeping_mat():
    M = [kvadr((0, 0, .10), (2.86, 6.1, .18), .04)] + [hul((-1.5, s * 3.08, .13), (1.5, s * 3.08, .13), .13, n=6) for s in (-1, 1)]
    P = []
    for i in range(5):                               # vzor rakosu do kosoctvercu
        y = -1.55 + i * 1.02
        for s in (-1, 1): P.append(tram((-1.28 * s, y - .5, .19), (1.28 * s, y + .5, .19), .09, .035))
    for s in (-1, 1): P.append(tram((s * 1.42, -2.95, .15), (s * 1.42, 2.95, .15), .13, .15))
    return dict(rohoz=("dosek", M), vzor=("dosek_t", P), polstar=("krem", [kvadr((0, -2.36, .29), (2.1, 1.0, .24), .09, (.88, .82))]))


def hammock():
    z = lambda x: (lambda t: 1.05 + 1.45 * abs(x / 2.75) ** 1.8 + .42 * t * t * (1 - (x / 3.4) ** 2))
    L = [plachta([(x, w, z(x)) for x, w in ((-2.75, .28), (-2.1, .85), (-1.1, 1.14), (0, 1.2), (1.1, 1.14), (2.1, .85), (2.75, .28))], 0, tl=.08)]
    D, P = [], []
    for s in (-1, 1):
        D += [hul((s * 3.45, 0, .1), (s * 3.86, 0, 3.4), .15, .13, 8), kvadr((s * 3.45, 0, .13), (.36, 2.4, .26), 0), tram((s * 3.5, 0, .75), (s * 2.6, 0, .2), .16, .16, Y)]
        P += [tram((s * 2.7, y, 2.48), (s * 3.74, 0, 2.95), .05, .05, Y) for y in (-.22, 0, .22)] + uzly((s * 3.45, 0, .1), (s * 3.86, 0, 3.4), .15, (.865,), 6, .22, 1.32)
    D.append(tram((-3.4, 0, .14), (3.4, 0, .14), .22, .18, Y))
    return dict(latka=("latka", L), stojan=("drevo", D), provaz=("provaz", P))


def bench():
    D = [kvadr((0, s * .33, 1.46), (4, .62, .28), .05) for s in (-1, 1)]
    N = [kvadr((s * 1.32, 0, .68), (.46, 1.16, 1.36), .05, (.94, .82)) for s in (-1, 1)] + [tram((-1.3, 0, .62), (1.3, 0, .62), .2, .26, Y)]
    return dict(sedak=("drevo", D), nohy=("drevo_t", N))


def chair():
    D = [hul((s * .66, .66, 0), (s * .64, .64, 1.36), .115, n=6) for s in (-1, 1)] + [hul((s * .64, -.58, 0), (s * .66, -.70, 3.0), .12, .10, 6) for s in (-1, 1)]
    D += [kvadr((0, 0, 1.36), (1.6, 1.56, .18), .045)] + [tram((-.64, y, z), (.64, y, z), .10, h, Y) for y, z, h in ((-.68, 2.72, .32), (-.65, 2.22, .24))]
    D += [tram((s * .65, -.58, .62), (s * .65, .62, .62), .10, .12) for s in (-1, 1)]
    P = [w for s in (-1, 1) for w in uzly((s * .64, -.58, 0), (s * .66, -.70, 3.0), .115, (.74, .9), 6, .12, 1.22)]
    return dict(kostra=("drevo", D), sedak=("cervena", [kvadr((0, .04, 1.54), (1.32, 1.28, .2), .07)]), provaz=("provaz", P))


def table():
    D = [kvadr((0, i * 1.0, 2.44), (5, .97, .32), .055) for i in (-1, 0, 1)]
    N = [kvadr((sx * 1.95, sy * 1.05, 1.15), (.44, .44, 2.3), .05) for sx in (-1, 1) for sy in (-1, 1)]
    N += [tram((sx * 1.95, -1.05, 2.12), (sx * 1.95, 1.05, 2.12), .26, .3) for sx in (-1, 1)] + [tram((-1.95, 0, .72), (1.95, 0, .72), .22, .26, Y)] + [tram((sx * 1.95, -1.05, .72), (sx * 1.95, 1.05, .72), .2, .26) for sx in (-1, 1)]
    return dict(deska=("drevo", D), nohy=("drevo_t", N))


def sofa():
    B, U = [], []
    for s in (-1, 1):
        B += [hul((s * 2.8, 1.18, 0), (s * 2.8, 1.18, 1.72), .19), hul((s * 2.8, -1.18, 0), (s * 2.8, -1.18, 2.6), .19), hul((s * 2.8, -1.38, 1.62), (s * 2.8, 1.40, 1.62), .16)]
        U += uzly((s * 2.8, 1.18, 0), (s * 2.8, 1.18, 1.72), .19, (.36,)) + uzly((s * 2.8, -1.18, 0), (s * 2.8, -1.18, 2.6), .19, (.8,))
    B += [hul((-3, 1.18, .62), (3, 1.18, .62), .17), hul((-3, -1.18, 2.28), (3, -1.18, 2.28), .17), kvadr((0, 0, .62), (5.4, 2.3, .22), 0)]
    P = [kvadr((s * 1.3, .1, .94), (2.52, 2.2, .46), .10) for s in (-1, 1)] + [kvadr((0, -.92, 1.66), (5.1, .44, 1.0), .11, (.98, .7))]
    return dict(kostra=("bambus", B), polstare=("krem", P), uzly=("bambus_t", U))


def lounger():
    B, U = [], []; zl = v(0, -.75, .86); hor = v(0, -2.9, 2.08)
    for s in (-1, 1):
        x = X * s * 1.05
        B += [hul(x + v(0, 3.0, .80), x + zl, .14), hul(x + zl + v(0, .1, -.05), x + hor, .13), hul(x + v(0, 2.45, 0), x + v(0, 2.45, .85), .14), hul(x + v(0, -.95, 0), x + v(0, -.95, .9), .14), hul(x + v(0, -2.35, 0), x + v(0, -2.35, 1.75), .12)]
        U += uzly(x + v(0, 3.0, .80), x + zl, .14, (.97,)) + uzly(x + zl, x + hor, .13, (.75,))
    kl = jed(hor - zl); kolmo = np.cross(kl, X); O = np.column_stack([X, kl, np.cross(X, kl)])
    P = [kvadr((0, 1.12, .98), (1.86, 3.66, .26), .08), kvadr((zl + hor) / 2 + O[:, 2] * .12 * np.sign(O[2, 2]), (1.86, 2.5, .26), .08, osy=O)]
    return dict(kostra=("bambus", B), polstar=("krem", P), uzly=("bambus_t", U))


def rug():
    L = [kvadr((0, 0, .04), (5.5, 4, .08), .012)]; K = []
    for s in (-1, 1): K += [tram((-2.45, s * 1.68, .075), (2.45, s * 1.68, .075), .16, .06, Y), tram((s * 2.42, -1.6, .075), (s * 2.42, 1.6, .075), .16, .06)]
    K += [cocka((x, 0, .08), X, Z, d, w, .04) for x, d, w in ((0, 1.9, 1.9), (-1.55, .9, 1.2), (1.55, .9, 1.2))]
    for s in (-1, 1): K += [cocka((s * 2.8, -1.86 + i * .372, .035), X, Z, .4, .2, .02) for i in range(11)]
    C = [cocka((0, 0, .118), X, Z, 1.0, 1.0, .02)] + [cocka((sx * 1.9, sy * 1.15, .08), X, Z, .55, .5, .03) for sx in (-1, 1) for sy in (-1, 1)]
    return dict(koberec=("latka", L), vzor=("krem", K), stred=("hlina_t", C))


def chest():
    vik = lambda x, k=1.0, z0=1.32: [v(x, y * k, z0 + z * k) for y, z in ((-.97, 0), (-.97, .34), (-.55, .82), (.55, .82), (.97, .34), (.97, 0))]
    D = [kvadr((0, 0, .72), (2.84, 1.88, 1.16), .04), loft([vik(-1.45), vik(1.45)])] + [kvadr((s * 1.2, 0, .1), (.32, 1.9, .2), 0) for s in (-1, 1)]
    K = []
    for x in (-1.12, 1.12): K += [loft([vik(x - .14, 1.045, 1.31), vik(x + .14, 1.045, 1.31)]), kvadr((x, 0, .72), (.28, 1.98, 1.18), 0)]
    K += [tram((-1.5, 0, 1.30), (1.5, 0, 1.30), 2.0, .10, Y)]
    M = [kvadr((0, 1.0, 1.32), (.44, .10, .52), .03), hul((0, 1.0, 1.24), (0, 1.09, 1.24), .10)]
    return dict(bedna=("drevo", D), pasy=("drevo_t", K), zamek=("mosaz", M))


def crate():
    D = [kvadr((0, 0, 1), (1.84, 1.84, 1.84), 0)]; R = [kvadr((sx * .87, sy * .87, 1), (.26, .26, 2), .035) for sx in (-1, 1) for sy in (-1, 1)]
    for z in (.13, 1.87):
        for s in (-1, 1): R += [tram((-.8, s * .885, z), (.8, s * .885, z), .2, .26, Y), tram((s * .885, -.8, z), (s * .885, .8, z), .2, .26, X)]
    T_ = [tram((-.76 * a, a * .915, .24), (.76 * a, a * .915, 1.76), .08, .22, Y) for a in (-1, 1)] + [tram((a * .915, -.76 * a, .24), (a * .915, .76 * a, 1.76), .08, .22, X) for a in (-1, 1)]
    T_ += [tram((-.8, y, 1.93), (.8, y, 1.93), .05, .04, Y) for y in (-.4, 0, .4)]
    return dict(bedna=("drevo", D), ram=("drevo_s", R), vzpery=("drevo_t", T_))


def barrel():
    O = [valec((0, 0, z - .1), Z, [(r, 0), (r2, .2)], 12) for z, r, r2 in ((.42, .895, .935), (2.18, .935, .895))]
    V = [hul((0, 0, 2.44), (0, 0, 2.50), .66, n=12), hul((0, .2, 2.48), (0, .2, 2.58), .12, n=6)]
    return dict(sud=("drevo", [sud(.95, .80, 2.6)]), obruce=("kov", O), viko=("drevo_s", V))


def basket():
    B = [valec((0, 0, 0), Z, [(.52, 0), (.76, .55), (.74, 1.12), (.60, 1.38), (.5, 1.1)], 10)]
    P = [valec((0, 0, z), Z, [(a, 0), (b, .13)], 10) for z, a, b in ((.24, .655, .72), (.72, .785, .78), (1.32, .69, .67))]
    # vicko okraje musi byt duty kruh, aby bylo videt dovnitr
    P[-1] = valec((0, 0, 1.33), Z, [(.55, 0), (.70, 0), (.64, .17)], 10, True)
    return dict(kos=("dosek", B), pruhy=("dosek_t", P[1:]))


def nadoba(p, r, h, n=7):
    return valec(p, Z, [(r * .6, 0), (r, h * .4), (r * .55, h * .8), (r * .75, h)], n)


def shelf():
    S = [tram((sx * 1.88, sy * .48, 0), (sx * 1.88, sy * .48, 5), .22, .22) for sx in (-1, 1) for sy in (-1, 1)]
    D = [kvadr((0, 0, z), (3.96, 1.2, .18), .035) for z in (.55, 2.0, 3.45, 4.72)]
    S += [tram((-1.85, -.54, .7), (1.85, -.54, 4.6), .1, .2, Y), tram((1.85, -.5, .7), (-1.85, -.5, 4.6), .1, .2, Y)]
    N = [nadoba((-1.2, .1, 2.08), .36, .95, 6), nadoba((.1, .05, 2.08), .27, .7, 6), nadoba((-.8, .1, 3.53), .36, .9, 6), kvadr((1.0, .05, .98), (1.3, .85, .68), 0)]
    return dict(police=("drevo", D), ram=("drevo_t", S), nadoby=("hlina", N))


def pot():
    B = [valec((0, 0, 0), Z, [(.38, 0), (.68, .62), (.66, .95), (.36, 1.42), (.50, 1.8), (.40, 1.8), (.28, 1.45)], 10)]
    P = [valec((0, 0, z), Z, [(a, 0), (b, .12)], 10) for z, a, b in ((.60, .70, .71), (1.0, .655, .59))]
    return dict(hrnec=("hlina", B), pruhy=("hlina_s", P[:1]))


def planter():
    r = random.Random(4)
    D = [kvadr((0, 0, .5), (3.84, 1.26, 1.0), .04)] + [tram((-2, s * .62, .98), (2, s * .62, .98), .16, .2, Y) for s in (-1, 1)] + [tram((s * 1.92, -.6, .98), (s * 1.92, .6, .98), .16, .2) for s in (-1, 1)]
    L = [w for i, x in enumerate((-1.2, 0, 1.2)) for w in trs((x, 0, 1.0), 5, .92, .52, 3.3, 2.0, 2, r, i * .5, .15)]
    L = [([tuple(np.array(q) * v(1, .70, 1)) for q in p], f) for p, f in L]
    return dict(truhlik=("drevo", D), hlina=("zem", [kvadr((0, 0, .99), (3.7, 1.1, .1), 0)] + [kvadr((x, 0, .5), (.16, 1.34, 1.0), 0) for x in (-1.2, 1.2)]), listy=("list", L))


def torch():
    D = [hul((0, 0, 0), (0, 0, 2.3), .10, .13)]
    K = [valec((0, 0, 2.02), Z, [(.15, 0), (.29, .34), (.29, .50), (.2, .52)], 8)] + uzly((0, 0, 0), (0, 0, 2.3), .125, (.62, .70), 6, .1, 1.35)
    return dict(tyc=("drevo", D), miska=("drevo_t", K), ohen=("ohen", [plamen((0, 0, 2.48), .24, .72, 7)]))


def lantern():
    ctv = lambda a, z: [v(sx * a, sy * a, z) for sx, sy in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    K = [loft([ctv(.36, 0), ctv(.42, .05), ctv(.40, .16), ctv(.30, .20)]), loft([ctv(.45, 1.02), ctv(.42, 1.09), ctv(.16, 1.27), ctv(.13, 1.33)])]
    K += [tram((sx * .30, sy * .30, .15), (sx * .30, sy * .30, 1.06), .075, .075) for sx in (-1, 1) for sy in (-1, 1)]
    k = [v(.105 * math.cos(f), 0, 1.395 + .105 * math.sin(f)) for f in [math.pi / 3 * i for i in range(6)]]; s = v(0, 0, 1.395)
    K.append(potah([[p + jed(p - s) * .0 + Y * .035, p - jed(p - s) * .05, p - Y * .035] for p in k], dokola=True))
    K += [tram((-.30, s * .315, .62), (.30, s * .315, .62), .04, .05, Y) for s in (-1, 1)] + [tram((s * .315, -.30, .62), (s * .315, .30, .62), .04, .05) for s in (-1, 1)]
    return dict(sklo=("sklo", [kvadr((0, 0, .62), (.56, .56, .86), .05)]), ram=("kov", K))


def brazier():
    S = [valec((0, 0, 0), Z, [(1.0, 0), (1.0, .28), (.62, .42), (.50, 1.35), (.72, 1.62), (1.2, 1.95), (1.2, 2.3), (1.0, 2.32), (.9, 2.12)], 8)]
    K = [valec((0, 0, 1.98), Z, [(1.1, 0), (1.235, .02), (1.235, .16), (1.1, .18)], 8, True)]
    K += [hul(v(math.cos(f), math.sin(f), 0) * .72 + Z * 2.12, v(-math.cos(f), -math.sin(f), 0) * .25 + Z * 2.62, .11, n=5) for f in (.3, 1.9, 3.4, 5.0)]
    return dict(podstavec=("kamen", S), kov=("drevo_t", K), ohen=("ohen", [plamen((0, 0, 2.2), .55, 1.2, 7)] + [plamen((math.cos(f) * .45, math.sin(f) * .45, 2.2), .28, .72, 5, (math.cos(f) * .1, math.sin(f) * .1)) for f in (.9, 3.0, 5.1)]))


def campfire():
    n = 9; S = [kam((1.86 * math.cos(f), 1.86 * math.sin(f), .42), (1.36, 1.36, .95), 30 + i, 12) for i in range(n) for f in [2 * math.pi * (i + .5) / n]]
    D = [hul((1.25 * math.cos(f), 1.25 * math.sin(f), .14), (-.22 * math.cos(f), -.22 * math.sin(f), .92), .17, .13, 6) for f in [2 * math.pi * i / 5 + .3 for i in range(5)]]
    O = [plamen((0, 0, .2), .62, 1.6, 7, (.05, 0))] + [plamen((.5 * math.cos(f), .5 * math.sin(f), .2), .34, 1.0, 5, (.1 * math.cos(f), .1 * math.sin(f))) for f in (.9, 3.9)]
    return dict(kameny=("kamen", S), polena=("drevo_t", D), ohen=("ohen", O))


def spit():
    D = []
    for s in (-1, 1):
        D += [kvadr((s * 1.95, 0, 1.45), (.34, .62, 2.8), .05, (.85, .55)), kvadr((s * 1.95, 0, .10), (.62, 1.0, .20), 0)]
        D += [tram((s * 1.95, a * .10, 2.62), (s * 1.95, a * .42, 3.4), .26, .17) for a in (-1, 1)]
    T_ = [hul((-2.5, 0, 3.02), (2.5, 0, 3.02), .11, n=8)]
    M = [valec((x - .33, 0, 3.02), X, [(.24, 0), (.38, .10), (.38, .56), (.24, .66)], 8) for x in (-.66, 0, .66)]
    return dict(stojan=("drevo", D), rozen=("drevo_s", T_), maso=("maso", M))


def furnace():
    kopule = [(2.30, 0), (2.42, 1.0), (2.24, 2.4), (1.70, 3.7), (.80, 4.7)]
    S = [valec((0, -.02, 0), Z, kopule, 12), valec((0, -.1, 4.3), Z, [(.86, 0), (.72, 2.75), (.95, 2.85), (.95, 3.3), (.66, 3.3), (.62, 3.05)], 8)]
    # portal: oblouk ve tvaru podkovy, uvnitr tma a ohen
    ob = lambda a, h, z0: [(-a, z0), (-a, h - a * .95)] + [(-a * math.cos(f), h - a * .95 + a * .95 * math.sin(f)) for f in [math.pi * k / 5 for k in range(1, 5)]] + [(a, h - a * .95), (a, z0)]
    ven, dovn = ob(1.52, 3.35, .0), ob(.95, 2.72, .0)
    S.append(slupka([v(a, y, b) for y in (1.5, 2.5) for o in (ven, dovn) for a, b in o],
                    [q for i in range(7) for q in ((i, i + 1, 9 + i, 8 + i), (16 + i, 17 + i, 25 + i, 24 + i), (i, i + 1, 17 + i, 16 + i), (8 + i, 9 + i, 25 + i, 24 + i))] + [(0, 8, 24, 16), (7, 15, 31, 23)]))
    r = random.Random(7); B = BVHTree.FromPolygons(*S[0]); C = []
    for f, z in ((15, 1.0), (165, 2.4), (205, 1.2), (285, 2.0), (118, 3.4), (45, 2.9)):     # vystouple cihly
        o = v(math.cos(math.radians(f)), math.sin(math.radians(f)), 0); h, nor, _, _ = B.ray_cast(Vector(o * 5 + Z * z), Vector(-o)); nor = v(*nor); t = jed(np.cross(Z, nor)); C.append(kvadr(v(*h), (.85, .42, .16), 0, osy=np.column_stack([t, np.cross(nor, t), nor])))
    D = [kvadr((0, 1.9, .2), (1.9, 1.0, .5), 0), deska(ob(.99, 2.78, .1), .06, 0, celni(1.86)), hul((0, -.1, 7.36), (0, -.1, 7.42), .64, n=8)]
    O = [plamen((0, 2.2, .45), .5, 2.1, 6, plocho=.5), plamen((-.5, 2.2, .45), .3, 1.05, 5, (-.06, 0), plocho=.7), plamen((.5, 2.2, .45), .3, 1.2, 5, (.06, 0), plocho=.7)]
    return dict(pec=("hlina", S + C), tma=("saze", D), ohen=("ohen", O))


def rain_barrel():
    O = [valec((0, 0, z - .14), Z, [(r, 0), (r2, .28)], 12) for z, r, r2 in ((.55, 1.40, 1.47), (2.85, 1.47, 1.40))]
    O += [hul((0, 1.35, .95), (0, 1.62, .95), .12), hul((0, 1.56, .72), (0, 1.56, 1.16), .08)]
    return dict(sud=("drevo", [sud(1.5, 1.27, 3.4, 12, .5)]), obruce=("provaz_t", O), voda=("voda", [hul((0, 0, 2.85), (0, 0, 3.16), 1.16, n=12)]))


def leaf_funnel():
    r = random.Random(3); L = []
    for i in range(8):
        f = 2 * math.pi * (i + .5) / 8; o = v(math.cos(f), math.sin(f), 0); h = .12 if i % 2 else 0
        L.append(lst([o * .25 + Z * .25, o * 1.1 + Z * (.75 + h), o * 2.2 + Z * (1.5 + h), o * 3.05 + Z * (2.02 + h), o * 3.72 + Z * (2.22 + h)], (1.15, 2.05, 1.65), .06, -.10))
    kr = lambda R, z, tl, n=10: potah([[v(math.cos(f) * (R - tl), math.sin(f) * (R - tl), z), v(math.cos(f) * (R + tl), math.sin(f) * (R + tl), z), v(math.cos(f) * R, math.sin(f) * R, z - tl * 2)] for f in [2 * math.pi * i / n for i in range(n)]], dokola=True)
    B = [hul((0, 0, 0), (0, 0, .62), .34, .44, 8), kr(2.35, 1.42, .09)] + [tram((.3 * math.cos(f), .3 * math.sin(f), .25), (2.35 * math.cos(f), 2.35 * math.sin(f), 1.36), .1, .1) for f in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4)]
    return dict(listy=("list", L), kostra=("bambus", B))


def water_wheel():
    n = 16; R = []; kr = lambda r, x: [v(x, r * math.cos(2 * math.pi * (i + .5) / n), r * math.sin(2 * math.pi * (i + .5) / n)) for i in range(n)]
    for s in (-1, 1):                                # dva vence, prurez obdelnik
        P = [kr(6.1, s * .96), kr(6.1, s * 1.26), kr(5.1, s * 1.26), kr(5.1, s * .96)]; R.append(potah([[P[j][i] for j in range(4)] for i in range(n)], dokola=True))
    L, S = [], []
    for i in range(n):                               # lopatky, mirne naklonene
        f = 2 * math.pi * i / n; o = v(0, math.cos(f), math.sin(f)); t = v(0, -math.sin(f), math.cos(f)); L.append(tram(o * 4.55 - t * .28, o * 5.9 + t * .1, 1.98, .16, X))
    for s in (-1, 1):
        for i in range(4):
            f = math.pi * (i + .5) / 4; o = v(0, math.cos(f), math.sin(f)); S.append(tram(o * 5.3 + X * s * (1.04 + .02 * i), -o * 5.3 + X * s * (1.04 + .02 * i), .15, .42, X))
    N = [hul((-1.24, 0, 0), (1.24, 0, 0), .92, n=8), hul((-1.5, 0, 0), (1.5, 0, 0), .42, n=8)]
    return dict(vence=("drevo", R), lopatky=("drevo_t", L), paprsky=("drevo_s", S + N))


def water_chute():
    B = [hul((s * .92, -4, .80), (s * .92, 4, .80), .30, n=8) for s in (-1, 1)] + [kvadr((0, 0, .46), (1.8, 7.9, .2), 0)] + [hul((-1.2, y, .2), (1.2, y, .2), .2) for y in (-2.9, 0, 2.9)]
    U = [w for s in (-1, 1) for w in uzly((s * .92, -4, .80), (s * .92, 4, .80), .30, (.14, .5, .86), 8, .3, 1.13)]
    return dict(zlab=("bambus", B), provazy=("provaz_t", U), voda=("voda", [kvadr((0, 0, .70), (1.5, 7.96, .3), 0)] + [cocka((x, y, .845), Y, Z, 1.4, .2, .03) for x, y in ((-.35, -2.2), (.3, -.4), (-.2, 1.5), (.38, 2.8))]))


def fishing_rod():
    C = [v(0, -1.95, 0), v(0, -1.35, 1.6), v(0, -.45, 3.5), v(0, .75, 5.2), v(0, 1.95, 5.95)]; R = []
    for i, (p, r) in enumerate(zip(C, (.13, .12, .09, .065, .035))):
        t = jed(C[min(i + 1, 4)] - C[max(i - 1, 0)]); h = np.cross(X, t); R.append([p + X * r * math.cos(a) + h * r * math.sin(a) for a in [math.pi / 3 * k for k in range(6)]])
    U = [w for a, b, r, q in ((C[0], C[1], .125, (.25, .5)), (C[1], C[2], .105, (.1, .7)), (C[2], C[3], .08, (.6,))) for w in uzly(a, b, r, q, 6, .12, 1.3)]
    U += [tram(C[4] + v(0, .02, 0), (0, 1.97, 2.2), .035, .035), hul((-.05, -1.42, 1.15), (.2, -1.36, 1.15), .2, n=8)]
    kul = [(.05, 0), (.27, .16), (.3, .32), (.2, .5), (.05, .58)]
    return dict(prut=("bambus", [loft(R)]), vlasec=("provaz_t", U), splavek=("splavek", [valec((0, 1.68, 1.72), Z, kul, 8)]))


def boat():
    st = [(-5, .14, 1.05, 2.2), (-3.9, 1.12, .28, 1.72), (-2.2, 1.78, .04, 1.46), (0, 1.94, 0, 1.38), (2.2, 1.72, .04, 1.48), (3.9, 1.02, .32, 1.78), (5, .14, 1.15, 2.2)]; R = []
    for y, w, k, o in st:
        u = max(w - .17, .05); d = k + min(.2, (o - k) * .4)
        R.append([v(-w, y, o), v(-w * .78, y, k + (o - k) * .32), v(0, y, k), v(w * .78, y, k + (o - k) * .32), v(w, y, o), v(u, y, o), v(u * .74, y, d + (o - d) * .28), v(0, y, d), v(-u * .74, y, d + (o - d) * .28), v(-u, y, o)])
    L = []
    for s in (-1, 1): L.append(loft([[v(s * (w + .06), y, o - .12), v(s * (w + .06), y, o + .05), v(s * (w - .17), y, o + .05), v(s * (w - .17), y, o - .12)] for y, w, k, o in st]))
    S = [kvadr((0, y, 1.02), (w, .72, .14), .03) for y, w in ((-2.3, 3.0), (.1, 3.35), (2.4, 2.5))]
    P = [tram((-1.05, -2.8, 1.24), (-.75, 1.3, 1.24), .1, .1), kvadr((-.72, 1.75, 1.24), (.5, 1.4, .09), .02)] + [kvadr((0, s * 4.93, 1.72), (.3, .3, 1.1), 0) for s in (-1, 1)]
    return dict(trup=("drevo", [loft(R)]), lem=("drevo_s", L + P), sedatka=("drevo_t", S))


def diving_board():
    n = 4; B = []; U = []
    for i in range(n):
        x = -.78 + i * .52; B.append(hul((x, -4, 2.05), (x, 4, 2.36), .27, n=6))
    for s in (-1, 1):
        for y, h in ((-3.3, 2.0), (-.9, 2.08)): B.append(hul((s * .82, y, 0), (s * .82, y, h), .2, n=6)); U += uzly((s * .82, y, 0), (s * .82, y, h), .2, (.42,), 6, .14, 1.15)
    for y, h in ((-3.3, 1.72), (-.9, 1.8)): B.append(hul((-1.1, y, h), (1.1, y, h), .17, n=6))
    U += [kvadr((0, y, z), (2.16, .3, .66), 0) for y, z in ((-3.3, 2.08), (-.9, 2.17), (3.55, 2.34))]
    D = [tram((s * .82, -3.2, .3), (s * .82, -1.0, 1.7), .14, .16) for s in (-1, 1)]
    return dict(bambus=("bambus", B), provaz=("provaz_t", U), vzpery=("drevo", D))


def canopy():
    st = [-3.75, -2.7, -1.4, 0, 1.4, 2.7, 3.75]
    L = [plachta([(x, 2.3 - .22 * (1 - (x / 3.75) ** 2), (lambda x: lambda t: .92 - .78 * (1 - (x / 3.75) ** 2) + .10 * (1 - t * t) - .06 * abs(t))(x)) for x in st], 0, tl=.07)]
    D = [hul((s * 3.83, -2.5, .95), (s * 3.83, 2.5, .95), .17, n=8) for s in (-1, 1)]
    P = [w for s in (-1, 1) for w in uzly((s * 3.8, -2.5, .95), (s * 3.8, 2.5, .95), .2, (.08, .36, .64, .92), 6, .24, 1.2)]
    return dict(plachta=("latka", L), tyce=("drevo", D), provaz=("provaz", P))


def parasol():
    n = 14; r = random.Random(2)
    def patro(R0, z0, R1, z1, zub):
        kr = lambda R, z, zu=0: [v(math.cos(f) * R * (1.0 if i % 2 else .87), math.sin(f) * R * (1.0 if i % 2 else .87), z - (zu if i % 2 else 0) + (r.uniform(-.05, .05) if zu else 0)) for i in range(n) for f in [2 * math.pi * (i + .5) / n]]
        return loft([kr(R1 * .7, z1 - .3), kr(R0, z0, zub), kr(R0 * .97, z0 + .22, zub * .6), kr(R1, z1)])
    D = [patro(3.5, 4.55, 1.5, 5.95, .5), patro(2.2, 5.65, .35, 6.75, .4)]
    B = [hul((0, 0, 0), (0, 0, 6.5), .2, .16, 8), valec((0, 0, 0), Z, [(.62, 0), (.55, .22), (.3, .34)], 8)] + [tram((0, 0, 4.0), (2.1 * math.cos(f), 2.1 * math.sin(f), 5.05), .12, .12) for f in (.8, 2.37, 3.94, 5.51)]
    U = [hul((0, 0, 6.62), (0, 0, 7.0), .34, .14, 8)] + uzly((0, 0, 0), (0, 0, 6.5), .18, (.36,), 8, .18, 1.25)
    return dict(strecha=("dosek", D), tyc=("bambus", B), uzly=("bambus_t", U))


def totem():
    D = [kvadr((0, 0, 1.45), (2.1, 2.1, 2.5), .16, (.94, .94)), kvadr((0, 0, 4.0), (2.2, 2.1, 2.4), .16, (.92, .92)), kvadr((0, 0, 6.45), (2.0, 1.95, 2.3), .16, (.95, .95))]
    K, T_ = [], [kvadr((0, 0, .15), (2.6, 2.4, .3), 0)]
    for z in (2.74, 5.24): T_.append(kvadr((0, 0, z), (2.3, 2.2, .18), 0))
    for z, a in ((1.9, .48), (4.45, .52), (6.95, .46)):      # oci, oboci, usta
        for s in (-1, 1):
            K.append(hul((s * a, .9, z), (s * a, 1.12, z), .34, .29, 5)); T_.append(cocka((s * a, 1.11, z), Z, Y, .36, .36, .06)); D.append(tram((s * (a - .34), 1.0, z + .34), (s * (a + .42), 1.0, z + .56), .3, .17, Y))
    T_ += [kvadr((0, 1.0, .85), (1.3, .14, .5), 0), kvadr((0, 1.02, 3.35), (1.45, .14, .42), 0)]
    K += [steblo((x, 1.05, .62), (x, 1.1, .95), .3, X) for x in (-.42, .42)]
    D += [kvadr((0, 1.12, 1.5), (.42, .3, .6), 0, (.6, .5)), kvadr((0, 1.14, 4.0), (.46, .3, .6), 0, (.6, .5))]
    K.append(loft([[v(-.42, .92, 6.75), v(.42, .92, 6.75), v(.36, .92, 6.2), v(-.36, .92, 6.2)]], None, (0, 1.55, 6.15)))   # zobak
    for s in (-1, 1): D.append(deska([(s * .8, 5.7), (s * 1.3, 6.4), (s * 1.3, 7.3), (s * .8, 7.0)], .3, 0, celni(-.1)))      # kridla
    K += [lst([(x * .3, 0, 7.4), (x * .8, 0, 8.2 - abs(x) * .1), (x * 1.15, 0, 9 - abs(x) * .55)], (.52,), .12, 0, Y) for x in (-1, 0, 1)]
    return dict(kul=("drevo", D), malba=("krem", K), tma=("drevo_t", T_))


def statue():
    S = [kvadr((0, 0, .32), (4, 4, .64), .08), kvadr((0, 0, .86), (3.4, 3.4, .5), 0), kvadr((0, -.1, 2.75), (2.5, 1.9, 3.4), .16, (.86, .9)), kvadr((0, 0, 5.75), (2.35, 2.0, 2.7), .16, (.92, .92)), kvadr((0, -.1, 7.35), (2.9, 2.2, .7), .10, (.94, .94))]
    S += [kvadr((s * 1.38, .1, 3.2), (.62, .9, 2.2), 0, (.9, .8)) for s in (-1, 1)] + [tram((s * 1.3, .62, 2.3), (s * .28, 1.02, 2.55), .5, .5, Z) for s in (-1, 1)]
    S += [kvadr((0, 1.05, 6.42), (2.0, .4, .34), 0), kvadr((0, 1.12, 5.72), (.56, .5, 1.1), 0, (.6, .5))] + [kvadr((s * .72, 1.0, 1.4), (.85, 1.0, .6), 0, (.9, .8)) for s in (-1, 1)]
    S += [kvadr((0, -.1, 8.1), (2.2, .7, .9), 0, (.7, .8))]
    T_ = [kvadr((0, 1.0, 4.92), (1.2, .14, .24), 0), kvadr((0, 0, 1.12), (3.0, 2.9, .12), 0)] + [kvadr((s * .55, .98, 6.05), (.62, .1, .42), 0) for s in (-1, 1)]
    K = [kvadr((s * .55, 1.03, 6.04), (.36, .1, .26), 0) for s in (-1, 1)] + [kvadr((0, .92, 4.1), (.7, .3, .7), .1)] + [hul((s * 1.1, 0, 5.7), (s * 1.42, 0, 5.7), .42, n=6) for s in (-1, 1)] + [cocka((0, 1.0, 7.36), X, Y, .8, .5, .12)]
    K += [lst([(x * .5, .34, 7.5), (x * .85, .38, 8.3 - abs(x) * .1), (x * 1.2, .34, 9 - abs(x) * .4)], (.62,), .14, 0, Y) for x in (-1, 0, 1)]
    return dict(socha=("kamen", S), tma=("kamen_t", T_), zdobeni=("tyrkys", K))


def scarecrow():
    r = random.Random(5); D = [hul((0, 0, 0), (0, 0, 4.4), .13, n=6), hul((-1.75, 0, 3.55), (1.75, 0, 3.55), .10, n=6)] + [kvadr((s * .2, .47, 4.55), (.13, .12, .16), 0) for s in (-1, 1)] + [tram((-.2, .47, 4.24), (.2, .49, 4.24), .07, .07, Y)]
    S = [kvadr((0, 0, 4.42), (.96, .92, .88), .16), loft([[v(math.cos(f) * a, math.sin(f) * a * .72, z) for f in [2 * math.pi * i / 8 for i in range(8)]] for a, z in ((.96, 4.76), (.92, 4.86), (.46, 4.96), (.34, 5.35))], None, (.12, 0, 5.6))]
    for s in (-1, 1):
        for i in range(5): f = i * 1.257; S.append(steblo((s * 1.6, .1 * math.cos(f), 3.55 + .1 * math.sin(f)), (s * 2.0, .3 * math.cos(f), 3.55 + .3 * math.sin(f)), .16, (0, -math.sin(f), math.cos(f))))
    for i in range(9): f = 2 * math.pi * i / 9; S.append(steblo((.5 * math.cos(f), .32 * math.sin(f), 1.95), (.66 * math.cos(f), .46 * math.sin(f), 1.35 + r.uniform(-.1, .1)), .3, (-math.sin(f), math.cos(f), 0)))
    K = [kvadr((0, 0, 2.82), (1.35, .86, 1.95), .08, (.82, .8))] + [tram((s * .4, 0, 3.52), (s * 1.62, 0, 3.55), .46, .52, Y) for s in (-1, 1)]
    return dict(slama=("dosek", S), kosile=("cervena", K), kuly=("drevo_t", D))


def crop_corn():
    r = random.Random(7); L = [hul((0, 0, 0), (0, 0, 3.4), .1, .05, 5)]
    for i in range(7): f = i * 2.4; z = .35 + i * .40; o = v(math.cos(f), math.sin(f), 0); L.append(lst([o * .04 + Z * z, o * .32 + Z * (z + .62), o * .58 + Z * (z + .66), o * .76 + Z * (z + .25)], (.27, .22), .03, .3))
    K = [loft([[p + v(math.cos(a) * q, math.sin(a) * q, z) for a in [2 * math.pi * k / 5 for k in range(5)]] for q, z in ((.15, .12), (.14, .5))], p, p + v(.02, 0, .74)) for p in (v(.17, .08, 1.45), v(-.15, -.08, 1.95))]
    K += [steblo((0, 0, 3.3), (math.cos(f) * .2, math.sin(f) * .2, 4.0 - .1 * i), .12, (math.sin(f), -math.cos(f), 0)) for i, f in enumerate((.5, 2.6, 4.7))]
    return dict(listy=("list", L), klasy=("zluta", K))


def crop_pumpkin():
    n = 16; kr = lambda R, z: [v(math.cos(f) * R * (1 if i % 2 else .86), math.sin(f) * R * (1 if i % 2 else .86), z) for i in range(n) for f in [2 * math.pi * (i + .5) / n]]
    P = [loft([kr(.62, .06), kr(.98, .52), kr(.72, 1.0)], (0, 0, .04), (0, 0, .94))]
    L = [hul((0, 0, .9), (.1, .04, 1.4), .13, .09, 5)] + [lst([(.1 * a, .1 * b, 1.0), (.42 * a, .42 * b, 1.18), (.92 * a, .92 * b, .72)], (.62,), .04, .2) for a, b in ((.9, .5), (-.8, .65), (-.2, -1))]
    return dict(dyne=("plod", P), listy=("list", L))


def crop_carrot():
    r = random.Random(9); L, K = [], []
    for i, (x, y) in enumerate(((.22, .14), (-.22, .16), (.0, -.24))):
        K.append(loft([[v(x + math.cos(a) * q, y + math.sin(a) * q, z) for a in [2 * math.pi * k / 6 for k in range(6)]] for q, z in ((.15, .05), (.17, .28))], None, (x, y, .40)))
        for j in range(4): f = j * 1.571 + i; o = v(math.cos(f), math.sin(f), 0); p = v(x, y, .36); L.append(lst([p, p + o * .11 + Z * .42, p + o * .25 + Z * r.uniform(.62, .84)], (.17,), .025, .2))
    return dict(nat=("list", L), mrkev=("plod", K), zem=("zem", [valec((0, 0, 0), Z, [(.5, 0), (.44, .1)], 8)]))


# ------------------------------------------------------------------ priroda


def palm():
    r = random.Random(4); n = 7; osa = lambda t: v(-2.3 + 2.3 * t ** .7, .25 * math.sin(t * 3), 12.9 * t); R = []; m = 6
    for i in range(m):                               # kmen z nasazenych prstencu, kazdy se nahoru rozsiruje
        for q, w in ((0, .80), (.90, 1.06)):
            t = (i + q) / m; a = (1.28 - .52 * t) * w * (1.18 if i == 0 and q == 0 else 1); p = osa(t); R.append([p + v(math.cos(f) * a, math.sin(f) * a, 0) for f in [2 * math.pi * k / n for k in range(n)]])
    c = osa(1); L = []
    for i in range(8):
        f = 2 * math.pi * (i + .5) / 8 + r.uniform(-.08, .08); o = v(math.cos(f), math.sin(f), 0); d = 6.3 * r.uniform(.95, 1.03); nahoru = 3.9 if i % 2 else 2.2; dolu = 6.2 if i % 2 else 6.6
        B = [c + o * d * t + Z * (.1 + nahoru * 1.6 * t - dolu * t * t) for t in (0, .2, .42, .64, .84, 1.0)]; L.append(lst(B, (1.7, 3.1, 2.6, 1.5), .17, .42))
    K = [kam(c + v(.75 * math.cos(f), .75 * math.sin(f), -.45), (.95, .95, 1.0), 5 + i, 10) for i, f in enumerate((.6, 2.7, 4.6))]
    return dict(listy=("list", L), kmen=("kmen", [loft(R)]), kokosy=("kokos", K))


def bush():
    r = random.Random(8)
    L = trs((0, 0, .3), 8, 1.95, 1.15, 3.6, 3.3, 2, r, 0, .1, .06) + trs((0, 0, 1.0), 6, 1.6, 1.1, 3.7, 2.9, 2, r, .3, .1, .06)
    S = trs((0, 0, 1.65), 5, 1.15, .95, 2.7, 1.75, 2, r, .1, .15, .05) + trs((0, 0, .25), 5, 1.7, .5, 1.5, 1.35, 1, r, .5, .1, .05)
    return dict(listy=("list", L), svetle=("list_s", S), stred=("list_t", [kam((0, 0, 1.0), (1.6, 1.6, 1.9), 3, 12)]))


def fern():
    r = random.Random(6)
    return dict(listy=("list", trs((0, 0, .1), 9, 1.55, .5, 3.1, 2.95, 3, r, 0, .1, .04, .35)), svetle=("list_s", trs((0, 0, .15), 6, .95, .4, 3.3, 1.8, 2, r, .35, .12, .04, .35)))


def flower():
    r = random.Random(3); c = v(0, .12, 1.05); nor = jed(v(0, .75, 1)); a = X; b = np.cross(nor, a); K = []
    for i in range(5): f = 2 * math.pi * i / 5 + .3; o = a * math.cos(f) + b * math.sin(f); K.append(lst([c, c + o * .30 + nor * .14, c + o * .52 + nor * .15, c + o * .70 + nor * .02], (.42, .46), .035, .12, nor))
    L = trs((0, 0, .08), 5, .82, .42, 1.25, 1.15, 2, r, .6, .1, .035) + [tram((0, 0, 0), c - nor * .02, .1, .1)]
    T_ = [hul(c, c + nor * .44, .05, .035, 5), kam(c + nor * .46, (.17, .17, .17), 2, 8)]
    return dict(kvet=("kvet", K), listy=("list", L), stred=("zluta", T_))


def vine():
    r = random.Random(12); L, S = [], []; osa = lambda q, z: v(q * .22 + .12 * math.sin(z * 2 + q), -.12, z)
    for q, dol in ((-1, .9), (1, .3)): L.append(loft([[osa(q, z) + v(math.cos(f) * .05, math.sin(f) * .05, 0) for f in (0, 2.1, 4.2)] for z in (5, 3.6, 2.2, dol)]))
    for i in range(15):
        z = 4.85 - i * .30; q = -1 if i % 2 else 1; s = r.choice((-1, 1)) if i % 3 else q; p = osa(q, z); o = v(s * r.uniform(.65, 1), .28, 0); d = .52 * r.uniform(.85, 1.1)
        (S if i % 4 == 1 else L).append(lst([p, p + o * d * .45 + v(0, .12, -.05), p + o * d * .85 + v(0, .08, -.32), p + o * d + v(0, 0, -.62)], (.36, .32), .035, .22, (0, 1, .5)))
    return dict(listy=("list", L), svetle=("list_s", S))


# ------------------------------------------------------------------ stavba


def postav(jm):
    """Dorovna kus na krabici, pocatek do stredu. Slupky se nepatrne zmensi kazda jinak, aby jim nesplynuly rohy."""
    D = globals()[jm](); (x, y, z), _, _ = KUSY[jm]; cil = v(x, z, y) * POMER
    P = np.array([p for _, s in D.values() for q in s for p in q[0]]); lo, hi = P.min(0), P.max(0); m = cil / (hi - lo); r = {}
    assert np.isfinite(P).all(), (jm, "NaN")
    print(f"  {jm}: dorovnani {m.round(3)}" + ("  <<<" if abs(m - 1).max() > .12 else ""))
    for k, (b, slupky) in D.items():
        ven = []
        for i, (V, F) in enumerate(slupky):
            V = (np.array(V) - (lo + hi) / 2) * m; s = V.mean(0); V = s + (V - s) * (1 - .0006 * (i % 7)); ven.append(([tuple(p) for p in V], F))
        r[k] = (b, ven)
    return r


def uvnitr(slupky, p):
    """Je bod v nekterem telese? (pocet pruchodu paprsku)"""
    for V, F in slupky:
        B = BVHTree.FromPolygons([tuple(q) for q in V], F); o = Vector(p); s = Vector((.123, .456, .881)).normalized(); n = 0
        while True:
            h = B.ray_cast(o, s)
            if h[0] is None: break
            n += 1; o = h[0] + s * 1e-5
        if n % 2: return True
    return False


def stavba():
    os.makedirs(VEN, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True)
    jen = sys.argv[-1].split(",") if sys.argv[-1].split(",")[0] in KUSY else list(KUSY)
    detail = next((a for a in sys.argv[1:] if os.path.isdir(a)), None); kusy, zapis, spatne = {}, {}, []
    sb = bpy.data.collections.new("vybaveni"); bpy.context.scene.collection.children.link(sb)
    for jm in jen:
        vel, hlavni, limit = KUSY[jm]; kusy[jm] = []; radky = []; L, H = [], []; hotovo = postav(jm)
        for i, (dil, (barva, slupky)) in enumerate(hotovo.items()):
            mat, rgb = BARVY[barva]; rgb = hlavni if i == 0 else rgb; klic = f"{mat}_{'_'.join(map(str, rgb))}"
            T.MATERIALY[klic] = ("", rgb, .75, 0); m = bpy.data.materials.get(klic) or T.material(klic); o = objekt(f"{jm}__{dil}", slupky, m, sb); kusy[jm].append(o)
            if mat == "Neon": b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value; b.inputs["Emission Strength"].default_value = .8
            z = zmer(o); L.append(z["stred"] - z["velikost"] / 2); H.append(z["stred"] + z["velikost"] / 2)
            radky.append(dict(jmeno=o.name, rgb=list(rgb), material=mat, trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]]))
            if i == 0: radky[-1]["barva"] = True
            if z["vady"] or z["prazdne"] or z["naruby"]: spatne.append((o.name, z["vady"], z["prazdne"], z["naruby"]))
        lo, hi = np.min(L, 0), np.max(H, 0); troj = sum(q["trojuhelniky"] for q in radky)
        if troj > limit or troj < 80 or len(radky) > 3: spatne.append((jm, "troj", troj, limit))
        if jm in SVETLA:
            x, y, z = SVETLA[jm]; sviti = [s for b, s in hotovo.values() if BARVY[b][0] == "Neon"][0]
            if not uvnitr(sviti, (x, -z, y)): spatne.append((jm, "svetlo mimo plamen"))
        print(f"KUS {jm:13} troj {troj:4}/{limit} {[q['trojuhelniky'] for q in radky]} velikost {(hi - lo).round(3)}")
        zapis[jm] = dict(krabice=list(vel), trojuhelniku_celkem=troj, dily=radky)
    print("SPATNE", spatne)
    if len(jen) == len(KUSY):
        bpy.ops.object.select_all(action="DESELECT")
        for obs in kusy.values():
            for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, "vybaveni.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
        with open(os.path.join(VEN, "vybaveni.json"), "w", encoding="utf-8") as s:
            json.dump({"jednotka": "stud", "osy": "Roblox: Y nahoru, predek -Z, pocatek = STRED krabice z Dily.LIST", "kusy": zapis}, s, indent=2, ensure_ascii=False)
    snimky(kusy, sb, detail, len(jen) == len(KUSY))
    assert not spatne, spatne
    print("HOTOVO stavba")


def snimky(kusy, zdroj, detail, vse):
    sc = bpy.context.scene; zdroj.hide_render = True; sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    for uhel, sila in (((46, 0, -32), 2.5), ((60, 0, 150), .5)):
        l = bpy.data.lights.new("s", "SUN"); l.energy, l.angle = sila, .05; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in uhel]; sb.objects.link(o)
    def barva(jm, rgb):
        T.MATERIALY[jm] = ("", rgb, .9, 0); return T.material(jm)
    objekt("zem", [kvadr((0, 0, -.5), (400, 400, 1.0), .01)], barva("zem", (150, 118, 88)), sb); pismo = barva("pismo", (40, 34, 30))
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); sb.objects.link(cam); sc.camera = cam; cam.data.clip_start = .05
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    def rada(ids, y, uhel=152, mez=.9, popis=True):     # predek (+y) natoceny ke kamere vlevo dolu
        sirky = [abs(KUSY[j][0][0] * math.cos(math.radians(uhel))) + abs(KUSY[j][0][2] * math.sin(math.radians(uhel))) for j in ids]; x = -(sum(sirky) + mez * (len(ids) - 1)) / 2; pul = -x; r = []
        for j, s in zip(ids, sirky):
            for o in kusy[j]:
                k = bpy.data.objects.new("n", o.data); k.matrix_world = Matrix.Translation((x + s / 2, y, KUSY[j][0][1] / 2)) @ Matrix.Rotation(math.radians(uhel), 4, "Z"); sb.objects.link(k); r.append(k)
            if popis:
                c = bpy.data.curves.new("t", "FONT"); c.body = j; c.size = .55; c.align_x = "CENTER"; c.materials.append(pismo); k = bpy.data.objects.new("t", c)
                hl = (abs(KUSY[j][0][0] * math.sin(math.radians(uhel))) + abs(KUSY[j][0][2] * math.cos(math.radians(uhel)))) / 2; k.location = (x + s / 2, y - hl - .75, .02); sb.objects.link(k); r.append(k)
            x += s + mez
        return r, pul
    def vyfot(cesta, odkud, cil, mm, wh):
        cam.location = odkud; cam.data.lens = mm; cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    rady = [["torch", "lantern", "pot", "basket", "flower", "crop_carrot", "crop_pumpkin", "crop_corn", "fern", "chair", "barrel", "crate", "vine", "fishing_rod"],
            ["bench", "chest", "brazier", "rain_barrel", "planter", "shelf", "scarecrow", "bush", "spit"],
            ["bed", "sleeping_mat", "sofa", "lounger", "table", "rug", "campfire"],
            ["hammock", "canopy", "diving_board", "water_chute", "boat"],
            ["furnace", "totem", "statue", "parasol", "leaf_funnel", "water_wheel", "palm"]]
    if detail:
        skup = [s for r in rady for s in ((r[:len(r) // 2], r[len(r) // 2:]))] if vse else [list(kusy)[i:i + 5] for i in range(0, len(kusy), 5)]
        for i, ids in enumerate(skup):
            r, pul = rada(ids, 0); h = max(KUSY[j][0][1] for j in ids); d = max(pul * 2.35, h * 2.1) + 3
            vyfot(f"{detail}/v{i}.png", (0, -d * .88, d * .42 + h * .4), (0, -.2, h * .36), 38, (1700, 850))
            for o in r: bpy.data.objects.remove(o)
    if vse:
        y = 0
        for ids, dy in zip(rady, (8.5, 11.5, 13, 15, 0)): rada(ids, y, mez=1.1); y += dy
        vyfot(os.path.join(VEN, "nahled.png"), (0, -37, 44), (0, 21.5, 2), 36, (2600, 2100))


def kontrola():
    with open(os.path.join(VEN, "vybaveni.json"), encoding="utf-8") as s: zapis = json.load(s)["kusy"]
    c = os.path.join(VEN, "vybaveni.glb"); surove = T.surove_glb(c); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
    obs = {o.name: o for o in bpy.data.objects if o.type == "MESH"}; jmena = [q["jmeno"] for k in zapis.values() for q in k["dily"]]
    vse = set(zapis) == set(KUSY) and set(obs) == set(jmena) == set(surove) and len(jmena) == len(set(jmena)); print("kusu", len(zapis), "siti", len(jmena), "jmena sedi", vse)
    for jm, (vel, hlavni, limit) in KUSY.items():
        d = vady = troj = 0; ok = True; dily = zapis[jm]["dily"]; L, H = [], []
        for q in dily:
            z = zmer(obs[q["jmeno"]], svar=True); lo, hi = surove[q["jmeno"]]; L.append(lo); H.append(hi); troj += z["troj"]; vady += z["vady"] + z["prazdne"] + z["naruby"]; ok &= z["troj"] == q["trojuhelniky"]
            d = max(d, np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max())
        lo, hi = np.min(L, 0), np.max(H, 0); pom = (hi - lo) / v(*vel)
        ok = ok and d < 1e-3 and not vady and 80 <= troj <= limit and len(dily) <= 3 and bool((pom >= .97).all() and (pom <= 1).all() and np.abs(lo + hi).max() < .02) and [bool(q.get("barva")) for q in dily] == [True] + [False] * (len(dily) - 1) and tuple(dily[0]["rgb"]) == hlavni
        vse &= ok; print(f"  {jm:13} troj {troj:4}/{limit} dilu {len(dily)} proti krabici {pom.round(3)} odchylka {d:.5f} vady {vady} {'OK' if ok else 'CHYBA'}")
    print("VYSLEDEK", "VSE OK" if vse else "CHYBA"); assert vse


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
