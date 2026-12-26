"""Misto v lobby, kde se zacina hra: vstupni brana, podium (hlasovaci zona) a tabule CHOOSE A BUILD.

  B -b --factory-startup -t 6 --python-exit-code 1 --python pavilon.py -- stavba [slozka]   postavi, zmeri vyhled, vyexportuje, vyfoti
  ... -- kontrola   znovu nacte pavilon.glb, porovna s pavilon.json a zmeri vyhled na karty z nacteneho souboru

Zde (Blender): x doprava, y OD hracu k tabuli, z nahoru. Pocatek = bod (579, 0, 0) lobby. Roblox = (579 + x, z, -y).
Kazda sit = jedna barva. Opakovane veci (ram, strisky, lampy, lucerny) jsou v souboru jednou a pavilon.json rika, kam patri.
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
import rekvizity as Q
from nastroje import X, Y, Z, deska, jed, kvadr, objekt, potah, rotace, v, zmer
from rekvizity import kamen, nat, provaz
from stroj import valec
from zakladna_konstrukce import dlazdice, hran, tyc

VEN = os.path.join(T.KOREN, "pavilon")
STRED = 579.0
BARVY = {  # (material v Robloxu, RGB, drsnost, kovovost jen pro nahled)
    "drevo_tmave": ("Wood", (110, 76, 48), .85, 0), "drevo_stredni": ("Wood", (142, 100, 62), .8, 0), "drevo": ("Wood", (176, 116, 62), .75, 0), "rez": ("Wood", (212, 170, 114), .8, 0),
    "lano": ("Fabric", (208, 178, 126), .95, 0), "kov": ("Metal", (156, 166, 180), .42, .3), "kov_tmavy": ("Metal", (58, 62, 74), .6, .1), "mosaz": ("Metal", (214, 160, 70), .4, .3),
    "akcent": ("SmoothPlastic", (222, 84, 44), .55, 0), "zluta": ("SmoothPlastic", (247, 190, 44), .55, 0), "krem": ("SmoothPlastic", (250, 241, 220), .7, 0), "modra": ("SmoothPlastic", (58, 116, 190), .6, 0),
    "kamen": ("Slate", (150, 146, 140), .95, 0), "kamen_svetly": ("Slate", (190, 182, 166), .95, 0), "pisek": ("Sand", (222, 178, 112), 1, 0),
    "sindel_1": ("Wood", (200, 88, 60), .75, 0), "sindel_2": ("Wood", (172, 68, 48), .75, 0), "list": ("Grass", (86, 158, 62), .95, 0), "svetlo": ("Neon", (255, 206, 120), .4, 0),
}
# ------------------------------------------------------------------ rozmery (vse, na cem stoji smlouva se skripty)
ZONA = dict(x=(-15, 15), y=(9.7, 26.0), vrch=.60)               # hlasovaci zona = horni plocha podia
KARTA = (11.8, 10.2); KARTA_Z = 7.8; UHEL = 12.0; PANT = 6.9; LIC = 30.6
C_, S_ = math.cos(math.radians(UHEL)), math.sin(math.radians(UHEL))
PANELY = {1: (-(PANT + PANT * C_), LIC - PANT * S_, UHEL), 2: (0, LIC, 0), 3: (PANT + PANT * C_, LIC - PANT * S_, -UHEL)}   # x, y, natoceni
KONEC = (PANT + 2 * PANT * C_, LIC - 2 * PANT * S_)             # vnejsi sloup tabule
BRANA_Y = 6.0
CEDULE = {  # stred x, y lice, z, sirka, vyska
    "Start": (0, BRANA_Y - 1.18, 13.6, 14.0, 3.0), "Header": (0, LIC - .42, 17.6, 19.4, 2.7), "Status": (0, LIC - .42, 14.98, 12.4, 1.36)}

M4 = lambda p, u=0, m=1: Matrix.Translation(Vector([float(a) for a in p])) @ Matrix.Rotation(math.radians(u), 4, "Z") @ Matrix.Scale(m, 4)


def pres(M, S):
    """Posune slupky matici."""
    return [([tuple(M @ Vector([float(a) for a in p])) for p in V], F) for V, F in S]


class Sada(dict):
    def __missing__(self, k): self[k] = []; return self[k]

    def vloz(self, D, M=Matrix(), prejmenuj={}):
        for k, S in D.items():
            if S: self[prejmenuj.get(k, k)] += pres(M, S)


def lista(w, h, profil, stred=(0, 0, 0)):
    """Rezany ram kolem obdelniku w x h, profil = [(presah ven, y)] dokola."""
    s = v(*stred); return potah([[s + v(x * (w / 2 + e), y, z * (h / 2 + e)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for e, y in profil], dokola=True)


def znak(D, M, m, tl, relief=False):
    """Zkrizena lopata a kladivo. Rovina u (doprava), w (nahoru), t = k divakovi; m = delka naradi, tl = tloustka."""
    def dil(mat, O, uhel, t0, t):
        c, s = math.cos(math.radians(uhel)), math.sin(math.radians(uhel)); O = [((a * c - b * s) * m, (a * s + b * c) * m) for a, b in O]
        D[mat] += pres(M, [potah([[v(a, b, q) for a, b in P] for P, q in ((O, t0), (O, t0 + t))])] if not relief else [potah([[v(a, b, q) for a, b in P] for P, q in ((O, t0), (O, t0 + t * .7), ([(np.mean([p[0] for p in O]) + (a - np.mean([p[0] for p in O])) * .93, np.mean([p[1] for p in O]) + (b - np.mean([p[1] for p in O])) * .93) for a, b in O], t0 + t))])])
    R = lambda a, b, c, d: [(a, b), (c, b), (c, d), (a, d)]
    for u, kladivo in ((42, False), (-42, True)):
        z = tl * .75 if kladivo else 0
        if kladivo:
            dil("drevo_stredni", R(-.036, -.50, .036, .33), u, z, tl); dil("akcent", R(-.05, -.52, .05, -.30), u, z, tl * 1.25)
            dil("kov", [(-.21, .29), (-.11, .29), (-.10, .31), (.09, .31), (.09, .46), (-.10, .46), (-.11, .48), (-.21, .48)], u, z, tl * 1.4)
            dil("kov", [(.08, .33), (.16, .37), (.26, .29), (.23, .41), (.15, .46), (.08, .46)], u, z, tl * 1.2)
        else:
            dil("drevo_stredni", R(-.034, -.46, .034, .20), u, z, tl); dil("akcent", R(-.11, -.53, .11, -.45), u, z, tl * 1.25)
            dil("kov", [(-.05, .06), (.05, .06), (.065, .14), (.145, .15), (.155, .33), (.09, .45), (0, .53), (-.09, .45), (-.155, .33), (-.145, .15), (-.065, .14)], u, z, tl * 1.3)

# ------------------------------------------------------------------ podium a prichod


def podlaha():
    D = Sada(); R = random.Random(5); (x0, x1), (y0, y1), t = ZONA["x"], ZONA["y"], ZONA["vrch"]
    # obruba: vzadu a po stranach tmavy tram, vpredu vystrazne pruhy
    for s in (-1, 1): D["drevo_tmave"].append(hran((s * 15, y0 + .82, -.2), (s * 14.2, y1, t + .02), .05))
    D["drevo_tmave"].append(hran((-14.21, y1 - .8, -.2), (14.21, y1, t + .02), .05))
    n = 24; w = 30 / n
    for i in range(-1, n):
        P = lambda x, y, z: v(min(15, max(-15, x + (y - y0) * .8)), y, z); a, b = -15 + w * i, -15 + w * (i + 1)
        if i == -1: a = -15 - .8 * .8 - .01
        if b + .8 * .8 <= -15: continue
        prur = [(y0 + .05, -.2), (y0, -.15), (y0, t - .03), (y0 + .05, t + .02), (y0 + .8, t + .02), (y0 + .8, -.2)]
        A, B = [P(a, y, z) for y, z in prur], [P(b, y, z) for y, z in prur]
        if any(np.linalg.norm(p - q) < .02 for p, q in zip(A, B)):
            A = [p if np.linalg.norm(p - q) > .02 else p - X * 0 for p, q in zip(A, B)]; B = [q + X * .03 if np.linalg.norm(p - q) < .02 else q for p, q in zip(A, B)]
        D["zluta" if i % 2 else "kov_tmavy"].append(potah([A, B]))
    ry = 14; dy = (y1 - .8 - y0 - .8) / ry
    for i in range(ry):                                           # prkna podia napric
        a = y0 + .8 + dy * i; D["drevo" if i % 2 else "drevo_stredni"].append(hran((-14.21, a + .02, .2), (14.21, a + dy - .02, t), 0))
    D["drevo_tmave"].append(hran((-14.3, y0 + .7, .0), (14.3, y1 - .7, .42), 0))      # tma ve sparach
    # kruh se znakem: tady stat
    cy = (y0 + y1) / 2 + .1; kr = lambda a, b, h, n=32: valec((0, cy, .4), Z, [(a, 0), (a, h - .4), (b, h - .4), (b, 0)], n, True)
    D["drevo_tmave"].append(kr(7.0, 6.35, t + .05)); D["zluta"].append(kr(6.38, 5.85, t + .035)); D["drevo_tmave"].append(kr(5.88, 5.65, t + .05))
    D["modra"].append(valec((0, cy, .4), Z, [(5.7, 0), (5.7, t - .4 + .02)], 32))      # modry stavebni plan s bilou siti
    for k in range(-3, 4):
        d = 1.45 * k; l = math.sqrt(5.35 ** 2 - d * d); q = .035
        D["krem"].append(hran((-l, cy + d - q, .5), (l, cy + d + q, t + .026))); D["krem"].append(hran((d - q, cy - l, .5), (d + q, cy + l, t + .03)))
    D["krem"].append(kr(5.42, 5.28, t + .034))
    znak(D, Matrix.Translation((0, cy, t + .025)), 9.8, .035)
    for i in range(8): f = 2 * math.pi * (i + .5) / 8; D["mosaz"].append(valec((6.68 * math.cos(f), cy + 6.68 * math.sin(f), t), Z, [(.17, 0), (.11, .08)], 6))
    # prichod: ploche kameny od spawnu k podiu, v nich zlute sipky
    y = -2.9; r = 0
    while y < 9.3:
        h = min(R.uniform(1.75, 2.15), 9.55 - y); h = 9.55 - y if 9.55 - y - h < 1 else h; k = 7.6 + .5 * (r % 2) + R.uniform(-.2, .2); E = [-k]
        while E[-1] < k - 1.6: E.append(min(k, E[-1] + R.uniform(2.3, 3.9)))
        E[-1] = k
        for i, (a, b) in enumerate(zip(E, E[1:])):
            g = .09; q = R.uniform(.24, .30); J = lambda: R.uniform(0, .13); O = [(a + g + J(), y + g + J()), (b - g - J(), y + g + J()), (b - g - J(), y + h - g - J()), (a + g + J(), y + h - g - J())]
            D["kamen_svetly" if R.random() < .55 else "kamen"].append(potah([[v(a_ + (sx * e), b_ + (sy * e), z) for (a_, b_), sx, sy in zip(O, (1, -1, -1, 1), (1, 1, -1, -1))] for e, z in ((0, -.15), (0, q - .07), (.09, q))]))
        y += h; r += 1
    for i, y in enumerate((-1.5, 1.4, 4.3, 7.2)): D["zluta"].append(deska([(-2.1, y - .9), (-1.45, y - .9), (0, y + .35), (1.45, y - .9), (2.1, y - .9), (2.1, y - .5), (0, y + 1.25), (-2.1, y - .5)], .3, 0, lambda a, b, t_: v(a, b, .19 + t_)))
    return D

# ------------------------------------------------------------------ brana


def brana():
    D = Sada(); y = BRANA_Y; px = 11.2
    for s in (-1, 1):
        x = s * px; D["kamen"].append(kvadr((x, y, .55), (2.9, 2.9, 1.3), .16, (.94, .94))); D["kamen_svetly"].append(kvadr((x, y, 1.42), (2.4, 2.4, .7), .12, (.93, .93)))
        D["drevo_tmave"].append(kvadr((x, y, 8.0), (1.55, 1.55, 13.0), .16))
        for z in (3.0, 10.6): D["kov_tmavy"].append(kvadr((x, y, z), (1.72, 1.72, .42), .05))
        D["drevo"].append(kvadr((x, y, 14.6), (2.3, 2.3, .45), .08))
        for i, (a, b, z0, z1) in enumerate(((1.95, 1.25, 14.75, 15.75), (1.42, .75, 15.55, 16.5), (.92, .10, 16.3, 17.5))):      # stanova striska sloupu
            D["sindel_1" if i % 2 == 0 else "sindel_2"].append(potah([[v(x + p * q, y + r * q, z) for p, r in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for q, z in ((a - .1, z0 - .12), (a, z0), (b, z1))]))
        D["kov_tmavy"].append(valec((x, y, 17.2), Z, [(.09, 0), (.08, 4.0)], 6)); D["mosaz"].append(valec((x, y, 21.1), Z, [(.10, 0), (.24, .14), (.24, .30), (.08, .46)], 6))
        vl = [(0, 20.9), (1.3 * s, 20.62), (2.9 * s, 19.9), (1.4 * s, 19.72), (0, 19.35)]                                 # praporek
        D["akcent"].append(potah([[v(x + a, y + q + .22 * math.sin(a * 1.5), b) for a, b in vl] for q in (-.04, .04)]))
        D["drevo_stredni"].append(tyc((x - s * .6, y, 9.5), (x - s * 2.1, y, 11.4), .5, .55, Y))                          # vzpera
        D["drevo_stredni"].append(tyc((x + s * .6, y, 11.0), (x + s * 1.95, y, 11.0), .30, .34, Y)); D["drevo_stredni"].append(tyc((x + s * .7, y, 9.7), (x + s * 1.35, y, 10.95), .24, .26, Y))     # rameno lucerny
    D["drevo_tmave"].append(hran((-10.8, y - .45, 11.2), (10.8, y + .45, 12.05), .08))
    rady = []                                                    # obloukovy tram
    for i in range(11):
        x = -10.6 + 21.2 * i / 10; k = x / 10.6; z = 12.5 + 4.5 * (1 - k * k); n = jed(v(2 * 4.5 * k / 10.6, 0, 1)); rady.append([v(x, y + q, z) + n * w for q, w in ((-.42, -.5), (.42, -.5), (.42, .5), (-.42, .5))])
    D["drevo"].append(potah(rady))
    for x in (-8.3, 8.3): D["drevo_stredni"].append(hran((x - .25, y - .3, 11.9), (x + .25, y + .3, 13.7)))
    cx, cy, cz, w, h = CEDULE["Start"]                            # ram cedule START HERE (deska = dil hry)
    D["drevo_tmave"].append(hran((-w / 2 - .1, cy + .22, cz - h / 2 - .1), (w / 2 + .1, cy + .5, cz + h / 2 + .1)))
    D["zluta"].append(lista(w, h, [(-.04, .25), (.30, .25), (.30, -.12), (.18, -.22), (.0, -.12), (-.04, 0)], (0, cy, cz)))
    for s in (-1, 1):
        for q in (-1, 1): D["kov_tmavy"].append(valec((s * (w / 2 + .12), cy - .14, cz + q * (h / 2 + .12)), -Y, [(.17, 0), (.10, .13)], 6))
        D["drevo_tmave"].append(hran((s * 6.0 - .2, cy + .4, 11.6), (s * 6.0 + .2, y - .3, 14.6)))
    M = Matrix.Translation((0, y - .55, 17.35)) @ Matrix.Rotation(math.pi / 2, 4, "X")                                     # znak nad ceduli
    D["zluta"] += pres(M, [valec((0, 0, -.35), Z, [(2.35, 0), (2.35, .42), (2.2, .5), (1.9, .5), (1.9, 0)], 20, True)]); D["krem"] += pres(M, [valec((0, 0, -.35), Z, [(1.93, 0), (1.93, .38)], 20)])
    znak(D, M @ Matrix.Translation((0, .25, .03)), 7.2, .26, True)
    return D


def girlandy(D):
    """Praporky od brany k vnejsim sloupum tabule."""
    barvy = ("akcent", "zluta", "modra")
    for s in (-1, 1):
        a, b = v(s * 11.2, BRANA_Y + .8, 13.6), v(s * KONEC[0], KONEC[1] - .5, 15.6); bod = lambda t: a + (b - a) * t - Z * 1.5 * 4 * t * (1 - t)
        D["lano"].append(provaz([bod(i / 10) for i in range(11)], .06, 4)); t = jed((b - a) * v(1, 1, 0)); n = v(-t[1], t[0], 0) * .03; m = 13
        for i in range(m):
            p = bod((i + .7) / (m + .4)); D[barvy[i % 3]].append(potah([[p + t * u + Z * w + n * q for u, w in ((-.48, .02), (.48, .02), (0, -1.15))] for q in (-1, 1)]))

# ------------------------------------------------------------------ tabule


def ram():
    """Jeden ram s fotkou: pocatek = zem pod stredem karty, lic karty y = 0."""
    D = Sada(); w, h = KARTA; z = KARTA_Z
    for i in range(6): D["drevo_tmave"].append(hran((-6.75, .42 + .02 * (i % 2), 1.75 + 2.03 * i), (6.75, .75, 1.75 + 2.03 * (i + 1) + .04)))
    D["drevo"].append(lista(w, h, [(-.02, .45), (.80, .45), (.80, -.05), (.66, -.22), (.42, -.22), (.30, -.08), (.12, -.08), (-.02, .06)], (0, 0, z)))
    for sx in (-1, 1):
        for sz in (-1, 1):                                       # rezane rohove kvadry s mosaznou hlavou
            p = v(sx * (w / 2 + .42), 0, z + sz * (h / 2 + .42)); D["drevo"].append(kvadr(p - Y * .08, (1.08, .62, 1.08), .10)); D["mosaz"].append(valec(p - Y * .38, -Y, [(.27, 0), (.27, .07), (.14, .18)], 8))
    for s in (-1, 1): D["drevo"].append(kvadr((s * (w / 2 + .48), -.06, z), (.42, .38, 1.5), .09)); D["drevo"].append(kvadr((s * 2.6, -.12, z - h / 2 - .44), (1.5, .42, .5), .10))
    D["mosaz"].append(kvadr((0, -.12, z + h / 2 + .40), (2.5, .30, .70), .08)); D["mosaz"].append(kvadr((0, -.07, z + h / 2 + .0), (2.9, .16, .30), .04))      # sponka jako na podlozce s papiry
    D["mosaz"].append(potah([[v(a, y, z + h / 2 + b) for a, b in ((-.55, .6), (.55, .6), (.42, 1.12), (-.42, 1.12))] for y in (-.22, -.04)]))
    return D


def sindele(D, bod, x0, x1, L, rad, sloupcu, seme, sila=.16):
    """Rady sindelu: bod(x, t, h), t = 0 hreben az L okap."""
    R = random.Random(seme); k = L / rad; w = (x1 - x0) / sloupcu
    for r in range(rad):
        H = [x0] + [x0 + w * (i + (.5 if r % 2 else 1)) for i in range(sloupcu - (0 if r % 2 else 1))] + [x1]
        for a, b in zip(H, H[1:]):
            t1 = (r + 1) * k + R.uniform(-.06, .05); t0 = max(.03, t1 - k * 1.35); d = R.uniform(-.02, .03)
            D["sindel_1" if R.random() < .55 else "sindel_2"].append(potah([[bod(x, t, h) for t, h in ((t0, 0), (t1, .06), (t1, .06 + sila + d), (t0, .05))] for x in (a + .025, b - .025)]))


def striska():
    """Pultova striska nad krajnim ramem (stejny pocatek jako ram)."""
    D = Sada(); a = v(0, 1.0, 15.55); b = v(0, -1.75, 14.35); t = jed(b - a); n = v(0, t[2], -t[1]); n = n if n[2] > 0 else -n; L = np.linalg.norm(b - a)
    sindele(D, lambda x, q, h: a + X * x + t * q + n * h, -6.95, 6.95, L, 3, 10, 3)
    D["drevo_stredni"].append(potah([[a + X * x + t * q + n * h for q, h in ((.1, -.16), (L - .12, -.12), (L - .12, .05), (.1, 0))] for x in (-6.8, 6.8)]))
    D["drevo_stredni"].append(hran((-6.75, .40, 13.6), (6.75, .8, 15.3)))
    for x in (-4.4, 4.4): D["drevo_stredni"].append(tyc((x, .4, 13.9), (x, -1.2, 14.45), .3, .3, X))
    return D


def lampa():
    """Husi krk: pocatek = misto na sloupu, sviti dolu a dozadu na fotky (+y)."""
    D = Sada(); D["kov_tmavy"].append(valec((0, .05, 0), -Y, [(.30, 0), (.30, .10), (.2, .16)], 8)); D["kov_tmavy"].append(provaz([(0, 0, 0), (0, -.8, .34), (0, -1.6, .30), (0, -2.05, -.05)], .085, 5))
    o = jed(v(0, .45, -1)); p = v(0, -2.05, .05); D["akcent"].append(valec(p, o, [(.16, 0), (.30, .14), (.62, .72), (.56, .72), (.2, .2)], 10)); D["svetlo"].append(valec(p + o * .15, o, [(.12, 0), (.28, .22), (.28, .42), (.12, .56)], 8))
    return D


def lucerna():
    """Zavesna lucerna, pocatek = hacek."""
    D = Sada(); c = lambda a, z: [v(a * p, a * q, z) for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    D["kov_tmavy"].append(provaz([(0, 0, .1), (0, 0, -.45)], .05, 4)); D["kov_tmavy"].append(potah([c(.62, -1.02), c(.66, -.95), c(.20, -.52), c(.10, -.42)])); D["kov_tmavy"].append(potah([c(.36, -2.42), c(.54, -2.34), c(.54, -2.22), c(.44, -2.16)]))
    for s in (-1, 1):
        for q in (-1, 1): D["kov_tmavy"].append(tyc((.42 * s, .42 * q, -2.25), (.42 * s, .42 * q, -.92), .11, .11))
    D["svetlo"].append(potah([c(.27, -2.18), c(.36, -2.02), c(.36, -1.22), c(.27, -1.0)])); return D


def truhlik(D, M, seme):
    """Truhlik s kvetinami pod kartou, cely pod 2.1 studu."""
    R = random.Random(seme); E = Sada(); y = -.25
    for i in range(2): E["drevo_stredni" if i else "drevo"].append(hran((-5.9, y - .75, .05 + .6 * i), (5.9, y + .75, .05 + .6 * i + .57), .04))
    for x in (-5.4, 0, 5.4): E["drevo_tmave"].append(hran((x - .22, y - .87, -.1), (x + .22, y + .85, 1.36)))
    for i in range(9):
        x = -5.0 + 1.25 * i + R.uniform(-.2, .2); r = R.uniform(.50, .68); h = R.uniform(.62, .86); E["list"].append(kamen((x, y + R.uniform(-.1, .1), 1.05), r, .55, h, seme * 20 + i, 6))
        if i % 3 != 1:
            for k in range(3): p = v(x + R.uniform(-.45, .45), y + R.uniform(-.5, .1), 1.05 + h + R.uniform(-.10, .04)); E[("akcent", "zluta", "krem")[(i + k) % 3]].append(valec(p, (R.uniform(-.3, .3), -.5, 1), [(.05, -.05), (.17, .04), (.06, .13)], 5))
    D.vloz(E, M)


def tabule():
    D = Sada(); kx, ky = KONEC
    for s in (-1, 1):
        D["drevo_tmave"].append(hran((s * 6.45, LIC - .12, -.3), (s * 7.35, LIC + .95, 19.4), .08)); D["drevo_tmave"].append(kvadr((s * kx, ky + .35, 7.6), (1.15, 1.15, 15.8), .10, osy=nat(-s * UHEL)))
        D["kamen"].append(kvadr((s * kx, ky + .35, .35), (2.0, 2.0, .9), .14, (.9, .9), nat(-s * UHEL))); D["mosaz"].append(valec((s * kx, ky + .35, 15.4), Z, [(.35, 0), (.5, .2), (.38, .6), (.08, .85)], 8))
        D["drevo_stredni"].append(tyc((s * (kx + .3), ky + .3, 12.3), (s * (kx + 2.0), ky - .15, 12.3), .28, .32, Y)); D["drevo_stredni"].append(tyc((s * (kx + .4), ky + .3, 11.0), (s * (kx + 1.5), ky, 12.2), .22, .24, Y))
        D["drevo_tmave"].append(tyc((s * 7.0, LIC + 3.6, -.2), (s * 7.0, LIC + .9, 9.5), .6, .6, X))      # opery vzadu
    # stred: pas pro stav hracu, hlavicka, stit
    _, y, z, w, h = CEDULE["Status"]; D["drevo_tmave"].append(hran((-6.6, y + .24, 13.6), (6.6, LIC + .7, 16.1))); D["drevo"].append(lista(w, h, [(-.03, .3), (.22, .3), (.22, -.05), (.12, -.13), (-.03, .02)], (0, y, z)))
    _, y, z, w, h = CEDULE["Header"]; D["drevo_tmave"].append(hran((-w / 2 - .2, y + .24, z - h / 2 - .2), (w / 2 + .2, LIC + .7, z + h / 2 + .4)))
    D["zluta"].append(lista(w, h, [(-.04, .3), (.30, .3), (.30, -.10), (.18, -.2), (0, -.1), (-.04, .03)], (0, y, z)))
    b, zb, vy = 11.7, 19.15, 3.9; y0, y1 = LIC - 1.0, LIC + 1.1
    for i in range(10):                                          # svisla prkna stitu
        a, c = -10 + 2.0 * i + .03, -10 + 2.0 * (i + 1) - .03; f = lambda x: zb + vy * (1 - abs(x) / b) - .1; P = [(a, zb), (c, zb), (c, f(c)), (a, f(a))]
        D["drevo_stredni" if i % 2 else "drevo"].append(potah([[v(p, q, r) for p, r in P] for q in (LIC - .25, LIC + .6)]))
    D["drevo_tmave"].append(hran((-b + .5, LIC - .75, zb - .1), (b - .5, LIC - .1, zb + .38), .06))
    for s in (-1, 1):
        t = jed(v(s * b, 0, -vy)); n = v(s * vy, 0, b) / math.hypot(b, vy); L = math.hypot(b, vy) + .7; o = v(0, 0, zb + vy)
        sindele(D, lambda x, q, h: o + t * q + n * h + Y * x, y0 - .75, y1 + .6, L, 8, 3, 20 + s); D["drevo_tmave"].append(potah([[o + t * q + n * h + Y * yy for q, h in ((-.0, -.55), (L - .1, -.55), (L - .1, .02), (.0, .02))] for yy in (y0 - .6, y0 - .25)]))
        D["drevo_stredni"].append(potah([[o + t * q + n * h + Y * yy for q, h in ((.05, -.16), (L - .15, -.16), (L - .15, .04), (.05, .04))] for yy in (y0 - .3, y1 + .45)]))
    D["sindel_2"].append(potah([[v(a, yy, zb + vy + c) for a, c in ((-.75, -.12), (0, -.0), (.75, -.12), (.62, .22), (0, .42), (-.62, .22))] for yy in (y0 - .9, y1 + .75)]))
    M = Matrix.Translation((0, LIC - .28, 20.95)) @ Matrix.Rotation(math.pi / 2, 4, "X"); D["zluta"] += pres(M, [valec((0, 0, -.1), Z, [(1.36, 0), (1.36, .3), (1.12, .3), (1.12, 0)], 16, True)]); D["krem"] += pres(M, [valec((0, 0, -.1), Z, [(1.14, 0), (1.14, .22)], 16)])
    znak(D, M @ Matrix.Translation((0, 0, .1)), 2.5, .10)
    for i, (x, y, u) in PANELY.items():
        P = M4((x, y, 0), u); D["drevo_tmave"] += pres(P, [hran((-6.6, .1, 1.35), (6.6, .8, 1.95))]); truhlik(D, P, i)
    return D

# ------------------------------------------------------------------ staveniste kolem


def prilba(D, M):
    D["zluta"] += pres(M, [valec((0, 0, 0), Z, [(.80, 0), (.82, .07), (.62, .10), (.58, .36), (.42, .58), (.18, .68)], 10), potah([[v(x, y, z) for y, z in ((-.60, .2), (-.45, .58), (0, .76), (.45, .58), (.60, .2), (0, .1))] for x in (-.09, .09)]), kvadr((0, -.78, .05), (.8, .5, .08), 0, (.7, .6))])


def kuzel(D, x, y):
    c = lambda a, z: [v(x + a * p, y + a * q, z) for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    D["akcent"].append(potah([c(.62, 0), c(.62, .12), c(.54, .17)])); D["akcent"].append(valec((x, y, .1), Z, [(.44, 0), (.35, .62)], 8)); D["krem"].append(valec((x, y, .7), Z, [(.36, 0), (.26, .5)], 8)); D["akcent"].append(valec((x, y, 1.18), Z, [(.25, 0), (.13, .66), (.08, .70)], 8))


JERAB = (-22.6, 24.0)


def jerab(D):
    x0, y0 = JERAB; H = 17.0; a = .62
    D["kamen_svetly"].append(kvadr((x0, y0, .35), (2.9, 2.9, 1.1), .14)); g = "zluta"
    for p in (-1, 1):
        for q in (-1, 1): D[g].append(tyc((x0 + a * p, y0 + a * q, .7), (x0 + a * p, y0 + a * q, H), .24, .24))
    n = 7; h = (H - 1.2) / n
    for i in range(n):
        z = 1.1 + h * i; s = 1 if i % 2 else -1
        for q in (-1, 1): D[g].append(tyc((x0 - a * s, y0 + a * q, z), (x0 + a * s, y0 + a * q, z + h), .13, .13)); D[g].append(tyc((x0 + a * q, y0 - a * s, z), (x0 + a * q, y0 + a * s, z + h), .13, .13))
    D["kov_tmavy"].append(kvadr((x0, y0, H + .15), (1.9, 1.9, .4), .06))
    # otoc: vylozniky miri k hracum a trochu dovnitr
    M = M4((x0, y0, H + .3), 14); E = Sada(); L = 11.5
    E["akcent"].append(kvadr((1.35, -.5, .75), (1.3, 1.9, 1.7), .10)); E["modra"].append(kvadr((1.35, -.75, .95), (1.36, 1.5, .8), 0)); E["akcent"].append(kvadr((1.35, -.5, 1.68), (1.5, 2.1, .16), 0))
    for s in (-1, 1): E[g].append(tyc((.5 * s, 4.2, .3), (.5 * s, -L, .3), .20, .20))
    E[g].append(tyc((0, -.6, 1.3), (0, -L, 1.0), .20, .20)); m = 8
    for i in range(m):
        y = -.9 - (L - 1.0) * i / m; q = y - (L - 1.0) / m
        for s in (-1, 1): E[g].append(tyc((.5 * s, y, .3), (0, (y + q) / 2, 1.2), .10, .10)); E[g].append(tyc((0, (y + q) / 2, 1.2), (.5 * s, q, .3), .10, .10))
    for s in (-1, 1): E[g].append(tyc((.42 * s, 0, .2), (.12 * s, 0, 3.6), .2, .2))
    E["kov_tmavy"].append(kvadr((0, 0, 3.6), (.6, .5, .3), 0)); E["kov_tmavy"].append(provaz([(0, 0, 3.6), (0, -7.8, 1.2)], .05, 4)); E["kov_tmavy"].append(provaz([(0, 0, 3.6), (0, 3.9, .4)], .05, 4))
    for i in range(2): E["kamen"].append(kvadr((0, 3.0 + .95 * i, -.2), (1.3, .88, 1.5), .08))
    by = -9.2; bz = -8.0; E["kov_tmavy"].append(kvadr((0, by, .1), (1.2, .8, .26), .04)); E["kov_tmavy"].append(provaz([(0, by, .1), (0, by, bz + 1.9)], .05, 4)); E["akcent"].append(kvadr((0, by, bz + 1.75), (.5, .34, .6), .06))
    for i in range(3):                                           # svazek prken na haku
        for j in range(3): E["drevo" if (i + j) % 2 else "rez"].append(kvadr(((j - 1) * .62, by, bz - .35 + .25 * i), (.58, 5.0 - .3 * ((i * 2 + j) % 3), .22), 0))
    for y in (-1.5, 1.5):
        E["lano"].append(kvadr((0, by + y, bz - .10), (1.98, .16, .86), 0))
        for s in (-1, 1): E["lano"].append(provaz([(.95 * s, by + y, bz + .25), (.07 * s, by, bz + 1.55)], .045, 4))
    D.vloz(E, M)


STUL = (-19.9, 16.2, 90)


def zatisi():
    D = Sada(); zam = {"deska": "drevo", "letokruhy": "rez"}
    D.vloz(Q.stul(), M4((STUL[0], STUL[1], 0), STUL[2]), zam); E = Sada(); h = Q.STUL_VYSKA     # stul; jeho delka jde podel y
    E["modra"].append(kvadr((-.9, -.1, h + .025), (3.3, 2.1, .06), 0, osy=nat(6))); r = nat(6); ln = lambda x, y, a, b: E["krem"].append(kvadr(v(-.9, -.1, h + .06) + r @ v(x, y, 0), (a, b, .03), 0, osy=r))
    for x, y, a, b in ((0, .88, 3.0, .06), (0, -.88, 3.0, .06), (-1.47, 0, .06, 1.8), (1.47, 0, .06, 1.8), (-.5, .45, 1.3, .07), (-.5, -.4, 1.3, .07), (-1.12, .03, .07, .85), (.12, .03, .07, .85), (.8, .3, .7, .06), (.8, .05, .7, .06), (.8, -.2, .45, .06)): ln(x, y, a, b)
    for y, u, b in ((1.18, 4, "modra"), (.98, -5, "krem")): o = nat(u) @ X; E[b].append(valec(v(.6, y, h + .17) - o * 1.3, o, [(.17, 0), (.17, 2.6)], 8)); E["akcent"].append(valec(v(.6, y, h + .17) - o * .12, o, [(.19, 0), (.19, .24)], 8))
    prilba(E, M4((2.35, -.35, h), 35)); o = nat(35) @ X; E["zluta"].append(valec(v(.9, -1.15, h + .07), o, [(.07, 0), (.07, .95)], 6)); E["rez"].append(valec(v(.9, -1.15, h + .07) + o * .95, o, [(.07, 0), (.015, .2)], 6))
    # modylek domku na vykresu
    E["krem"].append(kvadr((-1.5, .1, h + .33), (.8, .7, .55), 0)); E["sindel_1"].append(potah([[v(-1.5 + x, .1 + y, h + z) for y, z in ((-.5, .55), (.5, .55), (0, 1.02))] for x in (-.5, .5)])); E["drevo_tmave"].append(kvadr((-1.5, -.26, h + .22), (.2, .05, .34), 0))
    D.vloz(E, M4((STUL[0], STUL[1], 0), STUL[2]))
    jerab(D)
    # hromada pisku s lopatou vlevo vpredu
    D["pisek"] += [kamen((-20.6, 9.6, -.1), 1.9, 1.7, 1.5, 61, 9), kamen((-19.3, 8.8, -.1), 1.0, .9, .7, 62, 7)]
    L = T.lopata(); D.vloz(L, Matrix.Translation((-20.5, 9.6, 3.6)) @ Matrix.Rotation(math.radians(12), 4, "Y") @ Matrix.Rotation(math.radians(-90), 4, "X"))
    # vpravo prkna, bedny, sud
    for i in range(4):
        for j in range(3): D[("drevo", "rez", "drevo_stredni")[(i + 2 * j) % 3]].append(kvadr((19.0 + .82 * (j - 1), 15.0 + .12 * ((i * 3 + j) % 3 - 1), .42 + .30 * i), (.78, 6.2, .27), 0))
    for y in (13.2, 16.8): D["drevo_tmave"].append(kvadr((19.0, y, .12), (2.6, .35, .34), 0))
    b = v(19.0, 14.2, 1.6); D["akcent"].append(kvadr(b + Z * .36, (1.0, 2.0, .70), .06)); D["kov_tmavy"].append(kvadr(b + Z * .78, (1.06, 2.06, .12), 0)); D["kov_tmavy"].append(provaz([b + v(0, -.6, .8), b + v(0, -.5, 1.18), b + v(0, .5, 1.18), b + v(0, .6, .8)], .07, 5)); prilba(D, M4((18.95, 16.6, 1.46), 200))
    for x, y, z, u in ((19.7, 9.4, 0, 8), (21.7, 9.9, 0, -12), (20.6, 9.7, 1.9, 24)): D.vloz(Q.bedna(), M4((x, y, z), u), zam)
    D.vloz(Q.sud(), M4((19.1, 20.0, 0), 40), zam)
    for x, y in ((-13.9, 8.9), (13.9, 8.9), (17.2, 11.6), (-18.6, 12.0)): kuzel(D, x, y)
    return D


# opakovane kusy: skupina -> [(poloha, natoceni)]
def rozmisteni():
    P = {i: ((x, y, 0), u) for i, (x, y, u) in PANELY.items()}; kx, ky = KONEC
    return dict(ram=[P[1], P[2], P[3]], striska=[P[1], P[3]],
                lampa=[((-PANT, LIC - .12, 13.75), 0), ((PANT, LIC - .12, 13.75), 0), ((-kx + .1, ky - .25, 13.7), UHEL * 2.2), ((kx - .1, ky - .25, 13.7), -UHEL * 2.2)],
                lucerna=[((-12.78, BRANA_Y, 10.85), 0), ((12.78, BRANA_Y, 10.85), 0), ((-kx - 1.75, ky - .1, 12.2), 0), ((kx + 1.75, ky - .1, 12.2), 0)])


def pevne():
    b = Sada()
    for D in (podlaha(), brana(), tabule()): b.vloz(D)
    girlandy(b)
    for p, u in rozmisteni()["lampa"]: b.vloz(lampa(), M4(p, u))
    return dict(stavba=b, zatisi=zatisi())


KUSY = dict(ram=ram, striska=striska, lucerna=lucerna)
rb = lambda p: [round(float(a), 4) for a in (STRED + p[0], p[2], -p[1])]
uh = lambda u: round((u + 180) % 360 - 180, 4)


def smlouva():
    """Vse, co neni sit: zona, karty, cedule, svetla, neviditelne kolize. Souradnice sveta Robloxu."""
    (x0, x1), (y0, y1), t = ZONA["x"], ZONA["y"], ZONA["vrch"]; tl = .2
    karty = {}
    for i, (x, y, u) in PANELY.items():
        o = nat(u) @ Y; karty[f"Slot{i}"] = dict(stred=rb(v(x, y, KARTA_Z) + o * tl), otoceni_y=uh(180 + u), velikost=[KARTA[0], KARTA[1], 2 * tl], celo="Front (-Z dilu), diva se k hracum")
    ced = {}
    for jm, (x, y, z, w, h) in CEDULE.items():
        ced[jm] = dict(stred=rb((x, y + .1, z)), otoceni_y=180.0, velikost=[w, h, .2], celo="Front", rgb=dict(Start=[222, 84, 44], Header=[28, 34, 54], Status=[250, 241, 220])[jm], text=dict(Start="START HERE", Header="CHOOSE A BUILD", Status="Players 1/4 - waiting for friends")[jm])
    B = []; box = lambda jm, a, b, u=0: B.append(dict(jmeno=jm, stred=rb((v(*a) + v(*b)) / 2), velikost=[round(abs(float(b[0] - a[0])), 3), round(abs(float(b[2] - a[2])), 3), round(abs(float(b[1] - a[1])), 3)], otoceni_y=uh(u)))
    box("prichod", (-7.9, -2.8, -.2), (7.9, 9.7, .26))
    for s in (-1, 1): box("sloup_brany", (s * 11.2 - 1.2, BRANA_Y - 1.2, 0), (s * 11.2 + 1.2, BRANA_Y + 1.2, 15))
    for i, (x, y, u) in PANELY.items(): c = v(x, y, 0) + nat(u) @ v(0, .15, 0); box("tabule", c + v(-6.9, -1.0, 0), c + v(6.9, .75, 1.7), u); c = v(x, y, 0) + nat(u) @ v(0, .62, 0); box("tabule_zada", c + v(-6.9, -.2, 1.7), c + v(6.9, .2, 15), u)
    box("stul", (STUL[0] - 1.6, STUL[1] - 3.5, 0), (STUL[0] + 1.6, STUL[1] + 3.5, 2.94)); box("jerab", (JERAB[0] - 1.4, JERAB[1] - 1.4, 0), (JERAB[0] + 1.4, JERAB[1] + 1.4, 1)); box("jerab_stozar", (JERAB[0] - .75, JERAB[1] - .75, 1), (JERAB[0] + .75, JERAB[1] + .75, 17.3))
    box("prkna", (17.75, 11.9, 0), (20.25, 18.1, 1.5)); box("bedny", (18.7, 8.4, 0), (22.7, 10.9, 1.9)); box("bedna_nahore", (19.65, 8.75, 1.9), (21.55, 10.65, 3.8), 24); box("sud", (18.3, 19.2, 0), (19.9, 20.8, 2.3)); box("pisek", (-21.7, 8.4, 0), (-19.4, 10.8, 1.0))
    sv = []
    for p, u in rozmisteni()["lampa"]: sv.append(dict(druh="PointLight", kde="lampa", stred=rb(v(*p) + nat(u) @ v(0, -1.8, -.9)), rgb=[255, 206, 140], jas=1.2, dosah=16, stiny=False))
    for p, u in rozmisteni()["lucerna"]: sv.append(dict(druh="PointLight", kde="lucerna", stred=rb(v(*p) + v(0, 0, -1.6)), rgb=[255, 196, 120], jas=1.0, dosah=14, stiny=False))
    return dict(hlasovaci_zona=dict(dil="Podlaha", stred=rb(((x0 + x1) / 2, (y0 + y1) / 2, t / 2)), velikost=[x1 - x0, t, y1 - y0], otoceni_y=0, kolize=True, pruhlednost=1), karty=karty, cedule=ced, kolize=B, svetla=sv, rostliny_v_podiu=[dict(cesta="Workspace.Lobby." + ".".join(q.split()[:3]), stred=[float(a) for a in q.split()[3:]]) for q in ZELEN.splitlines()])

# ------------------------------------------------------------------ vyhled


# rostliny v lobby, ktere by prorustaly podiem (Workspace.Lobby.<slozka>.<model>.<dil> se stredem x y z), precteno ze Studia 26. 12. 2026
ZELEN = """Kytky slunecnice petal 585.56 3.09 -16.77
Kytky slunecnice stem 585.76 1.66 -17.27
Kytky slunecnice mid 585.56 3.08 -16.76
Kytky tulipany petal 568.57 1.91 -19.33
Kytky tulipany stem 568.69 .92 -19.52
Kytky tulipany petal2 568.73 2.12 -19.68
Kytky tulipany petal2 572.02 1.70 -17.52
Kytky tulipany stem 572.10 .74 -17.41
Kytky tulipany petal 572.16 1.53 -17.24
Trava kytky_b stem 587.53 .56 -17.27
Trava kytky_b petal 587.53 1.02 -17.25
Trava kytky_b mid 587.53 1.04 -17.27
Trava trava_a g1 593.12 .75 -16.37
Trava trava_a g2 593.17 .83 -16.28
Trava trava_a g2 590.03 .80 -23.13
Trava trava_a g1 589.94 .73 -23.09
Trava trava_a g1 591.69 .83 -24.70
Trava trava_a g2 591.80 .92 -24.74
Trava trava_b g2 594.27 1.36 -17.68
Trava trava_b g1 593.86 1.29 -17.91
Trava trava_a g1 566.11 .79 -23.55
Trava trava_a g2 566.05 .88 -23.46
Trava trava_b g1 568.88 1.15 -15.16
Trava trava_b g2 568.65 1.21 -14.81
Trava trava_a g1 562.80 .90 -11.00
Trava trava_a g2 562.72 1.00 -11.10
Trava trava_a g1 571.43 .84 -20.95
Trava trava_a g2 571.55 .92 -20.96
Trava trava_a g2 588.30 1.07 -21.85
Trava trava_a g1 588.27 .97 -21.98"""
PRAZDNE = ("Slot1", "Slot2", "Slot3")


def vyhled(tr):
    """Paprsky z podlahy (oko 4.5 nad ni) a ze spawnu na karty a cedule. Vraci podil zakrytych bodu."""
    (x0, x1), (y0, y1), t = ZONA["x"], ZONA["y"], ZONA["vrch"]; cile = {}
    for i, (x, y, u) in PANELY.items(): cile[f"Slot{i}"] = [v(x, y, KARTA_Z) + nat(u) @ v(a * (KARTA[0] / 2 - .35), -.02, b * (KARTA[1] / 2 - .45)) for a in np.linspace(-1, 1, 11) for b in np.linspace(-1, 1, 9)]
    for jm in ("Header", "Status"): x, y, z, w, h = CEDULE[jm]; cile[jm] = [v(x + a * (w / 2 - .3), y - .02, z + b * (h / 2 - .25)) for a in np.linspace(-1, 1, 13) for b in (-1, 0, 1)]
    def merit(oci):
        r = {}
        for jm, P in cile.items():
            zle = 0; nejh = 0
            for o in oci:
                n = 0
                for p in P: d = p - o; L = np.linalg.norm(d); n += tr.ray_cast(Vector(o), Vector(d / L), L - .03)[0] is not None
                zle += n; nejh = max(nejh, n / len(P))
            r[jm] = (round(100 * zle / len(oci) / len(P), 2), round(100 * nejh, 1))
        return r
    podl = [v(a, b, t + e) for a in np.linspace(x0 + .5, x1 - .5, 9) for b in np.linspace(y0 + .5, y1 - .5, 6) for e in (4.5, 3.6)]; r1, r2 = merit(podl), merit([v(a, -b, .3 + 4.5) for a in (-4, 0, 4) for b in (8, 12.5)])
    print("  zakryto % (prumer, nejhorsi misto) z podia:", r1); print("  ze spawnu:", r2); return r1, r2

# ------------------------------------------------------------------ stavba


def strom(obs):
    V, F = [], []
    for o in obs: n = len(V); V += [o.matrix_world @ q.co for q in o.data.vertices]; F += [[n + i for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)


def stavba():
    os.makedirs(VEN, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True); T.MATERIALY.clear(); T.MATERIALY.update(BARVY); mat = {k: T.material(k) for k in BARVY}
    sb = bpy.data.collections.new("pavilon"); bpy.context.scene.collection.children.link(sb); A = bpy.data.collections.new("sestava"); bpy.context.scene.collection.children.link(A)
    site, dily, spatne, celkem, sest = {}, [], [], 0, []; mista = {k: [((0, 0, 0), 0)] for k in ("stavba", "zatisi")} | rozmisteni()
    for sk, D in (pevne() | {k: f() for k, f in KUSY.items()}).items():
        n = 0
        for c, S in D.items():
            o = objekt(f"{sk}__{c}", S, mat[c], sb); o.data.name = o.name; bpy.context.view_layer.update(); z = zmer(o); n += z["troj"]
            if z["vady"] or z["prazdne"] or z["naruby"]: spatne.append((o.name, "vady", z["vady"], "prazdne", z["prazdne"], "naruby", z["naruby"]))
            site[o.name] = dict(material=BARVY[c][0], rgb=list(BARVY[c][1]), velikost=[round(float(a), 4) for a in z["velikost"]], stred_site=[round(float(a), 4) for a in z["stred"]], trojuhelniky=z["troj"], opakuje_se=len(mista[sk]))
            s = v(z["stred"][0], -z["stred"][2], z["stred"][1])
            for i, (p, u) in enumerate(mista[sk]):
                dily.append(dict(jmeno=o.name + (f"_{i + 1}" if len(mista[sk]) > 1 else ""), sit=o.name, stred=rb(v(*p) + nat(u) @ s), otoceni_y=uh(u), velikost=site[o.name]["velikost"], material=BARVY[c][0], rgb=list(BARVY[c][1]), kolize=False, stin=c not in ("svetlo", "lano")))
                k = bpy.data.objects.new("s_" + dily[-1]["jmeno"], o.data); k.matrix_world = M4(p, u); A.objects.link(k); sest.append(k); celkem += z["troj"]
        print(f"SKUPINA {sk:9} troj {n:5} x {len(mista[sk])} siti {len(D)}")
    print("CELKEM troj ve scene", celkem, "ruznych siti", len(site), "dilu", len(dily)); bpy.context.view_layer.update(); r1, r2 = vyhled(strom(sest))
    if celkem > 25000 or len(dily) > 60: spatne.append(("limit", celkem, len(dily)))
    if any(r1[k][1] > 0 for k in PRAZDNE): spatne.append(("vyhled", r1))
    bpy.ops.object.select_all(action="DESELECT")
    for o in sb.objects: o.select_set(True)
    bpy.context.view_layer.objects.active = sb.objects[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, "pavilon.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
    with open(os.path.join(VEN, "pavilon.json"), "w", encoding="utf-8") as s:
        json.dump(dict(jednotka="stud", osy="svet Robloxu: Y nahoru, hraci prichazeji od +Z k -Z", poznamka="dily = kam patri ktera sit (stred = CFrame.Position MeshPartu, otoceni_y ve stupnich). stred_site = stred site v souboru vuci (579, 0, 0), u opakovanych vuci jejich pocatku.", trojuhelniku_ve_scene=celkem, site=site, dily=dily) | smlouva(), s, indent=1, ensure_ascii=False)
    print("SPATNE", spatne); sb.hide_render = sb.hide_viewport = True; snimky(A); assert not spatne; print("HOTOVO stavba")

# ------------------------------------------------------------------ snimky (okoli je jen priblizna nahrada lobby)


def snimky(A):
    sc = bpy.context.scene; w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (.50, .72, .98, 1); bg.inputs[1].default_value = .75
    E = bpy.data.collections.new("okoli"); sc.collection.children.link(E); L = bpy.data.collections.new("svetla"); sc.collection.children.link(L)
    def barva(jm, rgb, zar=0):
        T.MATERIALY[jm] = ("", rgb, .9, 0); m = T.material(jm)
        if zar: b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value; b.inputs["Emission Strength"].default_value = zar; b.inputs["Base Color"].default_value = (0, 0, 0, 1)
        return m
    b = bpy.data.materials["svetlo"].node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = (1, .62, .2, 1); b.inputs["Emission Strength"].default_value = 2.2
    objekt("o_trava", [kvadr((0, 20, -.5), (400, 400, 1), 0)], barva("o_trava", (104, 152, 72)), E); objekt("o_spawn", [hran((-9, -21.5, 0), (9, -3.5, .2))], barva("o_spawn", (140, 95, 55)), E); objekt("o_spawn2", [hran((-8, -20.5, 0), (8, -4.5, .3))], barva("o_spawn2", (214, 178, 124)), E)
    kam, zed, krem, tr1, tr2, st = barva("o_kam", (170, 162, 150)), barva("o_zed", (214, 190, 150)), barva("o_drevo", (98, 64, 40)), barva("o_cervena", (196, 84, 62)), barva("o_modra", (66, 104, 128)), barva("o_list", (70, 128, 62))
    dum = lambda jm, x, y, a, b_, h, r, m: (objekt(jm, [hran((x - a, y - b_, 0), (x + a, y + b_, h))], zed, E), objekt(jm + "s", [potah([[v(q, y + p * (b_ + 1.8), z) for p, z in ((-1, h - .6), (1, h - .6), (0, h + r))] for q in (x - a - 1.5, x + a + 1.5)])], m, E), objekt(jm + "t", [hran((x + s * a - .5, y - b_ - .3, 0), (x + s * a + .5, y - b_ + .5, h)) for s in (-1, 0, 1)], krem, E))
    dum("obchod", -45.5, 23.8, 12, 8, 10.5, 8, tr1); dum("hospoda", 47, 24, 15.4, 10.4, 17, 11, tr2); R = random.Random(2)
    for i in range(46):
        f = math.pi * (i / 45) ; x, y = 74 * math.cos(f) + R.uniform(-5, 5), 34 + 48 * math.sin(f) + R.uniform(-4, 9); h = R.uniform(16, 27)
        objekt(f"o_kmen{i}", [valec((x, y, 0), Z, [(1, 0), (.7, h * .4)], 6)], krem, E); objekt(f"o_strom{i}", [valec((x, y, h * (.18 + .24 * k)), Z, [(h * (.24 - .055 * k), 0), (.3, h * .36)], 8) for k in range(3)], st, E)
    P = [kamen((R.uniform(-5, 5), y, -.15), 1.3, .9, .35, 300 + int(y), 7) for y in np.arange(36, 60, 2.0)] + [kamen((R.uniform(-1, 1) + 3.4 * s, y + 1, -.15), 1.3, .9, .35, 400 + int(y) + s, 7) for y in np.arange(36, 60, 2.0) for s in (-1, 1)]; objekt("o_cesta", P, kam, E)
    for s in (-1, 1): objekt(f"o_lampa{s}", [hran((s * 16 - .3, 7.7, 0), (s * 16 + .3, 8.3, 10)), hran((s * 14.8 - .1, 7.85, 9.3), (s * 16, 8.15, 9.6)), hran((s * 14.9 - .45, 7.55, 7.7), (s * 14.9 + .45, 8.45, 9))], krem, E)
    # zastupne karty a cedule s textem
    F = bpy.data.collections.new("texty"); sc.collection.children.link(F); bila, sediva, nebe = barva("k_bila", (246, 240, 226), 1), barva("k_text", (52, 46, 44), 1), [barva(f"k_nebe{i}", c, 1) for i, c in enumerate(((150, 196, 214), (176, 192, 206), (160, 202, 190)))]; kop = [barva(f"k_kopec{i}", c, 1) for i, c in enumerate(((112, 150, 160), (128, 144, 160), (116, 156, 142)))]
    def text(s, M, vel, m, sir=None):
        t = bpy.data.curves.new(s, "FONT"); t.body = s; t.size = vel; t.align_x = "CENTER"; t.align_y = "CENTER"; t.offset = .02 * vel; t.materials.append(m); o = bpy.data.objects.new("t_" + s, t); o.matrix_world = M @ Matrix.Rotation(math.pi / 2, 4, "X"); F.objects.link(o)
    for i, (x, y, u) in PANELY.items():
        M = M4((x, y, KARTA_Z), u); ob = lambda jm, S, m: objekt(jm, pres(M, S), m, F); a, h = KARTA; q = lambda X0, X1, Z0, Z1, t: hran((X0, -t, Z0), (X1, .2, Z1)); ob(f"karta{i}", [q(-a / 2, a / 2, -h / 2, h / 2, 0)], bila)
        x0, x1, z1, z0 = -a * .45, a * .45, h * .44, -h * .22; ob(f"foto{i}", [q(x0, x1, z0, z1, .012)], nebe[i - 1]); ob(f"kopec{i}", [potah([[v(p, t, r) for p, r in ((x0, z0), (x1, z0), (x1, z0 + 1.4), (2.2, z0 + 3.6), (.4, z0 + 1.9), (-1.8, z0 + 4.6), (x0, z0 + 1.6))] for t in (-.02, .1)]), valec((3.4, .05, z1 - 1.5), -Y, [(.7, 0), (.7, .07)], 16)], kop[i - 1]); text(f"PHOTO {i}", M @ Matrix.Translation((0, -.03, -h * .36)), 1.25, sediva)
    for jm, d in smlouva()["cedule"].items():
        x, y, z, w_, h = CEDULE[jm]; objekt("c_" + jm, [hran((x - w_ / 2, y, z - h / 2), (x + w_ / 2, y + .2, z + h / 2))], barva("c_" + jm, d["rgb"], .95), F); text(d["text"], Matrix.Translation((x, y - .02, z)), dict(Start=1.95, Header=1.95, Status=.72)[jm], dict(Start=barva("t_krem", (255, 248, 230), 1), Header=barva("t_zluta", (255, 206, 60), 1), Status=sediva)[jm])
    slunce = Vector((-.7686, -.1478, .6224)); l = bpy.data.lights.new("slunce", "SUN"); l.energy, l.angle = 3.4, .03; l.color = (1, .95, .86); o = bpy.data.objects.new("slunce", l); o.rotation_euler = slunce.to_track_quat("Z", "Y").to_euler(); L.objects.link(o)
    l = bpy.data.lights.new("dopl", "SUN"); l.energy = .7; l.use_shadow = False; o = bpy.data.objects.new("dopl", l); o.rotation_euler = Vector((.4, -1, .5)).to_track_quat("Z", "Y").to_euler(); L.objects.link(o)
    for i, q in enumerate(smlouva()["svetla"]): l = bpy.data.lights.new("p", "POINT"); l.energy = 130; l.color = (1, .72, .42); l.shadow_soft_size = .3; o = bpy.data.objects.new(f"p{i}", l); a = q["stred"]; o.location = (a[0] - STRED, -a[2], a[1]); L.objects.link(o)
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); L.objects.link(cam); sc.camera = cam; cam.data.clip_end = 600; cam.data.sensor_fit = "VERTICAL"; cam.data.sensor_height = 24
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 32; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    def vyfot(cesta, od, cil, fov=70, wh=(1920, 1080)):
        cam.location = od; cam.data.lens = 12 / math.tan(math.radians(fov / 2)); cam.rotation_euler = (Vector(cil) - Vector(od)).to_track_quat("-Z", "Y").to_euler(); sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    e = ZONA["vrch"] + 4.5       # svisly uhel 70 st. = kamera Robloxu
    vyfot(os.path.join(VEN, "nahled_pavilon.png"), (0, -12.5, 4.8), (0, 10, 8.3)); vyfot(os.path.join(VEN, "nahled_uvnitr.png"), (0, 11.0, e), (0, 30, 9.6)); vyfot(os.path.join(VEN, "nahled_shora.png"), (-13, -22, 48), (0, 17.5, 4), 50)
    if len(sys.argv) > sys.argv.index("--") + 2:
        k = sys.argv[-1]; m = (1100, 620)
        for jm, a, c, f in (("kraj_l", (-14, 11, e), (0, 30, 8.5), 70), ("kraj_r", (14, 24, e), (-6, 30, 8.5), 70), ("vzadu", (6, 10.4, e), (0, 30, 9), 70), ("stul", (-14.5, 13.5, e), (-20, 16.5, 2.5), 60), ("vpravo", (13.5, 13, e), (20, 14, 1.5), 65), ("jerab", (-8, -6, 5), (-22, 20, 12), 70),
                            ("brana", (3, -4, 4.8), (0, 6, 14), 70), ("znak", (0, 9, 9), (0, 18, .5), 65), ("ram", (-6, 22, e), (-13, 29.3, 8), 65), ("zezadu", (18, 50, 7), (0, 30, 8), 60), ("prichod", (0, 2.5, 4.8), (0, 30, 8.6), 70), ("stit", (0, 20, 12), (0, 30, 18), 60)): vyfot(f"{k}/p_{jm}.png", a, c, f, m)
    bpy.context.preferences.filepaths.save_version = 0; bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "pavilon.blend"))

# ------------------------------------------------------------------ kontrola


def kontrola():
    with open(os.path.join(VEN, "pavilon.json"), encoding="utf-8") as s: z = json.load(s)
    c = os.path.join(VEN, "pavilon.glb"); surove = T.surove_glb(c); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update(); obs = {o.name: o for o in bpy.data.objects}
    ok = set(obs) == set(surove) == set(z["site"]); nej = 0; n = 0
    for jm, q in z["site"].items():
        m = zmer(obs[jm], svar=True); d = max(np.abs(m["velikost"] - q["velikost"]).max(), np.abs(m["stred"] - q["stred_site"]).max()); nej = max(nej, d); p = d < 1e-3 and m["troj"] == q["trojuhelniky"] and not (m["vady"] or m["prazdne"] or m["naruby"]); ok &= bool(p); n += m["troj"] * q["opakuje_se"]
        if not p: print("  CHYBA", jm, d, m)
    # sestavit presne tak, jak to udela hra: sit vystredena, pak na stred a otoceni z JSON
    V, F = [], []
    for q in z["dily"]:
        o = obs[q["sit"]]; s = v(*z["site"][q["sit"]]["stred_site"]); s = v(s[0], -s[2], s[1]); t = v(q["stred"][0] - STRED, -q["stred"][2], q["stred"][1]); r = nat(q["otoceni_y"]); k = len(V); V += [Vector(t + r @ (v(*(o.matrix_world @ u.co)) - s)) for u in o.data.vertices]; F += [[k + i for i in f.vertices] for f in o.data.polygons]
    print("  siti", len(obs), "dilu", len(z["dily"]), "troj", n, "nejvetsi odchylka", round(float(nej), 5)); r1, _ = vyhled(BVHTree.FromPolygons(V, F)); ok &= all(r1[k][1] == 0 for k in PRAZDNE) and n == z["trojuhelniku_ve_scene"] <= 25000 and len(z["dily"]) <= 60
    # kolize nesmi stat pred kartami ani v podiu
    (x0, x1), (y0, y1), _ = ZONA["x"], ZONA["y"], 0
    for b in z["kolize"]:
        x, y, a, d = b["stred"][0] - STRED, -b["stred"][2], b["velikost"][0] / 2, b["velikost"][2] / 2
        if b["jmeno"] != "prichod" and x - a < x1 and x + a > x0 and y - d < y1 and y + d > y0: print("  KOLIZE V ZONE", b); ok = False
    V, F = [], []
    for b in z["kolize"]: S = kvadr((0, 0, 0), (b["velikost"][0], b["velikost"][2], b["velikost"][1]), 0, osy=nat(b["otoceni_y"])); k = len(V); V += [Vector(p) + Vector((b["stred"][0] - STRED, -b["stred"][2], b["stred"][1])) for p in S[0]]; F += [[k + i for i in f] for f in S[1]]
    print("  kolizni krabice:"); r, _ = vyhled(BVHTree.FromPolygons(V, F)); ok &= all(r[k][1] == 0 for k in ("Slot1", "Slot2", "Slot3")); print("VYSLEDEK", "VSE OK" if ok else "CHYBA"); assert ok


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
