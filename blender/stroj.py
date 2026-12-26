"""Dirt Machine: stroj, ktery sni vykopanou hlinu a vyplaci mince. Tvary, osy a mereni bere z nastroje.py.

  B -b --factory-startup -t 6 --python-exit-code 1 --python stroj.py -- stavba     postavi, vyexportuje, vyfoti, zmeri export
  ... -- kontrola   znovu nacte stroj.glb a zmeri ho

Zde (Blender): x doprava, y DOPREDU, z nahoru. V Robloxu (x, z, -y): predek = -Z. Pocatek = zem pod strojem, 1 = 1 stud.
"""
import json
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import X, Y, Z, deska, jed, kvadr, objekt, potah, rotace, slupka, tyc, v, zmer

VEN = os.path.join(T.KOREN, "stroj")
DILY = {  # jmeno: (material v Robloxu, RGB, drsnost, kovovost jen pro nahled)
    "plosina": ("DiamondPlate", (92, 98, 110), .6, .2),
    "plosina_pruhy": ("SmoothPlastic", (247, 190, 44), .55, 0),
    "telo_modra": ("SmoothPlastic", (54, 130, 178), .5, 0),
    "telo_kov": ("Metal", (156, 166, 180), .42, .3),
    "telo_tmava": ("Metal", (58, 62, 74), .6, .1),
    "telo_akcent": ("SmoothPlastic", (222, 84, 44), .55, 0),
    "telo_drevo": ("Wood", (176, 116, 62), .75, 0),
    "telo_mosaz": ("Metal", (214, 160, 70), .4, .3),
    "telo_bila": ("SmoothPlastic", (240, 236, 222), .6, 0),
    "telo_hlina": ("Ground", (112, 74, 46), 1, 0),
    "kolo_1": ("Metal", (247, 190, 44), .5, .1),
    "kolo_2": ("Metal", (226, 232, 240), .45, .2),
    "svetlo": ("Neon", (255, 206, 96), .4, 0),
    "hlina": ("Ground", (124, 82, 50), 1, 0),
    "mince": ("Metal", (255, 204, 58), .35, .3),
}
PREDEK = .95                              # celni stena predni skrine
KOLA = {"kolo_1": (-1.72, 2.42, 12), "kolo_2": (0, 0, 8)}  # x, z, zubu; druhe kolo se dopocita ze zaberu
ROZTEC, ZABER = .0885, math.radians(58)   # polomer rozteci na zub, smer od velkeho kola k malemu
_r = ROZTEC * (12 + 8)
KOLA["kolo_2"] = (KOLA["kolo_1"][0] + _r * math.cos(ZABER), KOLA["kolo_1"][1] + _r * math.sin(ZABER), 8)


def valec(p, osa, profil, n=12, uzavreny=False):
    """Rotacni teleso z bodu p podel osy, profil = [(polomer, vzdalenost podel osy)]."""
    o = jed(v(*osa)); a = jed(np.cross(o, Z if abs(o[2]) < .9 else X)); b = np.cross(o, a)
    V, F = rotace(profil, n, uzavreny=uzavreny)
    return slupka([v(*p) + a * q[0] + b * q[1] + o * q[2] for q in V], F)


def nyt(p, osa, r=.1, h=.07):
    return valec(p, osa, [(r, -.02), (r * .68, h)], 6)


celni = lambda y: lambda a, b, t: v(a, y + t, b)      # deska v rovine doprava-nahoru, tloustka dopredu
bocni = lambda x: lambda a, b, t: v(x + t, a, b)      # deska v rovine dopredu-nahoru
zvetsi = lambda O, k, s=(0, 3.1): [(s[0] + (a - s[0]) * k, s[1] + (b - s[1]) * k) for a, b in O]


def ram(O, D, y0, y1, na=celni, lom=.05, k=.965):
    """Ram: obrys O s dirou D od y0 (zada) do y1 (lic), zkosena jen viditelna vnejsi hrana."""
    s = np.mean(O, 0); f = na(0); mensi = [s + (np.array(p) - s) * k for p in O]
    return potah([[f(p[0], p[1], y) for p in q] for q, y in ((D, y0), (O, y0), (O, y1 - lom), (mensi, y1), (D, y1))], dokola=True)


def tram(a, b, sirka, vyska, bok=X):
    """Rovna hranata tyc z a do b."""
    a, b = v(*a), v(*b); t = jed(b - a); bok = jed(bok - (bok @ t) * t)
    return kvadr((a + b) / 2, (sirka, vyska, np.linalg.norm(b - a)), 0, osy=np.column_stack([bok, np.cross(t, bok), t]))


def ctyr(x, z, a, b, roh):
    return [(x - a + roh, z - b), (x + a - roh, z - b), (x + a, z - b + roh), (x + a, z + b - roh), (x + a - roh, z + b), (x - a + roh, z + b), (x - a, z + b - roh), (x - a, z - b + roh)]


def po_obvodu(O, krok, okraj=.3):
    """Body a normaly rozmistene po stranach obrysu (O jde proti smeru hodin)."""
    for i, p in enumerate(O):
        p, q = np.array(p), np.array(O[(i + 1) % len(O)]); d = q - p; dl = np.linalg.norm(d)
        n = max(1, round((dl - okraj) / krok))
        for k in range(n):
            yield p + d * (k + .5) / n, v(d[1], -d[0]) / dl


def kolo(jm):
    x, z, n = KOLA[jm]
    r = ROZTEC * n; ven, dovnitr = r + .13, r - .15
    # velke kolo ma ve smeru zaberu zub, male mezeru
    f0 = ZABER if jm == "kolo_1" else ZABER + math.pi + math.pi / n
    O, D = [], []
    for i in range(n):
        for rr, k in ((dovnitr, -.30), (ven, -.155), (ven, .155), (dovnitr, .30)):
            f = f0 + 2 * math.pi * (i + k) / n
            O.append((x + rr * math.cos(f), z + rr * math.sin(f))); D.append((x + (dovnitr - .20) * math.cos(f), z + (dovnitr - .20) * math.sin(f)))
    y = PREDEK + .42
    s = v(x, z); U = [s + (np.array(p) - s) * (1 - .04 / r) for p in O]
    S = [potah([[v(p[0], q, p[1]) for p in w] for w, q in ((D, y - .18), (O, y - .18), (O, y + .14), (U, y + .18), (D, y + .18))], dokola=True),
         valec((x, y - .20, z), Y, [(.34, 0), (.34, .40), (.28, .46)], 12)]
    for i in range(2):                         # ramena skrz stred, stredove soumerna
        f = f0 + math.pi * i / 2; o = v(math.cos(f), 0, math.sin(f)); l = dovnitr - .12
        S.append(kvadr((x, y, z), (2 * l, .22, .30), .03, osy=np.column_stack([o, Y, np.cross(o, Y)])))
    return S


ELIPSA = lambda ax, ay, z, n=20, e=2.6: [v(ax * math.copysign(abs(math.cos(f)) ** (2 / e), math.cos(f)), NASYPKA + ay * math.copysign(abs(math.sin(f)) ** (2 / e), math.sin(f)), z)
                                         for f in (2 * math.pi * (i + .5) / n for i in range(n))]
NASYPKA = -1.10


def telo():
    D = {k: [] for k in DILY}
    modra, kov, tmava, akcent, drevo, mosaz = (D["telo_" + k] for k in ("modra", "kov", "tmava", "akcent", "drevo", "mosaz"))
    r = random.Random(4)
    # ---- skrin: buclaty obrys, pasy s nyty, vpredu mensi skrin s koly
    O = [(-2.6, .95), (2.6, .95), (3.1, 1.45), (3.2, 3.7), (2.85, 4.6), (2.0, 5.25), (-2.0, 5.25), (-2.85, 4.6), (-3.2, 3.7), (-3.1, 1.45)]
    y0, y1 = -3.25, .15
    modra.append(deska(O, y1 - y0, .14, celni((y0 + y1) / 2)))
    for y in (y0 + .32, -1.55, y1 - .32):
        P = zvetsi(O, 1.05)
        kov.append(potah([[v(a, y + q, b) for a, b in zvetsi(O, k)] for k, q in ((.96, -.21), (1.035, -.21), (1.05, -.16), (1.05, .16), (1.035, .21), (.96, .21))], dokola=True))
        for p, n in po_obvodu(P, 1.3) if y != -1.55 else ():
            if p[1] > 1.3: tmava.append(nyt((p[0], y, p[1]), (n[0], 0, n[1]), .10, .08))
    C = [(-2.55, 1.15), (1.2, 1.15), (1.55, 1.5), (1.55, 4.55), (1.15, 4.95), (-2.35, 4.95), (-2.9, 4.4), (-2.9, 1.5)]
    modra.append(deska(C, PREDEK + .4, .13, celni((PREDEK - .4) / 2)))
    for p in ((-2.62, 1.45), (1.28, 1.45), (1.28, 4.62), (-2.28, 4.72), (-2.68, 4.3)):
        mosaz.append(nyt((p[0], PREDEK, p[1]), Y, .12, .10))
    # ---- kola: tmava loziska a cepy
    for jm in KOLA:
        x, z, n = KOLA[jm]; R = ROZTEC * n + .24
        tmava.append(valec((x, PREDEK - .05, z), Y, [(R, 0), (R - .04, .15)], 16))
        mosaz.append(valec((x, PREDEK, z), Y, [(.16, .5), (.16, .72), (.10, .78)], 8))
    # ---- okno s mrizi, za kterou je videt hlina
    wx, wz = .72, 2.42
    kov.append(ram(ctyr(wx, wz, .74, .98, .24), ctyr(wx, wz, .55, .79, .16), PREDEK - .1, PREDEK + .22))
    D["telo_hlina"].append(slupka(*hrbolata(ctyr(wx, wz, .57, .81, .16), r)))
    for dx in (-.26, .0, .26):
        tmava.append(tram((wx + dx, PREDEK + .13, wz - .84), (wx + dx, PREDEK + .13, wz + .84), .11, .11))
    tmava.append(tram((wx - .6, PREDEK + .13, wz + .05), (wx + .6, PREDEK + .13, wz + .05), .10, .13, Z))
    for a, b in ((-.6, -.85), (.6, -.85), (.6, .85), (-.6, .85)):
        tmava.append(nyt((wx + a * 1.02, PREDEK + .2, wz + b), Y, .07, .06))
    # ---- tlakomer
    gx, gz, gy = .86, 4.28, PREDEK
    mosaz.append(valec((gx, gy - .05, gz), Y, [(.60, 0), (.60, .32), (.54, .40), (.47, .40), (.44, 0)], 16, True))
    D["telo_bila"].append(valec((gx, gy - .02, gz), Y, [(.50, .1), (.50, .27)], 16))
    for i in range(7):
        f = math.radians(-35 + 250 * i / 6); o = v(math.cos(f), 0, math.sin(f))
        tmava.append(kvadr(v(gx, gy + .255, gz) + o * .37, (.14, .04, .045), 0, osy=np.column_stack([o, Y, np.cross(o, Y)])))
    f = math.radians(48); o = v(math.cos(f), 0, math.sin(f))
    akcent.append(kvadr(v(gx, gy + .28, gz) + o * .11, (.48, .05, .085), 0, (1, 1), np.column_stack([o, Y, np.cross(o, Y)])))
    tmava.append(valec((gx, gy + .2, gz), Y, [(.09, 0), (.06, .15)], 8))
    # ---- nasypka: hrdlo, trychtyr, tlusty lem, zebra
    tmava.append(potah([ELIPSA(2.0, 1.55, 5.05), ELIPSA(2.0, 1.55, 5.62)]))
    kov.append(potah([ELIPSA(2.2, 1.75, 5.30), ELIPSA(2.2, 1.75, 5.54), ELIPSA(2.12, 1.67, 5.62)]))
    akcent.append(potah([ELIPSA(1.85, 1.45, 5.58), ELIPSA(2.05, 1.62, 5.95), ELIPSA(3.28, 2.57, 7.85),
                         ELIPSA(3.05, 2.35, 7.85), ELIPSA(1.85, 1.42, 6.0)]))
    kov.append(potah([ELIPSA(3.52, 2.80, 7.80), ELIPSA(3.52, 2.80, 8.33), ELIPSA(3.43, 2.71, 8.42), ELIPSA(3.04, 2.32, 8.42), ELIPSA(2.98, 2.26, 7.80)], dokola=True))
    L = ELIPSA(3.52, 2.80, 8.10); A, B = ELIPSA(2.08, 1.65, 5.98), ELIPSA(3.27, 2.57, 7.80)
    for i in range(0, 20):
        n = L[i] - v(0, NASYPKA, 8.10)
        if i % 2 == 0: tmava.append(nyt((L[i] + L[i - 1]) / 2, n, .11, .09))
        if i % 5 in (1, 3):
            t = jed(np.cross(Z, n)); tmava.append(tram(A[i], B[i], .20, .18, t))
    # ---- komin vpravo vzadu
    cx, cy = 3.88, -2.45
    tmava.append(tyc([(2.9, cy, 4.15), (3.55, cy, 4.15), (cx, cy, 4.5), (cx, cy, 5.2), (cx, cy, 9.0)], [(.36, .36)], bok=Y, roh=.58))
    kov.append(valec((3.14, cy, 4.15), X, [(.56, 0), (.50, .22)], 12))
    for z in (5.3, 7.0):
        kov.append(valec((cx, cy, z), Z, [(.46, 0), (.46, .24)], 12))
    akcent.append(valec((cx, cy, 8.55), Z, [(.44, 0), (.44, .47)], 12))
    tmava.append(valec((cx, cy, 8.98), Z, [(.38, 0), (.58, .22), (.58, .46), (.42, .46), (.36, .12)], 12, True))
    # ---- mosazny kotel vlevo, roury
    kx, ky = -3.72, -1.75
    mosaz.append(valec((kx, ky, 1.35), Z, [(.30, 0), (.58, .12), (.70, .40), (.70, 2.75), (.58, 3.03), (.30, 3.15)], 14))
    for z in (1.95, 3.55):
        kov.append(valec((kx, ky, z), Z, [(.77, 0), (.77, .22)], 14))
    mosaz.append(tyc([(kx, ky, 4.4), (kx, ky, 5.75), (kx + .35, ky, 6.2), (-2.3, ky, 6.45)], [(.17, .17)], bok=Y, roh=.58))
    kov.append(valec((kx, ky, 4.95), Z, [(.25, 0), (.25, .2)], 8))
    akcent.append(valec((kx, ky + .62, 5.3), Y, [(.40, 0), (.40, .09), (.28, .045)], 12, True))   # kolecko ventilu
    kov.append(tram((kx, ky + .1, 5.3), (kx, ky + .74, 5.3), .13, .13))
    for f in (0, math.pi / 2):
        o = v(math.cos(f), 0, math.sin(f)); akcent.append(tram(v(kx, ky + .67, 5.3) - o * .33, v(kx, ky + .67, 5.3) + o * .33, .08, .08, Y))
    mosaz.append(tyc([(kx, ky + .3, 1.95), (kx, .15, 1.95), (kx + .3, .5, 1.95), (-2.7, .5, 1.95)], [(.16, .16)], bok=Z, roh=.58))
    kov.append(valec((-3.2, .5, 1.95), X, [(.27, 0), (.27, .22)], 8)); kov.append(valec((kx, -.75, 1.95), Y, [(.25, 0), (.25, .2)], 8))
    # ---- lampa na sloupku
    lx, ly = -3.95, -.25
    kov.append(tyc([(-3.0, ly, 3.95), (lx + .25, ly, 3.95), (lx, ly, 4.25), (lx, ly, 5.2), (lx, ly, 8.35)], [(.11, .11)], bok=Y))
    tmava.append(valec((lx, ly, 8.25), Z, [(.22, 0), (.46, .12), (.46, .34)], 12))
    D["svetlo"].append(valec((lx, ly, 8.55), Z, [(.36, 0), (.36, .28), (.31, .48), (.19, .62), (.06, .67)], 12))
    # ---- podvozek a sane
    tmava.append(kvadr((0, -1.5, .78), (5.0, 3.0, .5), .08))
    for x in (-2.35, 2.35):
        kov.append(tyc([(x, -3.85, .62), (x, -3.45, .26), (x, -3.0, .16), (x, .1, .16), (x, .4, .24), (x, .68, .50)], [(.36, .15)], konec=.05))
        for y in (-2.75, -.35):
            tmava.append(kvadr((x, y, .62), (.42, .62, .80), .06, (1.25, 1.2)))
    for x in (-2.2, .4):                       # tahla k plosine
        kov.append(kvadr((x, 1.4, .17), (.36, 1.9, .16), .03))
    # ---- vyvod minci a skluz
    ox, oz = 2.33, 3.95
    akcent.append(ram(ctyr(ox, oz, .72, .62, .16), ctyr(ox, oz, .53, .43, .08), .05, .43))
    tmava.append(kvadr((ox, .12, oz), (1.1, .12, .9), 0))
    akcent.append(potah([[v(ox + s * a, y, z) for s, y, z in ((-1, .2, oz + .50), (1, .2, oz + .50), (1, .2, oz + .72), (-1, .2, oz + .72))] for a in (.80,)] +
                        [[v(ox + s * .80, y, z) for s, y, z in ((-1, .82, oz + .30), (1, .82, oz + .30), (1, .82, oz + .40), (-1, .82, oz + .40))]], zkos=.03))
    U = [(-.50, -.06), (.50, -.06), (.50, .36), (.40, .36), (.40, .05), (-.40, .05), (-.40, .36), (-.50, .36)]
    dr = [v(ox, .18, 3.72), v(ox + .06, .42, 3.55), v(ox + .40, 1.12, 2.66), v(ox + .46, 1.42, 2.46), v(ox + .47, 1.60, 2.42)]
    rady = []
    for i, p in enumerate(dr):
        t = jed(dr[min(i + 1, 4)] - dr[max(i - 1, 0)]); n = jed(np.cross(X, t)); rady.append([p + X * a + n * b for a, b in U])
    kov.append(potah(rady))
    # ---- truhla s vikem dozadu
    tx, w, a, b, h = 2.92, 1.0, 1.02, 2.46, 1.28
    ym = (a + b) / 2
    for z0, z1 in ((.12, .66), (.70, 1.24)):
        for y in (a + .07, b - .07): drevo.append(kvadr((tx, y, (z0 + z1) / 2), (2 * w, .14, z1 - z0), .03))
        for s in (-1, 1): drevo.append(kvadr((tx + s * (w - .07), ym, (z0 + z1) / 2), (.14, b - a - .1, z1 - z0), .03))
    drevo.append(kvadr((tx, ym, .2), (2 * w - .1, b - a - .1, .2), 0))
    for s in (-1, 1):
        kov.append(deska([(a - .05, .05), (b + .05, .05), (b + .05, h + .03), (a - .05, h + .03)], .22, 0, bocni(tx + s * (w - .16)), [(a + .13, .3), (b - .13, .3), (b - .13, h - .02), (a + .13, h - .02)]))
        for z in (.35, .95): tmava.append(nyt((tx + s * (w - .16), b + .05, z), Y, .07, .06))
    mosaz.append(deska(ctyr(tx, 1.05, .20, .24, .07), .10, 0, celni(b + .04))); tmava.append(kvadr((tx, b + .10, 1.03), (.08, .04, .18), 0))
    c, s_ = math.cos(math.radians(108)), math.sin(math.radians(108)); d = b - a
    viko = lambda x: lambda p, q, t: v(x + t, a + .02 + p * c - q * s_, h + .02 + p * s_ + q * c)
    obl = lambda R, n=6: [(d / 2 - R * d / 2 * math.cos(math.pi * i / n), .10 + .46 * R * math.sin(math.pi * i / n)) for i in range(n + 1)]
    drevo.append(deska([(0, 0)] + obl(1) + [(d, 0), (d - .12, 0)] + obl(.82)[::-1] + [(.12, 0)], 2 * w - .04, 0, viko(tx)))
    for s in (-1, 1):
        drevo.append(deska([(.05, .02)] + obl(.92) + [(d - .05, .02)], .12, 0, viko(tx + s * (w - .10))))
        kov.append(deska([(-.04, -.02)] + obl(1.10) + [(d + .04, -.02), (d - .10, -.02)] + obl(.80)[::-1] + [(.10, -.02)], .20, 0, viko(tx + s * (w - .34))))
    # ---- mince
    M = D["mince"]
    M.append(potah([[v(tx + q * .84 * x, ym + q * .56 * y, z) for x, y in ((-1, -1), (0, -1.02), (1, -1), (1.02, 0), (1, 1), (0, 1.02), (-1, 1), (-1.02, 0))] for q, z in ((1, .4), (1, 1.02), (.72, 1.26), (.3, 1.38))]))
    for i in range(22):
        x, y = r.uniform(-1, 1), r.uniform(-1, 1); q = max(abs(x), abs(y))
        o = jed(v(x * .35 + r.gauss(0, .28), y * .35 + r.gauss(0, .28) + .10, 1))
        M.append(valec((tx + x * .66, ym + y * .40, 1.40 - .34 * q ** 2 + r.uniform(-.03, .07)), o, [(.225, 0), (.21, .09)], 9))
    # ---- hlina v nasypce: kopec s hroudami
    from mathutils import noise
    kopec = []
    for q, z in ((.80, 7.2), (1.0, 7.95), (.86, 8.16), (.62, 8.50), (.36, 8.76), (.13, 8.88)):
        R = ELIPSA(3.02 * q, 2.30 * q, z)
        kopec.append([p + (Z * .16 * noise.noise(Vector(p * 1.3)) + v(.12 * noise.noise(Vector(p * 1.7 + 5)), .12 * noise.noise(Vector(p * 1.7 + 9)), 0) if q < .99 and z > 8 else 0) for p in R])
    D["hlina"].append(potah(kopec))
    for i in range(9):
        f, q = i * 2.4, math.sqrt((i + .5) / 9) * .80
        p = v(2.9 * q * math.cos(f), NASYPKA + 2.2 * q * math.sin(f), 8.86 - .82 * q ** 1.7); a_ = r.uniform(.20, .38)
        o = np.array(Matrix.Rotation(r.uniform(0, 3), 3, "Z") @ Matrix.Rotation(r.gauss(0, .3), 3, "X"))
        D["hlina"].append(kvadr(p, (a_ * 1.5, a_ * 1.2, a_ * 1.2), 0, (.7, .65), o))
    # ---- zada: zaluzie, dvirka, roura
    zb = y0
    kov.append(ram(ctyr(-1.0, 3.0, 1.35, 1.15, .22), ctyr(-1.0, 3.0, 1.15, .95, .14), zb + .04, zb - .14, lom=-.04))
    tmava.append(kvadr((-1.0, zb - .01, 3.0), (2.4, .06, 2.0), 0))
    for i in range(5):
        kov.append(kvadr((-1.0, zb - .08, 2.28 + .36 * i), (2.28, .09, .27), 0, osy=np.array(Matrix.Rotation(math.radians(-28), 3, "X"))))
    akcent.append(deska(ctyr(1.6, 2.35, .85, .95, .2), .16, .05, celni(zb - .05)))
    for dz in (-.6, .6): tmava.append(kvadr((2.42, zb - .12, 2.35 + dz), (.30, .18, .26), .03))
    mosaz.append(kvadr((1.0, zb - .30, 2.35), (.12, .11, .56), .02))
    for z in (2.15, 2.55): mosaz.append(kvadr((1.0, zb - .17, z), (.10, .22, .10), 0))
    mosaz.append(tyc([(.75, zb + .1, 4.45), (.75, zb - .32, 4.45), (1.0, zb - .45, 4.45), (2.2, zb - .45, 4.45), (2.5, zb - .30, 4.45), (2.5, zb + .3, 4.45)], [(.14, .14)], bok=Z, roh=.58))
    for x in (.75, 2.5): kov.append(valec((x, zb + .02, 4.45), -Y, [(.25, 0), (.21, .18)], 8))
    # ---- plosina: vrsek presne 0.3, pruhy v okraji ve stejne vysce
    P = D["plosina"]; x1, ya, yb, okr = 4.0, 2.2, 6.6, .55
    P.append(kvadr((0, (ya + yb) / 2, .125), (2 * x1 - .08, yb - ya - .08, .29), .05))
    sir = (2 * x1 - 2 * okr) / 3
    for i in range(3):
        P.append(kvadr((-x1 + okr + sir * (i + .5), (ya + okr + yb - okr) / 2, .24), (sir - .05, yb - ya - 2 * okr, .12), 0))
    R = D["plosina_pruhy"]
    def pruh(body):
        R.append(slupka([v(p[0], p[1], z) for z in (.03, .3) for p in body], [(3, 2, 1, 0), (4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]))
    n = 11; k = 2 * x1 / n
    for i in range(n):
        a_ = -x1 + k * i + .02
        for y, s in ((yb, 1), (ya, -1)):
            if s < 0 and a_ + k > tx - w: continue   # tam stoji truhla
            y2 = y - s * (okr - .04); sk = k * .42
            pruh([(a_, y), (a_ + k * .5, y), (min(a_ + k * .5 + sk, x1), y2), (a_ + sk, y2)][::s])
    n = 4; k = (yb - ya - 2 * okr) / n
    for i in range(n):
        for s in (-1, 1):
            a_ = ya + okr + k * i + .02; x2 = s * (x1 - okr + .04)
            pruh([(s * x1, a_), (s * x1, a_ + k * .5), (x2, a_ + k * .92), (x2, a_ + k * .42)][::-s])
    D["kolo_1"], D["kolo_2"] = kolo("kolo_1"), kolo("kolo_2")
    return D


def hrbolata(O, r):
    """Hlina za oknem: obrys s vypouklou, hrbolatou celni stenou."""
    n = len(O); s = np.mean(O, 0)
    rada = lambda q, y, h: [v(s[0] + (a - s[0]) * q, y + r.uniform(-h, h), s[1] + (b - s[1]) * q) for a, b in O]
    V = sum((rada(*k) for k in ((1, PREDEK - .1, 0), (1, PREDEK + .01, 0), (.72, PREDEK + .05, .03), (.35, PREDEK + .06, .03))), [])
    F = [tuple(range(n)), tuple(range(3 * n, 4 * n))]
    for a in range(3):
        for i in range(n):
            j = (i + 1) % n; q = [a * n + i, a * n + j, (a + 1) * n + j, (a + 1) * n + i]
            F += [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
    return V, F


def stavba():
    os.makedirs(VEN, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    T.MATERIALY.update(DILY)
    sb = bpy.data.collections.new("stroj"); bpy.context.scene.collection.children.link(sb)
    obs = [objekt(jm, s, T.material(jm), sb) for jm, s in telo().items()]
    bpy.context.view_layer.update()
    radky, spatne = [], []
    for o in obs:
        z = zmer(o)
        radky.append(dict(jmeno=o.name, rgb=list(DILY[o.name][1]), material=DILY[o.name][0], trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]]))
        lo, hi = z["stred"] - z["velikost"] / 2, z["stred"] + z["velikost"] / 2
        print(f"DIL {o.name:14} troj {z['troj']:5} od {lo.round(2)} do {hi.round(2)} vady {z['vady']} prazdne {z['prazdne']} naruby {z['naruby']}")
        meze = ((-4, -.1, -6.6), (4, .3, -2.2)) if o.name.startswith("plosina") else ((-4.5, -.1, -2.6), (4.5, 10, 4))
        if z["vady"] or z["prazdne"] or z["naruby"] or z["troj"] > 5000 or (lo < v(*meze[0]) - 1e-4).any() or (hi > v(*meze[1]) + 1e-4).any(): spatne.append(o.name)
        if o.name in KOLA:
            od = max(abs(z["stred"][0] - KOLA[o.name][0]), abs(z["stred"][1] - KOLA[o.name][1])); print("  osa odchylka", round(float(od), 6))
            if od > 1e-3: spatne.append(o.name + " osa")
    celkem = sum(q["trojuhelniky"] for q in radky)
    print("CELKEM troj", celkem, "SPATNE", spatne)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, "stroj.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
    kola = {jm: dict(osa_xyz=[round(x, 4), round(z, 4), radky[[q["jmeno"] for q in radky].index(jm)]["stred"][2]], zubu=n) for jm, (x, z, n) in KOLA.items()}
    with open(os.path.join(VEN, "stroj.json"), "w", encoding="utf-8") as s:
        json.dump({"jednotka": "stud", "osy": "Roblox: Y nahoru, predek -Z, pocatek na zemi", "trojuhelniku_celkem": celkem, "kola": kola, "kola_poznamka": "toci se kolem osy Z proti sobe, rychlost 2 : 3 (kolo_1 : kolo_2)", "dily": radky}, s, indent=2, ensure_ascii=False)
    snimky()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "stroj.blend"))
    assert not spatne and celkem < 9000, (spatne, celkem)
    print("HOTOVO stavba")


def snimky():
    sc = bpy.context.scene
    sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    slunce = []
    for uhel, sila in (((50, 0, 150), 3.0), ((60, 0, -30), .5)):
        l = bpy.data.lights.new("s", "SUN"); l.energy, l.angle = sila, .08
        o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in uhel]; sb.objects.link(o); slunce.append(o)
    def barva(jm, rgb):
        T.MATERIALY[jm] = ("", rgb, .9, 0); return T.material(jm)
    objekt("zem", [kvadr((0, 0, -.5), (160, 160, 1.0), .01)], barva("zem", (120, 146, 74)), sb)
    # postavicka 5 studu, stoji na plosine
    p = v(-2.75, 5.4, .3)
    objekt("nohy", [kvadr(p + v(s * .5, 0, 1), (.96, .96, 2), .06) for s in (-1, 1)], barva("nohy", (70, 78, 104)), sb)
    objekt("trup", [kvadr(p + v(0, 0, 3), (2, .98, 2), .06)], barva("trup", (96, 168, 92)), sb)
    objekt("kuze", [kvadr(p + v(s * 1.5, 0, 3), (.96, .96, 2), .06) for s in (-1, 1)] + [valec(p + v(0, 0, 4), Z, [(.5, 0), (.6, .1), (.6, .9), (.5, 1)], 14)], barva("kuze", (236, 196, 150)), sb)
    m = bpy.data.materials["svetlo"].node_tree.nodes["Principled BSDF"]; m.inputs["Emission Color"].default_value = (1, .6, .15, 1); m.inputs["Emission Strength"].default_value = 1.2
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); sb.objects.link(cam); sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    def vyfot(cesta, odkud, cil, mm, wh):
        cam.location = odkud; cam.data.lens = mm; cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    vyfot(os.path.join(VEN, "nahled.png"), (11.5, 21, 9.5), (0, 1.0, 4.4), 50, (1500, 1200))
    if "detail" in sys.argv:
        k = sys.argv[-1]
        vyfot(k + "/s_celo.png", (0, 25, 6), (0, 0, 4.9), 62, (1200, 1200))
        vyfot(k + "/s_truhla.png", (5.5, 9.5, 5.6), (1.2, .8, 2.8), 45, (1200, 1000))
        vyfot(k + "/s_leva.png", (-14, 17, 7), (0, .5, 4.6), 50, (1200, 1100))
    slunce[0].rotation_euler = [math.radians(a) for a in (50, 0, -35)]
    vyfot(os.path.join(VEN, "nahled_zadni.png"), (-13, -19, 9.5), (0, .6, 4.5), 50, (1500, 1200))


def kontrola():
    with open(os.path.join(VEN, "stroj.json"), encoding="utf-8") as s:
        zapis = json.load(s)
    c = os.path.join(VEN, "stroj.glb"); surove = T.surove_glb(c)       # zaroven overi, ze uzly nemaji transformace
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
    obs = {o.name: o for o in bpy.data.objects}
    ok = set(obs) == {q["jmeno"] for q in zapis["dily"]} == set(surove)
    for q in zapis["dily"]:
        z = zmer(obs[q["jmeno"]], svar=True); lo, hi = surove[q["jmeno"]]
        d = max(np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max())
        dobre = d < 1e-3 and z["troj"] == q["trojuhelniky"] and not (z["prazdne"] or z["naruby"] or z["vady"]); ok &= bool(dobre)
        print(f"  {q['jmeno']:14} troj {z['troj']:5} odchylka {d:.5f} vady {z['vady']} prazdne {z['prazdne']} naruby {z['naruby']} {'OK' if dobre else 'CHYBA'}")
    print("VYSLEDEK", "VSE OK" if ok else "CHYBA"); assert ok


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
