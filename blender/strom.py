# Obrazek stromu vylepseni: noc v lese nad zemi, rez hlinou s koreny pod zemi. Vetve vedou presne podle StromData.curve.
# 1) node docs/tree-check/overlap_check.js strom/strom.json
# 2) blender -b --factory-startup -P blender/strom.py -- strom [nahled]
# Vystup: strom/pozadi.png (4096 x 2048 = 44 x 22 kroku, x -22..22, y -12..10) a strom/listy/*.png (1024, pruhledne).
import bpy, json, math, random, sys, os
import numpy as np
from mathutils import noise, Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT = os.path.abspath(args[0]); QUICK = "nahled" in args
data = json.load(open(OUT + "/strom.json")); U = data["unit"]
random.seed(5); rng = np.random.default_rng(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def material(name, build):
    m = bpy.data.materials.new(name); m.use_nodes = True
    n = m.node_tree.nodes; l = m.node_tree.links
    build(n, l, n["Principled BSDF"]); return m
def ramp(n, stops):
    r = n.new("ShaderNodeValToRGB"); e = r.color_ramp.elements
    while len(e) < len(stops): e.new(0.5)
    for i, (p, c) in enumerate(stops): e[i].position = p; e[i].color = (*c, 1)
    return r
def mesh(name, v, f, mat, smooth=True, uv=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(x) for x in v], [], f)
    if smooth: me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    if uv is not None:
        a = me.attributes.new("delka", "FLOAT_VECTOR", "POINT"); a.data.foreach_set("vector", np.asarray(uv, dtype=np.float32).ravel())
    me.materials.append(mat); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o

# Materialy ------------------------------------------------------------------------------------
def bark(n, l, b):
    at = n.new("ShaderNodeAttribute"); at.attribute_name = "delka"
    mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, 1, 0.22); l.new(at.outputs["Vector"], mp.inputs[0])
    no = n.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 9; no.inputs["Detail"].default_value = 9; no.inputs["Roughness"].default_value = 0.68; l.new(mp.outputs[0], no.inputs["Vector"])
    vo = n.new("ShaderNodeTexVoronoi"); vo.feature = "DISTANCE_TO_EDGE"; vo.inputs["Scale"].default_value = 7; l.new(mp.outputs[0], vo.inputs["Vector"])
    r = ramp(n, [(0.28, (0.018, 0.010, 0.006)), (0.5, (0.085, 0.048, 0.028)), (0.72, (0.20, 0.125, 0.075))]); l.new(no.outputs[0], r.inputs[0])
    geo = n.new("ShaderNodeNewGeometry"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Normal"], sep.inputs[0])
    big = n.new("ShaderNodeTexNoise"); big.inputs["Scale"].default_value = 1.1; l.new(geo.outputs["Position"], big.inputs["Vector"])
    pos = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Position"], pos.inputs[0])
    above = n.new("ShaderNodeMapRange"); above.inputs[1].default_value = 0.0; above.inputs[2].default_value = 0.8; l.new(pos.outputs[2], above.inputs[0])
    mu = n.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; l.new(sep.outputs[2], mu.inputs[0]); l.new(big.outputs[0], mu.inputs[1])
    mr = n.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0.26; mr.inputs[2].default_value = 0.46; l.new(mu.outputs[0], mr.inputs[0])
    ma = n.new("ShaderNodeMath"); ma.operation = "MULTIPLY"; l.new(mr.outputs[0], ma.inputs[0]); l.new(above.outputs[0], ma.inputs[1])
    mix = n.new("ShaderNodeMixRGB"); mix.inputs[2].default_value = (0.035, 0.075, 0.018, 1); l.new(ma.outputs[0], mix.inputs[0]); l.new(r.outputs[0], mix.inputs[1])
    l.new(mix.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.85
    add = n.new("ShaderNodeMath"); add.operation = "ADD"; l.new(no.outputs[0], add.inputs[0]); l.new(vo.outputs[0], add.inputs[1])
    bu = n.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = 0.9; bu.inputs["Distance"].default_value = 0.09; l.new(add.outputs[0], bu.inputs["Height"]); l.new(bu.outputs[0], b.inputs["Normal"])
BARK = material("kura", bark)
def soil(n, l, b):
    geo = n.new("ShaderNodeNewGeometry"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Position"], sep.inputs[0])
    wob = n.new("ShaderNodeTexNoise"); wob.inputs["Scale"].default_value = 0.35; wob.inputs["Detail"].default_value = 6; l.new(geo.outputs["Position"], wob.inputs["Vector"])
    m1 = n.new("ShaderNodeMath"); m1.operation = "MULTIPLY_ADD"; m1.inputs[1].default_value = 3.2; m1.inputs[2].default_value = -1.6; l.new(wob.outputs[0], m1.inputs[0])
    m2 = n.new("ShaderNodeMath"); m2.operation = "ADD"; l.new(sep.outputs[2], m2.inputs[0]); l.new(m1.outputs[0], m2.inputs[1])
    mr = n.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0.2; mr.inputs[2].default_value = -10; l.new(m2.outputs[0], mr.inputs[0])
    r = ramp(n, [(0.0, (0.030, 0.019, 0.011)), (0.10, (0.052, 0.031, 0.018)), (0.17, (0.105, 0.058, 0.030)), (0.38, (0.088, 0.046, 0.026)), (0.45, (0.060, 0.038, 0.028)), (0.70, (0.040, 0.030, 0.028)), (1.0, (0.014, 0.013, 0.017))]); l.new(mr.outputs[0], r.inputs[0])
    no = n.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 3.5; no.inputs["Detail"].default_value = 12; no.inputs["Roughness"].default_value = 0.72; l.new(geo.outputs["Position"], no.inputs["Vector"])
    r2 = ramp(n, [(0.3, (0.45, 0.45, 0.45)), (0.7, (1.35, 1.3, 1.25))]); l.new(no.outputs[0], r2.inputs[0])
    mx = n.new("ShaderNodeMixRGB"); mx.blend_type = "MULTIPLY"; mx.inputs[0].default_value = 1; l.new(r.outputs[0], mx.inputs[1]); l.new(r2.outputs[0], mx.inputs[2])
    l.new(mx.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.95
    bu = n.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = 0.8; bu.inputs["Distance"].default_value = 0.12; l.new(no.outputs[0], bu.inputs["Height"]); l.new(bu.outputs[0], b.inputs["Normal"])
SOIL = material("hlina", soil)
def rock(n, l, b):
    geo = n.new("ShaderNodeNewGeometry"); no = n.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value = 4; no.inputs["Detail"].default_value = 9; l.new(geo.outputs["Position"], no.inputs["Vector"])
    r = ramp(n, [(0.3, (0.030, 0.030, 0.034)), (0.7, (0.120, 0.112, 0.105))]); l.new(no.outputs[0], r.inputs[0]); l.new(r.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.8
    bu = n.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = 0.5; bu.inputs["Distance"].default_value = 0.05; l.new(no.outputs[0], bu.inputs["Height"]); l.new(bu.outputs[0], b.inputs["Normal"])
ROCK = material("kamen", rock)
def plain(color, rough=0.7, glow=0.0, metal=0.0):
    def f(n, l, b):
        b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
        if glow: b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = glow
    return f
def leafy(a, b2):
    def f(n, l, b):
        i = n.new("ShaderNodeNewGeometry"); r = ramp(n, [(0, a), (1, b2)]); l.new(i.outputs["Random Per Island"], r.inputs[0]); l.new(r.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.55; b.inputs["Transmission Weight"].default_value = 0.0; b.inputs["Subsurface Weight"].default_value = 0.0
    return f
GRASS = material("trava", leafy((0.012, 0.035, 0.010), (0.045, 0.095, 0.022)))
LEAF_DARK = material("listy_tma", leafy((0.010, 0.030, 0.018), (0.028, 0.062, 0.028)))
LEAF = material("listy", leafy((0.055, 0.17, 0.022), (0.27, 0.40, 0.06)))
ORE = [material("ruda%d" % i, plain(c, 0.25, g)) for i, (c, g) in enumerate([((0.42, 0.22, 0.05), 0.10), ((0.06, 0.24, 0.30), 0.12), ((0.42, 0.22, 0.05), 0.10)])]

# Vetve: trubky s hrbolatou kurou ----------------------------------------------------------------
def tube(points, radii, seed, sides=30, step=0.05):
    P = np.array(points, float); R = np.array(radii, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    count = max(4, int(d[-1] / step)); s = np.linspace(0, d[-1], count)
    Q = np.stack([np.interp(s, d, P[:, k]) for k in range(3)], 1); r = np.interp(s, d, R)
    for i in range(count): # jemne kriveni
        w = noise.noise_vector(Vector((s[i] * 0.9, seed * 3.1, 0))); Q[i] += np.array(w) * r[i] * 0.35 * min(1, s[i], d[-1] - s[i])
    T = np.gradient(Q, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    A = np.cross(T, [0, 1, 0]); A /= np.linalg.norm(A, axis=1)[:, None] + 1e-9; B = np.cross(T, A)
    v, uv, f = [], [], []
    for i in range(count):
        for k in range(sides):
            a = k / sides * 2 * math.pi; c, z = math.cos(a), math.sin(a)
            g = noise.noise(Vector((c * 2.2, z * 2.2, s[i] * 0.55 + seed * 7))) * 0.30 + (abs(noise.noise(Vector((c * 5, z * 5, s[i] * 0.8 + seed * 5)))) - 0.2) * 0.42
            rr = r[i] * (1 + g); v.append(Q[i] + A[i] * c * rr + B[i] * z * rr); uv.append((c * r[i] * 1.6 + seed, z * r[i] * 1.6, s[i]))
    for i in range(count - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides; f.append((a, b, b + sides, a + sides))
    f.append(tuple(range(sides))[::-1]); f.append(tuple(range((count - 1) * sides, count * sides)))
    return v, f, uv
V, F, W = [], [], []
def put(t):
    o = len(V); V.extend(t[0]); F.extend([tuple(i + o for i in q) for q in t[1]]); W.extend(t[2])
def limb(x, z): # tloustka podle vzdalenosti od kmene
    return max(0.085, 0.40 - 0.036 * math.hypot(x, z - (1.9 if z > 0 else -0.6)))
tips = []
for index, e in enumerate(data["edges"]):
    p = [(q["x"] / U, 0.0, -q["y"] / U) for q in e["points"]]
    start = e["ids"][0] == "start"; n = len(p) - 1
    p = [(x, math.sin(i / n * math.pi) * 0.12 * (1 if index % 2 else -1), z) for i, (x, _, z) in enumerate(p)]
    put(tube(p, [limb(x, z) * (1.25 - 0.25 * i / n if start else 1) for i, (x, _, z) in enumerate(p)], index))
    for _ in range(5 if p[-1][2] > 0 else 6): # vetvicky a korinky do stran
        i = random.randint(1, n - 1); x, y, z = p[i]; dx, dz = p[i + 1][0] - p[i - 1][0], p[i + 1][2] - p[i - 1][2]
        a = math.atan2(dz, dx) + random.choice((-1, 1)) * random.uniform(0.45, 1.15); L = random.uniform(0.7, 1.9) * (0.7 if start else 1); q = [(x, y, z)]; r0 = limb(x, z) * 0.45
        dy = random.uniform(0.05, 0.5)
        for k in range(1, 7):
            a += random.uniform(-0.28, 0.28) + (0.05 if z > 0 else -0.05) * math.cos(a); q.append((q[-1][0] + math.cos(a) * L / 6, y + dy * k / 6 * (1 if z > 0 else 0.25), q[-1][2] + math.sin(a) * L / 6))
        if z < 0 and max(t[2] for t in q) > -0.25: continue
        put(tube(q, np.linspace(r0, 0.018, 7), index * 9 + i, 10, 0.07)); tips.append(q[-1])
        if z > 0: tips.append(q[4])
for i, q in enumerate(data["nodes"][1:]): # suk pod kazdym uzlem, aby spoje vetvi nemely mezery
    x, z = q["x"] / U, -q["y"] / U; t = limb(x, z) * 1.12
    put(tube([(x, 0, z - t), (x, 0, z - t * 0.72), (x, 0, z - t * 0.3), (x, 0, z + t * 0.3), (x, 0, z + t * 0.72), (x, 0, z + t)], [0.02, t * 0.72, t * 1.0, t * 1.0, t * 0.72, 0.02], 400 + i, 24, 0.04))
# kmen a hlavni koren
put(tube([(0.0, 0.25, -1.5), (0, 0.22, -0.6), (0, 0.2, 0), (-0.05, 0.18, 0.5), (0.03, 0.15, 1.2), (0.0, 0.12, 2.0), (0.02, 0.1, 2.7)], [0.46, 0.68, 0.84, 0.76, 0.68, 0.60, 0.34], 200, 64, 0.04))
for k, (x, z) in enumerate([(-2.1, -0.32), (-1.5, -0.55), (1.6, -0.5), (2.3, -0.3), (0.7, -0.8), (-0.6, -0.9)]): # nabehy korenu
    put(tube([(0.0, 0.0, 0.75), (x * 0.25, -0.12, 0.32), (x * 0.6, -0.1, z * 0.25), (x, 0.05, z)], [0.34, 0.36, 0.26, 0.10], 210 + k, 24))
put(tube([(0, 0, -0.8), (0.1, 0, -2.6), (-0.15, 0, -4.6), (0.05, 0, -6.6), (0, 0, -8.4)], [0.5, 0.33, 0.2, 0.11, 0.03], 230, 30))
mesh("strom", V, F, BARK, uv=W)

# Hlina a kameny ---------------------------------------------------------------------------------
def top(x): return 0.10 * math.sin(x * 0.7) + 0.16 * noise.noise(Vector((x * 0.35, 3, 0))) + 0.22 * max(0, 1 - abs(x) / 2.6)
nx, nz = 720, 190; v = []
for j in range(nz + 1):
    for i in range(nx + 1):
        x = -23 + 46 * i / nx; z = top(x) * (1 - j / nz) - 11 * j / nz
        y = 0.55 + 0.5 * noise.fractal(Vector((x * 0.55, z * 0.55, 1)), 1, 2, 5) + (0.5 * (1 - j / 5) ** 2 if j < 5 else 0)
        v.append((x, y, z))
f = [(j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1) for j in range(nz) for i in range(nx)]
mesh("hlina", v, f, SOIL)
nodes = [(n["x"] / U, -n["y"] / U) for n in data["nodes"]]
def stone(c, s, mat, seed, sharp=0.0):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1 if sharp else 4, radius=1, location=c); o = bpy.context.object
    q = Vector((seed * 1.7, seed * 0.3, 0))
    for w in o.data.vertices: w.co *= 1 + 0.45 * noise.noise(w.co * 0.9 + q) + (0 if sharp else 0.12 * noise.noise(w.co * 3 + q))
    o.scale = s; o.rotation_euler = (random.random() * 6, random.random() * 6, random.random() * 6); o.data.materials.append(mat)
    if not sharp: o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
for k in range(230):
    x = random.uniform(-22, 22); z = -0.8 - 9.4 * random.random() ** 0.75; big = random.random() ** 3 * (0.2 + 0.8 * -z / 10) * 1.0
    r = 0.07 + big; stone((x, 0.75 - r * 0.2, z), (r * 1.25, r * 0.7, r * 0.85), ROCK, k)
k = 0
for t in range(400): # zily rudy, dal od uzlu
    x = random.uniform(-20, 20); z = random.uniform(-9.6, -3.2)
    if min(math.hypot(x - a, z - b) for a, b in nodes) < 1.25: continue
    k += 1; mat = ORE[k % 3]
    for m in range(random.randint(4, 8)): s = random.uniform(0.04, 0.13); stone((x + random.gauss(0, 0.22), 0.42, z + random.gauss(0, 0.2)), (s, s, s * random.uniform(1, 2)), mat, k * 9 + m, 1)
    if k > 17: break
# Trava ------------------------------------------------------------------------------------------
v, f = [], []
for k in range(15000):
    x = random.uniform(-22.5, 22.5); y = random.uniform(-0.05, 1.6); h = random.uniform(0.10, 0.34) * (1 + 0.9 * max(0, noise.noise(Vector((x * 0.8, 9, 0))))); z = top(x) - 0.05
    if abs(x) < 0.7 and y < 0.4: continue
    a = random.uniform(-0.5, 0.5); w = random.uniform(0.010, 0.022); o = len(v); lean = h * a
    v += [(x - w, y, z), (x + w, y, z), (x + w * 0.7 + lean * 0.4, y, z + h * 0.6), (x - w * 0.7 + lean * 0.4, y, z + h * 0.6), (x + lean, y - 0.03, z + h)]; f += [(o, o + 1, o + 2, o + 3), (o + 3, o + 2, o + 4)]
mesh("trava", v, f, GRASS, False)
# Tmave listi: ridke chomace na koncich vetvicek ---------------------------------------------------
def leaves(centers, spread, count, size, mat, name):
    v, f = [], []
    for c in centers:
        for _ in range(count):
            p = Vector(c) + Vector((random.gauss(0, spread), random.gauss(0, spread * 0.5), random.gauss(0, spread * 0.8))); s = size * random.uniform(0.6, 1.25)
            a = random.uniform(0, 6.28); t = random.uniform(-0.8, 0.8); d = Vector((math.cos(a), t * 0.5, math.sin(a))).normalized(); w = d.cross(Vector((random.uniform(-0.6, 0.6), -1, random.uniform(-0.6, 0.6)))).normalized(); up = d.cross(w); o = len(v)
            for q, h in ((-1, 0), (-0.35, 0.36), (0.25, 0.34), (1, 0), (0.25, -0.34), (-0.35, -0.36)): v.append(tuple(p + d * q * s + w * h * s + up * (0.12 * s if h == 0 else -0.06 * s)))
            f += [(o, o + 1, o + 2, o + 3), (o, o + 3, o + 4, o + 5)]
    return mesh(name, v, f, mat, False)
leaves([(x, y + 0.45, z) for x, y, z in tips if z > 1.2], 0.30, 34, 0.105, LEAF_DARK, "listi")

# Les v pozadi: siluety v mlze ----------------------------------------------------------------------
def flat(name, a, b=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; l = m.node_tree.links; n.clear()
    out = n.new("ShaderNodeOutputMaterial"); em = n.new("ShaderNodeEmission"); l.new(em.outputs[0], out.inputs[0])
    geo = n.new("ShaderNodeNewGeometry"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Position"], sep.inputs[0]); mr = n.new("ShaderNodeMapRange"); mr.inputs[1].default_value = 0; mr.inputs[2].default_value = 12.5; l.new(sep.outputs[2], mr.inputs[0])
    r = ramp(n, a); l.new(mr.outputs[0], r.inputs[0]); l.new(r.outputs[0], em.inputs[0]); return m
sky = flat("nebe", [(0, (0.055, 0.105, 0.110)), (0.35, (0.022, 0.056, 0.072)), (1, (0.006, 0.015, 0.030))])
mesh("nebe", [(-30, 40, -2), (30, 40, -2), (30, 40, 16), (-30, 40, 16)], [(0, 1, 2, 3)], sky, False)
for layer, (y, dark, count, h) in enumerate([(30, 0.80, 34, 8.5), (22, 0.58, 24, 9.5), (14, 0.36, 15, 11)]):
    m = flat("les%d" % layer, [(0, (0.050 * dark + 0.012, 0.095 * dark + 0.012, 0.098 * dark + 0.014)), (0.5, (0.016 * dark + 0.002, 0.040 * dark + 0.004, 0.050 * dark + 0.006)), (1, (0.005 * dark + 0.001, 0.013 * dark + 0.003, 0.022 * dark + 0.004))])
    v, f = [], []; crown = []
    for i in range(count):
        x = -23 + 46 * (i + random.random()) / count
        if abs(x) < 1.8 and layer == 2: continue
        w = random.uniform(0.10, 0.24) * (1 + layer * 0.5); H = h * random.uniform(0.75, 1.2); lean = random.uniform(-0.6, 0.6)
        def strip(x0, z0, x1, z1, w0, w1):
            o = len(v); v.extend([(x0 - w0, y, z0), (x0 + w0, y, z0), (x1 + w1, y, z1), (x1 - w1, y, z1)]); f.append((o, o + 1, o + 2, o + 3))
        strip(x, -0.5, x + lean, H, w * 1.3, w * 0.3)
        for b in range(9):
            t = random.uniform(0.35, 0.98); bx, bz = x + lean * t, H * t; s = random.choice((-1, 1)); L = random.uniform(0.8, 2.3) * (1.25 - t * 0.7); ex, ez = bx + s * L, bz + L * random.uniform(0.3, 0.9)
            strip(bx, bz, ex, ez, w * 0.35, w * 0.08); crown += [(ex, y, ez), ((ex + bx) / 2, y, (ez + bz) / 2 + 0.2)]
    mesh("les%d" % layer, v, f, m, False); leaves(crown, 0.55, 40, 0.16, m, "koruny%d" % layer)

# Svetlo: chladny mesic zleva shora, teple svetlo u paty kmene -----------------------------------------
def light(kind, loc, energy, color, size, target=(0, 0, 0)):
    d = bpy.data.lights.new("s", kind); d.energy = energy; d.color = color
    if kind == "AREA": d.size = size
    elif kind == "POINT": d.shadow_soft_size = size
    else: d.angle = size
    o = bpy.data.objects.new("s", d); o.location = loc; o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o); return o
night = [light("SUN", (-9, -8, 13), 2.7, (0.62, 0.80, 1.0), 0.06), light("SUN", (10, -6, 4), 0.55, (1.0, 0.72, 0.48), 0.4), light("POINT", (0, -2.2, 0.5), 170, (1.0, 0.62, 0.28), 0.5), light("SUN", (4, 9, 6), 1.6, (0.45, 0.75, 0.95), 0.1)]
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.10, 0.16, 0.20, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.55
cam = bpy.data.cameras.new("k"); cam.type = "ORTHO"; cam.ortho_scale = 44; cam.clip_end = 200; co = bpy.data.objects.new("k", cam); co.location = (0, -50, 1); co.rotation_euler = (math.pi / 2, 0, 0); sc.collection.objects.link(co); sc.camera = co
sc.render.engine = "CYCLES"; pr = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try: pr.compute_device_type = kind; pr.get_devices(); [setattr(d, "use", d.type == kind) for d in pr.devices]; sc.cycles.device = "GPU"; break
    except Exception as ex: print(ex)
sc.cycles.samples = 48 if QUICK else 160; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 4
sc.view_settings.view_transform = "Standard"; sc.view_settings.exposure = 0.55
sc.render.image_settings.file_format = "PNG"; sc.render.resolution_x, sc.render.resolution_y = (2048, 1024) if QUICK else (4096, 2048)
if "listy" not in args:
    sc.render.filepath = OUT + "/pozadi.png"; bpy.ops.render.render(write_still=True)
else: # dily pro hru, kazdy 512 px a pruhledny: listi, houby, drevo odznaku a kovove obruce (sede, barvi je hra)
    os.makedirs(OUT + "/listy", exist_ok=True)
    for o in list(sc.collection.objects):
        if o.type == "MESH": bpy.data.objects.remove(o)
    night[2].data.energy = 0; night[0].data.energy = 3.4; w.node_tree.nodes["Background"].inputs[1].default_value = 1.6
    sc.render.film_transparent = True; sc.render.image_settings.color_mode = "RGBA"; sc.render.resolution_x = sc.render.resolution_y = 512; co.location = (0, -50, 0); sc.cycles.samples = 128
    METAL = material("kov", plain((0.78, 0.78, 0.78), 0.32, 0, 1.0))
    CAP = material("klobouk", plain((0.30, 0.46, 0.33), 0.45, 0.22)); STEM = material("noha", plain((0.42, 0.44, 0.36), 0.6, 0.05))
    def shot(name, scale):
        cam.ortho_scale = scale; sc.render.filepath = OUT + "/listy/" + name + ".png"; bpy.ops.render.render(write_still=True)
        for o in list(sc.collection.objects):
            if o.type == "MESH": bpy.data.objects.remove(o)
    def lathe(profile, mat, sides=128):
        v = [(math.cos(k / sides * 2 * math.pi) * a, b, math.sin(k / sides * 2 * math.pi) * a) for a, b in profile for k in range(sides)]
        f = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for i in range(len(profile) - 1) for k in range(sides)]
        o = mesh("kruh", v, f, mat); bpy.context.view_layer.objects.active = o; bpy.context.view_layer.update()
        me = o.data; import bmesh; bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for n in (1, 2):
        random.seed(n * 11); c = [(random.gauss(0, 0.42), random.uniform(-0.2, 0.3), random.gauss(0, 0.30)) for _ in range(11)]
        for i, q in enumerate(c): put_t = tube([(0, 0.2, -0.1), (q[0] * 0.5, 0.2, q[2] * 0.4), q], [0.05, 0.03, 0.012], i, 8); mesh("v", *put_t[:2], BARK, uv=put_t[2])
        leaves(c, 0.24, 52, 0.17, LEAF, "l"); shot("listi%d" % n, 3.5)
    random.seed(3)
    for i, (x, z, h, s) in enumerate([(-0.75, -0.7, 0.55, 0.30), (-0.2, -0.75, 1.05, 0.46), (0.45, -0.72, 0.75, 0.36), (0.95, -0.7, 0.35, 0.22), (0.12, -0.8, 0.32, 0.2)]):
        t = tube([(x, i * 0.05, z), (x + 0.05, 0, z + h * 0.5), (x * 1.08, 0, z + h)], [0.07 * s * 3, 0.05 * s * 3, 0.045 * s * 3], i, 16); mesh("n", *t[:2], STEM)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, location=(x * 1.08, 0, z + h)); o = bpy.context.object
        for q in o.data.vertices: q.co.z = q.co.z if q.co.z > 0 else q.co.z * 0.18
        o.scale = (s, s, s * 0.78); o.data.materials.append(CAP); o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    shot("houby", 2.9)
    # drevena deska: tmavy rez kmenem s letokruhy
    def rings(n, l, b):
        geo = n.new("ShaderNodeNewGeometry"); wv = n.new("ShaderNodeTexWave"); wv.wave_type = "RINGS"; wv.rings_direction = "Y"; wv.inputs["Scale"].default_value = 3.2; wv.inputs["Distortion"].default_value = 3.5; wv.inputs["Detail"].default_value = 4; l.new(geo.outputs["Position"], wv.inputs["Vector"])
        r = ramp(n, [(0, (0.030, 0.021, 0.016)), (1, (0.075, 0.050, 0.034))]); l.new(wv.outputs["Fac"], r.inputs[0]); l.new(r.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.6
        bu = n.new("ShaderNodeBump"); bu.inputs["Strength"].default_value = 0.25; bu.inputs["Distance"].default_value = 0.03; l.new(wv.outputs["Fac"], bu.inputs["Height"]); l.new(bu.outputs[0], b.inputs["Normal"])
    lathe([(0.0001, 0.10), (0.5, 0.08), (0.85, 0.02), (0.95, -0.02), (0.96, 0.1)], material("deska", rings)); shot("deska", 2.0)
    rim = [(0.76, 0.06), (0.77, -0.06), (0.80, -0.12), (0.87, -0.15), (0.94, -0.12), (0.97, -0.05), (0.975, 0.06)]
    lathe(rim, METAL)
    for k in range(8):
        a = k / 8 * 2 * math.pi + 0.39; bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.045, location=(math.cos(a) * 0.87, -0.15, math.sin(a) * 0.87)); bpy.context.object.data.materials.append(METAL)
    shot("obruc", 2.0)
    s2 = 0.82; lathe([(a * s2, b) for a, b in rim], METAL)
    for k in range(16): # velky uzel: venec z listu
        a = k / 16 * 2 * math.pi; q = Vector((math.cos(a), 0, math.sin(a))); t = Vector((-math.sin(a), 0, math.cos(a))); L = 0.19 if k % 4 else 0.29
        v = [q * 0.72 + Vector((0, -0.02, 0)), q * 0.80 + t * 0.12 + Vector((0, -0.04, 0)), q * (0.69 + L) + Vector((0, 0.0, 0)), q * 0.80 - t * 0.12 + Vector((0, -0.04, 0)), q * 0.82 + Vector((0, -0.12, 0))]
        mesh("list", v, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], METAL, False)
    shot("obruc_velka", 2.0)
print("HOTOVO")
