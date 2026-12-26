"""Stromy a podrost do lesa kolem staveniste. Osy, jednotky, export a kontrola jako v nastroje.py.

  blender -b --factory-startup -t 6 --python-exit-code 1 --python stromy.py -- stavba [rychle]   postavi, vyexportuje, vyfoti
  blender -b --factory-startup -t 6 --python-exit-code 1 --python stromy.py -- kontrola          znovu nacte exporty a zmeri je

Pocatek = stred paty kmene na zemi, geometrie konci 0,3 studu pod zemi.
Kazdy tvar je dilek D(V, F, N, C, m): N = zadouci normala bodu (mekke stinovani cele koruny), C = svetlost 0-1,
m = jak moc se N pouzije proti skutecne normale plosky. Vsechny dilky jsou uzavrene, takze jsou videt z obou stran.
"""
import json
import math
import os
import random
import struct
import sys
from collections import namedtuple

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import v, jed

VEN = os.path.join(T.KOREN, "stromy")
D = namedtuple("D", "V F N C m")
ZAPUSTENI = 0.3
UP = v(0, 0, 1)
mez = lambda x, a=0.0, b=1.0: max(a, min(b, x))
hladce = lambda x: mez(x) ** 2 * (3 - 2 * mez(x))
lerp = lambda a, b, t: a + (b - a) * t


def sum3(p, s=1.0, posun=0.0):
    return noise.noise(Vector((p[0] * s + posun, p[1] * s - posun, p[2] * s + 2 * posun)))

# ------------------------------------------------------------------ drevo


def krivka(body, n):
    """Catmull-Rom pres body [(x, y, z, r), ...] -> n rovnomernych vzorku."""
    P = [np.array(b, float) for b in body]
    P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    ven = []
    for i in range(n):
        u = i / (n - 1) * (len(body) - 1)
        k = min(int(u), len(body) - 2); t = u - k
        a, b, c, d = P[k:k + 4]
        ven.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return ven


def trubka(body, n, strany, koreny=0, nabeh=0.0, svet=lambda p: 1.0, seme=0, kulatost=0.75):
    """Kmen nebo vetev. koreny = pocet korenovych nabehu, nabeh = o kolik se pata rozsiri."""
    K = krivka(body, n)
    if koreny:  # husteji u zeme, at je nabeh korenu hladky
        z0 = K[0][2]
        K = [K[0]] + [np.append(lerp(K[0][:3], K[1][:3], t), lerp(K[0][3], K[1][3], t)) for t in (.22, .5)] + K[1:]
    V, N, C, rady = [], [], [], []
    a = None
    for i, k in enumerate(K):
        t = jed(K[min(i + 1, len(K) - 1)][:3] - K[max(i - 1, 0)][:3])
        if koreny and i == 0:
            t = UP
        a = jed(np.cross(t, v(0, 1, 0) if abs(t[1]) < .9 else X_) if a is None else a - (a @ t) * t)
        b = np.cross(t, a)
        rada = []
        for j in range(strany):
            u = 2 * math.pi * j / strany
            sm = a * math.cos(u) + b * math.sin(u)
            r = max(k[3], .03) * (1 + .10 * sum3(k[:3] + sm, .7, seme))
            if koreny:
                h = max(0, k[2] - z0)
                r *= 1 + nabeh * math.exp(-h / (nabeh_vyska(k[3]))) * (.12 + 1.0 * max(0, math.cos(koreny * u)))
            rada.append(len(V)); V.append(k[:3] + sm * r); N.append(sm); C.append(svet(V[-1]))
        if koreny and i == 0:
            for q in rada:
                V[q][2] = z0
        rady.append(rada)
    F = [(p[j], p[(j + 1) % strany], q[(j + 1) % strany], q[j]) for p, q in zip(rady, rady[1:]) for j in range(strany)]
    F += [tuple(rady[0][::-1]), tuple(rady[-1])]
    return D(V, F, N, C, kulatost)


X_ = v(1, 0, 0)
nabeh_vyska = lambda r: 1.1 * r

# ------------------------------------------------------------------ listi


def lopatka(p, d, n, L, W, prehyb, N, c0, c1, m):
    """Prelozeny list nebo cely trs: ctyrsten koren - spicka - dva boky. Ctyri plosky, videt odevsad."""
    d = jed(d); s = jed(np.cross(n, d)); n = np.cross(d, s)
    stred = p + d * L * .36 - n * prehyb * W
    V = [p, p + d * L, stred + s * W / 2, stred - s * W / 2]
    F = [(0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2)]
    return D(V, F, [N] * 4, [c0, c1, lerp(c0, c1, .6), lerp(c0, c1, .6)], m)


def ikosfera(n):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=n, radius=1)
    bm.verts.index_update()
    r = [np.array(q.co) for q in bm.verts], [tuple(q.index for q in f.verts) for f in bm.faces]
    bm.free()
    return r


def fibon(n, r):
    """n smeru rovnomerne po kouli, pootocene a rozhazene."""
    f0 = r.uniform(0, 6.28)
    for i in range(n):
        z = 1 - 2 * (i + .5) / n
        f = f0 + i * 2.39996
        q = math.sqrt(1 - z * z)
        yield jed(v(q * math.cos(f), q * math.sin(f), z) + v(*[r.gauss(0, .11) for _ in range(3)]))


def koruna(chomace, r, snitek, listu, L, W, stred, vysky, prah=(.36, .66), zved=.36, jadro=.80, svis=.35, mek=.80):
    """Listnata koruna. chomace = [(x, y, z, rx, rz)]. Kazdy chomac = jadro + snitky po trech listech + volne listy na okraji."""
    ven = {"tmava": [], "svetla": [], "slunce": []}
    z0, z1 = vysky
    IV, IF = ikosfera(1)
    plocha = lambda q: q[3] * (q[3] + 2 * q[4]) / 3
    prumer = np.mean([plocha(q) for q in chomace])
    for ci, (x, y, z, rx, rz) in enumerate(chomace):
        c, a = v(x, y, z), v(rx, rx, rz)
        otoc = np.array(Matrix.Rotation(r.uniform(0, 6), 3, "Z") @ Matrix.Rotation(r.uniform(-.3, .3), 3, "X"))
        def tvar(s):  # nepravidelny chomac: boule a ploche bricho
            m = 1 + .30 * sum3(s * 1.4, 1, ci * 3.1 + 7) + .14 * sum3(s * 3.1, 1, ci * 1.7)
            q = s * a * m
            if s[2] < 0:
                q[2] *= .72
            return q
        V = [c + tvar(otoc @ s) * jadro for s in IV]
        povrch = BVHTree.FromPolygons([Vector(p) for p in V], IF)
        ven["tmava" if .55 * (z - z0) / (z1 - z0) + .28 < prah[0] + .10 else "svetla"].append(D(V, IF, [jed((p - c) / a) for p in V], [.05 + .45 * hladce((p[2] - z0) / (z1 - z0)) * (.5 + .5 * (p[2] - c[2]) / rz) for p in V], .9))
        for druh, pocet in (("snitka", snitek), ("list", listu)):
            for s in fibon(max(4, round(pocet * plocha(chomace[ci]) / prumer)), r):
                # list vyrusta primo z povrchu jadra, takze zadny nevisi ve vzduchu
                p = c + (s * a) * (povrch.ray_cast(Vector(c), Vector(jed(s * a)))[3] * .98 / np.linalg.norm(s * a))
                if any(j != ci and np.linalg.norm((p - v(*q[:3])) / v(q[3], q[3], q[4])) < (.86 if druh == "snitka" else .97) for j, q in enumerate(chomace)):
                    continue  # schovany uvnitr sousedniho chomace
                nn = jed(s / a)
                if nn[2] < -.90:
                    continue  # bricho chomace zustava tmave jadro
                tec = v(nn[0], nn[1], 0) + .25 * jed(v(p[0] - stred[0], p[1] - stred[1], .01)) + v(r.gauss(0, .4), r.gauss(0, .4), 0) - UP * svis
                tec = jed(tec - (tec @ nn) * nn)
                k = r.uniform(.8, 1.22)
                slun = .42 * (p[2] - z0) / (z1 - z0) + .30 * (nn[2] * .5 + .5) + .16 * hladce(np.linalg.norm((p - stred)[:2]) / (abs(stred[2] - z0) + 3)) + .12 * (nn[0] * .5 + .5) + r.gauss(0, .05)
                ton = "tmava" if slun < prah[0] else "svetla" if slun < prah[1] else "slunce"
                NN, sv = jed(nn * .75 + jed(p - stred + UP * 2) * .5), mez(.2 + .75 * slun)
                for uh, m in ((0, 1.0), (-.85, .82), (.85, .82)) if druh == "snitka" else ((0, 1.0),):
                    uh += r.gauss(0, .10)
                    t2 = tec * math.cos(uh) + np.cross(nn, tec) * math.sin(uh)
                    smer = t2 * (1 - zved * .5) + nn * zved * r.uniform(.4, 1.4)
                    ven[ton].append(lopatka(p, smer, nn, L * k * m, W * k * m, .18, NN, sv * .40, mez(sv + .22), mek))
    return ven


def vejir(p, az, L, W, zuby, vys, svis, konec, r, N_ven, c0, c1, mek=.55, fold=.16, uzky=.12):
    """Smrkova vetev / list kapradi: stresovita plocha s roztrepenymi okraji. vys, svis, konec = zdvih, prohnuti, zvednuta spicka."""
    d, s = v(math.cos(az), math.sin(az), 0), v(-math.sin(az), math.cos(az), 0)
    zkr = r.uniform(-.12, .12)
    osa = lambda t: p + d * L * t + s * L * zkr * t * t + UP * L * (vys * t - svis * t * t + konec * t ** 4)
    nor = lambda t: jed(np.cross(jed(osa(min(1, t + .05)) - osa(max(0, t - .05))), s))
    sirka = lambda t: W * (uzky + (1 - uzky) * math.sin(math.pi * min(1, .10 + .92 * t) ** .85)) if t < 1 else 0
    V, C, F = [], [], []
    def bod(q, c):
        V.append(q); C.append(mez(c)); return len(V) - 1
    m = zuby
    tt = [.90 * (i / m) ** .92 for i in range(m + 1)]
    hr = [bod(osa(t) + nor(t) * fold * W * .35 * (1.05 - t), lerp(c0, c1, t)) for t in tt]
    kraj = {}
    for st in (1, -1):
        k = []
        for i, t in enumerate(tt):
            w = sirka(t) * .52
            k.append(bod(osa(t) + s * st * w - nor(t) * fold * w * 1.6, lerp(c0, c1, t * .8)))
            if i < m:
                tz = lerp(tt[i], tt[i + 1], .5) + .15 * r.uniform(.6, 1.3)
                w = sirka(min(.97, lerp(tt[i], tt[i + 1], .5))) * r.uniform(.82, 1.15)
                k.append(bod(osa(tz) + s * st * w - nor(tz) * fold * w * 2.4 - UP * .03 * L, c1))
        kraj[st] = k
    sp = bod(osa(1.0 + r.uniform(0, .06)), c1)
    for st in (1, -1):
        k = kraj[st]
        tri = []
        for i in range(m):
            a, z, b = k[2 * i], k[2 * i + 1], k[2 * i + 2]
            tri += [(hr[i], a, z), (hr[i], z, hr[i + 1]), (hr[i + 1], z, b)]
        tri.append((hr[m], k[-1], sp))
        F += [f[::-1] for f in tri] if st == 1 else tri
    L_, R_ = kraj[1], kraj[-1]
    for i in range(m):  # spodek bez hrbetu
        a, z, b, a2, z2, b2 = *L_[2 * i:2 * i + 3], *R_[2 * i:2 * i + 3]
        F += [(a, z, b), (b2, z2, a2), (a, b, b2), (a, b2, a2)]
    F += [(L_[-1], sp, R_[-1]), (hr[0], L_[0], R_[0])]
    bm = bmesh.new(); vs = [bm.verts.new(q) for q in V]
    for f in F:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.verts.index_update()
    F = [tuple(q.index for q in f.verts) for f in bm.faces]; bm.free()
    return D(V, F, [N_ven] * len(V), C, mek)


def smrk(H, R, z0, pater, nahusteni, naklon, seme, svis, sirka):
    r = random.Random(seme)
    osa = lambda z: v(naklon[0] * (max(z, 0) / H) ** 1.6 + .25 * (math.sin(z * .22 + seme) - math.sin(seme)), naklon[1] * (max(z, 0) / H) ** 1.6 + .2 * math.sin(z * .27), z)
    rk = H * .021
    kmen = [trubka([(*osa(z)[:2], z, rr) for z, rr in ((-ZAPUSTENI, rk * 1.15), (H * .12, rk), (H * .45, rk * .72), (H * .8, rk * .36), (H * .97, rk * .1))], 6, 8, 5, .75, lambda p: .95 - .75 * hladce((p[2] - z0 * .4) / (z0 * 1.2)), seme)]
    ven = {"tmava": [], "svetla": [], "slunce": []}
    # tmave nitro: roztrepeny sloupec, pres ktery neprosvita obloha
    ven["tmava"].append(trubka([(*osa(z)[:2], z, R * q) for z, q in ((z0 + .5, .08), (z0 + H * .08, .24), (H * .45, .13), (H * .92, .025))], 5, 6, svet=lambda p: .05, seme=seme, kulatost=.8))
    az0 = r.uniform(0, 6)
    krok = (H * .93 - z0) / (pater - 1)
    for k in range(pater):
        t = k / (pater - 1)
        z = z0 + (H * .94 - z0) * (1 - (1 - t) ** 1.3) + krok * .45 * (1 - t)
        L = R * (1 - t) ** .85 + H * .042
        n = max(4, round(nahusteni * (1 - .42 * t)))
        az0 += math.pi / n + r.uniform(-.2, .2)
        for horni in (0, 1):  # dole tmave kratsi vetve vyplni mezery mezi svetlymi hornimi
            n = max(3, n - (not horni and t > .55))
            for i in range(n):
                az = az0 + 2 * math.pi * (i + .5 * horni) / n + r.uniform(-.17, .17)
                l = L * (1.0 if horni else .86) * r.uniform(.84, 1.16)
                slun = .45 * t + .25 * horni + .16 * (math.cos(az - .3) * .5 + .5) + r.uniform(-.08, .12)
                ton = "tmava" if not horni and slun < .55 else "slunce" if slun > .60 else "svetla"
                o = osa(z - (0 if horni else krok * .28) + r.uniform(-.16, .16) * krok) + v(math.cos(az), math.sin(az), 0) * rk * .3
                N = jed(v(math.cos(az), math.sin(az), 0) * .8 + UP * .75)
                ven[ton].append(vejir(o, az, l, l * sirka * (1 if horni else 1.15) + .4, 3 if horni and t < .8 else 2, .10 + .35 * t, svis, .20, r, N, .10 + .2 * t, .62 + .38 * t if horni else .40 + .3 * t))
    q = osa(H * .93)
    for i in range(4):  # vrcholek
        az = az0 + i * 1.57
        ven["slunce"].append(vejir(q - UP * .3, az, H * .045, H * .016, 2, .9, .3, .2, r, jed(v(math.cos(az), math.sin(az), 1)), .5, 1))
    ven["slunce"].append(lopatka(q - UP * .4, v(.05, .02, 1), X_, H * .07 + .4, H * .018, .3, UP, .6, 1, .5))
    return dict(kmen=kmen, **ven)

# ------------------------------------------------------------------ jednotlive kusy


def smrk_stihly():
    return smrk(26, 4.3, 4.0, 10, 4.6, (.9, -.3), 3, .86, .46)


def smrk_kosaty():
    return smrk(32, 7.4, 4.6, 9, 5.6, (-.8, .5), 11, .78, .50)


def vetve(kmen, chomace, seznam, svet, r):
    """seznam = [(vyska odboceni, cislo chomace, polomer)]. Vetev vychazi z kmene, ohne se a konci v chomaci."""
    ven = []
    for z, i, rr in seznam:
        a = min(krivka(kmen, 60), key=lambda k: abs(k[2] - z))[:3]
        b = v(*chomace[i][:3]) - UP * chomace[i][4] * .15
        d = b - a
        m1 = a + d * .35 + v(d[0], d[1], 0) * .10 - UP * abs(d[2]) * .02 + v(r.gauss(0, .25), r.gauss(0, .25), 0)
        m2 = a + d * .70 + UP * .05 * np.linalg.norm(d) + v(r.gauss(0, .25), r.gauss(0, .25), 0)
        ven.append(trubka([(*a, rr), (*m1, rr * .72), (*m2, rr * .48), (*b, rr * .18)], 5, 5, svet=svet, seme=i))
    return ven


def dub():
    r = random.Random(5)
    ch = [(8.8, 1.2, 14.0, 4.3, 3.1), (4.4, 7.4, 15.4, 4.2, 3.1), (-4.2, 7.4, 13.8, 4.0, 2.8), (-9.0, .8, 15.4, 4.4, 3.2), (-5.0, -7.0, 14.0, 4.1, 2.9), (3.8, -7.4, 14.8, 4.3, 3.1),
          (4.9, .8, 19.0, 4.5, 3.4), (-1.6, 4.4, 19.6, 4.3, 3.3), (-3.8, -2.6, 19.4, 4.5, 3.4), (.6, .2, 22.4, 4.2, 3.0)]
    svet = lambda p: 1 - .65 * hladce((p[2] - 7) / 9)
    osa = [(0, 0, -ZAPUSTENI, 1.75), (.25, .1, 3.2, 1.30), (-.15, .3, 7.4, 1.12), (.3, .1, 12, .75), (.2, .4, 19, .25)]
    kmen = [trubka(osa, 7, 10, 5, .95, svet, 2)]
    kmen += vetve(osa, ch, [(7.2, 0, .62), (8.6, 1, .55), (8.0, 3, .66), (9.2, 4, .52), (8.4, 5, .56), (10.2, 2, .45)], svet, r)
    return dict(kmen=kmen, **koruna(ch, r, 4, 37, 3.0, 1.8, v(0, 0, 14), (10.5, 25.5)))


def lipa():
    r = random.Random(21)
    ch = [(4.1, .8, 10.2, 3.2, 2.8), (.8, 4.3, 10.8, 3.2, 2.9), (-4.0, 1.7, 9.9, 3.2, 2.7), (-2.0, -3.9, 10.6, 3.2, 2.8), (2.9, -3.3, 9.6, 2.9, 2.4),
          (2.8, 1.6, 14.0, 3.1, 2.8), (-2.5, 1.7, 14.3, 3.1, 2.8), (.3, -2.8, 14.0, 3.2, 2.8), (.2, .3, 16.9, 2.9, 2.5)]
    svet = lambda p: 1 - .65 * hladce((p[2] - 4) / 5)
    osa = [(0, 0, -ZAPUSTENI, .92), (-.2, .1, 2.6, .66), (.25, 0, 6, .55), (.1, .2, 10, .36), (0, .2, 15, .12)]
    kmen = [trubka(osa, 6, 8, 4, .9, svet, 4)]
    kmen += vetve(osa, ch, [(4.6, 0, .30), (5.4, 1, .28), (5.0, 2, .31), (5.8, 3, .27)], svet, r)
    return dict(kmen=kmen, **koruna(ch, r, 4, 51, 2.15, 1.32, v(0, 0, 9.5), (7, 19.5), prah=(.37, .67)))


def briza():
    r = random.Random(8)
    ch = [(2.5, .5, 11.0, 1.9, 1.7), (-2.3, 1.1, 12.4, 1.9, 1.7), (.4, -2.5, 13.2, 1.9, 1.7), (1.3, 2.4, 14.6, 1.9, 1.8), (-1.9, -1.2, 16.2, 1.9, 1.8),
          (1.9, -.6, 17.6, 1.8, 1.8), (-.4, 1.1, 19.4, 1.8, 1.9), (.7, -.3, 21.8, 1.4, 1.7)]
    svet = lambda p: 1 - .5 * hladce((p[2] - 9) / 6)
    osa = [(0, 0, -ZAPUSTENI, .62), (.35, .1, 4, .46), (.15, -.15, 9, .38), (.55, .1, 15, .24), (.6, .1, 21.5, .07)]
    n, str_ = 9, 8
    hl = trubka(osa, n, str_, 4, .7, svet, 6)
    kmen = [hl] + vetve(osa, ch, [(7.6, 0, .17), (8.6, 1, .17), (9.6, 2, .16), (11, 3, .15)], svet, r)
    # tmave carky: polstarky primo na ploskach kmene
    radku = len(hl.V) // str_
    G = np.array(hl.V).reshape(radku, str_, 3)
    def povrch(z, u, ven):
        j0 = int(math.floor(u)); fu = u - j0
        sl = [lerp(G[i][j0 % str_], G[i][(j0 + 1) % str_], fu) for i in range(radku)]
        i = max(0, min(radku - 2, sum(q[2] < z for q in sl) - 1))
        p = lerp(sl[i], sl[i + 1], mez((z - sl[i][2]) / (sl[i + 1][2] - sl[i][2])))
        os_ = lerp(G[i].mean(0), G[i + 1].mean(0), .5)
        w = p - os_; w[2] = 0
        return p + jed(w) * ven, jed(w)
    znaky = []
    z = .5
    while z < 14:
        u0 = r.uniform(0, str_); sir = r.uniform(1.1, 2.9); vy = r.uniform(.10, .24) * (1.7 if z < 3 else 1)
        us = [u0, *[float(q) for q in range(math.floor(u0) + 1, math.ceil(u0 + sir)) if q - u0 > .15 and u0 + sir - q > .15], u0 + sir]
        if len(us) == 2:
            us.insert(1, u0 + sir / 2)
        V, N, F = [], [], []
        for q in us:
            h = vy * math.sin(math.pi * (.12 + .76 * (q - u0) / sir))
            for dz, o in ((h, -.03), (0, .055), (-h, -.03)):
                p, w = povrch(z + dz + .10 * (q - u0), q, o); V.append(p); N.append(w)
        for i in range(len(us) - 1):
            a, b = 3 * i, 3 * i + 3
            F += [(a, a + 1, b + 1, b), (a + 1, a + 2, b + 2, b + 1), (a + 2, a, b, b + 2)]
        e = 3 * (len(us) - 1)
        F += [(0, 2, 1), (e, e + 1, e + 2)]
        znaky.append(D(V, F, N, [.9 * svet(p) for p in V], .8))
        z += r.uniform(.45, 1.0)
    k = koruna(ch, r, 0, 41, 1.6, .88, v(0, 0, 13), (9, 23.5), prah=(.46, 9), svis=1.0, zved=.45)
    return dict(kmen=kmen, znaky=znaky, tmava=k["tmava"], svetla=k["svetla"])


def ker():
    r = random.Random(14)
    ch = [(1.5, .3, 1.2, 1.45, 1.25), (-1.4, .7, 1.1, 1.4, 1.2), (.1, -1.4, 1.05, 1.35, 1.1), (.2, .3, 2.35, 1.45, 1.15)]
    k = koruna(ch, r, 10, 20, .98, .6, v(0, 0, .4), (0, 3.7), prah=(.36, .62))
    for ton in k:  # nic pod zapustenou patu
        k[ton] = [d._replace(V=[np.append(p[:2], max(p[2], -ZAPUSTENI)) for p in d.V]) for d in k[ton] if max(p[2] for p in d.V) > 0]
    return k


def kapradi():
    r = random.Random(4)
    ven = {"tmava": [], "svetla": []}
    for i in range(8):
        az = i * 2.39996 + r.uniform(-.2, .2)
        vn = i >= 4
        L = 2.7 if not vn else 2.3
        N = jed(v(math.cos(az), math.sin(az), 0) * .5 + UP)
        ven["svetla" if vn else "tmava"].append(vejir(v(.10 * math.cos(az), .10 * math.sin(az), -.25), az, L * r.uniform(.9, 1.1), .42, 5, 1.25 if not vn else 1.75, .95 if not vn else 1.15, -.05, r, N, .05, .9, uzky=.25))
    for i in range(16):
        az = r.uniform(0, 6.28); q = r.uniform(.1, .6); h = r.uniform(1.3, 2.6)
        d = v(math.cos(az), math.sin(az), 0); s = v(-d[1], d[0], 0)
        p = d * q - UP * ZAPUSTENI; w = r.uniform(.07, .11)
        m, t = p + d * h * .12 + UP * h * .62, p + d * h * r.uniform(.3, .55) + UP * (h + ZAPUSTENI - .02)
        V = [p + s * w, p - s * w, p + d * w * .8, m + s * w * .8, m - s * w * .8, m + d * w * .5, t]
        F = [q[::-1] for q in ((0, 2, 5, 3), (2, 1, 4, 5), (1, 0, 3, 4), (3, 5, 6), (5, 4, 6), (4, 3, 6), (0, 1, 2))]
        ven["svetla" if i % 3 else "tmava"].append(D(V, F, [jed(d * .4 + UP)] * 7, [.05] * 3 + [.6] * 3 + [1], .5))
    return ven


def kamen():
    r = random.Random(17)
    def balvan(stred, a, n, zkos, seme):
        q = random.Random(seme)
        bm = bmesh.new()
        for s in fibon(n, q):
            p = v(*stred) + s * a * q.uniform(.86, 1.08)
            bm.verts.new((p[0], p[1], max(p[2], -ZAPUSTENI)))
        h = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=list({g for g in h["geom_interior"] + h["geom_unused"] if isinstance(g, bmesh.types.BMVert)}), context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=.22, verts=bm.verts, edges=bm.edges)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=zkos, segments=1, affect="EDGES", profile=.5, clamp_overlap=True)
        bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.01)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=.01); bmesh.ops.triangulate(bm, faces=bm.faces)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        zmin = min(p.co.z for p in bm.verts); zmax = max(p.co.z for p in bm.verts)
        for p in bm.verts:  # presna vyska
            p.co.z = -ZAPUSTENI + (p.co.z - zmin) * (stred[2] + a[2] + ZAPUSTENI) / (zmax - zmin)
        bm.normal_update(); bm.verts.index_update()
        d = D([np.array(p.co) for p in bm.verts], [tuple(p.index for p in f.verts) for f in bm.faces], [np.array(p.normal) for p in bm.verts],
              [.15 + .85 * hladce((p.co.z + .3) / 2.4) for p in bm.verts], .12)
        strom = BVHTree.FromBMesh(bm); bm.free()
        return d, strom
    A, tA = balvan((0, 0, .85), v(2.15, 1.7, 1.95), 26, .13, 3)
    B, tB = balvan((2.05, -1.0, .25), v(1.0, .9, .85), 16, .09, 8)
    def mech(strom, sx, sy, R, seme, n=16, m=4):
        """Polstar shora polozeny na kamen, okraj zapusteny dovnitr."""
        dopad = lambda x, y: strom.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0]
        V, C = [np.array(dopad(sx, sy)) + UP * .13], [1.0]
        for k in range(1, m + 1):
            for i in range(n):
                u = 2 * math.pi * i / n
                ro = R * (1 + .30 * sum3((math.cos(u) * 1.6, math.sin(u) * 1.6, seme), 1, seme) + (.16 if i % 2 else -.10)) * k / m
                while (h := dopad(sx + ro * math.cos(u), sy + ro * math.sin(u))) is None or h.z < .5:
                    ro *= .94
                V.append(np.array(h) + UP * ((.13, .15, .13, -.10)[k - 1])); C.append((.95, .85, .6, .2)[k - 1])
        F = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
        for k in range(m - 1):
            F += [(1 + k * n + i, 1 + (k + 1) * n + i, 1 + (k + 1) * n + (i + 1) % n, 1 + k * n + (i + 1) % n) for i in range(n)]
        V.append(v(sx, sy, .3)); C.append(0)
        F += [(len(V) - 1, 1 + (m - 1) * n + (i + 1) % n, 1 + (m - 1) * n + i) for i in range(n)]
        return D(V, F, [jed(p - v(sx, sy, -.3)) for p in V], C, .8)
    M = [mech(tA, -.15, .1, 1.45, 5), mech(tB, 2.0, -1.0, .62, 9, 10, 4)]
    for sx, sy, k in ((-.5, .4, 1), (.4, -.2, .8), (-.1, .8, .7), (2.0, -1.0, .7), (-1.0, -.2, .8)):  # drobne trsy
        h = tA.ray_cast(Vector((sx, sy, 9)), Vector((0, 0, -1)))[0] if sx < 1.5 else tB.ray_cast(Vector((sx, sy, 9)), Vector((0, 0, -1)))[0]
        for i in range(4):
            u = i * 1.57 + sx
            d = v(math.cos(u), math.sin(u), 1.3)
            M.append(lopatka(np.array(h) + UP * .05, d, jed(v(-math.cos(u), -math.sin(u), .8)), .42 * k, .2 * k, .2, UP, .5, 1, .5))
    return dict(skala=[A, B], mech=M)


KUSY = {  # jmeno: (funkce, vyska, limit, {cast: (napoveda, RGB)})
    "smrk_stihly": (smrk_stihly, 26, 2500, dict(kmen=("wood", (108, 84, 66)), tmava=("foliage", (40, 86, 66)), svetla=("foliage", (72, 126, 72)), slunce=("foliage", (124, 164, 78)))),
    "smrk_kosaty": (smrk_kosaty, 32, 2500, dict(kmen=("wood", (104, 80, 62)), tmava=("foliage", (34, 78, 62)), svetla=("foliage", (62, 114, 68)), slunce=("foliage", (108, 152, 74)))),
    "dub": (dub, 26, 2500, dict(kmen=("wood", (120, 96, 74)), tmava=("foliage", (66, 114, 58)), svetla=("foliage", (102, 150, 60)), slunce=("foliage", (150, 182, 70)))),
    "lipa": (lipa, 20, 2500, dict(kmen=("wood", (132, 106, 82)), tmava=("foliage", (78, 130, 62)), svetla=("foliage", (118, 168, 66)), slunce=("foliage", (170, 198, 82)))),
    "briza": (briza, 24, 2500, dict(kmen=("wood", (232, 226, 212)), znaky=("wood_dark", (64, 58, 58)), tmava=("foliage", (104, 146, 64)), svetla=("foliage", (172, 196, 82)))),
    "ker": (ker, 4, 800, dict(tmava=("foliage", (54, 104, 58)), svetla=("foliage", (96, 146, 62)), slunce=("foliage", (152, 184, 74)))),
    "kapradi": (kapradi, 2.5, 800, dict(tmava=("foliage", (66, 116, 56)), svetla=("foliage", (128, 170, 70)))),
    "kamen": (kamen, 3, 800, dict(skala=("rock", (146, 146, 142)), mech=("moss", (116, 152, 66)))),
}

# ------------------------------------------------------------------ objekty

linear = lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4


def odstin(c):
    """Svetlost 0-1 -> barva bodu 0,65-1 (sRGB), stin lehce do modra, svetlo lehce do zluta."""
    c = mez(c)
    return tuple(lerp(a, b, c) for a, b in zip((.65, .69, .72), (1.0, 1.0, .93)))


def objekt(jmeno, dilky, mat, sbirka):
    V, F, N, C, m = [], [], [], [], []
    for d in dilky:
        o = len(V)
        V += [tuple(map(float, p)) for p in d.V]; N += list(d.N); C += list(d.C)
        for f in d.F:
            F += [(o + f[0], o + f[i], o + f[i + 1]) for i in range(1, len(f) - 1)]
            m += [d.m] * (len(f) - 2)
    P = np.array(V)
    A = P[[f[0] for f in F]], P[[f[1] for f in F]], P[[f[2] for f in F]]
    fn = np.cross(A[1] - A[0], A[2] - A[0]); fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-12)[:, None]
    me = bpy.data.meshes.new(jmeno); me.from_pydata(V, [], F)
    me.polygons.foreach_set("use_smooth", [True] * len(F))
    uv = me.uv_layers.new(name="UVMap")
    lo, hi = P.min(0), P.max(0); k = (hi - lo).max()
    ca = me.color_attributes.new("Stin", "BYTE_COLOR", "CORNER")
    norm = []
    for fi, f in enumerate(F):
        o = int(np.argmax(np.abs(fn[fi]))); a, b = [i for i in range(3) if i != o]
        for j, q in enumerate(f):
            li = 3 * fi + j
            uv.data[li].uv = ((V[q][a] - lo[a]) / k, (V[q][b] - lo[b]) / k)
            ca.data[li].color_srgb = (*odstin(C[q]), 1)
            norm.append(tuple(jed(np.asarray(N[q]) * m[fi] + fn[fi] * (1 - m[fi]) + 1e-6)))
    me.normals_split_custom_set(norm)
    me.color_attributes.active_color = ca
    me.materials.append(mat)
    ob = bpy.data.objects.new(jmeno, me); sbirka.objects.link(ob)
    return ob


def doladit(casti, vyska):
    """Presna vyska: horejsek se natahne jen svisle (0 a pata zustanou)."""
    z = max(p[2] for d in casti.values() for q in d for p in q.V)
    s = vyska / z
    return {k: [q._replace(V=[v(p[0], p[1], p[2] * s if p[2] > 0 else p[2]) for p in q.V]) for q in d] for k, d in casti.items()}


def material(jm, rgb):
    m = bpy.data.materials.new(jm); m.use_nodes = True; m.use_backface_culling = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*[linear(c / 255) for c in rgb], 1); b.inputs["Roughness"].default_value = .9
    b.inputs["Specular IOR Level"].default_value = .15
    m.diffuse_color = b.inputs["Base Color"].default_value
    return m


def stinovat(m, zap=True):
    """Pro snimky: barva dilu x barva bodu, jako to dela Roblox."""
    t = m.node_tree; b = t.nodes["Principled BSDF"]
    for l in list(b.inputs["Base Color"].links):
        t.links.remove(l)
    if zap:
        a = t.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Stin"
        x = t.nodes.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = "MULTIPLY"; x.inputs["Factor"].default_value = 1
        # Mix ma vstupy A/B pro kazdy typ zvlast, barevne jsou posledni
        ba = [i for i in x.inputs if i.type == "RGBA"]; ba[0].default_value = b.inputs["Base Color"].default_value
        t.links.new(a.outputs["Color"], ba[1])
        t.links.new([o for o in x.outputs if o.type == "RGBA"][0], b.inputs["Base Color"])

# ------------------------------------------------------------------ snimky


def scena():
    sc = bpy.context.scene
    sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    g, tx, sep = n.new("ShaderNodeValToRGB"), n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ")
    g.color_ramp.elements[0].position, g.color_ramp.elements[0].color = .0, (.60, .74, .76, 1)
    g.color_ramp.elements[1].position, g.color_ramp.elements[1].color = .55, (.22, .47, .82, 1)
    l.new(tx.outputs["Generated"], sep.inputs[0]); l.new(sep.outputs["Z"], g.inputs[0]); l.new(g.outputs[0], n["Background"].inputs[0])
    n["Background"].inputs[1].default_value = .75
    for jm, uhel, sila, barva in (("Slunce", (50, 0, 38), 4.2, (1, .90, .70)), ("Odraz", (120, 0, 200), .35, (.8, .95, .6))):
        s = bpy.data.lights.new(jm, "SUN"); s.energy, s.angle, s.color = sila, .03, barva
        s.use_shadow = jm == "Slunce"
        o = bpy.data.objects.new(jm, s); o.rotation_euler = [math.radians(a) for a in uhel]; sb.objects.link(o)
    me = bpy.data.meshes.new("Trava"); bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=60, y_segments=60, size=300); bm.to_mesh(me); bm.free()
    m = material("Trava", (124, 160, 72)); me.materials.append(m)
    t = m.node_tree; nz = t.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 90; cr = t.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position, cr.color_ramp.elements[1].position = .35, .65
    cr.color_ramp.elements[0].color = (*[linear(c / 255) for c in (104, 142, 62)], 1); cr.color_ramp.elements[1].color = (*[linear(c / 255) for c in (146, 176, 80)], 1)
    tc = t.nodes.new("ShaderNodeTexCoord"); t.links.new(tc.outputs["Generated"], nz.inputs["Vector"])
    t.links.new(nz.outputs[0], cr.inputs[0]); t.links.new(cr.outputs[0], t.nodes["Principled BSDF"].inputs["Base Color"])
    sb.objects.link(bpy.data.objects.new("Trava", me))
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); cam.data.clip_end = 900; sb.objects.link(cam); sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48
    sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    return sb, cam


def kopie(sb, obs, x, y, uhel=0.0, k=1.0):
    for o in obs:
        q = bpy.data.objects.new("n_" + o.name, o.data)
        q.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(uhel, 4, "Z") @ Matrix.Scale(k, 4); sb.objects.link(q)


def vyfot(cam, cesta, odkud, cil, mm, wh):
    sc = bpy.context.scene
    cam.location = odkud; cam.data.lens = mm
    cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = wh
    sc.render.filepath = cesta
    bpy.ops.render.render(write_still=True)


def nahledy(S, mats):
    sb, cam = scena()
    for m in mats:
        stinovat(m)
    rada = bpy.data.collections.new("Rada"); les = bpy.data.collections.new("Les")
    sb.children.link(rada); sb.children.link(les)
    x = 0
    for jm, w in (("smrk_stihly", 11), ("smrk_kosaty", 18), ("dub", 25), ("lipa", 17), ("briza", 11), ("ker", 7), ("kapradi", 6), ("kamen", 6)):
        kopie(rada, S[jm], x + w / 2, 0, .5); x += w
    vyfot(cam, os.path.join(VEN, "nahled_rada.png"), (x / 2, -150, 24), (x / 2, 0, 14.2), 50, (2400, 1000))
    if "detail" in sys.argv:
        kam = os.path.join(sys.argv[-1])
        for jm, cx, h in (("smrk_kosaty", 20, 32), ("dub", 41.5, 26), ("lipa", 62.5, 20), ("briza", 76.5, 24)):
            vyfot(cam, f"{kam}/d_{jm}.png", (cx - 4, -h * 1.75, 5), (cx, 0, h * .5), 50, (900, 1000))
        vyfot(cam, f"{kam}/d_drobne.png", (91, -15, 5), (91.5, 0, 1.3), 40, (1500, 700))
        for m in mats:
            stinovat(m, False)
        vyfot(cam, f"{kam}/d_bez.png", (x / 2, -150, 24), (x / 2, 0, 14.2), 50, (2400, 1000))
        for m in mats:
            stinovat(m)
    rada.hide_render = rada.hide_viewport = True
    r = random.Random(12)
    for jm, px, py, u in (("dub", -15, 34, .4), ("briza", 3, 30, 1), ("briza", 6.5, 34, 3.1), ("smrk_kosaty", 21, 39, 2), ("lipa", 13, 52, 0), ("smrk_stihly", 32, 33, 1), ("lipa", 39, 50, 2.5), ("smrk_stihly", -32, 40, 4), ("smrk_kosaty", -41, 55, .3), ("lipa", -30, 62, 3),
                          ("ker", -4.5, 25, 0), ("ker", 11, 27, 2), ("ker", 26, 29, 4), ("ker", -23, 29, 1), ("kamen", 7.5, 21, .4), ("kamen", -11, 24, 3.4), ("kapradi", 4.6, 19.5, 0), ("kapradi", 10.5, 20.5, 2), ("kapradi", -8, 21, 1), ("kapradi", -13.8, 22, 4), ("kapradi", 17, 24, 3), ("kapradi", -2, 27, 5)):
        kopie(les, S[jm], px, py, u, r.uniform(.94, 1.06))
    for i in range(75):
        jm = r.choice(["smrk_stihly", "smrk_kosaty", "smrk_kosaty", "dub", "lipa", "briza"])
        kopie(les, S[jm], (i % 16 - 7.5) * 14 + r.uniform(-4, 4), 72 + 18 * (i // 16) + r.uniform(-5, 5), r.uniform(0, 6), r.uniform(.85, 1.15))
    for i in range(60):
        px, py = r.uniform(-45, 45), r.uniform(24, 70)
        kopie(les, S[r.choice(["kapradi", "kapradi", "ker"])], px, py, r.uniform(0, 6), r.uniform(.7, 1.1))
    vyfot(cam, os.path.join(VEN, "nahled.png"), (0, -8, 5), (0, 30, 10.2), 26, (1920, 1080))

# ------------------------------------------------------------------ beh


def stavba():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    zapis = {"jednotka": "stud", "osy": "Roblox: Y nahoru, dopredu -Z, pocatek = pata kmene na zemi (geometrie saha 0.3 pod zem)", "stromy": {}}
    S, mats = {}, []
    for jm, (f, vyska, limit, barvy) in KUSY.items():
        sb = bpy.data.collections.new(jm); bpy.context.scene.collection.children.link(sb)
        casti = doladit(f(), vyska)
        S[jm] = []
        for k, (_, rgb) in barvy.items():
            mats.append(material(f"{jm}_{k}", rgb)); S[jm].append(objekt(f"{jm}_{k}", casti[k], mats[-1], sb))
        bpy.context.view_layer.update()
        zapis["stromy"][jm] = radky = []
        for o, (k, (nap, rgb)) in zip(S[jm], barvy.items()):
            z = T.zmer(o)
            if z["vady"] or z["prazdne"] or z["naruby"]:
                print("POZOR", o.name, z)
            c = np.empty(len(o.data.loops) * 4, np.float32); o.data.color_attributes["Stin"].data.foreach_get("color_srgb", c)
            c = c.reshape(-1, 4)[:, :3]
            radky.append(dict(jmeno=o.name, material=nap, rgb=list(rgb), trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]],
                              stred=[round(float(a), 4) for a in z["stred"]], barvy_bodu=[round(float(c.min()), 3), round(float(c.max()), 3)]))
        n = sum(q["trojuhelniky"] for q in radky)
        print("KUS", jm, n, "/", limit, {q["jmeno"].rsplit("_", 1)[1]: q["trojuhelniky"] for q in radky}, "PRES LIMIT" if n > limit else "")
        if "rychle" not in sys.argv:
            assert n <= limit
            exportuj(S[jm], os.path.join(VEN, jm))
    if "rychle" not in sys.argv:
        with open(os.path.join(VEN, "stromy.json"), "w", encoding="utf-8") as s:
            json.dump(zapis, s, indent=2, ensure_ascii=False)
    for jm in KUSY:
        bpy.data.collections[jm].hide_viewport = bpy.data.collections[jm].hide_render = True
    nahledy(S, mats)
    if "rychle" not in sys.argv:
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "stromy.blend"))
    print("HOTOVO stavba")


def exportuj(objekty, cesta):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objekty:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objekty[0]
    bpy.ops.export_scene.fbx(filepath=cesta + ".fbx", use_selection=True, object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", bake_space_transform=True,
                             mesh_smooth_type="OFF", use_tspace=False, add_leaf_bones=False, bake_anim=False, colors_type="SRGB")
    bpy.ops.export_scene.gltf(filepath=cesta + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True,
                              export_vertex_color="ACTIVE")


def sklon_normal(me):
    """Prumerny soucin normaly rohu s normalou plosky; hlida, ze soubor nese nase mekke normaly."""
    n = np.empty(len(me.loops) * 3, np.float32); me.corner_normals.foreach_get("vector", n); n = n.reshape(-1, 3)
    return float(np.mean([n[p.loop_indices[0]] @ np.array(p.normal) for p in me.polygons]))


def surove_barvy(cesta):
    """Nejmensi a nejvetsi cislo barvy bodu primo v souboru, prevedene do sRGB."""
    r = {}
    if cesta.endswith(".glb"):
        with open(cesta, "rb") as s:
            d = s.read()
        n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n]); b = d[28 + n:]
        for u in j["nodes"]:
            a = j["accessors"][j["meshes"][u["mesh"]]["primitives"][0]["attributes"]["COLOR_0"]]
            w = j["bufferViews"][a["bufferView"]]
            typ, deli = {5126: ("<f4", 1), 5123: ("<u2", 65535), 5121: ("u1", 255)}[a["componentType"]]
            k = {"VEC3": 3, "VEC4": 4}[a["type"]]
            C = np.frombuffer(b, typ, a["count"] * k, w.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)[:, :3] / deli
            C = np.where(C <= .0031308, C * 12.92, 1.055 * np.maximum(C, 1e-9) ** (1 / 2.4) - .055)
            r[u["name"]] = float(C.min()), float(C.max())
        return r
    from io_scene_fbx import parse_fbx
    koren, _ = parse_fbx.parse(cesta)
    najdi = lambda e, i: [x for x in e.elems if x.id == i]
    obj = najdi(koren, b"Objects")[0]
    geo = {e.props[0]: e for e in najdi(obj, b"Geometry")}; mod = {e.props[0]: e for e in najdi(obj, b"Model")}
    for c in najdi(koren, b"Connections")[0].elems:
        if c.props[1] in geo and c.props[2] in mod:
            C = np.array(najdi(najdi(geo[c.props[1]], b"LayerElementColor")[0], b"Colors")[0].props[0]).reshape(-1, 4)[:, :3]
            r[mod[c.props[2]].props[1].split(b"\x00")[0].decode()] = float(C.min()), float(C.max())
    return r


def kontrola():
    with open(os.path.join(VEN, "stromy.json"), encoding="utf-8") as s:
        zapis = json.load(s)["stromy"]
    with bpy.data.libraries.load(os.path.join(VEN, "stromy.blend")) as (z, do):
        do.objects = [q["jmeno"] for d in zapis.values() for q in d]
    sklony = {o.name: sklon_normal(o.data) for o in do.objects}
    chyby = 0
    for jm, radky in zapis.items():
        for pripona in ("fbx", "glb"):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            c = os.path.join(VEN, f"{jm}.{pripona}")
            if pripona == "fbx":
                bpy.ops.preferences.addon_enable(module="io_scene_fbx")
                bpy.ops.import_scene.fbx(filepath=c, global_scale=100)
                surove = T.surove_fbx(c)[0]
            else:
                bpy.ops.import_scene.gltf(filepath=c); surove = T.surove_glb(c)
            bpy.context.view_layer.update()
            barvy = surove_barvy(c); obs = {o.name: o for o in bpy.data.objects}
            ok = set(obs) == {q["jmeno"] for q in radky} == set(surove) == set(barvy)
            for q in radky:
                o = obs[q["jmeno"]]; z = T.zmer(o, svar=True); lo, hi = surove[q["jmeno"]]; b = barvy[q["jmeno"]]
                d = max(np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max())
                db = max(abs(b[0] - q["barvy_bodu"][0]), abs(b[1] - q["barvy_bodu"][1])); dn = abs(sklon_normal(o.data) - sklony[q["jmeno"]])
                dobre = d < 1e-3 and z["troj"] == q["trojuhelniky"] and not (z["vady"] or z["prazdne"] or z["naruby"]) and db < .01 and dn < .01 and len(o.data.color_attributes) == 1
                ok &= dobre
                print(f"  {pripona} {q['jmeno']:20} troj {z['troj']:4} odchylka {d:.5f} vady {z['vady']} prazdne {z['prazdne']} naruby {z['naruby']} barvy {b[0]:.3f}-{b[1]:.3f} normaly {dn:.4f} {'OK' if dobre else 'CHYBA'}")
            print("KONTROLA", jm, pripona, "OK" if ok else "CHYBA"); chyby += not ok
        lo = np.min([v(*q["stred"]) - v(*q["velikost"]) / 2 for q in radky], 0); hi = np.max([v(*q["stred"]) + v(*q["velikost"]) / 2 for q in radky], 0)
        print("CELEK", jm, "troj", sum(q["trojuhelniky"] for q in radky), "od", lo.round(2), "do", hi.round(2))
    print("VYSLEDEK", "VSE OK" if not chyby else f"CHYB {chyby}")
    assert not chyby


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
