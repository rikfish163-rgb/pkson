import bpy, bmesh, math, json, struct, os
from mathutils import Vector
OUT = "/home/dianrobot/pkson/unruly_words/assets/models/phone_facedown.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

def hexc(h):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    return tuple(c[i]**2.2 for i in range(3)) + (1,)

def mat(name, col, rough, metal=0.0, emit=None, strength=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = hexc(emit)
        b.inputs["Emission Strength"].default_value = strength
    return m

def finish(o, m, bevel=None, wn=True):
    o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    if bevel:
        md = o.modifiers.new("Bevel", 'BEVEL'); md.width = bevel; md.segments = 3
        md.limit_method = 'ANGLE'; md.angle_limit = math.radians(35)
    bpy.ops.object.shade_smooth()
    if wn:
        o.modifiers.new("WN", 'WEIGHTED_NORMAL').keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="Bevel") if bevel else None
    if wn: bpy.ops.object.modifier_apply(modifier="WN")
    o.select_set(False)

def rrect_slab(name, w, d, h, r, z0=0.0, edge=0.0025):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= w; v.co.y *= d; v.co.z = z0 + (v.co.z + 0.5) * h
    vert_edges = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > h/2]
    bmesh.ops.bevel(bm, geom=vert_edges, offset=r, segments=8, affect='EDGES')
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return o

W, D, T = 0.08, 0.16, 0.0078
body = rrect_slab("Mesh_Body", W, D, T, 0.011)
finish(body, mat("MatGlassBack", "#101E2E", 0.35), bevel=0.0028)

# camera plate (dark glass) on body top
plate = rrect_slab("Mesh_CamPlate", 0.036, 0.036, 0.0016, 0.007, z0=T-0.0002)
plate.location = (-0.0175, 0.0605, 0)
bpy.context.view_layer.objects.active = plate
finish(plate, mat("MatCamGlass", "#101E2E", 0.08), bevel=0.0005)
bpy.context.view_layer.objects.active = plate
plate.select_set(True); bpy.ops.object.transform_apply(location=True); plate.select_set(False)

brass = mat("MatBrass", "#C69C53", 0.28, 1.0)
lens = mat("MatLens", "#101E2E", 0.08)
for i, dy in enumerate((0.0085, -0.0085)):
    cx, cy = -0.0175, 0.0605 + dy
    bpy.ops.mesh.primitive_torus_add(major_radius=0.0078, minor_radius=0.0019, major_segments=40, minor_segments=14,
                                     location=(cx, cy, 0.0101))
    r = bpy.context.object; r.name = f"Mesh_CamRing{i}"; r.data.materials.append(brass)
    bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0072, depth=0.0016, vertices=40, location=(cx, cy, 0.0092))
    l = bpy.context.object; l.name = f"Mesh_Lens{i}"; l.data.materials.append(lens)
    bpy.ops.object.shade_smooth()
# small flash dot
bpy.ops.mesh.primitive_cylinder_add(radius=0.0032, depth=0.0006, vertices=24, location=(-0.0175+0.0125, 0.0605+0.0, T+0.0014))
f = bpy.context.object; f.name = "Mesh_Flash"; f.data.materials.append(brass); bpy.ops.object.shade_smooth()

# edge glow ring: rounded-rect tube hugging bottom edge
inset, R, N = 0.0011, 0.0105, 10
hx, hy = W/2 - inset, D/2 - inset
pts = []
for (cx, cy, a0) in ((hx-R, hy-R, 0), (-hx+R, hy-R, 90), (-hx+R, -hy+R, 180), (hx-R, -hy+R, 270)):
    for k in range(N+1):
        a = math.radians(a0 + 90*k/N); pts.append((cx+R*math.cos(a), cy+R*math.sin(a), 0.0013))
cu = bpy.data.curves.new("glowcurve", 'CURVE'); cu.dimensions = '3D'
sp = cu.splines.new('POLY'); sp.points.add(len(pts)-1)
for p, c in zip(sp.points, pts): p.co = (*c, 1)
sp.use_cyclic_u = True; cu.bevel_depth = 0.0009; cu.bevel_resolution = 4
g = bpy.data.objects.new("Mesh_EdgeGlow", cu); bpy.context.collection.objects.link(g)
bpy.context.view_layer.objects.active = g; g.select_set(True)
bpy.ops.object.convert(target='MESH'); g = bpy.context.object
g.data.materials.append(mat("MatEdgeGlow", "#C69C53", 0.5, 0.0, "#E8B86A", 3.0))
bpy.ops.object.shade_smooth(); g.select_set(False)

# apply transforms, ground to Y=0 (blender z)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zmin = min((o.matrix_world @ Vector(c)).z for o in bpy.data.objects for c in o.bound_box)
for o in bpy.data.objects: o.location.z -= zmin
bpy.ops.object.transform_apply(location=True)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')

# verify
d = open(OUT, 'rb').read(); assert d[:4] == b'glTF' and len(d) > 1000
jl = struct.unpack('<I', d[12:16])[0]; js = json.loads(d[20:20+jl])
mn = [1e9]*3; mx = [-1e9]*3
for m in js['meshes']:
    for p in m['primitives']:
        a = js['accessors'][p['attributes']['POSITION']]
        for i in range(3): mn[i] = min(mn[i], a['min'][i]); mx[i] = max(mx[i], a['max'][i])
names = [n['name'] for n in js['nodes']]
print("SIZE_KB", len(d)/1024, "AABB", [round(mx[i]-mn[i], 5) for i in range(3)], "minY", mn[1], "maxY", mx[1], "centerXZ", (mn[0]+mx[0])/2, (mn[2]+mx[2])/2)
print("NODES", names); assert "Mesh_EdgeGlow" in names
