import bpy, bmesh, math, json, struct, os, random
from mathutils import Vector
OUT = "/home/dianrobot/pkson/unruly_words/assets/models/takeout_bag.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(8)

def hexc(h):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    return tuple(c[i]**2.2 for i in range(3)) + (1,)
def mat(name, col, rough, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m
def link(name, bm):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
def smooth(o, bevel, seg=2, ang=35):
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    md = o.modifiers.new("Bevel", 'BEVEL'); md.width = bevel; md.segments = seg
    md.limit_method = 'ANGLE'; md.angle_limit = math.radians(ang)
    bpy.ops.object.shade_smooth()
    o.modifiers.new("WN", 'WEIGHTED_NORMAL').keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="Bevel"); bpy.ops.object.modifier_apply(modifier="WN")
    o.select_set(False)

kraft = mat("MatKraft", "#B98B5A", 0.90)
kraft_d = mat("MatKraftDark", "#9C714A", 0.90)
paper = mat("MatReceipt", "#F7F1E5", 0.90)

BW, BD, BH = 0.22, 0.150, 0.200
# body: subdivided box with side gusset creases and top pinch
bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts: v.co.x *= BW; v.co.y *= BD; v.co.z = (v.co.z + 0.5) * BH
for _ in range(1):
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=14, use_grid_fill=True)
for v in bm.verts:
    x, y, z = v.co
    if abs(x) > BW/2 - 1e-5:               # side gusset: V crease inward along centre
        s = 1 if x > 0 else -1
        v.co.x -= s * 0.016 * max(0.0, 1 - abs(y)/0.05) * (0.55 + 0.45*z/BH)
    if abs(y) < BD/2 - 1e-5 and y > 0:     # back panel: gentle natural wrinkles
        v.co.y += 0.0015*math.sin(x*70 + z*30) * (z/BH)
    if z > BH*0.78 and abs(y) < BD/2 - 1e-5 and y > 0:
        v.co.y -= 0.004 * (z/BH - 0.78)/0.22
    if z > BH*0.9 and abs(x) < BW/2 - 1e-5: pass
    v.co.x *= 1 - 0.035 * (z/BH)**2        # slight top taper
body = link("Mesh_Body", bm); body.data.materials.append(kraft); smooth(body, 0.0025)

# folded-over top flap on front (sealing fold) + rear lip
def box(name, sx, sy, sz, loc, rot=(0, 0, 0), m=kraft, bev=0.0022):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co.x *= sx; v.co.y *= sy; v.co.z *= sz
    o = link(name, bm); o.location = loc; o.rotation_euler = rot; o.data.materials.append(m)
    smooth(o, bev, 3, 30); return o
box("Mesh_FoldFlap", 0.212, 0.0045, 0.052, (0, -0.0775, 0.172), (math.radians(-2.5), 0, 0), kraft_d, 0.0015)
box("Mesh_FoldTop", 0.205, 0.060, 0.004, (0, -0.045, 0.1995), (math.radians(4), 0, 0), kraft, 0.0015)
box("Mesh_FoldBack", 0.205, 0.004, 0.030, (0, 0.0764, 0.186), (math.radians(3), 0, 0), kraft_d, 0.0012)

# paper-rope handles (tube along arch), top at z=0.24
def handle(name, y):
    pts = []
    for k in range(25):
        t = k/24; a = math.pi*t
        pts.append((-0.05*math.cos(a), y, 0.196 + 0.0415*math.sin(a)**0.8))
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'
    sp = cu.splines.new('POLY'); sp.points.add(len(pts)-1)
    for p, c in zip(sp.points, pts): p.co = (*c, 1)
    cu.bevel_depth = 0.0025; cu.bevel_resolution = 4; cu.use_fill_caps = True
    o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.convert(target='MESH'); o = bpy.context.object
    o.data.materials.append(kraft_d); bpy.ops.object.shade_smooth(); o.select_set(False)
handle("Mesh_HandleFront", -0.028); handle("Mesh_HandleBack", 0.028)

# receipt tag on front panel, 0..1 UV on every face
bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
tw, th = 0.060, 0.085
for v in bm.verts: v.co.x *= tw; v.co.z *= th; v.co.y *= 0.0008
uv = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for l in f.loops:
        l[uv].uv = (l.vert.co.x/tw + 0.5, l.vert.co.z/th + 0.5)
tag = link("Mesh_ReceiptTag", bm)
tag.location = (0.012, -BD/2 - 0.0004 + 0.0003, 0.098); tag.rotation_euler = (0, math.radians(1.2), 0)
tag.data.materials.append(paper); bpy.ops.object.select_all(action='DESELECT')
bpy.context.view_layer.objects.active = tag; tag.select_set(True); bpy.ops.object.shade_smooth(); tag.select_set(False)

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zmin = min((o.matrix_world @ Vector(c)).z for o in bpy.data.objects for c in o.bound_box)
for o in bpy.data.objects: o.location.z -= zmin
bpy.ops.object.transform_apply(location=True)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')

d = open(OUT, 'rb').read(); assert d[:4] == b'glTF' and len(d) > 1000
jl = struct.unpack('<I', d[12:16])[0]; js = json.loads(d[20:20+jl])
mn = [1e9]*3; mx = [-1e9]*3
for m in js['meshes']:
    for p in m['primitives']:
        a = js['accessors'][p['attributes']['POSITION']]
        for i in range(3): mn[i] = min(mn[i], a['min'][i]); mx[i] = max(mx[i], a['max'][i])
names = [n['name'] for n in js['nodes']]
print("SIZE_KB", len(d)/1024, "AABB", [round(mx[i]-mn[i], 5) for i in range(3)], "minY", mn[1], "maxY", mx[1], "centerXZ", (mn[0]+mx[0])/2, (mn[2]+mx[2])/2)
print("NODES", names); assert "Mesh_ReceiptTag" in names
