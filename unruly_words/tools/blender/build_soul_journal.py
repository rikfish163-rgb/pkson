import bpy, bmesh, math, os
ROOT = "/home/dianrobot/pkson/unruly_words"
OUT = ROOT + "/assets/models/soul_journal.glb"
TEX = ROOT + "/assets/textures/pbr/brown_leather/brown_leather_%s_1k.jpg"
bpy.ops.wm.read_factory_settings(use_empty=True)

def hexc(h):
    h = h.lstrip('#'); return tuple(pow(int(h[i:i+2], 16)/255, 2.2) for i in (0, 2, 4)) + (1.0,)

def mat(name, col, rough, metal=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def img(kind, nc):
    i = bpy.data.images.load(TEX % kind)
    if nc: i.colorspace_settings.name = 'Non-Color'
    return i

def leather_mat():
    m = bpy.data.materials.new("Leather_Brown"); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    def tex(kind, nc, loc):
        n = nt.nodes.new("ShaderNodeTexImage"); n.image = img(kind, nc); n.location = loc; return n
    d = tex("diffuse", False, (-700, 300)); r = tex("rough", True, (-700, 0))
    nm = tex("nor_gl", True, (-900, -300)); ao = tex("ao", True, (-700, -600))
    nt.links.new(d.outputs["Color"], b.inputs["Base Color"])
    sp = nt.nodes.new("ShaderNodeSeparateColor"); sp.location = (-400, 0)
    nt.links.new(r.outputs["Color"], sp.inputs["Color"]); nt.links.new(sp.outputs["Green"], b.inputs["Roughness"])
    nmn = nt.nodes.new("ShaderNodeNormalMap"); nmn.location = (-400, -300)
    nt.links.new(nm.outputs["Color"], nmn.inputs["Color"]); nt.links.new(nmn.outputs["Normal"], b.inputs["Normal"])
    # glTF occlusion via custom group
    g = bpy.data.node_groups.new("glTF Material Output", 'ShaderNodeTree')
    g.interface.new_socket("Occlusion", in_out='INPUT', socket_type='NodeSocketFloat')
    gn = nt.nodes.new("ShaderNodeGroup"); gn.node_tree = g; gn.location = (-300, -600)
    sp2 = nt.nodes.new("ShaderNodeSeparateColor"); sp2.location = (-450, -600)
    nt.links.new(ao.outputs["Color"], sp2.inputs["Color"]); nt.links.new(sp2.outputs["Red"], gn.inputs["Occlusion"])
    b.inputs["Roughness"].default_value = 0.6
    return m

leather = leather_mat()
paper = mat("Paper_Pages", "#F7F1E5", 0.90)
ribbon = mat("Ribbon_Cloth", "#6A1B24", 0.85)
brass = mat("Brass_Brushed", "#C69C53", 0.28, 0.90)
thread = mat("Thread_Cream", "#E8DCC0", 0.80)

objs = []
def box(name, x0, x1, y0, y1, z0, z1, m, bevel, seg=3, uv=True):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object; o.name = name
    o.scale = (x1-x0, y1-y0, z1-z0); o.location = ((x0+x1)/2, (y0+y1)/2, (z0+z1)/2)
    bpy.ops.object.transform_apply(location=True, scale=True)
    bv = o.modifiers.new("Bevel", 'BEVEL'); bv.width = bevel; bv.segments = seg; bv.limit_method = 'ANGLE'
    bpy.ops.object.modifier_apply(modifier=bv.name)
    bpy.ops.object.shade_smooth()
    wn = o.modifiers.new("WN", 'WEIGHTED_NORMAL'); wn.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=wn.name)
    if uv:
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.cube_project(cube_size=0.2); bpy.ops.object.mode_set(mode='OBJECT')
    o.data.materials.append(m); objs.append(o); return o

X0, X1, Y0, Y1 = -0.14, 0.14, -0.11, 0.11
# covers (leather)
box("Cover_Back", X0, X1, Y0, Y1, 0.0015, 0.0075, leather, 0.0028)
box("Cover_Front", X0, X1, Y0, Y1, 0.0295, 0.0355, leather, 0.0028)
box("Spine", X0, X0+0.014, Y0, Y1, 0.0015, 0.0355, leather, 0.0040)
# page block + bevelled pages
box("Pages", -0.128, 0.134, -0.103, 0.103, 0.0075, 0.0285, paper, 0.0010, 2)
# ribbon bookmark
box("Ribbon", -0.045, -0.037, -0.110, 0.02, 0.0285, 0.0295, ribbon, 0.0003, 2)
# brass corner guards top & bottom
for sx in (-1, 1):
    for sy in (-1, 1):
        cx = sx*(0.14-0.0105); cy = sy*(0.11-0.0105)
        xa, xb = sorted((cx-0.0105, cx+0.0105)); ya, yb = sorted((cy-0.0105, cy+0.0105))
        box("Corner_Top", xa, xb, ya, yb, 0.0355, 0.0372, brass, 0.0007, 3)
        box("Corner_Bot", xa, xb, ya, yb, 0.0, 0.0015, brass, 0.0005, 2)
# brass clasp strap and buckle plate
box("Clasp_Strap", 0.045, 0.1385, -0.0095, 0.0095, 0.0355, 0.0372, brass, 0.0007, 3)
box("Clasp_Plate", 0.100, 0.1385, -0.0145, 0.0145, 0.0372, 0.0400, brass, 0.0022, 4)
# stitching around top cover
sx0, sx1, sy0, sy1 = X0+0.016, X1-0.008, Y0+0.008, Y1-0.008
pts = []
n = 0.008
x = sx0
while x <= sx1:
    pts += [(x, sy0), (x, sy1)]; x += n
y = sy0 + n
while y < sy1:
    pts += [(sx0, y), (sx1, y)]; y += n
for (px, py) in pts:
    if px > 0.04 and abs(py) < 0.02: continue
    if abs(px) > 0.115 and abs(py) > 0.085: continue
    horiz = abs(py) in (abs(sy0), abs(sy1)) and abs(py - sy0) < 1e-6 or abs(py - sy1) < 1e-6
    if horiz:
        box("Stitch", px-0.0025, px+0.0025, py-0.0007, py+0.0007, 0.0355, 0.0361, thread, 0.0002, 1, uv=False)
    else:
        box("Stitch", px-0.0007, px+0.0007, py-0.0025, py+0.0025, 0.0355, 0.0361, thread, 0.0002, 1, uv=False)

bpy.ops.object.select_all(action='DESELECT')
root = bpy.data.objects.new("SoulJournal", None); bpy.context.collection.objects.link(root)
for o in objs: o.parent = root
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
print("EXPORTED", OUT)
