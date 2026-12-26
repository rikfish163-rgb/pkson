import bpy, bmesh, math, os
from mathutils import Vector
OUT = "/home/dianrobot/pkson/unruly_words/assets/models/stamp.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

def hexc(h, a=1.0):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16)/255 for i in (0, 2, 4)]
    f = lambda v: ((v+0.055)/1.055)**2.4 if v > 0.04045 else v/12.92
    return (f(c[0]), f(c[1]), f(c[2]), a)

def mat(name, col, rough, metal=0.0, emit=None, es=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hexc(col)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = hexc(emit)
        b.inputs["Emission Strength"].default_value = es
    return m

M = {
 'cream': mat('Ceramic_Cream', '#EDE4D0', 0.28),
 'gray': mat('Ceramic_WarmGray', '#B3A99B', 0.30),
 'black': mat('Slot_Black', '#0B0B0C', 0.55),
 'brass': mat('Brass_Brushed', '#C69C53', 0.28, 0.9),
 'rubber': mat('Rubber_Dark', '#1C1A19', 0.85),
 'led': mat('LED_Red', '#DC4233', 0.3, 0.0, '#DC4233', 3.0),
 'walnut': mat('Walnut', '#4E3828', 0.50),
 'cinnabar': mat('Cinnabar_Rubber', '#B33727', 0.70),
}

def finish(o, m, bevel=0.003, seg=3, smooth=True):
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True)
    if bevel:
        md = o.modifiers.new('Bevel', 'BEVEL'); md.width = bevel; md.segments = seg
        md.limit_method = 'ANGLE'; md.angle_limit = math.radians(35)
        bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    o.data.materials.append(m)
    return o

def box(name, size, loc, m, bevel=0.003, seg=3):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object; o.name = name; o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, m, bevel, seg)

def cyl(name, r, h, loc, m, bevel=0.0015, seg=3, rot=(0, 0, 0), v=48):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=v, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name
    return finish(o, m, bevel, seg)


def lathe(name, prof, m, bevel=0.0015, seg=3):
    bmq = bmesh.new()
    vs = [bmq.verts.new((x, 0, z)) for x, z in prof]
    for a, b in zip(vs, vs[1:]): bmq.edges.new((a, b))
    bmesh.ops.spin(bmq, geom=bmq.verts[:]+bmq.edges[:], axis=(0, 0, 1), cent=(0, 0, 0), angle=math.tau, steps=64, use_merge=True)
    bmesh.ops.remove_doubles(bmq, verts=bmq.verts[:], dist=1e-6)
    bmesh.ops.recalc_face_normals(bmq, faces=bmq.faces[:])
    me = bpy.data.meshes.new(name+'M'); bmq.to_mesh(me); bmq.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    return finish(o, m, bevel, seg)

def smooth_curve(pts, per=8):
    # Catmull-Rom through (r,z) points
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P)-2):
        p0, p1, p2, p3 = P[i-1], P[i], P[i+1], P[i+2]
        for k in range(per):
            t = k/per
            f = lambda a, b, c, d: 0.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)
            out.append((f(p0[0], p1[0], p2[0], p3[0]), f(p0[1], p1[1], p2[1], p3[1])))
    out.append(pts[-1]); return out

# red rubber pad r .050, z 0..0.006
lathe('Pad_Cinnabar', [(0,0),(0.050,0),(0.050,0.006),(0,0.006)], M['cinnabar'], 0.0012, 2)
# stepped wooden base
lathe('Base', [(0,0.006),(0.055,0.006),(0.055,0.014),(0.048,0.014),(0.048,0.019),(0.040,0.019),(0.040,0.024),(0,0.024)], M['walnut'], 0.0025, 3)
# brass step ring on base top
lathe('Base_Ring', [(0.0285,0.0238),(0.0345,0.0238),(0.0345,0.0275),(0.0285,0.0275)], M['brass'], 0.0007, 2)
# turned handle, flowing profile
hp = [(0.0,0.0275),(0.0235,0.0275),(0.0195,0.036),(0.0135,0.048),(0.0125,0.060),(0.0165,0.080),(0.0245,0.104),(0.0285,0.125),(0.0270,0.144),(0.0200,0.157),(0.0,0.160)]
prof = [(0.0,0.0275)] + smooth_curve(hp[1:-1], 8)
prof = [(0.0,0.0275)] + [(max(x,0.0005),z) for x,z in prof[1:]] + [(0.0,0.160)]
lathe('Handle', prof, M['walnut'], 0.0012, 3)
# brass neck ring
lathe('Neck_Ring', [(0.0128,0.050),(0.0185,0.050),(0.0185,0.060),(0.0128,0.060)], M['brass'], 0.0012, 3)

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
