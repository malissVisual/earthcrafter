"""Stavebnice zakladny v dzungli, skupina "konstrukce": bambus, doskova strecha, klady, kamen, jil, bazen, trava.

  B -b --factory-startup -t 6 --python-exit-code 1 --python zakladna_konstrukce.py -- stavba [slozka]   postavi, vyexportuje, vyfoti
  ... -- kontrola   znovu nacte konstrukce.glb, zmeri dily, vyplneni krabic a navazovani kopii

Zde (Blender): x doprava, y DOPREDU, z nahoru. V Robloxu (x, z, -y): predek = -Z. Pocatek = STRED krabice dilu, 1 = 1 stud.
Kazda sit = jedna barva; prvni sit dilu je hlavni (barva: true), hra ji umi prebarvit.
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
from nastroje import X, Y, Z, deska, jed, kvadr, objekt, potah, v, zmer
from stroj import valec

VEN = os.path.join(T.KOREN, "zakladna", "konstrukce")
BARVY = {  # (material v Robloxu, RGB, drsnost, kovovost jen pro nahled)
    "bambus": ("SmoothPlastic", (222, 178, 92), .6, 0), "uvaz": ("Fabric", (178, 126, 62), .9, 0),
    "drevo": ("Wood", (150, 98, 54), .8, 0), "drevo_tmave": ("Wood", (130, 83, 45), .85, 0), "rez": ("Wood", (222, 176, 108), .8, 0),
    "kov": ("Metal", (72, 74, 84), .5, .2),
    "doskova": ("Fabric", (214, 176, 96), .95, 0), "doskova_stin": ("Fabric", (158, 112, 54), 1, 0),
    "list": ("SmoothPlastic", (86, 158, 62), .7, 0), "list_tmavy": ("SmoothPlastic", (58, 118, 46), .8, 0),
    "kamen": ("Slate", (150, 146, 140), .95, 0), "spara": ("Slate", (104, 100, 98), 1, 0),
    "krem": ("Sandstone", (232, 206, 164), .85, 0), "krem_spara": ("Sandstone", (184, 150, 112), .95, 0), "krem_svetly": ("Sandstone", (246, 226, 190), .85, 0),
    "jil": ("Sandstone", (190, 104, 66), .95, 0), "jil_tmavy": ("Sandstone", (142, 72, 46), 1, 0),
    "bazen": ("SmoothPlastic", (96, 206, 208), .35, 0), "bazen_spara": ("SmoothPlastic", (188, 238, 232), .5, 0),
    "trava": ("Grass", (86, 158, 62), .95, 0), "zemina": ("Ground", (134, 80, 50), 1, 0),
}
KRABICE = {  # presne podle ReplicatedStorage.Zakladna.Dily (x, y nahoru, z)
    "bamboo_pole": (.8, 8, .8), "bamboo_beam": (8, .6, .6), "bamboo_wall": (4, 6, .4), "bamboo_wall_window": (4, 6, .4), "bamboo_lattice": (4, 3, .3), "bamboo_railing": (4, 2.6, .5),
    "rope_railing": (4, 2.6, .5), "bamboo_roof": (4, .6, 4), "bamboo_ladder": (2, 8, .5), "bamboo_door": (3, 6.4, .3), "thatch": (4, .7, 4), "thatch_ridge": (4, 1, 1.6), "thatch_corner": (4, .7, 4),
    "palm_leaf": (2, .6, 5), "log_post": (1.2, 8, 1.2), "log_beam": (8, 1.1, 1.1), "plank_floor": (4, .3, 4), "plank_stairs": (4, 4, 4), "stone_block": (2, 1.2, 1.2), "stone_wall": (4, 4, 1),
    "stone_tile": (4, .3, 4), "stone_stairs": (4, 4, 4), "stone_pillar": (1.8, 8, 1.8), "stone_arch": (8, 8, 1.4), "boulder": (3, 2.4, 3), "clay_wall": (4, 4, .8), "clay_edge": (4, 1, 1.4),
    "pool_tile": (4, .3, 4), "pool_edge": (4, .5, 1.4), "turf_roof": (4, .9, 4), "grass_edge": (4, 1.2, 1.6),
}
LIMIT = {k: 300 for k in KRABICE} | dict(thatch=260, plank_stairs=400, stone_stairs=400, stone_arch=400)
SITI = {k: 2 for k in KRABICE} | dict(bamboo_wall_window=3, bamboo_door=3, plank_stairs=3, stone_stairs=3)

# ------------------------------------------------------------------ tvary


def hran(a, b, zk=0):
    """Kvadr mezi rohy a, b (zde: x, dopredu, nahoru)."""
    a, b = v(*a), v(*b); return kvadr((a + b) / 2, np.abs(b - a), zk)


def tyc(p, q, w, h, bok=None):
    """Hranata tyc z p do q, w do boku, h na vysku."""
    p, q = v(*p), v(*q); t = jed(q - p); bok = v(*(bok if bok is not None else (Y if abs(t[1]) < .9 else X))); bok = jed(bok - (bok @ t) * t)
    return kvadr((p + q) / 2, (w, h, np.linalg.norm(q - p)), 0, osy=np.column_stack([bok, np.cross(t, bok), t]))


def kulata(p, osa, profil, n=8):
    """Rotacni teleso, polomer = vzdalenost ke stene (ne k hrane), takze presne vyplni krabici."""
    return valec(p, osa, [(r / math.cos(math.pi / n), z) for r, z in profil], n)


def cik(stred, w, d, z0, z1):
    """Svisly bambus ve stene: sestihran sirky w a hloubky d."""
    x, y = stred; O = [(-w / 2, 0), (-w * .27, -d / 2), (w * .27, -d / 2), (w / 2, 0), (w * .27, d / 2), (-w * .27, d / 2)]
    return potah([[v(x + a, y + b, z) for a, b in O] for z in (z0, z1)])


def ryhy(z0, z1, d, zk=.07, x=2.0):
    """Vodorovne ramove brvno pres celou sirku, zkosene hrany vpredu i vzadu."""
    return deska([(-d / 2, z0 + zk), (-d / 2 + zk, z0), (d / 2 - zk, z0), (d / 2, z0 + zk), (d / 2, z1 - zk), (d / 2 - zk, z1), (-d / 2 + zk, z1), (-d / 2, z1 - zk)], 2 * x, 0, lambda a, b, t: v(t, a, b))


def blok(x0, x1, z0, z1, y0, y1, zk=.07, oba=False):
    """Kamen ve zdi: zkoseny lic (y1), oba = i rub (y0)."""
    R = lambda k, y: [v(a, y, b) for a, b in ((x0 + k, z0 + k), (x1 - k, z0 + k), (x1 - k, z1 - k), (x0 + k, z1 - k))]
    return potah(([R(zk, y0), R(0, y0 + zk)] if oba else [R(0, y0)]) + [R(0, y1 - zk), R(zk, y1)])


def dlazdice(x0, x1, y0, y1, z0, z1, zk=.05):
    R = lambda k, z: [v(a, b, z) for a, b in ((x0 + k, y0 + k), (x1 - k, y0 + k), (x1 - k, y1 - k), (x0 + k, y1 - k))]
    return potah([R(0, z0), R(0, z1 - zk), R(zk, z1)])


def trs(p, r, h, naklon=(0, 0)):
    """Trsek travy: ctyrsten."""
    p = v(*p); return potah([[p + v(r * math.cos(f), r * math.sin(f), 0) for f in (.4, 2.5, 4.6)], [p + v(naklon[0] + 1e-2 * math.cos(f), naklon[1] + 1e-2 * math.sin(f), h) for f in (.4, 2.5, 4.6)]])

# ------------------------------------------------------------------ bambus


def bamboo_pole():
    c, s = .40, .335; P = [(c - .05, -4), (c, -3.94), (c, -3.62), (s, -3.55)]
    for z in (-1.3, 1.3): P += [(s, z - .13), (c - .01, z), (s, z + .13)]
    return dict(bambus=[kulata((0, 0, 0), Z, P + [(s, 3.55), (c, 3.62), (c, 3.94), (c - .05, 4)])])


def bamboo_beam():
    c, s = .30, .245; P = [(c - .04, -4), (c, -3.95), (c, -3.72), (s, -3.66)]
    for z in (-1.3, 1.3): P += [(s, z - .10), (c - .005, z), (s, z + .10)]
    return dict(bambus=[kulata((0, 0, 0), X, P + [(s, 3.66), (c, 3.72), (c, 3.95), (c - .04, 4)])])


def _zed(uzly):
    b, u = [], []; w = 4 / 7
    for i in range(7):
        x0, x1 = -2 + w * i - .006 * (i > 0), -2 + w * (i + 1) + .006 * (i < 6); b.append(cik(((x0 + x1) / 2, 0), x1 - x0, .30, -2.9, 2.9))
    for i, z in uzly: x = -2 + w * (i + .5); u.append(hran((x - w * .30, -.163, z), (x + w * .30, .163, z + .09)))
    return b, u


def bamboo_wall():
    b, u = _zed(((0, .9), (1, -1.1), (3, 1.35), (4, -.5), (6, .5)))
    for z in (-3, 2.6): b.append(hran((-2, -.18, z), (2, .18, z + .4)))
    for x in (-1.43, 1.43):
        for z in (-3, 2.59): u.append(hran((x - .13, -.2, z), (x + .13, .2, z + .41)))
    return dict(bambus=b, uvaz=u)


def bamboo_wall_window():
    b, r = [], []
    for s in (-1, 1):
        for x in (1.25, 1.75): b.append(cik((s * x, 0), .498, .30, -2.9, 2.9))
    for i in range(3): b.append(cik(((i - 1) * .667, 0), .665, .30, -2.9, -.85))
    for z in (-3, 2.6): b.append(hran((-2, -.18, z), (2, .18, z + .4)))
    b.append(hran((-1.1, -.15, 1.74), (1.1, .15, 2.65)))
    for s in (-1, 1): r.append(hran((s * 1.12, -.2, -.72), (s * .86, .2, 1.56)))
    r += [hran((-1.24, -.2, -1.0), (1.24, .2, -.74)), hran((-1.24, -.2, 1.58), (1.24, .2, 1.82)), hran((-.07, -.08, -.8), (.07, .08, 1.7)), hran((-.95, -.07, .34), (.95, .07, .48))]
    u = [hran((x - .13, -.2, z), (x + .13, .2, z + .41)) for x in (-1.43, 1.43) for z in (-3, 2.59)]
    return dict(bambus=b, drevo=r, uvaz=u)


def bamboo_lattice():
    b, u = [], []
    for z in (-1.5, 1.24): b.append(ryhy(z, z + .26, .28, .05))
    for s in (-1, 1): b.append(hran((s * 1.999, -.11, -1.3), (s * 1.78, .11, 1.3)))
    for s in (-1, 1):                                  # sikme laty ve dvou vrstvach, pokracuji i v sousednim dilu
        for k in (-1.5, -.5, .5, 1.5):
            P = [(k * 1.0 + s * t, t) for t in (-1.28, 1.28)]
            P = [(x, z) if abs(x) < 1.85 else (math.copysign(1.85, x), (math.copysign(1.85, x) - k) * s) for x, z in P]
            b.append(tyc((P[0][0], s * .045, P[0][1]), (P[1][0], s * .045, P[1][1]), .085, .17))
    for x in (-1.88, 1.88):
        for z in (-1.5, 1.23): u.append(hran((x - .115, -.15, z), (x + .115, .15, z + .27)))
    return dict(bambus=b, uvaz=u)


def _sloupek():
    c, s = .25, .19; return kulata((0, 0, 0), Z, [(c, -1.3), (c, -1.02), (s, -.96), (s, .82), (c, .88), (c, 1.24), (c - .06, 1.3)])


def bamboo_railing():
    """Sloupek uprostred dilu, madla jdou presne na okraj: dily se retezi a na kraji konci u sloupu."""
    b, u = [_sloupek()], []
    for z, r in ((.78, .15), (-.72, .12)): b.append(kulata((0, 0, z), X, [(r, -2), (r, 2)], 6))
    for s in (-1, 1):
        b.append(tyc((s * .16, .035, -.66), (s * 1.92, .035, .70), .09, .15)); b.append(tyc((s * .16, -.035, .70), (s * 1.92, -.035, -.66), .09, .15))
        u.append(hran((s * 1.04 - .09, -.11, -.10), (s * 1.04 + .09, .11, .14)))
    u.append(kulata((0, 0, .66), Z, [(.225, 0), (.225, .2)], 6)); u.append(kulata((0, 0, -.82), Z, [(.225, 0), (.225, .2)], 6))
    return dict(bambus=b, uvaz=u)


def rope_railing():
    """Sloupek uprostred, provaz ma nejnizsi bod na okraji dilu, takze pres spoj plynule navazuje."""
    u = [kulata((0, 0, .62), Z, [(.235, 0), (.235, .24)], 6)]
    for z, pr in ((.76, .42), (-.05, .34)):
        rady = []
        for x in (-2, -1.35, -.65, 0, .65, 1.35, 2):
            k = 1 - abs(x) / 2; rady.append([v(x, .075 * math.cos(f), z - pr * (1 - k * k) + .075 * math.sin(f)) for f in (2 * math.pi * j / 5 for j in range(5))])
        u.append(potah(rady))
    return dict(bambus=[_sloupek()], uvaz=u)


def bamboo_roof():
    b, u = [], []; w = 4 / 6
    for i in range(6):
        x = -2 + w * (i + .5); e = w / 2 + .005 * (0 < i < 5)
        O = [(-e, -.10), (-.17, -.27), (.17, -.27), (e, -.10), (e, .10), (.17, .27), (-.17, .27), (-e, .10)]
        b.append(potah([[v(x + a, y, c) for a, c in O] for y in (-2, 2)]))
        if i % 2 == 0 or i == 3:
            y = (.9, 0, -1.0, .2, -.2)[i]; k = 1.0; u.append(potah([[v(x + a * .985, q, c * 1.11) for a, c in O] for q in (y - .06, y + .06)]))
    return dict(bambus=b, uvaz=u)


def bamboo_ladder():
    b, u = [], []; k = 8 / 7
    for s in (-1, 1): b.append(kulata((s * .82, 0, 0), Z, [(.18, -4), (.18, 4)]))
    for i in range(7): b.append(kulata((0, .01 * (-1) ** i, -4 + k * (i + .5)), X, [(.115, -.98), (.115, .98)], 6))
    for s in (-1, 1):
        for i in (0, 3, 6): u.append(hran((s * .82 - .18 + .0, -.248, -4 + k * (i + .5) - .16), (s * .82 + .18, .248, -4 + k * (i + .5) + .16)))
    return dict(bambus=b, uvaz=u)


def bamboo_door():
    """Pant na -X, klika na +X, stejne z obou stran."""
    d, t, k = [], [], []; w = 3 / 4
    for i in range(4): x = -1.5 + w * (i + .5); d.append(potah([[v(x + a, b, z) for a, b in ((-w / 2 + .001, -.05), (-w / 2 + .06, -.1), (w / 2 - .06, -.1), (w / 2 - .001, -.05), (w / 2 - .001, .05), (w / 2 - .06, .1), (-w / 2 + .06, .1), (-w / 2 + .001, .05))] for z in (-3.2, 3.2)]))
    for z in (-2.35, 2.05): t.append(hran((-1.42, -.135, z), (1.42, .135, z + .42)))
    t.append(tyc((-1.15, 0, -1.95), (1.15, 0, 2.05), .268, .36))
    for z in (-2.35, 2.05): k.append(hran((-1.5, -.15, z + .10), (-.62, .15, z + .32)))
    k.append(hran((1.02, -.15, -.35), (1.24, .15, .25)))
    return dict(drevo=d, drevo_tmave=t, kov=k)

# ------------------------------------------------------------------ strechy


def _dosky(seme, sikmo=False):
    """Tri rady snopku pres sebe, dolni okraj (-Z, zde +y) roztrepeny do spicek. Vysky zavisi hlavne na z, takze sousedni dily licuji."""
    R = random.Random(seme); S = []; krok = 4 / 3; n = 5; vys = lambda l: .35 - .43 * l / 1.63
    for r in range(3):
        z0 = -2 + r * krok; z1 = min(2, z0 + krok + .3); posun = (0, .22, -.2)[r]
        E = [-2] + [-2 + 4 / n * i + posun + R.uniform(-.10, .10) for i in range(1, n)] + [2]
        for i, (a, b) in enumerate(zip(E, E[1:])):
            presne = i == (1, 3, 1)[r]; q = z0 + (0 if presne else R.uniform(.0, .12)); h = 0 if presne else R.uniform(.0, .13); a, b = a + (.012 if i else 0), b - (.012 if i < n - 1 else 0)
            if sikmo:
                b = min(b, -(q + .32))
                if b - a < .15: continue
            k = [min(z1, -x) if sikmo else z1 for x in (a, b)]; hrot = a + (b - a) * R.uniform(.25, .75)
            C = [(a, q + R.uniform(.09, .20)), (hrot, q), (b, q + R.uniform(.09, .20)), (b, k[1]), (a, k[0])]
            S.append(potah([[v(x, -(z + (.09 if m < 3 else 0)), -.21) for m, (x, z) in enumerate(C)], [v(x, -z, vys(max(0, z - q)) - h * (1 if m < 3 else .4)) for m, (x, z) in enumerate(C)]]))
    return S


def thatch():
    return dict(doskova=_dosky(3), doskova_stin=[potah([[v(x, y, z) for x, y in ((-2, -2), (2, -2), (2, q), (-2, q))] for z, q in ((-.35, 1.82), (-.17, 2))])])


def thatch_corner():
    """Pravy uhel v rohu -X -Z, okap podel -Z, narozi na prepone."""
    return dict(doskova=_dosky(5, True), doskova_stin=[potah([[v(x, -z, h) for x, z in ((-2, -1.96), (1.96, -1.96), (-2, 2))] for h in (-.35, -.17)])])


def thatch_ridge():
    R = random.Random(8); d, b = [], []
    for s in (-1, 1):
        E = [-2] + [-2 + 4 / 6 * i + R.uniform(-.09, .09) for i in range(1, 6)] + [2]
        for i, (x0, x1) in enumerate(zip(E, E[1:])):
            q = 0 if i == 2 else R.uniform(0, .10); x0, x1 = x0 - (.008 if i else 0), x1 + (.008 if i < 5 else 0)
            d.append(potah([[v(x, s * y, z) for y, z in ((.012, .34), (.012, .06), (.70 - q, -.5 + q * .8), (.80 - q, -.30 + q * .8))] for x in (x0, x1)]))
    b.append(kulata((0, 0, .29), X, [(.21, -2), (.21, 2)]))
    for x in (-1.3, .9): b.append(kulata((x, 0, .275), X, [(.224, 0), (.224, .14)]))
    return dict(doskova=d, bambus=b)


def palm_leaf():
    """Palmovy list: spicka na -Z, prohnuty radek listku po obou stranach zebra."""
    osa = lambda t: v(0, -2.5 + 5 * t, .24 - .50 * (t - .28) ** 2 * 2.0)      # t=0 rapik (+Z), t=1 spicka (-Z)
    L, Zb = [], []
    for i in range(6):
        t = .06 + .135 * i; p = osa(t); d = (.80, .97, 1.0, .96, .82, .58)[i]
        for s in (-1, 1):
            sp = v(s * d, p[1] + .80 - .02 * i, p[2] - .20 - .10 * d); stred = p * .5 + sp * .5; n = jed(v(sp[1] - p[1], -(sp[0] - p[0]), 0)); w = .40
            O = [p + n * .10 * s, stred + n * w * s, sp, stred - n * w * s + (sp - p) * -.1, p - n * .10 * s]
            hor = stred + Z * .13; dol = stred - Z * .03
            V = O + [hor, dol]; F = [(j, (j + 1) % 5, 5) for j in range(5)] + [((j + 1) % 5, j, 6) for j in range(5)]
            L.append(T.slupka(V, F))
    p = osa(.80); sp = v(0, 2.5, osa(1)[2] - .03); stred = (p + sp) / 2; O = [p + X * .10, stred + X * .30, sp, stred - X * .30, p - X * .10]
    L.append(T.slupka(O + [stred + Z * .09, stred - Z * .04], [(j, (j + 1) % 5, 5) for j in range(5)] + [((j + 1) % 5, j, 6) for j in range(5)]))
    rady = [[osa(t) + v(a * r, 0, b * r * .8 + .05) for a, b in ((-1, -1), (1, -1), (0, 1))] for t, r in ((0, .13), (.3, .10), (.6, .07), (.92, .02))]
    Zb.append(potah(rady))
    # presne na krabici: vyska
    V = [p for S in (L, Zb) for q, _ in S for p in q]; lo, hi = np.min([list(p) for p in V], 0), np.max([list(p) for p in V], 0); m = v(2, 5, .6) / (hi - lo); c = (lo + hi) / 2
    nor = lambda S: [([tuple((v(*p) - c) * m) for p in q], f) for q, f in S]
    return dict(list=nor(L), list_tmavy=nor(Zb))


def turf_roof():
    R = random.Random(4); g = []
    # drny: nepravidelne ctyruhelniky pres sebe, vnejsi hrany presne na krabici (zde y; okap je +y)
    for P, h in ((((-2, -2), (.62, -2), (.30, .12), (-2, -.12)), .27), (((.36, -2), (2, -2), (2, .42), (.02, .22)), .17), (((-2, -.36), (-.42, -.10), (-.78, 1.92), (-2, 1.92)), .16), (((-.62, -.12), (2, .02), (2, 1.92), (-1.02, 1.92)), .24)):
        c = sum(v(*q) for q in P) / 4; I = [v(*q) + jed(c - v(*q)) * .16 for q in P]; g.append(potah([[v(q[0], q[1], z) for q in O] for O, z in ((P, -.14 - h * .1), (P, h - .11), (I, h))]))
    x = -2; i = 0
    while x < 1.99:                                   # previs travy pres okap
        w = min(R.uniform(.45, .75), 2 - x); w = w if 2 - x - w > .25 else 2 - x; dol = (-.42, -.20, -.34, -.14, -.39, -.24, -.3, -.2)[i % 8]
        g.append(potah([[v(a, y, z) for y, z in ((1.75, .10), (1.75, dol + .12), (2.0, dol), (2.0, .08), (1.9, .17))] for a in (x - (.006 if i else 0), x + w)])); x += w; i += 1
    for x, y, h in ((-1.4, -1.2, .30), (-1.15, -1.05, .20), (-1.3, .9, .22), (.2, -1.4, .24), (1.3, -.5, .27), (1.1, 1.0, .30), (.85, 1.15, .22), (-.1, .8, .20)): g.append(trs((x, y, .15), .20, h, (.06, .06)))
    return dict(trava=g, zemina=[hran((-2, -2, -.45), (2, 1.90, -.08))])


def grass_edge():
    R = random.Random(6); g, t = [], []
    g.append(dlazdice(-2, .1, -.8, .60, -.05, .30, .10)); g.append(dlazdice(.09, 2, -.8, .60, -.06, .24, .10))
    x = -2; i = 0
    while x < 1.99:
        w = min(R.uniform(.40, .66), 2 - x); w = w if 2 - x - w > .25 else 2 - x; dol = (-.40, -.10, -.6, -.22, -.48, -.04, -.55, -.3, -.4)[i % 9]
        g.append(potah([[v(a, y, z) for y, z in ((.45, .16), (.50, dol), (.72, dol), (.8, .08), (.70, .22))] for a in (x - (.006 if i else 0), x + w)])); x += w; i += 1
    for i in range(9):
        x = -1.8 + .45 * i; t.append(trs((x, R.uniform(-.45, .5), .18), .14, .42 if i == 4 else R.uniform(.24, .38), (R.uniform(-.07, .07), R.uniform(-.02, .1))))
    return dict(trava=g, list_tmavy=t)

# ------------------------------------------------------------------ drevo


def _kmen(osa, r, seme):
    R = random.Random(seme); k = valec((0, 0, 0), osa, [(r / math.cos(math.pi / 8) * q, z) for q, z in ((.90, -3.96), (1, -3.86), (.955, -1.5), (.985, .4), (.95, 2.1), (1, 3.86), (.90, 3.96))], 8)
    o = np.abs(v(*osa)) > .5; V = []
    for p in k[0]:                                    # otesane plosky: male nerovnosti jen dovnitr, aby drzela krabice
        p = v(*p); q = 1 if abs(p[o][0]) > 3.8 else 1 - R.uniform(0, .05); V.append(tuple(np.where(o, p, p * q)))
    return dict(drevo=[(V, k[1])], rez=[kulata(v(*osa) * s * 3.9, v(*osa) * s, [(r * .80, 0), (r * .74, .10)]) for s in (-1, 1)])


def log_post(): return _kmen(Z, .6, 1)
def log_beam(): return _kmen(X, .55, 2)


def _prkna(z0, z1):
    """Ctyri prkna podel X, spary probihaji i na hrane dilu; ve smeru X navazuji hladce."""
    S = []
    for i in range(4):
        y0 = -2 + i; k = .045; S.append(deska([(y0, z0), (y0 + 1, z0), (y0 + 1, z1 - k), (y0 + 1 - k, z1), (y0 + k, z1), (y0, z1 - k)], 4, 0, lambda a, b, t: v(t, a, b)))
    return S


def plank_floor():
    S = _prkna(-.05, .15); return dict(drevo=[S[0], S[2]], drevo_tmave=[S[1], S[3]] + [hran((x - .2, -2, -.15), (x + .2, 2, -.03)) for x in (-1.4, 1.4)])


def plank_stairs():
    d, b = [], []
    for i in range(5):
        yf = 2 - .8 * i; h = -2 + .8 * (i + 1); d.append(dlazdice(-1.83, 1.83, max(-2, yf - .92), yf, h - .20, h, .05))
    for s in (-1, 1): b.append(deska([(2, -2), (1.50, -2), (-2, 1.50), (-2, 2), (-1.05, 2), (2, -1.05)], .24, 0, lambda a, c, t: v(s * 1.88 + t, a, c)))
    b.append(tyc((0, 1.45, -1.72), (0, -1.88, 1.61), .3, .22, X))
    return dict(drevo=d, drevo_tmave=b)

# ------------------------------------------------------------------ kamen


def stone_block():
    a = kvadr((0, 0, 0), (2, 1.2, 1.2), .11); R = random.Random(3)
    return dict(kamen=[([tuple(v(*p) * v(*(1 if R.random() < .7 else R.uniform(.95, .99) for _ in range(3)))) for p in a[0]], a[1])])


def stone_wall():
    R = random.Random(7); k = []; z = -2
    for h, E in ((1.40, (-2, -.75, .65, 2)), (1.25, (-2, .1, 2)), (1.35, (-2, -.95, 1.0, 2))):
        for i, (a, b) in enumerate(zip(E, E[1:])):
            y = .5 - (0 if i == 1 else R.uniform(.01, .09)); k.append(blok(a + .02 * (i > 0), b - .02 * (b < 2), z + .02, z + h - .02, -y, y, .09, True))
        z += h
    return dict(kamen=k, spara=[hran((-2, -.36, -2), (2, .36, 2))])


def stone_tile():
    return dict(krem=[dlazdice(x + .025, x + 1.975, y + .025, y + 1.975, -.06, .15 - .012 * i, .05) for i, (x, y) in enumerate(((-2, -2), (0, 0), (-2, 0), (0, -2)))], krem_spara=[hran((-2, -2, -.15), (2, 2, .08))])


def stone_stairs():
    O = [(-2, -2), (2, -2)]
    for i in range(5): O += [(1.93 - .8 * i, -2 + .8 * i + (.02 if i == 0 else 0)), (1.93 - .8 * i, -2 + .8 * (i + 1) - .1)]
    O = [(-2, -2)] + O[2:] + [(-2, 1.9)]
    s = []
    for i in range(5):
        yf = 2 - .8 * i; h = -2 + .8 * (i + 1); d = max(-2, yf - .84); s.append(potah([[v(x, y, z) for y, z in ((d, h - .22), (yf, h - .22), (yf, h - .06), (yf - .06, h), (d, h))] for x in (-2, 2)]))
    return dict(krem=[deska(O, 3.98, 0, lambda a, b, t: v(t, a, b))], krem_svetly=s)


def stone_pillar():
    R = random.Random(5); k = []; z = -4
    for i, (h, w) in enumerate(((.75, 1.8), (1.55, 1.46), (1.45, 1.40), (1.55, 1.45), (1.45, 1.38), (.45, 1.60), (.80, 1.8))):
        f = 0 if w == 1.8 else R.uniform(-.05, .05); a = w / 2; q = .09
        o = lambda e, z_: [v(x * math.cos(f) - y * math.sin(f), x * math.sin(f) + y * math.cos(f), z_) for x, y in ((-a + e, -a + e), (a - e, -a + e), (a - e, a - e), (-a + e, a - e))]
        k.append(potah([o(q, z - .005 * (i > 0)), o(0, z + q), o(0, z + h - q), o(q, z + h)])); z += h
    return dict(kamen=k)


def stone_arch():
    """Otvor 5 x 6.5, stred oblouku ve stredu krabice (vnitrni polomer 2.5)."""
    k = []; n = 7
    for s in (-1, 1):
        for z0, z1, y in ((-4, -2.05, .7), (-2.05, 0, .66)): k.append(blok(*sorted((s * 2.5, s * 4)), z0 + .015 * (z0 > -4), z1 - .015, -y, y, .10, True))
    for i in range(n):
        f0, f1 = math.pi * i / n, math.pi * (i + 1) / n; y = .7 if i == n // 2 else .62 + .04 * (i % 2); g = .008; O = []
        for q, r, f in ((1, 2.565, f0 + g), (1, 4 / math.cos(math.pi / 14), f0 + g), (1, 4 / math.cos(math.pi / 14), f1 - g), (1, 2.565, f1 - g)): O.append(v(max(-4, min(4, r * math.cos(f))), min(4, r * math.sin(f))))
        c = sum(O) / 4; I = [p + (c - p) * .11 for p in O]
        k.append(potah([[v(p[0], yy, p[1]) for p in P] for P, yy in ((I, -y), (O, -y + .1), (O, y - .1), (I, y))]))
    ob = lambda r: [(r * math.cos(math.pi * i / n), r * math.sin(math.pi * i / n)) for i in range(n + 1)]
    return dict(kamen=k, spara=[deska([(3.9, -3.98)] + ob(3.92) + [(-3.9, -3.98), (-2.56, -3.98)] + ob(2.64)[::-1] + [(2.56, -3.98)], .96, 0, lambda a, b, t: v(a, t, b))])


def boulder():
    R = random.Random(14); n = 7; rady = []
    for q, z in ((.86, -1.2), (1, -.25), (.70, .85), (.40, 1.2)):
        rady.append([v(q * 1.5 * R.uniform(.84, 1.06) * math.cos(f), q * 1.5 * R.uniform(.84, 1.06) * math.sin(f), z + (R.uniform(-.32, .32) if z == -.25 else R.uniform(-.1, .1) if z == .85 else 0)) for f in (2 * math.pi * (j + .45 * R.random()) / n for j in range(n))])
    V, F = potah(rady); V = np.array(V); lo, hi = V.min(0), V.max(0); V = (V - (lo + hi) / 2) * v(3, 3, 2.4) / (hi - lo)
    return dict(kamen=[([tuple(p) for p in V], F)])

# ------------------------------------------------------------------ jil, bazen


def clay_wall():
    """Nepravidelne cihly z jilu, ruzne vystouple; rub rovny."""
    k = []; z = -2; P = iter((.40, .26, .33, .30, .40, .22, .27, .36, .40, .24))
    for h, E in ((1.0, (-2, -.55, .85, 2)), (1.05, (-2, .25, 2)), (.95, (-2, -.95, 1.05, 2)), (1.0, (-2, -.1, 2))):
        for a, b in zip(E, E[1:]): k.append(blok(a + .012 * (a > -2), b - .012 * (b < 2), z + .012 * (z > -2), z + h - .012 * (z + h < 1.99), -.1, next(P), .06))
        z += h
    return dict(jil=k, jil_tmavy=[hran((-2, -.4, -2), (2, .13, 2))])


def clay_edge():
    k = []
    for a, b, y, h in ((-2, -.7, .62, .44), (-.7, .75, .70, .5), (.75, 2, .57, .40)): k.append(hran((a + .01 * (a > -2), -.7, -.5), (b - .01 * (b < 2), y, h), .085))
    return dict(jil=k, jil_tmavy=[hran((-2, -.67, -.48), (2, .54, .34))])


def pool_tile():
    return dict(bazen=[dlazdice(x + .04, x + 1.96, y + .04, y + 1.96, -.06, .15, .035) for x, y in ((-2, -2), (0, 0), (-2, 0), (0, -2))], bazen_spara=[hran((-2, -2, -.15), (2, 2, .10))])


def pool_edge():
    return dict(krem=[dlazdice(a + .02, b - .02, -.7, .7, -.25, h, .07) for a, b, h in ((-2, -.68, .25), (-.68, .7, .235), (.7, 2, .25))], krem_spara=[hran((-2, -.62, -.24), (2, .62, .15))])


DILY = {k: globals()[k] for k in KRABICE}
rb = lambda k: v(k[0], k[2], k[1])                       # krabice v osach Blenderu

# ------------------------------------------------------------------ stavba


def stavba():
    os.makedirs(VEN, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True)
    T.MATERIALY.clear(); T.MATERIALY.update(BARVY); mat = {k: T.material(k) for k in BARVY}
    sb = bpy.data.collections.new("konstrukce"); bpy.context.scene.collection.children.link(sb); zapis, obs, spatne = {}, {}, []
    for jm, f in DILY.items():
        k = v(*KRABICE[jm]); radky = []; lo, hi = np.full(3, 1e9), np.full(3, -1e9); obs[jm] = []
        for i, (c, S) in enumerate(f().items()):
            o = objekt(f"{jm}__{c}", S, mat[c], sb); o.data.name = o.name; obs[jm].append(o); bpy.context.view_layer.update(); z = zmer(o)
            if z["vady"] or z["prazdne"] or z["naruby"]: spatne.append((o.name, "vady", z["vady"], "prazdne", z["prazdne"], "naruby", z["naruby"]))
            r = dict(jmeno=o.name, rgb=list(BARVY[c][1]), material=BARVY[c][0], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]], trojuhelniky=z["troj"])
            if i == 0: r["barva"] = True
            radky.append(r); lo, hi = np.minimum(lo, z["stred"] - z["velikost"] / 2), np.maximum(hi, z["stred"] + z["velikost"] / 2)
        n = sum(r["trojuhelniky"] for r in radky); pl = (hi - lo) / k
        print(f"DIL {jm:19} troj {n:4} siti {len(radky)} vyplneni {pl.round(3)}")
        if n > LIMIT[jm] or len(radky) > SITI[jm]: spatne.append((jm, "limit", n, len(radky)))
        if (pl < .97).any() or (lo < -k / 2 - 1e-4).any() or (hi > k / 2 + 1e-4).any(): spatne.append((jm, "krabice", lo.round(3).tolist(), hi.round(3).tolist()))
        zapis[jm] = dict(krabice=list(KRABICE[jm]), trojuhelniku=n, dily=radky)
    bpy.ops.object.select_all(action="DESELECT")
    for L in obs.values():
        for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = obs["bamboo_pole"][0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, "konstrukce.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
    with open(os.path.join(VEN, "konstrukce.json"), "w", encoding="utf-8") as s:
        json.dump({"jednotka": "stud", "osy": "Roblox: Y nahoru, predek -Z, pocatek = stred krabice", "soubor": "konstrukce.glb", "dily": zapis}, s, indent=1, ensure_ascii=False)
    print("CELKEM troj", sum(q["trojuhelniku"] for q in zapis.values()), "dilu", len(zapis), "siti", sum(len(q["dily"]) for q in zapis.values())); print("SPATNE", spatne)
    sb.hide_render = sb.hide_viewport = True; snimky(obs)
    assert not spatne; print("HOTOVO stavba")

# ------------------------------------------------------------------ snimky


C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))        # Roblox -> zde


def ram(p, x=0, y=0, z=0):
    """CFrame.new(p) * CFrame.fromOrientation(x, y, z) ve stupnich (Roblox)."""
    r = math.radians; return Matrix.Translation(p) @ Matrix.Rotation(r(y), 4, "Y") @ Matrix.Rotation(r(x), 4, "X") @ Matrix.Rotation(r(z), 4, "Z")


def chata(dej):
    """Chata na kulech 16 x 16 (predloha 01, c. 03) jen z dilu stavebnice; souradnice Robloxu, predek -Z."""
    F = 4.0                                              # vyska podlahy
    for x in (-6, 0, 6):
        for z in (-7.6, -4, 2, 7.6): dej("bamboo_pole", ram((x, (F - .3) / 2, z)), (1.1, F - .3, 1.1))
    for z in (-7.6, -4, 2, 7.6): dej("bamboo_beam", ram((0, F - .62, z)), (13, .65, .65))
    for x in (-4, 0, 4):
        for z in (-6, -2, 2, 6): dej("plank_floor", ram((x, F - .15, z)))
    for x in (-6, 6): dej("bamboo_beam", ram((x, F - .1, 0), y=90), (16.4, .7, .7))
    dej("bamboo_beam", ram((0, F - .1, -8)), (13, .7, .7)); dej("plank_stairs", ram((0, F / 2, -10.2)))
    y = F + 3
    for s in (-1, 1):
        dej("bamboo_wall_window", ram((4 * s, y, -4))); dej("bamboo_pole", ram((1.72 * s, y, -4.02)), (.55, 6, .6))
        for z, d in ((-2, "bamboo_wall"), (2, "bamboo_wall_window"), (6, "bamboo_wall")): dej(d, ram((6 * s, y, z), y=-90 * s))
        for z in (-4, 8): dej("bamboo_pole", ram((6 * s, y, z)), (1, 6, 1))
        dej("bamboo_beam", ram((6 * s, F + 6.2, 1), y=90), (17.6, .7, .7))
        dej("bamboo_railing", ram((4 * s, F + 1.3, -7.9))); dej("bamboo_railing", ram((6 * s, F + 1.3, -6), y=90))
        for x, z in ((6, -7.9), (2, -7.9)): dej("bamboo_pole", ram((x * s, F + 1.4, z)), (.7, 2.8, .7))
        dej("bamboo_pole", ram((6 * s, y, -7.9)), (.7, 6, .7))
    dej("bamboo_door", ram((0, F + 2.75, -4.05)), (2.9, 5.5, .3)); dej("bamboo_beam", ram((0, F + 5.72, -4)), (4, .5, .55))
    for x in (-4, 0, 4): dej("bamboo_wall", ram((x, y, 8), y=180))
    a = math.radians(38); L = 8.1 / math.cos(a); hreben = F + 6.75 + 6 * math.tan(a)
    for z in (-4, 8): dej("bamboo_beam", ram((0, F + 6.2, z)), (13, .75, .75))
    for z, w in ((-4, 1), (8, 1)):                       # stit: svisle bambusy
        for i in range(-7, 8):
            h = (6 - abs(i) * .75) * math.tan(a) + .45
            if h > .3: dej("bamboo_pole", ram((i * .75, F + 6.4 + h / 2, z)), (.5, h, .4))
        dej("bamboo_beam", ram((0, F + 8.4, z - .3)), (6.4, .5, .5))
    for s in (-1, 1):
        c, n = math.cos(a), math.sin(a); M = Matrix(((0, s * n, -s * c, 0), (0, c, n, 0), (s, 0, 0, 0), (0, 0, 0, 1)))
        for r in range(3):
            for i in range(4):
                t = L * (r + .5) / 3; p = v(s * t * c, hreben - t * n, -7.0 + 4.5 * i) + v(s * n, c, 0) * .15
                dej("thatch", Matrix.Translation(p) @ M, (4.5, .7, L / 3))
        for z in (-9.1, 9.1):                            # stitove bambusy, nahore se krizi
            t0, t1 = -1.0, L + .2; q = (t0 + t1) / 2; dej("bamboo_beam", Matrix.Translation(v(s * q * c, hreben - q * n + .15, z + .16 * s)) @ Matrix.Rotation(-s * a, 4, "Z"), (t1 - t0, .7, .7))
    for i in range(4): dej("thatch_ridge", ram((0, hreben + .28, -7.0 + 4.5 * i), y=90), (4.5, 1.1, 2.0))


def snimky(obs):
    sc = bpy.context.scene; w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    def nova(jm):
        s = bpy.data.collections.new(jm); sc.collection.children.link(s); return s
    def barva(jm, rgb): T.MATERIALY[jm] = ("", rgb, .9, 0); return T.material(jm)
    zem, voda, popis = barva("zem", (120, 146, 74)), barva("voda", (70, 190, 196)), barva("popis", (40, 44, 40))
    def vloz(sb):
        def dej(jm, M, size=None):
            m = [a / b for a, b in zip(size or KRABICE[jm], KRABICE[jm])]; M = C @ M @ Matrix.Diagonal((*m, 1)) @ C.inverted()
            for o in obs[jm]: k = bpy.data.objects.new("n_" + o.name, o.data); k.matrix_world = M; sb.objects.link(k)
        return dej
    A = nova("prehled"); dA = vloz(A); objekt("podlozka", [kvadr((0, 0, -.5), (400, 400, 1), 0)], zem, A)
    radky = [("bamboo_pole", "log_post", "stone_pillar", "bamboo_ladder", "bamboo_door", "bamboo_wall", "bamboo_wall_window", "stone_arch"),
             ("stone_wall", "clay_wall", "plank_stairs", "stone_stairs", "bamboo_lattice", "bamboo_railing", "rope_railing", "boulder", "stone_block"),
             ("bamboo_beam", "log_beam", "clay_edge", "grass_edge", "pool_edge", "thatch_ridge", "palm_leaf"),
             ("thatch", "thatch_corner", "bamboo_roof", "turf_roof", "plank_floor", "stone_tile", "pool_tile")]
    for i, L in enumerate(radky):
        W = sum(KRABICE[k][0] for k in L); m = (52 - W) / len(L); x = -26
        for k in L:
            b = KRABICE[k]; x += m / 2 + b[0] / 2; z = 14 - (0, 10.5, 18.5, 27)[i]; plo = i == 3 or k == "palm_leaf"
            dA(k, ram((x, b[1] / 2 + (1.1 if plo else 0), z), x=-28 if plo else 0, y=0 if plo else -14))
            t = bpy.data.curves.new(k, "FONT"); t.body = k; t.size = .62; t.align_x = "CENTER"; t.materials.append(popis); o = bpy.data.objects.new("t_" + k, t); o.matrix_world = Matrix.Translation(C @ Vector((x, .03, z - b[2] / 2 - 1.15))) @ Matrix.Rotation(math.pi, 4, "Z"); A.objects.link(o); x += b[0] / 2 + m / 2
    B = nova("chata"); dB = vloz(B); objekt("podlozka", [kvadr((0, 0, -.5), (400, 400, 1), 0)], zem, B); chata(dB); r = random.Random(3)
    for x, z, m in ((-10, -9, 1), (9.5, -10.5, .8), (11.5, 4, 1.3), (-12, 3, .9)): dB("boulder", ram((x, 1.0 * m, z), y=r.uniform(0, 360)), (3 * m, 2.4 * m, 3 * m))
    for x, z in ((-11.5, -4), (10.5, -6.5), (-8.5, -11.5)):
        for i in range(7): dB("palm_leaf", ram((x, 1.0, z), y=51 * i) @ ram((0, .55, -2.1), x=22), (1.5, .6, 4.6))
    D = nova("spoje"); dD = vloz(D); objekt("podlozka", [kvadr((0, 0, -.5), (400, 400, 1), 0)], zem, D)      # 3 x 2 kopie vedle sebe
    for i, k in enumerate(("bamboo_wall", "stone_wall", "clay_wall")):
        b = KRABICE[k]
        for a in range(3):
            for c in range(2): dD(k, ram((-15 + 15 * i + b[0] * (a - 1), b[1] * (c + .5), 4)))
    for i, k in enumerate(("thatch", "turf_roof", "bamboo_roof")):
        M = ram((-15 + 15 * i, 3.2, -6), x=-30)
        for a in range(3):
            for c in range(2): dD(k, M @ Matrix.Translation((4 * (a - 1), 0, 4 * (c - .5))))
    for i, k in enumerate(("plank_floor", "stone_tile", "pool_tile")):
        for a in range(3):
            for c in range(2): dD(k, ram((-15 + 15 * i + 4 * (a - 1), .15, -16 + 4 * c)))
    for i, k in enumerate(("bamboo_railing", "rope_railing", "bamboo_lattice")):
        for a in range(3): dD(k, ram((-15 + 15 * i + 4 * (a - 1), KRABICE[k][1] / 2, -21)))
    svetla = nova("svetla"); s = []
    for uhel, sila in (((48, 0, 145), 3.0), ((60, 0, -30), .5)):
        l = bpy.data.lights.new("s", "SUN"); l.energy, l.angle = sila, .06; o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in uhel]; svetla.objects.link(o)
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); svetla.objects.link(cam); sc.camera = cam; cam.data.clip_end = 500
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    def vyfot(cesta, sb, od, cil, mm, wh):
        for q in (A, B, D): q.hide_render = q is not sb
        od, cil = C @ Vector(od), C @ Vector(cil); cam.location = od; cam.data.lens = mm; cam.rotation_euler = (cil - od).to_track_quat("-Z", "Y").to_euler(); sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    vyfot(os.path.join(VEN, "nahled.png"), A, (0, 42, -46), (0, .5, -1.6), 35.5, (2000, 1300))
    vyfot(os.path.join(VEN, "nahled_chata.png"), B, (-19, 14.5, -29), (0, 7.2, -.5), 37, (1500, 1300))
    if len(sys.argv) > sys.argv.index("--") + 2:
        k = sys.argv[-1]; vyfot(k + "/spoje.png", D, (0, 24, -46), (0, 2.5, -6), 36, (1900, 1300)); vyfot(k + "/chata_oko.png", B, (3.2, 4.6, -20), (0, 7.5, -4), 24, (1500, 1100)); vyfot(k + "/porch.png", B, (4.8, 8.6, -7.3), (-3, 7.6, -3.5), 20, (1500, 1100))
        for j, (x, z) in enumerate(((-15, 14), (15, 14), (-15, 3.5), (15, 3.5), (-15, -4.5), (15, -4.5), (-15, -12), (15, -12))): vyfot(f"{k}/p{j}.png", A, (x, 11 if j > 1 else 8.5, z - 17), (x, 2.2 if j > 1 else 3.6, z), 27, (1500, 800))
    bpy.context.preferences.filepaths.save_version = 0; bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "konstrukce.blend"))

# ------------------------------------------------------------------ kontrola


def kontrola():
    with open(os.path.join(VEN, "konstrukce.json"), encoding="utf-8") as s: zapis = json.load(s)["dily"]
    c = os.path.join(VEN, "konstrukce.glb"); surove = T.surove_glb(c); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
    obs = {o.name: o for o in bpy.data.objects}; ok = set(obs) == set(surove) == {q["jmeno"] for m in zapis.values() for q in m["dily"]} and list(zapis) == list(KRABICE); nej = 0
    stromy = {}
    for jm, m in zapis.items():
        k = v(*m["krabice"]); lo, hi = np.full(3, 1e9), np.full(3, -1e9); n = 0; dobre = sum(bool(q.get("barva")) for q in m["dily"]) == 1 and len(m["dily"]) <= SITI[jm]; V, F = [], []
        for q in m["dily"]:
            o = obs[q["jmeno"]]; z = zmer(o, svar=True); a, b = surove[q["jmeno"]]; n += z["troj"]; lo, hi = np.minimum(lo, a), np.maximum(hi, b)
            d = max(np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(b - a - q["velikost"]).max(), np.abs((a + b) / 2 - q["stred"]).max()); nej = max(nej, d)
            p = d < 1e-3 and z["troj"] == q["trojuhelniky"] and not (z["vady"] or z["prazdne"] or z["naruby"]); dobre &= bool(p); s = len(V); V += [o.matrix_world @ u.co for u in o.data.vertices]; F += [[s + i for i in f.vertices] for f in o.data.polygons]
            if not p: print("  CHYBA", q["jmeno"], d, z)
        dobre &= n <= LIMIT[jm] and bool((lo >= -k / 2 - 1e-3).all() and (hi <= k / 2 + 1e-3).all() and ((hi - lo) >= .97 * k).all()); stromy[jm] = BVHTree.FromPolygons(V, F); ok &= dobre
        if not dobre: print("  CHYBA", jm, n, lo, hi)
    print("  dilu", len(zapis), "siti", len(obs), "nejvetsi odchylka", round(float(nej), 5))
    def paprsek(t, posuny, p, s): return any(t.ray_cast(Vector(p) - Vector(q), Vector(s))[0] is not None for q in posuny)
    # plochy: 3 x 3 kopie presne po krabici, paprsky kolmo na plochu nesmi nikde prolitnout
    for jm, osy in [(k, "xz") for k in ("bamboo_wall", "stone_wall", "clay_wall")] + [(k, "xy") for k in ("bamboo_roof", "thatch", "turf_roof", "plank_floor", "stone_tile", "pool_tile")] + [("clay_edge", "x"), ("pool_edge", "x"), ("grass_edge", "x"), ("thatch_ridge", "x"), ("stone_stairs", "x")]:
        b = rb(KRABICE[jm]); t = stromy[jm]; P = [(i * b[0], (j * b[1] if osy == "xy" else 0), (j * b[2] if osy == "xz" else 0)) for i in (-1, 0, 1) for j in ((-1, 0, 1) if osy != "x" else (0,))]; chyb = 0; r = random.Random(1)
        for i in range(4000):
            sev = i % 2; x = r.choice((-1, 1)) * b[0] / 2 + r.uniform(-.06, .06) if sev else r.uniform(-1.4, 1.4) * b[0]                       # polovina paprsku tesne kolem spoju
            u = r.uniform(-1.4, 1.4) if osy != "x" else r.uniform(-.38, .30 if jm == "grass_edge" else .38)
            if osy == "xz": hit = paprsek(t, P, (x, 9, u * b[2]), (0, -1, 0))
            else: hit = paprsek(t, P, (x, u * b[1], 9), (0, 0, -1))
            chyb += not hit
        print(f"  spoje {jm:14} propadlych paprsku {chyb} / 4000"); ok &= chyb == 0
    # tyce a madla: retezeni po delce
    for jm, o, p in (("bamboo_pole", 2, (0, 9, 0)), ("log_post", 2, (0, 9, 0)), ("stone_pillar", 2, (0, 9, 0)), ("bamboo_beam", 0, (0, 9, 0)), ("log_beam", 0, (0, 9, 0)), ("bamboo_railing", 0, (0, 9, .78)), ("bamboo_lattice", 0, (0, 9, 1.37)), ("rope_railing", 0, None), ("bamboo_ladder", 2, (.82, 9, 0))):
        d = rb(KRABICE[jm])[o]; P = [tuple(d * i if a == o else 0 for a in range(3)) for i in (-1, 0, 1)]; chyb = 0
        for u in np.linspace(-1.4 * d, 1.4 * d, 3001) + 1e-5:
            if p is None: k = 1 - abs((u + 2) % 4 - 2) / 2; q = [u, 9, .76 - .42 * (1 - k * k)]
            else: q = list(p); q[o] = u
            chyb += not paprsek(stromy[jm], P, q, (0, -1, 0))
        print(f"  retez {jm:15} mezer {chyb}"); ok &= chyb <= (6 if jm == "rope_railing" else 0)
    # otvor oblouku 5 x 6.5
    t = stromy["stone_arch"]; w = min(x for x in np.linspace(0, 4, 801) if t.ray_cast(Vector((x, 9, -3)), Vector((0, -1, 0)))[0]); h = min(z for z in np.linspace(-4, 4, 1601) if t.ray_cast(Vector((0, 9, z)), Vector((0, -1, 0)))[0])
    print(f"  oblouk: otvor sirka {2 * w:.2f} vyska {h + 4:.2f}")
    for jm in ("plank_stairs", "stone_stairs"): print(" ", jm, "vysky stupnu", [round(stromy[jm].ray_cast(Vector((.6, 1.6 - .8 * i, 9)), Vector((0, 0, -1)))[0].z + 2, 3) for i in range(5)])
    print("VYSLEDEK", "VSE OK" if ok else "CHYBA"); assert ok


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
