
import bpy, bmesh, os, math
ROOT="/home/dianrobot/pkson/unruly_words"
PBR=ROOT+"/assets/textures/pbr/wood_table_001/wood_table_001_"
def hexc(h):
    h=h.lstrip("#"); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    lin=lambda v: v/12.92 if v<=0.04045 else ((v+0.055)/1.055)**2.4
    return tuple(lin(v) for v in c)+(1,)
def mat(name,color,rough,metal=0.0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=hexc(color); b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
    return m
def wood_mat(name):
    m=bpy.data.materials.new(name); m.use_nodes=True
    nt=m.node_tree; b=nt.nodes["Principled BSDF"]
    def img(s,nc):
        n=nt.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(PBR+s+"_1k.jpg")
        if nc: n.image.colorspace_settings.name="Non-Color"
        return n
    d=img("diffuse",False); r=img("rough",True); nr=img("nor_gl",True)
    mix=nt.nodes.new("ShaderNodeMix"); mix.data_type="RGBA"; mix.blend_type="MULTIPLY"
    mix.inputs[0].default_value=0.55; mix.inputs[7].default_value=hexc("#4E3828")
    nt.links.new(d.outputs["Color"],mix.inputs[6]); nt.links.new(mix.outputs[2],b.inputs["Base Color"])
    nt.links.new(r.outputs["Color"],b.inputs["Roughness"])
    nm=nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(nr.outputs["Color"],nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"],b.inputs["Normal"])
    return m
def box(name,sx,sy,sz,loc,m,bev=0.003,seg=3):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object; o.name=name
    o.scale=(sx,sy,sz); bpy.ops.object.transform_apply(scale=True)
    bv=o.modifiers.new("b","BEVEL"); bv.width=bev; bv.segments=seg; bv.limit_method="ANGLE"
    bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth()
    wn=o.modifiers.new("w","WEIGHTED_NORMAL"); wn.keep_sharp=True; bpy.ops.object.modifier_apply(modifier="w")
    o.data.materials.append(m); return o
def export(out):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out,export_format="GLB",export_yup=True,export_apply=True,export_materials="EXPORT")
bpy.ops.wm.read_factory_settings(use_empty=True)

OUT=ROOT+"/assets/models/sentence_rail.glb"
W,D,H=1.36,0.16,0.05
wood=wood_mat("Walnut"); brass=mat("BrassBrushed","#C69C53",0.28,0.9)
base=box("Rail_Base",W-0.004,D-0.004,0.044,(0,0,0.022),wood,0.003)
# groove
g=box("g",1.30,0.052,0.03,(0,0,0.044),wood,0.002,2)
bm=base.modifiers.new("d","BOOLEAN"); bm.operation="DIFFERENCE"; bm.object=g; bm.solver="EXACT"
bpy.context.view_layer.objects.active=base; bpy.ops.object.modifier_apply(modifier="d")
bpy.data.objects.remove(g)
# groove floor slightly darker inset felt-like strip is skipped; brass trim
t=0.012
box("Rail_Brass_Front",W,t,H,(0,-(D-t)/2,H/2),brass,0.002)
box("Rail_Brass_Back",W,t,H,(0,(D-t)/2,H/2),brass,0.002)
box("Rail_Brass_EndL",t,D-2*t+0.004,H,(-(W-t)/2,0,H/2),brass,0.002)
box("Rail_Brass_EndR",t,D-2*t+0.004,H,((W-t)/2,0,H/2),brass,0.002)
export(OUT)
