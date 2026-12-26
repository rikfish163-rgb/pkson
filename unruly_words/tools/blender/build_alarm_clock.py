import bpy
from mathutils import Vector
SRC='/home/dianrobot/pkson/assets/models/alarm_clock_01/alarm_clock_01_1k.gltf'
OUT='/home/dianrobot/pkson/unruly_words/assets/models/alarm_clock.glb'
TARGET=(0.13,0.14,0.08)  # glTF W,H,D ; Blender X, Z, Y
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes=[o for o in bpy.data.objects if o.type=='MESH']
def bounds():
    bpy.context.view_layer.update()
    c=[o.matrix_world@Vector(v) for o in meshes for v in o.bound_box]
    return [min(v[i] for v in c) for i in range(3)],[max(v[i] for v in c) for i in range(3)]
for o in bpy.data.objects:
    if o.type!='MESH': o.select_set(False)
bpy.ops.object.select_all(action='DESELECT')
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active=meshes[0]
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
lo,hi=bounds()
s=TARGET[1]/(hi[2]-lo[2])
sy=TARGET[2]/((hi[1]-lo[1])*s)  # thicken case depth only; dial circle unaffected
for o in meshes:
    o.scale=(s,s*sy,s)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
lo,hi=bounds()
off=Vector(((lo[0]+hi[0])/-2,(lo[1]+hi[1])/-2,-lo[2]))
for o in meshes: o.location+=off
bpy.ops.object.transform_apply(location=True,rotation=False,scale=False)
for o in meshes:
    bpy.context.view_layer.objects.active=o
    for p in o.data.polygons: p.use_smooth=True
bpy.ops.file.pack_all()
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
print('OK',bounds())
