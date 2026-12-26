"""Kolecko na material. Tvary a mereni bere z nastroje.py a stroj.py (nic v nich nemeni).

  B -b --factory-startup -t 6 --python-exit-code 1 --python kolecko.py -- stavba     postavi, vyexportuje, vyfoti
  ... -- kontrola   znovu nacte kolecko.glb a zmeri ho

Zde (Blender): x doprava, y DOPREDU, z nahoru. V Robloxu (x, z, -y): predek = -Z. Pocatek = zem uprostred, 1 = 1 stud.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import nastroje as T
from nastroje import X, Y, Z, jed, kvadr, objekt, potah, tyc, v, zmer
from stroj import nyt, tram, valec

VEN = os.path.join(T.KOREN, "kolecko")
DILY = {  # jmeno: (material v Robloxu, RGB, drsnost, kovovost jen pro nahled)
    "vana_akcent": ("SmoothPlastic", (222, 84, 44), .55, 0),
    "vana_kov": ("Metal", (156, 166, 180), .42, .3),
    "vana_drevo": ("WoodPlanks", (176, 116, 62), .75, 0),
    "vana_tmava": ("Metal", (58, 62, 74), .6, .1),
    "ram_drevo": ("Wood", (176, 116, 62), .75, 0),
    "ram_tmava": ("Metal", (58, 62, 74), .6, .1),
    "ram_kov": ("Metal", (156, 166, 180), .42, .3),
    "ram_akcent": ("SmoothPlastic", (222, 84, 44), .7, 0),
    "ram_mosaz": ("Metal", (214, 160, 70), .4, .3),
    "kolo": ("SmoothPlastic", (58, 62, 74), .8, 0),
    "kolo_kov": ("Metal", (156, 166, 180), .42, .3),
    "kolo_akcent": ("SmoothPlastic", (222, 84, 44), .55, 0),
}
OSA, POLOMER = v(0, 2.2, .75), .75
PODLAHA = 1.45
ZA, PR, PUL = -1.52, 1.52, 1.32            # vnitrni dno: vzadu, vpredu, pulka sirky


def obrys(t, ven=0.0):
    """12 bodu po obvodu vany; t = 0 dno, 1 lem; ven = posun stenou ven. Vraci body a vodorovne normaly."""
    a, z0, z1 = PUL + .26 * t + ven, ZA - .40 * t - ven, PR + .50 * t + ven
    c = .15 + .27 * t + ven * .4
    B = []
    for sx, sy in ((1, -1), (1, 1), (-1, 1), (-1, -1)):
        y = z1 if sy > 0 else z0
        roh = [(sx * (a - c), y), (sx * (a - .29 * c), y - sy * .29 * c), (sx * a, y - sy * c)]
        B += roh if sx * sy < 0 else roh[::-1]
    # zvolene poradi jde kolem dokola proti smeru hodin
    vyska = lambda y: PODLAHA + t * (lerp(.80, 1.22, (y - ZA + .4) / (PR - ZA + .9)))
    P = [v(x, y, vyska(y)) for x, y in B]
    N = []
    for i in range(12):
        d = P[(i + 1) % 12] - P[i - 1]; N.append(jed(v(d[1], -d[0], 0)))
    return P, N


lerp = lambda a, b, t: a + (b - a) * t


def kolecko():
    D = {k: [] for k in DILY}
    # ---- vana: plech s tloustkou, lem z trubky, prkenne dno, pasy a nyty
    dolu = lambda P, z: [v(p[0], p[1], z) for p in P]
    vnejsi, vnitrni = obrys(1, .07)[0], obrys(1)[0]
    D["vana_akcent"].append(potah([dolu(obrys(0, -.10)[0], 1.31), dolu(obrys(0, .05)[0], 1.37), obrys(.12, .07)[0], vnejsi, vnitrni, dolu(obrys(0)[0], 1.40)]))
    P, N = obrys(1, .035)
    lem = [(-.085, -.03), (-.085, .06), (-.04, .11), (.04, .11), (.085, .06), (.085, -.03), (.04, -.08), (-.04, -.08)]
    D["vana_kov"].append(potah([[p + n * a + Z * b for a, b in lem] for p, n in zip(P, N)], dokola=True))
    n = 5; k = 2 * PUL / n                       # prkna, vrsek presne 1.45, rohy schovane v zaobleni vany
    for i in range(n):
        x = -PUL + k * (i + .5); kr = .10 if i in (0, n - 1) else 0
        D["vana_drevo"].append(kvadr((x, 0, 1.405), (k - .035, PR - ZA - .02 - kr, .09), .018))
    def na_stene(t, f, strana):                  # bod na vnejsi (1) / vnitrni (-1) stene boku, f = y
        x = PUL + .26 * t + (.07 if strana[1] > 0 else 0)
        return v(strana[0] * x, f, PODLAHA + t * lerp(.80, 1.22, (f - ZA + .4) / (PR - ZA + .9)))
    for s in (-1, 1):
        for y in (-.75, .75):
            a, b = na_stene(.04, y, (s, 1)), na_stene(.93, y, (s, 1)); nor = jed(np.cross(Y, b - a)) * s
            D["vana_kov"].append(tram(a + nor * .015, b + nor * .015, .26, .07, Y))
            for q in (.2, .78): D["vana_tmava"].append(nyt(a + (b - a) * q + nor * .05, nor, .065, .05))
            a, b = na_stene(0, y, (s, -1)), na_stene(1, y, (s, -1))
            for q in (.24, .74): D["vana_kov"].append(nyt(a + (b - a) * q, -nor, .06, .035))
    for t0, y0, nor in ((0, ZA, 1), (0, PR, -1)):  # nyty uvnitr na celech
        vys = .80 if nor > 0 else 1.22; sk = -.40 if nor > 0 else .50
        m = jed(v(0, vys, -sk)) * nor
        for x in (-.75, 0, .75):
            for q in ((.72,) if nor > 0 else (.42, .78)): D["vana_kov"].append(nyt((x, y0 + sk * q, PODLAHA + vys * q), m, .06, .035))
    # ---- ram: dreveny nosnik od rukojeti pod vanu, kovova vidlice ke kolu
    for s in (-1, 1):
        cesta = [(s * 1.05, -3.62, 2.23), (s * 1.05, -2.70, 2.16), (s * 1.02, -2.44, 2.03), (s * .98, -1.86, 1.27), (s * .95, -1.6, 1.17), (s * .86, .2, 1.17), (s * .56, 1.32, 1.15)]
        D["ram_drevo"].append(tyc(cesta, [(.115, .115), (.115, .125), (.12, .135), (.125, .14), (.125, .13), (.125, .13), (.12, .13)], roh=.4))
        # gumova rukojet s vrubky
        g0, g1 = v(s * 1.05, -2.82, 2.17), v(s * 1.05, -3.90, 2.25); o = g1 - g0; dl = np.linalg.norm(o)
        pr = [(.15, 0), (.185, .04)]
        for i in range(4):
            q = .14 + .20 * i; pr += [(.185, q), (.148, q + .05), (.185, q + .10)]
        pr += [(.185, dl - .13), (.215, dl - .09), (.215, dl - .03), (.17, dl)]
        D["ram_akcent"].append(valec(g0, o, pr, 10))
        D["ram_mosaz"].append(valec(g0 - jed(o) * .10, o, [(.175, 0), (.175, .10)], 10))
        # vidlice, loziska
        D["ram_tmava"].append(tyc([(s * .60, .98, 1.17), (s * .50, 1.42, 1.13), (s * .40, 1.80, .97), (s * .38, 2.32, .69)], [(.075, .17), (.075, .17), (.065, .15), (.065, .15)], konec=.03))
        for y, x in ((1.10, .665), (1.30, .615)): D["ram_kov"].append(nyt((s * x, y, 1.16), (s, 0, 0), .06, .05))
        D["ram_kov"].append(valec((s * .40, 2.2, .75), (s, 0, 0), [(.17, 0), (.17, .07), (.10, .10), (.10, .15), (.05, .17)], 10))
        # vzpera od vidlice k prednimu celu vany
        D["ram_kov"].append(tyc([(s * .46, 1.56, 1.02), (s * .52, 1.60, 1.42), (s * .60, 1.875, 2.08)], [(.075, .045)], konec=.015))
        # nohy s patkami a sikmou vzperou
        D["ram_tmava"].append(tyc([(s * .97, -1.28, 1.24), (s * 1.0, -1.30, .55), (s * 1.02, -1.30, .10)], [(.10, .13), (.09, .11), (.09, .11)], bok=X, konec=.02))
        D["ram_tmava"].append(kvadr((s * 1.02, -1.30, .07), (.36, .52, .14), .035, (.8, .8)))
        D["ram_kov"].append(tram((s * 1.0, -1.24, .46), (s * .93, -.42, 1.12), .11, .08))
        D["ram_tmava"].append(kvadr((s * .965, -1.30, 1.17), (.33, .40, .33), .03))
        D["ram_kov"].append(nyt((s * 1.13, -1.30, 1.17), (s, 0, 0), .08, .06))
    D["ram_kov"].append(tram((-.98, -1.30, .55), (.98, -1.30, .55), .12, .12, Y))
    D["ram_drevo"].append(kvadr((0, -.55, 1.20), (1.75, .28, .20), .03)); D["ram_drevo"].append(kvadr((0, .55, 1.20), (1.6, .28, .20), .03))
    # mosazny zvonek na pravem nosniku
    b = v(1.03, -2.55, 2.17)
    D["ram_mosaz"].append(valec(b, Z, [(.05, 0), (.05, .08), (.17, .08), (.165, .14), (.12, .20), (.04, .225)], 10))
    D["ram_tmava"].append(valec(b + Z * .21, Z, [(.035, 0), (.025, .05)], 6))
    # ---- kolo: vsechny casti maji stred presne na ose
    K = 20; r = .715 / math.cos(math.pi / K)
    D["kolo"].append(valec(OSA - X * .21, X, [(.50, .03), (.62, 0), (r - .03, .04), (r, .10), (r, .32), (r - .03, .38), (.62, .42), (.50, .39)], K, True))
    for i in range(K):
        f = 2 * math.pi * i / K; o = v(0, math.cos(f), math.sin(f)); t = np.cross(X, o)
        D["kolo"].append(kvadr(OSA + o * .70, (.34, .11, .10), 0, osy=np.column_stack([X, t, o])))
    D["kolo_kov"].append(valec(OSA - X * .17, X, [(.44, .02), (.53, 0), (.53, .34), (.44, .32)], K, True))
    D["kolo_kov"].append(valec(OSA - X * .30, X, [(.10, 0), (.17, .06), (.17, .54), (.10, .60)], 12))
    for i in range(6):
        f = math.pi / 3 * i; o = v(0, math.cos(f), math.sin(f)); t = np.cross(X, o)
        D["kolo_akcent"].append(kvadr(OSA + o * .305, (.15, .13, .33), .02, osy=np.column_stack([X, t, o])))
    return D


def stavba():
    os.makedirs(VEN, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    T.MATERIALY.update(DILY)
    sb = bpy.data.collections.new("kolecko"); bpy.context.scene.collection.children.link(sb)
    obs = [objekt(jm, s, T.material(jm), sb) for jm, s in kolecko().items()]
    bpy.context.view_layer.update()
    radky, spatne, L, H = [], [], [], []
    for o in obs:
        z = zmer(o); lo, hi = z["stred"] - z["velikost"] / 2, z["stred"] + z["velikost"] / 2; L.append(lo); H.append(hi)
        radky.append(dict(jmeno=o.name, rgb=list(DILY[o.name][1]), material=DILY[o.name][0], trojuhelniky=z["troj"], velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]]))
        print(f"DIL {o.name:12} troj {z['troj']:5} od {lo.round(3)} do {hi.round(3)} vady {z['vady']} prazdne {z['prazdne']} naruby {z['naruby']}")
        if z["vady"] or z["prazdne"] or z["naruby"]: spatne.append(o.name)
        if o.name.startswith("kolo") and np.abs(z["stred"] - v(0, .75, -2.2)).max() > 1e-4: spatne.append((o.name, "stred", z["stred"]))
    celkem = sum(q["trojuhelniky"] for q in radky); lo, hi = np.min(L, 0), np.max(H, 0)
    print("CELKEM troj", celkem, "od", lo.round(3), "do", hi.round(3), "velikost", (hi - lo).round(3), "SPATNE", spatne)
    # volny prostor: zadny bod vany nesmi byt v kvadru nad dnem
    from mathutils.bvhtree import BVHTree
    for o in obs:
        S = BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get())
        q = kvadr((0, 0, PODLAHA + 1.005), (2.4, 2.9, 2.0), 0); Q = BVHTree.FromPolygons(q[0], q[1])
        if S.overlap(Q): spatne.append((o.name, "zasahuje do nakladu"))
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(VEN, "kolecko.glb"), export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)
    with open(os.path.join(VEN, "kolecko.json"), "w", encoding="utf-8") as s:
        json.dump({"jednotka": "stud", "osy": "Roblox: Y nahoru, predek -Z, pocatek na zemi uprostred", "trojuhelniku_celkem": celkem, "kola": {"kolo": dict(osa_xyz=[0, .75, -2.2], polomer=POLOMER)},
                   "kola_poznamka": "kolo, kolo_kov a kolo_akcent se toci spolu kolem osy X", "naklad": dict(podlaha_y=PODLAHA, volno_xz=[2.4, 2.9]), "dily": radky}, s, indent=2, ensure_ascii=False)
    snimky()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "kolecko.blend"))
    assert not spatne and celkem <= 4500, (spatne, celkem)
    print("HOTOVO stavba")


def snimky():
    sc = bpy.context.scene
    sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.62, .78, .95, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
    for uhel, sila in (((48, 0, 140), 3.0), ((60, 0, -40), .6)):
        l = bpy.data.lights.new("s", "SUN"); l.energy, l.angle = sila, .08
        o = bpy.data.objects.new("s", l); o.rotation_euler = [math.radians(a) for a in uhel]; sb.objects.link(o)
    def barva(jm, rgb):
        T.MATERIALY[jm] = ("", rgb, .9, 0); return T.material(jm)
    objekt("zem", [kvadr((0, 0, -.5), (160, 160, 1.0), .01)], barva("zem", (120, 146, 74)), sb)
    p = v(0, -4.4, 0); post = []
    post.append(objekt("nohy", [kvadr(p + v(s * .5, 0, 1), (.96, .96, 2), .06) for s in (-1, 1)], barva("nohy", (70, 78, 104)), sb))
    post.append(objekt("trup", [kvadr(p + v(0, 0, 3), (2, .98, 2), .06)], barva("trup", (96, 168, 92)), sb))
    ruce = [tram(p + v(s * 1.42, -.1, 3.75), v(s * 1.18, -3.45, 2.32), .80, .80) for s in (-1, 1)]
    post.append(objekt("kuze", ruce + [valec(p + v(0, 0, 4), Z, [(.5, 0), (.6, .1), (.6, .9), (.5, 1)], 14)], barva("kuze", (236, 196, 150)), sb))
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); sb.objects.link(cam); sc.camera = cam; cam.data.clip_start = .05
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48; sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"
    def vyfot(cesta, odkud, cil, mm, wh):
        cam.location = odkud; cam.data.lens = mm; cam.rotation_euler = (Vector(cil) - Vector(odkud)).to_track_quat("-Z", "Y").to_euler()
        sc.render.resolution_x, sc.render.resolution_y = wh; sc.render.filepath = cesta; bpy.ops.render.render(write_still=True)
    vyfot(os.path.join(VEN, "nahled.png"), (8.2, 8.6, 5.6), (0, -1.1, 1.9), 46, (1500, 1200))
    if "detail" in sys.argv:
        k = sys.argv[-1]
        vyfot(k + "/k_bok.png", (11, -.6, 2.6), (0, -.6, 1.7), 48, (1500, 1000))
        vyfot(k + "/k_zdola.png", (-5.5, 6.5, 1.0), (0, .3, 1.2), 42, (1400, 1000))
        for o in post: o.hide_render = True
        vyfot(k + "/k_shora.png", (3.2, -7.0, 6.4), (0, -.6, 1.5), 45, (1400, 1100))
    for o in post: o.hide_render = True          # pohled z oci: 70 stupnu na vysku jako kamera v Robloxu
    vyfot(os.path.join(VEN, "nahled_ruce.png"), (0, -4.4, 4.6), (0, -4.4 + math.cos(math.radians(25)), 4.6 - math.sin(math.radians(25))), 36 / 2 / (math.tan(math.radians(35)) * 16 / 9), (1600, 900))
    for o in post: o.hide_render = False


def kontrola():
    with open(os.path.join(VEN, "kolecko.json"), encoding="utf-8") as s:
        zapis = json.load(s)
    c = os.path.join(VEN, "kolecko.glb"); surove = T.surove_glb(c)       # zaroven overi, ze uzly nemaji transformace
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=c); bpy.context.view_layer.update()
    obs = {o.name: o for o in bpy.data.objects}
    ok = set(obs) == {q["jmeno"] for q in zapis["dily"]} == set(surove)
    for q in zapis["dily"]:
        z = zmer(obs[q["jmeno"]], svar=True); lo, hi = surove[q["jmeno"]]
        d = max(np.abs(z["velikost"] - q["velikost"]).max(), np.abs(z["stred"] - q["stred"]).max(), np.abs(hi - lo - q["velikost"]).max(), np.abs((hi + lo) / 2 - q["stred"]).max())
        dobre = d < 1e-3 and z["troj"] == q["trojuhelniky"] and not (z["prazdne"] or z["naruby"] or z["vady"]); ok &= bool(dobre)
        print(f"  {q['jmeno']:12} troj {z['troj']:5} odchylka {d:.5f} vady {z['vady']} prazdne {z['prazdne']} naruby {z['naruby']} {'OK' if dobre else 'CHYBA'}")
    print("VYSLEDEK", "VSE OK" if ok else "CHYBA"); assert ok


if __name__ == "__main__":
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1]]()
