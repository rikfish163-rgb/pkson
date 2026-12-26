import bpy, bmesh, math, os
from mathutils import Vector
ROOT = "/home/dianrobot/pkson/unruly_words"
OUT = ROOT + "/assets/models/paper_note.glb"
W, D, H = 0.17, 0.12, 0.012   # X, Blender-Y(depth -> glTF Z), Blender-Z(height -> glTF Y)

bpy.ops.wm.read_factory_settings(use_empty=True)

def hexc(h, a=1.0):
    h = h.lstrip('#'); return tuple(pow(int(h[i:i+2], 16)/255, 2.2) for i in (0, 2, 4)) + (a,)

def mat(name, col, rough, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

paper = mat("Paper_Cotton", "#F7F1E5", 0.90)

def finish(o, m, bevel=None):
    o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    if bevel:
        bv = o.modifiers.new("Bevel", 'BEVEL'); bv.width = bevel; bv.segments = 3; bv.limit_method = 'ANGLE'
        bpy.ops.object.modifier_apply(modifier=bv.name)
    bpy.ops.object.shade_smooth()
    wn = o.modifiers.new("WN", 'WEIGHTED_NORMAL'); wn.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=wn.name)

def lift(x, y):
    # soft upward curl on the four corners, strongest at the corners
    u = abs(x)/(W/2); v = abs(y)/(D/2)
    k = max(0, u-0.62)/0.38 * max(0, v-0.62)/0.38
    edge = (max(0, u-0.80)/0.2)**2*0.0008 + (max(0, v-0.80)/0.2)**2*0.0008
    return 0.0092*k**1.2 + edge

# ---- unfolded sheet, planar UV 0..1 on front face
bm = bmesh.new()
nx, ny = 34, 24
bmesh.ops.create_grid(bm, x_segments=nx, y_segments=ny, size=0.5)
for v in bm.verts:
    v.co.x *= W*0.9955; v.co.y *= D*0.9955
    v.co.z = lift(v.co.x, v.co.y)
uv = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for l in f.loops:
        l.vert.co  # noqa
        l[uv].uv = (l.vert.co.x/(W*0.9955) + 0.5, l.vert.co.y/(D*0.9955) + 0.5)
me = bpy.data.meshes.new("Mesh_NoteText"); bm.to_mesh(me); bm.free()
sheet = bpy.data.objects.new("Mesh_NoteText", me); bpy.context.collection.objects.link(sheet)
sol = sheet.modifiers.new("Sol", 'SOLIDIFY'); sol.thickness = 0.0009; sol.offset = -1
bpy.context.view_layer.objects.active = sheet; sheet.select_set(True)
bpy.ops.object.modifier_apply(modifier=sol.name)
bpy.ops.object.shade_smooth()
sheet.data.materials.append(paper)
# shift so lowest point is Z=0 and top ~0.012 stays <= H
zmin = min(v.co.z for v in sheet.data.vertices)
for v in sheet.data.vertices: v.co.z -= zmin

# ---- folded state: half-width fold, rounded
bpy.ops.mesh.primitive_cube_add(size=1); fo = bpy.context.object; fo.name = "Mesh_NoteFolded"
fo.scale = (W*0.5, D*0.9, 0.0045); bpy.ops.object.transform_apply(scale=True)
fo.location = (0.0, 0.0, 0.00225+0.0005); bpy.ops.object.transform_apply(location=True)
finish(fo, paper, 0.0014)
# slight asymmetric tilt-free: add tiny lip layer (second fold flap)
bpy.ops.mesh.primitive_cube_add(size=1); fl = bpy.context.object; fl.name = "Mesh_NoteFoldFlap"
fl.scale = (W*0.46, D*0.86, 0.0018); bpy.ops.object.transform_apply(scale=True)
fl.location = (-0.002, 0.0, 0.0050+0.0009+0.0005); bpy.ops.object.transform_apply(location=True)
finish(fl, paper, 0.0007)

# hierarchy
def empty(n):
    e = bpy.data.objects.new(n, None); bpy.context.collection.objects.link(e); return e
root = empty("PaperNote"); un = empty("State_unfolded"); fd = empty("State_folded")
un.parent = root; fd.parent = root
sheet.parent = un; fo.parent = fd; fl.parent = fd
for o in bpy.data.objects: o.select_set(False)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
print("EXPORTED", OUT)
