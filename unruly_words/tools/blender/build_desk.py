import bpy, bmesh, math, os
from mathutils import Vector
ROOT = "/home/dianrobot/pkson/unruly_words"
TEX = ROOT + "/assets/textures/pbr/"
OUT = ROOT + "/assets/models/desk.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

def hexc(h):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    lin = [(x/12.92 if x <= 0.04045 else ((x+0.055)/1.055)**2.4) for x in c]
    return (*lin, 1)

def pbr_mat(name, folder=None, prefix=None, tint=None, rough=0.5, metal=0.0, color=None, tile=1.0, nstr=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    if color: b.inputs["Base Color"].default_value = color
    if folder:
        def img(s, nc):
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(f"{TEX}{folder}/{prefix}_{s}_1k.jpg")
            if nc: n.image.colorspace_settings.name = 'Non-Color'
            return n
        d, r, nm, ao = img("diffuse", 0), img("rough", 1), img("nor_gl", 1), img("ao", 1)
        mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (tile, tile, tile)
        tc = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        for n in (d, r, nm, ao): nt.links.new(mp.outputs["Vector"], n.inputs["Vector"])
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(d.outputs["Color"], mix.inputs["A"]); nt.links.new(ao.outputs["Color"], mix.inputs["B"])
        last = mix.outputs["Result"]
        if tint:
            t = nt.nodes.new("ShaderNodeMix"); t.data_type = 'RGBA'; t.blend_type = 'MULTIPLY'
            t.inputs["Factor"].default_value = 1.0; t.inputs["B"].default_value = tint
            nt.links.new(last, t.inputs["A"]); last = t.outputs["Result"]
        nt.links.new(last, b.inputs["Base Color"])
        nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
        nmn = nt.nodes.new("ShaderNodeNormalMap"); nmn.inputs["Strength"].default_value = nstr
        nt.links.new(nm.outputs["Color"], nmn.inputs["Color"]); nt.links.new(nmn.outputs["Normal"], b.inputs["Normal"])
    return m

wood = pbr_mat("Walnut", "wood_table_001", "wood_table_001", tint=hexc("#8A6A52"), rough=0.5, tile=1.0)
leather = pbr_mat("BrownLeather", "brown_leather", "brown_leather", tint=hexc("#B89A82"), rough=0.6, tile=3.0)
brass = pbr_mat("BrushedBrass", rough=0.28, metal=0.9, color=hexc("#C69C53"))
thread = pbr_mat("Thread", rough=0.9, color=hexc("#E8D9B8"))

def rrect(w, d, r, seg=10):
    pts = []
    for cx, cy, a0 in ((w/2-r, d/2-r, 0), (-w/2+r, d/2-r, 90), (-w/2+r, -d/2+r, 180), (w/2-r, -d/2+r, 270)):
        for i in range(seg+1):
            a = math.radians(a0 + 90*i/seg); pts.append((cx+r*math.cos(a), cy+r*math.sin(a)))
    return pts

def slab(name, pts, z0, z1, mat, bevel=0.004, uvscale=1.0):
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    lo = [bm.verts.new((x, y, z0)) for x, y in pts]
    f = bm.faces.new(lo); bmesh.ops.reverse_faces(bm, faces=[f]) if f.normal.z > 0 else None
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    vs = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    for v in vs: v.co.z = z1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    # planar-ish UV: top-down projection in metres
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            n = poly.normal
            if abs(n.z) > 0.5: uv.data[li].uv = (v.x*uvscale, v.y*uvscale)
            else: uv.data[li].uv = ((v.x+v.y)*uvscale, v.z*uvscale*4)
    ob.data.materials.append(mat)
    bpy.context.view_layer.objects.active = ob
    bv = ob.modifiers.new("Bevel", 'BEVEL'); bv.width = bevel; bv.segments = 3
    bv.limit_method = 'ANGLE'; bv.angle_limit = math.radians(60)
    wn = ob.modifiers.new("WN", 'WEIGHTED_NORMAL'); wn.keep_sharp = True
    for p in me.polygons: p.use_smooth = True
    return ob

W, D, T = 4.10, 2.08, 0.07
board = slab("desk_board", rrect(W, D, 0.07), -T, -0.006, wood, bevel=0.005, uvscale=0.5)
# brass: side band wrapping the edge (slightly proud) and top inlay frame
def ring(name, w, d, r, wo, z0, z1, bevel):
    pts_o = rrect(w, d, r); pts_i = rrect(w-2*wo, d-2*wo, max(r-wo, 0.005))
    me = bpy.data.meshes.new(name); bm = bmesh.new()
    zs = (z0, z1); ring_v = {}
    for k, pts in (("o", pts_o), ("i", pts_i)):
        for zi, z in enumerate(zs): ring_v[(k, zi)] = [bm.verts.new((x, y, z)) for x, y in pts]
    n = len(pts_o)
    for k in "oi":
        for zi in (0, 1): pass
    for j in range(n):
        k = (j+1) % n
        o0, o1, i0, i1 = ring_v[("o",0)], ring_v[("o",1)], ring_v[("i",0)], ring_v[("i",1)]
        bm.faces.new((o0[j], o0[k], o1[k], o1[j]))
        bm.faces.new((i1[j], i1[k], i0[k], i0[j]))
        bm.faces.new((o1[j], o1[k], i1[k], i1[j]))
        bm.faces.new((i0[j], i0[k], o0[k], o0[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co; uv.data[li].uv = (v.x+v.y, v.z)
    ob.data.materials.append(brass)
    bv = ob.modifiers.new("Bevel", 'BEVEL'); bv.width = bevel; bv.segments = 2
    bv.limit_method = 'ANGLE'; bv.angle_limit = math.radians(60)
    ob.modifiers.new("WN", 'WEIGHTED_NORMAL').keep_sharp = True
    for p in me.polygons: p.use_smooth = True
    return ob
# side band: shell 3mm thick hugging edge, proud by 1.5mm
band = ring("desk_brass_edge", W, D, 0.07, 0.004, -0.046, -0.026, 0.0006)
# top inlay frame, flush just under the leather top
inlay = ring("desk_brass_inlay", W-0.07, D-0.07, 0.05, 0.007, -0.0075, -0.002, 0.0008)
# leather pad
PX, PY, PW, PD = 0.0, -0.33, 1.70, 0.80
pad_pts = [(x+PX, y+PY) for x, y in rrect(PW, PD, 0.03, 6)]
pad = slab("desk_leather_pad", pad_pts, -0.007, -0.001, leather, bevel=0.002, uvscale=0.5)
# stitching: dashes on a rounded-rect path inset 14mm
sm = bpy.data.meshes.new("desk_stitching"); bm = bmesh.new()
path = rrect(PW-0.028, PD-0.028, 0.02, 6)
def dashes():
    L = []
    for i in range(len(path)):
        a = Vector(path[i]); b = Vector(path[(i+1) % len(path)]); L.append((a, b))
    return L
carry = 0.0; step = 0.012; dl = 0.006
for a, b in dashes():
    seg = (b-a); ln = seg.length
    if ln < 1e-6: continue
    dirv = seg/ln; t = carry
    while t + dl <= ln:
        c = a + dirv*(t+dl/2); c = Vector((c.x+PX, c.y+PY))
        nrm = Vector((-dirv.y, dirv.x))
        corners = []
        for sx, sy in ((-1,-1),(1,-1),(1,1),(-1,1)):
            p = c + dirv*sx*dl/2 + nrm*sy*0.0007; corners.append(p)
        vb = [bm.verts.new((p.x, p.y, -0.0016)) for p in corners]
        vt = [bm.verts.new((p.x, p.y, 0.0)) for p in corners]
        for k in range(4):
            bm.faces.new((vb[k], vb[(k+1)%4], vt[(k+1)%4], vt[k]))
        bm.faces.new(vt)
        t += step
    carry = t - ln
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(sm); bm.free()
stitch = bpy.data.objects.new("desk_stitching", sm); bpy.context.collection.objects.link(stitch)
stitch.data.materials.append(thread)
for p in sm.polygons: p.use_smooth = False

for ob in bpy.data.objects:
    bpy.context.view_layer.objects.active = ob
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
print("exported", OUT)
