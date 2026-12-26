import bpy, bmesh, math, random, struct, json, sys
from mathutils import Vector
def hexc(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    f=lambda v: ((v+0.055)/1.055)**2.4 if v>0.04045 else v/12.92
    return (f(c[0]),f(c[1]),f(c[2]),1)
_m={}
def mat(name,col,rough,metal=0.0,emis=None,es=0.0):
    if name in _m: return _m[name]
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=hexc(col); b.inputs["Roughness"].default_value=rough; b.inputs["Metallic"].default_value=metal
    if emis: b.inputs["Emission Color"].default_value=hexc(emis); b.inputs["Emission Strength"].default_value=es
    _m[name]=m; return m
def fin(o,m,bevel=None,seg=3,smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    bpy.context.view_layer.objects.active=o
    for x in bpy.context.selected_objects: x.select_set(False)
    o.select_set(True)
    if bevel:
        md=o.modifiers.new("Bevel","BEVEL"); md.width=bevel; md.segments=seg; md.limit_method='ANGLE'
    if smooth: bpy.ops.object.shade_smooth()
    return o
def sph(name,loc,sc,m,r=1.0,rot=(0,0,0),seg=32,rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,segments=seg,ring_count=rings,location=loc,rotation=rot)
    o=bpy.context.object; o.name=name; o.scale=sc; return fin(o,m)
def box(name,loc,dim,m,bevel=0.003,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot)
    o=bpy.context.object; o.name=name; o.scale=dim; bpy.ops.object.transform_apply(scale=True)
    return fin(o,m,bevel,3)
def cyl(name,loc,r,h,m,bevel=0.002,v=48):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=h,vertices=v,location=loc)
    o=bpy.context.object; o.name=name; return fin(o,m,bevel,3)
def fit_export(out,target):
    objs=[o for o in bpy.context.scene.objects if o.type in('MESH','CURVE')]
    for o in objs:
        if o.type=='CURVE':
            bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
            bpy.ops.object.convert(target='MESH')
    objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True); bpy.context.view_layer.objects.active=o
        bpy.ops.object.convert(target='MESH')  # apply modifiers
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices]
    mn=[min(p[i] for p in pts) for i in range(3)]; mx=[max(p[i] for p in pts) for i in range(3)]
    # blender (x,y,z)->gltf (X,Z,-Y) ; target=(W,H,D)
    sx=target[0]/(mx[0]-mn[0]); sy=target[2]/(mx[1]-mn[1]); sz=target[1]/(mx[2]-mn[2])
    cx=(mx[0]+mn[0])/2; cy=(mx[1]+mn[1])/2
    for o in objs:
        for v in o.data.vertices:
            v.co.x=(v.co.x-cx)*sx; v.co.y=(v.co.y-cy)*sy; v.co.z=(v.co.z-mn[2])*sz
        o.data.update()
    bpy.ops.export_scene.gltf(filepath=out,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

clear()
OUT='/home/dianrobot/pkson/unruly_words/assets/models/cat_figurine.glb'
cream=mat('CeramicCream','#F4EBDA',0.26)
orange=mat('CeramicOrange','#D9843B',0.27)
gray=mat('CeramicGray','#4A4D55',0.27)
pink=mat('GlazePink','#D98B8B',0.28)
dark=mat('GlazeDark','#101E2E',0.12)
teal=mat('CeladonTeal','#6FA39A',0.25)
water=mat('Water','#A9D5D8',0.05)
# body
sph('Cat_Body',(-0.02,0,0.045),(0.042,0.036,0.05),cream)
sph('Cat_Haunch_L',(-0.055,-0.004,0.022),(0.02,0.03,0.022),cream)
sph('Cat_Haunch_R',(0.015,-0.004,0.022),(0.02,0.03,0.022),cream)
sph('Cat_Chest',(-0.02,-0.02,0.05),(0.026,0.02,0.036),cream)
sph('Cat_Paw_L',(-0.034,-0.036,0.009),(0.011,0.016,0.009),cream)
sph('Cat_Paw_R',(-0.006,-0.036,0.009),(0.011,0.016,0.009),cream)
sph('Cat_Head',(-0.02,-0.01,0.1),(0.034,0.029,0.028),cream)
# ears
for s,n in((-1,'L'),(1,'R')):
    bpy.ops.mesh.primitive_cone_add(vertices=24,radius1=0.013,radius2=0.002,depth=0.02,location=(-0.02+s*0.02,-0.008,0.126),rotation=(0,s*0.3,0))
    e=bpy.context.object; e.name='Cat_Ear_'+n; e.scale=(1,0.55,1); fin(e,cream if s<0 else orange,0.002,3)
# tail curve
cu=bpy.data.curves.new('tail','CURVE'); cu.dimensions='3D'; cu.bevel_depth=0.007; cu.bevel_resolution=6; cu.use_fill_caps=True
sp=cu.splines.new('BEZIER'); pts=[(0.012,0.012,0.012),(0.04,0.03,0.012),(0.046,0.045,0.03),(0.03,0.055,0.055),(0.015,0.048,0.062)]
sp.bezier_points.add(len(pts)-1)
for p,c in zip(sp.bezier_points,pts): p.co=c; p.handle_left_type=p.handle_right_type='AUTO'
t=bpy.data.objects.new('Cat_Tail',cu); bpy.context.collection.objects.link(t)
bpy.context.view_layer.objects.active=t; t.select_set(True); bpy.ops.object.convert(target='MESH'); t=bpy.context.object
fin(t,cream)
sph('Cat_TailTip',(0.015,0.048,0.062),(0.0085,0.0085,0.0085),gray)
# patches (flattened ellipsoids slightly embedded)
sph('Patch_BackOrange',(-0.035,0.014,0.06),(0.024,0.014,0.028),orange,rot=(0,0,0.4))
sph('Patch_FlankGray',(0.004,0.0,0.05),(0.012,0.028,0.03),gray)
sph('Patch_HeadOrange',(-0.034,-0.012,0.112),(0.017,0.02,0.016),orange)
sph('Patch_EarGray',(-0.003,-0.006,0.112),(0.013,0.018,0.014),gray)
sph('Patch_HaunchGray',(-0.058,-0.004,0.026),(0.0135,0.022,0.016),gray)
# face
for s,n in((-1,'L'),(1,'R')):
    sph('Cat_Eye_'+n,(-0.02+s*0.013,-0.036,0.103),(0.0035,0.0022,0.0048),dark)
sph('Cat_Nose',(-0.02,-0.0385,0.096),(0.0045,0.003,0.003),pink)
# saucer
cyl('Saucer_Base',(0.05,-0.035,0.004),0.027,0.008,teal,0.0025)
bpy.ops.mesh.primitive_cone_add(vertices=48,radius1=0.027,radius2=0.034,depth=0.01,location=(0.05,-0.035,0.011)); o=bpy.context.object; o.name='Saucer_Bowl'; fin(o,teal,0.0015,3)
cyl('Saucer_Water',(0.05,-0.035,0.0145),0.0285,0.0012,water,0.0004)
fit_export(OUT,(0.15,0.15,0.15))

import struct,json
d=open(OUT,'rb').read(); assert d[:4]==b'glTF'
n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n])
bn=[];import itertools
acc=j['accessors']
mn=[9,9,9];mx=[-9,-9,-9]
def walk(ni,M):
    nd=j['nodes'][ni]
    import mathutils
    T=mathutils.Matrix.Translation(nd.get('translation',[0,0,0]))
    R=mathutils.Quaternion((nd['rotation'][3],*nd['rotation'][:3])).to_matrix().to_4x4() if 'rotation' in nd else mathutils.Matrix.Identity(4)
    S=mathutils.Matrix.Diagonal((*nd.get('scale',[1,1,1]),1))
    M=M@T@R@S
    if 'mesh' in nd:
        for p in j['meshes'][nd['mesh']]['primitives']:
            a=acc[p['attributes']['POSITION']]
            for cx in itertools.product((a['min'][0],a['max'][0]),(a['min'][1],a['max'][1]),(a['min'][2],a['max'][2])):
                w=M@mathutils.Vector((*cx,1))
                for k in range(3): mn[k]=min(mn[k],w[k]); mx[k]=max(mx[k],w[k])
    for c in nd.get('children',[]): walk(c,M)
import mathutils
for r in j['scenes'][0]['nodes']: walk(r,mathutils.Matrix.Identity(4))
print('SIZE_KB',len(d)/1024,'AABB',[round(mx[k]-mn[k],4) for k in range(3)],'minY',round(mn[1],5),'maxY',round(mx[1],4),'cx,cz',round((mx[0]+mn[0])/2,4),round((mx[2]+mn[2])/2,4))
print('NODES',[n.get('name') for n in j['nodes']])
