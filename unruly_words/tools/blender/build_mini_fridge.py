import bpy, bmesh, math, os, json, struct
from mathutils import Vector
PBR = "/home/dianrobot/pkson/unruly_words/assets/textures/pbr"
ROOT = "/home/dianrobot/pkson/unruly_words"

def hexc(h, a=1.0):
    h = h.lstrip('#')
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    c = [(x/12.92 if x <= 0.04045 else ((x+0.055)/1.055)**2.4) for x in c]
    return (c[0], c[1], c[2], a)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, color, rough, metal=0.0, alpha=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.blend_method = 'BLEND'
    return m

def pbr_mat(name, folder, prefix, rough_scale=1.0, tint=None, nstr=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    def img(kind, cs):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(f"{PBR}/{folder}/{prefix}_{kind}_1k.jpg")
        n.image.colorspace_settings.name = cs
        return n
    d = img("diffuse", "sRGB"); r = img("rough", "Non-Color")
    nn = img("nor_gl", "Non-Color"); ao = img("ao", "Non-Color")
    col = d.outputs["Color"]
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs[0].default_value = 1.0
    nt.links.new(col, mix.inputs[6]); nt.links.new(ao.outputs["Color"], mix.inputs[7])
    last = mix.outputs[2]
    if tint:
        t = nt.nodes.new("ShaderNodeMix"); t.data_type = 'RGBA'; t.blend_type = 'MULTIPLY'
        t.inputs[0].default_value = 1.0; t.inputs[7].default_value = hexc(tint)
        nt.links.new(last, t.inputs[6]); last = t.outputs[2]
    nt.links.new(last, b.inputs["Base Color"])
    nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = nstr
    nt.links.new(nn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    return m

def finish(o, m, bevel=0.0, seg=3, weighted=True):
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        md = o.modifiers.new("Bevel", 'BEVEL'); md.width = bevel; md.segments = seg
        md.limit_method = 'ANGLE'; md.angle_limit = math.radians(30)
        bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.shade_smooth()
    if weighted:
        md = o.modifiers.new("WN", 'WEIGHTED_NORMAL'); md.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier=md.name)
    if not o.data.uv_layers:
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(island_margin=0.02); bpy.ops.object.mode_set(mode='OBJECT')
    return o

def box(name, size, loc, m, bevel=0.003, seg=3, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object; o.name = name; o.scale = size
    return finish(o, m, bevel, seg)

def cyl(name, r, depth, loc, m, rot=(0,0,0), bevel=0.001, verts=40):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, vertices=verts, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    return finish(o, m, bevel, 2)

def sphere(name, r, loc, m):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=32, ring_count=16, location=loc)
    o = bpy.context.active_object; o.name = name
    return finish(o, m, 0, 2, weighted=False)

def tube(name, pts, radius, m):
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'
    cu.bevel_depth = radius; cu.bevel_resolution = 6; cu.use_fill_caps = True
    sp = cu.splines.new('POLY'); sp.points.add(len(pts)-1)
    for p, c in zip(sp.points, pts): p.co = (c[0], c[1], c[2], 1)
    o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.active_object
    return finish(o, m, 0, 2, weighted=False)

def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None); e.empty_display_size = 0.02
    bpy.context.collection.objects.link(e); e.location = loc
    if parent: e.parent = parent
    return e

def export_and_verify(slot, required, target):
    out = f"{ROOT}/assets/models/{slot}.glb"
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
    d = open(out, 'rb').read()
    assert d[:4] == b'glTF' and len(d) > 1000
    jl = struct.unpack('<I', d[12:16])[0]; js = json.loads(d[20:20+jl])
    mn = [1e9]*3; mx = [-1e9]*3
    # world transform per node (translation/rotation/scale composed)
    import mathutils
    nodes = js['nodes']
    def mtx(n):
        M = mathutils.Matrix.Identity(4)
        t = n.get('translation', [0,0,0]); r = n.get('rotation', [0,0,0,1]); s = n.get('scale', [1,1,1])
        return mathutils.Matrix.Translation(t) @ mathutils.Quaternion((r[3], r[0], r[1], r[2])).to_matrix().to_4x4() @ mathutils.Matrix.Diagonal((*s, 1))
    def walk(i, P):
        n = nodes[i]; W = P @ mtx(n)
        if 'mesh' in n:
            for p in js['meshes'][n['mesh']]['primitives']:
                a = js['accessors'][p['attributes']['POSITION']]
                for cx in range(8):
                    c = [a['min'][0] if cx&1 else a['max'][0], a['min'][1] if cx&2 else a['max'][1], a['min'][2] if cx&4 else a['max'][2]]
                    v = W @ mathutils.Vector(c)
                    for k in range(3): mn[k] = min(mn[k], v[k]); mx[k] = max(mx[k], v[k])
        for c in n.get('children', []): walk(c, W)
    for r in js['scenes'][0]['nodes']: walk(r, mathutils.Matrix.Identity(4))
    names = {n.get('name') for n in nodes}
    miss = [r for r in required if r not in names]
    dims = [mx[k]-mn[k] for k in range(3)]
    print(f"RESULT {slot} {len(d)/1024:.1f}KB AABB {dims[0]:.4f}x{dims[1]:.4f}x{dims[2]:.4f} minY={mn[1]:.4f} maxY={mx[1]:.4f} centerX={(mn[0]+mx[0])/2:.4f} centerZ={(mn[2]+mx[2])/2:.4f} target={target} missing={miss}")
reset()
cream = mat("FridgeCream", "#C9D6C5", 0.28)
brass = mat("BrushedBrass", "#C69C53", 0.28, 0.9)
chrome = mat("Chrome", "#D8DADC", 0.22, 1.0)
rubber = mat("Rubber", "#1B1D1F", 0.85)
seal = mat("DoorSeal", "#2A2D2E", 0.6)
W, D, H = 0.54, 0.52, 0.88
box("Fridge_Body", (W, 0.46, H-0.025), (0, 0.03, 0.025+(H-0.025)/2), cream, 0.04, 5)
# doors
box("Door_Upper", (0.52, 0.05, 0.225), (0, -0.215, 0.755), cream, 0.014, 4)
box("Door_Lower", (0.52, 0.05, 0.585), (0, -0.215, 0.325), cream, 0.014, 4)
box("Door_Gap_Strip", (0.50, 0.046, 0.016), (0, -0.2175, 0.6375), seal, 0.004, 3)
# feet
for i, (x, y) in enumerate([(-0.2,-0.14),(0.2,-0.14),(-0.2,0.2),(0.2,0.2)]):
    cyl(f"Foot_{i}", 0.032, 0.025, (x, y, 0.0125), rubber, bevel=0.004)
# handles
def arc(z0, z1, x, name):
    pts = []
    for i in range(33):
        t = i/32; z = z0+(z1-z0)*t
        pts.append((x, -0.2405 - 0.0105*math.sin(math.pi*t)**0.6, z))
    tube(name+"_Arc", pts, 0.009, brass)
    for zz, n in ((z0, "A"), (z1, "B")):
        cyl(f"{name}_Post{n}", 0.0075, 0.02, (x, -0.2305, zz), chrome, rot=(math.pi/2,0,0), bevel=0.001)
arc(0.69, 0.80, 0.205, "Handle_Upper")
arc(0.43, 0.58, 0.205, "Handle_Lower")
# magnet sockets
for i, (x, z) in enumerate([(-0.12, 0.40), (-0.02, 0.30), (0.08, 0.46)]):
    empty(f"Socket_Magnet_{i}", (x, -0.24, z))
export_and_verify("mini_fridge", ["Socket_Magnet_0","Socket_Magnet_1","Socket_Magnet_2","Fridge_Body"], "0.54x0.88x0.52")
