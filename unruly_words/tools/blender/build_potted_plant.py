import bpy, bmesh, math
from mathutils import Vector
SRC='/home/dianrobot/pkson/assets/models/potted_plant_02/potted_plant_02_1k.gltf'
OUT='/home/dianrobot/pkson/unruly_words/assets/models/potted_plant.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
def bb():
    pts=[v.co.copy() for o in meshes for v in o.data.vertices]
    return [(min(p[i] for p in pts),max(p[i] for p in pts)) for i in range(3)]
for o in meshes:
    o.data.transform(o.matrix_world); o.parent=None; o.matrix_world=__import__('mathutils').Matrix.Identity(4)
b=bb()
sh=0.26/(b[0][1]-b[0][0]); sz=0.34/(b[2][1]-b[2][0])
cx=(b[0][0]+b[0][1])/2; cy=(b[1][0]+b[1][1])/2
for o in meshes:
    o.data.transform(__import__('mathutils').Matrix.Translation((-cx,-cy,-b[2][0])))
    o.data.transform(__import__('mathutils').Matrix.Diagonal((sh,sh,sz,1)))
    o.location=(0,0,0);o.rotation_euler=(0,0,0);o.scale=(1,1,1)
    for p in o.data.polygons: p.use_smooth=True
# remove import empties
for o in list(bpy.context.scene.objects):
    if o.type!='MESH': bpy.data.objects.remove(o)
dirt=[o for o in meshes if 'dirt' in o.name][0]
dz=max(v.co.z for v in dirt.data.vertices)
dcx=sum(v.co.x for v in dirt.data.vertices)/len(dirt.data.vertices)
dcy=sum(v.co.y for v in dirt.data.vertices)/len(dirt.data.vertices)
# sprout
mat=bpy.data.materials.new('Mat_Sprout');mat.use_nodes=True
p=mat.node_tree.nodes['Principled BSDF']
p.inputs['Base Color'].default_value=(0.29,0.62,0.16,1);p.inputs['Roughness'].default_value=0.55
bm=bmesh.new()
bmesh.ops.create_cone(bm,cap_ends=True,segments=10,radius1=0.0028,radius2=0.002,depth=0.03,matrix=__import__('mathutils').Matrix.Translation((0,0,0.015)))
for sgn in (-1,1):
    r=bmesh.ops.create_uvsphere(bm,u_segments=12,v_segments=8,radius=0.01)
    M=(__import__('mathutils').Matrix.Translation((sgn*0.013,0,0.034))@__import__('mathutils').Matrix.Rotation(sgn*math.radians(-35),4,'Y')@__import__('mathutils').Matrix.Diagonal((1.5,0.7,0.22,1)))
    bmesh.ops.transform(bm,matrix=M,verts=r['verts'])
me=bpy.data.meshes.new('State_Sprout_New');bm.to_mesh(me);bm.free()
for q in me.polygons:q.use_smooth=True
sp=bpy.data.objects.new('State_Sprout_New',me);bpy.context.scene.collection.objects.link(sp)
sp.location=(dcx,dcy,dz-0.002);me.materials.append(mat)
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
