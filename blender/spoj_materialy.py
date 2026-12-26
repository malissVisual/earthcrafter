# Spojí všech 13 kousků do jednoho GLB, ať se nahrává jen jednou.
import bpy, glob, os
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete()
d = 'C:/Users/malis/STAVBA/materialy'
for f in sorted(glob.glob(d + '/*.glb')):
    if os.path.basename(f) != 'vse.glb':
        bpy.ops.import_scene.gltf(filepath=f)
names = sorted(o.name for o in bpy.data.objects if o.type == 'MESH')
print('MESHES', len(names), names)
bpy.ops.export_scene.gltf(filepath=d + '/vse.glb', export_format='GLB', export_apply=True)
