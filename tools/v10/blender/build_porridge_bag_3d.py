"""Builder for Prop 6: porridge_bag_3d.

Warm unbleached canvas insulated lunch/porridge bag tied in a soft cloth knot
at top with pleated cloth folds and subtle inner cylindrical container fullness.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/porridge_bag_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/porridge_bag_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/porridge_bag_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/porridge_bag_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def make_cloth_material(name, srgb_color, roughness=0.88, sheen=0.35, use_vcol=True):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    lin = tuple(srgb_to_linear(x) for x in srgb_color) + (1.0,)
    bsdf.inputs["Base Color"].default_value = lin
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen
    if "Sheen Roughness" in bsdf.inputs:
        bsdf.inputs["Sheen Roughness"].default_value = 0.65
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.25

    if use_vcol:
        vcol = nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        vcol.location = (-320, 120)

        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["A"].default_value = lin
        mix.location = (-120, 120)

        links.new(vcol.outputs["Color"], mix.inputs["B"])
        links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])

    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def set_smooth_and_normals(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)


def apply_vertex_ao_and_tint(mesh, tint_fn):
    """Assigns warm subtle AO/crevice shading to vertex color layer 'Col'."""
    if "Col" not in mesh.color_attributes:
        mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    col_layer = mesh.color_attributes["Col"]
    verts = mesh.vertices
    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            v = verts[mesh.loops[loop_idx].vertex_index]
            c = tint_fn(v.co, v.normal)
            col_layer.data[loop_idx].color = (c[0], c[1], c[2], 1.0)


def build_bag_body(mat_canvas):
    """Builds the main unbleached canvas bag with cylindrical container fullness & pleated neck."""
    bm = bmesh.new()

    n_u = 64  # around circumference
    n_v = 34  # vertical rings

    # Height profile: z from 0.000 to 0.162 (cinched neck center)
    rings = []
    for iv in range(n_v):
        t = iv / (n_v - 1)  # 0 at bottom, 1 at neck top
        # Non-linear t spacing: denser near bottom edge and pleated neck
        if t < 0.12:
            z = (t / 0.12) * 0.010
        elif t < 0.65:
            z = 0.010 + ((t - 0.12) / 0.53) * 0.105
        else:
            z = 0.115 + ((t - 0.65) / 0.35) * 0.047

        ring_verts = []
        for iu in range(n_u):
            theta = (iu / n_u) * 2.0 * math.pi

            # Base radius profile: rounded-square gusset at bottom -> cylindrical container bulge -> cinched neck
            if z < 0.010:
                u_bot = z / 0.010
                r_base = 0.062 + 0.011 * math.sin(u_bot * math.pi * 0.5)
            elif z < 0.115:
                # Subtle inner cylindrical container fullness (peaks around z=0.060)
                u_mid = (z - 0.010) / 0.105
                bulge = math.sin(u_mid * math.pi) * 0.0045
                r_base = 0.073 + bulge - 0.004 * (u_mid ** 2)
            else:
                # Cinched neck tapering from ~0.069 down to ~0.022
                u_top = (z - 0.115) / 0.047
                ease = u_top * u_top * (3.0 - 2.0 * u_top)
                r_base = 0.069 * (1.0 - ease) + 0.021 * ease

            # Soft rounded-square gusset influence at the bottom, fading into cylindrical fullness
            sq_weight = max(0.0, 1.0 - z / 0.105) ** 1.3
            sq_factor = 1.0 + 0.065 * math.cos(4.0 * theta) * sq_weight

            # Subtle organic container-wall tension & pleated folds toward the neck
            pleat_weight = max(0.0, (z - 0.065) / (0.162 - 0.065)) ** 1.35
            pleat_primary = math.sin(7.0 * theta + 0.35 * math.sin(2.0 * theta)) * 0.0072
            pleat_secondary = math.sin(14.0 * theta + 0.8) * 0.0024
            # Slight ovality at neck from knot pinch
            neck_oval = 1.0 + 0.10 * math.cos(2.0 * theta - 0.3) * pleat_weight

            r = r_base * sq_factor * neck_oval + (pleat_primary + pleat_secondary) * pleat_weight

            # Gentle organic micro-sag on lower body
            z_mod = z
            if 0.015 < z < 0.115:
                z_mod += 0.0012 * math.sin(3.0 * theta + 0.5) * math.sin((z - 0.015) / 0.10 * math.pi)

            x = r * math.cos(theta)
            y = r * math.sin(theta)
            v = bm.verts.new((x, y, z_mod))
            ring_verts.append(v)
        rings.append(ring_verts)

    # Side faces
    for iv in range(n_v - 1):
        for iu in range(n_u):
            iu_next = (iu + 1) % n_u
            v1 = rings[iv][iu]
            v2 = rings[iv][iu_next]
            v3 = rings[iv + 1][iu_next]
            v4 = rings[iv + 1][iu]
            bm.faces.new((v1, v2, v3, v4))

    # Flat seated bottom cap (concentric inner ring + center)
    bot_inner = []
    for iu in range(n_u):
        theta = (iu / n_u) * 2.0 * math.pi
        r_in = 0.032 * (1.0 + 0.05 * math.cos(4.0 * theta))
        bot_inner.append(bm.verts.new((r_in * math.cos(theta), r_in * math.sin(theta), 0.0)))
    v_center_bot = bm.verts.new((0.0, 0.0, 0.0))

    for iu in range(n_u):
        iu_next = (iu + 1) % n_u
        bm.faces.new((rings[0][iu_next], rings[0][iu], bot_inner[iu], bot_inner[iu_next]))
        bm.faces.new((bot_inner[iu_next], bot_inner[iu], v_center_bot))

    # Top neck cap (tucked inside knot)
    v_center_top = bm.verts.new((0.0, 0.0, 0.158))
    for iu in range(n_u):
        iu_next = (iu + 1) % n_u
        bm.faces.new((rings[-1][iu], rings[-1][iu_next], v_center_top))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("PorridgeBag_Body")
    bm.to_mesh(mesh)
    bm.free()

    def body_tint(co, normal):
        # Warm subtle AO near bottom seam, in pleated folds, and under the knot
        r_xy = math.hypot(co.x, co.y)
        ao_bot = 0.86 + 0.14 * min(1.0, co.z / 0.025)
        ao_neck = 0.78 + 0.22 * min(1.0, max(0.0, (0.165 - co.z) / 0.045))
        # Subtle pleat crevice darkening based on radial normal tilt
        if r_xy > 0.005:
            rad = Vector((co.x / r_xy, co.y / r_xy, 0.0))
            n_xy = Vector((normal.x, normal.y, 0.0))
            if n_xy.length > 0.01:
                n_xy.normalize()
                fold = 0.84 + 0.16 * max(0.0, rad.dot(n_xy))
            else:
                fold = 1.0
        else:
            fold = 1.0
        val = ao_bot * ao_neck * fold
        return (val, val * 0.99, val * 0.97)

    apply_vertex_ao_and_tint(mesh, body_tint)

    obj = bpy.data.objects.new("PorridgeBag_Body", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_canvas)
    set_smooth_and_normals(obj)
    return obj


def build_swept_tube(name, points, radii, n_ring, mat, oval_squash=0.72, crease_amp=0.0):
    """Creates a smooth organic cloth tube/lobe along a 3D centerline."""
    bm = bmesh.new()
    n_pts = len(points)
    rings = []

    prev_up = Vector((0.0, 0.0, 1.0))
    for i in range(n_pts):
        p = points[i]
        if i == 0:
            tan = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tan = (points[-1] - points[-2]).normalized()
        else:
            tan = (points[i + 1] - points[i - 1]).normalized()

        # Parallel transport frame
        side = tan.cross(prev_up)
        if side.length < 1e-4:
            side = tan.cross(Vector((1.0, 0.0, 0.0)))
        side.normalize()
        up = side.cross(tan).normalized()
        prev_up = up

        rx = radii[i]
        ry = radii[i] * oval_squash
        ring = []
        for j in range(n_ring):
            ang = (j / n_ring) * 2.0 * math.pi
            crease = 1.0 + crease_amp * math.sin(3.0 * ang + i * 0.4)
            offset = side * (math.cos(ang) * rx * crease) + up * (math.sin(ang) * ry * crease)
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n_pts - 1):
        for j in range(n_ring):
            jn = (j + 1) % n_ring
            bm.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))

    # Cap ends
    c_start = bm.verts.new(points[0])
    c_end = bm.verts.new(points[-1])
    for j in range(n_ring):
        jn = (j + 1) % n_ring
        bm.faces.new((rings[0][jn], rings[0][j], c_start))
        bm.faces.new((rings[-1][j], rings[-1][jn], c_end))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    def tube_tint(co, normal):
        # Slightly darker in lower/inner tucked areas
        z_f = 0.84 + 0.16 * min(1.0, max(0.0, (co.z - 0.145) / 0.04))
        return (z_f, z_f * 0.99, z_f * 0.97)

    apply_vertex_ao_and_tint(mesh, tube_tint)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_and_normals(obj)
    return obj


def build_knot_and_ears(mat_canvas):
    """Builds the soft interlocking cloth knot and two flared tied cloth ears."""
    objs = []

    # Knot wrap loop A (front-left to back-right)
    pts_a = []
    rad_a = []
    n_k = 18
    for i in range(n_k):
        t = i / (n_k - 1)
        ang = -0.35 * math.pi + t * 1.45 * math.pi
        r = 0.022 + 0.004 * math.sin(t * math.pi)
        x = r * math.cos(ang) * 1.15
        y = r * math.sin(ang) * 0.92
        z = 0.158 + 0.014 * math.sin(t * math.pi) + 0.003 * math.cos(ang)
        pts_a.append(Vector((x, y, z)))
        rad_a.append(0.006 + 0.010 * math.sin(t * math.pi))
    objs.append(build_swept_tube("PorridgeBag_KnotA", pts_a, rad_a, 14, mat_canvas, oval_squash=0.78, crease_amp=0.10))

    # Knot wrap loop B (front-right to back-left, slightly higher/offset)
    pts_b = []
    rad_b = []
    for i in range(n_k):
        t = i / (n_k - 1)
        ang = 0.65 * math.pi + t * 1.40 * math.pi
        r = 0.021 + 0.004 * math.sin(t * math.pi)
        x = r * math.cos(ang) * 1.05
        y = r * math.sin(ang) * 1.10
        z = 0.163 + 0.013 * math.sin(t * math.pi) - 0.002 * math.sin(ang)
        pts_b.append(Vector((x, y, z)))
        rad_b.append(0.006 + 0.0095 * math.sin(t * math.pi))
    objs.append(build_swept_tube("PorridgeBag_KnotB", pts_b, rad_b, 14, mat_canvas, oval_squash=0.76, crease_amp=0.10))

    # Two soft flared cloth ears rising from the knot with rounded tips and gentle droop
    def make_ear(name, yaw_deg, lean_rad, height, width_max, curl_dir):
        bm = bmesh.new()
        n_l = 16  # length segments from knot to rounded tip
        n_w = 12  # cross-section around folded cloth flap

        yaw = math.radians(yaw_deg)
        rot_z = Matrix.Rotation(yaw, 3, "Z")

        rings = []
        for il in range(n_l):
            s = il / (n_l - 1)  # 0 at knot, 1 at tip
            # Centerline rises, leans out, and gently droops near the tip
            cz = 0.168 + s * height - 0.018 * (s ** 2.4)
            cx = (s ** 1.25) * lean_rad * curl_dir
            cy = 0.004 * math.sin(s * math.pi)

            # Width swells in middle then tapers smoothly to a soft rounded tip
            tip_taper = math.sqrt(max(0.02, 1.0 - (max(0.0, s - 0.45) / 0.55) ** 2))
            base_flare = 0.35 + 0.65 * math.sin(min(1.0, s / 0.55) * math.pi * 0.5)
            w = width_max * base_flare * tip_taper
            thick = (0.0048 - 0.0022 * s) * (0.45 + 0.55 * tip_taper)

            ring = []
            for iw in range(n_w):
                ang = (iw / n_w) * 2.0 * math.pi
                # Plump folded-fabric ellipse with subtle center crease
                u_x = math.cos(ang) * w
                u_y = math.sin(ang) * thick + 0.0025 * (math.cos(ang) ** 2) * math.sin(s * math.pi)
                local_p = Vector((cx + u_x * 0.30, cy + u_y + u_x * 0.85, cz))
                ring.append(bm.verts.new(rot_z @ local_p))
            rings.append(ring)

        for il in range(n_l - 1):
            for iw in range(n_w):
                iwn = (iw + 1) % n_w
                bm.faces.new((rings[il][iw], rings[il][iwn], rings[il + 1][iwn], rings[il + 1][iw]))

        # Cap base & rounded tip
        c0 = bm.verts.new(rot_z @ Vector((0.0, 0.0, 0.166)))
        c1 = bm.verts.new(rot_z @ Vector((lean_rad * curl_dir, 0.0, 0.168 + height - 0.018)))
        for iw in range(n_w):
            iwn = (iw + 1) % n_w
            bm.faces.new((rings[0][iwn], rings[0][iw], c0))
            bm.faces.new((rings[-1][iw], rings[-1][iwn], c1))

        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()

        def ear_tint(co, normal):
            z_f = 0.85 + 0.15 * min(1.0, max(0.0, (co.z - 0.165) / 0.06))
            return (z_f, z_f * 0.99, z_f * 0.97)

        apply_vertex_ao_and_tint(mesh, ear_tint)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.data.materials.append(mat_canvas)
        set_smooth_and_normals(obj)
        return obj

    objs.append(make_ear("PorridgeBag_EarL", yaw_deg=28.0, lean_rad=0.042, height=0.072, width_max=0.022, curl_dir=1.0))
    objs.append(make_ear("PorridgeBag_EarR", yaw_deg=-152.0, lean_rad=0.036, height=0.064, width_max=0.020, curl_dir=1.0))
    return objs


def build_piping_and_tab(mat_piping, mat_tab):
    """Builds bottom gusset piping ring, side seam welts, and woven terracotta side tab."""
    objs = []

    # Bottom gusset piping ring at z = 0.008
    pts_bot = []
    rad_bot = []
    n_p = 48
    for i in range(n_p + 1):
        theta = (i / n_p) * 2.0 * math.pi
        sq_factor = 1.0 + 0.062 * math.cos(4.0 * theta)
        r = 0.0715 * sq_factor
        pts_bot.append(Vector((r * math.cos(theta), r * math.sin(theta), 0.009)))
        rad_bot.append(0.0022)
    objs.append(build_swept_tube("PorridgeBag_BottomPiping", pts_bot, rad_bot, 8, mat_piping, oval_squash=0.85))

    # Side seam welts on left and right
    for side_name, theta_base in [("L", 0.0), ("R", math.pi)]:
        pts_s = []
        rad_s = []
        for i in range(14):
            t = i / 13.0
            z = 0.010 + t * 0.132
            if z < 0.115:
                u_mid = (z - 0.010) / 0.105
                r = 0.0735 + math.sin(u_mid * math.pi) * 0.0045 - 0.004 * (u_mid ** 2)
            else:
                u_top = (z - 0.115) / 0.047
                ease = u_top * u_top * (3.0 - 2.0 * u_top)
                r = 0.0695 * (1.0 - ease) + 0.022 * ease
            sq_w = max(0.0, 1.0 - z / 0.105) ** 1.3
            r *= 1.0 + 0.065 * sq_w
            pts_s.append(Vector((r * math.cos(theta_base), r * math.sin(theta_base), z)))
            rad_s.append(0.0018)
        objs.append(build_swept_tube(f"PorridgeBag_Seam{side_name}", pts_s, rad_s, 6, mat_piping, oval_squash=0.9))

    # Woven terracotta side label tab tucked into right seam (x ~ +0.077, z ~ 0.048)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=2, use_grid_fill=True)
    for v in bm.verts:
        # Folded tab loop proportions: 0.014m protruding, 0.004m thick, 0.018m tall
        v.co.x = v.co.x * 0.012 + 0.079
        v.co.y = v.co.y * 0.0032
        v.co.z = v.co.z * 0.017 + 0.048
        # Gentle outward droop at tip
        if v.co.x > 0.078:
            v.co.z -= 0.002 * ((v.co.x - 0.078) / 0.008)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("PorridgeBag_SideTab")
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_ao_and_tint(mesh, lambda co, n: (0.95, 0.94, 0.93) if co.x < 0.078 else (1.0, 1.0, 1.0))
    tab_obj = bpy.data.objects.new("PorridgeBag_SideTab", mesh)
    bpy.context.collection.objects.link(tab_obj)
    tab_obj.data.materials.append(mat_tab)
    set_smooth_and_normals(tab_obj)
    objs.append(tab_obj)

    return objs


def normalize_and_verify(objects):
    """Centers on X/Y, places min Z exactly at 0.0, and computes triangle count."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    total_tris = 0

    for obj in objects:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        for v in mesh.vertices:
            wco = obj.matrix_world @ v.co
            min_x = min(min_x, wco.x)
            min_y = min(min_y, wco.y)
            min_z = min(min_z, wco.z)
            max_x = max(max_x, wco.x)
            max_y = max(max_y, wco.y)
            max_z = max(max_z, wco.z)
        eval_obj.to_mesh_clear()

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    for obj in objects:
        obj.location.x -= cx
        obj.location.y -= cy
        obj.location.z -= min_z

    dims = (max_x - min_x, max_y - min_y, max_z - min_z)
    print(f"[porridge_bag_3d] Bounds (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"[porridge_bag_3d] Total triangles: {total_tris}")
    return dims, total_tris


def export_glb(filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_attributes=True,
    )
    print(f"[porridge_bag_3d] Exported GLB -> {filepath}")


def verify_glb_header(filepath):
    with open(filepath, "rb") as f:
        data = f.read(12)
    magic, version, length = struct.unpack("<4sII", data)
    file_size = os.path.getsize(filepath)
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == file_size, f"GLB length mismatch: {length} vs {file_size}"
    print(f"[porridge_bag_3d] Verified GLB v{version}, size={file_size} bytes")
    return file_size


def render_preview(filepath, dims):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    # Warm walnut tabletop disc for grounded shadow in preview only
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.45, depth=0.01, location=(0.0, 0.0, -0.005))
    table = bpy.context.active_object
    mat_table = make_cloth_material("Preview_Table", (0.36, 0.27, 0.20), roughness=0.72, sheen=0.0, use_vcol=False)
    table.data.materials.append(mat_table)

    # Warm 2700K three-point studio lighting
    def add_area_light(name, loc, target, energy, size, rgb):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = rgb
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        direction = Vector(target) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    center = (0.0, 0.0, dims[2] * 0.48)
    # 2700K warm key, soft warm fill, gentle rim
    add_area_light("Key_2700K", (0.42, -0.45, 0.48), center, energy=18.0, size=0.45, rgb=(1.0, 0.80, 0.58))
    add_area_light("Fill_Warm", (-0.48, -0.25, 0.30), center, energy=6.5, size=0.60, rgb=(1.0, 0.88, 0.74))
    add_area_light("Rim_Light", (-0.15, 0.52, 0.42), center, energy=10.0, size=0.35, rgb=(1.0, 0.86, 0.70))

    # World soft warm ambient
    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.068, 0.055, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    # Camera 3/4 turntable angle
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_pos = Vector((0.30, -0.34, 0.25))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (Vector(center) - cam_pos).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"

    bpy.ops.render.render(write_still=True)
    print(f"[porridge_bag_3d] Rendered preview -> {filepath}")


def main():
    clear_scene()

    mat_canvas = make_cloth_material("UnbleachedCanvas", (0.85, 0.79, 0.69), roughness=0.88, sheen=0.38, use_vcol=True)
    mat_piping = make_cloth_material("CanvasPiping", (0.80, 0.73, 0.62), roughness=0.90, sheen=0.30, use_vcol=True)
    mat_tab = make_cloth_material("WovenTabTerracotta", (0.62, 0.30, 0.20), roughness=0.85, sheen=0.25, use_vcol=True)

    objects = []
    objects.append(build_bag_body(mat_canvas))
    objects.extend(build_knot_and_ears(mat_canvas))
    objects.extend(build_piping_and_tab(mat_piping, mat_tab))

    dims, total_tris = normalize_and_verify(objects)
    export_glb(GLB_PATH)
    verify_glb_header(GLB_PATH)
    render_preview(PREVIEW_PATH, dims)


if __name__ == "__main__":
    main()
