"""Sekera ve stylu nastroje.py (stejne osy, materialy a kontrola). Vystup: ../nastroje/sekera.glb/.fbx + nahled_sekera.png"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
import nastroje as n
from nastroje import tyc, kvadr


def sekera():
    drevo = [tyc([(0, -.55, .02), (0, -.2, -.02), (0, .5, 0), (0, 1.5, .03), (0, 2.45, .03)], [(.15, .20), (.135, .165), (.13, .16), (.13, .16), (.15, .18)])]
    akcent = [tyc([(0, -.86, -.03), (0, -.74, -.01), (0, -.48, .02)], [(.19, .25), (.19, .25), (.165, .20)], konec=.05)]
    y = 2.12
    kov = [kvadr((0, y, .06), (.44, .52, .50), .05),
           tyc([(0, y, .20), (0, y, .52)], [(.20, .22)], konec=.05),                                   # tupa strana
           tyc([(0, y, -.10), (0, y, -.42), (0, y + .02, -.80), (0, y + .03, -1.05)], [(.20, .23), (.15, .27), (.085, .47), (.02, .60)], roh=.3, konec=.01)]  # brit miri dolu = smer uderu
    return dict(drevo=drevo, kov=kov, akcent=akcent)


bpy.ops.wm.read_factory_settings(use_empty=True)
mat = {k: n.material(k) for k in n.MATERIALY}
sb = bpy.data.collections.new("sekera"); bpy.context.scene.collection.children.link(sb)
obs = [n.objekt(f"sekera_{k}", s, mat[k], sb) for k, s in sekera().items()]
bpy.context.view_layer.update()
for o in obs:
    z = n.zmer(o)
    print(o.name, "troj", z["troj"], "velikost", z["velikost"].round(3), "vady", z["vady"], z["prazdne"], z["naruby"])
    assert not (z["vady"] or z["prazdne"] or z["naruby"])
n.export(obs, os.path.join(n.VEN, "sekera"))

sc = bpy.context.scene
w = bpy.data.worlds.new("Svet"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (.72, .82, .95, 1)
l = bpy.data.lights.new("Slunce", "SUN"); l.energy = 2.6
o = bpy.data.objects.new("Slunce", l); o.rotation_euler = [math.radians(a) for a in (48, 0, 60)]; sc.collection.objects.link(o)
cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")); sc.collection.objects.link(cam); sc.camera = cam
cil = Vector((0, .85, -.2)); cam.location = cil + Vector((7, -3, 2.5)); cam.rotation_euler = (cil - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "BLENDER_EEVEE"; sc.render.resolution_x, sc.render.resolution_y = 900, 600
sc.view_settings.view_transform = "Standard"
sc.render.filepath = os.path.join(n.VEN, "nahled_sekera.png")
bpy.ops.render.render(write_still=True)
