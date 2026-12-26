"""Fotky staveb z planku (ReplicatedStorage.StavbyPlany) na karty v kruhu.
  B -b --factory-startup -t 6 --python-exit-code 1 --python fotky_planu.py -- id[,id...]|vse [vzorku] [meritko %]
Vstup: plany/dilky.txt (vypis ze Studia), modely zakladna/*.glb. Vystup: plany/foto_<id>.jpg. Osy: Blender x = x, y = -z, z = y; predek stavby je -y."""
import json, math, os, sys
import bpy, numpy as np
from mathutils import Matrix, Vector, Euler
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fotky_tabule as F
VEN = os.path.join(F.KOREN, "plany"); F.VEN = VEN
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); Ci = C.inverted()
LISTI = {"palm", "bush", "fern", "flower", "vine", "crop_corn", "crop_carrot", "crop_pumpkin", "palm_leaf"}
SVETLA = {"torch": 1.3, "lantern": 0, "brazier": 1.6, "campfire": .6, "furnace": -1.9}
NAHORE = {"underground_house": 34, "underground_pool": 47, "underground_villa": 36, "hidden_base": 46, "underground_temple": 44, "underground_mansion": 40, "massive_pool": 36, "tropical_resort": 34, "jungle_villa": 27, "fishing_dock": 27, "bamboo_bridge": 25, "sky_pagoda": 16, "watchtower": 17, "tree_house": 17}
UHEL = {"massive_pool": -72, "tropical_resort": -78, "waterfall_house": -76, "water_wheel": -48, "bamboo_mansion": -66, "hidden_base": -78, "underground_pool": -110}
cisla = lambda s: [float(x) for x in s.split(",")] if s else []


def nacti_plany():
    P, d = {}, None
    for r in open(os.path.join(VEN, "dilky.txt"), encoding="utf-8").read().split("\n"):
        if r.startswith("#"):
            a = r[1:].split("|"); d = P[a[0]] = {"t": cisla(a[1]), "slab": a[2], "zem": [cisla(x) for x in a[3].split("/")], "voda": [cisla(x) for x in a[4].split("/") if x], "dily": []}
        elif r: a = r.split(";"); d["dily"].append((a[0], cisla(a[1]), cisla(a[2]), cisla(a[3]), a[4], a[5]))
    return P


def plast(rgb):
    k = ("plast", rgb)
    if k not in F._mat:
        u = F.Uzly("plast"); p = u.poz.outputs["Position"]; nah = u.u("ShaderNodeObjectInfo").outputs["Random"]; n = u.sum(p, 1.6, 4.0, .3); u.hrbol(u.sum(p, 7, 3.0), .12, .03)
        F._mat[k] = u.hotovo(u.krat((*[F.lin(x) for x in rgb], 1), u.mat("MULTIPLY", u.rozsah(n, .3, .7, .90, 1.10), u.rozsah(nah, 0, 1, .92, 1.08))), .58)
    return F._mat[k]


def sviti(rgb, sila):
    k = ("sviti", rgb, sila)
    if k not in F._mat: u = F.Uzly("sviti"); c = (*[F.lin(x) for x in rgb], 1); u.b.inputs["Emission Color"].default_value = c; u.b.inputs["Emission Strength"].default_value = sila; F._mat[k] = u.hotovo(c, .4)
    return F._mat[k]


def mat(druh, rgb, osa=0):
    if druh == "Neon": return sviti(rgb, 5.0)
    if druh in ("Wood", "WoodPlanks", "Fabric", "Slate", "CeramicTiles"): return F.material(druh, rgb, osa)
    if druh == "Glass":
        k = ("sklo", rgb)
        if k not in F._mat: u = F.Uzly("sklo"); u.b.inputs["Alpha"].default_value = .35; F._mat[k] = u.hotovo((*[F.lin(x) for x in rgb], 1), .05)
        return F._mat[k]
    return plast(rgb)


def stavebnice():
    K = {}
    for cesta, klic in (("konstrukce", "dily"), ("vybaveni", "kusy")):
        info = json.load(open(os.path.join(F.KOREN, "zakladna", cesta, cesta + ".json"), encoding="utf-8"))[klic]; sit = {}
        for o in F.nacti(f"zakladna/{cesta}/{cesta}.glb"):
            if o.type == "MESH": me = o.data.copy(); me.transform(o.matrix_world); me.materials.clear(); sit[o.name.split(".")[0]] = me
            bpy.data.objects.remove(o)
        for id, q in info.items(): K[id] = (q["krabice"], [(sit[d["jmeno"]], tuple(int(x) for x in d["rgb"]), d["material"], d.get("barva"), int(np.argmax(d["velikost"]))) for d in q["dily"]])
    return K


def fotka(id, d, vzorku, meritko):
    F._mat.clear(); F.SITE.clear(); F.rng = np.random.default_rng(11); s, tx, tz, rot = d["t"]; voda = d["voda"]; F.HLADINA = voda[0][4] if voda else -999.0
    sc = F.scena(vzorku, meritko); F.priprav(); K = stavebnice(); kol = sc.collection.objects; hotove = {}; body, plochy, lampy = [], [], []
    O = Matrix.Translation((tx, 0, tz)) @ Matrix.Rotation(math.radians(rot), 4, "Y") @ Matrix.Scale(s, 4)
    for k, p, r, v, barva, m in d["dily"]:
        M = O @ Matrix.Translation(p) @ (Matrix.Rotation(r[0], 4, "X") @ Matrix.Rotation(r[1], 4, "Y") @ Matrix.Rotation(r[2], 4, "Z")); rgb = F.hexa(barva) if barva else None
        rohy = [M @ Vector((x * v[0] / 2, y * v[1] / 2, z * v[2] / 2)) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
        if k not in LISTI:
            lo, hi = [min(q[i] for q in rohy) for i in range(3)], [max(q[i] for q in rohy) for i in range(3)]
            if lo[1] < .7 and hi[1] > -.3: plochy.append((lo[0], hi[0], -hi[2], -lo[2]))
        if k != "palm": body += rohy
        else: body += [M @ Vector((x * v[0] * .3, y * v[1] / 2, 0)) for x in (-1, 1) for y in (-1, 1)]
        if k[0] == "=":
            o = F.krabice(np.array([-.5] * 3), np.array([.5] * 3), sviti((96, 214, 230), .25) if k == "=Voda" else mat(m, rgb), 0, "vypln"); o.location = (0, 0, 0); o.matrix_world = C @ M @ Matrix.Diagonal((*v, 1)) @ Ci; continue
        krab, casti = K[k]; W = C @ M @ Matrix.Diagonal((v[0] / krab[0], v[1] / krab[1], v[2] / krab[2], 1)) @ Ci
        for i, (me, c, ma, prebarvit, osa) in enumerate(casti):
            c2 = rgb if rgb and prebarvit else c; h = (k, i, c2)
            if h not in hotove: n = me.copy(); n.materials.append(mat(ma, c2, (0, 2, 1)[osa])); hotove[h] = n
            o = bpy.data.objects.new(k, hotove[h]); kol.link(o); o.matrix_world = W
        if k in SVETLA: q = M @ Vector((0, SVETLA[k], 0)); lampy.append(C @ q)
    zem, trava = F.material("Zem", (0, 0, 0)), F.material("Trava", (86, 138, 54)); D = 170; A = np.array; H = -13
    for a, b in (((-D, 14), (D, D)), ((-D, -D), (D, -14)), ((-D, -14), (-18, 14)), ((18, -14), (D, 14))): F.krabice(A([*a, H]), A([*b, -.12]), zem, 0); F.krabice(A([*a, -.12]), A([*b, 0]), trava, 0)
    jamy = []
    for x0, z0, x1, z1, h in d["zem"]:
        a, b = (x0, -z1), (x1, -z0)
        if h and not d["slab"]: F.krabice(A([*a, H]), A([*b, -h]), zem, 0); jamy.append((x0, x1, -z1, -z0))
        else:
            F.krabice(A([*a, H]), A([*b, -.12]), zem, 0); kam = h and d["slab"] == "kamen"; F.krabice(A([*a, -.12]), A([*b, .03]), F.material("Slate", (158, 154, 148)) if kam else trava, 0)
            if kam: jamy.append((x0, x1, -z1, -z0))
    for x0, z0, x1, z1, h in voda: F.hladina((x0 - .5, x1 + .5, z0 - .5, z1 + .5), h)
    zak = jamy + plochy; volno = lambda x, y: not any(a - .15 < x < b + .15 and c - .15 < y < e + .15 for a, b, c, e in zak)
    B = [C @ q for q in body]; F.louka(volno, (0, 2), 26000 if len(d["dily"]) > 150 else 34000, 42)
    xs, ys = [q.x for q in B], [q.y for q in B]; x0, x1, y0, y1 = min(xs) - 2, max(xs) + 2, min(ys) - 2, max(ys) + 2
    for i, (jm, tx_, ty) in enumerate((("kv_bila", x0, y0), ("kv_ruzova", x1, y0 + 2), ("kv_zluta", (x0 + x1) / 2, y0 - .5), ("kv_fialova", x0, (y0 + y1) / 2), ("kv_bila", x1, y1 - 2), ("kv_zluta", x0 + 1, y1))): F.trs_kvetu(tx_, ty, jm, 11, 1.5, volno)
    F.les([("bush", x0 - 3, y1, .9), ("bush", x1 + 3, y1 - 1, .8), ("fern", x0 - 1, y0 + 3, 1.1), ("fern", x1 + 1.5, y0 + 5, 1.1), ("kamen", x0 - 2, y1 - 4, .8), ("ker", (x0 + x1) / 2, y1 + 5, 1.0)]); F.pozadi()
    for q in lampy[:10]: F.bod(q, 260 * s)
    az, vys, ohn = UHEL.get(id, -62), NAHORE.get(id, 23), 62; smer = Vector((math.cos(math.radians(az)) * math.cos(math.radians(vys)), math.sin(math.radians(az)) * math.cos(math.radians(vys)), math.sin(math.radians(vys))))
    q = (-smer).to_track_quat("-Z", "Y"); R, U = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0)); tnx, tny = 18 / ohn * .93, 18 / ohn * F.VYSKA / F.SIRKA * .92
    B = [q_ for q_ in B if q_.z > -4]; cil, dal = sum(B, Vector()) / len(B), 40.0
    for _ in range(30):
        px = [(b - cil).dot(R) / (dal - (b - cil).dot(smer)) for b in B]; py = [(b - cil).dot(U) / (dal - (b - cil).dot(smer)) for b in B]
        cil = cil + R * ((max(px) + min(px)) / 2 * dal) * .7 + U * ((max(py) + min(py)) / 2 * dal) * .7; dal *= 1 + .7 * (max((max(px) - min(px)) / 2 / tnx, (max(py) - min(py)) / 2 / tny) - 1)
    F.kamera(cil, az, vys, dal, ohn, 3.2); F.slunce(az - 62, 40, 5.0); F.vyfot(sc, f"foto_{id}.png"); print("HOTOVO", id, round(dal, 1), flush=True)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]; P = nacti_plany()
    for id in (P if a[0] == "vse" else a[0].split(",")): fotka(id, P[id], int(a[1]) if len(a) > 1 else 128, int(a[2]) if len(a) > 2 else 75)
