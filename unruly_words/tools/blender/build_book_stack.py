import bpy, bmesh, math, os
from mathutils import Vector
ROOT = "/home/dianrobot/pkson/unruly_words"
OUT = ROOT + "/assets/models/book_stack.glb"
TEX = ROOT + "/assets/textures/pbr/rough_linen/"
TARGET = (0.42, 0.26, 0.22)  # Blender X, Y(depth -> glTF Z), Z(height -> glTF Y)
bpy.ops.wm.read_factory_settings(use_empty=True)

def hexc(h):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    f = lambda v: ((v+0.055)/1.055)**2.4 if v > 0.04045 else v/12.92
    return (f(c[0]), f(c[1]), f(c[2]), 1)

def img(name, nc):
    i = bpy.data.images.load(TEX + name)
    if nc: i.colorspace_settings.name = 'Non-Color'
    return i

def plain(name, col, rough, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def linen(name, col):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    d = nt.nodes.new("ShaderNodeTexImage"); d.image = img("rough_linen_diffuse_1k.jpg", False)
    r = nt.nodes.new("ShaderNodeTexImage"); r.image = img("rough_linen_rough_1k.jpg", True)
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = img("rough_linen_nor_gl_1k.jpg", True)
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs[0].default_value = 1.0
    mix.inputs[6].default_value = (1.6, 1.6, 1.6, 1)  # brighten diffuse so tint dominates
    nt.links.new(d.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = hexc(col)
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    mr = nt.nodes.new("ShaderNodeMath"); mr.operation = 'MULTIPLY'; mr.inputs[1].default_value = 1.0
    nt.links.new(r.outputs["Color"], mr.inputs[0])
    nt.links.new(mr.outputs[0], b.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.8
    nt.links.new(n.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m

BRASS = plain("brass_gilt", "#C69C53", 0.28, 0.9)
PAPER = plain("cotton_paper", "#F7F1E5", 0.90)

def mk(name, bm, mat, bevel=None):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    for p in me.polygons: p.use_smooth = True
    if bevel:
        m = o.modifiers.new("bevel", 'BEVEL'); m.width = bevel; m.segments = 3; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(50)
        w = o.modifiers.new("wn", 'WEIGHTED_NORMAL'); w.keep_sharp = True
    return o

def box(x0, x1, y0, y1, z0, z1):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x = x0 if v.co.x < 0 else x1
        v.co.y = y0 if v.co.y < 0 else y1
        v.co.z = z0 if v.co.z < 0 else z1
    return bm

def book(idx, L, D, T, z, yaw, dx, dy, col, flip):
    parts = []
    # cover shell: spine edge rounded, then cavity for page block
    bm = box(-L/2, L/2, -D/2, D/2, 0, T)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges], cuts=0)
    spine = [e for e in bm.edges if abs(e.verts[0].co.y + D/2) < 1e-6 and abs(e.verts[1].co.y + D/2) < 1e-6 and abs(e.verts[0].co.x - e.verts[1].co.x) > 1e-6]
    bmesh.ops.bevel(bm, geom=spine, offset=T*0.46, segments=8, profile=0.5, affect='EDGES')
    cover = mk(f"book{idx}_cover", bm, linen(f"linen_{idx}", col), bevel=0.002)
    c = 0.004
    cav = mk("cav", box(-L/2+0.006, L/2-0.006, -D/2+0.014, D/2+0.05, c, T-c), PAPER)
    bo = cover.modifiers.new("cut", 'BOOLEAN'); bo.operation = 'DIFFERENCE'; bo.object = cav; bo.solver = 'EXACT'
    cover.modifiers.move(len(cover.modifiers)-1, 0)
    cover.modifiers.move(len(cover.modifiers)-1, 0) if False else None
    cover.modifiers.move(1, 0) if False else None
    bpy.context.view_layer.objects.active = cover
    # make boolean run first
    while cover.modifiers[0].type != 'BOOLEAN':
        bpy.ops.object.modifier_move_up(modifier=cover.modifiers[-1].name)
    parts.append(cover)
    # page block, fore-edge recessed 4mm, with slight dished top
    pg = box(-L/2+0.008, L/2-0.008, -D/2+0.016, D/2-0.004, c+0.0005, T-c-0.0005)
    pgo = mk(f"book{idx}_pages", pg, PAPER, bevel=0.0008)
    parts.append(pgo)
    # gilt: spine bands and title plate
    for k, zz in enumerate((0.22, 0.78)):
        pass
    for xo in (-L*0.36, -L*0.30, L*0.30, L*0.36):
        parts.append(mk(f"book{idx}_band", box(xo-0.003, xo+0.003, -D/2-0.0010, -D/2+0.006, T*0.18, T*0.82), BRASS, bevel=0.0006))
    parts.append(mk(f"book{idx}_title", box(-L*0.16, L*0.16, -D/2-0.0010, -D/2+0.006, T*0.30, T*0.70), BRASS, bevel=0.0006))
    # gilt frame on top cover
    t, w, z1 = 0.0012, 0.0018, T + 0.0008
    ix, iy = L*0.40, D*0.36
    for (a, b, cc, d) in ((-ix, ix, -iy-w, -iy), (-ix, ix, iy, iy+w), (-ix-w, -ix, -iy-w, iy+w), (ix, ix+w, -iy-w, iy+w)):
        parts.append(mk(f"book{idx}_frame", box(a, b, cc, d+0.0, T-0.0004, z1+0.0004), BRASS, bevel=0.0004))
    # cut-out to keep medallion simple: centered gilt roundel
    bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=0.022, radius2=0.022, depth=0.0016)
    bmesh.ops.translate(bm, vec=(0, 0, T+0.0004), verts=bm.verts)
    parts.append(mk(f"book{idx}_roundel", bm, BRASS, bevel=0.0004))
    for o in parts:
        o.rotation_euler = (0, 0, yaw + (math.pi if flip else 0)); o.location = (dx, dy, z)
    cav.hide_viewport = True
    return parts, cav

specs = [  # L, D, T, yaw(deg), dx, dy, colour, flip
    (0.400, 0.256, 0.058, 0,   0.00,  0.000, "#101E2E", False),
    (0.350, 0.236, 0.052, 5,   0.02, -0.004, "#4E3828", True),
    (0.380, 0.248, 0.060, -4, -0.015, 0.002, "#26362C", False),
    (0.300, 0.210, 0.050, 8,   0.03,  0.006, "#6B4A2F", True),
]
allp, cavs = [], []
z = 0.0
for i, (L, D, T, yaw, dx, dy, col, fl) in enumerate(specs):
    p, c = book(i+1, L, D, T, z, math.radians(yaw), dx, dy, col, fl)
    allp += p; cavs.append(c); z += T

# apply all modifiers
bpy.ops.object.select_all(action='DESELECT')
for o in allp: o.select_set(True)
bpy.context.view_layer.objects.active = allp[0]
bpy.ops.object.convert(target='MESH')
for c in cavs: bpy.data.objects.remove(c)
bpy.context.view_layer.update()
# normalise
pts = [o.matrix_world @ Vector(v) for o in allp for v in o.bound_box]
mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
s = Vector((TARGET[i]/(mx[i]-mn[i]) for i in range(3)))
print("pre-scale", tuple(mx-mn), "scale", tuple(s))
ctr = Vector(((mn.x+mx.x)/2, (mn.y+mx.y)/2, mn.z))
for o in allp:
    o.location = Vector((o.location.x - ctr.x, o.location.y - ctr.y, o.location.z - ctr.z))
    o.location = Vector((o.location.x*s.x, o.location.y*s.y, o.location.z*s.z))
    o.scale = s
bpy.ops.object.select_all(action='DESELECT')
for o in allp: o.select_set(True)
bpy.context.view_layer.objects.active = allp[0]
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
root = bpy.data.objects.new("book_stack", None); bpy.context.collection.objects.link(root)
for o in allp: o.parent = root
# UVs
for o in allp:
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.cube_project(cube_size=0.35); bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
print("exported", OUT)
