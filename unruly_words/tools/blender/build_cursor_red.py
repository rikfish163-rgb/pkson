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
red=mat("CinnabarLacquer","#DC4233",0.30)
brass=mat("BrushedBrass","#C69C53",0.28,0.9)
halo=mat("HaloGlow","#FF7A5C",0.20,0.0,"#FF5A3C",3.0)
root=bpy.data.objects.new("CursorRed",None); bpy.context.collection.objects.link(root)
t=box("Cap_Top",(0.024,0.018,0.0075),(0,0,0.1525)); finish(t,red,0.0035,3)
b=box("Cap_Bottom",(0.024,0.018,0.0075),(0,0,0.0075)); finish(b,red,0.0035,3)
s=cyl("Stem",0.0085,0.146,(0,0,0.08)); finish(s,red,0.0025,3)
k=cyl("BrassCollar",0.0125,0.022,(0,0,0.08),64); finish(k,brass,0.0025,3)
def torus(name,z):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.0145,minor_radius=0.0025,major_segments=64,minor_segments=16,location=(0,0,z))
    o=bpy.context.object; o.name=name; o.data.materials.append(halo); bpy.ops.object.shade_smooth(); return o
h1=torus("State_Halo1",0.045); h2=torus("State_Halo2",0.115)
for o in (t,b,s,k,h1,h2): o.parent=root
export("/home/dianrobot/pkson/unruly_words/assets/models/cursor_red.glb")
