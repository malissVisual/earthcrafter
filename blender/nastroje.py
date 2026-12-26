"""Zakladni rucni nastroje pro hru STAVBA: lopata, krumpac, kladivo, pila, zednicka_lzice, kbelik.

Spusteni (B = "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe"):
  B -b --factory-startup -t 6 --python-exit-code 1 --python nastroje.py -- stavba    postavi, vyexportuje, vyfoti
  B -b --factory-startup -t 6 --python-exit-code 1 --python nastroje.py -- kontrola  znovu nacte exporty a zmeri je

Osy v tomto souboru (Blender): x = doprava, y = DOPREDU (pracovni konec), z = nahoru, 1 jednotka = 1 stud.
V Robloxu z toho je (x, z, -y): dopredu = -Z, nahoru = +Y. Pocatek (0,0,0) = misto, kde drzi ruka.
"""
import json
import math
import os
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

KOREN = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
VEN = os.path.join(KOREN, "nastroje")
MATERIALY = {  # pripona objektu: (napoveda, RGB, drsnost, kovovost jen pro nahled)
    "drevo": ("wood", (176, 116, 62), 0.75, 0.0),
    "kov": ("metal", (142, 152, 166), 0.42, 0.35),
    "akcent": ("accent", (222, 84, 44), 0.55, 0.0),
}
X, Y, Z = np.eye(3)
v = lambda *a: np.array(a, float)
jed = lambda a: a / np.linalg.norm(a)

# ------------------------------------------------------------------ tvary: kazdy vrati jednu uzavrenou slupku (V, F)


def slupka(V, F, zkos=0.0, uhel=35):
    """Srovna normaly ven a zkosi ostre hrany (lom vetsi nez uhel)."""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in V]
    for f in F:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if zkos:
        bm.normal_update()
        hrany = [e for e in bm.edges if e.calc_face_angle(0) > math.radians(uhel)]
        bmesh.ops.bevel(bm, geom=hrany, offset=zkos, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], ngon_method="EAR_CLIP")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.verts.index_update()
    r = [tuple(q.co) for q in bm.verts], [tuple(q.index for q in f.verts) for f in bm.faces]
    bm.free()
    return r


def potah(rady, dokola=False, **k):
    """Spoji prstence bodu; konce zavre vicky, nebo je spoji dokola."""
    n, m = len(rady[0]), len(rady)
    V = [p for r in rady for p in r]
    F = [(a * n + i, a * n + (i + 1) % n, (a + 1) % m * n + (i + 1) % n, (a + 1) % m * n + i)
         for a in range(m if dokola else m - 1) for i in range(n)]
    if not dokola:
        F += [tuple(range(n))[::-1], tuple(range((m - 1) * n, m * n))]
    return slupka(V, F, **k)


def kvadr(stred, rozmer, zkos, vrch=(1, 1), osy=np.eye(3)):
    """Zkoseny kvadr, vrch = zuzeni horni steny (x, y), osy = sloupce mistnich os."""
    a = v(*rozmer) / 2
    rada = lambda z, s: [v(*stred) + osy @ (v(x * s[0], y * s[1], z) * a) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    return potah([rada(-1, (1, 1)), rada(1, vrch)], zkos=zkos)


def tyc(body, miry, bok=X, dokola=False, roh=0.55, konec=0.05):
    """Osmihranna tyc podel lomene cary. miry = (pulka do boku, pulka na vysku) v kazdem bode, roh = podil seriznuti rohu."""
    B = [v(*b) for b in body]
    if len(miry) != len(B):
        miry = list(miry) * len(B)
    n = len(B)
    rady = []

    def prstenec(p, t, a, b, natah=1.0):
        h = jed(np.cross(bok, t)) * natah
        c = min(a, b) * roh
        return [p + bok * x + h * y for x, y in ((a - c, -b), (a, -b + c), (a, b - c), (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c), (-a + c, -b))]
    for i, (p, (a, b)) in enumerate(zip(B, miry)):
        pred = jed(p - B[i - 1]) if i or dokola else None
        po = jed(B[(i + 1) % n] - p) if i < n - 1 or dokola else None
        if pred is None or po is None:
            t = po if pred is None else pred
            s = 1 if pred is None else -1
            k = min(konec, a * 0.6, b * 0.6)
            dva = [prstenec(p, t, a - k, b - k), prstenec(p + t * s * k, t, a, b)]
            rady += dva if s == 1 else dva[::-1]
        else:
            t = jed(pred + po)
            rady.append(prstenec(p, t, a, b, 1 / max(t @ po, 0.5)))
    return potah(rady, dokola)


def deska(obrys, tl, zkos, na, dira=None):
    """Vysunuty obrys (seznam 2D bodu), na(a, b, t) -> bod v prostoru, t = tloustka. dira = vnitrni obrys se stejnym poctem bodu."""
    n = len(obrys)
    V = [na(a, b, t) for o in ((obrys, dira) if dira else (obrys,)) for t in (-tl / 2, tl / 2) for a, b in o]
    if dira is None:
        F = [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    else:
        F = []
        for i in range(n):
            j = (i + 1) % n
            F += [(i, j, 2 * n + j, 2 * n + i), (n + i, n + j, 3 * n + j, 3 * n + i), (i, j, n + j, n + i), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i)]
    return slupka(V, F, zkos=zkos)


def rotace(profil, n, stred=(0, 0), uzavreny=False):
    """Otoci profil (polomer, z) kolem svisle osy. Neuzavreny profil zacina i konci vickem."""
    rady = [[v(stred[0] + r * math.cos(2 * math.pi * (i + 0.5) / n), stred[1] + r * math.sin(2 * math.pi * (i + 0.5) / n), z) for i in range(n)] for r, z in profil]
    return potah(rady, uzavreny)


svisle = lambda a, b, t: v(t, a, b)       # deska v rovine dopredu-nahoru (pila)
lezato = lambda z: lambda a, b, t: v(a, b, z + t)  # deska v rovine doprava-dopredu (lzice)

# ------------------------------------------------------------------ nastroje


def lopata():
    drevo = [tyc([(0, -0.98, 0), (0, -0.6, 0), (0, 1.3, 0), (0, 1.85, 0)], [(.16, .16), (.145, .145), (.145, .145), (.165, .165)])]
    list_ = []
    for y, w, z, k, tl in ((1.98, .55, .00, .15, .13), (2.35, .60, -.09, .18, .13), (2.70, .58, -.12, .18, .12), (2.95, .45, -.10, .13, .10), (3.10, .28, -.06, .06, .08), (3.20, .10, -.02, .01, .06)):
        u = (-1, -.55, 0, .55, 1)
        list_.append([v(w * t, y, z + k * t * t) for t in u] + [v(w * t * .97, y, z + k * t * t - tl) for t in u[::-1]])
    kov = [potah(list_, zkos=.022, uhel=48),
           tyc([(0, 1.52, 0), (0, 1.66, 0), (0, 2.02, -.02), (0, 2.62, -.13)], [(.225, .225), (.225, .225), (.25, .20), (.09, .07)]),
           tyc([(0, 1.50, 0), (0, 1.64, 0)], [(.265, .265)], konec=.035)]
    for s in (-1, 1):  # naslapy pro nohu
        kov.append(tyc([(s * .16, 2.01, -.045), (s * .36, 2.01, -.005), (s * .57, 2.01, .095)], [(.10, .10)], bok=Y, roh=.35, konec=.03))
    akcent = [tyc([(-.13, -.86, 0), (.13, -.86, 0), (.40, -1.12, 0), (.40, -1.21, 0), (-.40, -1.21, 0), (-.40, -1.12, 0)], [(.125, .095)], bok=Z, dokola=True)]
    return dict(drevo=drevo, kov=kov, akcent=akcent)


def krumpac():
    drevo = [tyc([(0, -.62, 0), (0, -.2, 0), (0, 1.5, 0), (0, 2.2, 0), (0, 3.0, 0)], [(.15, .18), (.14, .165), (.14, .165), (.16, .19), (.175, .205)])]
    akcent = [tyc([(0, -1.0, 0), (0, -.86, 0), (0, -.55, 0)], [(.20, .235), (.20, .235), (.17, .20)], konec=.06)]
    y = 2.62
    kov = [kvadr((0, y, 0), (.60, .62, .66), .07),
           # hrot miri dolu (smer uderu), ploche dlato nahoru; oba konce se stacely k ruce
           tyc([(0, y, -.20), (0, y - .02, -.62), (0, y - .13, -1.02), (0, y - .34, -1.42)], [(.22, .25), (.19, .21), (.135, .145), (.035, .035)], konec=.02),
           tyc([(0, y, .20), (0, y - .02, .58), (0, y - .11, .92), (0, y - .27, 1.24)], [(.22, .25), (.21, .19), (.29, .125), (.38, .05)], konec=.025)]
    return dict(drevo=drevo, kov=kov, akcent=akcent)


def kladivo():
    drevo = [tyc([(0, -.32, 0), (0, 0, 0), (0, .55, 0), (0, 1.0, 0), (0, 1.6, 0)], [(.15, .17), (.165, .19), (.125, .145), (.125, .145), (.14, .165)])]
    akcent = [tyc([(0, -.60, 0), (0, -.48, 0), (0, -.26, 0)], [(.19, .215), (.19, .215), (.17, .19)], konec=.05)]
    y = 1.29
    kov = [kvadr((0, y, .02), (.46, .48, .44), .055),
           tyc([(0, y, -.12), (0, y, -.42)], [(.17, .17)]),
           tyc([(0, y, -.34), (0, y, -.44), (0, y, -.68)], [(.22, .22), (.28, .28), (.28, .28)], roh=.6, konec=.05)]
    for s in (-1, 1):  # rozdvojeny pazour, stoci se k ruce
        kov.append(tyc([(s * .115, y + .02, .16), (s * .125, y - .01, .36), (s * .145, y - .13, .55), (s * .17, y - .36, .70)], [(.105, .19), (.10, .15), (.09, .10), (.07, .035)], konec=.02))
    return dict(drevo=drevo, kov=kov, akcent=akcent)


def pila():
    # list: hrbet nahore, zuby dolu
    y0, y1, hor0, hor1, dol0, dol1 = .42, 2.60, .36, .30, -.40, -.13
    n = 8
    spod = lambda t: dol0 + (dol1 - dol0) * t - .05 * math.sin(math.pi * t)  # mirne brisko; na rovne care by vznikaly prazdne trojuhelniky
    obrys = [(y0, hor0), (y0, dol0)]
    zacatek, konec = .80, 2.52
    for i in range(n):
        a, b = zacatek + (konec - zacatek) * i / n, zacatek + (konec - zacatek) * (i + 1) / n
        ta, tb = (a - y0) / (y1 - y0), (b - y0) / (y1 - y0)
        if i == 0:
            obrys.append((a, spod(ta)))
        obrys += [(a + (b - a) * .62, spod((ta + tb) / 2) - .19), (b, spod(tb))]
    obrys += [(y1, spod(1)), (y1, hor1 - .12), (y1 - .12, hor1)]
    kov = [deska(obrys, .10, .02, svisle)]
    for y, z in ((.66, .17), (.62, -.16)):  # nyty skrz rukojet
        kov.append(tyc([(-.205, y, z), (.205, y, z)], [(.085, .085)], bok=Y, roh=.6, konec=.025))
    akcent = [tyc([(0, .74, .355), (0, y1 + .0, .30)], [(.095, .085)], konec=.03)]
    vnejsi = [(-.27, -.50), (.10, -.56), (.52, -.47), (.84, -.30), (.93, .05), (.84, .38), (.50, .50), (.10, .47), (-.24, .56), (-.40, .42), (-.24, .10), (-.36, -.28)]
    vnitrni = [(.12, -.27), (.22, -.30), (.33, -.27), (.41, -.18), (.43, .02), (.41, .18), (.34, .26), (.25, .27), (.17, .25), (.14, .18), (.17, .02), (.13, -.16)]
    drevo = [deska(vnejsi, .30, .05, svisle, vnitrni)]
    return dict(drevo=drevo, kov=kov, akcent=akcent)


def zednicka_lzice():
    drevo = [tyc([(0, -.26, 0), (0, -.05, 0), (0, .16, 0), (0, .38, 0)], [(.145, .145), (.17, .17), (.155, .155), (.12, .12)])]
    akcent = [tyc([(0, -.42, 0), (0, -.34, 0), (0, -.22, 0)], [(.165, .165), (.18, .18), (.155, .155)], konec=.05)]
    z = -.25
    kov = [tyc([(0, .32, 0), (0, .46, 0)], [(.155, .155)], konec=.03),
           tyc([(0, .40, 0), (0, .60, 0), (0, .69, -.07), (0, .74, z + .06), (0, .96, z + .045)], [(.095, .095), (.095, .095), (.10, .09), (.13, .08), (.06, .03)], konec=.02),
           deska([(-.27, .50), (.27, .50), (.46, .62), (.46, .74), (.07, 1.37), (-.07, 1.37), (-.46, .74), (-.46, .62)], .09, .025, lezato(z))]
    return dict(drevo=drevo, kov=kov, akcent=akcent)


def kbelik():
    n = 16
    hor, dol, R, r = -.46, -1.48, .68, .48     # okraj, dno, polomer nahore a dole
    pol = lambda z: r + (R - r) * (z - dol) / (hor - dol)
    telo = [(r - .05, dol), (r, dol + .05), (pol(hor - .12), hor - .12), (R + .055, hor - .10), (R + .055, hor - .03), (R + .02, hor), (R - .05, hor), (R - .085, hor - .035), (pol(dol + .12) - .085, dol + .12)]
    kov = [rotace(telo, n)]
    z = hor - .20                                # cepy drzadla vpredu a vzadu: drzadlo bezi podel osy dopredu
    k = R + .035
    kov.append(tyc([(0, -k, z), (0, -k * .97, z + .22), (0, -k * .72, z + .50), (0, -.36, 0), (0, .36, 0), (0, k * .72, z + .50), (0, k * .97, z + .22), (0, k, z)], [(.055, .055)], konec=.02))
    for s in (-1, 1):
        kov.append(tyc([(0, s * (pol(z) - .05), z), (0, s * (R + .11), z)], [(.12, .12)], konec=.03))
    drevo = [tyc([(0, -.32, 0), (0, 0, 0), (0, .32, 0)], [(.115, .115), (.13, .13), (.115, .115)], konec=.04)]
    a, b = dol + .30, dol + .52
    akcent = [rotace([(pol(a) - .04, a), (pol(a) + .015, a), (pol(a + .03) + .04, a + .03), (pol(b - .03) + .04, b - .03), (pol(b) + .015, b), (pol(b) - .04, b)], n, uzavreny=True)]
    return dict(drevo=drevo, kov=kov, akcent=akcent)


NASTROJE = {f.__name__: f for f in (lopata, krumpac, kladivo, pila, zednicka_lzice, kbelik)}

# ------------------------------------------------------------------ objekty, mereni, export


def material(jm):
    _, rgb, drsnost, kovovost = MATERIALY[jm]
    m = bpy.data.materials.new(jm)
    m.use_backface_culling = True  # jako MeshPart: obracena plocha by v nahledu chybela
    lin = [((c / 255 + .055) / 1.055) ** 2.4 for c in rgb]
    m.diffuse_color = (*lin, 1)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = drsnost
    b.inputs["Metallic"].default_value = kovovost
    return m


def objekt(jmeno, slupky, mat, sbirka):
    V, F = [], []
    for sv, sf in slupky:
        F += [tuple(i + len(V) for i in f) for f in sf]
        V += sv
    me = bpy.data.meshes.new(jmeno)
    me.from_pydata(V, [], F)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")   # jednoducha krabicova projekce, vse v rozsahu 0-1
    bm.normal_update()
    for f in bm.faces:
        o = max(range(3), key=lambda i: abs(f.normal[i]))
        a, b = [i for i in range(3) if i != o]
        for l in f.loops:
            l[uv].uv = (l.vert.co[a] / 8 + .5, l.vert.co[b] / 8 + .5)
    bm.to_mesh(me); bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(jmeno, me)
    sbirka.objects.link(ob)
    return ob


def zmer(ob, svar=False):
    """Rozmery v osach Robloxu, trojuhelniky a chyby site (po svareni bodu, ktere format rozdeluje kvuli normalam)."""
    M = ob.matrix_world
    P = np.array([M @ q.co for q in ob.data.vertices])
    P = np.column_stack([P[:, 0], P[:, 2], -P[:, 1]])
    lo, hi = P.min(0), P.max(0)
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.transform(M)
    troj = sum(len(f.verts) - 2 for f in bm.faces)
    if svar:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
    vady = sum(not e.is_manifold for e in bm.edges) + sum(not q.link_faces for q in bm.verts) + sum(not e.is_contiguous for e in bm.edges)
    prazdne = sum(f.calc_area() < 1e-7 for f in bm.faces)
    # objem kazde slupky zvlast: zaporny = normaly dovnitr
    zbyva, objemy = set(bm.faces), []
    while zbyva:
        fronta, dil = [zbyva.pop()], []
        while fronta:
            f = fronta.pop(); dil.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in zbyva:
                        zbyva.discard(g); fronta.append(g)
        objemy.append(sum(f.verts[0].co.dot(f.verts[i].co.cross(f.verts[i + 1].co)) / 6 for f in dil for i in range(1, len(f.verts) - 1)))
    bm.free()
    return dict(troj=troj, velikost=(hi - lo), stred=(lo + hi) / 2, vady=vady, prazdne=prazdne, slupek=len(objemy), naruby=sum(o <= 0 for o in objemy))


def export(objekty, cesta):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objekty:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objekty[0]
    # soubor nese cisla 1:1 (1 = 1 stud); pri importu do Studia zvolit jednotku Stud
    bpy.ops.export_scene.fbx(filepath=cesta + ".fbx", use_selection=True, object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                             global_scale=0.01, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", bake_space_transform=True,
                             mesh_smooth_type="FACE", use_tspace=False, add_leaf_bones=False, bake_anim=False)
    bpy.ops.export_scene.gltf(filepath=cesta + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=False, export_normals=True)


def nahled(sbirky):
    sc = bpy.context.scene
    sb = bpy.data.collections.new("Nahled"); sc.collection.children.link(sb)
    # nastroje stoji pracovnim koncem nahoru; kbelik visi tak, jak se drzi. (x, natoceni kolem svisle osy)
    mista = dict(lopata=(0, 28), krumpac=(2.35, 62), kladivo=(4.45, 62), pila=(6.2, 66), zednicka_lzice=(7.95, 28), kbelik=(9.7, 55))
    for jm, (x, uhel) in mista.items():
        R = Matrix.Rotation(math.radians(uhel), 4, "Z") @ (Matrix() if jm == "kbelik" else Matrix.Rotation(math.radians(90), 4, "X"))
        obs = sbirky[jm]
        P = np.array([R @ q.co for o in obs for q in o.data.vertices])
        lo, hi = P.min(0), P.max(0)
        T = Matrix.Translation((x - (lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])) @ R
        for o in obs:
            k = bpy.data.objects.new("nahled_" + o.name, o.data); k.matrix_world = T; sb.objects.link(k)
    w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.72, .82, .95, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = .5
    for jm, uhel, sila in (("Slunce", (48, 0, -38), 2.6), ("Protisvetlo", (62, 0, 140), .6)):
        l = bpy.data.lights.new(jm, "SUN"); l.energy, l.angle = sila, .12
        o = bpy.data.objects.new(jm, l); o.rotation_euler = [math.radians(a) for a in uhel]; sb.objects.link(o)
    me = bpy.data.meshes.new("Podlaha"); me.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
    m = bpy.data.materials.new("Podlaha"); m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.20, .30, .19, 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1
    me.materials.append(m); sb.objects.link(bpy.data.objects.new("Podlaha", me))
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); sb.objects.link(cam); sc.camera = cam
    cam.data.lens = 70
    cil = Vector((4.95, 0, 2.05)); cam.location = cil + Vector((0, -22.5, 9.0))
    cam.rotation_euler = (cil - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.engine = "BLENDER_EEVEE"; sc.eevee.taa_render_samples = 48
    sc.render.resolution_x, sc.render.resolution_y = 1920, 960
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = os.path.join(VEN, "nahled.png")
    bpy.ops.render.render(write_still=True)


def stavba():
    os.makedirs(VEN, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = {k: material(k) for k in MATERIALY}
    sbirky, zapis = {}, {"jednotka": "stud", "osy": "Roblox: Y nahoru, dopredu -Z, pocatek = uchop", "nastroje": {}}
    for jm, f in NASTROJE.items():
        sb = bpy.data.collections.new(jm); bpy.context.scene.collection.children.link(sb)
        sbirky[jm] = [objekt(f"{jm}_{k}", s, mat[k], sb) for k, s in f().items()]
        bpy.context.view_layer.update()
        zapis["nastroje"][jm] = radky = []
        for o in sbirky[jm]:
            z = zmer(o); k = o.name.rsplit("_", 1)[1]
            assert not (z["vady"] or z["prazdne"] or z["naruby"]), (o.name, z)
            radky.append(dict(jmeno=o.name, material=MATERIALY[k][0], rgb=list(MATERIALY[k][1]), trojuhelniky=z["troj"],
                              velikost=[round(float(a), 4) for a in z["velikost"]], stred=[round(float(a), 4) for a in z["stred"]]))
        assert sum(r["trojuhelniky"] for r in radky) <= 1500, jm
        export(sbirky[jm], os.path.join(VEN, jm))
    with open(os.path.join(VEN, "nastroje.json"), "w", encoding="utf-8") as s:
        json.dump(zapis, s, indent=2, ensure_ascii=False)
    for jm in NASTROJE:  # originaly lezi vsechny v pocatku, v .blend i na snimku je videt rada v kolekci Nahled
        bpy.data.collections[jm].hide_viewport = bpy.data.collections[jm].hide_render = True
    nahled(sbirky)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(VEN, "nastroje.blend"))
    print("HOTOVO stavba")

# ------------------------------------------------------------------ kontrola exportu


def surove_glb(cesta):
    """Meze primo z cisel v souboru (glTF je Y nahoru, stejne jako Roblox)."""
    with open(cesta, "rb") as s:
        d = s.read()
    j = json.loads(d[20:20 + struct.unpack("<I", d[12:16])[0]])
    r = {}
    for u in j["nodes"]:
        assert not any(k in u for k in ("translation", "rotation", "scale", "matrix")), u
        a = j["accessors"][j["meshes"][u["mesh"]]["primitives"][0]["attributes"]["POSITION"]]
        r[u["name"]] = v(*a["min"]), v(*a["max"])
    return r


def surove_fbx(cesta):
    from io_scene_fbx import parse_fbx
    koren, _ = parse_fbx.parse(cesta)
    najdi = lambda e, i: [x for x in e.elems if x.id == i]
    P70 = lambda e: {p.props[0]: p.props[4:] for b in najdi(e, b"Properties70") for p in b.elems}
    g = P70(najdi(koren, b"GlobalSettings")[0])
    obj = najdi(koren, b"Objects")[0]
    geo = {e.props[0]: e for e in najdi(obj, b"Geometry")}
    mod = {e.props[0]: e for e in najdi(obj, b"Model")}
    r = {}
    for c in najdi(koren, b"Connections")[0].elems:
        a, b = c.props[1], c.props[2]
        if a in geo and b in mod:
            V = np.array(najdi(geo[a], b"Vertices")[0].props[0]).reshape(-1, 3)
            t = P70(mod[b])
            assert np.allclose(t.get(b"Lcl Rotation", (0, 0, 0)), 0) and np.allclose(t.get(b"Lcl Translation", (0, 0, 0)), 0), t
            m = np.array(t.get(b"Lcl Scaling", (1, 1, 1)))
            r[mod[b].props[1].split(b"\x00")[0].decode()] = (V * m).min(0), (V * m).max(0)
    return r, {k.decode(): g[k][0] for k in (b"UpAxis", b"UpAxisSign", b"FrontAxis", b"FrontAxisSign", b"UnitScaleFactor")}


def kontrola():
    with open(os.path.join(VEN, "nastroje.json"), encoding="utf-8") as s:
        zapis = json.load(s)["nastroje"]
    chyby = 0
    for jm, radky in zapis.items():
        for pripona in ("fbx", "glb"):
            bpy.ops.wm.read_factory_settings(use_empty=True)
            c = os.path.join(VEN, f"{jm}.{pripona}")
            if pripona == "fbx":
                bpy.ops.preferences.addon_enable(module="io_scene_fbx")
                bpy.ops.import_scene.fbx(filepath=c, global_scale=100)  # soubor je v cm-jednotkach 1:1, Blender deli stem
                surove, osy = surove_fbx(c)
            else:
                bpy.ops.import_scene.gltf(filepath=c)
                surove, osy = surove_glb(c), ""
            bpy.context.view_layer.update()
            obs = {o.name: o for o in bpy.data.objects}
            ok = set(obs) == {r["jmeno"] for r in radky} == set(surove)
            for r in radky:
                z = zmer(obs[r["jmeno"]], svar=True)
                lo, hi = surove[r["jmeno"]]
                d = max(np.abs(z["velikost"] - r["velikost"]).max(), np.abs(z["stred"] - r["stred"]).max(), np.abs(hi - lo - r["velikost"]).max(), np.abs((hi + lo) / 2 - r["stred"]).max())
                dobre = d < 1e-3 and z["troj"] == r["trojuhelniky"] and not (z["vady"] or z["prazdne"] or z["naruby"])
                ok &= dobre
                print(f"  {pripona} {r['jmeno']:24} troj {z['troj']:4} odchylka {d:.5f} vady {z['vady']} prazdne {z['prazdne']} slupek {z['slupek']} naruby {z['naruby']} {'OK' if dobre else 'CHYBA'}")
            print("KONTROLA", jm, pripona, "OK" if ok else "CHYBA", osy)
            chyby += not ok
        lo = np.min([v(*r["stred"]) - v(*r["velikost"]) / 2 for r in radky], 0); hi = np.max([v(*r["stred"]) + v(*r["velikost"]) / 2 for r in radky], 0)
        print("CELEK", jm, "troj", sum(r["trojuhelniky"] for r in radky), "velikost", (hi - lo).round(3), "od", lo.round(3), "do", hi.round(3))
    print("VYSLEDEK", "VSE OK" if not chyby else f"CHYB {chyby}")
    assert not chyby


if __name__ == "__main__":  # stromy.py odsud bere mereni a kontrolu
    {"stavba": stavba, "kontrola": kontrola}[sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "stavba"]()
