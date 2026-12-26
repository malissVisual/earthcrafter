"""Stromy verze 2: vetve z karet s pruhlednou texturou listi / jehlici, kmeny s kurou. Osy, pocatek a meritko jako stromy.py.

  blender -b --factory-startup -t 6 --python-exit-code 1 --python stromy2.py -- textury    vykresli vsechny textury (vlastni, z modelovanych vetvicek)
  ... -- stavba [bez_snimku]   postavi stromy, vyexportuje GLB, zapise stromy2.json, vyfoti
  ... -- kontrola              znovu nacte GLB a zmeri je

Karty listi jsou jednostranne plochy, v Robloxu potrebuji MeshPart.DoubleSided = true a SurfaceAppearance.AlphaMode = Transparency.
Normaly karet miri ven z chomace a z koruny, takze se koruna stinuje mekce jako jeden celek.
"""
import json
import math
import os
import random
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import v, jed

VEN = os.path.join(T.KOREN, "stromy2")
TEX = os.path.join(VEN, "textury")
UP = v(0, 0, 1)
ZAPUSTENI = 0.3
mez = lambda x, a=0.0, b=1.0: max(a, min(b, x))
hladce = lambda x: mez(x) ** 2 * (3 - 2 * mez(x))
lerp = lambda a, b, t: a + (b - a) * t
linear = lambda c: np.where(np.asarray(c) <= .04045, np.asarray(c) / 12.92, ((np.asarray(c) + .055) / 1.055) ** 2.4)

# ================================================================== TEXTURY LISTI: vymodelovat vetvicku a vyfotit shora

# atlas: jmeno -> (sirka, vyska, [(x, y, w, h) bunek v dilech 0-1, y zdola])
ctvrtky = [(0, 0, .5, .5), (.5, 0, .5, .5), (0, .5, .5, .5), (.5, .5, .5, .5)]
sestiny = [(i / 3, j / 2, 1 / 3, .5) for j in (0, 1) for i in range(3)]
ATLASY = {"list_dub": (1024, 1024, ctvrtky), "list_lipa": (1024, 1024, ctvrtky), "list_briza": (1024, 1024, ctvrtky),
          "jehlici": (1024, 1024, sestiny), "kapradi": (1024, 512, [(0, 0, .25, 1), (.25, 0, .25, 1), (.5, 0, .5, 1)])}


class Vetvicka:
    """Sbira listy, stonky a jehlice do jedne site. Barva bodu = barva listu, a (u, t) = poloha na listu pro zilky."""

    def __init__(self):
        self.V, self.F, self.C, self.U = [], [], [], []

    def pridej(self, V, F, C, U):
        o = len(self.V)
        self.V += [tuple(p) for p in V]; self.F += [tuple(o + i for i in f) for f in F]; self.C += C; self.U += U

    def list(self, p, uhel, L, sirka, barva, r, zdvih=0.0, naklon=0.0, zkrut=0.0, prohyb=.25, rad=16):
        """sirka(t) = pulka sirky v podilu delky. Rez: dva boky dolu od zebra, spicka se ohyba dolu."""
        R = np.array(Matrix.Rotation(uhel, 3, "Z") @ Matrix.Rotation(zkrut, 3, "Y") @ Matrix.Rotation(zdvih, 3, "X"))
        V, C, U = [], [], []
        ohyb = r.uniform(-.12, .12)
        for i in range(rad + 1):
            t = i / rad
            w = sirka(t)
            for k in (-1, -.5, 0, .5, 1):
                q = v(k * w + ohyb * t * t, t, -prohyb * t * t * .8 - .22 * abs(k) * w + naklon * k * w) * L
                V.append(p + R @ q); C.append(barva); U.append((k, t))
        F = [(5 * i + j, 5 * i + j + 1, 5 * i + j + 6, 5 * i + j + 5) for i in range(rad) for j in range(4)]
        self.pridej(V, F, C, U)

    def stonek(self, body, r0, r1, barva):
        V, F = [], []
        for i, p in enumerate(body):
            t = jed(np.array(body[min(i + 1, len(body) - 1)]) - np.array(body[max(i - 1, 0)])); s = v(-t[1], t[0], 0)
            q = lerp(r0, r1, i / (len(body) - 1))
            V += [p - s * q, p + UP * q, p + s * q]
        for i in range(len(body) - 1):
            F += [(3 * i, 3 * i + 1, 3 * i + 4, 3 * i + 3), (3 * i + 1, 3 * i + 2, 3 * i + 5, 3 * i + 4)]
        self.pridej(V, F, [barva] * len(V), [(0, 5)] * len(V))

    def jehlice(self, p, d, L, w, barva):
        s = jed(np.cross(d, UP) + 1e-6) * w
        V = [p - s * .7, p + s * .7, p + d * L * .6 + s, p + d * L, p + d * L * .6 - s]
        self.pridej(V, [(0, 1, 2, 3, 4)], [barva] * 2 + [tuple(np.array(barva) * 1.12)] * 3, [(0, 5)] * 5)


def dubovy(t):
    lal = .5 + .5 * math.cos(t * math.pi * 2 * 4.2 - .6)
    return (.10 + .25 * math.sin(math.pi * min(1, t * .98 + .02) ** 1.35) ) * (.62 + .38 * lal) * min(1, (1.02 - t) * 7) if t > .04 else .02


def lipovy(t):
    return .46 * (math.sin(math.pi * min(1, t ** .55)) ** .75) * (1 + .05 * math.cos(t * 75)) * (1 - .25 * t) + .004


def brizovy(t):
    return .37 * (min(1, t / .27) ** .7 if t < .27 else ((1 - t) / .73) ** .95) * (1 + .09 * math.cos(t * 62)) + .004


DRUHY = {  # tvar, delka listu v bunce, barvy bunek tmava -> slunecni, listu na vyhonku, vyhonku
    "list_dub": (dubovy, .165, [(70, 92, 40), (88, 114, 46), (104, 130, 52), (128, 150, 62)], 9, 12),
    "list_lipa": (lipovy, .15, [(68, 98, 42), (86, 124, 48), (104, 142, 54), (132, 164, 66)], 9, 12),
    "list_briza": (brizovy, .125, [(74, 100, 44), (106, 134, 56), (128, 152, 62), (156, 174, 78)], 10, 12),
}


def olistena(druh, i, r):
    tvar, L, barvy, nl, nv = DRUHY[druh]
    w = Vetvicka()
    zakl = np.array(barvy[i], float)
    drevo = (92, 76, 54)
    hl = [v(.5 + .035 * math.sin(t * 3 + i), .01 + .80 * t, 0) for t in np.linspace(0, 1, 8)]
    w.stonek(hl, .009, .003, drevo)
    def listek(p, u, k=1.0):
        jas = r.gauss(1, .10); od = r.gauss(0, 1)
        b = zakl * jas * np.array([1 + .05 * od, 1, 1 - .05 * od])
        w.list(p + UP * r.uniform(-.05, .09), u, L * k * r.uniform(.78, 1.15), tvar, tuple(b), r, zdvih=r.gauss(.05, .28), zkrut=r.gauss(0, .38), prohyb=r.uniform(.1, .5))
    for j in range(nv):
        t = (j + .4) / nv
        p0 = hl[0] + (hl[-1] - hl[0]) * t + v(.03 * math.sin(t * 3 + i), 0, 0)
        st = 1 if j % 2 else -1
        uh = st * lerp(1.25, .42, t) + r.gauss(0, .12)      # vyhonky u paty do stran, u spicky dopredu
        dl = lerp(.36, .21, t ** 1.6) * r.uniform(.8, 1.12)
        body = [p0 + v(math.sin(uh * (1 - .25 * s)), math.cos(uh * (1 - .25 * s)), 0) * dl * s for s in np.linspace(0, 1, 5)]
        w.stonek(body, .005, .002, drevo)
        for k in range(nl):
            s = (k + .7) / nl
            p = body[0] + (body[-1] - body[0]) * s
            listek(p, -(uh + (1 if k % 2 else -1) * r.uniform(.5, 1.15) * (1 - .55 * s)), lerp(1.0, .82, s))
        listek(body[-1], -(uh + r.gauss(0, .2)), .95)
    for _ in range(3):
        listek(hl[-1], r.gauss(0, .5))
    return w


def jehlicnata(i, r):
    """Bunky 0-2: vejirovita snitka (tmava, stredni, svetla). 3-5: zaves visicich vetvicek (tmavy, stredni, svetly)."""
    w = Vetvicka()
    A = 2 / 3
    zakl = np.array([(54, 76, 44), (72, 98, 50), (98, 122, 58)][i % 3], float)
    drevo = (88, 68, 48)
    def prut(p0, uh, dl, k=1.0, ohyb=0.0):
        n = max(5, int(dl / .0125))
        body = []
        p = np.array(p0, float)
        for q in range(n + 1):
            body.append(p.copy()); a = uh + ohyb * q / n
            p = p + v(math.sin(a), math.cos(a), 0) * dl / n
        w.stonek(body, .0045, .002, drevo)
        jas = r.gauss(1, .09)
        for q in range(n + 1):
            a = uh + ohyb * q / n; f = q / n
            for st, zv in ((-1, 0), (1, 0), (-1, .5), (1, .5), (0, .3)):
                b = a + st * r.uniform(.62, 1.0)
                d = jed(v(math.sin(b), math.cos(b), zv + r.uniform(-.1, .2)))
                lesk = (1 + .30 * f) * jas * r.uniform(.86, 1.14) * (1.0 if zv else .80)
                w.jehlice(body[q] + UP * (.006 + .01 * zv), d, .058 * k * (1 - .35 * f) * r.uniform(.75, 1.15), .0033, tuple(zakl * lesk))
        return body
    if i < 3:
        hl = prut((A / 2, .0, .01), r.uniform(-.05, .05), .93, 1.0, r.uniform(-.1, .1))
        nv = 17
        for j in range(nv):
            t = .04 + .86 * j / nv
            st = 1 if j % 2 else -1
            dl = .34 * (math.sin(math.pi * min(1, .18 + .80 * t)) ** .8) * r.uniform(.72, 1.12)
            uh = st * lerp(1.12, .72, t) + r.gauss(0, .07)
            q = prut(hl[int(t * (len(hl) - 1))] + UP * r.uniform(-.02, .02), uh, dl, .95, -st * .30)
            if dl > .2:
                for s2 in (-1, 1):
                    prut(q[len(q) // 2], uh + s2 * .62, dl * .42, .85)
    else:
        n = 9
        for j in range(n):
            x = A * (.10 + .80 * j / (n - 1)) + r.gauss(0, .012)
            dl = r.uniform(.55, .92)
            q = prut((x, 0, r.uniform(0, .05)), r.gauss(0, .06), dl, 1.0, r.gauss(0, .16))
            for s2 in (-1, 1):
                k = r.randint(len(q) // 5, len(q) // 2)
                prut(q[k], s2 * r.uniform(.32, .55), dl * r.uniform(.28, .45), .9, -s2 * .3)
    return w


def kapradina(i, r):
    w = Vetvicka()
    if i < 2:  # list kapradi: hlavni zebro, zuzujici se listecky s vlastnimi zoubky; sirka bunky .5
        zakl = np.array([(64, 98, 38), (94, 130, 48)][i], float)
        w.stonek([v(.25 + .01 * math.sin(3 * t), .98 * t, 0) for t in np.linspace(0, 1, 12)], .009, .002, (122, 122, 62))
        n = 26
        for j in range(n):
            t = .10 + .87 * j / n
            dl = .235 * min(1, (t - .04) / .22) ** .7 * (1 - t) ** .62 * 1.18
            for st in (-1, 1):
                b = zakl * r.gauss(1, .06) * (1 + .22 * t)
                w.list(v(.25, t, .01), -st * lerp(1.42, .85, t), dl * r.uniform(.93, 1.05), lambda q: .115 * (1 - q) ** .6 * (1 + .38 * math.cos(q * 58)) * min(1, q * 9 + .3), tuple(b), r, prohyb=.12, zkrut=r.gauss(0, .15), rad=30)
    else:      # trs travy, sirka bunky 1
        for j in range(52):
            x = .5 + r.gauss(0, .13); uh = (x - .5) * 1.5 + r.gauss(0, .16); dl = r.uniform(.45, .98) * (1 - .5 * abs(x - .5))
            b = np.array((104, 134, 56), float) * r.uniform(.68, 1.22)
            pts = [v(mez(x + dl * (math.sin(uh) * s + .28 * math.copysign(1, uh) * s * s * abs(uh) * 1.4), .01, .99), dl * s, r.uniform(0, .02) + .01 * s) for s in np.linspace(0, 1, 9)]
            if pts[-1][0] in (.01, .99): continue
            V, F = [], []
            for q, p in enumerate(pts):
                hw = .017 * (1 - (q / 8) ** 2.2) + .0008
                V += [p - X_ * hw, p + X_ * hw]
            F = [(2 * q, 2 * q + 1, 2 * q + 3, 2 * q + 2) for q in range(8)]
            w.pridej(V, F, [tuple(b * lerp(.62, 1.15, q / 8)) for q in range(9) for _ in (0, 1)], [(0, 5)] * 18)
    return w


X_ = v(1, 0, 0)


def scena_textur():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = False
    sc.render.film_transparent = True; sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("s"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.92, .97, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .62
    s = bpy.data.lights.new("s", "SUN"); s.energy = 2.1; s.angle = .25; s.color = (1, .96, .86)
    o = bpy.data.objects.new("s", s); o.rotation_euler = (math.radians(-38), math.radians(-22), 0); sc.collection.objects.link(o)
    cam = bpy.data.objects.new("k", bpy.data.cameras.new("k")); cam.data.type = "ORTHO"; sc.collection.objects.link(cam); sc.camera = cam
    m = bpy.data.materials.new("list"); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = .55; b.inputs["Specular IOR Level"].default_value = .25
    a = n.new("ShaderNodeVertexColor"); a.layer_name = "Barva"
    uv = n.new("ShaderNodeUVMap"); uv.uv_map = "List"; sep = n.new("ShaderNodeSeparateXYZ"); l.new(uv.outputs[0], sep.inputs[0])
    def mat(op, x, y=None):
        q = n.new("ShaderNodeMath"); q.operation = op
        for i, z in enumerate((x, y)):
            if z is None: continue
            if isinstance(z, (int, float)): q.inputs[i].default_value = z
            else: l.new(z, q.inputs[i])
        return q.outputs[0]
    au = mat("ABSOLUTE", sep.outputs[0])
    zebro = mat("LESS_THAN", au, .07)
    bocni = mat("GREATER_THAN", mat("SINE", mat("MULTIPLY", mat("SUBTRACT", sep.outputs[1], mat("MULTIPLY", au, .13)), 46.0)), .93)
    zila = mat("MULTIPLY", mat("MAXIMUM", zebro, mat("MULTIPLY", bocni, .55)), mat("LESS_THAN", sep.outputs[1], 2.0))
    sv = mat("ADD", mat("SUBTRACT", 1.0, mat("MULTIPLY", mat("SUBTRACT", 1.0, au), 0.0)), mat("MULTIPLY", zila, .38))
    x = n.new("ShaderNodeVectorMath"); x.operation = "SCALE"; l.new(a.outputs[0], x.inputs[0]); l.new(sv, x.inputs["Scale"])
    l.new(x.outputs[0], b.inputs["Base Color"])
    return sc, cam, m


def krvaceni(A, kroku=48):
    """Roztahne barvu listi do pruhledna, at pri zmensovani textury nevznikaji svetle ani cerne lemy. Alfa se zostri."""
    rgb, a = A[..., :3].copy(), A[..., 3]
    plne = a > .5
    prum = rgb[plne].mean(0)
    vaha = plne.astype(float); rgb[~plne] = 0
    for _ in range(kroku):
        S, W = np.zeros_like(rgb), np.zeros_like(vaha)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            S += np.roll(rgb * vaha[..., None], (dx, dy), (0, 1)); W += np.roll(vaha, (dx, dy), (0, 1))
        nove = (vaha == 0) & (W > 0)
        rgb[nove] = S[nove] / W[nove][:, None]; vaha[nove] = 1
    rgb[vaha == 0] = prum
    return np.dstack([rgb, np.clip((a - .22) / .5, 0, 1)])


def uloz(jm, A):
    h, w = A.shape[:2]
    if A.shape[2] == 3:
        A = np.dstack([A, np.ones((h, w))])
    im = bpy.data.images.new(jm, w, h, alpha=True); im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(np.clip(A, 0, 1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(TEX, jm + ".png"); im.file_format = "PNG"; im.save()
    print("TEXTURA", jm, w, h, "kryti", round(float((A[..., 3] > .5).mean()), 3), flush=True)


def textury_listi(jen=None):
    for druh, (W, H, bunky) in ATLASY.items():
        if jen and druh not in jen:
            continue
        sc, cam, mat = scena_textur()
        cely = np.zeros((H, W, 4))
        for i, (x, y, w, h) in enumerate(bunky):
            r = random.Random(hash_(druh) + i)
            vet = jehlicnata(i, r) if druh == "jehlici" else kapradina(i, r) if druh == "kapradi" else olistena(druh, i, r)
            me = bpy.data.meshes.new("v"); me.from_pydata(vet.V, [], vet.F)
            me.polygons.foreach_set("use_smooth", [True] * len(vet.F))
            li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
            uv = me.uv_layers.new(name="List"); uv.data.foreach_set("uv", np.array(vet.U, np.float32)[li].ravel())
            ca = me.color_attributes.new("Barva", "FLOAT_COLOR", "POINT")
            C = linear(np.clip(np.array(vet.C) / 255, 0, 1)); ca.data.foreach_set("color", np.column_stack([C, np.ones(len(C))]).astype(np.float32).ravel())
            me.materials.append(mat); o = bpy.data.objects.new("v", me); sc.collection.objects.link(o)
            pw, ph = round(w * W), round(h * H)
            asp = pw / ph
            P = np.array(vet.V)  # vetvicka se zmensi tak, aby zadny list nepreryval okraj bunky; pata zustane dole uprostred
            stred = asp / 2
            pul = max(np.abs(P[:, 0] - (stred if druh != "list" else .5)).max(), 1e-6) if druh in ("jehlici", "kapradi") else np.abs(P[:, 0] - .5).max()
            osa = asp / 2 if druh in ("jehlici", "kapradi") else .5
            k = min(.485 * asp / pul, .985 / P[:, 1].max())
            okno_h = 1 / k
            cam.data.ortho_scale = okno_h * max(1, asp); cam.data.sensor_fit = "VERTICAL" if asp < 1 else "HORIZONTAL"
            cam.location = (osa, okno_h / 2, 3)
            sc.render.resolution_x, sc.render.resolution_y = pw, ph
            c = os.path.join(bpy.app.tempdir, "b.png"); sc.render.filepath = c
            bpy.ops.render.render(write_still=True)
            im = bpy.data.images.load(c); im.alpha_mode = "CHANNEL_PACKED"
            B = np.empty(pw * ph * 4, np.float32); im.pixels.foreach_get(B); bpy.data.images.remove(im)
            B = krvaceni(B.reshape(ph, pw, 4))
            B[[0, 1, -1, -2], :, 3] *= 0 if druh != "jehlici" else 1; B[-2:, :, 3] = 0; B[:, [0, 1, -1, -2], 3] = 0
            cely[round(y * H):round(y * H) + ph, round(x * W):round(x * W) + pw] = B
            bpy.data.objects.remove(o)
        uloz(druh, cely)


hash_ = lambda s: sum(ord(c) * 31 ** i for i, c in enumerate(s)) % 100003

# ================================================================== KURA: dlazdicove textury spocitane v numpy


def psum(W, H, fx, fy, seme, oktavy=4, utlum=.5):
    """Periodicky sum (mrizka se opakuje presne na okraji). Vraci priblizne -1..1."""
    rng = np.random.default_rng(seme)
    Y, X = np.mgrid[0:H, 0:W]; ven = np.zeros((H, W)); s, celk = 1.0, 0
    for _ in range(oktavy):
        G = rng.uniform(-1, 1, (fy, fx))
        x, y = X / W * fx, Y / H * fy
        i, j = x.astype(int), y.astype(int); u, w = x - i, y - j
        u, w = u * u * (3 - 2 * u), w * w * (3 - 2 * w)
        i2, j2 = (i + 1) % fx, (j + 1) % fy
        ven += s * ((G[j, i] * (1 - u) + G[j, i2] * u) * (1 - w) + (G[j2, i] * (1 - u) + G[j2, i2] * u) * w)
        celk += s; s *= utlum; fx *= 2; fy *= 2
    return ven / celk * 1.6


def bunky(W, H, nx, ny, seme, wx, wy, kostrb=.9):
    """Periodicky Voronoi v dlazdici: vraci (F2 - F1, nahodne cislo bunky). wx, wy = zkrouceni souradnic."""
    rng = np.random.default_rng(seme)
    P = np.array([((i + .5 * (j % 2) + .5 + rng.uniform(-.5, .5) * kostrb) / nx, (j + .5 + rng.uniform(-.5, .5) * kostrb) / ny) for j in range(ny) for i in range(nx)])
    id_ = rng.uniform(0, 1, len(P))
    Y, X = np.mgrid[0:H, 0:W]; X, Y = X / W + wx, Y / H + wy
    f1, f2, kdo = np.empty((H, W)), np.empty((H, W)), np.empty((H, W))
    for a in range(0, H, 64):
        dx = X[a:a + 64, :, None] - P[:, 0]; dy = Y[a:a + 64, :, None] - P[:, 1]
        dx -= np.round(dx); dy -= np.round(dy)
        d = np.sqrt((dx * nx) ** 2 + (dy * ny) ** 2)
        k = np.argpartition(d, 1, axis=2)[..., :2]; q = np.sort(np.take_along_axis(d, k, 2), axis=2)
        f1[a:a + 64], f2[a:a + 64] = q[..., 0], q[..., 1]; kdo[a:a + 64] = id_[d.argmin(2)]
    return f2 - f1, kdo


def osvetli(H_, sila):
    """Mekke stinovani z vysky, svetlo shora zleva."""
    gx = np.roll(H_, -1, 1) - np.roll(H_, 1, 1); gy = np.roll(H_, -1, 0) - np.roll(H_, 1, 0)
    n = np.dstack([-gx * sila, -gy * sila, np.ones_like(H_)]); n /= np.linalg.norm(n, axis=2)[..., None]
    return n @ jed(v(-.45, .55, .75))


ss = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
mich = lambda a, b, t: np.asarray(a, float) * (1 - t[..., None]) + np.asarray(b, float) * t[..., None]


def textury_kury():
    W, H = 512, 1024
    # dub a lipa: podelne hrebeny oddelene klikatymi rysami
    wx = .05 * psum(W, H, 4, 5, 1) + .012 * psum(W, H, 14, 20, 2); wy = .07 * psum(W, H, 7, 3, 3)
    d, kdo = bunky(W, H, 8, 9, 4, wx, wy, 1.7); d2, _ = bunky(W, H, 16, 26, 5, wx * 1.5, wy, 1.4)
    vys = ss(d, .02, .42) * .75 + ss(d2, 0, .3) * .15 + .16 * psum(W, H, 24, 40, 6)
    sv = osvetli(vys, 9)
    C = mich((82, 68, 56), (134, 116, 96), ss(vys, .05, .95)); C = mich(C, (120, 116, 94), ss(psum(W, H, 3, 4, 7), .1, .9) * .45)
    C = mich(C, (96, 112, 66), ss(psum(W, H, 5, 7, 8), .45, 1) * ss(vys, .4, .9) * .5)   # lisejnik
    uloz("kura_dub", np.clip(C / 255 * (.70 + .42 * sv + .10 * (kdo - .5))[..., None], 0, 1))
    # smrk: drobne odlupujici se supiny, hnedoseda do cervena
    wx = .03 * psum(W, H, 6, 10, 11) ; wy = .02 * psum(W, H, 6, 10, 12)
    d, kdo = bunky(W, H, 15, 21, 13, wx, wy, 1.5)
    vys = ss(d, .0, .22) * .34 + .34 * kdo + .34 * psum(W, H, 22, 34, 14) + .12
    C = mich((70, 55, 46), (134, 110, 92), ss(vys, .1, .95)); C = mich(C, (126, 118, 108), ss(psum(W, H, 4, 5, 15), 0, .8) * .5)
    uloz("kura_smrk", np.clip(C / 255 * (.64 + .50 * osvetli(vys, 8))[..., None], 0, 1))
    # briza: bila kura, vodorovne carky, tmave rozpraskane skvrny
    sum1 = psum(W, H, 3, 9, 21); vlak = psum(W, H, 5, 90, 22, 3)
    C = mich((226, 221, 208), (243, 241, 233), ss(sum1, -.6, .6)); C = mich(C, (206, 188, 164), ss(vlak, .25, 1.1) * .55)
    rng = np.random.default_rng(23); Y, X = np.mgrid[0:H, 0:W]
    tma = np.zeros((H, W)); krk = psum(W, H, 20, 60, 24); krk2 = psum(W, H, 9, 26, 25)
    for _ in range(95):  # carky
        x, y, a, b = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(10, 46), rng.uniform(1.6, 4.2)
        dx = (X - x + W / 2) % W - W / 2; dy = (Y - y + H / 2) % H - H / 2
        tma = np.maximum(tma, ss(1.25 - np.sqrt((dx / a) ** 2 + ((dy + .004 * dx * dx / a) / b) ** 2) + .25 * krk, 0, .35) * rng.uniform(.55, .95))
    for _ in range(11):  # vetsi cerne skvrny se stribrnym okolim
        x, y, a, b = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(34, 95), rng.uniform(12, 30)
        dx = (X - x + W / 2) % W - W / 2; dy = (Y - y + H / 2) % H - H / 2
        e = 1 - np.sqrt((dx / a) ** 2 + ((dy - .35 * np.abs(dx)) / b) ** 2) + .5 * krk2 + .22 * krk
        C = mich(C, (188, 180, 168), ss(e, -.45, .1) * .7); tma = np.maximum(tma, ss(e, .05, .3))
    vys = psum(W, H, 10, 50, 26) * .3 - tma * .5
    C = mich(C, (46, 41, 38), tma)
    uloz("kura_briza", np.clip(C / 255 * (.80 + .26 * osvetli(vys, 4))[..., None], 0, 1))

# ================================================================== GEOMETRIE


class Sit:
    """Trojuhelniky s uv po rozich a normalou po bodech."""

    def __init__(self):
        self.V, self.F, self.U, self.N = [], [], [], []

    def karta(self, p, d, n, L, W, bunka, N, sklad=.22, svis=0.0, delky=1, r=None, zrcad=False):
        """Karta z paty p ve smeru d, lic ke smeru n. Prelozena podel osy (sklad) a prohnuta dolu (svis). 4 * delky trojuhelniky, sklad None = 2."""
        d = jed(d); n = n - (n @ d) * d
        n = jed(n) if np.linalg.norm(n) > 1e-3 else jed(np.cross(d, v(.3, .5, .8)))
        s = np.cross(d, n)
        x, y, w, h = bunka
        pr = (-.5, .5) if sklad is None else (-.5, 0, .5)
        o = len(self.V); m = len(pr)
        for i in range(delky + 1):
            t = i / delky
            for q in pr:
                self.V.append(p + d * L * t + s * W * q - n * (0 if sklad is None else sklad * W * abs(q) * 2 * .5) - UP * svis * L * t * t)
                self.N.append(N)
        uv = lambda i, j: (x + w * (.004 + .992 * ((.5 - pr[j]) if zrcad else (.5 + pr[j]))), y + h * (.002 + .994 * i / delky))
        for i in range(delky):
            for j in range(m - 1):
                a, b, c, e = (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)
                for tri in ((a, b, c), (a, c, e)):
                    self.F.append(tuple(o + q[0] * m + q[1] for q in tri)); self.U += [uv(*q) for q in tri]

    def trubka(self, body, strany, opak, dlazdice, koreny=None, seme=0, vicko=True):
        """body = [(x, y, z, r)]. opak = kolikrat se kura vejde dokola, dlazdice = delka jedne dlazdice ve studech."""
        rady, a, dl = [], None, 0.0
        for i, k in enumerate(body):
            k = np.array(k, float)
            t = jed(np.array(body[min(i + 1, len(body) - 1)][:3], float) - np.array(body[max(i - 1, 0)][:3], float))
            if koreny and i == 0:
                t = UP
            a = jed(np.cross(t, v(0, 1, 0) if abs(t[1]) < .9 else X_) if a is None else a - (a @ t) * t)
            b = np.cross(t, a)
            if i:
                dl += np.linalg.norm(k[:3] - np.array(body[i - 1][:3]))
            rada = []
            for j in range(strany):
                u = 2 * math.pi * j / strany
                sm = a * math.cos(u) + b * math.sin(u)
                r = k[3] * (1 + .09 * noise.noise(Vector(k[:3] * .5 + sm * 1.3) + Vector((seme, 0, 0))))
                if koreny:
                    n, sila, h0 = koreny
                    h = max(0, k[2])
                    r += k[3] * sila * math.exp(-h / h0) * (.25 + .9 * max(0, math.cos(n * u / 1.0 + seme + .8 * math.sin(u + seme))) ** 1.4)
                rada.append(len(self.V)); self.V.append(k[:3] + sm * r); self.N.append(sm)
            rady.append((rada, dl / dlazdice))
        for (p, v0), (q, v1) in zip(rady, rady[1:]):
            for j in range(strany):
                k = (j + 1) % strany; u0, u1 = opak * j / strany, opak * (j + 1) / strany
                self.F += [(p[j], p[k], q[k]), (p[j], q[k], q[j])]
                self.U += [(u0, v0), (u1, v0), (u1, v1), (u0, v0), (u1, v1), (u0, v1)]
        for rada, vv in (rady[0], rady[-1]) if vicko else ():
            f = list(rada) if rada is rady[-1][0] else list(rada[::-1])
            for i in range(1, strany - 1):
                self.F.append((f[0], f[i], f[i + 1])); self.U += [(0, vv), (.1, vv), (.05, vv + .03)]


def krivka(body, n):
    P = [np.array(b, float) for b in body]; P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    ven = []
    for i in range(n):
        u = i / (n - 1) * (len(body) - 1); k = min(int(u), len(body) - 2); t = u - k
        a, b, c, d = P[k:k + 4]
        ven.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return ven


def fibon(n, r, rozptyl=.16):
    f0 = r.uniform(0, 6.28)
    for i in range(n):
        z = 1 - 2 * (i + .5) / n; f = f0 + i * 2.39996; q = math.sqrt(1 - z * z)
        yield jed(v(q * math.cos(f), q * math.sin(f), z) + v(*[r.gauss(0, rozptyl) for _ in range(3)]))


def nahodny(r):
    return jed(v(r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1)))


def listnac(seme, osa, koruna, chomacu, rozestup, polomer, limbu, od, karet, L, bunky, kmen, koreny, kura, svis=.15, tenke=1.0):
    """osa = kmen [(x, y, z, r)], koruna = (stred, polomery, zplosteni spodku), limbu = hlavnich vetvi, od = vyska prvni a posledni vetve.
    Nejdriv se rozhodi chomace listi po obalu koruny, pak k nim dorostou vetve, a teprve pak se chomace olisti kartami."""
    r = random.Random(seme)
    S, A, dno = v(*koruna[0]), v(*koruna[1]), koruna[2]
    ch = []
    pokus = 0
    while len(ch) < chomacu and pokus < 6000:
        pokus += 1
        s = nahodny(r)
        q = s * A * r.uniform(.45, .88) ** .6 * (1 + .30 * noise.noise(Vector(s * 1.7) + Vector((seme, 0, 0))))
        if q[2] < 0:
            q[2] *= dno
        p = S + q; rr = polomer * r.uniform(.8, 1.22)
        if all(np.linalg.norm((p - c) * v(1, 1, 1.25)) > rozestup * (1 - pokus / 9000) for c, _ in ch):
            ch.append((p, rr))
    drevo, listi = Sit(), Sit()
    K = krivka(osa, kmen[0])
    z0 = K[0][2]
    K = [K[0]] + [np.append(lerp(K[0][:3], K[1][:3], t), lerp(K[0][3], K[1][3], t)) for t in (.2, .5)] + K[1:]
    drevo.trubka(K, kmen[1], *kura, koreny=koreny, seme=seme)
    jemna = krivka(osa, 80)
    # hlavni vetve: chomace se rozdeli podle smeru
    f0 = r.uniform(0, 6.28); skup = [[] for _ in range(limbu)]
    vrch = []
    for c in ch:
        q = c[0] - S
        if math.hypot(q[0] / A[0], q[1] / A[1]) < .33 and q[2] > 0:
            vrch.append(c); continue
        skup[int(((math.atan2(q[1], q[0]) - f0) % 6.2832) / 6.2832 * limbu) % limbu].append(c)
    def vetev(a, b, r0, r1, n, strany, prohnuti, vlna):
        d = b - a; dl = np.linalg.norm(d); vod = v(d[0], d[1], 0)
        m1 = a + d * .33 + vod * .12 - UP * prohnuti * dl + v(r.gauss(0, vlna), r.gauss(0, vlna), r.gauss(0, vlna)) * dl
        m2 = a + d * .68 + vod * .03 - UP * prohnuti * .5 * dl + v(r.gauss(0, vlna), r.gauss(0, vlna), r.gauss(0, vlna)) * dl
        k = krivka([(*a, r0), (*m1, lerp(r0, r1, .38)), (*m2, lerp(r0, r1, .72)), (*b, r1)], n)
        drevo.trubka(k, strany, 2 if r0 > .4 else 1, kura[1] * (.8 if r0 > .4 else .5), seme=seme + r0, vicko=False)
        return krivka([(*a, r0), (*m1, lerp(r0, r1, .38)), (*m2, lerp(r0, r1, .72)), (*b, r1)], 24)
    na_kmeni = lambda z: min(jemna, key=lambda k: abs(k[2] - z))
    for i, sk in enumerate(skup):
        if not sk:
            continue
        cil = np.mean([c[0] for c in sk], 0); cil = lerp(cil, max(sk, key=lambda c: np.linalg.norm((c[0] - S)[:2]))[0], .45)
        z = lerp(od[0], od[1], ((i * .618) % 1)); k = na_kmeni(min(z, cil[2] - 1.0)); k = na_kmeni(k[2] - 1.3 * k[3])  # zacina hloubeji v kmeni, aby plynule vyrustala
        r0 = k[3] * (.50 + .10 * min(3, len(sk)) / 3) * tenke
        hl = vetev(k[:3], cil, r0, r0 * .22, 5, 6, .05, .03)
        for c, rr in sk:
            if np.linalg.norm(c - cil) < 1.2:
                continue
            j = min(range(7, 21), key=lambda q: np.linalg.norm(hl[q][:3] - c) + .12 * abs(q - 10))
            vetev(hl[j][:3], c, hl[j][3] * .72, .04, 4, 3, .02, .05)
    for c, rr in vrch:
        k = na_kmeni(min(c[2] - 2.0, osa[-1][2] - .5)); vetev(k[:3], c, k[3] * .6, .04, 4, 3, .0, .04)
    # listi
    zmin, zmax = min(c[2] - q for c, q in ch), max(c[2] + q for c, q in ch)
    vaha = sum(q ** 2 for _, q in ch)
    for ci, (c, rr) in enumerate(ch):
        ven_k = jed((c - S) / A)
        for s in fibon(max(6, round(karet * rr ** 2 / vaha)), r):
            hl = r.uniform(.30, .92)
            p = c + s * rr * hl * v(1, 1, .82)
            ven = jed(s * .8 + ven_k * .55 + UP * .1)
            tec = nahodny(r); tec = jed(tec - (tec @ ven) * ven)
            d = jed(tec * .75 + ven * r.uniform(.15, .75) - UP * (svis + r.uniform(0, .25)))
            # vetsina karet stoji spis svisle, aby je hrac ze zeme nevidel z hrany; zbytek lezi a zakryva pohled zespodu
            stoji = r.random() < .62
            n = jed(ven * v(1, 1, .25) + nahodny(r) * .35 if stoji else ven * .5 + UP * .9 + nahodny(r) * .4)
            if stoji and ven[2] > .3:
                d = jed(d + UP * ven[2] * .9)
            slun = .34 * (p[2] - zmin) / (zmax - zmin) + .26 * (s[2] * .5 + .5) + .24 * hl + .16 * mez(np.linalg.norm((p - S) / A)) + r.gauss(0, .06)
            b = 0 if slun < .43 else 1 if slun < .555 else 2 if slun < .68 else 3
            N = jed(s * .75 + jed((p - S) / A + UP * .25) * .8 + UP * .25)
            k = L * r.uniform(.78, 1.22)
            listi.karta(p - d * k * .40, d, n, k, k * r.uniform(.9, 1.05), bunky[b], N, sklad=None if hl < .55 else r.uniform(.25, .5), svis=r.uniform(.05, .22), zrcad=r.random() < .5)
    return dict(kmen=drevo, listi=listi)


def smrk(seme, H, R, z0, boughu, naklon, kmen_r, ker_od=.0):
    r = random.Random(seme)
    osa_ = lambda z: v(naklon[0] * (max(z, 0) / H) ** 1.7 + .18 * math.sin(z * .24), naklon[1] * (max(z, 0) / H) ** 1.7 + .15 * math.sin(z * .19 + 1) - .126, z)
    polo = lambda z: max(.05, kmen_r * (1 - mez(z / H)) ** .9)
    drevo, listi = Sit(), Sit()
    drevo.trubka([(*osa_(z)[:2], z, polo(z) * (1.05 if z < 0 else 1)) for z in (-ZAPUSTENI, .35, 1.0, 2.4, H * .2, H * .45, H * .72, H * .96)], 9, 2, 5.0, koreny=(5, .75, .9), seme=seme)
    B = sestiny
    f = r.uniform(0, 6)
    for i in range(boughu):
        t = ((i + .5) / boughu) ** 1.22                  # dole hustsi
        z = z0 + (H * .955 - z0) * t + r.gauss(0, .22)
        f += 2.39996 + r.gauss(0, .22)
        obrys = (1 - t) ** .80 * (1 - .22 * math.exp(-t / .05))
        l = (R * obrys + H * .030) * r.uniform(.70, 1.13) * (1 + .14 * math.sin(3 * f + seme))
        o = osa_(z); ven = v(math.cos(f), math.sin(f), 0); bok = v(-ven[1], ven[0], 0)
        pokles = lerp(.42, -.30, t ** .75) + r.gauss(0, .07)   # dole vetve visi, u vrcholu mirne nahoru
        d1 = jed(ven - UP * pokles); d2 = jed(ven - UP * (pokles - .30))   # spicky se zvedaji
        a = o + ven * polo(z) * .5; b = a + d1 * l * .55; c = b + d2 * l * .45
        slun = .50 * t + r.uniform(0, .42) + .10 * math.cos(f - .5)
        svet = 0 if slun < .22 else 1 if slun < .56 else 2
        N0 = jed(ven * .85 + UP * .55)
        sir = l * r.uniform(.50, .62) + .35
        if l > R * .5 and i % 3 == 0:
            drevo.trubka([(*a, .10 + .012 * l), (*(a + d1 * l * .35), .06), (*(a + d1 * l * .55), .02)], 3, 1, 3.0, vicko=False)
        # hlavni snitka: strecha ze dvou delek
        x, y, w, h = B[svet]
        base = len(listi.V)
        for q, (p, dd) in enumerate(((a, d1), (b, d1), (c, d2))):
            for k in (-.5, 0, .5):
                listi.V.append(p + bok * sir * k - UP * abs(k) * sir * .55); listi.N.append(jed(N0 + bok * k * .7))
        ko = (0, .55, 1)
        for q in range(2):
            for k in range(2):
                A_, B_, C_, D_ = (q, k), (q, k + 1), (q + 1, k + 1), (q + 1, k)
                for tri in ((A_, B_, C_), (A_, C_, D_)):
                    listi.F.append(tuple(base + e[0] * 3 + e[1] for e in tri)); listi.U += [(x + w * (.01 + .98 * e[1] / 2), y + h * (.003 + .99 * ko[e[0]])) for e in tri]
        # visici zavesy pod vetvi: jedna podel, jedna napric u konce
        visi = min(2.6, l * .42) * r.uniform(.8, 1.2) + .35
        tz = max(0, svet - (r.random() < .6))
        kd = jed(-UP + ven * .10)
        listi.karta(a + d1 * l * .50 + UP * .06, kd, jed(bok + ven * r.uniform(-.35, .35)), visi, l * .85, B[3 + tz], jed(ven * .9 + UP * .25), sklad=None, zrcad=r.random() < .5)
        listi.karta(a + d1 * l * .60 + UP * .05, jed(-UP + ven * .35), ven, visi * .95, sir * 1.05, B[3 + svet], N0, sklad=None, zrcad=r.random() < .5)
        # u kmene, aby koruna nebyla pruhledna skrz
        listi.karta(a + d1 * l * .22 + UP * .1, jed(-UP + ven * .2), jed(ven + bok * r.uniform(-.5, .5)), visi, l * .42 + .5, B[3 + max(0, svet - 1)], N0, sklad=None, zrcad=r.random() < .5)
        if l > R * .30:  # postranni snitky vyplni mezery mezi vetvemi
            for st in (-1, 1):
                sm = jed(ven * .72 + bok * st * .75 - UP * (pokles + .22))
                listi.karta(a + d1 * l * r.uniform(.22, .42), sm, jed(UP + ven * .5 + bok * st * .3), l * .55, l * .40, B[max(0, svet - (st > 0))], jed(N0 + bok * st * .4), sklad=None)
    # vrcholek
    q = osa_(H * .93)
    for i in range(5):
        f = i * 1.2566; ven = v(math.cos(f), math.sin(f), 0)
        listi.karta(q, jed(UP + ven * .55), jed(ven - UP * .3), H * .05, H * .030, B[2], jed(ven + UP), sklad=None)
    for f in (0, 1.57):
        listi.karta(osa_(H * .945), UP, v(math.cos(f), math.sin(f), 0), H * .055, H * .022, B[2], jed(UP + v(math.cos(f), math.sin(f), 0)), sklad=None)
    return dict(kmen=drevo, listi=listi)


def ker():
    r = random.Random(6)
    drevo, listi = Sit(), Sit()
    ch = [(v(1.35, .3, 1.55), 1.15), (v(-1.3, .75, 1.45), 1.15), (v(.05, -1.35, 1.4), 1.1), (v(.25, .35, 2.75), 1.1), (v(.5, 1.5, 1.2), .95), (v(-1.0, -1.0, 1.9), .95)]
    for c, _ in ch:
        drevo.trubka([(c[0] * .12, c[1] * .12, -ZAPUSTENI, .10), (*(c * v(.45, .45, .6)), .07), (*c, .03)], 4, 1, 2.0, vicko=False)
    S = v(0, 0, .8)
    for c, rr in ch:
        for s in fibon(26, r):
            hl = r.uniform(.4, .98); p = c + s * rr * hl
            if p[2] < .25:
                continue
            ven = jed(s * .8 + jed(c - S) * .5); tec = nahodny(r); tec = jed(tec - (tec @ ven) * ven)
            d = jed(tec * .7 + ven * r.uniform(.3, .9) + UP * .1)
            slun = .42 * p[2] / 3.8 + .28 * (s[2] * .5 + .5) + .26 * hl + r.gauss(0, .06)
            b = 0 if slun < .40 else 1 if slun < .55 else 2 if slun < .72 else 3
            k = r.uniform(1.15, 1.7)
            listi.karta(p - d * k * .45, d, jed(ven + UP * .4 + nahodny(r) * .4), k, k, ctvrtky[b], jed(s + jed(p - S) + UP * .3), sklad=r.uniform(.25, .5), svis=.12, zrcad=r.random() < .5)
    return dict(kmen=drevo, listi=listi)


def kapradi():
    r = random.Random(9)
    listi = Sit()
    B = ATLASY["kapradi"][2]
    for i in range(22):
        f = i * 2.39996 + r.uniform(-.2, .2); vn = i >= 11
        ven = v(math.cos(f), math.sin(f), 0); bok = v(-ven[1], ven[0], 0)
        L = r.uniform(2.5, 3.2) if not vn else r.uniform(2.2, 2.8); W = L * .40
        zv = r.uniform(.75, 1.05) if not vn else r.uniform(1.5, 2.1)
        x, y, w, h = B[1 if vn or r.random() < .35 else 0]
        p, a = ven * .08 - UP * .22, math.atan(zv); base = len(listi.V); m = 5
        for q in range(m + 1):
            t = q / m; sm = ven * math.cos(a) + UP * math.sin(a); nor = jed(UP * math.cos(a) - ven * math.sin(a))
            for k in (-.5, 0, .5):
                listi.V.append(p + bok * W * k - nor * abs(k) * W * .30); listi.N.append(jed(nor * .5 + UP * .8 + ven * .3 + bok * k * .5))
            p = p + sm * L / m; a -= r.uniform(.24, .36) if not vn else r.uniform(.22, .30)
        for q in range(m):
            for k in range(2):
                A_, B_, C_, D_ = (q, k), (q, k + 1), (q + 1, k + 1), (q + 1, k)
                for tri in ((A_, B_, C_), (A_, C_, D_)):
                    listi.F.append(tuple(base + e[0] * 3 + e[1] for e in tri)); listi.U += [(x + w * (.01 + .98 * e[1] / 2), y + h * (.004 + .99 * e[0] / m)) for e in tri]
    for i in range(6):
        f = r.uniform(0, 6.28); ven = v(math.cos(f), math.sin(f), 0); g = r.uniform(0, 3.14)
        listi.karta(ven * r.uniform(.1, 1.0) - UP * .25, jed(UP + ven * .22), v(math.cos(g), math.sin(g), 0), r.uniform(1.3, 2.1), r.uniform(1.4, 2.0), B[2], jed(UP + ven * .3), sklad=.12)
    return dict(listi=listi)

# ------------------------------------------------------------------ kamen: hruba sit + textura vypalena z podrobneho materialu


def tvar_kamene(s, stred, a, seme, jemnost=1.0):
    """Zaobleny balvan s lomovymi plochami."""
    rng = random.Random(seme); p = s.copy()
    for i in range(9):
        n = nahodny(rng); n[2] = abs(n[2]) * .8 if i % 3 else n[2]; n = jed(n); h = rng.uniform(.52, .80)
        d = p @ n - h
        if d > 0:
            p = p - n * d * .93
    q = Vector(p * 1.6) + Vector((seme, 0, 0))
    p = p * (1 + .13 * noise.noise(q) + .05 * jemnost * noise.noise(q * 2.9) + .02 * jemnost * noise.noise(q * 7))
    return v(*stred) + p * a


def kamen_site(pod):
    bm = bmesh.new()
    for stred, a, seme, u in (((0, 0, 1.05), v(2.15, 1.75, 1.95), 3, pod), ((2.0, -1.0, .28), v(1.05, .95, .85), 8, max(1, pod - 1)), ((-1.75, -1.15, .02), v(.62, .55, .5), 5, max(1, pod - 1))):
        q = bmesh.new(); bmesh.ops.create_icosphere(q, subdivisions=u, radius=1)
        for p in q.verts:
            w = tvar_kamene(jed(np.array(p.co)), stred, a, seme); w[2] = max(w[2], -ZAPUSTENI); p.co = w
        me = bpy.data.meshes.new("x"); q.to_mesh(me); q.free(); bm.from_mesh(me)
    return bm


def kamen(sbirka):
    """Vrati hotovy objekt; texturu kamen.png vypali Cycles (kamen + mech + zastineni)."""
    bm = kamen_site(3)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=.01)
    me = bpy.data.meshes.new("kamen_skala"); bm.to_mesh(me); bm.free()
    z = max(p.co.z for p in me.vertices)
    for p in me.vertices:
        if p.co.z > 0: p.co.z *= 3 / z
    ob = bpy.data.objects.new("kamen_skala", me); sbirka.objects.link(ob)
    dec = ob.modifiers.new("d", "DECIMATE"); dec.ratio = min(1, 770 / len(me.polygons)); dec.use_collapse_triangulate = True
    bpy.context.view_layer.update()
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.clear(); ob.data = me2; me2.name = "kamen_skala"
    me2.polygons.foreach_set("use_smooth", [True] * len(me2.polygons))
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(75), island_margin=.012); bpy.ops.object.mode_set(mode="OBJECT")
    ob.data.uv_layers[0].name = "UVMap"
    return ob


def vypal_kamen(ob):
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24
    im = bpy.data.images.new("kamen", 1024, 1024)
    m = bpy.data.materials.new("vypal"); m.use_nodes = True; n, l = m.node_tree.nodes, m.node_tree.links
    n.remove(n["Principled BSDF"]); em = n.new("ShaderNodeEmission"); l.new(em.outputs[0], n["Material Output"].inputs[0])
    geo = n.new("ShaderNodeNewGeometry")
    def sum_(sc_, det=6, ty="ShaderNodeTexNoise"):
        q = n.new(ty); q.inputs["Scale"].default_value = sc_; l.new(geo.outputs["Position"], q.inputs["Vector"])
        if ty == "ShaderNodeTexNoise": q.inputs["Detail"].default_value = det
        return q.outputs[0]
    def rampa(x, *body):
        q = n.new("ShaderNodeValToRGB"); l.new(x, q.inputs[0]); e = q.color_ramp.elements
        while len(e) < len(body): e.new(.5)
        for k, (p, c) in zip(e, body): k.position = p; k.color = (*[float(linear(z / 255)) for z in c], 1)
        return q.outputs[0]
    def smes(a, b, f, typ="MIX"):
        q = n.new("ShaderNodeMix"); q.data_type = "RGBA"; q.blend_type = typ
        vst = [i for i in q.inputs if i.type == "RGBA"]
        l.new(a, vst[0]); l.new(b, vst[1])
        if isinstance(f, float): q.inputs[0].default_value = f
        else: l.new(f, q.inputs[0])
        return [o for o in q.outputs if o.type == "RGBA"][0]
    def mat(op, x, y):
        q = n.new("ShaderNodeMath"); q.operation = op; q.use_clamp = op == "MULTIPLY_ADD"
        for i, z in enumerate((x, y)):
            if isinstance(z, (int, float)): q.inputs[i].default_value = z
            else: l.new(z, q.inputs[i])
        return q.outputs[0]
    sede = lambda a, b: ((a, a, a), (b, b, b))
    skala = rampa(sum_(1.1, 9), (.30, (104, 102, 98)), (.50, (142, 139, 131)), (.68, (172, 167, 155)))
    zrno = rampa(sum_(16, 5), (.32, (178, 178, 178)), (.62, (255, 255, 255)))
    pukl = n.new("ShaderNodeTexVoronoi"); pukl.feature = "DISTANCE_TO_EDGE"; pukl.inputs["Scale"].default_value = .75
    wa = n.new("ShaderNodeVectorMath"); wa.operation = "ADD"; ws = n.new("ShaderNodeTexNoise"); ws.inputs["Scale"].default_value = 1.6; ws.inputs["Detail"].default_value = 5
    l.new(geo.outputs["Position"], ws.inputs["Vector"]); l.new(geo.outputs["Position"], wa.inputs[0]); l.new(ws.outputs[1], wa.inputs[1]); l.new(wa.outputs[0], pukl.inputs["Vector"])
    rysy = rampa(pukl.outputs[0], (.0, (128, 126, 122)), (.022, (255, 255, 255)))
    c = smes(smes(skala, zrno, 1.0, "MULTIPLY"), rysy, .75, "MULTIPLY")
    lis = rampa(sum_(3.4, 4), (.60, (0, 0, 0)), (.66, (255, 255, 255)))
    c = smes(c, rampa(sum_(9, 3), (.4, (176, 178, 150)), (.6, (194, 190, 166))), mat("MULTIPLY", lis, .55))
    # hrany svetlejsi, kouty tmavsi
    c = smes(c, rampa(geo.outputs["Pointiness"], (.42, (150, 150, 150)), (.56, (255, 255, 255))), .8, "MULTIPLY")
    mech = rampa(sum_(7, 8), (.32, (62, 82, 32)), (.50, (98, 124, 44)), (.68, (142, 160, 66)))
    sep = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Normal"], sep.inputs[0])
    kde = mat("ADD", mat("ADD", sep.outputs[2], mat("MULTIPLY", mat("SUBTRACT", sum_(1.3, 6), .5), 1.5)), mat("MULTIPLY", mat("SUBTRACT", sum_(11, 4), .5), .5))
    maska = rampa(kde, (.62, (0, 0, 0)), (.76, (255, 255, 255)))
    lem = rampa(kde, (.46, (255, 255, 255)), (.62, (150, 152, 140)))
    c = smes(smes(c, lem, 1.0, "MULTIPLY"), mech, maska)
    ao = n.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 1.6; ao.samples = 16
    c = smes(c, rampa(ao.outputs["AO"], (.15, (104, 106, 110)), (.85, (255, 255, 255))), 1.0, "MULTIPLY")
    zem = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Position"], zem.inputs[0])
    c = smes(c, rampa(mat("ADD", mat("MULTIPLY", zem.outputs[2], .6), mat("MULTIPLY", sum_(2.5), .25)), (.05, (128, 126, 108)), (.55, (255, 255, 255))), 1.0, "MULTIPLY")
    em.inputs["Strength"].default_value = 3.0; l.new(c, em.inputs[0])
    t = n.new("ShaderNodeTexImage"); t.image = im; n.active = t; t.select = True
    ob.data.materials.clear(); ob.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="EMIT", margin=12)
    im.filepath_raw = os.path.join(TEX, "kamen.png"); im.file_format = "PNG"; im.save()
    print("TEXTURA kamen", flush=True)
    ob.data.materials.clear()

# ================================================================== KUSY


def dub():
    return listnac(12, [(0, 0, -ZAPUSTENI, 1.30), (.2, .05, 2.6, 1.08), (-.15, .25, 6.4, .98), (.35, .1, 11, .72), (.1, .5, 16, .42), (.5, .2, 21.5, .10)],
                   ((0, 0, 16.6), (11.6, 11.2, 8.6), .55), 30, 4.7, 3.0, 7, (6.6, 11.5), 590, 2.95, ctvrtky, (7, 11), (5, .95, 1.5), (4, 5.0))


def lipa():
    return listnac(33, [(0, 0, -ZAPUSTENI, .78), (-.15, .05, 2.2, .62), (.15, .1, 5, .55), (.05, .2, 9, .38), (.1, .1, 13, .22), (0, .2, 17, .06)],
                   ((0, 0, 12.0), (6.6, 6.5, 7.2), .80), 25, 3.3, 2.25, 6, (4.6, 9.5), 670, 2.2, ctvrtky, (7, 9), (5, .85, 1.0), (3, 4.5))


def briza():
    return listnac(41, [(0, 0, -ZAPUSTENI, .50), (.25, .05, 3, .42), (.05, -.15, 8, .35), (.5, .05, 14, .22), (.35, .15, 19, .11), (.6, 0, 23, .03)],
                   ((.3, 0, 15.6), (4.5, 4.4, 7.8), .92), 26, 2.7, 1.65, 7, (7.4, 17), 650, 1.85, ctvrtky, (9, 8), (4, .55, .8), (1, 7.0), svis=.75, tenke=.72)


KUSY = {  # jmeno: (funkce, vyska, limit, {cast: (textura, alfa)})
    "smrk_stihly": (lambda: smrk(3, 26, 4.3, 2.6, 122, (.8, -.3), .52), 26, 3000, dict(kmen=("kura_smrk", 0), listi=("jehlici", 1))),
    "smrk_kosaty": (lambda: smrk(11, 32, 7.0, 2.8, 132, (-.6, .5), .78), 32, 3000, dict(kmen=("kura_smrk", 0), listi=("jehlici", 1))),
    "dub": (dub, 26, 3000, dict(kmen=("kura_dub", 0), listi=("list_dub", 1))),
    "lipa": (lipa, 20, 3000, dict(kmen=("kura_dub", 0), listi=("list_lipa", 1))),
    "briza": (briza, 24, 3000, dict(kmen=("kura_briza", 0), listi=("list_briza", 1))),
    "ker": (ker, 4, 800, dict(kmen=("kura_dub", 0), listi=("list_lipa", 1))),
    "kapradi": (kapradi, 2.5, 800, dict(listi=("kapradi", 1))),
    "kamen": (None, 3, 800, dict(skala=("kamen", 0))),
}


def material(textura, alfa):
    if textura in bpy.data.materials:
        return bpy.data.materials[textura]
    m = bpy.data.materials.new(textura); m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = .9; b.inputs["Specular IOR Level"].default_value = .15; b.inputs["Metallic"].default_value = 0
    t = n.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(TEX, textura + ".png")); t.image.name = textura
    l.new(t.outputs["Color"], b.inputs["Base Color"])
    if alfa:
        k = n.new("ShaderNodeMath"); k.operation = "GREATER_THAN"; k.inputs[1].default_value = .5
        l.new(t.outputs["Alpha"], k.inputs[0]); l.new(k.outputs[0], b.inputs["Alpha"])
    m.use_backface_culling = not alfa
    return m


def objekt(jmeno, s, mat, sbirka, mekke):
    me = bpy.data.meshes.new(jmeno); me.from_pydata([tuple(map(float, p)) for p in s.V], [], s.F)
    uv = me.uv_layers.new(name="UVMap"); uv.data.foreach_set("uv", np.array(s.U, np.float32).ravel())
    me.polygons.foreach_set("use_smooth", [True] * len(s.F))
    if not mekke:  # trubky maji byt licem ven
        P = np.array(s.V); F = np.array(s.F); N = np.array(s.N)
        fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
        fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-9)[:, None]; o = (fn * N[F].mean(1)).sum(1)
        if (o < -.5).any(): print("POZOR", jmeno, "plosek naruby", int((o < -.5).sum()))
    if mekke:
        me.normals_split_custom_set_from_vertices([tuple(map(float, n)) for n in s.N])
    me.materials.append(mat); o = bpy.data.objects.new(jmeno, me); sbirka.objects.link(o)
    return o


def exportuj(objekty, cesta):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objekty: o.select_set(True)
    bpy.context.view_layer.objects.active = objekty[0]
    bpy.ops.export_scene.gltf(filepath=cesta + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True, export_image_format="AUTO", export_vertex_color="NONE")


def stavba():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    zapis = {"jednotka": "stud", "osy": "Roblox: Y nahoru, dopredu -Z, pocatek = pata kmene na zemi (geometrie saha 0.3 pod zem)",
             "nastaveni": "alfa = true: MeshPart.DoubleSided = true, SurfaceAppearance.AlphaMode = Transparency, MeshPart.Transparency = 0, barva dilu bila", "stromy": {}}
    S = {}
    for jm, (f, vyska, limit, casti) in KUSY.items():
        sb = bpy.data.collections.new(jm); bpy.context.scene.collection.children.link(sb)
        if jm == "kamen":
            o = kamen(sb)
            if "bez_vypalu" not in sys.argv: vypal_kamen(o)
            o.data.materials.append(material("kamen", 0)); S[jm] = [o]
        else:
            g = f()
            k = vyska / max(p[2] for s in g.values() for p in s.V)
            for s in g.values():
                s.V = [v(p[0], p[1], max(p[2] * k if p[2] > 0 else p[2], -ZAPUSTENI)) for p in s.V]
            S[jm] = [objekt(f"{jm}_{c}", g[c], material(*casti[c]), sb, casti[c][1]) for c in casti]
        bpy.context.view_layer.update()
        zapis["stromy"][jm] = radky = []
        for o, (c, (tex, alfa)) in zip(S[jm], casti.items()):
            z = T.zmer(o)
            radky.append(dict(jmeno=o.name, trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]], textura=f"textury/{tex}.png", alfa=bool(alfa)))
            if z["prazdne"]: print("POZOR", o.name, z["prazdne"], z["naruby"])
        n = sum(q["trojuhelniky"] for q in radky)
        print("KUS", jm, n, "/", limit, {q["jmeno"].rsplit("_", 1)[1]: q["trojuhelniky"] for q in radky}, "PRES LIMIT" if n > limit else "", flush=True)
        exportuj(S[jm], os.path.join(VEN, jm))
    with open(os.path.join(VEN, "stromy2.json"), "w", encoding="utf-8") as s:
        json.dump(zapis, s, indent=2, ensure_ascii=False)
    for jm in KUSY:
        bpy.data.collections[jm].hide_viewport = bpy.data.collections[jm].hide_render = True
    if "bez_snimku" not in sys.argv: nahledy(S)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "stromy2.blend"))
    print("HOTOVO stavba")

# ================================================================== SNIMKY


def nahledy(S):
    sc = bpy.context.scene
    sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    g, tx, sep = n.new("ShaderNodeValToRGB"), n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ")
    g.color_ramp.elements[0].color = (.72, .82, .86, 1); g.color_ramp.elements[1].position, g.color_ramp.elements[1].color = .6, (.20, .44, .80, 1)
    l.new(tx.outputs["Generated"], sep.inputs[0]); l.new(sep.outputs["Z"], g.inputs[0]); l.new(g.outputs[0], n["Background"].inputs[0]); n["Background"].inputs[1].default_value = 1.0
    s = bpy.data.lights.new("Slunce", "SUN"); s.energy, s.angle, s.color = 4.0, .02, (1, .92, .76)
    o = bpy.data.objects.new("Slunce", s); o.rotation_euler = [math.radians(a) for a in (48, 0, 40)]; sb.objects.link(o)
    me = bpy.data.meshes.new("Zem"); bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=2, y_segments=2, size=300); bm.to_mesh(me); bm.free()
    m = bpy.data.materials.new("Zem"); m.use_nodes = True; t = m.node_tree; b = t.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 1; b.inputs["Specular IOR Level"].default_value = 0
    tc, a1, a2, r1, mx = (t.nodes.new("ShaderNode" + q) for q in ("TexCoord", "TexNoise", "TexNoise", "ValToRGB", "Mix"))
    a1.inputs["Scale"].default_value, a1.inputs["Detail"].default_value = .12, 6; a2.inputs["Scale"].default_value, a2.inputs["Detail"].default_value = 3.0, 8
    e = r1.color_ramp.elements; e[0].position, e[1].position = .35, .65
    e[0].color = (*[float(linear(c / 255)) for c in (82, 104, 50)], 1); e[1].color = (*[float(linear(c / 255)) for c in (124, 146, 68)], 1)
    for a in (a1, a2): t.links.new(tc.outputs["Object"], a.inputs["Vector"])
    mx.data_type = "FLOAT"; mx.inputs[0].default_value = .45; t.links.new(a1.outputs[0], mx.inputs[2]); t.links.new(a2.outputs[0], mx.inputs[3])
    t.links.new(mx.outputs[0], r1.inputs[0]); t.links.new(r1.outputs[0], b.inputs["Base Color"])
    me.materials.append(m); sb.objects.link(bpy.data.objects.new("Zem", me))
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); cam.data.clip_end = 900; sb.objects.link(cam); sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48; sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGB"
    # travicka jen pro snimek
    rada, les = bpy.data.collections.new("Rada"), bpy.data.collections.new("Les"); sb.children.link(rada); sb.children.link(les)
    def kopie(kam, jm, x, y, uhel, k=1.0):
        for q in S[jm]:
            c = bpy.data.objects.new("n_" + q.name, q.data); c.matrix_world = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(uhel, 4, "Z") @ Matrix.Scale(k, 4); kam.objects.link(c)
    def vyfot(cesta, odkud, cil, mm, wh):
        cam.location = odkud; cam.data.lens = mm; cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    x = 0; mista = {}
    for jm, q in (("smrk_stihly", 11), ("smrk_kosaty", 18), ("dub", 27), ("lipa", 17), ("briza", 12), ("ker", 7), ("kapradi", 7), ("kamen", 7)):
        kopie(rada, jm, x + q / 2, 0, .5); mista[jm] = x + q / 2; x += q
    vyfot(os.path.join(VEN, "nahled_rada.png"), (x / 2, -150, 24), (x / 2, 0, 14.4), 50, (2400, 1000))
    if "detail" in sys.argv:
        kam = sys.argv[-1]
        for jm, h in (("smrk_stihly", 26), ("smrk_kosaty", 32), ("dub", 26), ("lipa", 20), ("briza", 24)):
            vyfot(f"{kam}/e_{jm}.png", (mista[jm] - 4, -h * 1.75, 5), (mista[jm], 0, h * .5), 50, (900, 1000))
        vyfot(f"{kam}/e_drobne.png", (mista["kapradi"] - 1, -17, 5), (mista["kapradi"], 0, 1.4), 40, (1600, 700))
    vyfot(os.path.join(VEN, "nahled_zespodu.png"), (mista["dub"] - 4.5, -5.5, 5), (mista["dub"] + 1.5, 2, 15.5), 20, (1400, 1050))
    rada.hide_render = rada.hide_viewport = True
    r = random.Random(12)
    for jm, px, py, u in (("dub", -15, 34, .4), ("briza", 3, 30, 1), ("briza", 7, 35, 3.1), ("smrk_kosaty", 21, 39, 2), ("lipa", 13, 52, 0), ("smrk_stihly", 32, 33, 1), ("lipa", 39, 50, 2.5), ("smrk_stihly", -32, 40, 4), ("smrk_kosaty", -41, 55, .3), ("lipa", -30, 62, 3),
                          ("ker", -4.5, 25, 0), ("ker", 11, 27, 2), ("ker", 26, 29, 4), ("ker", -23, 29, 1), ("kamen", 7.5, 19, .4), ("kamen", -11, 23, 3.4), ("kapradi", 3.6, 17.5, 0), ("kapradi", 11, 18.5, 2), ("kapradi", -8, 20, 1), ("kapradi", -14.8, 21, 4), ("kapradi", 17, 24, 3), ("kapradi", -2, 27, 5)):
        kopie(les, jm, px, py, u, r.uniform(.94, 1.06))
    for i in range(75):
        kopie(les, r.choice(["smrk_stihly", "smrk_kosaty", "smrk_kosaty", "dub", "lipa", "briza"]), (i % 16 - 7.5) * 14 + r.uniform(-4, 4), 72 + 18 * (i // 16) + r.uniform(-5, 5), r.uniform(0, 6), r.uniform(.85, 1.15))
    for i in range(60):
        kopie(les, r.choice(["kapradi", "kapradi", "ker"]), r.uniform(-45, 45), r.uniform(24, 70), r.uniform(0, 6), r.uniform(.7, 1.1))
    vyfot(os.path.join(VEN, "nahled.png"), (0, -8, 5), (0, 30, 10.2), 26, (1920, 1080))

# ================================================================== KONTROLA


def kontrola():
    with open(os.path.join(VEN, "stromy2.json"), encoding="utf-8") as s:
        zapis = json.load(s)["stromy"]
    chyby = 0
    for jm, radky in zapis.items():
        c = os.path.join(VEN, jm + ".glb")
        with open(c, "rb") as s:
            d = s.read()
        j = json.loads(d[20:20 + struct.unpack("<I", d[12:16])[0]])
        bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
        obs = {o.name: o for o in bpy.data.objects}; surove = T.surove_glb(c)
        ok = set(obs) == {q["jmeno"] for q in radky} == set(surove)
        for q in radky:
            z = T.zmer(obs[q["jmeno"]], svar=not q["alfa"]); lo, hi = surove[q["jmeno"]]
            od = max(np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max())
            pr = j["meshes"][next(u["mesh"] for u in j["nodes"] if u["name"] == q["jmeno"])]["primitives"]; mt = j["materials"][pr[0]["material"]]
            obr = j["images"][j["textures"][mt["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]
            rezim = mt.get("alphaMode", "OPAQUE")
            uv = np.empty(len(obs[q["jmeno"]].data.loops) * 2, np.float32); obs[q["jmeno"]].data.uv_layers[0].data.foreach_get("uv", uv)
            dobre = od < 1e-3 and z["troj"] == q["trojuhelniky"] and not z["prazdne"] and len(pr) == 1 and "bufferView" in obr and "TEXCOORD_0" in pr[0]["attributes"] \
                and (rezim in ("MASK", "BLEND") and mt.get("doubleSided") and uv.min() >= 0 and uv.max() <= 1 if q["alfa"] else rezim == "OPAQUE") and os.path.exists(os.path.join(VEN, q["textura"]))
            ok &= bool(dobre)
            print(f"  {q['jmeno']:20} troj {z['troj']:4} odchylka {od:.5f} prazdne {z['prazdne']} {rezim} oboustranne {mt.get('doubleSided', False)} obrazek {obr.get('name')} {obr['mimeType']} otevrene hrany {z['vady']} {'OK' if dobre else 'CHYBA'}")
        print("KONTROLA", jm, "OK" if ok else "CHYBA", "troj", sum(q["trojuhelniky"] for q in radky), "velikost souboru", len(d) // 1024, "kB"); chyby += not ok
    print("VYSLEDEK", "VSE OK" if not chyby else f"CHYB {chyby}")
    assert not chyby


if __name__ == "__main__":
    rezim = sys.argv[sys.argv.index("--") + 1]
    if rezim == "textury":
        os.makedirs(TEX, exist_ok=True)
        jen = [a for a in sys.argv[sys.argv.index("--") + 2:]]
        textury_listi(jen)
        if not jen or "kura" in jen: textury_kury()
    else:
        {"stavba": stavba, "kontrola": kontrola}[rezim]()
