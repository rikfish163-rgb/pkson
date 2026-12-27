"""Build `osmanthus_jar_3d.glb` — small apothecary glass jar filled with golden dried osmanthus blossoms & natural cork stopper.

Self-contained Blender 4.5.18 LTS headless builder script:
- Builds a thick-walled apothecary glass jar with rounded shoulder, neck, and rolled rim.
- Fills the interior (~65%) with a sculpted bed of golden dried osmanthus blossoms plus
  scattered 4-petal dried florets and tiny amber-brown calyx specks.
- Adds a tapered natural cork stopper with chamfered edges, plus a cozy hemp twine neck
  wrap and blank cream-kraft hanging tag (zero text).
- Normalizes scale (longest dimension ~0.19 m), centers X/Z, rests base cleanly on Z=0
  (glTF +Y up).
- Exports binary glTF 2.0 to `game/assets/models/v10/osmanthus_jar_3d.glb`.
- Renders a 512x512 warm 2700K preview to `build/v10/glb_previews/osmanthus_jar_3d_preview.png`.
"""

import math
import os
import random
import struct
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/osmanthus_jar_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/osmanthus_jar_3d_preview.png")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_shading(obj):
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def make_material_glass():
    """Warm-tinted clear apothecary glass."""
    mat = bpy.data.materials.new(name="Apothecary_Glass")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.94, 0.93, 0.87, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.08
    bsdf.inputs["IOR"].default_value = 1.50
    if "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = 0.86
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.55
    return mat


def make_material_osmanthus_gold():
    """Golden-amber dried osmanthus blossoms."""
    mat = bpy.data.materials.new(name="Osmanthus_Gold")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (140, 0)
    bsdf.inputs["Base Color"].default_value = (0.72, 0.34, 0.015, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-460, -120)
    voronoi = nodes.new("ShaderNodeTexVoronoi")
    voronoi.location = (-250, -120)
    voronoi.inputs["Scale"].default_value = 120.0

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-40, -120)
    bump.inputs["Strength"].default_value = 0.25
    bump.inputs["Distance"].default_value = 0.002

    links.new(tex_coord.outputs["Object"], voronoi.inputs["Vector"])
    links.new(voronoi.outputs["Distance"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_material_osmanthus_amber():
    """Deeper toasted-amber dried osmanthus florets & calyx specks."""
    mat = bpy.data.materials.new(name="Osmanthus_Amber")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.38, 0.14, 0.008, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.80
    return mat


def make_material_cork():
    """Natural porous cork stopper."""
    mat = bpy.data.materials.new(name="Natural_Cork")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (140, 0)
    bsdf.inputs["Base Color"].default_value = (0.38, 0.23, 0.10, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.20

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-460, -120)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-250, -120)
    noise.inputs["Scale"].default_value = 85.0
    noise.inputs["Detail"].default_value = 8.0

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-40, -120)
    bump.inputs["Strength"].default_value = 0.22
    bump.inputs["Distance"].default_value = 0.0018

    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_material_twine():
    """Warm natural hemp twine."""
    mat = bpy.data.materials.new(name="Hemp_Twine")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.42, 0.31, 0.18, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.90
    return mat


def make_material_kraft():
    """Blank warm cream-kraft paper tag."""
    mat = bpy.data.materials.new(name="Kraft_Tag")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.82, 0.72, 0.54, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.84
    return mat


def lathe_profile(bm, profile_rz, n_seg=36):
    """Revolve a closed 2D (r, z) profile around Z axis."""
    rings = []
    for r, z in profile_rz:
        if r <= 1e-6:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for j in range(n_seg):
                ang = 2.0 * math.pi * (j / n_seg)
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        if len(r0) == 1 and len(r1) > 1:
            v_center = r0[0]
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                bm.faces.new((v_center, r1[jn], r1[j]))
        elif len(r0) > 1 and len(r1) == 1:
            v_center = r1[0]
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                bm.faces.new((r0[j], r0[jn], v_center))
        elif len(r0) > 1 and len(r1) > 1:
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))


def build_glass_jar(mat_glass):
    """Build thick-walled apothecary glass jar (height ~0.125 m, radius ~0.045 m)."""
    mesh = bpy.data.meshes.new("Osmanthus_Glass_Jar_Mesh")
    obj = bpy.data.objects.new("Osmanthus_Glass_Jar", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_glass)

    bm = bmesh.new()

    # Closed cross-section profile (outer bottom -> outer wall -> lip -> inner wall -> inner bottom)
    profile = [
        (0.0, 0.0),
        (0.039, 0.0),
        (0.0435, 0.0025),
        (0.045, 0.007),
        (0.045, 0.072),
        (0.0435, 0.082),
        (0.037, 0.091),
        (0.0295, 0.097),
        (0.0285, 0.112),
        (0.0325, 0.115),
        (0.0330, 0.1185),
        (0.0310, 0.1215),
        (0.0265, 0.1215),
        (0.0252, 0.1185),
        (0.0252, 0.096),
        (0.0335, 0.088),
        (0.0405, 0.078),
        (0.0412, 0.070),
        (0.0412, 0.010),
        (0.0385, 0.0065),
        (0.0, 0.0060),
    ]
    lathe_profile(bm, profile, n_seg=36)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth_shading(obj)
    return obj


def build_osmanthus_fill(mat_gold, mat_amber):
    """Build golden dried osmanthus bed inside the jar + scattered 4-petal florets on top."""
    mesh = bpy.data.meshes.new("Osmanthus_Blossoms_Mesh")
    obj = bpy.data.objects.new("Osmanthus_Blossoms", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_amber)

    bm = bmesh.new()
    rng = random.Random(42)

    # 1. Main fill cylinder with slightly mounded, organic uneven top surface
    r_fill = 0.0402
    z_bot = 0.0072
    z_top_base = 0.068
    n_seg = 28
    n_rings = 5

    # Bottom cap
    v_bot = bm.verts.new((0.0, 0.0, z_bot))
    bot_ring = []
    for j in range(n_seg):
        ang = 2.0 * math.pi * (j / n_seg)
        bot_ring.append(bm.verts.new((r_fill * math.cos(ang), r_fill * math.sin(ang), z_bot)))

    for j in range(n_seg):
        jn = (j + 1) % n_seg
        f = bm.faces.new((v_bot, bot_ring[jn], bot_ring[j]))
        f.material_index = 0

    # Side wall up to z_top_edge
    top_outer = []
    for j in range(n_seg):
        ang = 2.0 * math.pi * (j / n_seg)
        wobble_z = 0.0018 * math.sin(3.0 * ang + 0.5) + 0.0010 * math.cos(5.0 * ang)
        top_outer.append(bm.verts.new((r_fill * math.cos(ang), r_fill * math.sin(ang), z_top_base + wobble_z)))

    for j in range(n_seg):
        jn = (j + 1) % n_seg
        f = bm.faces.new((bot_ring[j], bot_ring[jn], top_outer[jn], top_outer[j]))
        f.material_index = 0

    # Mound rings on top
    prev_ring = top_outer
    for ir in range(1, n_rings):
        frac = 1.0 - (ir / n_rings)
        r_curr = r_fill * frac
        curr_ring = []
        for j in range(n_seg):
            ang = 2.0 * math.pi * (j / n_seg)
            mound = 0.0055 * (1.0 - frac * frac)
            wobble = 0.0014 * math.sin(4.0 * ang + ir) * frac + rng.uniform(-0.0006, 0.0006)
            curr_ring.append(bm.verts.new((r_curr * math.cos(ang), r_curr * math.sin(ang), z_top_base + mound + wobble)))
        for j in range(n_seg):
            jn = (j + 1) % n_seg
            f = bm.faces.new((prev_ring[j], prev_ring[jn], curr_ring[jn], curr_ring[j]))
            f.material_index = 0
        prev_ring = curr_ring

    v_top_c = bm.verts.new((0.0, 0.0, z_top_base + 0.0062))
    for j in range(n_seg):
        jn = (j + 1) % n_seg
        f = bm.faces.new((prev_ring[j], prev_ring[jn], v_top_c))
        f.material_index = 0

    # 2. Scatter 48 tiny 4-petal dried osmanthus florets on the top mound & a few against the glass
    for i in range(48):
        rad = r_fill * 0.86 * math.sqrt(rng.uniform(0.02, 1.0))
        ang = rng.uniform(0.0, 2.0 * math.pi)
        frac = rad / r_fill
        z_floret = z_top_base + 0.0055 * (1.0 - frac * frac) + 0.0012
        center = Vector((rad * math.cos(ang), rad * math.sin(ang), z_floret))
        rot = Euler((rng.uniform(-0.5, 0.5), rng.uniform(-0.5, 0.5), rng.uniform(0, 2 * math.pi))).to_matrix()
        mat_idx = 1 if (i % 4 == 0) else 0
        petal_len = rng.uniform(0.0026, 0.0038)
        petal_w = petal_len * 0.55

        # Build a 4-petal tiny cross floret (4 quads)
        v_c = bm.verts.new(center)
        for p_idx in range(4):
            pa = p_idx * (0.5 * math.pi)
            d_fwd = Vector((math.cos(pa), math.sin(pa), 0.15))
            d_side = Vector((-math.sin(pa), math.cos(pa), 0.0))
            p1 = center + rot @ (d_fwd * (petal_len * 0.5) + d_side * (petal_w * 0.5))
            p2 = center + rot @ (d_fwd * petal_len)
            p3 = center + rot @ (d_fwd * (petal_len * 0.5) - d_side * (petal_w * 0.5))
            f = bm.faces.new((v_c, bm.verts.new(p1), bm.verts.new(p2), bm.verts.new(p3)))
            f.material_index = mat_idx

    # 3. Scatter 56 dried florets & amber calyx specks along the side wall visible through glass
    for i in range(56):
        ang = rng.uniform(0.0, 2.0 * math.pi)
        z_side = rng.uniform(z_bot + 0.006, z_top_base - 0.003)
        center = Vector(((r_fill + 0.0003) * math.cos(ang), (r_fill + 0.0003) * math.sin(ang), z_side))
        tang = Vector((-math.sin(ang), math.cos(ang), 0.0))
        up_v = Vector((0.0, 0.0, 1.0))
        mat_idx = 1 if (i % 3 != 0) else 0
        sz = rng.uniform(0.0022, 0.0036)
        p0 = center + tang * sz + up_v * (sz * 0.6)
        p1 = center - tang * sz + up_v * (sz * 0.6)
        p2 = center - tang * (sz * 0.8) - up_v * (sz * 0.7)
        p3 = center + tang * (sz * 0.8) - up_v * (sz * 0.7)
        f = bm.faces.new((bm.verts.new(p0), bm.verts.new(p1), bm.verts.new(p2), bm.verts.new(p3)))
        f.material_index = mat_idx

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth_shading(obj)
    return obj


def build_cork_stopper(mat_cork):
    """Build tapered natural cork stopper seated snugly in the jar neck."""
    mesh = bpy.data.meshes.new("Osmanthus_Cork_Mesh")
    obj = bpy.data.objects.new("Osmanthus_Cork", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_cork)

    bm = bmesh.new()
    # Seated inside neck (z=0.104..0.136), tapered from r=0.0238 at bottom to r=0.0282 at top
    profile = [
        (0.0, 0.104),
        (0.0222, 0.104),
        (0.0238, 0.1065),
        (0.0280, 0.1335),
        (0.0262, 0.136),
        (0.0, 0.136),
    ]
    lathe_profile(bm, profile, n_seg=32)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth_shading(obj)
    return obj


def build_twine_and_tag(mat_twine, mat_kraft):
    """Build double-wrapped hemp twine around the jar neck + blank cream-kraft tag."""
    # 1. Hemp twine (2 wraps around neck at z ~ 0.103 & 0.106)
    mesh_tw = bpy.data.meshes.new("Osmanthus_Twine_Mesh")
    obj_tw = bpy.data.objects.new("Osmanthus_Twine", mesh_tw)
    bpy.context.collection.objects.link(obj_tw)
    obj_tw.data.materials.append(mat_twine)

    bm = bmesh.new()
    n_u = 32
    n_v = 6
    r_tube = 0.0014
    for wrap_idx, z_base in enumerate([0.103, 0.106]):
        r_neck = 0.0298
        rings = []
        for iu in range(n_u):
            ang = 2.0 * math.pi * (iu / n_u)
            z_w = z_base + 0.0005 * math.sin(ang * 2.0 + wrap_idx)
            center = Vector((r_neck * math.cos(ang), r_neck * math.sin(ang), z_w))
            rad_dir = Vector((math.cos(ang), math.sin(ang), 0.0))
            z_dir = Vector((0.0, 0.0, 1.0))
            ring = []
            for iv in range(n_v):
                va = 2.0 * math.pi * (iv / n_v)
                p = center + (rad_dir * math.cos(va) + z_dir * math.sin(va)) * r_tube
                ring.append(bm.verts.new(p))
            rings.append(ring)
        for iu in range(n_u):
            iun = (iu + 1) % n_u
            for iv in range(n_v):
                ivn = (iv + 1) % n_v
                bm.faces.new((rings[iu][iv], rings[iu][ivn], rings[iun][ivn], rings[iun][iv]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh_tw)
    bm.free()
    set_smooth_shading(obj_tw)

    # 2. Blank cream-kraft hanging tag resting gently against the front-right shoulder
    mesh_tag = bpy.data.meshes.new("Osmanthus_Kraft_Tag_Mesh")
    obj_tag = bpy.data.objects.new("Osmanthus_Kraft_Tag", mesh_tag)
    bpy.context.collection.objects.link(obj_tag)
    obj_tag.data.materials.append(mat_kraft)

    bm_t = bmesh.new()
    # Tag dimensions in local space: width 0.018, height 0.028, thickness 0.0012
    w_h = 0.009
    h_tag = 0.026
    t_h = 0.0006
    chamfer = 0.003
    pts_2d = [
        (-w_h + chamfer, 0.0),
        (w_h - chamfer, 0.0),
        (w_h, -chamfer),
        (w_h, -h_tag),
        (-w_h, -h_tag),
        (-w_h, -chamfer),
    ]
    front_v = [bm_t.verts.new((x, t_h, z)) for (x, z) in pts_2d]
    back_v = [bm_t.verts.new((x, -t_h, z)) for (x, z) in pts_2d]
    bm_t.faces.new(front_v)
    bm_t.faces.new(list(reversed(back_v)))
    for i in range(len(pts_2d)):
        inext = (i + 1) % len(pts_2d)
        bm_t.faces.new((front_v[i], back_v[i], back_v[inext], front_v[inext]))

    # Position & tilt tag cleanly outside the front-right shoulder (zero glass clipping)
    rot_m = Euler((math.radians(-14.0), 0.0, math.radians(38.0))).to_matrix().to_4x4()
    trans_m = Matrix.Translation((0.027, -0.035, 0.098))
    bmesh.ops.transform(bm_t, matrix=trans_m @ rot_m, verts=bm_t.verts)
    bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
    bm_t.to_mesh(mesh_tag)
    bm_t.free()
    set_smooth_shading(obj_tag)

    return obj_tw, obj_tag


def normalize_prop_transform(objs, target_max_dim=0.19):
    """Scale uniformly so longest dimension == target_max_dim, center X/Y, base at Z=0."""
    bpy.context.view_layer.update()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))

    for obj in objs:
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    dims = max_co - min_co
    longest = max(dims.x, dims.y, dims.z)
    scale = target_max_dim / longest

    center_x = 0.5 * (min_co.x + max_co.x)
    center_y = 0.5 * (min_co.y + max_co.y)

    for obj in objs:
        for v in obj.data.vertices:
            v.co.x = (v.co.x - center_x) * scale
            v.co.y = (v.co.y - center_y) * scale
            v.co.z = (v.co.z - min_co.z) * scale
        obj.data.update()

    bpy.context.view_layer.update()


def count_triangles(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


def export_glb(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def render_preview(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in objs:
        for v in obj.data.vertices:
            min_co.x = min(min_co.x, v.co.x)
            min_co.y = min(min_co.y, v.co.y)
            min_co.z = min(min_co.z, v.co.z)
            max_co.x = max(max_co.x, v.co.x)
            max_co.y = max(max_co.y, v.co.y)
            max_co.z = max(max_co.z, v.co.z)

    center = 0.5 * (min_co + max_co)

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("Preview_Table")
    floor_mat.use_nodes = True
    bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.085, 0.048, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(floor_mat)

    key_data = bpy.data.lights.new(name="KeyLight", type="AREA")
    key_data.energy = 4.6
    key_data.size = 0.35
    key_data.color = (1.0, 0.79, 0.56)
    key_obj = bpy.data.objects.new(name="KeyLight", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.28, -0.26, 0.36)
    key_obj.rotation_euler = (center - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new(name="FillLight", type="AREA")
    fill_data.energy = 1.6
    fill_data.size = 0.50
    fill_data.color = (1.0, 0.90, 0.78)
    fill_obj = bpy.data.objects.new(name="FillLight", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.30, -0.20, 0.24)
    fill_obj.rotation_euler = (center - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new(name="RimLight", type="AREA")
    rim_data.energy = 2.8
    rim_data.size = 0.28
    rim_data.color = (1.0, 0.84, 0.64)
    rim_obj = bpy.data.objects.new(name="RimLight", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.08, 0.32, 0.28)
    rim_obj.rotation_euler = (center - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.10, 0.07, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.24, -0.28, 0.24)
    cam_obj.rotation_euler = (center - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath):
    if not os.path.exists(filepath):
        raise RuntimeError(f"GLB file missing: {filepath}")
    size = os.path.getsize(filepath)
    if size < 1024:
        raise RuntimeError(f"GLB file unexpectedly small ({size} bytes): {filepath}")
    with open(filepath, "rb") as f:
        header = f.read(12)
    magic, version, total_len = struct.unpack("<4sII", header)
    if magic != b"glTF" or version != 2 or total_len != size:
        raise RuntimeError(f"Invalid GLB header: magic={magic}, version={version}, len={total_len} vs size={size}")
    return size


def main():
    clear_scene()
    mat_glass = make_material_glass()
    mat_gold = make_material_osmanthus_gold()
    mat_amber = make_material_osmanthus_amber()
    mat_cork = make_material_cork()
    mat_twine = make_material_twine()
    mat_kraft = make_material_kraft()

    jar = build_glass_jar(mat_glass)
    blossoms = build_osmanthus_fill(mat_gold, mat_amber)
    cork = build_cork_stopper(mat_cork)
    twine, tag = build_twine_and_tag(mat_twine, mat_kraft)

    prop_objs = [jar, blossoms, cork, twine, tag]
    normalize_prop_transform(prop_objs, target_max_dim=0.19)

    tri_count = count_triangles(prop_objs)
    print(f"[osmanthus_jar_3d] Triangle count: {tri_count}")
    if not (1500 <= tri_count <= 12000):
        raise RuntimeError(f"Triangle count {tri_count} outside budget [1500, 12000]")

    export_glb(prop_objs, GLB_PATH)
    glb_size = verify_glb(GLB_PATH)
    print(f"[osmanthus_jar_3d] Exported GLB: {GLB_PATH} ({glb_size} bytes)")

    render_preview(prop_objs, PREVIEW_PATH)
    print(f"[osmanthus_jar_3d] Rendered preview: {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
