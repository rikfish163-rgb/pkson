"""Build Wave 3 Prop: bamboo_clothes_pole_3d.glb

Classic Chinese forked bamboo balcony clothes-hanging pole (~0.34m scaled
desk miniature) with segmented bamboo nodes, hemp hanging cord at the base,
riveted brass ferrule collar, and curved Y-fork head with anti-slip tip caps.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/bamboo_clothes_pole_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/bamboo_clothes_pole_3d_preview.png

Run with:
  blender --background --python /home/dianrobot/pkson/tools/v10/blender/build_bamboo_clothes_pole_3d.py
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/bamboo_clothes_pole_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/bamboo_clothes_pole_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs():
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def set_smooth_shading(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_bevel(obj, width=0.0005, segments=2):
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = width
    bev.segments = segments
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(30.0)
    bev.harden_normals = False


def make_materials():
    mats = {}

    # 1. Warm Sun-Aged Bamboo Culm
    mat_bamboo = bpy.data.materials.new("Mat_AgedBamboo")
    mat_bamboo.use_nodes = True
    nt = mat_bamboo.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.42
    bsdf.inputs["Coat Weight"].default_value = 0.16
    bsdf.inputs["Coat Roughness"].default_value = 0.28

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1.8, 28.0, 28.0)

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 6.5
    noise.inputs["Detail"].default_value = 5.0
    noise.inputs["Roughness"].default_value = 0.6

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (0.42, 0.31, 0.14, 1.0)
    ramp.color_ramp.elements[1].position = 0.80
    ramp.color_ramp.elements[1].color = (0.64, 0.50, 0.25, 1.0)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.04
    bump.inputs["Distance"].default_value = 0.0005

    nt.links.new(tex_coord.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["bamboo"] = mat_bamboo

    # 2. Darker Toasted Bamboo Node Ring
    mat_node = bpy.data.materials.new("Mat_BambooNode")
    mat_node.use_nodes = True
    nt = mat_node.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.28, 0.19, 0.08, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.52
    bsdf.inputs["Coat Weight"].default_value = 0.10
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["node"] = mat_node

    # 3. Inner Bamboo Pith (pale warm cream-tan)
    mat_pith = bpy.data.materials.new("Mat_BambooPith")
    mat_pith.use_nodes = True
    nt = mat_pith.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.58, 0.48, 0.30, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["pith"] = mat_pith

    # 4. Aged Brushed Brass Ferrule & Rivets
    mat_brass = bpy.data.materials.new("Mat_AgedBrass")
    mat_brass.use_nodes = True
    nt = mat_brass.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.64, 0.50, 0.28, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.88
    bsdf.inputs["Roughness"].default_value = 0.34
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["brass"] = mat_brass

    # 5. Matte Aged Aluminum / Steel Y-Fork Tines
    mat_metal = bpy.data.materials.new("Mat_ForkMetal")
    mat_metal.use_nodes = True
    nt = mat_metal.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.62, 0.63, 0.64, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.85
    bsdf.inputs["Roughness"].default_value = 0.38
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["metal"] = mat_metal

    # 6. Warm Terracotta-Red Anti-Slip Dipped Tip Caps
    mat_cap = bpy.data.materials.new("Mat_TipCapVinyl")
    mat_cap.use_nodes = True
    nt = mat_cap.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.48, 0.17, 0.12, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.55
    bsdf.inputs["Coat Weight"].default_value = 0.12
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["cap"] = mat_cap

    # 7. Braided Hemp Hanging Cord
    mat_hemp = bpy.data.materials.new("Mat_HempCord")
    mat_hemp.use_nodes = True
    nt = mat_hemp.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.46, 0.38, 0.25, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    bsdf.inputs["Sheen Weight"].default_value = 0.12
    bsdf.inputs["Sheen Tint"].default_value = (0.55, 0.48, 0.35, 1.0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["hemp"] = mat_hemp

    return mats


def pole_centerline_z(x):
    """Subtle natural organic bow in the bamboo shaft."""
    return 0.0022 * math.sin((x + 0.15) / 0.28 * math.pi)


def create_bamboo_shaft(mat_bamboo, mat_node, mat_pith):
    """Create segmented bamboo pole from x=-0.16 to x=0.105 with 4 raised nodes."""
    bm = bmesh.new()
    n_theta = 24
    x_start = -0.160
    x_end = 0.105
    node_xs = [-0.120, -0.055, 0.012, 0.078]

    # Build dense axial stations so nodes have crisp raised ridge profiles
    xs = []
    n_base = 44
    for i in range(n_base):
        xs.append(x_start + (x_end - x_start) * (i / (n_base - 1)))
    for nx in node_xs:
        for dx in (-0.0035, -0.0012, 0.0, 0.0012, 0.0035):
            xs.append(nx + dx)
    xs = sorted(set(round(x, 5) for x in xs if x_start <= x <= x_end))

    rings = []
    for x in xs:
        t = (x - x_start) / (x_end - x_start)
        # Gentle natural taper from base (-X) to fork end (+X)
        r_base = 0.0092 - 0.0014 * t

        # Subtle internode waist + crisp raised bamboo node ridge
        node_bump = 0.0
        for nx in node_xs:
            d = abs(x - nx)
            if d < 0.004:
                node_bump += 0.0014 * math.exp(-(d / 0.0016) ** 2)
            elif d < 0.012:
                node_bump += 0.0003 * (1.0 - d / 0.012)

        r = r_base + node_bump
        zc = pole_centerline_z(x)

        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            y = r * math.cos(theta)
            z = zc + r * math.sin(theta)
            ring.append(bm.verts.new((x, y, z)))
        rings.append((x, ring))

    # Assign material slots: 0=bamboo, 1=node, 2=pith
    for ix in range(len(rings) - 1):
        x0, r0 = rings[ix]
        x1, r1 = rings[ix + 1]
        xm = 0.5 * (x0 + x1)
        is_node = any(abs(xm - nx) < 0.0018 for nx in node_xs)
        mat_idx = 1 if is_node else 0
        for it in range(n_theta):
            it_next = (it + 1) % n_theta
            f = bm.faces.new((r0[it], r0[it_next], r1[it_next], r1[it]))
            f.material_index = mat_idx

    # Recessed hollow bamboo pith end cap at x_start
    zc0 = pole_centerline_z(x_start)
    inner_r = 0.0056
    inner_ring = []
    for it in range(n_theta):
        theta = (2.0 * math.pi * it) / n_theta
        inner_ring.append(bm.verts.new((x_start + 0.001, inner_r * math.cos(theta), zc0 + inner_r * math.sin(theta))))
    recess_ring = []
    for it in range(n_theta):
        theta = (2.0 * math.pi * it) / n_theta
        recess_ring.append(bm.verts.new((x_start + 0.008, inner_r * 0.85 * math.cos(theta), zc0 + inner_r * 0.85 * math.sin(theta))))

    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        f_rim = bm.faces.new((rings[0][1][it_next], rings[0][1][it], inner_ring[it], inner_ring[it_next]))
        f_rim.material_index = 2
        f_wall = bm.faces.new((inner_ring[it_next], inner_ring[it], recess_ring[it], recess_ring[it_next]))
        f_wall.material_index = 2

    pith_center = bm.verts.new((x_start + 0.0085, 0.0, zc0))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        f_cap = bm.faces.new((pith_center, recess_ring[it], recess_ring[it_next]))
        f_cap.material_index = 2

    # Cap +X end inside ferrule
    end_center = bm.verts.new((x_end + 0.001, 0.0, pole_centerline_z(x_end)))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        f = bm.faces.new((rings[-1][1][it], rings[-1][1][it_next], end_center))
        f.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BambooShaftMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("BambooShaft", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bamboo)
    obj.data.materials.append(mat_node)
    obj.data.materials.append(mat_pith)
    set_smooth_shading(obj)
    return obj


def sweep_tube(name, points, radii, n_sides, mat, close_caps=True):
    bm = bmesh.new()
    rings = []
    n_pts = len(points)
    for i, p in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        up = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(up)) > 0.95:
            up = Vector((1.0, 0.0, 0.0))
        side = tangent.cross(up).normalized()
        binorm = side.cross(tangent).normalized()

        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        ring = []
        for k in range(n_sides):
            ang = (2.0 * math.pi * k) / n_sides
            offset = side * (r * math.cos(ang)) + binorm * (r * math.sin(ang))
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(n_sides):
            k_next = (k + 1) % n_sides
            bm.faces.new((r0[k], r0[k_next], r1[k_next], r1[k]))

    if close_caps:
        cap0 = bm.verts.new(points[0] - (points[1] - points[0]).normalized() * ((radii[0] if isinstance(radii, (list, tuple)) else radii) * 0.25))
        for k in range(n_sides):
            k_next = (k + 1) % n_sides
            bm.faces.new((cap0, rings[0][k_next], rings[0][k]))

        cap1 = bm.verts.new(points[-1] + (points[-1] - points[-2]).normalized() * ((radii[-1] if isinstance(radii, (list, tuple)) else radii) * 0.25))
        for k in range(n_sides):
            k_next = (k + 1) % n_sides
            bm.faces.new((rings[-1][k], rings[-1][k_next], cap1))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_shading(obj)
    return obj


def create_fork_head(mat_brass, mat_metal, mat_cap):
    """Create brass ferrule collar with rivets and classic Y-fork head with dipped caps."""
    objs = []
    x_join = 0.102
    z_join = pole_centerline_z(x_join)

    # Brass ferrule collar
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24,
        radius=0.0088,
        depth=0.022,
        location=(x_join + 0.006, 0.0, z_join),
        rotation=(0.0, math.radians(90), 0.0),
    )
    ferrule = bpy.context.active_object
    ferrule.name = "BrassFerrule"
    ferrule.data.materials.append(mat_brass)
    add_bevel(ferrule, width=0.0005, segments=2)
    set_smooth_shading(ferrule)
    objs.append(ferrule)

    # Two brass rivets on ferrule
    for idx, rx in enumerate((x_join + 0.001, x_join + 0.010)):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=12,
            radius=0.0014,
            depth=0.019,
            location=(rx, 0.0, z_join),
            rotation=(math.radians(90), 0.0, 0.0),
        )
        rivet = bpy.context.active_object
        rivet.name = f"FerruleRivet_{idx}"
        rivet.data.materials.append(mat_brass)
        add_bevel(rivet, width=0.0002, segments=1)
        set_smooth_shading(rivet)
        objs.append(rivet)

    # Central fork stem
    stem_pts = [
        Vector((x_join + 0.015, 0.0, z_join)),
        Vector((x_join + 0.026, 0.0, z_join)),
        Vector((x_join + 0.034, 0.0, z_join)),
    ]
    objs.append(sweep_tube("ForkStem", stem_pts, [0.0046, 0.0042, 0.0040], 18, mat_metal))

    # Left and right Y-fork tines (lying in XY plane, gently upturned tips)
    for side_name, sign in (("Left", 1.0), ("Right", -1.0)):
        pts = []
        n_pts = 14
        for i in range(n_pts):
            t = i / (n_pts - 1)
            # Smooth U/Y curve
            x = x_join + 0.032 + t * 0.044
            y = sign * (0.027 * math.sin(t * math.pi * 0.55) + 0.004 * t)
            z = z_join + 0.005 * (t ** 2)
            pts.append(Vector((x, y, z)))

        tine_obj = sweep_tube(f"ForkTine_{side_name}", pts[:-2], 0.0030, 16, mat_metal, close_caps=True)
        objs.append(tine_obj)

        # Dipped terracotta anti-slip cap on each tine tip
        cap_pts = pts[-3:]
        cap_obj = sweep_tube(f"ForkTipCap_{side_name}", cap_pts, 0.0036, 16, mat_cap, close_caps=True)
        objs.append(cap_obj)

    return objs


def create_base_hemp_loop(mat_hemp):
    """Create wrapped hemp collar & hanging loop at the -X base of the bamboo pole."""
    objs = []
    x_wrap = -0.148
    z_wrap = pole_centerline_z(x_wrap)

    # Hemp cord wrap around base
    for i in range(3):
        bpy.ops.mesh.primitive_torus_add(
            major_radius=0.0095,
            minor_radius=0.0014,
            major_segments=22,
            minor_segments=10,
            location=(x_wrap + i * 0.0026, 0.0, z_wrap),
            rotation=(0.0, math.radians(90), 0.0),
        )
        wrap = bpy.context.active_object
        wrap.name = f"HempWrap_{i}"
        wrap.data.materials.append(mat_hemp)
        set_smooth_shading(wrap)
        objs.append(wrap)

    # Hanging loop resting on the tabletop toward -X / -Y
    anchor = Vector((x_wrap, -0.008, z_wrap))
    pts = []
    n_pts = 28
    for i in range(n_pts):
        s = i / (n_pts - 1)
        theta = s * 2.0 * math.pi
        lx = -0.032 * math.sin(theta * 0.5) - 0.006 * math.sin(theta)
        ly = -0.022 * (1.0 - math.cos(theta)) * 0.5 - 0.005 * math.sin(theta)
        lz = -0.007 * math.sin(theta * 0.5)
        pts.append(anchor + Vector((lx, ly, lz)))

    loop_obj = sweep_tube("HempHangingLoop", pts, 0.0015, 10, mat_hemp, close_caps=False)
    objs.append(loop_obj)
    return objs


def normalize_prop_objects(prop_objs):
    """Center prop in X/Y and rest minimum Z at Z=0.0 (which maps to Y=0 in glTF)."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_x = min_y = min_z = float("inf")
    max_x = max_y = max_z = float("-inf")

    for obj in prop_objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            co = eval_obj.matrix_world @ v.co
            min_x = min(min_x, co.x)
            min_y = min(min_y, co.y)
            min_z = min(min_z, co.z)
            max_x = max(max_x, co.x)
            max_y = max(max_y, co.y)
            max_z = max(max_z, co.z)
        eval_obj.to_mesh_clear()

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    shift = Vector((-cx, -cy, -min_z))

    for obj in prop_objs:
        obj.location += shift

    bpy.context.view_layer.update()
    return Vector((max_x - min_x, max_y - min_y, max_z - min_z))


def count_triangles(prop_objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in prop_objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


def export_glb(prop_objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in prop_objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
    )


def setup_preview_studio_and_render(dims):
    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "StudioFloor"
    mat_floor = bpy.data.materials.new("Mat_StudioFloor")
    mat_floor.use_nodes = True
    bsdf = mat_floor.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.21, 0.165, 0.125, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.86
    floor.data.materials.append(mat_floor)

    world = bpy.data.worlds.new("StudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.35

    key_data = bpy.data.lights.new("KeyLight", type="AREA")
    key_data.energy = 2.8
    key_data.color = (1.0, 0.78, 0.56)
    key_data.size = 0.55
    key_obj = bpy.data.objects.new("KeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.28, -0.36, 0.42)
    key_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.4)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 0.9
    fill_data.color = (0.88, 0.84, 0.78)
    fill_data.size = 0.7
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.38, -0.25, 0.28)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.4)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 1.6
    rim_data.color = (0.95, 0.86, 0.74)
    rim_data.size = 0.4
    rim_obj = bpy.data.objects.new("RimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.12, 0.40, 0.26)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.5)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 48.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.04, -0.49, 0.28)
    target = Vector((0.0, 0.0, dims.z * 0.35))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PREVIEW_PATH

    bpy.ops.render.render(write_still=True)


def verify_glb_header(path):
    with open(path, "rb") as f:
        header = f.read(12)
        magic, version, length = struct.unpack("<4sII", header)
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        json_bytes = f.read(chunk_len)
        gltf = json.loads(json_bytes.decode("utf-8"))
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return {
        "file_size": os.path.getsize(path),
        "meshes": len(gltf.get("meshes", [])),
        "materials": len(gltf.get("materials", [])),
    }


def main():
    clear_scene()
    ensure_dirs()
    mats = make_materials()

    prop_objs = []
    prop_objs.append(create_bamboo_shaft(mats["bamboo"], mats["node"], mats["pith"]))
    prop_objs.extend(create_fork_head(mats["brass"], mats["metal"], mats["cap"]))
    prop_objs.extend(create_base_hemp_loop(mats["hemp"]))

    dims = normalize_prop_objects(prop_objs)
    tris = count_triangles(prop_objs)

    export_glb(prop_objs)
    glb_info = verify_glb_header(GLB_PATH)
    setup_preview_studio_and_render(dims)

    print(
        f"PROP_REPORT: path={GLB_PATH} size={glb_info['file_size']} "
        f"tris={tris} dims=({dims.x:.4f}, {dims.y:.4f}, {dims.z:.4f}) "
        f"meshes={glb_info['meshes']} materials={glb_info['materials']}"
    )


if __name__ == "__main__":
    main()
