# Spojí všechna GLB ze složky do vse.glb; jména sítí dostanou předponu souboru.
import bpy, glob, os, sys
d = sys.argv[sys.argv.index('--') + 1]
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
n = 0
for f in sorted(glob.glob(d + '/*.glb')):
    base = os.path.basename(f)[:-4]
    if base == 'vse': continue
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f)
    for o in set(bpy.data.objects) - before:
        if o.type == 'MESH':
            o.name = o.data.name = base + '__' + o.name.split('.')[0]; n += 1
print('MESHES', n)
bpy.ops.export_scene.gltf(filepath=d + '/vse.glb', export_format='GLB', export_apply=True)
