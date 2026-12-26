"""Ikony pro strom vylepseni: mekke leskle 3D, tmavy obrys, pruhledne pozadi.

  B -b --factory-startup -t 6 --python-exit-code 1 --python ikony.py -- kresli [id,id,...]   vyrenderuje ikony (bez seznamu vsechny)
  ... -- listy      slozi listy 1024, ikony.json a nahled.png z hotovych PNG a zkontroluje je

Ikona = vrstvy zezadu dopredu; kazda vrstva ma vlastni obrys. Kresli se: x doprava, z nahoru, PREDEK = -y (ke kamere).
Modely z GLB maji predek +y, proto se jim dava natoceni kolem 180.
"""
import json
import math
import os
import struct
import sys
import zlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import X, Y, Z, deska, jed, kvadr, potah, slupka, v
from materialy import obal
from stroj import tram, valec

KOREN, VEN = T.KOREN, os.path.join(T.KOREN, "ikony")
OBRYS = np.array([60, 36, 22]) / 255
STRANA, NAD = 256, 2                          # vysledna strana, nadvzorkovani
rad = math.radians

# ------------------------------------------------------------------ barvy
C = dict(oranz=(240, 88, 36), cervena=(226, 48, 40), zluta=(255, 200, 40), zlata=(255, 190, 32), zlata_t=(222, 138, 20), kov=(188, 204, 230), med=(204, 104, 66), zar=(214, 40, 22), diamant=(96, 214, 255), cihla=(222, 98, 62), cihla_t=(190, 74, 48), malta=(222, 214, 200), prkno=(232, 164, 88), rez=(255, 214, 146), platno=(176, 122, 70), latka=(222, 176, 112), klokan=(226, 142, 72), prase=(255, 150, 172), skala_t=(112, 108, 126), sklo=(206, 240, 255), trava=(108, 198, 62), kov_t=(122, 136, 166), tmava=(62, 66, 84),
         drevo=(204, 128, 60), drevo_t=(134, 78, 40), krem=(255, 238, 204), bila=(250, 250, 246), hneda=(150, 86, 44), hlina=(140, 84, 46), zelena=(84, 206, 60), modra=(44, 148, 230),
         voda=(44, 190, 236), kuze=(255, 200, 146), fialova=(160, 92, 226), ruzova=(255, 128, 150), cerna=(40, 34, 40), provaz=(232, 196, 130), kamen=(164, 164, 172), list=(92, 184, 62), tyrkys=(54, 214, 200), jiskra=(255, 232, 90))
LESK = {"kov": .22, "kov_t": .28, "zlata": .2, "zlata_t": .25, "hlina": .8, "provaz": .8, "voda": .12, "kamen": .6, "med": .22, "diamant": .1, "zar": .25, "cihla": .7, "cihla_t": .7, "malta": .8, "platno": .7, "latka": .7, "skala_t": .6, "trava": .7, "sklo": .1}


def sytost(rgb, s=1.28, j=1.10):
    a = np.array(rgb, float) / 255; m = a.max(); a = m - (m - a) * s; return tuple(np.clip(a * j, 0, 1) * 255)


# ------------------------------------------------------------------ tvary


def koule(p, r, n=36):
    r = v(*r) if np.ndim(r) else v(r, r, r); q = [math.pi * (i + .5) / 20 for i in range(20)]
    V, F = valec((0, 0, 0), Z, [(math.sin(a), -math.cos(a)) for a in q], n); return [tuple(v(*p) + v(*a) * r) for a in V], F


def kapsle(a, b, r, r2=None, n=18):
    a, b = v(*a), v(*b); r2 = r if r2 is None else r2; L = np.linalg.norm(b - a); q = [rad(x) for x in (8, 30, 55, 80)]
    return valec(a, b - a, [(r * math.sin(x), -r * math.cos(x)) for x in q] + [(r2 * math.sin(x), L + r2 * math.cos(x)) for x in q[::-1]], n)


def trubka(body, r, n=16, kulate=False):
    B = [v(*b) for b in body]; m = len(B); r = [r] * m if np.ndim(r) == 0 else r; R = []; bok = None
    for i in range(m):
        t = jed(B[min(i + 1, m - 1)] - B[max(i - 1, 0)]); bok = np.cross(t, X if abs(t[0]) < .9 else Z) if bok is None else bok; bok = jed(bok - (bok @ t) * t); h = np.cross(t, bok)
        R.append([B[i] + (bok * math.cos(f) + h * math.sin(f)) * r[i] for f in [2 * math.pi * k / n for k in range(n)]])
    return [potah(R)] + ([koule(B[0], r[0]), koule(B[-1], r[-1])] if kulate else [])


def hladce(B, k=6):
    """Catmull-Rom: hladka krivka pres body."""
    B = [v(*b) for b in B]; P = [2 * B[0] - B[1]] + B + [2 * B[-1] - B[-2]]; f = lambda a, b, c, d, t: .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
    return [f(*P[i:i + 4], j / k) for i in range(len(B) - 1) for j in range(k)] + [B[-1]]


def kruh(p, osa, R, tl, zk=.0, n=40):
    """Placka: stred p, osa, polomer, tloustka."""
    zk = zk or tl * .25; o = jed(v(*osa)); return valec(v(*p) - o * tl / 2, o, [(R - zk, 0), (R, zk), (R, tl - zk), (R - zk, tl)], n)


def prsten(p, osa, R, r, n=40, k=14):
    o = jed(v(*osa)); return valec(p, o, [(R + r * math.cos(a), r * math.sin(a)) for a in [2 * math.pi * i / k for i in range(k)]], n, True)


def deska_v(obrys, tl, y=0.0, zk=None):
    """Obrys v rovine obrazu (x, z), tloustka ke kamere."""
    return deska(obrys, tl, tl * .22 if zk is None else zk, lambda a, b, t: v(a, y + t, b))


def hvezda_o(R=1.0, r=.52, n=5, s=(0, 0), fi=90):
    return [(s[0] + q * math.cos(rad(fi + 180 * i / n)), s[1] + q * math.sin(rad(fi + 180 * i / n))) for i in range(2 * n) for q in [R if i % 2 == 0 else r]]


BLESK_O = [(.12, 1.25), (-.72, -.12), (-.12, -.06), (-.42, -1.25), (.74, .22), (.12, .20), (.62, 1.25)]
SIPKA_O = [(0, 1.1), (1.0, .08), (.46, .08), (.46, -1.0), (-.46, -1.0), (-.46, .08), (-1.0, .08)]


def otoc(slupky, M):
    M = Matrix(M) if not isinstance(M, Matrix) else M; return [([tuple(M @ Vector(p)) for p in V], F) for V, F in slupky]


def posun(x, y, z, s=1.0, roll=0, yaw=0, el=0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(rad(roll), 4, "Y") @ Matrix.Rotation(rad(el), 4, "X") @ Matrix.Rotation(rad(yaw), 4, "Z") @ Matrix.Diagonal((s, s, s, 1))


def spoj(*dily):
    r = {}
    for d in dily:
        for k, s in d.items(): r.setdefault(k, []).extend(s)
    return r


def presun(d, M): return {k: otoc(s, M) for k, s in d.items()}


# ------------------------------------------------------------------ modely z GLB
_glb = {}


def model(cesta, M=Matrix(), jen=None, bez=(), barvy=None):
    """Nacte GLB jako {barva: slupky}; barvy = {cast jmena: klic z C nebo rgb}."""
    c = os.path.join(KOREN, cesta)
    if c not in _glb:
        pred = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=c); nove = [o for o in bpy.data.objects if o not in pred]; _glb[c] = {}
        for o in nove:
            if o.type != "MESH": continue
            bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(o.matrix_world); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5); bm.verts.index_update()
            b = o.data.materials[0].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value; rgb = tuple(round(255 * (12.92 * x if x < .0031308 else 1.055 * x ** (1 / 2.4) - .055)) for x in b[:3])
            _glb[c][o.name] = (rgb, ([tuple(q.co) for q in bm.verts], [tuple(q.index for q in f.verts) for f in bm.faces])); bm.free()
        for o in nove: bpy.data.objects.remove(o)
    r = {}
    for jm, (rgb, s) in _glb[c].items():
        if (jen and not any(k in jm for k in jen)) or any(k in jm for k in bez): continue
        klic = next((b for k, b in (barvy or {}).items() if k in jm), None) or sytost(rgb); r.setdefault(klic, []).extend(otoc([s], M))
    return r


STOJ = Matrix.Rotation(rad(90), 4, "X")      # nastroj: pracovni konec nahoru, horni strana ke kamere
NASTROJ = {"_kov": "kov", "_drevo": "drevo", "_akcent": "oranz"}


def nastroj(jm, delka=1.0, sirka=1.0, yaw=0, kov="kov", drevo="drevo", akcent="oranz"):
    return model(f"nastroje/{jm}.glb", Matrix.Rotation(rad(yaw), 4, "Z") @ STOJ @ Matrix.Diagonal((sirka, delka, sirka, 1)), barvy={"_kov": kov, "_drevo": drevo, "_akcent": akcent})


# ------------------------------------------------------------------ dily (kazdy kolem pocatku, velikost asi 2)


def sipka(b="zelena"): return {b: [deska_v(SIPKA_O, .62)]}
def blesk(b="zluta"): return {b: [deska_v(BLESK_O, .55)]}
def hvezda(b="zluta"): return {b: [deska_v(hvezda_o(1.15, .60), .5)] + [obal([(x, -.42 if abs(x) + abs(z) < .01 else -.2, z) for x, z in [(0, 0)] + hvezda_o(.9, .46)] + [(x, .1, z) for x, z in hvezda_o(.9, .46)])][:0]}


def mince(znak="hvezda"):
    """Mince celem ke kamere, uvnitr hvezda."""
    return {"zlata": [kruh((0, 0, 0), Y, 1.0, .34, .07, 48), prsten((0, -.17, 0), Y, .86, .10, 48)], "zlata_t": [kruh((0, -.02, 0), Y, .80, .36, .02, 48)], "jiskra": [deska_v(hvezda_o(.58, .30), .16, -.20)]}


def sloupek(n, x=0, y=0, seme=1):
    """Sloupek lezicich minci."""
    r = np.random.default_rng(seme); d = {"zlata": [], "zlata_t": []}
    for i in range(n):
        a, b = r.uniform(-.07, .07, 2); z = .15 + i * .32; d["zlata"].append(kruh((x + a, y + b, z), Z, .86, .27, .08, 40)); d["zlata_t"].append(kruh((x + a, y + b, z), Z, .72, .33, .03, 40))
    return d


def srdce(b="cervena"):
    o = [(.82 * 16 * math.sin(t) ** 3 / 13, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 14) for t in [2 * math.pi * i / 40 + .001 for i in range(40)]]
    return {b: [deska_v(o, .7, 0, .2)], "ruzova": [koule((-.48, -.36, .42), (.17, .06, .13))]}


def kapka(b="voda"):
    p = [(.02, 1.35), (.16, 1.0), (.40, .55), (.66, .1), (.80, -.32), (.74, -.72), (.50, -1.02), (.16, -1.15)]
    return {b: [valec((0, 0, 0), Z, [(r, z) for r, z in p[::-1]], 32)], "bila": [koule((-.40, -.60, -.42), (.13, .09, .27))]}


def hodiny():
    r = {"cervena": [kruh((0, .05, 0), Y, 1.0, .62, .12, 48)] + [koule((s * .66, .05, .98), (.40, .36, .30)) for s in (-1, 1)], "krem": [kruh((0, -.24, 0), Y, .80, .16, .03, 48)], "zlata": [prsten((0, -.27, 0), Y, .86, .12, 48)]}
    r["zlata"] += [trubka([(-.3, .05, 1.12), (-.22, .05, 1.42), (0, .05, 1.52), (.22, .05, 1.42), (.3, .05, 1.12)], .07)[0]]
    r["drevo_t"] = [kapsle((s * .55, .05, -.8), (s * .82, .05, -1.14), .14, .12) for s in (-1, 1)]
    r["cerna"] = [kapsle((0, -.38, 0), (0, -.38, .55), .075), kapsle((0, -.38, 0), (.36, -.38, -.18), .085), koule((0, -.4, 0), .13)] + [koule((.64 * math.cos(a), -.34, .64 * math.sin(a)), .065) for a in (0, math.pi / 2, math.pi, -math.pi / 2)]
    return r


def magnet():
    n = 14; ob = [(.72 * math.cos(math.pi * i / n), 0, .72 * math.sin(math.pi * i / n)) for i in range(n + 1)]; r = lambda p, q: potah([[v(*a) + jed(v(a[0], 0, max(a[2], 0)) if a[2] > -1e-6 else v(a[0], 0, 0)) * c + Y * d for c, d in ((-.33, -.33), (.33, -.33), (.33, .33), (-.33, .33))] for a in p + q], zkos=.09, uhel=60)
    telo = [(.72, 0, -.72)] + ob + [(-.72, 0, -.72)]
    return {"cervena": [r(telo, [])], "kov": [kvadr((s * .72, 0, -.98), (.70, .70, .56), .09) for s in (-1, 1)]}


def batoh():
    r = {"oranz": [kvadr((0, 0, 0), (1.9, 1.0, 2.1), .32), kvadr((0, -.58, -.45), (1.35, .5, .92), .18)] + [kvadr((s * 1.0, 0, -.42), (.42, .7, .95), .16) for s in (-1, 1)]}
    r["hneda"] = [kvadr((0, -.08, .82), (2.02, 1.16, .62), .24), kvadr((0, -.62, -.08), (1.42, .56, .28), .10)] + [tram((s * .52, -.66, .75), (s * .52, -.70, .12), .22, .12) for s in (-1, 1)]
    r["zlata"] = [kvadr((s * .52, -.76, .30), (.36, .14, .30), .05) for s in (-1, 1)] + [kvadr((0, -.90, -.22), (.30, .12, .26), .05)]
    r["krem"] = [kapsle((-.92, .05, 1.36), (.92, .05, 1.36), .34)]
    r["drevo_t"] = [prsten((s * .5, .05, 1.36), X, .33, .07, 30) for s in (-1, 1)] + trubka([(-.28, .1, 1.0), (-.26, .3, 1.75), (0, .32, 1.92), (.26, .3, 1.75), (.28, .1, 1.0)], .09)[:1]
    return r


def bota(b="hneda"):
    """Spicka smeruje k -x."""
    r = {b: [valec((.28, 0, .0), Z, [(.50, 0), (.54, .4), (.58, 1.1)], 28), koule((-.38, 0, -.02), (.78, .52, .50)), koule((.25, 0, .05), (.58, .54, .48))]}
    r["krem"] = [prsten((.28, 0, 1.12), Z, .50, .19, 32)]; r["tmava"] = [obal([(x + a * math.cos(f), c * math.sin(f), z) for x, a, c in ((-.44, .80, .60), (.34, .60, .58)) for f in [2 * math.pi * i / 24 for i in range(24)] for z in (-.60, -.36)]), kvadr((.50, 0, -.66), (.66, .98, .30), .10)]
    r["zluta"] = [kapsle((-.31, -.30, .45 + .22 * i), (-.31, .30, .45 + .22 * i), .08) for i in range(3)]
    return r


def boty(): return spoj(presun(bota(), posun(.42, .75, .28)), presun(bota(), posun(-.30, -.55, -.15)))


def rukavice(b="oranz"):
    r = {b: [kvadr((0, 0, 0), (1.35, .62, 1.25), .24)] + [kapsle((-.50 + .335 * i, 0, .5), (-.60 + .40 * i, 0, 1.0 + (.12, .30, .28, .10)[i]), .20, .19) for i in range(4)] + [kapsle((.52, -.02, -.25), (1.05, -.06, .32), .24, .21)]}
    r["krem"] = [kvadr((0, 0, -.80), (1.45, .78, .52), .18)]; r["hneda"] = [kvadr((0, -.31, .02), (.78, .14, .64), .06)]
    return r


def rukavice2(): return spoj(presun(rukavice("oranz"), posun(.52, .55, .25, .92, 16)), presun(rukavice("oranz"), Matrix.Translation((-.45, -.4, -.12)) @ Matrix.Rotation(rad(-14), 4, "Y") @ Matrix.Diagonal((-1, 1, 1, 1))))


def dynamit():
    r = {"cervena": [], "krem": [], "drevo_t": [], "zluta": [], "oranz": []}
    for x, y, z in ((-.52, .2, 0), (.52, .2, 0), (0, -.62, -.06)):
        r["cervena"].append(valec((x, y, z - 1.05), Z, [(.40, 0), (.48, .08), (.48, 2.02), (.40, 2.1)], 28)); r["krem"].append(valec((x, y, z + .92), Z, [(.36, 0), (.36, .2), (.30, .24)], 24))
    r["drevo_t"] = [obal([(x + .54 * math.cos(a), y + .54 * math.sin(a), z) for x, y in ((-.52, .2), (.52, .2), (0, -.62)) for a in [2 * math.pi * i / 20 for i in range(20)] for z in (z0, z0 + .22)]) for z0 in (-.62, .30)]
    r["tmava"] = trubka([(0, -.4, 1.0), (.03, -.4, 1.35), (.25, -.42, 1.62), (.55, -.45, 1.66), (.78, -.45, 1.82)], .075)
    r["zluta"] = [deska_v(hvezda_o(.44, .2, 7, (.86, 1.92), 20), .2, -.5)]; r["oranz"] = [koule((.86, -.6, 1.92), .17)]
    return r


def koruna():
    n = 10; k = lambda R, z, dz=0: [v(R * math.cos(a), R * math.sin(a), z + (dz if i % 2 == 0 else 0)) for i in range(n) for a in [2 * math.pi * i / n + math.pi / 2]]
    r = {"zlata": [potah([k(.95, -.6), k(1.12, .28, .72), k(.96, .28, .72), k(.80, -.5)], dokola=True), valec((0, 0, -.80), Z, [(.92, 0), (1.04, .08), (1.04, .30), (.92, .38)], 40)]}
    r["zlata"] += [koule(p * v(1.0, 1.0, 1) + Z * .08, .16) for i, p in enumerate(k(1.05, .28, .72)) if i % 2 == 0]
    r["cervena"] = [koule((1.03 * math.cos(a), 1.03 * math.sin(a), -.60), .19 if i == 0 else .15) for i, a in enumerate([rad(x) for x in (-90, -45, -135, 0, 180)])] + [koule((0, -1.03, -.05), (.17, .12, .22))]
    return r


def vrtak():
    """Rucni vrtacka: hrot vlevo dolu, telo, drzadlo."""
    sr = []
    for i in range(5): z = i * .30; R = .20 + .125 * i; sr.append(valec((0, 0, -2.0 + z), Z, [(max(R - .13, .03), 0), (R, .10), (R + .02, .22), (R - .04, .34)], 28))
    r = {"kov": sr + [valec((0, 0, -2.35), Z, [(.02, 0), (.18, .42)], 24)], "tmava": [valec((0, 0, -.52), Z, [(.50, 0), (.58, .08), (.58, .30), (.48, .36)], 30)], "zluta": [valec((0, 0, -.2), Z, [(.70, 0), (.80, .12), (.80, .95), (.62, 1.12)], 32)]}
    r["cervena"] = [prsten((0, 0, .32), Z, .78, .10, 36)]; r["tmava"] += [kapsle((-.95, 0, 1.18), (.95, 0, 1.18), .22), valec((0, 0, .85), Z, [(.3, 0), (.3, .35)], 20)]; r["oranz"] = [kapsle((s * .78, 0, 1.18), (s * 1.1, 0, 1.18), .27) for s in (-1, 1)]
    return r


def krtek():
    """Krtek pomocnik s helmou a svitilnou."""
    r = {"hneda": [koule((0, 0, 0), (1.05, .92, 1.0)), koule((0, .05, -.75), (1.1, .95, .8))], "krem": [koule((0, -.62, -.28), (.50, .42, .36)), koule((0, -.66, -1.0), (.62, .42, .55))]}
    r["ruzova"] = [koule((0, -1.06, -.12), (.22, .16, .17))] + [koule((s * 1.08, -.45, -.72), (.36, .30, .26)) for s in (-1, 1)]; r["bila"] = [koule((s * .40, -.76, .20), (.22, .14, .26)) for s in (-1, 1)] + [kvadr((0, -1.0, -.56), (.26, .12, .20), .03)]
    r["cerna"] = [koule((s * .38, -.88, .20), (.12, .08, .16)) for s in (-1, 1)]
    r["zluta"] = [valec((0, 0, .42), Z, [(1.22, 0), (1.26, .08), (1.06, .16), (1.02, .40), (.80, .72), (.40, .92), (.08, .97)], 36)]; r["kov_t"] = [valec((0, -.86, .84), -Y, [(.30, 0), (.32, .10), (.32, .30), (.25, .32)], 24)]; r["krem"].append(kruh((0, -1.17, .84), Y, .23, .08, .02, 24))
    return r


def hromadka(p=(0, 0, 0), a=1.0, b=1.0, h=.8, seme=3):
    r = np.random.default_rng(seme); x, y, z = p; P = [koule((x, y, z), (a, b, h))]
    for i in range(7): f = 2 * math.pi * i / 7; P.append(kvadr((x + a * .62 * math.cos(f), y + b * .62 * math.sin(f), z + h * .62), tuple(r.uniform(.22, .38, 3) * a), .04, osy=np.array(Matrix.Rotation(r.uniform(0, 3), 3, Vector(r.normal(size=3)).normalized()))))
    return P


def kolecko(naklad=True):
    d = model("kolecko/kolecko.glb", barvy={"akcent": "oranz", "_kov": "kov", "drevo": "drevo", "tmava": "tmava", "mosaz": "zlata", "kolo": "tmava"})
    if naklad: d = spoj(d, {"hlina": hromadka((0, .05, 2.3), 1.25, 1.55, .85)})
    return d


def stroj():
    d = model("stroj/stroj.glb", bez=("plosina", "mince", "telo_hlina", "telo_bila"), barvy={"modra": "modra", "akcent": "oranz", "_kov": "kov", "tmava": "tmava", "mosaz": "zlata", "drevo": "drevo", "kolo_1": "zluta", "kolo_2": "kov", "svetlo": "jiskra", "hlina": "hlina"})
    return spoj(d, {"bila": model("stroj/stroj.glb", jen=("telo_bila",), barvy={"bila": "bila"})["bila"], "zlata": model("stroj/stroj.glb", jen=("mince",), barvy={"mince": "zlata"})["zlata"]})


# ------------------------------------------------------------------ dalsi dily podle seznam.json


def cihla(p, s=(1.0, .5, .42), b="cihla", R=None): return {b: [kvadr(p, s, .07, **({} if R is None else {"osy": R}))]}
def kopec(p, a, b, h, seme=3, hrudy=9):
    """Hromada hliny: spodek rovny, na povrchu hrudky."""
    r = np.random.default_rng(seme); x, y, z = p; V_, F = koule((x, y, z), (a, b, h)); P = [([(q[0], q[1], max(q[2], z - .12 * h)) for q in V_], F)]
    for i in range(hrudy):
        f = 2 * math.pi * i / hrudy + r.uniform(-.2, .2); u = r.uniform(.25, .85); w = math.sqrt(1 - u * u); s = r.uniform(.17, .30) * a
        P.append(kvadr((x + a * w * math.cos(f), y + b * w * math.sin(f), z + h * u), (s, s * .9, s * .8), .05 * a, osy=np.array(Matrix.Rotation(r.uniform(0, 3), 3, Vector(r.normal(size=3)).normalized()))))
    return P


def hruda(p, s, seme=0):
    r = np.random.default_rng(seme); return kvadr(p, (s, s * .85, s * .8), s * .2, osy=np.array(Matrix.Rotation(r.uniform(.3, 2.8), 3, Vector(r.normal(size=3)).normalized())))


def skala(p, r, seme=1, n=26):
    g = np.random.default_rng(seme); q = g.normal(size=(n, 3)); q /= np.linalg.norm(q, axis=1)[:, None]; return obal([tuple(v(*p) + a * v(*r) * g.uniform(.88, 1.0)) for a in q])


def krystal(p, r, h, osa=(0, 0, 1), n=6): o = jed(v(*osa)); return valec(v(*p) - o * h * .3, o, [(r * .75, 0), (r, h * .55), (.02, h)], n)
def plamen(x=0, z=0, s=1.0, y=0):
    o = [(-.10, -1.0), (-.62, -.80), (-.88, -.28), (-.72, .22), (-.52, .02), (-.44, .62), (-.02, 1.32), (.10, .72), (.36, .40), (.50, .78), (.82, .18), (.86, -.36), (.56, -.84), (.14, -1.0)]
    d = lambda k, dz, t, yy: deska_v([(x + a * k * s, z + (b * k + dz) * s) for a, b in o], t * s, y + yy * s)
    return {(255, 128, 20): [d(1, 0, .4, 0)], "zluta": [d(.70, -.22, .3, -.16)], "krem": [d(.30, -.55, .2, -.28)]}


def pasy(x, z, delky, y=0, krok=.42, r=.085, b="bila"): return {b: [kapsle((x - d, y, z - i * krok), (x, y, z - i * krok), r) for i, d in enumerate(delky)]}
def tramek(a, b, s=.2, bok=Y): return tram(a, b, s, s, bok)


def kostra():
    """Mala drevena kostra domku."""
    r = {"drevo": [], "drevo_t": []}
    for y in (-.8, .8):
        r["drevo"] += [tramek((s * 1.1, y, -1), (s * 1.1, y, .3), .24) for s in (-1, 1)] + [tramek((-1.3, y, .32), (1.3, y, .32), .24)] + [tramek((s * 1.45, y, .2), (0, y, 1.35), .24) for s in (-1, 1)]
        r["drevo_t"] += [tramek((0, y, .35), (0, y, 1.2), .18), tramek((-1.1, y, -.95), (1.1, y, -.95), .2)]
    r["drevo_t"] += [tram((0, -1.05, 1.32), (0, 1.05, 1.32), .24, .24, X)] + [tram((s * 1.1, -.9, .32), (s * 1.1, .9, .32), .2, .2, X) for s in (-1, 1)]
    return r


def domek(stena="krem", strecha="cervena"):
    st = [(-1, -1), (1, -1), (1, .25), (0, 1.1), (-1, .25)]
    r = {stena: [deska_v(st, 1.7, 0, .04)], strecha: [tram((s * 1.38, 0, .02), (s * -.02, 0, 1.28), 2.1, .24, Y) for s in (-1, 1)], "drevo_t": [kvadr((-.35, -.87, -.52), (.52, .12, .96), .04)], "voda": [kvadr((.48, -.87, -.25), (.46, .10, .46), .04)]}
    r["drevo"] = [prsten((.48, -.87, -.25), Y, .32, .06, 4)][:0] + [kvadr((.48, -.9, -.50), (.62, .16, .10), .03)]; r["zlata"] = [koule((-.2, -.95, -.52), .06)]; return r


def ruka_drzi(x, s=1):
    """Ruka zespodu drzi tyc nebo svazek podel x: prsty vpredu."""
    return {"kuze": [kvadr((x, -.45, -.62), (.88, .75, .62), .2)] + [kapsle((x - .33 + .22 * i, -.80, -.55), (x - .33 + .22 * i, -.80, .12 + (.0, .07, .05, -.05)[i]), .125) for i in range(4)] + [kapsle((x + s * .40, -.7, -.62), (x + s * .62, -.72, -.12), .14)], "oranz": [kapsle((x, -.35, -1.15), (x - s * .12, -.3, -1.75), .36, .42), prsten((x, -.36, -1.12), Z, .32, .12, 24)]}


def prkna(d=3.4, rad_=2, sl=3, provaz=True):
    r = {"drevo": [], "prkno": [], "rez": []}; g = np.random.default_rng(4)
    for j in range(rad_):
        for i in range(sl):
            x, y, z = g.uniform(-.1, .1), (i - (sl - 1) / 2) * .62, (j - (rad_ - 1) / 2) * .31; r["prkno" if (i + j) % 2 else "drevo"].append(kvadr((x, y, z), (d, .57, .27), .05)); r["rez"] += [kvadr((x + s * d / 2, y, z), (.05, .46, .17), .01) for s in (-1, 1)]
    if provaz: r["provaz"] = [kvadr((x + dx, 0, 0), (.13, sl * .62 + .14, rad_ * .31 + .14), .05) for x in (-d * .28, d * .28) for dx in (-.09, .09)]
    return r


def truhla():
    r = {"drevo": [kvadr((0, 0, -.55), (2.3, 1.4, .95), .08)], "kov": [kvadr((s * .98, 0, -.55), (.26, 1.5, 1.04), .05) for s in (-1, 1)] + [kvadr((0, 0, -.10), (2.4, 1.5, .16), .05)], "zlata": [kvadr((0, -.76, -.25), (.42, .16, .46), .05)], "tmava": [kvadr((0, -.86, -.30), (.10, .05, .2), .01)]}
    M = Matrix.Translation((0, .68, 0)) @ Matrix.Rotation(rad(-72), 4, "X") @ Matrix.Translation((0, -.7, 0)); ob = lambda x0, x1, R: obal([(x, R * math.cos(a), R * .85 * math.sin(a)) for x in (x0, x1) for a in [math.pi * i / 14 for i in range(15)]])
    r["drevo"] += otoc([ob(-1.12, 1.12, .70)], M); r["kov"] += otoc([ob(s * .98 - .13, s * .98 + .13, .76) for s in (-1, 1)], M); r["drevo_t"] = otoc([kvadr((0, 0, -.02), (1.7, 1.1, .08), .03)], M)
    return spoj(r, hromada_minci((0, 0, .0), .98, .55, .55, 26, 5))


def hromada_minci(p, a, b, h, n, seme, R=.27):
    g = np.random.default_rng(seme); V_, F = koule(p, (a, b, h * .85)); r = {"zlata_t": [([(q[0], q[1], max(q[2], p[2] - .05)) for q in V_], F)], "zlata": []}
    for i in range(n):
        u = (i + .5) / n; f = i * 2.4; w = math.sqrt(1 - u * u); o = jed(v(w * math.cos(f), w * math.sin(f), u + .5) + g.normal(size=3) * .3); r["zlata"].append(kruh((p[0] + a * w * math.cos(f), p[1] + b * w * math.sin(f), p[2] + h * u), o, R, .10, .03, 20))
    return r


def paze():
    r = {"kuze": [kapsle((-1.1, 0, -.45), (.70, 0, -.62), .40, .36), koule((-.12, -.02, -.10), (.66, .46, .52)), kapsle((.72, 0, -.60), (.50, 0, .62), .38, .27), kvadr((.42, 0, .98), (.70, .66, .62), .2)] + [kapsle((.02, -.30 + .2 * i, 1.10), (.02, -.30 + .2 * i, .84), .14) for i in range(4)] + [kapsle((.05, -.40, .80), (.55, -.42, .86), .13)]}
    r["oranz"] = [kapsle((-1.45, 0, -.42), (-1.05, 0, -.44), .60, .62), prsten((-.84, 0, -.44), X, .52, .15, 28)]; return r


def vak():
    """Vak ze hry: platno, oranzova kapsa a popruhy, nahore hlina."""
    r = {"platno": [valec((0, 0, -1.15), Z, [(.80, 0), (1.05, .14), (1.20, .7), (1.02, 1.5), (.96, 1.75)], 32), prsten((0, 0, .62), Z, .98, .15, 32)], "oranz": [kvadr((0, -1.02, -.42), (1.05, .5, .80), .16)] + [kvadr((s * .78, -.80, .1), (.22, .34, 1.3), .07) for s in (-1, 1)], "hneda": [kvadr((0, -1.14, -.12), (1.15, .42, .28), .09)], "zlata": [kvadr((0, -1.37, -.22), (.26, .12, .24), .04)] + [kvadr((s * .78, -.99, .30), (.32, .12, .24), .04) for s in (-1, 1)], "hlina": kopec((0, 0, .62), .92, .92, .72, 5, 9)}
    r = {k: otoc(s, Matrix.Diagonal((1, .82, 1, 1))) for k, s in r.items()}; r["hneda"] += otoc([kvadr((0, .92, 1.02), (1.75, .26, 1.25), .13)], Matrix.Identity(4)); r["oranz"] += [kvadr((s * .45, .76, 1.02), (.24, .12, 1.3), .05) for s in (-1, 1)]; r["zlata"] += [kvadr((s * .45, .66, 1.36), (.34, .10, .26), .04) for s in (-1, 1)]; return r


def velky_batoh():
    d = presun({k: list(s) for k, s in batoh().items() if k != "krem"}, Matrix()); d["drevo_t"] = []; nah = Matrix.Translation((0, .15, .55)) @ Matrix.Rotation(rad(-16), 4, "X")
    d["hneda"] = otoc(d["hneda"][:1], nah) + d["hneda"][1:2]; d["zlata"] = d["zlata"][2:] + otoc([kvadr((s * .52, -.66, .72), (.36, .14, .30), .05) for s in (-1, 1)], nah); d["hlina"] = kopec((0, -.10, 1.0), 1.02, .62, .52, 8, 11) + [hruda((-.98, -.4, 1.12), .34, 2), hruda((.95, -.5, 1.05), .3, 3)]
    d["krem"] = [kapsle((-1.0, -.1, -1.38), (1.0, -.1, -1.38), .40)]; d["drevo_t"] = [prsten((s * .55, -.1, -1.38), X, .39, .08, 30) for s in (-1, 1)]; d["oranz"] = d.pop("oranz"); return d


def skala_puky(): 
    return {"kamen": [skala((-.95, 0, -.25), (.85, .8, .95), 3), skala((.98, 0, -.30), (.85, .8, .88), 7)]}


def ruda(): 
    r = {"kamen": [skala((0, 0, -.15), (1.25, 1.0, 1.0), 12, 34)]}; Q = [(-.55, -.75, .15), (.15, -.98, -.45), (.70, -.62, .05), (-.05, -.70, .62), (-.82, -.52, -.50), (.62, -.70, -.68)]
    r["zlata"] = [skala(Q[i], (.30, .24, .27), i + 1, 14) for i in (0, 2, 4)]; r["voda"] = [krystal(Q[i], .20, .72, (Q[i][0] * .5, -1.0, .75)) for i in (1, 3, 5)] + [krystal((Q[3][0] + .32, Q[3][1] + .1, .56), .15, .55, (.5, -.8, .9))]; return r


def krtek_dira():
    d = presun(krtek(), posun(0, 0, .35)); return d


def svitek():
    r = {"krem": [kvadr((0, 0, 0), (1.7, .10, 1.9), .03), kapsle((-.98, -.10, 1.0), (.98, -.10, 1.0), .22), kapsle((-.98, -.10, -1.0), (.98, -.10, -1.0), .22)], "drevo": [kapsle((s * .9, -.1, z), (s * 1.18, -.1, z), .13) for s in (-1, 1) for z in (-1, 1)], "hneda": [kapsle((-.55, -.07, z), (e, -.07, z), .055) for z, e in ((.55, .55), (.25, .4), (-.05, .55))]}
    r["cervena"] = [kruh((.42, -.12, -.48), Y, .34, .16, .05, 28)] + [kvadr((.42 + s * .13, -.08, -.86), (.18, .08, .42), .03) for s in (-1, 1)]; r["zluta"] = [deska_v(hvezda_o(.19, .10, 5, (.42, -.48)), .1, -.22)]; return r


def metr():
    r = {"zluta": [kvadr((-.35, 0, 0), (1.7, .8, 1.7), .34)], "tmava": [kvadr((-.35, 0, -.02), (1.3, .92, 1.3), .30), kvadr((.42, 0, -.70), (.5, .5, .32), .06)], "kov": [kruh((-.35, -.44, 0), Y, .48, .14, .04, 32), kvadr((2.02, 0, -.86), (.12, .56, .5), .03)], "bila": [kvadr((1.25, 0, -.72), (1.6, .46, .10), .02), kvadr((1.25, -.23, -.72), (1.6, .05, .34), .01)]}
    r["cerna"] = [kvadr((.62 + .2 * i, -.265, -.62 if i % 2 else -.66), (.055, .04, .12 if i % 2 else .2), .005) for i in range(7)]; r["oranz"] = [kvadr((-.35, 0, .92), (.6, .4, .18), .06)]; return r


def helma(b="zluta", hreben=True):
    r = {b: [valec((0, 0, -.42), Z, [(1.10, 0), (1.12, .1), (1.08, .45), (.92, .85), (.62, 1.16), (.25, 1.32), (.02, 1.35)], 40), otoc([valec((0, 0, -.48), Z, [(1.30, 0), (1.36, .06), (1.30, .14), (1.05, .2)], 40)], Matrix.Translation((0, -.12, 0)) @ Matrix.Diagonal((1, 1.12, 1, 1)))[0]]}
    if hreben: r[b] += [obal([(x, 1.16 * math.cos(a), -.35 + 1.42 * math.sin(a)) for x in (e - .11, e + .11) for a in [math.pi * i / 16 for i in range(1, 16)]]) for e in (0,)] + [obal([(x + (.0 if a else 0), .98 * math.cos(a), -.35 + 1.22 * math.sin(a)) for x in (e - .09, e + .09) for a in [math.pi * i / 16 for i in range(1, 16)]]) for e in (-.45, .45)]
    r["krem"] = [valec((0, 0, -.60), Z, [(.98, 0), (1.0, .2)], 32)]; return r


def lampa(): return {"kov_t": [valec((0, -.90, .22), -Y, [(.40, 0), (.44, .12), (.44, .42), (.34, .46)], 28)], "jiskra": [kruh((0, -1.34, .22), Y, .34, .14, .04, 28)]}


def jerab():
    r = {"oranz": [], "tmava": [kvadr((-.35, 0, -1.55), (1.3, 1.0, .28), .06), kvadr((-1.18, 0, .98), (.5, .6, .62), .06)], "kov": [], "voda": [kvadr((-.28, -.30, .72), (.36, .16, .34), .04)], "zluta": [kvadr((-.35, 0, .72), (.72, .6, .62), .08)]}
    r["oranz"] += [tramek((x, y, -1.5), (x, y, .5), .13) for x in (-.6, -.1) for y in (-.25, .25)] + [tramek((-.6 + .5 * (i % 2), -.25, -1.4 + .46 * i), (-.1 - .5 * (i % 2), -.25, -.94 + .46 * i), .10) for i in range(4)]
    r["oranz"] += [tramek((-1.3, y, 1.18), (1.75, y, 1.18), .13, Z) for y in (-.18, .18)] + [tramek((-.35, 0, 1.0), (-.35, 0, 1.85), .15), tramek((-.35, 0, 1.8), (1.7, 0, 1.2), .09), tramek((-.35, 0, 1.8), (-1.25, 0, 1.2), .09)] + [tramek((.1 + .4 * i, 0, 1.18), (.3 + .4 * i, 0, 1.52 - .11 * i), .08) for i in range(3)]
    r["tmava"] += [tramek((1.25, 0, 1.1), (1.25, 0, .15), .07)]; r["kov"] += [trubka([(1.25, 0, .15), (1.38, 0, .02), (1.25, 0, -.12), (1.1, 0, -.02)], .06)[0], tramek((1.25, 0, -.05), (.75, 0, -.42), .05), tramek((1.25, 0, -.05), (1.75, 0, -.42), .05)]; r["drevo"] = [kvadr((1.25, 0, -.55), (1.5, .34, .30), .05)]; return r


def pilka(p, R, b="kov", n=12): return {b: [deska_v([(p[0] + q * math.cos(a), p[2] + q * math.sin(a)) for i in range(n) for q, a in ((R * .78, 2 * math.pi * i / n), (R, 2 * math.pi * (i + .15) / n), (R * .80, 2 * math.pi * (i + .72) / n))], .14, p[1])], "oranz": [kruh((p[0], p[1] - .08, p[2]), Y, R * .28, .14, .03, 20)]}


def dilna():
    d = domek("prkno", "cervena"); d.pop("voda"); d["drevo_t"] = [kvadr((0, -.87, -.58), (.95, .12, .82), .04)] + [kvadr((s * .98, -.87, -.4), (.16, .14, 1.25), .03) for s in (-1, 1)]; d["zlata"] = [koule((.32, -.96, -.6), .07)]; d["drevo"] = []; d["kamen"] = [kvadr((.80, .3, 1.05), (.46, .46, 1.1), .06), kvadr((.80, .3, 1.62), (.60, .60, .18), .05)]; d["bila"] = [koule((.86, .3, 1.98), .22), koule((1.10, .3, 2.22), .28)]
    return spoj(d, pilka((0, -1.02, .28), .46))


def darek():
    r = {"tyrkys": [kvadr((0, 0, -.35), (1.7, 1.7, 1.3), .08), kvadr((0, 0, .42), (1.92, 1.92, .42), .08)], "cervena": [kvadr((0, 0, -.35), (.42, 1.80, 1.34), .06), kvadr((0, 0, -.35), (1.80, .42, 1.34), .06), kvadr((0, 0, .42), (.44, 2.02, .50), .06), kvadr((0, 0, .42), (2.02, .44, .50), .06), koule((0, 0, .85), .24)]}
    for s in (-1, 1): r["cervena"] += trubka(hladce([(0, 0, .8), (s * .38, 0, 1.28), (s * .85, 0, 1.36), (s * .92, 0, 1.0), (s * .48, 0, .80), (0, 0, .8)]), .16) + [kapsle((0, -.1, .8), (s * .55, -.55, .68), .14, .12)]
    return r


def fotak():
    r = {"tmava": [kvadr((0, 0, -.1), (2.3, .8, 1.35), .18)], "oranz": [kvadr((0, 0, -.12), (2.34, .84, .46), .06)], "kov": [kvadr((0, 0, .72), (.9, .6, .40), .10), valec((0, -.38, -.12), -Y, [(.62, 0), (.66, .06), (.66, .40), (.56, .48)], 36), kapsle((.80, 0, .55), (.80, 0, .72), .16)], "cerna": [kruh((0, -.88, -.12), Y, .48, .08, .02, 32)], "modra": [koule((0, -.88, -.12), (.36, .14, .36))], "bila": [koule((-.12, -1.0, .02), (.10, .05, .10)), kvadr((-.74, -.42, .36), (.44, .12, .24), .04)]}
    return r


def pytel_minci():
    r = {"latka": [valec((0, 0, -1.1), Z, [(.70, 0), (1.0, .12), (1.18, .55), (1.08, 1.05), (.70, 1.52), (.38, 1.78), (.42, 1.92), (.66, 2.22), (.60, 2.28)], 32)] + [koule((.55 * math.cos(a), .55 * math.sin(a), 1.08), (.2, .2, .17)) for a in [2 * math.pi * i / 7 for i in range(7)]], "cervena": [prsten((0, 0, .72), Z, .40, .12, 28), kapsle((.1, -.42, .70), (.32, -.55, .32), .09), kapsle((-.05, -.42, .70), (-.15, -.60, .30), .09)]}
    return spoj(r, presun(mince(), posun(0, -1.10, -.18, .52, 0, 0, -6)))


def dron():
    r = {"zluta": [koule((0, 0, 0), (.95, .80, .72))], "tmava": [prsten((0, 0, -.05), Z, .88, .10, 36)] + [tramek((s * .7, 0, .2), (s * 1.15, 0, .55), .18) for s in (-1, 1)] + [valec((s * 1.15, 0, .45), Z, [(.16, 0), (.16, .34)], 18) for s in (-1, 1)] + [trubka([(s * .25, 0, -.6), (s * .62, 0, -.95), (s * .55, 0, -1.35)], .10)[0] for s in (-1, 1)], "kov": [kvadr((s * 1.15, 0, .84), (1.15, .30, .12), .04) for s in (-1, 1)] + [koule((s * 1.15, 0, .88), .15) for s in (-1, 1)] + [prsten((0, -.70, .05), Y, .40, .10, 30)], "voda": [koule((0, -.66, .05), (.38, .20, .38))], "bila": [koule((-.13, -.86, .18), (.10, .05, .10))], "cihla": [kvadr((0, 0, -1.42), (1.12, .6, .50), .07)]}
    r["cerna"] = [koule((.02, -.84, .02), (.16, .06, .18))]; return r


def ohnostroj(b1, b2, n=10, R=1.0):
    r = {b1: [], b2: []}
    for i in range(n): a = 2 * math.pi * i / n; c, s = math.cos(a), math.sin(a); r[b1].append(kapsle((.35 * c, 0, .35 * s), (.74 * R * c, 0, .74 * R * s), .08, .12)); r[b2].append(koule((R * c, 0, R * s), .13))
    r["bila"] = [koule((0, 0, 0), .20)]; return r


def teniska(b="cervena"):
    """Bezecka bota, spicka k -x."""
    ob = lambda p: [([(q[0], q[1], max(q[2], -.42)) for q in koule(*a)[0]], koule(*a)[1]) for a in p]; r = {b: ob([((-.62, 0, -.42), (.66, .48, .55)), ((.05, 0, -.42), (.78, .48, .82)), ((.55, 0, -.32), (.55, .46, 1.0))])}
    r["bila"] = [obal([(x + rx * math.cos(a), ry * math.sin(a), z) for x, rx, ry in ((-.72, .66, .54), (.55, .60, .50)) for a in [2 * math.pi * i / 20 for i in range(20)] for z in (-.72, -.42)]), prsten((.55, 0, .52), Z, .36, .12, 24)] + [kapsle((-.38 + .20 * i, -.30, .10 + .15 * i), (-.38 + .20 * i, .30, .10 + .15 * i), .06) for i in range(3)] + [tram((.10, -.49, -.25), (.62, -.49, .20), .16, .10, Y)]
    r["tmava"] = [obal([(x + rx * math.cos(a), ry * math.sin(a), z) for x, rx, ry in ((-.68, .60, .50), (.55, .56, .46)) for a in [2 * math.pi * i / 20 for i in range(20)] for z in (-.84, -.70)])]; return r


def panak(b="oranz", nohy="modra", nahoru=1.05, hel=True):
    r = {"kuze": [kvadr((0, 0, .78), (.72, .66, .66), .16)], b: [kvadr((0, 0, -.02), (1.0, .58, .92), .10)], nohy: [kvadr((s * .26, 0, -.86), (.46, .54, .80), .08) for s in (-1, 1)], "cerna": [koule((s * .16, -.34, .84), (.065, .04, .11)) for s in (-1, 1)] + trubka([(.17 * math.cos(t), -.34, .66 + .08 * math.sin(t)) for t in [math.pi + math.pi * i / 10 for i in range(11)]], .04, 10, True)}
    for s in (-1, 1):
        a, c = ((s * .66, 0, .28), (s * .86, 0, nahoru)) if nahoru else ((s * .68, 0, .28), (s * .8, 0, -.4)); r[b].append(kapsle(a, tuple((v(*a) + v(*c)) / 2), .21, .20)); r["kuze"] += [kapsle(tuple((v(*a) + v(*c)) / 2), c, .19, .20)]
    return spoj(r, presun({k: q for k, q in helma("zluta").items() if k != "krem"}, posun(0, 0, 1.22, .46))) if hel else r


def raketa():
    """Raketa podel x, spicka k +x."""
    r = {"bila": [valec((-1.0, 0, 0), X, [(.36, 0), (.46, .12), (.48, 1.2), (.42, 1.6)], 28)], "cervena": [valec((.55, 0, 0), X, [(.44, 0), (.34, .4), (.02, .85)], 28)] + [deska_v([(-1.15, s * .30), (-1.35, s * .95), (-.75, s * .85), (-.35, s * .35)], .14) for s in (-1, 1)] + [kvadr((-.8, -.55, 0), (.7, .5, .12), .04)], "tmava": [valec((-1.25, 0, 0), X, [(.40, 0), (.30, .28)], 24)], "voda": [koule((.1, -.42, 0), (.2, .1, .2))]}
    f = {k: otoc(s, Matrix.Translation((-1.95, 0, 0)) @ Matrix.Rotation(rad(-90), 4, "Y") @ Matrix.Diagonal((.7, 1.6, .85, 1))) for k, s in plamen().items()}; return spoj(r, f)


def pruzina(R=.72, z=2.0, zavitu=4):
    n = 28 * zavitu; return {"kov": trubka([(R * math.cos(2 * math.pi * i / 28), R * math.sin(2 * math.pi * i / 28), z * i / n) for i in range(n + 1)], .13, 12), "oranz": [valec((0, 0, -.22), Z, [(.92, 0), (.96, .06), (.96, .20), (.9, .24)], 32), valec((0, 0, z), Z, [(.92, 0), (.96, .06), (.96, .18), (.9, .22)], 32)]}


def klokan():
    """Klokan z boku, kouka doprava."""
    r = {"klokan": [koule((-.10, 0, -.15), (.62, .50, .72)), koule((.18, 0, .45), (.38, .36, .52)), koule((.55, 0, 1.08), (.40, .30, .30)), koule((.88, 0, .98), (.28, .20, .18))]}
    r["klokan"] += [otoc([koule((0, 0, 0), (.13, .09, .42))], posun(.30 + .10 * s, s * .16, 1.55, 1, -14 - 8 * s))[0] for s in (-1, 1)] + [trubka([(-.45, 0, -.50), (-.95, 0, -.80), (-1.45, 0, -.70), (-1.85, 0, -.30)], [.30, .23, .16, .09])[0], koule((-1.85, 0, -.30), .09)]
    for y in (-.38, .34): r["klokan"] += [otoc([koule((0, 0, 0), (.50, .24, .34))], posun(.02, y, -.55, 1, 25))[0], kapsle((-.25, y, -.72), (-.02, y, -1.18), .15, .13), kapsle((-.05, y, -1.22), (.70, y, -1.38), .14, .12)]
    r["klokan"] += trubka([(.42, -.30, .48), (.78, -.34, .30), (1.02, -.32, .48)], [.12, .10, .10], kulate=True); r["krem"] = [koule((.18, -.18, -.02), (.42, .36, .55))]; r["ruzova"] = [otoc([koule((0, 0, 0), (.06, .05, .28))], posun(.21, -.24, 1.55, 1, -6))[0]]; r["cerna"] = [koule((.62, -.27, 1.18), (.08, .05, .10)), koule((1.12, 0, 1.03), (.09, .10, .08))]; return r


def padak():
    r = {"oranz": [], "krem": []}
    for i in range(8):
        a0, a1 = 2 * math.pi * i / 8, 2 * math.pi * (i + 1) / 8; S = [(math.sin(t), math.cos(t)) for t in [rad(5 + 85 * j / 8) for j in range(9)]]
        ven = [[v(1.7 * p * q * math.cos(a), 1.7 * p * q * math.sin(a), 1.25 * z) for a in [a0 + (a1 - a0) * k / 6 for k in range(7)] for q in [1 + .05 * math.sin(math.pi * ((a - a0) / (a1 - a0)))]] for p, z in S]; bod = [tuple(x) for r_ in ven for x in r_] + [tuple(x * .90) for r_ in ven for x in r_]
        N, M_ = 9, 7; F = []; idx = lambda k, j, m: k * N * M_ + j * M_ + m
        for j in range(N - 1):
            for m in range(M_ - 1): F += [(idx(0, j, m), idx(0, j, m + 1), idx(0, j + 1, m + 1), idx(0, j + 1, m)), (idx(1, j, m), idx(1, j + 1, m), idx(1, j + 1, m + 1), idx(1, j, m + 1))]
            for m in (0, M_ - 1): q = (idx(0, j, m), idx(0, j + 1, m), idx(1, j + 1, m), idx(1, j, m)); F.append(q if m == 0 else q[::-1])
        for j in (0, N - 1):
            for m in range(M_ - 1): q = (idx(0, j, m + 1), idx(0, j, m), idx(1, j, m), idx(1, j, m + 1)); F.append(q if j == 0 else q[::-1])
        r["oranz" if i % 2 else "krem"].append((bod, F))
    r["provaz"] = [kapsle((1.62 * math.cos(a), 1.62 * math.sin(a), .05), (.45 * math.cos(a), .45 * math.sin(a), -1.35), .045) for a in [2 * math.pi * i / 8 for i in range(8)]]; r["oranz"].append(koule((0, 0, 1.27), .16)); return r


def mesic():
    n = 26; o = [(1.2 * math.cos(a), 1.2 * math.sin(a)) for a in [rad(55 + 250 * i / n) for i in range(n + 1)]]; x0, z0, x1, z1 = *o[-1], *o[0]; c = .62; R = math.hypot(x0 - c, z0); a0 = math.atan2(z0, x0 - c); a0 += 2 * math.pi if a0 < 0 else 0; a1 = math.atan2(z1, x1 - c); o += [(c + R * math.cos(a0 + (a1 - a0) * i / 18), R * math.sin(a0 + (a1 - a0) * i / 18)) for i in range(1, 18)]
    return {"zluta": [deska_v(o, .6, 0, .16)], "zlata": [kruh((x, -.30, z), Y, q, .10, .03, 20) for x, z, q in ((-.88, .15, .15), (-.62, -.62, .19), (-.55, .75, .12))]}


def mesicni_bota():
    r = {"bila": [valec((.28, 0, 0), Z, [(.52, 0), (.58, .3), (.58, 1.05)], 28), koule((-.38, 0, -.02), (.78, .54, .52)), koule((.25, 0, .05), (.60, .56, .50))] + [prsten((.28, 0, .45 + .28 * i), Z, .56, .13, 30) for i in range(3)]}
    r["modra"] = [prsten((.28, 0, 1.22), Z, .52, .16, 30)]; r["kov_t"] = [kvadr((-.12, 0, -.48), (1.95, 1.12, .30), .12)]; r["oranz"] = [kvadr((-.42, 0, .34), (.36, .92, .30), .10)]; return r


def visacka():
    o = [(-1.05, -.72), (.75, -.72), (1.45, 0), (.75, .72), (-1.05, .72)]; M = Matrix.Rotation(rad(0), 4, "Y"); r = {"zelena": [deska_v(o, .34, 0, .10)], "bila": [prsten((.92, -.18, 0), Y, .20, .07, 24)], "cerna": [kruh((.92, -.14, 0), Y, .16, .12, .02, 20)], "provaz": trubka(hladce([(.92, -.25, 0), (1.3, -.45, .35), (1.75, -.2, .55), (1.95, 0, .25), (1.7, .1, -.05), (1.3, .25, -.02), (.98, .25, 0)]), .085)}
    return spoj(r, presun(mince(), posun(-.28, -.24, 0, .56)))


def nasypka():
    r = {"oranz": [valec((0, 0, -.55), Z, [(.46, 0), (1.22, 1.05)], 32)], "kov": [prsten((0, 0, .52), Z, 1.26, .17, 40), prsten((0, 0, -.55), Z, .50, .14, 32), valec((0, 0, -1.35), Z, [(.40, 0), (.44, .06), (.44, .8)], 28)], "tmava": [tramek((.52 * math.cos(a), .52 * math.sin(a), -.50), (1.24 * math.cos(a), 1.24 * math.sin(a), .46), .11, Z) for a in [2 * math.pi * (i + .5) / 8 for i in range(8)]], "hlina": kopec((0, 0, .48), 1.10, 1.10, .55, 4, 10) + [hruda(p, s, i) for i, (p, s) in enumerate((((.05, -.1, 1.35), .46), ((-.42, -.2, 1.62), .32), ((.42, 0, 1.78), .38), ((-.02, .1, 2.12), .30)))]}
    return r


def cylindr(): return {"cerna": [valec((0, 0, 0), Z, [(.72, 0), (.70, .5), (.80, 1.25), (.76, 1.32)], 36), valec((0, 0, -.06), Z, [(1.22, .04), (1.28, .08), (1.22, .18), (.70, .16)], 40), prsten((0, 0, .05), Z, 1.22, .07, 40)], "cervena": [valec((0, 0, .12), Z, [(.76, 0), (.755, .26)], 36)], "zlata": [kvadr((0, -.76, .25), (.30, .10, .28), .04)]}


def diamant():
    n = 8; R = lambda r, z, f=0: [(r * math.cos(2 * math.pi * (i + f) / n), r * math.sin(2 * math.pi * (i + f) / n), z) for i in range(n)]
    A, B, D = R(.72, .72, .5), R(1.25, .28), R(1.22, .14); V_ = A + B + D + [(0, 0, -1.25)]; F = [tuple(range(n))]
    for i in range(n): j = (i + 1) % n; F += [(i, n + i, n + j), (i, n + j, j), (n + i, 2 * n + i, 2 * n + j, n + j), (2 * n + i, 3 * n, 2 * n + j)]
    for i in range(n): F[1 + 4 * i], F[2 + 4 * i] = (i, n + i, n + (i + 1) % n), (i, n + (i + 1) % n, (i + 1) % n)
    return {"diamant": [(V_, F)]}


def prasatko():
    """Cumak k -x."""
    r = {"prase": [koule((0, 0, 0), (1.15, .88, .90)), koule((-.72, 0, .12), (.62, .62, .60))] + [kapsle((x, y, -.55), (x, y, -.98), .24, .22) for x in (-.55, .55) for y in (-.42, .42)] + [krystal((-.70, s * .42, .52), .26, .52, (-.2, s * .5, 1), 12) for s in (-1, 1)] + trubka([(1.1, 0, .2), (1.38, 0, .35), (1.45, -.12, .12), (1.62, 0, .28)], .075, kulate=True)}
    r["ruzova"] = [valec((-1.18, 0, .05), -X, [(.32, 0), (.35, .06), (.34, .24), (.28, .28)], 26)]; r["cerna"] = [koule((-1.47, s * .12, .06), (.04, .055, .10)) for s in (-1, 1)] + [koule((-1.10, s * .42, .36), (.09, .08, .13)) for s in (-1, 1)] + [kvadr((.12, 0, .88), (.72, .16, .10), .03)]; return r


def zila():
    """Skalni stena s dutinou plnou zlata a drahokamu."""
    r = {"skala_t": [skala((1.18 * math.cos(a), 0, 1.0 * math.sin(a)), (.52, .62, .50), i + 3, 18) for i, a in enumerate([2 * math.pi * k / 11 for k in range(11)])], "cerna": [kruh((0, .30, 0), Y, 1.1, .3, .03, 30)]}
    r["zlata"] = [skala((x, -.10, z), (q * 1.25, q * 1.1, q * 1.15), i + 1, 14) for i, (x, z, q) in enumerate(((-.55, -.42, .34), (.05, -.62, .36), (.62, -.40, .32), (-.10, .02, .36), (-.68, .22, .28), (.35, .62, .28), (-.98, -.88, .22), (1.15, .62, .24), (-1.05, .85, .20)))]
    r["voda"] = [krystal((.52, -.25, .12), .24, .80, (.35, -.9, .7)), krystal((-.38, -.2, .48), .19, .62, (-.4, -.8, .8))]; r["cervena"] = [krystal((-.28, -.42, -.28), .18, .55, (-.2, -1, .4)), krystal((1.22, -.4, -.35), .17, .5, (.5, -.9, .3))]; r["zelena"] = [krystal((.36, -.42, -.32), .16, .5, (.4, -1, .3)), krystal((-1.25, -.4, .05), .16, .5, (-.5, -.9, .4))]; return r


def zlata_ruka(s, predni):
    """Ruka z leve (s=-1) nebo prave strany k podani; obe vrstvy maji spolecny pocatek uprostred stisku."""
    b = "zlata" if predni else (255, 168, 24); d = {b: [kapsle((s * 1.3, 0, -.30), (s * .70, 0, -.06), .36, .38), kvadr((s * .34, 0, 0), (1.0, .55, 1.02), .24)], ("modra" if predni else "cervena"): [kapsle((s * 1.62, 0, -.42), (s * 1.42, 0, -.34), .50, .50)], "bila": [prsten((s * 1.16, 0, -.24), (-s, 0, .40), .42, .15, 28)]}
    if predni: d[b] += [kapsle((-.20, -.24, .36 - .25 * i), ((.66, .76, .72, .58)[i], -.26, .27 - .25 * i), .15, .14) for i in range(4)] + [kapsle((-.42, -.10, .42), (.12, -.14, .78), .19, .16)]
    else: d[b] += [kapsle((.50, .05, .42), (.02, .05, .66), .18, .15)] + [kapsle((.0, 0, -.42), (-.42, 0, -.62), .16, .14)]
    return d


def plechovka():
    r = {"zelena": [valec((0, 0, -1.15), Z, [(.66, 0), (.80, .16), (.80, 2.02), (.66, 2.2)], 40)], "kov": [valec((0, 0, -1.25), Z, [(.58, 0), (.66, .06), (.66, .16)], 36), prsten((0, 0, 1.08), Z, .62, .08, 36), kruh((0, 0, 1.06), Z, .6, .06, .01, 32), kvadr((.05, -.15, 1.16), (.24, .44, .07), .03)], "tmava": [koule((0, .22, 1.10), (.2, .16, .03))], "bila": [prsten((0, 0, z), Z, .79, .05, 40) for z in (-.88, .78)]}
    return spoj(r, {"zluta": [deska_v([(x * .60, z * .62 - .05) for x, z in BLESK_O], .30, -.82, .05)]})


def paprika(): return {"cervena": trubka([(-.85, 0, .85), (-.55, 0, .55), (-.15, 0, .05), (.28, 0, -.40), (.80, 0, -.70), (1.30, 0, -.72), (1.62, 0, -.55)], [.36, .47, .48, .42, .31, .18, .05], 26), "zelena": [koule((-.86, 0, .86), (.40, .40, .30)), *trubka([(-.90, 0, 1.0), (-1.05, 0, 1.28), (-1.35, 0, 1.45)], [.13, .11, .13], kulate=True)]}


def hodiny_pisek():
    r = {"drevo": [valec((0, 0, z), Z, [(.92, 0), (.98, .06), (.98, .22), (.92, .28)], 36) for z in (-1.35, 1.07)] + [kapsle((.82 * math.cos(a), .82 * math.sin(a), -1.2), (.82 * math.cos(a), .82 * math.sin(a), 1.2), .09) for a in (rad(35), rad(145), rad(270 - 62), rad(270 + 62))], "sklo": [valec((0, 0, -1.1), Z, [(.62, 0), (.70, .3), (.55, .72), (.13, 1.06), (.13, 1.14), (.55, 1.48), (.70, 1.9), (.62, 2.2)], 32)]}
    r["zluta"] = [valec((0, 0, -1.05), Z, [(.73, 0), (.75, .28), (.60, .58), (.15, .85)], 32), valec((0, 0, .06), Z, [(.17, 0), (.56, .36), (.66, .55), (.62, .58)], 32)]; return r


def vir(b="fialova", b2="ruzova"):
    f = lambda a0: trubka([(q * math.cos(a), .25, q * math.sin(a)) for i in range(40) for a in [a0 + 3.9 * i / 39] for q in [.35 + 1.05 * i / 39]], [.10 + .17 * math.sin(math.pi * min(1, i / 39) ** .8) for i in range(40)], 14, True)
    return {b: f(0) + f(2 * math.pi / 3 * 2), b2: f(2 * math.pi / 3)}


def ctyrlistek():
    r = {"zelena": [], "list": trubka([(.02, .05, -.1), (.12, .1, -.75), (.42, .1, -1.35)], [.09, .10, .13], kulate=True)}
    o = [(16 * math.sin(t) ** 3 / 24, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 24 + .74) for t in [2 * math.pi * i / 36 + .001 for i in range(36)]]
    for k in range(4): M = Matrix.Rotation(rad(45 + 90 * k), 4, "Y"); r["zelena"] += otoc([deska_v(o, .34, 0, .10)], M); r["list"] += otoc([kapsle((0, -.17, .25), (0, -.17, .85), .045)], M)
    return r


def zeme():
    """Kus zeme prasklý napul, ve skvire zari."""
    P = [(.10, -1.05), (-.22, -.62), (.20, -.22), (-.18, .22), (.24, .62), (-.05, 1.05)]; r = {"trava": [], "hlina": [], "zar": [kvadr((0, 0, -.22), (.95, 2.0, .46), .04)], "jiskra": [kvadr((0, 0, -.02), (.42, 1.96, .10), .03)]}
    for s in (-1, 1):
        kraj = [(s * 1.45, 1.05), (s * 1.45, -1.05)]; o = [(x + s * (.20 + .10 * (i % 2)), y) for i, (x, y) in enumerate(P)] + kraj; o = o if s < 0 else o[::-1]
        for k, (z, t) in {"trava": (.12, .24), "hlina": (-.42, .86)}.items(): r[k] += otoc([deska(o, t, .05, lambda a, b, u, z=z: v(a, b, z + u))], Matrix.Rotation(rad(s * 7), 4, "Y") @ Matrix.Translation((0, 0, .08)))
    r["kamen"] = [skala((-1.0, -.5, .38), (.24, .24, .2), 2, 12), skala((1.05, .35, .40), (.30, .28, .24), 5, 12)]; return r


def duha():
    r = {}
    for i, b in enumerate(("cervena", "oranz", "zluta", "zelena", "modra", "fialova")):
        R = 1.5 - .165 * i; r[b] = [potah([[v((R + dq) * math.cos(a), y, (R + dq) * math.sin(a)) for dq, y in ((-.09, -.22), (.09, -.22), (.09, .22), (-.09, .22))] for a in [math.pi * k / 40 for k in range(41)]])]
    return r


def mrak(x, z, s=1.0): return {"bila": [koule((x + a * s, y * s, z + b * s), q * s) for a, y, b, q in ((0, -.1, .10, .46), (-.42, 0, -.06, .33), (.42, 0, -.08, .34), (-.16, -.25, -.12, .32), (.2, -.25, -.12, .33))]}


def kolecko_bez(naklad=None, bez=()):
    d = model("kolecko/kolecko.glb", bez=bez, barvy={"akcent": "oranz", "_kov": "kov", "drevo": "drevo", "tmava": "tmava", "mosaz": "zlata", "kolo": "tmava"}); return spoj(d, naklad or {})


def cihly_v_kolecku():
    d = {"cihla": [], "cihla_t": []}; g = np.random.default_rng(2)
    for j in range(3):
        for i in range(3 - j):
            for k in range(3): d["cihla_t" if (i + k + j) % 3 == 0 else "cihla"].append(kvadr(((k - 1) * .82, (i - (2 - j) / 2) * .95, 2.35 + j * .50), (.76, .88, .46), .07, osy=np.array(Matrix.Rotation(g.uniform(-.08, .08), 3, "Z"))))
    return d


def obri_kola():
    d = {"tmava": [], "oranz": [], "kov": []}
    for x in (-1.75, 1.75):
        for y in (1.55, -1.75):
            d["tmava"] += [valec((x - .52, y, 1.25), X, [(1.05, 0), (1.32, .16), (1.32, .88), (1.05, 1.04)], 32)] + [kvadr((x, y + 1.33 * math.cos(a), 1.25 + 1.33 * math.sin(a)), (1.0, .26, .26), .06, osy=np.array(Matrix.Rotation(a, 3, "X"))) for a in [2 * math.pi * i / 14 for i in range(14)]]
            d["oranz"] += [valec((x - .56, y, 1.25), X, [(.62, 0), (.62, 1.12)], 26)]; d["kov"] += [valec((x - .62, y, 1.25), X, [(.26, 0), (.26, 1.24)], 16)]
    d["kov"] += [kapsle((-1.75, y, 1.25), (1.75, y, 1.25), .16) for y in (1.55, -1.75)]; return d


def stena():
    d = {"cihla": [], "cihla_t": [], "malta": []}
    for j, n in enumerate((3, 3, 2)):
        for i in range(n): d["cihla_t" if (i * 2 + j) % 3 == 0 else "cihla"].append(kvadr(((i - 1) * 1.02 + (.26 if j % 2 else -.26) * .5, 0, j * .52), (.96, .6, .46), .08))
    d["malta"] = [kvadr((0, 0, .42), (2.9, .46, .95), .05)]; return d


def hvezdicky(body, b="jiskra"): return {b: [deska_v([(x + q * math.cos(rad(90 + 45 * i)), z + q * math.sin(rad(90 + 45 * i))) for i in range(8) for q in [R if i % 2 == 0 else R * .30]], .12, 0, .02) for x, z, R in body]}


# ------------------------------------------------------------------ ikony: id -> vrstvy zezadu dopredu (dily, natoceni, umisteni)
# natoceni: yaw kolem svisle osy, el naklon k divakovi, roll v rovine obrazu; misto = (stred x, stred y odshora, nejvetsi rozmer) v px z 256
CELE = (128, 128, 226)


def V(dily, yaw=0, el=20, roll=0, misto=CELE, mekkost=8, obrys=6, ostre=False): return dict(dily=dily, yaw=yaw, el=el, roll=roll, misto=misto, mekkost=mekkost, obrys=obrys, ostre=ostre)
def lopata(kov="kov", s=1.12): return nastroj("lopata", .60, s, kov=kov)
def mala(d, x, y, s, yaw=-20, el=12, roll=0): return V(d, yaw, el, roll, (x, y, s), 6, 5)


IKONY = {
    "start": lambda: [V({k: q for k, q in zip(("prkno", "drevo"), kostra().values())}, -24, 14, 0, (128, 104, 200)), V(lopata(), 28, 8, 218, (100, 158, 166)), V(nastroj("kladivo", .95, 1.3, 90), -28, 14, -42, (168, 172, 134))],
    "coins": lambda: [V(spoj(sloupek(5, .75, .6, 1), sloupek(3, -.75, .5, 2), presun(mince(), posun(-.05, -.95, .92, .98, -8, 0, -14))), -14, 24, 0)],
    "branch_dig": lambda: [V(lopata(), 26, 8, 196, (134, 108, 194)), V({"hlina": kopec((0, 0, 0), 1.3, 1.0, .72, 6, 13)}, 0, 18, 0, (128, 188, 218))],
    "branch_build": lambda: [V(stena(), -22, 18, 0, (128, 164, 222)), V(nastroj("zednicka_lzice", .95, 1.12), 24, -28, 214, (150, 80, 138))],
    "branch_carry": lambda: [V(prkna(3.6, 2, 3), -10, 22, 0, (128, 92, 226)), V(spoj(ruka_drzi(-.95, 1), ruka_drzi(.95, -1)), -4, 14, 0, (126, 152, 168))],
    "branch_money": lambda: [V(truhla(), -26, 22, 0)],
    "branch_wild": lambda: [V(hvezda("fialova"), -20, 10, -6, (126, 126, 216)), mala(blesk(), 206, 70, 92, -20, 8, 14), mala(blesk(), 48, 186, 92, -20, 8, 8), mala(blesk(), 206, 204, 74, -20, 8, -8)],
    "shovel": lambda: [V(lopata(), 28, 8, 218)],
    "copper_shovel": lambda: [V(lopata("med", 1.2), 28, 8, 218), mala(hvezdicky([(0, 0, 1)]), 52, 62, 58, 0, 0), mala(hvezdicky([(0, 0, 1)]), 206, 190, 44, 0, 0)],
    "fire_shovel": lambda: [V(plamen(), -10, 8, 0, (102, 134, 224)), V(lopata("zar", 1.15), 28, 8, 214, (142, 128, 214))],
    "diamond_shovel": lambda: [V(lopata("diamant", 1.45), 28, 8, 218), mala(hvezdicky([(0, 0, 1)], "bila"), 50, 56, 66, 0, 0), mala(hvezdicky([(0, 0, 1)], "bila"), 212, 178, 54, 0, 0), mala(hvezdicky([(0, 0, 1)], "bila"), 172, 226, 40, 0, 0)],
    "work_glove": lambda: [V(pasy(0, 0, (1.0, 1.35, .9)), 0, 0, 0, (56, 140, 84), 4, 5), V(rukavice(), -18, 10, 12, (146, 128, 226))],
    "strong_arm": lambda: [V(paze(), 0, 8, 0)],
    "bag": lambda: [V(vak(), -22, 24, -4)],
    "giant_backpack": lambda: [V(velky_batoh(), -26, 18, 0)],
    "pickaxe": lambda: [V(nastroj("krumpac", .72, 1.15, 90), -24, 14, 34)],
    "rock_crusher": lambda: [V(skala_puky(), 0, 16, 0, (128, 176, 224), 3), V(nastroj("krumpac", .62, 1.25, 90), -24, 14, -112, (144, 108, 160)), mala({"kamen": [skala((0, 0, 0), (1, 1, .9), 4, 14)]}, 46, 96, 38), mala({"kamen": [skala((0, 0, 0), (1, 1, .9), 5, 14)]}, 84, 134, 28), mala({"kamen": [skala((0, 0, 0), (1, 1, .9), 6, 14)]}, 34, 52, 26)],
    "ore_rock": lambda: [V(ruda(), 0, 14, 0, mekkost=3)],
    "mole": lambda: [V({"hlina": [prsten((0, 0, 0), Z, 1.2, .28, 40)], "cerna": [kruh((0, 0, 0), Z, 1.1, .1, .02, 32)]}, 0, 24, 0, (128, 184, 196)), V(krtek_dira(), -20, 10, 0, (128, 110, 196)), V({"hlina": [hruda((1.35 * math.cos(a), 1.0 * math.sin(a), .1), .62, i) for i, a in enumerate([math.pi + math.pi * k / 7 for k in range(8)])] + [obal([(1.35 * math.cos(a) * q, 1.0 * math.sin(a), z) for a in [math.pi + math.pi * k / 12 for k in range(13)] for q in (1, 1.06) for z in (-.3, .12)])]}, 0, 24, 0, (128, 206, 222))],
    "trowel": lambda: [V(spoj(cihla((0, 0, 0), (2.0, 1.0, .72)), {"malta": [kvadr((0, 0, .42), (1.7, .84, .22), .1)] + [koule((-.5, -.42, .34), (.22, .12, .2)), koule((.35, -.44, .32), (.18, .12, .24))]}), -26, 24, 0, (122, 184, 200)), V(nastroj("zednicka_lzice", .95, 1.12), 24, -28, 212, (142, 92, 170))],
    "contract": lambda: [V(svitek(), -16, 12, 8, (120, 122, 210)), V(spoj(sloupek(1), {}), 0, 30, 0, (196, 220, 92), 8, 5), V(presun(mince(), Matrix()), -16, 8, 0, (206, 172, 86), 8, 5)],
    "tape_measure": lambda: [V(metr(), -14, 18, 0)],
    "workbench": lambda: [V(model("rekvizity/stul.glb", Matrix.Diagonal((.72, 1, 1.15, 1)), bez=("lano",), barvy={"tmave": "drevo_t", "stredni": "hneda", "deska": "prkno", "kov_tmavy": "tmava", "kov": "kov", "akcent": "oranz", "drevo": "drevo"}), 206, 22, 0, mekkost=3)],
    "hard_hat": lambda: [V(helma(), -34, 16, -6)],
    "crane": lambda: [V(jerab(), -16, 10, 0, mekkost=3)],
    "saw": lambda: [V(spoj({"prkno": [kvadr((0, 0, 0), (3.0, .9, .34), .05)]}, {"rez": [kvadr((s * 1.5, 0, 0), (.05, .8, .24), .01) for s in (-1, 1)]}), -20, 24, 0, (128, 196, 222)), V(nastroj("pila", .92, 1.0, 90), -22, 12, 116, (128, 106, 212))],
    "hammer": lambda: [V(nastroj("kladivo", .88, 1.1, 90), -28, 16, -32)],
    "workshop": lambda: [V(dilna(), -28, 16, 0, mekkost=4)],
    "gift": lambda: [V(darek(), -30, 24, 0)],
    "camera": lambda: [V(fotak(), -22, 14, -6, (126, 146, 214)), mala({"bila": [deska_v(hvezda_o(1, .42, 8), .3)], "zluta": [deska_v(hvezda_o(.55, .26, 8), .3, -.1)]}, 66, 66, 100, 0, 0)],
    "money_sack": lambda: [V(pytel_minci(), -12, 14, 6, (118, 120, 214)), V(sloupek(2, seme=3), 0, 30, 0, (208, 206, 78), 8, 5), V(mince(), -18, 8, 10, (54, 212, 74), 8, 5), V(mince(), 20, 8, -10, (160, 220, 60), 8, 5)],
    "builder_drone": lambda: [V(dron(), -16, 14, 6)],
    "fireworks": lambda: [V(ohnostroj("cervena", "zluta"), 0, 0, 0, (78, 76, 134), 6, 5), V(ohnostroj("tyrkys", "fialova"), 0, 0, 12, (186, 88, 118), 6, 5), V(domek(), -24, 14, 0, (128, 184, 122), 5)],
    "bucket": lambda: [V(spoj(model("nastroje/kbelik.glb", barvy=NASTROJ), {"tyrkys": [kruh((0, 0, -.55), Z, .62, .14)], "bila": [prsten((.05, .05, -.485), Z, .34, .02, 28)]}), 35, 34, 0)],
    "plank_stack": lambda: [V(prkna(3.0, 4, 3), -34, 26, 0)],
    "sneakers": lambda: [V(pasy(0, 0, (.9, 1.3, 1.0)), 0, 0, 0, (218, 176, 58), 4, 5), V(teniska(), 14, 12, 10, (152, 90, 150)), V(teniska(), 14, 12, 10, (110, 160, 188))],
    "boots": lambda: [V(bota(), 26, 16, 0, (160, 104, 166)), V(bota(), 26, 16, 0, (104, 152, 180))],
    "super_strength": lambda: [V({"cervena": [deska_v([(-.5, .6), (.5, .6), (1.15, -1.25), (.5, -1.05), (0, -1.3), (-.5, -1.05), (-1.15, -1.25)], .2)]}, 0, 0, 0, (128, 190, 116)), V(panak("modra", "tmava", 1.75, False), -8, 6, 0, (128, 152, 182)), V(prkna(3.2, 3, 3), -14, 12, 0, (128, 52, 212))],
    "wheelbarrow": lambda: [V(kolecko_bez(cihly_v_kolecku()), 232, 24, 0, mekkost=3)],
    "rocket_wheelbarrow": lambda: [V(spoj(kolecko_bez(), presun(raketa(), Matrix.Translation((0, .1, 2.75)) @ Matrix.Rotation(rad(90), 4, "Z") @ Matrix.Diagonal((1.75, 1.75, 1.75, 1)))), 238, 20, 0, mekkost=3)],
    "monster_wheelbarrow": lambda: [V(spoj(presun(kolecko_bez(cihly_v_kolecku(), ("kolo",)), Matrix.Translation((0, -.1, .9))), obri_kola()), 226, 18, 0, mekkost=3)],
    "spring": lambda: [V(pruzina(), 0, 16, 0, (128, 180, 138)), V(teniska(), 16, 12, 6, (124, 72, 186))],
    "double_jump": lambda: [V({"bila": [prsten((0, 0, 0), Z, 1, .15, 48)]}, 0, 15, 0, (122, 216, 178), 6, 5), V({"bila": [prsten((0, 0, 0), Z, 1, .18, 48)]}, 0, 15, 0, (122, 184, 124), 6, 5), V(klokan(), 12, 8, -10, (132, 92, 170))],
    "supply_drop": lambda: [V(padak(), 10, -6, 0, (128, 92, 208), 4), V(model("rekvizity/bedna.glb", barvy={"tmave": "drevo_t", "stredni": "hneda", "drevo": "drevo"}), 208, 18, 0, (128, 196, 106), 4)],
    "moon_boots": lambda: [V(mesic(), -14, 8, -14, (112, 112, 206)), V(mesicni_bota(), 22, 14, 0, (186, 122, 124)), V(mesicni_bota(), 22, 14, 0, (146, 172, 138))],
    "price_tag": lambda: [V(visacka(), -16, 12, -42)],
    "funnel": lambda: [V(nasypka(), 0, 18, 0)],
    "crown": lambda: [V(koruna(), -14, 24, -8)],
    "dirt_tycoon": lambda: [V({"hlina": kopec((0, 0, 0), 1.3, 1.0, 1.0, 6, 10)}, 0, 18, 0, (128, 176, 222)), V(cylindr(), -14, 14, -8, (126, 76, 142))] + [V(mince(), y, 10, r, (a, b, s), 8, 5) for a, b, s, y, r in ((58, 208, 56, 24, -10), (122, 218, 50, 8, 6), (192, 206, 60, -14, 12), (164, 164, 44, -10, -8), (82, 160, 42, 20, 14))],
    "gem": lambda: [V(diamant(), 12, 20, -8, ostre=True), mala(hvezdicky([(0, 0, 1)], "bila"), 70, 56, 62, 0, 0), mala(hvezdicky([(0, 0, 1)], "bila"), 206, 178, 44, 0, 0)],
    "magnet": lambda: [V(magnet(), -24, 14, 0, (128, 98, 176)), mala({"hlina": [hruda((0, 0, 0), 1, 1)]}, 68, 214, 54), mala({"hlina": [hruda((0, 0, 0), 1, 5)]}, 190, 216, 58), mala({"hlina": [hruda((0, 0, 0), 1, 2)]}, 128, 222, 40), mala({"hlina": [hruda((0, 0, 0), 1, 7)]}, 126, 176, 28)],
    "golden_hammer": lambda: [V(nastroj("kladivo", .88, 1.1, 90, kov="zlata", drevo="zlata_t", akcent="zlata"), -28, 16, -32), mala(hvezdicky([(0, 0, 1)], "bila"), 52, 178, 64, 0, 0), mala(hvezdicky([(0, 0, 1)], "bila"), 216, 118, 46, 0, 0), mala(hvezdicky([(0, 0, 1)], "bila"), 94, 222, 38, 0, 0)],
    "piggy_bank": lambda: [V(mince(), -14, 8, 8, (150, 56, 92), 8, 5), V(prasatko(), 28, 14, 0, (128, 156, 224))],
    "mother_lode": lambda: [V(zila(), -8, 10, 0, mekkost=3)],
    "golden_handshake": lambda: [V(zlata_ruka(1, False), 0, 4, 0, ("j", 128, 124, 54)), V(zlata_ruka(-1, True), 0, 4, 0, ("j", 128, 124, 54))],
    "energy_drink": lambda: [V(plechovka(), 0, 20, 12)],
    "hot_pepper": lambda: [V(plamen(), -10, 8, 10, (196, 84, 112)), V(paprika(), -10, 12, 6, (122, 140, 218))],
    "helmet_lamp": lambda: [V({"zluta": [kapsle((q * math.cos(rad(u)), 0, q * math.sin(rad(u))), (w * math.cos(rad(u)), 0, w * math.sin(rad(u))), .055, .085) for u, q, w in ((180, .46, .62), (138, .48, .78), (222, .48, .78), (98, .50, .80), (262, .50, .80))]}, 0, 0, 0, ("j", 82, 142, 84), 4, 5), V(spoj(helma("cervena"), lampa()), -52, 12, -4, (146, 128, 188))],
    "time_warp": lambda: [V(vir(), 0, 0, 0), V(hodiny_pisek(), -16, 14, 10, (128, 128, 158))],
    "lucky_clover": lambda: [V(ctyrlistek(), -14, 10, 6, (122, 126, 222)), V(mince(), -16, 10, -8, (198, 200, 92), 8, 5)],
    "dynamite": lambda: [V(dynamit(), -18, 20, 10)],
    "team_spirit": lambda: [V(panak("modra", "tmava"), 8, 8, 6, (58, 122, 148)), V(panak("zelena", "tmava"), -8, 8, -6, (198, 122, 148)), V(panak("oranz", "modra"), 0, 8, 0, (128, 146, 190))],
    "earthquake": lambda: [V(zeme(), -18, 38, 0, mekkost=4)],
    "rainbow": lambda: [V(duha(), -10, 8, 0, (128, 112, 214)), V(mrak(0, 0), 0, 8, 0, (62, 178, 106)), V(mrak(0, 0), 0, 8, 0, (194, 178, 106))],
}

# ------------------------------------------------------------------ render


def scena():
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 28; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
    sc.render.film_transparent = True; sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = sc.render.resolution_y = STRANA * NAD; sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; b = w.node_tree.nodes["Background"]; b.inputs[0].default_value = (.80, .86, 1, 1); b.inputs[1].default_value = .62
    for smer, barva, sila, uhel in (((.55, .75, -1.0), (1, .90, .74), 2.7, .35), ((-.9, -.75, -.35), (.55, .80, 1), 1.7, .25)):      # hlavni zleva shora, studena hrana zprava zezadu
        l = bpy.data.lights.new("s", "SUN"); l.color, l.energy, l.angle = barva, sila, uhel; o = bpy.data.objects.new("s", l); o.rotation_euler = Vector(smer).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o)
    k = bpy.data.objects.new("k", bpy.data.cameras.new("k")); k.data.type = "ORTHO"; k.data.clip_end = 1000; k.rotation_euler = (rad(90), 0, 0); sc.collection.objects.link(k); sc.camera = k
    return sc, k


def material(klic):
    jm = str(klic); m = bpy.data.materials.get(jm)
    if m: return m
    m = bpy.data.materials.new(jm); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; rgb = C.get(klic, klic) if isinstance(klic, str) else klic
    b.inputs["Base Color"].default_value = (*[((c / 255 + .055) / 1.055) ** 2.4 for c in rgb], 1); b.inputs["Roughness"].default_value = LESK.get(klic, .34) if isinstance(klic, str) else .36
    if klic == "jiskra": b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value; b.inputs["Emission Strength"].default_value = .5
    return m


def vrstva_obraz(sc, kam, s, docasny, T_=None):
    """Postavi vrstvu, zmekci hrany (voxely + vyhlazeni), najde meze v obraze a vyrenderuje ji na sve misto."""
    M = Matrix.Rotation(rad(s["roll"]), 4, "Y") @ Matrix.Rotation(rad(s["el"]), 4, "X") @ Matrix.Rotation(rad(s["yaw"]), 4, "Z"); obs = []
    P = np.array([M @ Vector(p) for d in s["dily"].values() for q in d for p in q[0]]); roz = (P.max(0) - P.min(0)).max()
    for klic, sl in s["dily"].items():
        V_, F = [], []
        for a, b in sl: F += [tuple(i + len(V_) for i in f) for f in b]; V_ += a
        me = bpy.data.meshes.new("i"); me.from_pydata([tuple(p) for p in V_], [], F); me.transform(M); me.materials.append(material(klic)); o = bpy.data.objects.new("i", me); sc.collection.objects.link(o); obs.append(o)
        if s["ostre"]: continue
        r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = roz / 190; r.use_smooth_shade = True
        h = o.modifiers.new("h", "SMOOTH"); h.factor, h.iterations = .5, s["mekkost"]
    dg = bpy.context.evaluated_depsgraph_get(); lo, hi = v(9e9, 9e9), v(-9e9, -9e9)
    for o in obs:
        me = o.evaluated_get(dg).data; a = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", a); a = a.reshape(-1, 3)[:, (0, 2)]
        if len(a): lo, hi = np.minimum(lo, a.min(0)), np.maximum(hi, a.max(0))
    m = s["misto"]; cx, cy = m[1:3] if m[0] == "j" else m[:2]; na, st = (m[3], v(0, 0)) if m[0] == "j" else (m[2] / (hi - lo).max(), (lo + hi) / 2);
    if T_ is None:                            # jen meze vrstvy v px (x zleva, y shora) i s obrysem
        for o in obs: m = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(m)
        q = s["obrys"]; return cx + (lo[0] - st[0]) * na - q, cy - (hi[1] - st[1]) * na - q, cx + (hi[0] - st[0]) * na + q, cy - (lo[1] - st[1]) * na + q
    k, sx, sy = T_; cx, cy, na = 128 + (cx - sx) * k, 128 + (cy - sy) * k, na * k; kam.data.ortho_scale = STRANA / na; kam.location = (st[0] + (STRANA / 2 - cx) / na, -500, st[1] - (STRANA / 2 - cy) / na)
    sc.render.filepath = docasny; bpy.ops.render.render(write_still=True)
    for o in obs: m = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(m)
    im = bpy.data.images.load(docasny); n = STRANA * NAD; a = np.empty(n * n * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(n, n, 4)[::-1].astype(float)


def rozsir(a, r):
    """Roztazeni pruhlednosti o kruh polomeru r (kvuli obrysu), okraje zustanou hladke."""
    n = a.shape[0]; k = int(math.ceil(r)); P = np.pad(a, k); ven = a.copy()
    for dy in range(-k, k + 1):
        for dx in range(-k, k + 1):
            if dx * dx + dy * dy <= r * r and dx * dx + dy * dy > (r - 2.5) ** 2 or (dx % 4 == 0 and dy % 4 == 0 and dx * dx + dy * dy < r * r): np.maximum(ven, P[k + dy:k + dy + n, k + dx:k + dx + n], out=ven)
    return ven


def nakresli(jm, sc, kam):
    n = STRANA * NAD; A = np.zeros((n, n)); B = np.zeros((n, n, 3)); docasny = os.path.join(bpy.app.tempdir, "vrstva.png")
    vr = IKONY[jm](); m = np.array([vrstva_obraz(sc, kam, s, docasny) for s in vr]); a, b = m[:, :2].min(0), m[:, 2:].max(0); st = (a + b) / 2; k = (238 - 12) / ((b - a).max() - 12)      # cela ikona doprostred, okraj aspon 8 px
    for s in vr:
        o = vrstva_obraz(sc, kam, s, docasny, (k, st[0], st[1])); a = o[..., 3]; g = o[..., :3] @ np.array([.3, .59, .11]); o[..., :3] = np.clip((g[..., None] + (o[..., :3] - g[..., None]) * 1.14) * 1.05, 0, 1); ob = rozsir(a, s["obrys"] * NAD)
        c = o[..., :3] * a[..., None] + OBRYS * (ob * (1 - a))[..., None]; al = a + ob * (1 - a); B = c + B * (1 - al)[..., None]; A = al + A * (1 - al)
    zm = lambda q: q.reshape(STRANA, NAD, STRANA, NAD, -1).mean((1, 3)); a = zm(A)[..., 0]; b = zm(B); barva = np.where(a[..., None] > 1e-3, b / np.maximum(a, 1e-3)[..., None], OBRYS)
    a8 = np.round(a * 255).astype(np.uint8); rgb = np.round(np.clip(barva, 0, 1) * 255).astype(np.uint8); rgb[a8 == 0] = (60, 36, 22)      # pruhledne body maji barvu obrysu: zadne lemy
    uloz(os.path.join(VEN, jm + ".png"), np.dstack([rgb, a8]))


# ------------------------------------------------------------------ PNG bez uprav barev pod pruhlednosti


def uloz(cesta, a):
    h, w, k = a.shape; blok = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d)); radky = np.hstack([np.zeros((h, 1), np.uint8), a.reshape(h, w * k)]).tobytes()
    with open(cesta, "wb") as s: s.write(b"\x89PNG\r\n\x1a\n" + blok(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {4: 6, 3: 2}[k], 0, 0, 0)) + blok(b"IDAT", zlib.compress(radky, 9)) + blok(b"IEND", b""))


def nacti(cesta):
    with open(cesta, "rb") as s: d = s.read()
    i, data = 8, b""
    while i < len(d):
        n = struct.unpack(">I", d[i:i + 4])[0]; t = d[i + 4:i + 8]
        if t == b"IHDR": w, h = struct.unpack(">II", d[i + 8:i + 16])
        if t == b"IDAT": data += d[i + 8:i + 8 + n]
        i += 12 + n
    a = np.frombuffer(zlib.decompress(data), np.uint8).reshape(h, w * 4 + 1); assert not a[:, 0].any(); return a[:, 1:].reshape(h, w, 4)


def poradi():
    """Poradi podle seznam.json (kdyz uz je), jinak podle IKONY."""
    c = os.path.join(VEN, "seznam.json")
    if not os.path.exists(c): return list(IKONY)
    with open(c, encoding="utf-8") as s: d = json.load(s)
    d = d if isinstance(d, list) else d.get("ikony", d); return [q["id"] if isinstance(q, dict) else q for q in d]


def listy():
    ids = poradi(); mapa, spatne, L = {}, [], []; chybi = [j for j in ids if not os.path.exists(os.path.join(VEN, j + ".png"))]; ids = [j for j in ids if j not in chybi]
    for i, jm in enumerate(ids):
        a = nacti(os.path.join(VEN, jm + ".png")); n, s, r = i // 16, i % 4, i % 16 // 4
        if n == len(L): L.append(np.dstack([np.full((1024, 1024), q, np.uint8) for q in (60, 36, 22, 0)]))
        L[n][r * 256:r * 256 + 256, s * 256:s * 256 + 256] = a; mapa[jm] = [n + 1, s, r]; y, x = np.nonzero(a[..., 3]); okraj = min(y.min(), x.min(), 255 - y.max(), 255 - x.max())
        plne = max(y.max() - y.min(), x.max() - x.min()) + 1
        if okraj < 6 or a.shape != (256, 256, 4) or a[a[..., 3] == 0][:, :3].tolist() != [[60, 36, 22]] * int((a[..., 3] == 0).sum()): spatne.append((jm, okraj))
        print(f"  {jm:18} okraj {okraj} vyplni {plne / 256:.2f} plocha {(a[..., 3] > 128).mean():.2f} list {mapa[jm]}")
    for f in os.listdir(VEN):
        if f.startswith("list_") and f.endswith(".png"): os.remove(os.path.join(VEN, f))
    for i, a in enumerate(L): uloz(os.path.join(VEN, f"list_{i + 1}.png"), a)
    with open(os.path.join(VEN, "ikony.json"), "w", encoding="utf-8") as s: json.dump(mapa, s, indent=1)
    # nahled: kazda ikona 128 a 48 px na hnedem a na zelenem pozadi
    sl = 8; rd = math.ceil(len(ids) / sl); casti = []
    for poz in ((74, 48, 34), (98, 150, 66)):
        for px, kr in ((128, 144), (48, 60)):
            A = np.empty((rd * kr + 16, sl * 144 + 16, 3)); A[:] = poz
            for i, jm in enumerate(ids):
                a = nacti(os.path.join(VEN, jm + ".png")).astype(float); al = a[..., 3:] / 255; p = np.dstack([a[..., :3] * al, al]); m = 768 // px; p = p.repeat(3, 0).repeat(3, 1).reshape(px, m, px, m, 4).mean((1, 3))
                y, x = 8 + i // sl * kr, 8 + i % sl * kr; A[y:y + px, x:x + px] = p[..., :3] + A[y:y + px, x:x + px] * (1 - p[..., 3:])
            casti.append(A)
    uloz(os.path.join(VEN, "nahled.png"), np.clip(np.vstack(casti), 0, 255).round().astype(np.uint8)); print("ikon", len(ids), "listu", len(L), "CHYBI", chybi, "SPATNE", spatne); assert not spatne and not chybi


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    if a[0] == "kresli":
        os.makedirs(VEN, exist_ok=True); sc, kam = scena()
        for jm in (list(IKONY)[int(a[1].split("-")[0]):int(a[1].split("-")[1])] if len(a) > 1 and a[1][0].isdigit() else a[1].split(",") if len(a) > 1 else IKONY):
            import time; t = time.time(); nakresli(jm, sc, kam); print("IKONA", jm, round(time.time() - t, 1), "s", flush=True)
        print("HOTOVO kresli")
    if a[0] == "listy" or a[-1] == "listy": listy()
    if a[0] == "kontakt":                     # pracovni prehled: kontakt cil.png id,id,...  (pozadi pul hnede, pul zelene, dole 48 px)
        ids = a[2].split(",") if not a[2][0].isdigit() else list(IKONY)[int(a[2].split("-")[0]):int(a[2].split("-")[1])]; sl = 5; rd = math.ceil(len(ids) / sl); A = np.empty((rd * 256, sl * 256, 3)); A[:] = (98, 150, 66); A[:, ::1][:, 0:512] = (74, 48, 34); B = np.empty((56, sl * 256, 3)); B[:] = (74, 48, 34)
        for i, jm in enumerate(ids):
            q = nacti(os.path.join(VEN, jm + ".png")).astype(float); al = q[..., 3:] / 255; y, x = i // sl * 256, i % sl * 256; A[y:y + 256, x:x + 256] = q[..., :3] * al + A[y:y + 256, x:x + 256] * (1 - al)
            p = np.dstack([q[..., :3] * al, al]).repeat(3, 0).repeat(3, 1).reshape(48, 16, 48, 16, 4).mean((1, 3)); x = 4 + i * 52; B[4:52, x:x + 48] = p[..., :3] + B[4:52, x:x + 48] * (1 - p[..., 3:])
        uloz(a[1], np.clip(np.vstack([A, B]), 0, 255).round().astype(np.uint8))
