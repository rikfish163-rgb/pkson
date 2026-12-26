import bpy, bmesh, math, os
from mathutils import Vector
OUT = "/home/dianrobot/pkson/unruly_words/assets/models/printer.glb"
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
 'paper': mat('Paper_Cotton', '#F7F1E5', 0.9),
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

W, D, H = 0.26, 0.19, 0.15
# Blender: front is -Y, height is Z
body = box('Body', (W, D, 0.095), (0, 0, 0.0475), M['cream'], 0.008, 4)
lid = box('Lid', (W, D, 0.055), (0, 0, 0.1225), M['gray'], 0.008, 4)
# paper slot cut in lid top front
sy = -0.045
cut = box('cut', (0.17, 0.007, 0.03), (0, sy, 0.15), M['black'], 0, 1)
bpy.context.view_layer.objects.active = lid
bm = lid.modifiers.new('Cut', 'BOOLEAN'); bm.operation = 'DIFFERENCE'; bm.object = cut; bm.solver = 'EXACT'
bpy.ops.object.modifier_apply(modifier=bm.name)
bpy.data.objects.remove(cut)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
# slot interior (black)
box('SlotInner', (0.168, 0.0066, 0.004), (0, sy, 0.1385), M['black'], 0, 1)
# brass serrated tear bar: zigzag on front edge, extruded in Z
n, x0, x1 = 34, -0.085, 0.085
bmq = bmesh.new(); pts = []
yb, yt = sy - 0.0045, sy - 0.0045 - 0.004
pts.append((x0, sy - 0.0035))
step = (x1 - x0)/n
for i in range(n):
    xa = x0 + i*step
    pts.append((xa, yb)); pts.append((xa + step*0.9, yt))
pts.append((x1, yb)); pts.append((x1, sy - 0.0035))
vs = [bmq.verts.new((p[0], p[1], 0.1445)) for p in pts]
f = bmq.faces.new(vs)
r = bmesh.ops.extrude_face_region(bmq, geom=[f])
vv = [e for e in r['geom'] if isinstance(e, bmesh.types.BMVert)]
bmesh.ops.translate(bmq, vec=(0, 0, 0.0045), verts=vv)
bmesh.ops.recalc_face_normals(bmq, faces=bmq.faces[:])
me = bpy.data.meshes.new('TearBarMesh'); bmq.to_mesh(me); bmq.free()
tb = bpy.data.objects.new('TearBlade', me); bpy.context.collection.objects.link(tb)
tb.data.materials.append(M['brass'])
bpy.context.view_layer.objects.active = tb
# backing brass rail
box('TearRail', (0.176, 0.004, 0.006), (0, sy - 0.0015, 0.1455), M['brass'], 0.0008, 2)
# feed button + LED + brass badge on lid top-right behind slot
btn = cyl('Btn_Feed', 0.013, 0.005, (0.095, 0.01, 0.1475), M['cream'], 0.0015, 3)
btn2 = cyl('Btn_Power', 0.013, 0.005, (0.065, 0.01, 0.1475), M['cream'], 0.0015, 3)
cyl('LED', 0.0045, 0.003, (0.095, 0.045, 0.1485), M['led'], 0.0008, 2, v=24)
box('Badge', (0.04, 0.002, 0.009), (-0.07, -D/2 + 0.001, 0.07), M['brass'], 0.0007, 2)
# front groove line between body and lid
# feet
for sx in (-1, 1):
    for sy2 in (-1, 1):
        cyl('Foot', 0.01, 0.003, (sx*0.1, sy2*0.07, 0.0015), M['rubber'], 0.0006, 2, v=24)
# fix: seam sticks out; it's inside bevel area, keep within bounds
bpy.ops.object.empty_add(type='PLAIN_AXES', location=(0, sy, 0.1495))
e = bpy.context.active_object; e.name = 'Socket_Paper'; e.empty_display_size = 0.01

bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_yup=True, export_apply=True, export_materials='EXPORT')
