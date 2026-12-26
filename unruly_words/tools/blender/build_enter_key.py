import bpy, bmesh, math
from mathutils import Vector
def hexc(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(((x/12.92) if x<=0.04045 else ((x+0.055)/1.055)**2.4) for x in c)+(1,)
def mat(name,color,rough,metal=0.0,emit=None,es=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=hexc(color)
    b.inputs["Metallic"].default_value=metal
    b.inputs["Roughness"].default_value=rough
    if emit:
        b.inputs["Emission Color"].default_value=hexc(emit)
        b.inputs["Emission Strength"].default_value=es
    return m
def finish(o,m,bevel=0.003,seg=3):
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.context.view_layer.objects.active=o; o.select_set(True)
    md=o.modifiers.new("Bevel",'BEVEL'); md.width=bevel; md.segments=seg; md.limit_method='ANGLE'
    bpy.ops.object.modifier_apply(modifier="Bevel")
    bpy.ops.object.shade_smooth()
    wn=o.modifiers.new("WN",'WEIGHTED_NORMAL'); wn.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier="WN")
    o.select_set(False)
def box(name,size,loc):
    bpy.ops.mesh.primitive_cube_add(location=loc); o=bpy.context.object; o.name=name
    o.scale=size; bpy.ops.object.transform_apply(scale=True); return o
def cyl(name,r,h,loc,v=48):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=h,vertices=v,location=loc); o=bpy.context.object; o.name=name; return o
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def export(out):
    bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')

reset()
wal=mat("Walnut","#4E3828",0.50)
brass=mat("BrushedBrass","#C69C53",0.28,0.9)
coral=mat("CoralCap","#E8614B",0.35)
dark=mat("Charcoal","#2A2A2E",0.45)
root=bpy.data.objects.new("EnterKey",None); bpy.context.collection.objects.link(root)
base=bpy.data.objects.new("Base",None); bpy.context.collection.objects.link(base); base.parent=root
cap=bpy.data.objects.new("Cap",None); bpy.context.collection.objects.link(cap); cap.parent=root
bw=box("Base_Body",(0.12,0.11,0.0225),(0,0,0.0225)); finish(bw,wal,0.004,3)
tr=box("Base_BrassTrim",(0.12,0.11,0.0035),(0,0,0.0485)); finish(tr,brass,0.0025,3)
sw=box("Switch_Stem",(0.03,0.03,0.011),(0,0,0.0585)); finish(sw,dark,0.002,2)
cb=box("Cap_Body",(0.113,0.103,0.0225),(0,0,0.0825)); finish(cb,coral,0.005,4)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.2,segments=96,ring_count=48,location=(0,0,0.105+0.2-0.0035))
sp=bpy.context.object
bpy.context.view_layer.objects.active=cb
bm=cb.modifiers.new("Dish",'BOOLEAN'); bm.operation='DIFFERENCE'; bm.object=sp; bm.solver='EXACT'
bpy.ops.object.modifier_apply(modifier="Dish")
bpy.data.objects.remove(sp)
bpy.ops.object.shade_smooth()
pts=[(0.045,0.03),(0.045,-0.005),(-0.02,-0.005),(-0.02,0.012),(-0.05,-0.014),(-0.02,-0.04),(-0.02,-0.022),(0.058,-0.022),(0.058,0.03)]
pts=[(x*0.9,y*0.9) for x,y in pts]
me=bpy.data.meshes.new("Arrow"); ar=bpy.data.objects.new("Arrow",me); bpy.context.collection.objects.link(ar)
bmm=bmesh.new(); vs=[bmm.verts.new((x,y,0.0925)) for x,y in pts]
f=bmm.faces.new(vs); r=bmesh.ops.extrude_face_region(bmm,geom=[f])
vv=[e for e in r['geom'] if isinstance(e,bmesh.types.BMVert)]
bmesh.ops.translate(bmm,vec=(0,0,0.0125),verts=vv)
bmesh.ops.recalc_face_normals(bmm,faces=bmm.faces[:]); bmm.to_mesh(me); bmm.free()
bpy.context.view_layer.objects.active=ar; ar.select_set(True)
finish(ar,coral,0.0012,2)
for o in (bw,tr,sw): o.parent=base
for o in (cb,ar): o.parent=cap
export("/home/dianrobot/pkson/unruly_words/assets/models/enter_key.glb")
