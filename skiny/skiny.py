# Skiny do shopu: lopata, krumpac a pracovnik v 6 stylech. Tvary jsou puvodni (nastroje.py a stavar.py), styl meni barvy a prida ozdoby.
#   blender -b --factory-startup -P skiny.py -- nastroje     -> skiny_nastroje.png
#   blender -b --factory-startup -P skiny.py -- pracovnici   -> skiny_pracovnici.png
#   blender -b --factory-startup -P skiny.py -- export       -> skiny_ozdoby.glb, skiny_ozdoby.json (poloha kusu), skiny_barvy.lua (tabulka pro Skiny.SkinyData)
import importlib.util
import json
import math
import os
import sys
import types

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.normpath(os.path.join(HERE, "..", "earthcrafter", "blender", "nastroje.py"))
rad = math.radians


def lin(c):
    return tuple((v / 255 / 12.92) if v / 255 <= 0.04045 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in c) + (1.0,)


# barva: (RGB, druh). Druhy odpovidaji materialum v Robloxu: plast, kov, neon, sklo, drevo
WHITE, RED = ((250, 246, 240), "plast"), ((226, 44, 62), "plast")
STYLES = {
    "CANDY": dict(
        tool=dict(kov=((255, 132, 178), "plast"), drevo=WHITE, akcent=RED, zdob=RED, zdob2=WHITE),
        body=dict(helma=((255, 132, 178), "plast"), vesta=RED, triko=((255, 226, 236), "plast"), kosile=((255, 170, 200), "plast"), kalhoty=((246, 240, 236), "plast"), kalhoty2=RED,
                  kuze=RED, kuze2=((168, 24, 46), "plast"), reflex=WHITE, tmava=((150, 34, 60), "plast"), rukavice=WHITE, rukavice2=RED, zdob=WHITE, zdob2=RED)),
    "FROST": dict(
        tool=dict(kov=((128, 214, 250), "sklo"), drevo=((226, 240, 250), "plast"), akcent=((44, 118, 208), "plast"), zdob=((196, 240, 255), "sklo"), zdob2=((110, 220, 255), "neon")),
        body=dict(helma=((150, 220, 250), "plast"), vesta=((44, 118, 208), "plast"), triko=((226, 240, 250), "plast"), kosile=((170, 210, 240), "plast"), kalhoty=((54, 84, 140), "plast"), kalhoty2=((36, 60, 108), "plast"),
                  kuze=((214, 232, 244), "plast"), kuze2=((120, 170, 214), "plast"), reflex=((130, 230, 255), "neon"), tmava=((30, 54, 100), "plast"), rukavice=((236, 246, 252), "plast"), rukavice2=((44, 118, 208), "plast"),
                  zdob=((190, 238, 255), "sklo"), zdob2=((130, 230, 255), "neon"))),
    "LAVA": dict(
        tool=dict(kov=((52, 42, 44), "plast"), drevo=((78, 48, 42), "drevo"), akcent=((255, 96, 20), "neon"), zdob=((255, 96, 16), "neon"), zdob2=((255, 186, 40), "neon")),
        body=dict(helma=((56, 44, 46), "plast"), vesta=((214, 48, 26), "plast"), triko=((58, 46, 48), "plast"), kosile=((255, 120, 30), "plast"), kalhoty=((46, 38, 42), "plast"), kalhoty2=((30, 24, 28), "plast"),
                  kuze=((84, 48, 40), "plast"), kuze2=((44, 30, 30), "plast"), reflex=((255, 128, 24), "neon"), tmava=((26, 22, 24), "plast"), rukavice=((214, 48, 26), "plast"), rukavice2=((255, 128, 24), "neon"),
                  zdob=((255, 96, 16), "neon"), zdob2=((255, 186, 40), "neon"))),
    "CYBER": dict(
        tool=dict(kov=((54, 62, 82), "kov"), drevo=((28, 30, 42), "plast"), akcent=((255, 40, 170), "neon"), zdob=((0, 240, 255), "neon"), zdob2=((255, 40, 170), "neon")),
        body=dict(helma=((32, 36, 50), "plast"), vesta=((44, 50, 70), "plast"), triko=((24, 26, 38), "plast"), kosile=((255, 40, 170), "plast"), kalhoty=((26, 28, 40), "plast"), kalhoty2=((50, 56, 78), "plast"),
                  kuze=((58, 64, 88), "plast"), kuze2=((24, 26, 38), "plast"), reflex=((0, 240, 255), "neon"), tmava=((14, 16, 24), "plast"), rukavice=((44, 50, 70), "plast"), rukavice2=((255, 40, 170), "neon"),
                  cervena=((255, 40, 170), "neon"), zdob=((0, 240, 255), "neon"), zdob2=((255, 40, 170), "neon"))),
    "ROYAL": dict(
        tool=dict(kov=((255, 200, 52), "kov"), drevo=((92, 40, 150), "plast"), akcent=((255, 200, 52), "kov"), zdob=((226, 30, 70), "sklo"), zdob2=((255, 226, 120), "kov")),
        body=dict(helma=((108, 46, 176), "plast"), vesta=((132, 58, 206), "plast"), triko=((250, 244, 232), "plast"), kosile=((255, 200, 52), "kov"), kalhoty=((70, 32, 120), "plast"), kalhoty2=((255, 200, 52), "kov"),
                  kuze=((112, 50, 40), "plast"), kuze2=((255, 200, 52), "kov"), reflex=((255, 206, 70), "kov"), tmava=((54, 26, 88), "plast"), rukavice=((250, 244, 232), "plast"), rukavice2=((255, 200, 52), "kov"),
                  zdob=((255, 200, 52), "kov"), zdob2=((226, 30, 70), "sklo"))),
    "GALAXY": dict(
        tool=dict(kov=((62, 40, 150), "plast"), drevo=((30, 24, 66), "plast"), akcent=((240, 90, 210), "neon"), zdob=((255, 236, 130), "neon"), zdob2=((120, 200, 255), "neon")),
        body=dict(helma=((62, 40, 150), "plast"), vesta=((44, 32, 104), "plast"), triko=((92, 62, 190), "plast"), kosile=((240, 90, 210), "plast"), kalhoty=((26, 22, 58), "plast"), kalhoty2=((92, 62, 190), "plast"),
                  kuze=((52, 38, 110), "plast"), kuze2=((240, 90, 210), "plast"), reflex=((196, 150, 255), "neon"), tmava=((22, 18, 46), "plast"), rukavice=((120, 84, 220), "plast"), rukavice2=((255, 236, 130), "neon"),
                  zdob=((255, 236, 130), "neon"), zdob2=((240, 90, 210), "neon"))),
}
KINDS = {"plast": (0.0, 0.45, 0), "kov": (0.75, 0.28, 0), "neon": (0.0, 0.5, 1.5), "sklo": (0.0, 0.08, 0.12), "drevo": (0.0, 0.8, 0), "karta": (0.0, 1.0, 1.0)}


def material(paint):
    color, kind = paint
    name = "%s_%d_%d_%d" % ((kind,) + tuple(color))
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    metallic, rough, glow = KINDS[kind]
    p.inputs["Base Color"].default_value = lin(color)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    if kind == "karta":  # rovnomerne pozadi bez stinu
        p.inputs["Base Color"].default_value = (0, 0, 0, 1)
        p.inputs["Specular IOR Level"].default_value = 0
    if glow:
        p.inputs["Emission Color"].default_value = lin(color)
        p.inputs["Emission Strength"].default_value = glow
    return m


def put(mesh, paint, matrix, smooth=True):
    mesh = mesh.copy()
    mesh.materials.clear()
    mesh.materials.append(material(paint))
    if smooth:
        mesh.shade_smooth()
        mesh.set_sharp_from_angle(angle=rad(32))
    ob = bpy.data.objects.new("kus", mesh)
    ob.matrix_world = matrix
    bpy.context.scene.collection.objects.link(ob)
    return ob


# --- ozdoby (sdilene tvary) -----------------------------------------------------------------------------
def finish(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("ozdoba")
    bm.to_mesh(me)
    bm.free()
    return me


def tube(points, r, n=6, closed=False):  # r = polomer, nebo seznam polomeru
    bm = bmesh.new()
    pts, rings, q, last = [Vector(p) for p in points], [], None, None
    for i, p in enumerate(pts):
        a = pts[i - 1] if (i or closed) else p
        b = pts[(i + 1) % len(pts)] if (i < len(pts) - 1 or closed) else p
        d = (b - a).normalized()
        q = d.to_track_quat("Z", "Y") if q is None else last.rotation_difference(d) @ q
        last = d
        w = r[i] if isinstance(r, (list, tuple)) else r
        rings.append([bm.verts.new(p + q @ Vector((w * math.cos(2 * math.pi * k / n), w * math.sin(2 * math.pi * k / n), 0))) for k in range(n)])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for a, b in pairs:
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
    return finish(bm)


def spike(at, direction, length, r, n=5):
    """krystal: kratky hranol se spickou"""
    bm = bmesh.new()
    d = Vector(direction).normalized()
    q, at = d.to_track_quat("Z", "Y"), Vector(at)
    rings = [[bm.verts.new(at + q @ Vector((k * r * math.cos(2 * math.pi * i / n), k * r * math.sin(2 * math.pi * i / n), z * length))) for i in range(n)] for z, k in ((-0.15, 0.8), (0.45, 1.0))]
    top = bm.verts.new(at + d * length)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        bm.faces.new((rings[1][i], rings[1][j], top))
    bm.faces.new(rings[0])
    return finish(bm)


def gem(at, r, squash=0.6, normal=(0, 0, 1), detail=1):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=r)
    q = Vector(normal).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation(at) @ q @ Matrix.Diagonal((1, 1, squash, 1)), verts=bm.verts)
    return finish(bm)


def star(at, r, normal, thick=0.03, turn=0.0):
    bm = bmesh.new()
    q = Vector(normal).normalized().to_track_quat("Z", "Y")
    rows = []
    for z in (-thick, thick):
        rows.append([bm.verts.new(Vector(at) + q @ Vector(((r if i % 2 == 0 else r * 0.45) * math.cos(math.pi * i / 5 + turn), (r if i % 2 == 0 else r * 0.45) * math.sin(math.pi * i / 5 + turn), z))) for i in range(10)])
    for i in range(10):
        j = (i + 1) % 10
        bm.faces.new((rows[0][i], rows[0][j], rows[1][j], rows[1][i]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[1])
    return finish(bm)


def helix(y0, y1, r, turns, phase=0.0):
    n = int(turns * 16)
    return [(r * math.cos(2 * math.pi * turns * i / n + phase), y0 + (y1 - y0) * i / n, r * math.sin(2 * math.pi * turns * i / n + phase)) for i in range(n + 1)]


def ring(y, rx, rz, n=24):
    return [(rx * math.cos(2 * math.pi * i / n), y, rz * math.sin(2 * math.pi * i / n)) for i in range(n)]


def crown(y, r, h, count=6):
    """koruna kolem nasady: obruc a zuby dopredu (+Y)"""
    bm = bmesh.new()
    n = count * 2
    low, high = [], []
    for grow in (1.0, 1.14):
        low.append([bm.verts.new((r * grow * math.cos(2 * math.pi * i / n), y, r * grow * math.sin(2 * math.pi * i / n))) for i in range(n)])
        high.append([bm.verts.new((r * (grow + (0.25 if i % 2 == 0 else 0)) * math.cos(2 * math.pi * i / n), y + (h if i % 2 == 0 else h * 0.4), r * (grow + (0.25 if i % 2 == 0 else 0)) * math.sin(2 * math.pi * i / n))) for i in range(n)])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((low[0][i], low[0][j], high[0][j], high[0][i]))
        bm.faces.new((low[1][i], low[1][j], high[1][j], high[1][i]))
        bm.faces.new((high[0][i], high[0][j], high[1][j], high[1][i]))
        bm.faces.new((low[0][i], low[0][j], low[1][j], low[1][i]))
    return finish(bm)


# povrch listu lopaty (stejna cisla jako nastroje.lopata): horni strana v bode x, y
BLADE = ((1.98, .55, .00, .15, .13), (2.35, .60, -.09, .18, .13), (2.70, .58, -.12, .18, .12), (2.95, .45, -.10, .13, .10), (3.10, .28, -.06, .06, .08), (3.20, .10, -.02, .01, .06))


def blade(x, y, top=True):
    for a, b in zip(BLADE, BLADE[1:]):
        if y <= b[0]:
            k = max(0, (y - a[0]) / (b[0] - a[0]))
            w, z, bend, thick = (a[i] + (b[i] - a[i]) * k for i in range(1, 5))
            return z + bend * (x / w) ** 2 - (0 if top else thick)
    return -0.02


def on_blade(points, up=0.012):
    return [(x, y, blade(x, y) + up) for x, y in points]


HEAD_Y = 2.62  # hlava krumpace


def on_pick(points, side):
    """body na boku hlavy krumpace: z = podel hrotu, h = napric. Bok se k hrotu zuzuje."""
    out = []
    for z, h in points:
        z_abs = abs(z)
        spine = ((0, 0), (.62, -.02), (1.02, -.13), (1.42, -.34)) if z < 0 else ((0, 0), (.58, -.02), (.92, -.11), (1.24, -.27))
        width = ((0, .30), (.33, .30), (.34, .215), (.62, .19), (1.02, .135), (1.42, .035)) if z < 0 else ((0, .30), (.33, .30), (.34, .22), (.58, .21), (.92, .29), (1.24, .38))

        def along(table):
            for a, b in zip(table, table[1:]):
                if z_abs <= b[0]:
                    return a[1] + (b[1] - a[1]) * (z_abs - a[0]) / (b[0] - a[0])
            return table[-1][1]
        out.append((side * (along(width) + 0.004), HEAD_Y + along(spine) + h, z))
    return out


def decorate(style, tool):
    """seznam (sit, "zdob" nebo "zdob2")"""
    shovel, out = tool == "lopata", []
    if style == "CANDY":
        out.append((tube(helix(-0.75 if shovel else -0.45, 1.45 if shovel else 2.2, 0.135 if shovel else 0.15, 4.5 if shovel else 5, 0), 0.042), "zdob"))
        if shovel:
            for y in (2.42, 2.72, 2.98):
                half = 0.50 if y < 2.8 else 0.34
                out.append((tube(on_blade([(x * half / 5, y - abs(x) * 0.035) for x in range(-5, 6)], 0.004), 0.034), "zdob2"))
        else:
            for z in (-1.0, -0.72, -0.48, 0.48, 0.72, 0.98):
                r = 0.20 if abs(z) < 0.6 else (0.165 if z < 0 else 0.24)
                c = on_pick([(z, 0)], 1)[0]
                out.append((tube([(r * 1.12 * math.cos(2 * math.pi * i / 20), c[1] + (r * 1.1 if z < 0 else 0.19) * math.sin(2 * math.pi * i / 20), z) for i in range(20)], 0.034, closed=True), "zdob2"))
    elif style == "FROST":
        if shovel:
            for x, y, dx, l, r in ((-0.44, 2.12, -0.5, 0.42, 0.085), (0.44, 2.12, 0.5, 0.42, 0.085), (-0.30, 2.05, -0.25, 0.55, 0.095), (0.30, 2.05, 0.25, 0.55, 0.095)):
                out.append((spike((x, y, blade(x, y) + 0.05), (dx, -0.9, 0.55), l, r), "zdob"))
            for x in (-0.32, 0, 0.32):
                out.append((tube(on_blade([(x * 1.0, 2.66), (x * 0.86, 2.82), (x * 0.6, 2.98)]), 0.022), "zdob2"))
        else:
            for z, dz, l, r in ((-0.30, -0.35, 0.44, 0.10), (0.0, 0.0, 0.56, 0.125), (0.30, 0.35, 0.44, 0.10), (-0.62, -0.5, 0.30, 0.075), (0.62, 0.5, 0.30, 0.075)):
                out.append((spike((0, HEAD_Y + (0.28 if abs(z) < 0.4 else 0.16), z), (0, 1, dz), l, r), "zdob"))
        out.append((tube(ring(1.36 if shovel else 2.12, 0.185, 0.205), 0.045, closed=True), "zdob2"))
    elif style == "LAVA":
        cracks = [[(-0.34, 2.18), (-0.30, 2.34), (-0.40, 2.46), (-0.26, 2.62), (-0.30, 2.78), (-0.16, 2.94)], [(0.36, 2.14), (0.26, 2.32), (0.38, 2.50), (0.24, 2.66), (0.28, 2.86)], [(-0.02, 2.70), (0.06, 2.84), (-0.04, 2.96), (0.02, 3.12)], [(-0.30, 2.34), (-0.18, 2.44)], [(0.26, 2.66), (0.10, 2.74)]]
        if shovel:
            out += [(tube(on_blade(c, 0.0), 0.028), "zdob" if i < 3 else "zdob2") for i, c in enumerate(cracks)]
        else:
            for side in (1, -1):
                for i, c in enumerate(([(-1.28, 0.0), (-1.05, 0.04), (-0.88, -0.05), (-0.66, 0.05), (-0.48, -0.04), (-0.20, 0.06), (0.05, -0.08), (0.24, 0.08), (0.48, -0.03), (0.70, 0.05), (0.95, 0.0), (1.14, 0.02)], [(-0.20, 0.06), (-0.12, 0.24)], [(0.05, -0.08), (0.12, -0.26)])):
                    out.append((tube(on_pick(c, side), 0.032), "zdob" if i == 0 else "zdob2"))
        for y in ((1.36, 1.24) if shovel else (2.12, 2.0)):
            out.append((tube(ring(y, 0.165, 0.185), 0.03, closed=True), "zdob"))
    elif style == "CYBER":
        for side in (1, -1):
            out.append((tube([(side * 0.150, -0.5 if shovel else -0.35, 0), (side * 0.150, 1.42 if shovel else 2.2, 0)], 0.026), "zdob"))
        out.append((tube([(0, -0.5 if shovel else -0.35, 0.15 if shovel else 0.172), (0, 1.42 if shovel else 2.2, 0.15 if shovel else 0.18)], 0.026), "zdob"))
        if shovel:
            edge = [(0.52, 2.08), (0.545, 2.35), (0.525, 2.68), (0.40, 2.92), (0.24, 3.07), (0, 3.15)]
            out.append((tube(on_blade([(-x, y) for x, y in edge] + [(x, y) for x, y in edge[-2::-1]], 0.012), 0.028), "zdob"))
            out.append((tube(on_blade([(-0.26, 2.40), (0, 2.80), (0.26, 2.40)], 0.012), 0.024), "zdob2"))
        else:
            for side in (1, -1):
                out.append((tube(on_pick([(-1.34, 0), (-1.0, 0), (-0.62, 0), (-0.36, 0), (-0.33, 0)], side), 0.03), "zdob"))
                out.append((tube(on_pick([(1.18, 0), (0.92, 0), (0.58, 0), (0.36, 0), (0.33, 0)], side), 0.03), "zdob"))
                out.append((tube(on_pick([(0.17 * math.cos(math.pi * i / 3), 0.17 * math.sin(math.pi * i / 3)) for i in range(6)], side), 0.028, closed=True), "zdob2"))
    elif style == "ROYAL":
        out.append((crown(1.28 if shovel else 2.0, 0.21 if shovel else 0.24, 0.30), "zdob2"))
        out.append((tube(helix(-0.7 if shovel else -0.45, 1.2 if shovel else 1.9, 0.142 if shovel else 0.155, 2.5), 0.024), "zdob2"))
        if shovel:
            out.append((gem((0, 2.30, blade(0, 2.3) + 0.17), 0.13, 0.7), "zdob"))
            for x in (-0.36, 0.36):
                out.append((gem((x, 2.36, blade(x, 2.36) + 0.02), 0.085, 0.7), "zdob"))
        else:
            for side in (1, -1):
                out.append((gem((side * 0.30, HEAD_Y, 0), 0.19, 0.6, (side, 0, 0)), "zdob"))
                for z in (-0.62, 0.62):
                    c = on_pick([(z, 0)], side)[0]
                    out.append((gem(c, 0.09, 0.6, (side, 0, 0)), "zdob"))
    elif style == "GALAXY":
        if shovel:
            for i, (x, y, r) in enumerate(((-0.30, 2.40, 0.13), (0.28, 2.58, 0.10), (-0.14, 2.82, 0.085), (0.34, 2.28, 0.065), (0.10, 3.00, 0.06), (-0.40, 2.68, 0.055))):
                out.append((star((x, y, blade(x, y) + 0.015), r, (0, 0, 1), turn=i), "zdob" if i % 2 == 0 else "zdob2"))
        else:
            for side in (1, -1):
                for i, (z, h, r) in enumerate(((0, 0, 0.21), (-0.52, 0.02, 0.10), (-0.84, 0.0, 0.08), (-1.10, 0, 0.055), (0.52, 0.0, 0.11), (0.82, 0.0, 0.08), (1.04, 0.0, 0.055))):
                    out.append((star(on_pick([(z, h)], side)[0], r, (side, 0, 0), turn=i), "zdob" if i % 2 == 0 else "zdob2"))
        out.append((tube(helix(-0.7 if shovel else -0.45, 1.35 if shovel else 2.1, 0.142 if shovel else 0.155, 2.0), 0.026), "zdob2"))
    return out


# --- ozdoby na prilbe ------------------------------------------------------------------------------------
def helmet_y(x, z):
    """predni povrch prilby (stejna cisla jako stavar.helmet)"""
    t = math.asin(min(1, (z - 0.22) / 0.74))
    k = math.cos(t) ** 0.82
    return 0.90 * k * math.sqrt(max(0, 1 - (x / (0.80 * k)) ** 2))


def around(z, grow, n=40, start=0.0, end=360.0, lift=0.0):
    t = math.asin(min(1, (z - 0.22) / 0.74))
    k = math.cos(t) ** 0.82
    full = end - start >= 360
    return [((0.80 * k + grow) * math.cos(rad(start + (end - start) * i / (n if full else n - 1))), (0.90 * k + grow) * math.sin(rad(start + (end - start) * i / (n if full else n - 1))), z + lift) for i in range(n)]


def hat(style):
    out = []
    if style == "CANDY":
        for i in range(8):  # pruhy jako na lizatku
            a, pts = 2 * math.pi * i / 8, []
            for j in range(12):
                z = 0.34 + 0.60 * j / 11
                t = math.asin(min(1, (z - 0.22) / 0.74))
                k, b = math.cos(t) ** 0.82, a + 1.1 * j / 11
                pts.append(((0.80 * k + 0.035) * math.cos(b), (0.90 * k + 0.035) * math.sin(b), z + 0.02))
            out.append((tube(pts, 0.062, 8), "zdob"))
        out.append((gem((0, 0, 1.12), 0.19, 1.0, detail=3), "zdob2"))
    elif style == "FROST":
        for x, y, l, r in ((0, 0.42, 0.42, 0.10), (0, 0.10, 0.60, 0.13), (0, -0.24, 0.50, 0.115), (0, -0.54, 0.34, 0.09), (0.26, 0.20, 0.34, 0.085), (-0.26, 0.20, 0.34, 0.085), (0.28, -0.20, 0.32, 0.085), (-0.28, -0.20, 0.32, 0.085)):
            z = 0.22 + 0.74 * math.sqrt(max(0, 1 - (x / 0.8) ** 2 - (y / 0.9) ** 2))
            out.append((spike((x, y, z), (x * 1.3, y * 0.6, 1), l, r), "zdob"))
    elif style == "LAVA":
        for s in (1, -1):  # rohy
            pts = [(0.58, 0.10, 0.62), (0.78, 0.12, 0.70), (0.95, 0.15, 0.83), (1.05, 0.18, 1.01), (1.07, 0.21, 1.20), (1.00, 0.24, 1.42)]
            out.append((tube([(s * x, y, z) for x, y, z in pts], [0.17, 0.155, 0.13, 0.10, 0.065, 0.012], 10), "zdob"))
            out.append((tube([(s * 0.66, 0.108, 0.652), (s * 0.74, 0.116, 0.684)], 0.19, 12), "zdob2"))
        for pts in ([(-0.42, 0.62), (-0.30, 0.70), (-0.34, 0.80), (-0.18, 0.86)], [(0.40, 0.58), (0.32, 0.68), (0.36, 0.76), (0.20, 0.84)]):
            out.append((tube([(x, helmet_y(x, z) + 0.005, z) for x, z in pts], 0.028), "zdob"))
    elif style == "CYBER":
        out.append((tube(around(0.30, 0.10, 48), 0.03, closed=True), "zdob"))
        for x in (-0.18, 0.18):
            out.append((tube([(x, helmet_y(x, z) + 0.01, z) for z in (0.60, 0.68, 0.76, 0.84, 0.90)], 0.03), "zdob2"))
        for s in (1, -1):  # antenky
            out.append((tube([(s * 0.86, -0.05, 0.30), (s * 0.92, -0.12, 0.72), (s * 0.94, -0.16, 1.12)], 0.028), "zdob"))
            out.append((gem((s * 0.94, -0.16, 1.17), 0.07, 1.0), "zdob2"))
    elif style == "ROYAL":
        bm = bmesh.new()
        n, rows = 24, []
        for grow in (0.03, 0.09):
            low = around(0.50, grow, n)
            rows.append([bm.verts.new(p) for p in low])
            rows.append([bm.verts.new((p[0] * (1.08 if i % 3 == 0 else 1.0), p[1] * (1.08 if i % 3 == 0 else 1.0), 1.16 if i % 3 == 0 else 0.80)) for i, p in enumerate(low)])
        for i in range(n):
            j = (i + 1) % n
            for a, b in ((0, 1), (2, 3), (0, 2), (1, 3)):
                bm.faces.new((rows[a][i], rows[a][j], rows[b][j], rows[b][i]))
        out.append((finish(bm), "zdob"))
        pts = around(0.64, 0.09, 8, start=0)
        for i, p in enumerate(pts):
            out.append((gem(p, 0.09, 0.6, (p[0], p[1], 0)), "zdob2"))
    elif style == "GALAXY":
        tilt = Matrix.Rotation(rad(14), 4, "Y") @ Matrix.Rotation(rad(-10), 4, "X")  # prstenec jako Saturn
        for r, thick, key in ((1.30, 0.045, "zdob2"), (1.43, 0.03, "zdob")):
            pts = [(tilt @ Vector((r * math.cos(2 * math.pi * i / 56), r * math.sin(2 * math.pi * i / 56), 0))) + Vector((0, 0, 0.70)) for i in range(56)]
            out.append((tube(pts, thick, closed=True), key))
        for x, z, r in ((-0.36, 0.72, 0.11), (0.34, 0.66, 0.085)):
            y = helmet_y(x, z)
            out.append((star((x, y + 0.01, z), r, (x, y, z - 0.1), turn=x), "zdob"))
        out.append((star((0, 0, 1.18), 0.17, (0, 1, 0), 0.04, rad(90)), "zdob"))
    return out


# --- scena -----------------------------------------------------------------------------------------------
def text(body, at, size, color, depth=0.0):
    c = bpy.data.curves.new("text", "FONT")
    c.body, c.size, c.align_x, c.align_y = body, size, "CENTER", "CENTER"
    bold = os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", "ariblk.ttf")
    if os.path.exists(bold):
        c.font = bpy.data.fonts.load(bold, check_existing=True)
    c.materials.append(material((color, "neon")))
    c.materials[0].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.0
    ob = bpy.data.objects.new("text", c)
    ob.location, ob.rotation_euler = at, (rad(90), 0, 0)
    bpy.context.scene.collection.objects.link(ob)


def card(x0, x1, z0, z1, y, color):
    me = bpy.data.meshes.new("karta")
    me.from_pydata([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], [], [(0, 1, 2, 3)])
    ob = put(me, (color, "karta"), Matrix.Identity(4), False)
    ob.visible_shadow = False


def shoot(name, width, height, center, view_width):
    sc = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 32
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("svet")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.82, 0.95, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.65
    sc.world = world
    for turn, energy in (((50, 0, -35), 2.6), ((65, 0, 40), 0.7)):
        light = bpy.data.lights.new("slunce", "SUN")
        light.energy, light.angle = energy, 0.2
        ob = bpy.data.objects.new("slunce", light)
        ob.rotation_euler = [rad(a) for a in turn]
        sc.collection.objects.link(ob)
    cam = bpy.data.objects.new("kamera", bpy.data.cameras.new("kamera"))
    cam.data.type, cam.data.ortho_scale = "ORTHO", view_width
    cam.location, cam.rotation_euler = (center[0], -40, center[1]), (rad(90), 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = width, height
    sc.render.filepath = os.path.join(HERE, name)
    bpy.ops.render.render(write_still=True)


SAND, BROWN, DARK = (214, 190, 146), (112, 70, 42), (52, 36, 26)


def tools():
    spec = importlib.util.spec_from_file_location("nastroje", TOOLS)
    source = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(source)
    step = 3.0
    for row, (tool, shape, turn) in enumerate((("lopata", source.lopata(), 24), ("krumpac", source.krumpac(), 64))):
        base = -row * 5.7
        meshes = {}
        for key, shells in shape.items():
            points, faces = [], []
            for vs, fs in shells:
                faces += [tuple(i + len(points) for i in f) for f in fs]
                points += vs
            meshes[key] = bpy.data.meshes.new(key)
            meshes[key].from_pydata([tuple(float(c) for c in p) for p in points], [], faces)
        for i, (style, look) in enumerate(STYLES.items()):
            x = (i - 2.5) * step
            stand = Matrix.Translation((x, 0, base + 0.2)) @ Matrix.Rotation(rad(turn), 4, "Z") @ Matrix.Rotation(rad(90), 4, "X")
            for key, me in meshes.items():
                put(me, look["tool"][key], stand, False)
            for me, key in decorate(style, tool):
                put(me, look["tool"][key], stand, key != "zdob" or style not in ("FROST", "ROYAL"))
            card(x - 1.4, x + 1.4, base - 1.75, base + 3.75, 2.2, SAND)
            text("%s\n%s" % (style, "SHOVEL" if tool == "lopata" else "PICKAXE"), (x, -3, base - 1.42), 0.27, DARK)
    card(-12, 12, -12, 8, 3, BROWN)
    shoot("skiny_nastroje.png", 1900, 1180, (0, -1.85), 18.4)


def workers():
    source = types.ModuleType("stavar")
    path = os.path.join(HERE, "stavar.py")
    source.__file__ = path
    code = open(path, encoding="utf-8").read().rstrip()
    assert code.endswith("\nmain()")
    exec(compile(code[: -len("main()")], path, "exec"), source.__dict__)
    for name in ("helmet", "vest", "belt", "boots", "knees", "head", "torso", "arms", "legs"):
        getattr(source, name)()
    merged = {}
    for (part, color), obs in source.pieces.items():
        letter = color[-1] if color[-1] in "ABCD" else ""
        if letter and not (color == "zorniceD"):
            continue  # obycejna hlava s usmevem, vlastni hlavu ma ve hre kazdy svou
        bm = bmesh.new()
        for ob in obs:
            bm.from_mesh(ob.data)
        me = bpy.data.meshes.new(part + "_" + color)
        bm.to_mesh(me)
        bm.free()
        merged[(part, color.rstrip("ABCD"), letter)] = me
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    step = 3.5
    plain = {k: (c, "kov" if k in ("kov", "zlata") else "plast") for k, c in source.COLORS.items()}
    for i, (style, look) in enumerate(STYLES.items()):
        x = (i % 3 - 1) * step * 1.1
        base = -(i // 3) * 7.1
        paint = {**plain, "cervena": look["body"]["vesta"], **look["body"]}  # sluchatka ladi se stylem
        turn = Matrix.Translation((x, 0, base)) @ Matrix.Rotation(rad(180 + 22), 4, "Z")  # predek postavy je +Y
        for (part, color, _), me in merged.items():
            for at in source.SPOTS[part]:
                put(me, paint[color], turn @ Matrix.Translation(at))
        for me, key in hat(style):
            put(me, paint[key], turn @ Matrix.Translation(source.SPOTS["Head"][0]), key != "zdob" or style not in ("FROST", "ROYAL"))
        card(x - 1.82, x + 1.82, base - 0.95, base + 6.85, 3.2, SAND)
        text(style + " WORKER", (x, -3, base - 0.5), 0.34, DARK)
    card(-12, 12, -14, 14, 4, BROWN)
    shoot("skiny_pracovnici.png", 1240, 1560, (0, -0.6), 15.2)


def export():
    info, made = {}, []
    for style in STYLES:
        for kind, parts in (("lopata", decorate(style, "lopata")), ("krumpac", decorate(style, "krumpac")), ("pracovnik", hat(style))):
            for key in ("zdob", "zdob2"):
                bm = bmesh.new()
                for me, k in parts:
                    if k == key:
                        bm.from_mesh(me)
                if not bm.verts:
                    bm.free()
                    continue
                bmesh.ops.triangulate(bm, faces=bm.faces)
                bmesh.ops.dissolve_degenerate(bm, dist=0.0004, edges=bm.edges)
                name = "%s_%s_%s" % (kind, style.lower(), key)
                me = bpy.data.meshes.new(name)
                bm.to_mesh(me)
                bm.free()
                ob = bpy.data.objects.new(name, me)
                bpy.context.scene.collection.objects.link(ob)
                me.shade_smooth()
                me.set_sharp_from_angle(angle=rad(32))
                me.materials.append(material(STYLES[style]["body" if kind == "pracovnik" else "tool"][key]))
                xs = [v.co for v in me.vertices]
                lo, hi = [min(v[i] for v in xs) for i in range(3)], [max(v[i] for v in xs) for i in range(3)]
                # do Robloxu: x zustava, vyska = z, dopredu = -Z
                info[name] = {"center": [round((lo[0] + hi[0]) / 2, 4), round((lo[2] + hi[2]) / 2, 4), round(-(lo[1] + hi[1]) / 2, 4)],
                              "size": [round(hi[0] - lo[0], 4), round(hi[2] - lo[2], 4), round(hi[1] - lo[1], 4)], "tris": len(me.polygons)}
                made.append(ob)
    json.dump(info, open(os.path.join(HERE, "skiny_ozdoby.json"), "w"), indent=1)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in made:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "skiny_ozdoby.glb"), export_format="GLB", use_selection=True, export_apply=True)
    lines = []
    for style, look in STYLES.items():
        lines.append("\t%s = {" % style.lower())
        lines.append('\t\tname = "%s",' % style.capitalize())
        for group in ("tool", "body"):
            lines.append("\t\t%s = {" % group)
            for key, (color, kind) in look[group].items():
                lines.append("\t\t\t%s = { rgb(%d, %d, %d), %s }," % ((key,) + tuple(color) + (kind.upper(),)))
            if group == "body" and "cervena" not in look[group]:
                color, kind = look[group]["vesta"]
                lines.append("\t\t\tcervena = { rgb(%d, %d, %d), %s }," % (tuple(color) + (kind.upper(),)))
            lines.append("\t\t},")
        lines.append("\t},")
    open(os.path.join(HERE, "skiny_barvy.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
    print("KUSU", len(info), "TROJ", sum(v["tris"] for v in info.values()), "NEJVIC", max(v["tris"] for v in info.values()))


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
mode = sys.argv[sys.argv.index("--") + 1]
{"nastroje": tools, "pracovnici": workers, "export": export}[mode]()
print("HOTOVO", mode)
