import bpy, bmesh, math, random
from mathutils import Vector
OUT='/home/dianrobot/pkson/unruly_words/assets/models/noodle_bowl.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
def hexc(h):
    h=h.lstrip('#'); return tuple(pow(int(h[i:i+2],16)/255,2.2) for i in (0,2,4))+(1,)
def mat(name,col,rough,metal=0.0,alpha=1.0):
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=hexc(col) if isinstance(col,str) else col
    b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if alpha<1: b.inputs['Alpha'].default_value=alpha; m.blend_method='BLEND' if hasattr(m,'blend_method') else None
    return m
GLAZE=mat('glaze_stoneware','#D9CBB0',0.28); RIM=mat('glaze_rim','#4E3828',0.30)
WOOD=mat('chopstick_wood','#4E3828',0.50)
BROTH_C=mat('broth_cold','#B9A27A',0.12); BROTH_H=mat('broth_hot','#9A5A28',0.10)
NOOD=mat('noodle','#E9D79E',0.45); WHITE=mat('egg_white','#F7F1E5',0.35); YOLK=mat('egg_yolk','#E39A1C',0.20)
GREEN=mat('scallion','#5E8A3A',0.55); WATER=mat('clean_water','#CFE3EA',0.08,alpha=0.45)
def collect(o): bpy.context.collection.objects.link(o) if o.name not in bpy.context.collection.objects else None
def finish(o,m,bevel=0.0,segs=3):
    o.data.materials.append(m)
    bpy.context.view_layer.objects.active=o; o.select_set(True)
    if bevel:
        b=o.modifiers.new('Bevel','BEVEL'); b.width=bevel; b.segments=segs; b.limit_method='ANGLE'; b.angle_limit=math.radians(35)
    bpy.ops.object.shade_smooth()
    o.modifiers.new('WN','WEIGHTED_NORMAL').keep_sharp=True
    o.select_set(False); return o
def lathe(name,prof,n=64):
    me=bpy.data.meshes.new(name); bm=bmesh.new()
    vs=[bm.verts.new((r,0,z)) for r,z in prof]
    es=[bm.edges.new((vs[i],vs[i+1])) for i in range(len(vs)-1)]
    bmesh.ops.spin(bm,geom=vs+es,cent=(0,0,0),axis=(0,0,1),angle=math.tau,steps=n,use_duplicate=False)
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return o
def bowl(name,s=1.0,x=0,y=0):
    prof=[(0,0.009),(0.030,0.009),(0.052,0.016),(0.068,0.034),(0.078,0.058),(0.083,0.078),(0.0845,0.0915),
          (0.0905,0.0915),(0.0905,0.088),(0.089,0.072),(0.083,0.050),(0.070,0.028),(0.050,0.011),(0.040,0.004),(0.0375,0.0),(0,0)]
    prof=[(r*s*0.9945,z*s) for r,z in prof]
    o=lathe(name,prof); o.location=(x,y,0); return finish(o,GLAZE,0.0025,3)
def empty(name,parent=None):
    e=bpy.data.objects.new(name,None); bpy.context.collection.objects.link(e); e.parent=parent; return e
root=empty('noodle_bowl')
b=bowl('bowl'); b.parent=root
# chopsticks across rim (chord offset z), length 0.17, rim top z=0.0915
for i,(yy,ang) in enumerate([(0.014,0.0),(0.026,0.0)]):
    L=0.168
    bpy.ops.mesh.primitive_cone_add(vertices=16,radius1=0.0035,radius2=0.0022,depth=L,location=(0,yy,0.0915+0.0035))
    c=bpy.context.object; c.name=f'chopstick_{i+1}'; c.rotation_euler[1]=math.pi/2
    c.parent=root; finish(c,WOOD,0.0006,2)
def disc(name,r,z,m,parent,h=0.002):
    o=lathe(name,[(0,z),(r,z),(r,z+h)] if False else [(0,z+h),(r,z+h),(r,z)],48)
    o.parent=parent; return finish(o,m)
# --- states
cold=empty('State_cold',root); disc('broth_cold',0.0795,0.062,BROTH_C,cold)
hot=empty('State_hot_eggs',root); disc('broth_hot',0.0795,0.066,BROTH_H,hot)
random.seed(7)
for k in range(3):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.034-0.009*k,minor_radius=0.0045,major_segments=40,minor_segments=10,location=(-0.012,0,0.070+0.004*k))
    t=bpy.context.object; t.name=f'noodle_coil_{k}'; t.scale=(1,0.9,0.85); t.parent=hot; finish(t,NOOD)
for k in range(10):
    a=random.random()*6.28; rr=random.random()*0.032
    bpy.ops.mesh.primitive_torus_add(major_radius=0.012,minor_radius=0.0028,major_segments=18,minor_segments=8,location=(-0.012+rr*math.cos(a),rr*math.sin(a),0.0755),rotation=(random.random(),random.random(),random.random()*6))
    t=bpy.context.object; t.name=f'noodle_strand_{k}'; t.parent=hot; finish(t,NOOD)
for k,(ex,ey) in enumerate([(0.040,-0.022),(0.044,0.030)]):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=16,radius=0.025,location=(ex,ey,0.0685)); w=bpy.context.object
    w.name=f'egg_white_{k+1}'; w.scale=(1,1,0.28); w.parent=hot; finish(w,WHITE)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=0.0105,location=(ex,ey,0.0725)); y=bpy.context.object
    y.name=f'egg_yolk_{k+1}'; y.scale=(1,1,0.8); y.parent=hot; finish(y,YOLK)
for k in range(14):
    a=random.random()*6.28; rr=0.02+random.random()*0.05
    bpy.ops.mesh.primitive_cylinder_add(vertices=8,radius=0.0022,depth=0.007,location=(rr*math.cos(a),rr*math.sin(a),0.0715),rotation=(1.5708,0,random.random()*6))
    g=bpy.context.object; g.name=f'scallion_{k}'; g.parent=hot; finish(g,GREEN,0.0004,2)
clean=empty('State_clean_water',root); disc('water_surface',0.0805,0.052,WATER,clean,0.0015)
twin=empty('State_twin_bowls',root)
for nm,xx in (('twin_a',-0.043),('twin_b',0.043)):
    t=bowl(nm,0.5,xx,0); t.parent=twin; t.location.z=0
    disc(nm+'_broth',0.0795*0.5,0.062*0.5,BROTH_C,twin).location.x=xx
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
