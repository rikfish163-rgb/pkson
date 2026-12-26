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
OUT='/home/dianrobot/pkson/unruly_words/assets/models/strawberry_box.glb'
random.seed(7)
kraft=mat('KraftPaper','#B58B5A',0.88)
kraftIn=mat('KraftInner','#A57C4E',0.9)
liner=mat('LinerPaper','#F7F1E5',0.9)
red=mat('BerryRed','#C4232E',0.38)
seed=mat('BerrySeed','#E8C66A',0.5)
leaf=mat('CalyxGreen','#4F8A3B',0.5)
W,D,H,T=0.15,0.11,0.07,0.0025
box('Box_Floor',(0,0,0.0015),(W,D,0.003),kraft,0.0012)
box('Box_Wall_F',(0,-D/2,H/2),(W,T,H),kraft,0.0012)
box('Box_Wall_B',(0,D/2,H/2),(W,T,H),kraft,0.0012)
box('Box_Wall_L',(-W/2,0,H/2),(T,D,H),kraft,0.0012)
box('Box_Wall_R',(W/2,0,H/2),(T,D,H),kraft,0.0012)
# folded flaps (outward, drooping)
fl=0.017; a=0.5
box('Flap_F',(0,-D/2-fl/2*math.cos(a),H-fl/2*math.sin(a)+0.002),(W+0.002,fl,T),kraft,0.001,rot=(-a,0,0))
box('Flap_B',(0,D/2+fl/2*math.cos(a),H-fl/2*math.sin(a)+0.002),(W+0.002,fl,T),kraft,0.001,rot=(a,0,0))
box('Flap_L',(-W/2-fl/2*math.cos(a),0,H-fl/2*math.sin(a)+0.002),(fl,D+0.002,T),kraft,0.001,rot=(0,a,0))
box('Flap_R',(W/2+fl/2*math.cos(a),0,H-fl/2*math.sin(a)+0.002),(fl,D+0.002,T),kraft,0.001,rot=(0,-a,0))
# liner
box('Liner_Floor',(0,0,0.0045),(W-0.006,D-0.006,0.002),liner,0.0006)
box('Liner_Wall_F',(0,-D/2+T,0.027),(W-0.006,0.0012,0.054),liner,0.0005)
box('Liner_Wall_B',(0,D/2-T,0.027),(W-0.006,0.0012,0.054),liner,0.0005)
box('Liner_Wall_L',(-W/2+T,0,0.027),(0.0012,D-0.006,0.054),liner,0.0005)
box('Liner_Wall_R',(W/2-T,0,0.027),(0.0012,D-0.006,0.054),liner,0.0005)
def berry(i,cx,cy,rot):
    R=0.0205; Hh=0.05
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1,segments=40,ring_count=24,location=(0,0,0))
    b=bpy.context.object; b.name='Berry_%d'%i
    ph=[random.uniform(0,6.28) for _ in range(3)]
    for v in b.data.vertices:
        x,y,z=v.co; t=(z+1)/2  # 0 tip .. 1 top
        r=R*(0.35+0.75*math.sin(min(1,t*1.15)*math.pi*0.5+0.0)**1.3) if t<0.93 else R*(0.35+0.75)*(1-(t-0.93)*1.5)
        r*=1+0.06*math.sin(ph[0]+x*40)*0.5+0.05*math.cos(ph[1]+y*30)*0.5
        sh=1+0.07*math.sin(math.atan2(y,x)*2+ph[2])
        v.co=(x*r*sh*1.0+0.0035*(1-t),y*r*0.94,(z)*Hh/2)
    # dimple on top
    for v in b.data.vertices:
        if v.co.z>Hh/2*0.93: v.co.z-=0.0035*(1-math.hypot(v.co.x,v.co.y)/R)
    b.data.update(); fin(b,red)
    # seeds
    seeds=[]
    for _ in range(46):
        th=random.uniform(0,6.283); t=random.uniform(0.08,0.8); z=(t*2-1)*Hh/2
        tt=(z/(Hh/2)+1)/2
        r=R*(0.35+0.75*math.sin(min(1,tt*1.15)*math.pi*0.5)**1.3)+0.0004
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1,location=(r*math.cos(th)+0.0035*(1-tt),r*0.94*math.sin(th),z),rotation=(0,0,th))
        s=bpy.context.object; s.scale=(0.0011,0.0011,0.0021); s.rotation_euler=(0.4*math.sin(th),0.4,th); seeds.append(s)
    bpy.ops.object.select_all(action='DESELECT')
    for s in seeds: s.select_set(True)
    bpy.context.view_layer.objects.active=seeds[0]; bpy.ops.object.join(); sd=bpy.context.object; sd.name='Berry_%d_Seeds'%i; fin(sd,seed)
    parts=[b,sd]
    # calyx
    top=Hh/2-0.0035
    for k in range(7):
        ang=k*6.283/7+random.uniform(-0.15,0.15)
        L=random.uniform(0.011,0.014)
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1,segments=16,ring_count=8,location=(math.cos(ang)*L*0.5,math.sin(ang)*L*0.5,top+0.0045-L*0.18))
        c=bpy.context.object; c.scale=(L/2,0.0036,0.0012); c.rotation_euler=(0,-0.28,ang)
        # rotate scale axes properly
        c.rotation_euler=(0,0,ang); c.rotation_euler=(0,0,ang)
        fin(c,leaf); parts.append(c)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0018,depth=0.011,vertices=16,location=(0,0,top+0.007)); st=bpy.context.object; fin(st,leaf,0.0004,2); parts.append(st)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.0062,segments=16,ring_count=8,location=(0,0,top+0.003)); cp=bpy.context.object; cp.scale=(1,1,0.45); fin(cp,leaf); parts.append(cp)
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active=b; bpy.ops.object.join(); b.name='Berry_%d'%i
    # join keeps one material slot per source; ensure materials list
    b.location=(cx,cy,0.0055+Hh/2); b.rotation_euler=(random.uniform(-0.08,0.08),random.uniform(-0.08,0.08),rot)
    bpy.ops.object.transform_apply(location=True,rotation=True)
i=0
for gy in (-0.0245,0.0245):
    for gx in (-0.043,0,0.043):
        berry(i,gx+random.uniform(-0.002,0.002),gy+random.uniform(-0.002,0.002),random.uniform(0,6.28)); i+=1
fit_export(OUT,(0.18,0.08,0.14))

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
