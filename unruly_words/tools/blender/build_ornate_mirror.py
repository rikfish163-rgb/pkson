import bpy, bmesh, math
from mathutils import Vector, Matrix
SRC='/home/dianrobot/pkson/assets/models/ornate_mirror_01/ornate_mirror_01_1k.gltf'
OUT='/home/dianrobot/pkson/unruly_words/assets/models/ornate_mirror.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
fr=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
fr.parent=None
for o in list(bpy.context.scene.objects):
    if o.type!='MESH': bpy.data.objects.remove(o)
S=0.605; BASE=0.03
fr.data.transform(Matrix.Translation((0,0.0131,0.4110)))   # centre depth, bottom z=0
fr.data.transform(Matrix.Diagonal((S,S,S,1)))
fr.data.transform(Matrix.Translation((0,0,BASE)))
fr.location=(0,0,0);fr.rotation_euler=(0,0,0);fr.scale=(1,1,1)
fr.name='Mesh_MirrorFrame'
for q in fr.data.polygons:q.use_smooth=True
def mat(name,col,rough,metal=0.0):
    m=bpy.data.materials.new(name);m.use_nodes=True;p=m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value=col;p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m
def lin(h):
    c=[int(h[i:i+2],16)/255 for i in (1,3,5)];return tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)+(1,)
walnut=mat('Mat_Walnut',lin('#4E3828'),0.50)
brass=mat('Mat_Brass',lin('#C69C53'),0.28,0.90)
glass=mat('Mat_MirrorGlass',lin('#DDE6EA'),0.06,0.90)
def box(name,size,loc,m,bev=0.003):
    bm=bmesh.new();bmesh.ops.create_cube(bm,size=1)
    bmesh.ops.scale(bm,vec=size,verts=bm.verts)
    me=bpy.data.meshes.new(name);bm.to_mesh(me);bm.free();me.materials.append(m)
    o=bpy.data.objects.new(name,me);bpy.context.scene.collection.objects.link(o);o.location=loc
    b=o.modifiers.new('Bevel','BEVEL');b.width=bev;b.segments=3;b.limit_method='ANGLE'
    w=o.modifiers.new('WN','WEIGHTED_NORMAL');w.keep_sharp=True
    for q in me.polygons:q.use_smooth=True
    return o
box('Stand_Base',(0.34,0.14,BASE-0.004),(0,0,(BASE-0.004)/2),walnut,0.004)
box('Stand_BrassInlay',(0.30,0.006,0.002),(0,-0.062,BASE-0.004),brass,0.0008)
for s in(-1,1): box('Stand_Cheek_%s'%('L' if s<0 else 'R'),(0.016,0.05,0.07),(s*0.1,0,BASE-0.004+0.035-0.001),walnut,0.003)
box('Stand_Foot',(0.34,0.14,0.004),(0,0,0.002),brass,0.0015)
# glass: arched panel just in front of frame face (Blender -Y = glTF +Z)
W=0.205*S; zb=(-0.386+0.411)*S+BASE; R=W; zs=(0.303-R/S+0.411)*S+BASE
bm=bmesh.new();pts=[(-W,zb),(W,zb)]
n=24
for i in range(n+1):
    a=math.pi*i/n; pts.append((W*math.cos(a),zs+R*math.sin(a)))
vs=[bm.verts.new((x,0,z)) for x,z in pts]
uv_layer=bm.loops.layers.uv.new('UVMap')
min_x,max_x=-W,W
min_z,max_z=zb,zs+R
f=bm.faces.new(vs)
for loop in f.loops:
    co=loop.vert.co
    loop[uv_layer].uv=((co.x-min_x)/(max_x-min_x),(co.z-min_z)/(max_z-min_z))
me=bpy.data.meshes.new('Mesh_MirrorGlass');bm.to_mesh(me);bm.free();me.materials.append(glass)
for q in me.polygons:q.use_smooth=True
g=bpy.data.objects.new('Mesh_MirrorGlass',me);bpy.context.scene.collection.objects.link(g)
g.location=(0,-0.0079+0.0,0);
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
