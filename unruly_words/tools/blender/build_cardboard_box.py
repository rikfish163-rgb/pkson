import bpy
from mathutils import Vector
ROOT = "/home/dianrobot/pkson"
SRC = ROOT + "/assets/models/cardboard_box_01/cardboard_box_01_1k.gltf"
OUT = ROOT + "/unruly_words/assets/models/cardboard_box.glb"
TARGET = (0.46, 0.36, 0.32)  # Blender X, Y(depth -> glTF Z), Z(height -> glTF Y)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
objs = [o for o in bpy.data.objects if o.type == 'MESH']
for o in bpy.data.objects:
    if o.type == 'EMPTY': o.select_set(False)
bpy.ops.object.select_all(action='DESELECT')
for o in objs: o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
for o in objs:
    o.parent = None
    o.matrix_world = o.matrix_world
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for e in [o for o in bpy.data.objects if o.type != 'MESH']: bpy.data.objects.remove(e)
def bb():
    pts = [o.matrix_world @ Vector(v) for o in objs for v in o.bound_box]
    return (Vector(min(p[i] for p in pts) for i in range(3)), Vector(max(p[i] for p in pts) for i in range(3)))
mn, mx = bb(); print("src dims", tuple(mx-mn))
s = Vector(TARGET[i]/(mx[i]-mn[i]) for i in range(3))
for o in objs:
    o.name = "cardboard_box"; o.data.name = "cardboard_box"
    for v in o.data.vertices:
        v.co = Vector(((v.co.x-(mn.x+mx.x)/2)*s.x, (v.co.y-(mn.y+mx.y)/2)*s.y, (v.co.z-mn.z)*s.z))
    o.data.update()
    for p in o.data.polygons: p.use_smooth = True
for m in bpy.data.materials: m.name = "cardboard_box_mat"
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
