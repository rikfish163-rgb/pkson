import bpy
from mathutils import Vector
SRC='/home/dianrobot/pkson/assets/models/desk_lamp_arm_01/desk_lamp_arm_01_1k.gltf'
OUT='/home/dianrobot/pkson/unruly_words/assets/models/lamp.glb'
H=0.56; MAXD=0.36
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes=[o for o in bpy.data.objects if o.type=='MESH']
def bounds(objs):
    bpy.context.view_layer.update()
    c=[o.matrix_world@Vector(v) for o in objs for v in o.bound_box]
    return [min(v[i] for v in c) for i in range(3)],[max(v[i] for v in c) for i in range(3)]
bpy.ops.object.select_all(action='DESELECT')
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active=meshes[0]
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
lo,hi=bounds(meshes)
s=H/(hi[2]-lo[2])
sy=min(1.0,MAXD/((hi[1]-lo[1])*s))
for o in meshes: o.scale=(s,s*sy,s)
bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
lo,hi=bounds(meshes)
off=Vector(((lo[0]+hi[0])/-2,(lo[1]+hi[1])/-2,-lo[2]))
for o in meshes: o.location+=off
bpy.ops.object.transform_apply(location=True,rotation=False,scale=False)
for o in meshes:
    for p in o.data.polygons: p.use_smooth=True
# bulb inside shade: centre of the original light-element mesh bbox
body=meshes[0]
lm=[m for m in body.data.materials if m and m.name.endswith('_light')]
idx=[i for i,m in enumerate(body.data.materials) if m and m.name.endswith('_light')][0]
pts=[body.matrix_world@body.data.vertices[v].co for p in body.data.polygons if p.material_index==idx for v in p.vertices]
ctr=sum(pts,Vector())/len(pts)
r=0.022
bpy.ops.mesh.primitive_uv_sphere_add(radius=r,segments=32,ring_count=16,location=ctr)
bulb=bpy.context.object; bulb.name='Bulb'
bpy.ops.object.shade_smooth()
m=bpy.data.materials.new('BulbWarm'); m.use_nodes=True
b=m.node_tree.nodes['Principled BSDF']
b.inputs['Base Color'].default_value=(1,0.78,0.45,1)
b.inputs['Roughness'].default_value=0.08
b.inputs['Emission Color'].default_value=(1,0.62,0.25,1)
b.inputs['Emission Strength'].default_value=6.0
bulb.data.materials.append(m)
bpy.ops.object.empty_add(type='PLAIN_AXES',location=ctr)
sock=bpy.context.object; sock.name='Socket_Bulb'; sock.parent=bulb
sock.matrix_parent_inverse=bulb.matrix_world.inverted()
bpy.ops.file.pack_all()
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
print('OK',bounds(meshes+[bulb]))
