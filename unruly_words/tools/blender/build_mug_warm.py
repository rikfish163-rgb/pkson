import bpy, math, mathutils
SRC='/home/dianrobot/pkson/assets/models/tea_set_01/tea_set_01_1k.gltf'
OUT='/home/dianrobot/pkson/unruly_words/assets/models/mug_warm.glb'
T=(0.24,0.12,0.18)  # glTF X,Y,Z ; Blender X,Z,-Y -> Blender (X, depth Y, height Z)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
keep={'tea_set_01_cup_small_01','tea_set_01_saucer_circular_03'}
for o in list(bpy.data.objects):
    if o.name not in keep: bpy.data.objects.remove(o)
cup=bpy.data.objects['tea_set_01_cup_small_01']; sau=bpy.data.objects['tea_set_01_saucer_circular_03']
def bbox(o):
    return [o.matrix_world@mathutils.Vector(c) for c in o.bound_box]
def rng(objs):
    pts=[p for o in objs for p in bbox(o)]
    mn=mathutils.Vector([min(p[i] for p in pts) for i in range(3)]); mx=mathutils.Vector([max(p[i] for p in pts) for i in range(3)])
    return mn,mx
# saucer to origin, cup rotated so handle lies along X, seated on saucer
bpy.context.view_layer.update()
mn,mx=rng([sau]); sau.location-=mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z)); bpy.context.view_layer.update()
cup.rotation_euler[2]=math.radians(-90)
bpy.ops.object.select_all(action='DESELECT'); cup.select_set(True); bpy.context.view_layer.objects.active=cup
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
bpy.context.view_layer.update()
mn,mx=rng([cup]); cup.location-=mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z-0.005)); bpy.context.view_layer.update()
mn,mx=rng([cup,sau]); 
# fit to target: Blender dims (X, Y=depth, Z=height)
for o in (cup,sau):
    o.location-=mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
bpy.context.view_layer.update()
mn,mx=rng([cup,sau]); d=mx-mn
s=mathutils.Vector((T[0]/d.x,T[2]/d.y,T[1]/d.z))
print("PRE",tuple(d),"SCALE",tuple(s))
root=bpy.data.objects.new('mug_warm',None); bpy.context.collection.objects.link(root)
for o in (cup,sau):
    o.parent=None
    o.location=mathutils.Vector((o.location.x*s.x,o.location.y*s.y,o.location.z*s.z))
    o.scale=(o.scale.x*s.x,o.scale.y*s.y,o.scale.z*s.z)
    if o.rotation_euler[2]!=0:
        # non-uniform scale after rotation: bake via applying rotation first
        pass
bpy.context.view_layer.update()
# re-ground precisely
mn,mx=rng([cup,sau])
for o in (cup,sau): o.location-=mathutils.Vector(((mn.x+mx.x)/2,(mn.y+mx.y)/2,mn.z))
bpy.context.view_layer.update()
for o in (cup,sau):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    # bevel-free shading: smooth + weighted normal
    bpy.ops.object.shade_smooth()
    o.modifiers.new('WN','WEIGHTED_NORMAL').keep_sharp=True
    o.parent=root
# warm matte ceramic
for m in bpy.data.materials:
    n=m.node_tree.nodes; b=n.get('Principled BSDF')
    if b:
        for l in list(m.node_tree.links):
            if l.to_socket==b.inputs['Roughness'] or l.to_socket==b.inputs['Metallic']: m.node_tree.links.remove(l)
        b.inputs['Roughness'].default_value=0.28; b.inputs['Metallic'].default_value=0.0
        # tint warm
        mix=n.new('ShaderNodeMix'); mix.data_type='RGBA'; mix.blend_type='MULTIPLY'; mix.inputs[0].default_value=0.35
        mix.inputs[7].default_value=(1.0,0.93,0.80,1)
        src=[l for l in m.node_tree.links if l.to_socket==b.inputs['Base Color']]
        if src:
            fs=src[0].from_socket; m.node_tree.links.remove(src[0])
            m.node_tree.links.new(fs,mix.inputs[6]); m.node_tree.links.new(mix.outputs[2],b.inputs['Base Color'])
        m.use_backface_culling=False
bpy.ops.export_scene.gltf(filepath=OUT,export_format='GLB',export_yup=True,export_apply=True,export_materials='EXPORT')
