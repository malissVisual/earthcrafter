"""Fotky staveb na tabuli CHOOSE A BUILD: skutecne dily ze Stavby.build(id) v podvecernim lese.

  B -b --factory-startup -t 6 --python-exit-code 1 --python fotky_tabule.py -- fotka bazen|podzemni|tajny [vzorku] [meritko %]
  ... -- nahled       slozi nahled_fotky.png ze tri hotovych fotek a zkontroluje je

Vstup: tabule/stavby.json (vypis ze Studia, osy Robloxu). Blender: x = x, y = -z, z = y. Kamera je na strane -y (v Robloxu +z).
Pomer stran = Lobby.Board.Slot1.Gui.Picture: 472 x 408 px * 0.9 x 0.66 = 424.8 x 269.28.
"""
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from ikony import uloz

KOREN, VEN = T.KOREN, os.path.join(T.KOREN, "tabule")
SIRKA, VYSKA = 1024, 649
rad = math.radians
lin = lambda c: ((c / 255 + .055) / 1.055) ** 2.4 if c > 10 else c / 255 / 12.92
hexa = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
rng = np.random.default_rng(7)

# ------------------------------------------------------------------ materialy (uzly)


class Uzly:
    def __init__(self, jm):
        self.m = bpy.data.materials.new(jm); self.m.use_nodes = True; self.t = self.m.node_tree; self.b = self.t.nodes["Principled BSDF"]; self.v = self.t.nodes["Material Output"]
        self.poz = self.u("ShaderNodeNewGeometry")

    def u(self, typ, vstup=None, **k):
        n = self.t.nodes.new(typ)
        for a, b in k.items(): setattr(n, a, b)
        for a, b in (vstup or {}).items(): self.dej(n.inputs[a], b)
        return n

    def dej(self, vst, co):
        if isinstance(co, bpy.types.NodeSocket): self.t.links.new(co, vst)
        else: vst.default_value = co[:3] if isinstance(co, tuple) and vst.type == "VECTOR" else co

    def mat(self, op, a, b=0.0, c=None): n = self.u("ShaderNodeMath", {0: a, 1: b}, operation=op); (c is not None) and self.dej(n.inputs[2], c); return n.outputs[0]
    def vek(self, op, a, b=(0, 0, 0)): return self.u("ShaderNodeVectorMath", {0: a, 1: b}, operation=op).outputs[0]
    def xyz(self, a): n = self.u("ShaderNodeSeparateXYZ", {0: a}); return n.outputs
    def sum(self, vec, sc, det=3.0, zkr=0.0): return self.u("ShaderNodeTexNoise", {"Vector": vec, "Scale": sc, "Detail": det, "Distortion": zkr}).outputs["Fac"]
    def rozsah(self, a, x0, x1, y0, y1): return self.u("ShaderNodeMapRange", {0: a, 1: x0, 2: x1, 3: y0, 4: y1}).outputs[0]
    def krat(self, barva, f): return self.vek("SCALE", barva) if f is None else self._sc(barva, f)
    def _sc(self, b, f): n = self.u("ShaderNodeVectorMath", {0: b}, operation="SCALE"); self.dej(n.inputs["Scale"], f); return n.outputs[0]
    def mix(self, f, a, b): n = self.u("ShaderNodeMix", data_type="RGBA"); self.dej(n.inputs[0], f); self.dej(n.inputs[6], a); self.dej(n.inputs[7], b); return n.outputs[2]
    def hrbol(self, h, sila, vzd=.1): self.dej(self.b.inputs["Normal"], self.u("ShaderNodeBump", {"Height": h, "Strength": sila, "Distance": vzd}).outputs[0])
    def hotovo(self, barva, drs): self.dej(self.b.inputs["Base Color"], barva); self.dej(self.b.inputs["Roughness"], drs); return self.m


HLADINA = -999.0                               # vyska vody v teto scene


def kaustika(u, barva):
    """Pod hladinou: sit svetla na dne a stenach a zabarveni hloubkou."""
    if HLADINA < -900: return barva
    p = u.poz.outputs["Position"]; z = u.xyz(p)[2]; w = u.vek("ADD", p, u.krat(u.u("ShaderNodeTexNoise", {"Vector": p, "Scale": .55, "Detail": 2.0}).outputs["Color"], 1.7)); s = 0
    for sc, po in ((.42, 0.0), (.66, 7.0)):
        d = u.u("ShaderNodeTexVoronoi", {"Vector": u.vek("ADD", w, (po, po, 0)), "Scale": sc}, feature="DISTANCE_TO_EDGE").outputs["Distance"]; s = u.mat("ADD", s, u.mat("POWER", u.rozsah(d, 0, .30, 1, 0), 5.0))
    pod = u.rozsah(z, HLADINA - .05, HLADINA - .5, 0, 1); hl = u.rozsah(z, HLADINA, HLADINA - 6.5, 0, .50); jas = u.mat("ADD", .92, u.mat("MULTIPLY", s, .85))
    return u.mix(pod, barva, u.krat(u.mix(hl, barva, (*[lin(c) for c in (26, 176, 206)], 1)), jas))


_mat = {}


def material(druh, barva, osa=0):
    k = (druh, barva, osa)
    if k in _mat: return _mat[k]
    u = Uzly(f"{druh}_{len(_mat)}"); p = u.poz.outputs["Position"]; c = (*[lin(x) for x in barva], 1); nah = u.u("ShaderNodeObjectInfo").outputs["Random"]; b = u.b.inputs
    if druh in ("Wood", "WoodPlanks"):
        s = [7.0, 7.0, 7.0]; s[osa] = .55; q = u.vek("ADD", u.vek("MULTIPLY", p, tuple(s)), u.u("ShaderNodeCombineXYZ", {0: u.mat("MULTIPLY", nah, 40.0), 1: u.mat("MULTIPLY", nah, 17.0)}).outputs[0])
        n = u.sum(q, .55, 5.0, .9); f = u.mat("MULTIPLY", u.rozsah(n, .28, .72, .62, 1.28), u.rozsah(nah, 0, 1, .88, 1.14)); u.hrbol(n, .35, .06); b["Coat Weight"].default_value = .12; b["Coat Roughness"].default_value = .35; r = u.hotovo(u.krat(c, f), .52)
    elif druh == "CeramicTiles":
        no = u.xyz(u.poz.outputs["Normal"]); q = u.xyz(u.vek("FRACTION", u.vek("MULTIPLY", p, (1.6, 1.6, 1.6)))); g = 0.0
        for i in range(3): g = u.mat("MAXIMUM", g, u.mat("MULTIPLY", u.mat("LESS_THAN", u.mat("ABSOLUTE", u.mat("SUBTRACT", q[i], .5)), .035), u.mat("LESS_THAN", u.mat("ABSOLUTE", no[i]), .5)))
        bun = u.u("ShaderNodeTexWhiteNoise", {"Vector": u.vek("FLOOR", u.vek("ADD", u.vek("MULTIPLY", p, (1.6, 1.6, 1.6)), (.5, .5, .5)))}).outputs["Value"]
        r = u.hotovo(kaustika(u, u.mix(u.mat("MULTIPLY", g, .75), u.krat(c, u.rozsah(bun, 0, 1, .82, 1.12)), (.83, .93, .94, 1))), .12)
    elif druh == "Cobblestone":
        q = u.vek("ADD", u.vek("MULTIPLY", p, (1, 1, 1.35)), u.krat(u.u("ShaderNodeTexNoise", {"Vector": p, "Scale": 1.4}).outputs["Color"], .35)); d = u.u("ShaderNodeTexVoronoi", {"Vector": q, "Scale": 1.05}, feature="DISTANCE_TO_EDGE").outputs["Distance"]; cl = u.u("ShaderNodeTexVoronoi", {"Vector": q, "Scale": 1.05}).outputs["Color"]
        f = u.mat("MULTIPLY", u.mat("MULTIPLY", u.rozsah(d, .01, .10, .45, 1.0), u.rozsah(u.xyz(cl)[0], 0, 1, .78, 1.22)), u.rozsah(u.sum(p, 5, 4), .3, .7, .88, 1.1)); u.hrbol(u.rozsah(d, 0, .14, 0, 1), .8, .12); r = u.hotovo(kaustika(u, u.krat(u.mix(.12, c, (*[lin(x) for x in (214, 176, 130)], 1)), f)), .62)
    elif druh == "Slate":
        n = u.sum(u.vek("ADD", p, u.u("ShaderNodeCombineXYZ", {0: u.mat("MULTIPLY", nah, 50.0)}).outputs[0]), 1.6, 6.0, .4); u.hrbol(n, .45, .08); r = u.hotovo(u.krat(u.mix(.10, c, (*[lin(x) for x in (214, 176, 130)], 1)), u.mat("MULTIPLY", u.rozsah(n, .3, .7, .82, 1.15), u.rozsah(nah, 0, 1, .92, 1.12))), .6)
    elif druh == "Mud":
        n = u.sum(p, 1.3, 6.0); u.hrbol(u.sum(p, 3.2, 5.0), .35, .08); r = u.hotovo(u.krat(c, u.rozsah(n, .3, .7, .86, 1.12)), .82)
    elif druh == "Fabric":
        n = u.sum(p, 9, 2.0); u.hrbol(n, .25, .03); b["Sheen Weight"].default_value = .35; r = u.hotovo(u.krat(c, u.rozsah(u.sum(p, 1.2, 2), .3, .7, .93, 1.05)), .85)
    elif druh == "Slama":
        q = u.vek("MULTIPLY", p, (9.0, .8, .8) if osa == 1 else (.8, 9.0, .8)); n = u.sum(q, 1.0, 4.0, .4); u.hrbol(n, .8, .10); r = u.hotovo(u.krat(c, u.mat("MULTIPLY", u.rozsah(n, .3, .7, .62, 1.25), u.rozsah(nah, 0, 1, .92, 1.1))), .7)
    elif druh == "Neon":
        b["Emission Color"].default_value = (*[lin(x) for x in (255, 196, 96)], 1); b["Emission Strength"].default_value = 9.0; r = u.hotovo(c, .4)
    elif druh == "Zem":
        z = u.xyz(p)[2]; n = u.sum(p, .9, 5.0, .5); u.hrbol(u.sum(p, 2.4, 6.0), .7, .15); f = u.rozsah(u.mat("ADD", z, u.mat("MULTIPLY", n, 1.4)), -1.2, -.2, 0, 1); r = u.hotovo(u.krat(u.mix(f, (*[lin(x) for x in (190, 134, 82)], 1), (*[lin(x) for x in (112, 74, 46)], 1)), u.rozsah(n, .3, .7, .8, 1.15)), .92)
    elif druh == "Trava":
        n = u.sum(p, .16, 4.0); r = u.hotovo(u.krat(u.mix(u.rozsah(n, .35, .65, 0, 1), c, (*[lin(x) for x in (124, 160, 56)], 1)), .55), .9)
    elif druh == "Drn":                       # travnik, dole prechazi do korinku a hliny
        z = u.xyz(p)[2]; n = u.sum(p, 2.2, 5.0); u.hrbol(n, .8, .15); r = u.hotovo(u.krat(u.mix(u.rozsah(u.mat("ADD", z, u.mat("MULTIPLY", n, .5)), -.45, -.05, 0, 1), (*[lin(x) for x in (124, 82, 48)], 1), c), u.rozsah(n, .3, .7, .7, 1.1)), .9)
    else: r = u.hotovo(c, .6)
    _mat[k] = r; return r


def stebla_mat():
    u = Uzly("stebla"); n = u.sum(u.u("ShaderNodeObjectInfo").outputs["Location"], .13, 3.0); nah = u.u("ShaderNodeObjectInfo").outputs["Random"]; z = u.xyz(u.u("ShaderNodeTexCoord").outputs["Object"])[2]
    c = u.mix(u.rozsah(n, .38, .62, 0, 1), (*[lin(x) for x in (104, 178, 56)], 1), (*[lin(x) for x in (186, 214, 78)], 1)); c = u.krat(c, u.mat("MULTIPLY", u.rozsah(z, 0, .55, .55, 1.15), u.rozsah(nah, 0, 1, .82, 1.15)))
    pr = u.u("ShaderNodeBsdfTranslucent", {"Color": c}).outputs[0]; u.hotovo(c, .6); mi = u.u("ShaderNodeMixShader", {0: .35, 1: u.b.outputs[0], 2: pr}); u.t.links.new(mi.outputs[0], u.v.inputs[0]); return u.m


def voda_mat():
    """Hladina: lom + odraz podle uhlu; pro stinove paprsky pruhledna, aby slunce doslo na dno."""
    u = Uzly("voda"); p = u.poz.outputs["Position"]; h = u.mat("ADD", u.sum(p, .75, 2.0, .6), u.mat("MULTIPLY", u.sum(p, 2.6, 2.0), .22)); no = u.u("ShaderNodeBump", {"Height": h, "Strength": .32, "Distance": .35}).outputs[0]
    lom = u.u("ShaderNodeBsdfRefraction", {"Color": (.70, .95, .98, 1), "Roughness": 0.0, "IOR": 1.25, "Normal": no}).outputs[0]; odr = u.u("ShaderNodeBsdfGlossy", {"Color": (1, 1, 1, 1), "Roughness": .04, "Normal": no}).outputs[0]
    a = u.u("ShaderNodeMixShader", {0: u.mat("MULTIPLY", u.u("ShaderNodeFresnel", {"IOR": 1.33, "Normal": no}).outputs[0], .85), 1: lom, 2: odr}).outputs[0]
    b = u.u("ShaderNodeMixShader", {0: u.u("ShaderNodeLightPath").outputs["Is Shadow Ray"], 1: a, 2: u.u("ShaderNodeBsdfTransparent", {"Color": (.90, .98, 1, 1)}).outputs[0]}).outputs[0]; u.t.links.new(b, u.v.inputs[0]); return u.m


# ------------------------------------------------------------------ stavba


def krabice(a, b, mat, zk=None, jm="dil"):
    """Kvadr mezi rohy a, b (Blender) se zaoblenymi hranami."""
    a, b = np.minimum(a, b), np.maximum(a, b); s = b - a; me = bpy.data.meshes.new(jm); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); bmesh.ops.scale(bm, vec=tuple(s), verts=bm.verts)
    zk = min(.10, s.min() * .28) if zk is None else zk
    if zk > 0: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=zk, segments=3, profile=.5, affect="EDGES", clamp_overlap=True)
    for f in bm.faces: f.smooth = True
    bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(jm, me); o.location = tuple((a + b) / 2); me.materials.append(mat); bpy.context.scene.collection.objects.link(o)
    if zk > 0: m = o.modifiers.new("n", "WEIGHTED_NORMAL"); m.keep_sharp = False
    return o


def stavba(d, strecha=None):
    """Polozi dily; strecha(d) vraci (z0, z1) v Robloxu, kam se dil zkrati, nebo None = vynechat."""
    svetla, travniky, slama = [], [], []
    for q in d["dily"]:
        s, c = np.array(q["velikost"]), np.array(q["stred"]); lo, hi = c - s / 2, c + s / 2
        if strecha:
            r = strecha(q)
            if r is None: continue
            if r is not True: lo[2], hi[2] = max(lo[2], r[0]), min(hi[2], r[1])
            if hi[2] - lo[2] < .05: continue
        a, b = np.array([lo[0], -hi[2], lo[1]]), np.array([hi[0], -lo[2], hi[1]]); sz = b - a; m, rgb = q["material"], hexa(q["barva"]); osa = int(np.argmax(sz)); zk = None
        if q["surovina"] == "slama": m = "Slama"; zk = .14; osa = 1; slama.append((a, b))
        elif m == "Wood" and sz.min() >= .5 and q["cast"] == "Log Cabin": zk = .22
        elif m == "Fabric": zk = min(.16, sz.min() * .42)
        elif m == "CeramicTiles": zk = .02
        elif m == "Mud" or m == "Cobblestone" and q["cast"] == "Pool Walls": zk = .015
        elif m == "Grass":
            if q["cast"] == "Camouflage": travniky.append((a, b, "ker")); continue
            travniky.append((a, b, "drn")); krabice(a, b, material("Drn", rgb), .04); continue
        krabice(a, b, material(m, rgb, osa), zk, q["cast"])
        if q["svetlo"]: svetla.append((a + b) / 2); bpy.context.scene.collection.objects[-1].visible_glossy = False
    dosky(slama); return svetla, travniky


def dosky(kusy):
    """Slama na doskove strese: stebla lezi ze stredu ven a na okrajich visi dolu. Tvar strechy zustava."""
    if not kusy: return
    st = (min(a[0] for a, b in kusy) + max(b[0] for a, b in kusy)) / 2, (min(a[1] for a, b in kusy) + max(b[1] for a, b in kusy)) / 2; V, F = [], []
    vrstvy = {}
    for a, b in kusy: q = vrstvy.setdefault(round(a[2], 2), [a.copy(), b.copy()]); q[0] = np.minimum(q[0], a); q[1] = np.maximum(q[1], b)
    for a, b in vrstvy.values():
        sx, sy = b[0] - a[0], b[1] - a[1]
        for _ in range(int((sx + sy) * 2 * 26)):
            t = rng.uniform(0, 2 * (sx + sy))
            if t < sx: p, o = (a[0] + t, a[1]), (0, -1)
            elif t < 2 * sx: p, o = (a[0] + t - sx, b[1]), (0, 1)
            elif t < 2 * sx + sy: p, o = (a[0], a[1] + t - 2 * sx), (-1, 0)
            else: p, o = (b[0], a[1] + t - 2 * sx - sy), (1, 0)
            o = np.array([*o, 0.0]); p = np.array([*p, b[2]]); bk = np.array([-o[1], o[0], 0]) ; w = bk * rng.uniform(.025, .05); od = rng.uniform(.5, 1.1); dl = rng.uniform(.45, 1.0); s = bk * rng.normal() * .12
            B = [p - o * od + np.array([0, 0, .06 + rng.uniform(0, .05)]), p + np.array([0, 0, .05]) + o * .02 + s * .4, p + o * rng.uniform(.06, .16) - np.array([0, 0, dl]) + s]; n = len(V); V += [tuple(q + e * w) for q in B for e in (-1, 1)]; F += [(n, n + 1, n + 3, n + 2), (n + 2, n + 3, n + 5, n + 4)]
    me = bpy.data.meshes.new("dosky"); me.from_pydata(V, [], F); [me.materials.append(material("Kvet", c)) for c in ((222, 184, 96), (196, 152, 72), (238, 206, 124))]; me.polygons.foreach_set("material_index", np.repeat(rng.integers(0, 3, len(F) // 2), 2)); bpy.context.scene.collection.objects.link(bpy.data.objects.new("dosky", me))


def zem(R, d, ostrov=None, schody=None):
    """Travnata plocha s jamou: R = (x0, x1, z0, z1) v Robloxu; pod schody plna hlina."""
    x0, x1, z0, z1 = R; h = -d["hloubka"]; z = material("Zem", (0, 0, 0)); tr = material("Trava", (86, 138, 54)); D = 160
    for a, b in (((-D, -z0), (D, D)), ((-D, -D), (D, -z1)), ((-D, -z1), (x0, -z0)), ((x1, -z1), (D, -z0))):
        krabice(np.array([*a, h - 2]), np.array([*b, -.12]), z, 0, "zem"); krabice(np.array([*a, -.12]), np.array([*b, 0]), tr, 0, "travnik")
    krabice(np.array([x0, -z1, h - 2]), np.array([x1, -z0, h - .02]), z, 0, "dno")
    for i in range(1, d["hloubka"]):          # schody: 5 siroke, stupen 2
        krabice(np.array([x0, -(z0 + 2 * i), h]), np.array([x0 + 5, -(z0 + 2 * i - 2), -i]), z, 0, "pod_schody")
    if ostrov: krabice(np.array([-5.98, -4.98, h]), np.array([5.98, 4.98, -.12]), z, 0, "ostrov"); krabice(np.array([-5.98, -4.98, -.12]), np.array([5.98, 4.98, 0]), tr, 0, "travnik")


def hladina(R, z):
    x0, x1, z0, z1 = R; me = bpy.data.meshes.new("voda"); me.from_pydata([(x0, -z1, z), (x1, -z1, z), (x1, -z0, z), (x0, -z0, z)], [], [(0, 1, 2, 3)]); me.materials.append(voda_mat()); bpy.context.scene.collection.objects.link(bpy.data.objects.new("voda", me))


# ------------------------------------------------------------------ priroda


def nacti(cesta):
    pred = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(KOREN, cesta)); return [o for o in bpy.data.objects if o not in pred]


def spoj(obs, jm):
    """Slouci objekty do jedne site s patou v pocatku a schova je; vraci sit."""
    bm = bmesh.new(); me = bpy.data.meshes.new(jm); mats = []
    for o in obs:
        t = o.data.copy(); t.transform(o.matrix_world); zac = len(bm.faces); bm.from_mesh(t); bm.faces.ensure_lookup_table(); m0 = len(mats); mats += list(t.materials)
        for f in bm.faces[zac:]: f.material_index += m0
        bpy.data.meshes.remove(t)
    bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    for o in obs: bpy.data.objects.remove(o)
    return me


SITE = {}


def priprav():
    kus = {}
    for o in nacti("zakladna/vybaveni/vybaveni.glb"):
        if o.type == "MESH": kus.setdefault(o.name.split("__")[0], []).append(o)
    for jm, obs in kus.items():
        if jm not in ("palm", "bush", "fern", "flower"): [bpy.data.objects.remove(o) for o in obs]; continue
        me = spoj(obs, jm); z = min(p.co.z for p in me.vertices); me.transform(Matrix.Translation((0, 0, -z - .03))); SITE[jm] = me
    for jm in ("dub", "lipa", "briza", "smrk_kosaty", "smrk_stihly", "ker", "kapradi", "kamen"): SITE[jm] = spoj([o for o in nacti(f"stromy2/{jm}.glb") if o.type == "MESH"], jm)
    m = stebla_mat(); SITE["trs"] = []
    for k in range(6):                         # trsy travy
        V, F = [], []
        for i in range(11):
            f, r = rng.uniform(0, 6.28), rng.uniform(0, .26); x, y = r * math.cos(f), r * math.sin(f); g = rng.uniform(0, 6.28); L = rng.uniform(.30, .62); w = rng.uniform(.022, .038); o = rng.uniform(.05, .28); n = len(V)
            for t, s in ((0, 1), (.5, .8), (1, .05)):
                cx, cy = x + math.cos(g) * o * t * t, y + math.sin(g) * o * t * t; V += [(cx - math.sin(g) * w * s, cy + math.cos(g) * w * s, L * t - .03), (cx + math.sin(g) * w * s, cy - math.cos(g) * w * s, L * t - .03)]
            F += [(n, n + 1, n + 3, n + 2), (n + 2, n + 3, n + 5, n + 4)]
        me = bpy.data.meshes.new("trs"); me.from_pydata(V, [], F); me.materials.append(m); SITE["trs"].append(me)
    for jm, rgb in (("kv_bila", (250, 246, 236)), ("kv_zluta", (255, 206, 60)), ("kv_ruzova", (246, 120, 160)), ("kv_fialova", (156, 112, 226))):
        V, F, MI = [], [], []
        for i in range(8):
            f = 2 * math.pi * i / 8; c, s = math.cos(f), math.sin(f); n = len(V); V += [(.03 * c, .03 * s, .60), (.13 * c - .055 * s, .13 * s + .055 * c, .63), (.22 * c, .22 * s, .61), (.13 * c + .055 * s, .13 * s - .055 * c, .63)]; F.append((n, n + 1, n + 2, n + 3)); MI.append(0)
        n = len(V); V += [(.06 * math.cos(2 * math.pi * i / 8), .06 * math.sin(2 * math.pi * i / 8), .645) for i in range(8)]; F.append(tuple(range(n, n + 8))); MI.append(1); n = len(V); V += [(-.018, 0, 0), (.018, 0, 0), (.012, 0, .61), (-.012, 0, .61)]; F.append((n, n + 1, n + 2, n + 3)); MI.append(2)
        me = bpy.data.meshes.new(jm); me.from_pydata(V, [], F); [me.materials.append(x) for x in (material("Kvet", rgb), material("Kvet", (240, 176, 30)), material("Kvet", (70, 130, 50)))]; me.polygons.foreach_set("material_index", MI); SITE[jm] = me


def dej(jm, x, y, s=1.0, rot=None, z=0.0, nakl=0.0):
    me = SITE[jm]; me = me[rng.integers(len(me))] if isinstance(me, list) else me; o = bpy.data.objects.new(jm if isinstance(jm, str) else "x", me); o.location = (x, y, z); o.scale = (s, s, s); o.rotation_euler = (nakl, 0, rng.uniform(0, 6.28) if rot is None else rot); bpy.context.scene.collection.objects.link(o); return o


def louka(volno, kam, n=46000, dosah=44):
    """Trava a kvety: volno(x, y) = smi se sazet; huste blizko stavby."""
    k = 0
    for _ in range(n * 3):
        if k >= n: break
        r = dosah * rng.random() ** .72; f = rng.uniform(0, 6.28); x, y = r * math.cos(f) + kam[0], r * math.sin(f) * .85 + kam[1]
        if volno(x, y): dej("trs", x, y, rng.uniform(.75, 1.35)); k += 1


def trs_kvetu(x, y, jm, n=9, r=1.3, volno=None):
    for _ in range(n):
        a, b = x + rng.normal() * r * .6, y + rng.normal() * r * .6
        if volno is None or volno(a, b): dej(jm, a, b, rng.uniform(1.0, 1.6), nakl=rng.uniform(-.2, .2))


def drn(a, b, hustota=9):
    """Trava na vrchu dilu."""
    for _ in range(int((b[0] - a[0]) * (b[1] - a[1]) * hustota)): dej("trs", rng.uniform(a[0], b[0]), rng.uniform(a[1], b[1]), rng.uniform(.6, 1.0), z=b[2])


# ------------------------------------------------------------------ svetlo, kamera, vystup


def scena(vzorku, meritko):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = "CYCLES"; pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "OPTIX"; pr.get_devices()
    for d in pr.devices: d.use = d.type == "OPTIX"
    sc.cycles.device = "GPU"; sc.cycles.samples = vzorku; sc.cycles.use_denoising = True; sc.cycles.denoiser = "OPENIMAGEDENOISE"; sc.cycles.max_bounces = 10; sc.cycles.transparent_max_bounces = 24; sc.cycles.sample_clamp_indirect = 6; sc.cycles.caustics_reflective = sc.cycles.caustics_refractive = False
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = SIRKA, VYSKA, meritko; sc.view_settings.view_transform = "Khronos PBR Neutral"; sc.view_settings.exposure = -.06
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; t = w.node_tree; bg = t.nodes["Background"]; tc = t.nodes.new("ShaderNodeTexCoord"); se = t.nodes.new("ShaderNodeSeparateXYZ"); cr = t.nodes.new("ShaderNodeValToRGB"); t.links.new(tc.outputs["Generated"], se.inputs[0]); t.links.new(se.outputs[2], cr.inputs[0]); t.links.new(cr.outputs[0], bg.inputs[0])
    e = cr.color_ramp.elements; e[0].position, e[0].color = 0.0, (1.0, .70, .42, 1); e[1].position, e[1].color = .55, (.30, .52, .92, 1); x = e.new(.14); x.color = (.95, .82, .70, 1); return sc


def slunce(az, vys, sila=5.2, barva=(1, .76, .47)):
    l = bpy.data.lights.new("slunce", "SUN"); l.energy, l.color, l.angle = sila, barva, rad(1.6); o = bpy.data.objects.new("slunce", l); s = Vector((math.cos(rad(az)) * math.cos(rad(vys)), math.sin(rad(az)) * math.cos(rad(vys)), math.sin(rad(vys)))); o.rotation_euler = (-s).to_track_quat("-Z", "Y").to_euler(); bpy.context.scene.collection.objects.link(o)


def bod(p, sila, barva=(1, .70, .38), r=.35):
    l = bpy.data.lights.new("lampa", "POINT"); l.energy, l.color, l.shadow_soft_size = sila, barva, r; o = bpy.data.objects.new("lampa", l); o.location = tuple(p); o.visible_glossy = False; bpy.context.scene.collection.objects.link(o)


def kamera(cil, az, vys, dal, ohn=60, clona=2.2):
    k = bpy.data.objects.new("k", bpy.data.cameras.new("k")); s = Vector((math.cos(rad(az)) * math.cos(rad(vys)), math.sin(rad(az)) * math.cos(rad(vys)), math.sin(rad(vys)))); k.location = Vector(cil) + s * dal; k.rotation_euler = (-s).to_track_quat("-Z", "Y").to_euler(); k.data.lens = ohn; k.data.clip_end = 1000
    k.data.dof.use_dof = True; k.data.dof.focus_distance = dal; k.data.dof.aperture_fstop = clona * .055; bpy.context.scene.collection.objects.link(k); bpy.context.scene.camera = k


def rozmaz(a, r):
    x = np.arange(-3 * r, 3 * r + 1); g = np.exp(-x * x / (2 * r * r)); g /= g.sum()
    for o in (0, 1): a = np.apply_along_axis(lambda q: np.convolve(np.pad(q, 3 * r, mode="edge"), g, "valid"), o, a)
    return a


def vyfot(sc, jm):
    c = os.path.join(bpy.app.tempdir, "f.png"); sc.render.filepath = c; sc.render.image_settings.file_format = "PNG"; bpy.ops.render.render(write_still=True); im = bpy.data.images.load(c); w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); a = a.reshape(h, w, 4)[::-1, :, :3].astype(float)
    r = max(3, w // 90); zar = rozmaz(np.clip(a - .72, 0, 1) * a, r) + .6 * rozmaz(np.clip(a - .8, 0, 1) * a, r * 3); a = 1 - (1 - a) * (1 - np.clip(zar * .9, 0, 1))      # mekka zare
    g = a @ np.array([.3, .59, .11]); a = g[..., None] + (a - g[..., None]) * 1.06; y, x = np.mgrid[-1:1:h * 1j, -1:1:w * 1j]; a *= (1 - .16 * np.clip(x * x * .7 + y * y * .7 - .45, 0, 1))[..., None]
    uloz(os.path.join(VEN, jm), np.clip(a * 255, 0, 255).round().astype(np.uint8))


# ------------------------------------------------------------------ tri fotky


def fotka(id, vzorku, meritko):
    global HLADINA
    with open(os.path.join(VEN, "stavby.json"), encoding="utf-8") as s: d = json.load(s)[id]
    HLADINA = d.get("voda", -999.0); r = d["rect"]; R = (r[0] - 18, r[2] - 18, r[1] - 14, r[3] - 14); sc = scena(vzorku, meritko); priprav()
    okraj = {"bazen": 1.55, "podzemni": .12, "tajny": .15}[id]; volno = lambda x, y, o=okraj: not (R[0] - o < x < R[1] + o and -R[3] - o < y < -R[2] + o)
    if id == "podzemni":                       # strecha otevrena: zustal jen zadni pruh drnu, aby bylo videt dovnitr
        rez = lambda q: True if q["cast"] not in d_skip else ((-9, -6.75) if q["cast"] == "Grass Roof" and q["stred"][2] < -6.8 else (-9, -6.3 + .5 * math.sin(q["stred"][0] * 9)) if q["cast"] == "Roof" and q["stred"][2] == 0 else None); d_skip = ("Roof", "Grass Roof", "Camouflage")
        svetla, drny = stavba(d, rez)
    else: svetla, drny = stavba(d)
    zem(R, d, d.get("ostrov"))
    if d.get("voda"): hladina((R[0] + .2, R[1] - .2, R[2] + .2, R[3] - .2), d["voda"])
    for a, b, druh in drny:
        if druh == "drn": drn(a, b)
    globals()["S_" + id](d, R, volno, svetla); vyfot(sc, f"foto_{id}.png")


def les(rada, vynech=lambda x, y: False):
    for jm, x, y, s in rada: dej(jm, x, y, s)


def S_bazen(d, R, volno, svetla):
    kamera((3.1, 2.6, .3), -114, 34, 67, 62); slunce(204, 42)
    lounge = lambda x, y: volno(x, y) and not (12.3 < x < 17.9 and -4.7 < y < 4.8 and (y < -1.9 or y > 1.9 or 14 < x < 15.8 and -.8 < y < 1))
    louka(lounge, (3, 4))
    for x, y, jm, n in ((-14, 9.5, "kv_bila", 14), (-13.5, -7, "kv_ruzova", 12), (3, 11.5, "kv_zluta", 14), (12, 10.5, "kv_fialova", 12), (20.5, 5, "kv_bila", 12), (20, -7.5, "kv_zluta", 12), (4, -11, "kv_bila", 12), (-6, -11.3, "kv_fialova", 9)): trs_kvetu(x, y, jm, n, 1.5, lounge)
    les([("palm", 13.2, -13.8, .5), ("bush", 21, 12, .7), ("bush", -17.5, 10, .8), ("bush", 17.5, 11, .75), ("fern", -13.4, -1, 1.0), ("fern", -8, 11.2, 1.1), ("flower", -13.3, 6.4, 1.3), ("flower", 7.5, 11, 1.4), ("flower", 13.8, 8.6, 1.3), ("flower", -13.6, -4, 1.2), ("kamen", -17.5, 8.8, .8), ("kamen", 23, 6, .7), ("kapradi", -4, 12.2, .8), ("ker", 1, 16, 1.0)])
    pozadi()


def pozadi():
    """Les za stavbou, ostrost uz tam nesaha."""
    for i, x in enumerate(np.linspace(-46, 50, 13)):
        dej(("dub", "smrk_kosaty", "lipa", "smrk_stihly", "briza")[i % 5], x + rng.uniform(-2, 2), 31 + rng.uniform(-3, 5), rng.uniform(.8, 1.0)); dej(("ker", "bush")[i % 2], x + rng.uniform(-3, 3), 23 + rng.uniform(-2, 3), rng.uniform(.9, 1.4)); dej(("smrk_kosaty", "dub")[i % 2], x, 44, 1.1)


def S_podzemni(d, R, volno, svetla):
    kamera((.2, .9, -4.6), -108, 48, 57, 64); slunce(150, 40, 3.6, (1, .74, .46))
    for p in svetla: bod(p - np.array([0, 0, .6]), 800)
    louka(volno, (0, 2))
    for x, y, jm, n in ((-14, 11, "kv_bila", 12), (15, 6, "kv_ruzova", 12), (14.6, -5, "kv_zluta", 12), (-15, -4, "kv_fialova", 12), (3, 11, "kv_zluta", 9), (-4, -11.3, "kv_bila", 10), (8, -11.4, "kv_ruzova", 8)): trs_kvetu(x, y, jm, n, 1.5, volno)
    les([("palm", 17, 8.5, .55), ("bush", -16, 8, .8), ("fern", 14.5, 1, 1.1), ("fern", -14.5, 3, 1.0), ("flower", 14.4, 9, 1.4), ("flower", -14, -8.4, 1.3), ("kamen", -17.5, 12.5, .8), ("ker", 6, 14.5, .9), ("ker", -7, 14.6, .8)]); pozadi()


def S_tajny(d, R, volno, svetla):
    kamera((.6, 1.4, .4), -66, 36, 77, 62); slunce(222, 46)
    for p in svetla: bod(p - np.array([0, 0, .7]), 700)
    most = lambda x, y: volno(x, y) and not (-2.1 < x < 2.1 and -14.9 < y < -13.5); louka(most, (0, 3), 60000, 50)
    for _ in range(420):
        x, y = rng.uniform(-5.8, 5.8), rng.uniform(-4.8, 4.8)
        if not (-4.6 < x < 4.6 and -3.1 < y < 4.1) and not (-2 < x < 2 and y < -3): dej("trs", x, y, rng.uniform(.6, 1.0))
    for x, y, jm, n in ((-20, 10, "kv_bila", 14), (-20.5, -6, "kv_ruzova", 14), (20.6, 8, "kv_fialova", 14), (20.5, -6, "kv_zluta", 14), (-8, -16.4, "kv_bila", 12), (9, -16.6, "kv_ruzova", 12), (-5, 16.4, "kv_zluta", 14)): trs_kvetu(x, y, jm, n, 1.7, most)
    les([("palm", -21.8, -1.5, .47), ("palm", 22, -1, .7), ("bush", -22, 8, .9), ("bush", 22, 3, .9), ("fern", -20, 1, 1.2), ("fern", 20.5, -2, 1.2), ("flower", -20, 5, 1.5), ("flower", 20.4, 5.5, 1.5), ("flower", -4.9, -4.1, 1.1), ("flower", 4.9, -4.1, 1.1), ("kamen", -22, 12.5, 1.0), ("kamen", 24, 9, .9), ("fern", 5.2, 2, .6)]); pozadi()


def nahled():
    from ikony import zlib
    A = np.full((VYSKA + 48, SIRKA * 3 + 96, 3), (46, 34, 26), np.uint8)
    for i, id in enumerate(("bazen", "podzemni", "tajny")):
        c = os.path.join(VEN, f"foto_{id}.png"); im = bpy.data.images.load(c); w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); assert (w, h) == (SIRKA, VYSKA) and os.path.getsize(c) < 3e6, (id, w, h)
        A[24:24 + h, 24 + i * (SIRKA + 24):24 + i * (SIRKA + 24) + w] = np.round(a.reshape(h, w, 4)[::-1, :, :3] * 255); print(id, w, h, os.path.getsize(c) // 1000, "kB")
    uloz(os.path.join(VEN, "nahled_fotky.png"), A); print("NAHLED OK")


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    if a[0] == "fotka": fotka(a[1], int(a[2]) if len(a) > 2 else 256, int(a[3]) if len(a) > 3 else 100); print("HOTOVO", a[1])
    if a[0] == "nahled": nahled()
