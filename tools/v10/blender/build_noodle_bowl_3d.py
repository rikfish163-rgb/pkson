"""Deterministic Blender 4.5.18 LTS builder for `noodle_bowl_3d`.

Generates:
  - /home/dianrobot/pkson/game/assets/models/v10/noodle_bowl_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/noodle_bowl_3d_preview.png

Usage:
  blender --background --python /home/dianrobot/pkson/tools/v10/blender/build_noodle_bowl_3d.py
"""

import math
import os
import struct
import json
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/noodle_bowl_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/noodle_bowl_3d_preview.png")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs():
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def set_smooth_with_auto_normals(obj, angle_deg=42.0):
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True
    # Blender 4.1+ uses shade_smooth / smooth_by_angle or weighted normals;
    # keep clean topology + smooth shading and recalculate normals outside.
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def make_image_from_array(name, rgba_array):
    """Create a packed Blender image from a (H, W, 4) float32 array in [0, 1]."""
    h, w, _ = rgba_array.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=False, float_buffer=False)
    # Blender expects bottom-to-top flattened RGBA
    img.pixels.foreach_set(rgba_array.ravel())
    img.pack()
    return img


def create_ceramic_texture():
    """Create a warm speckled stoneware ceramic texture with toasted rim & clay foot."""
    w, h = 512, 512
    rng = np.random.default_rng(42)

    # Vertical coordinate v in [0, 1]: 0 = bottom/foot, 1 = rim/interior
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    # Base warm oatmeal/cream glaze
    base = np.zeros((h, w, 4), dtype=np.float32)
    base[..., 0] = 0.91
    base[..., 1] = 0.86
    base[..., 2] = 0.78
    base[..., 3] = 1.0

    # Subtle wheel-throwing horizontal glaze bands
    bands = 0.015 * np.sin(v * 65.0) + 0.008 * np.sin(v * 140.0 + u * 2.0 * math.pi)
    base[..., 0] += bands
    base[..., 1] += bands * 0.9
    base[..., 2] += bands * 0.8

    # Unglazed warm clay foot ring (v < 0.14)
    foot_mask = np.clip((0.15 - v) / 0.03, 0.0, 1.0)
    clay_col = np.array([0.56, 0.43, 0.32], dtype=np.float32)
    base[..., :3] = base[..., :3] * (1.0 - foot_mask[..., None]) + clay_col * foot_mask[..., None]

    # Toasted terracotta-caramel rim band (0.48 <= v <= 0.56, where rim maps in V)
    rim_dist = np.abs(v - 0.52)
    rim_mask = np.clip(1.0 - rim_dist / 0.038, 0.0, 1.0) ** 1.4
    rim_col = np.array([0.66, 0.38, 0.22], dtype=np.float32)
    base[..., :3] = base[..., :3] * (1.0 - rim_mask[..., None] * 0.85) + rim_col * (rim_mask[..., None] * 0.85)

    # Organic soft circular mineral speckles
    n_specks = 1800
    sy = rng.integers(3, h - 3, size=n_specks)
    sx = rng.integers(3, w - 3, size=n_specks)
    sr = rng.uniform(0.8, 1.9, size=n_specks)
    for y0, x0, rad in zip(sy, sx, sr):
        speck_col = (
            np.array([0.34, 0.25, 0.19], dtype=np.float32)
            if rng.random() > 0.35
            else np.array([0.50, 0.38, 0.28], dtype=np.float32)
        )
        r_int = int(math.ceil(rad))
        yy, xx = np.ogrid[-r_int : r_int + 1, -r_int : r_int + 1]
        w_mask = np.clip(1.0 - np.sqrt(yy * yy + xx * xx) / (rad + 0.35), 0.0, 1.0) * 0.65
        patch = base[y0 - r_int : y0 + r_int + 1, x0 - r_int : x0 + r_int + 1, :3]
        base[y0 - r_int : y0 + r_int + 1, x0 - r_int : x0 + r_int + 1, :3] = (
            patch * (1.0 - w_mask[..., None]) + speck_col * w_mask[..., None]
        )

    np.clip(base, 0.0, 1.0, out=base)
    return make_image_from_array("CeramicSpeckledTex", base)


def create_bamboo_texture():
    """Create a warm natural bamboo grain texture."""
    w, h = 256, 256
    rng = np.random.default_rng(108)
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    tex = np.zeros((h, w, 4), dtype=np.float32)
    # Warm honeyed bamboo
    tex[..., 0] = 0.77
    tex[..., 1] = 0.60
    tex[..., 2] = 0.38
    tex[..., 3] = 1.0

    # Longitudinal fiber streaks along V
    fibers = np.sin(u * 90.0 + rng.uniform(0, 6.28, (1, w))) * 0.035
    fibers += np.sin(u * 210.0) * 0.018
    # Subtle bamboo node ring around v = 0.28 and 0.74
    node = np.exp(-((v - 0.28) / 0.018) ** 2) + np.exp(-((v - 0.74) / 0.018) ** 2)
    tex[..., 0] += fibers - node * 0.09
    tex[..., 1] += fibers * 0.85 - node * 0.08
    tex[..., 2] += fibers * 0.6 - node * 0.06

    np.clip(tex, 0.0, 1.0, out=tex)
    return make_image_from_array("BambooGrainTex", tex)


def create_bokchoy_texture():
    """Create a natural celadon-stem to leafy-green gradient texture for bok choy."""
    w, h = 256, 256
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    tex = np.zeros((h, w, 4), dtype=np.float32)
    # Stem (v=0) is pale celadon-cream; leaf blade (v=1) is rich warm jade green
    stem = np.array([0.76, 0.84, 0.58], dtype=np.float32)
    leaf = np.array([0.16, 0.38, 0.11], dtype=np.float32)
    midrib = np.exp(-((u - 0.5) / 0.10) ** 2) * (1.0 - v * 0.65)

    t = np.clip((v - 0.18) / 0.42, 0.0, 1.0)
    t = t * (1.0 - 0.65 * midrib)
    veins = 0.025 * np.sin((u - 0.5) * 40.0 + v * 16.0) * t

    for c in range(3):
        tex[..., c] = stem[c] * (1.0 - t) + leaf[c] * t + veins
    tex[..., 3] = 1.0
    np.clip(tex, 0.0, 1.0, out=tex)
    return make_image_from_array("BokChoyTex", tex)


def make_pbr_material(name, base_color=None, image=None, roughness=0.5, metallic=0.0, specular=0.5):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular

    if image is not None:
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = image
        nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    elif base_color is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_bowl(mat_ceramic):
    """Build a classic Chinese ceramic noodle bowl resting on Z=0."""
    # Profile points (r, z) from inner center -> rim -> outer belly -> foot ring -> base center
    profile = [
        (0.000, 0.014),
        (0.022, 0.015),
        (0.042, 0.021),
        (0.058, 0.033),
        (0.071, 0.049),
        (0.081, 0.066),
        (0.087, 0.082),
        (0.089, 0.086),
        (0.0915, 0.0875),
        (0.094, 0.0865),
        (0.095, 0.084),
        (0.090, 0.065),
        (0.080, 0.046),
        (0.066, 0.028),
        (0.050, 0.015),
        (0.044, 0.008),
        (0.044, 0.001),
        (0.042, 0.000),
        (0.038, 0.000),
        (0.037, 0.001),
        (0.036, 0.005),
        (0.020, 0.006),
        (0.000, 0.006),
    ]

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    n_seg = 40
    n_prof = len(profile)

    # Create rings of vertices
    rings = []
    for i, (r, z) in enumerate(profile):
        if r == 0.0:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for s in range(n_seg):
                ang = 2.0 * math.pi * s / n_seg
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    # Map profile index to V coordinate:
    # Inner bottom (i=0) -> v=1.0, rim (i=9) -> v=0.52, outer foot (i=16..18) -> v=0.08
    prof_v = []
    for i in range(n_prof):
        if i <= 9:
            prof_v.append(1.0 - 0.48 * (i / 9.0))
        else:
            prof_v.append(0.52 * (1.0 - (i - 9) / (n_prof - 1 - 9)))

    # Connect adjacent rings
    for i in range(n_prof - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0_uv = prof_v[i]
        v1_uv = prof_v[i + 1]

        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for s in range(n_seg):
                s_next = (s + 1) % n_seg
                f = bm.faces.new((c, r1[s_next], r1[s]))
                u0 = s / n_seg
                u1 = (s + 1) / n_seg
                f.loops[0][uv_layer].uv = (0.5 * (u0 + u1), v0_uv)
                f.loops[1][uv_layer].uv = (u1, v1_uv)
                f.loops[2][uv_layer].uv = (u0, v1_uv)
        elif len(r0) > 1 and len(r1) == 1:
            c = r1[0]
            for s in range(n_seg):
                s_next = (s + 1) % n_seg
                f = bm.faces.new((r0[s], r0[s_next], c))
                u0 = s / n_seg
                u1 = (s + 1) / n_seg
                f.loops[0][uv_layer].uv = (u0, v0_uv)
                f.loops[1][uv_layer].uv = (u1, v0_uv)
                f.loops[2][uv_layer].uv = (0.5 * (u0 + u1), v1_uv)
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(n_seg):
                s_next = (s + 1) % n_seg
                f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
                u0 = s / n_seg
                u1 = (s + 1) / n_seg
                f.loops[0][uv_layer].uv = (u0, v0_uv)
                f.loops[1][uv_layer].uv = (u1, v0_uv)
                f.loops[2][uv_layer].uv = (u1, v1_uv)
                f.loops[3][uv_layer].uv = (u0, v1_uv)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("CeramicBowlMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CeramicBowl", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_ceramic)
    set_smooth_with_auto_normals(obj)
    return obj


def build_broth(mat_broth):
    """Build a warm golden broth surface inside the bowl at Z = 0.062 m."""
    bm = bmesh.new()
    n_seg = 36
    n_rings = 6
    max_r = 0.0792  # snugly meets inner wall at z=0.062
    z_base = 0.062

    center = bm.verts.new((0.0, 0.0, z_base + 0.0005))
    rings = []
    for ri in range(1, n_rings + 1):
        t = ri / n_rings
        r = max_r * t
        ring = []
        for s in range(n_seg):
            ang = 2.0 * math.pi * s / n_seg
            # Subtle organic ripple + slight meniscus at edge
            ripple = 0.0004 * math.sin(r * 110.0 + ang * 2.0) * (1.0 - t * 0.7)
            meniscus = 0.0006 * (t ** 4)
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z_base + ripple + meniscus)))
        rings.append(ring)

    for s in range(n_seg):
        s_next = (s + 1) % n_seg
        bm.faces.new((center, rings[0][s], rings[0][s_next]))

    for ri in range(n_rings - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for s in range(n_seg):
            s_next = (s + 1) % n_seg
            bm.faces.new((r0[s], r1[s], r1[s_next], r0[s_next]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BrothSurfaceMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("BrothSurface", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_broth)
    set_smooth_with_auto_normals(obj)
    return obj


def build_noodles(mat_noodle):
    """Build 8 coiled, folded wheat noodle strands emerging from the broth."""
    noodle_objs = []
    strand_configs = [
        # (center_x, center_y, rx, ry, rot_z, z_peak, phase, arc_span)
        (-0.015, -0.010, 0.038, 0.022, 0.30, 0.0688, 0.0, 2.8),
        (-0.008, -0.018, 0.035, 0.019, 0.55, 0.0676, 0.4, 2.7),
        (-0.022, -0.002, 0.033, 0.018, 0.05, 0.0668, 0.9, 2.6),
        (-0.006, 0.008, 0.035, 0.017, -0.35, 0.0682, 0.2, 2.7),
        (-0.020, 0.014, 0.029, 0.015, -0.65, 0.0665, 1.1, 2.5),
        (0.004, -0.024, 0.032, 0.016, 0.85, 0.0672, 0.7, 2.6),
        (-0.028, -0.014, 0.027, 0.014, 0.20, 0.0660, 1.4, 2.4),
        (-0.012, -0.004, 0.031, 0.016, -0.15, 0.0695, 0.5, 2.5),
    ]

    for idx, (cx, cy, rx, ry, rot_z, z_peak, phase, span) in enumerate(strand_configs):
        curve_data = bpy.data.curves.new(f"NoodleCurve_{idx}", type="CURVE")
        curve_data.dimensions = "3D"
        curve_data.resolution_u = 4
        curve_data.bevel_depth = 0.0023
        curve_data.bevel_resolution = 2
        curve_data.use_fill_caps = True

        spline = curve_data.splines.new("NURBS")
        n_pts = 11
        spline.points.add(n_pts - 1)

        cos_r, sin_r = math.cos(rot_z), math.sin(rot_z)
        for p in range(n_pts):
            t = p / (n_pts - 1)
            ang = -0.5 * span + t * span + phase * 0.2
            lx = rx * math.cos(ang) * (0.85 + 0.15 * math.sin(t * math.pi * 2.0))
            ly = ry * math.sin(ang)
            wx = cx + lx * cos_r - ly * sin_r
            wy = cy + lx * sin_r + ly * cos_r
            # Clamp inside bowl broth radius
            dist = math.hypot(wx, wy)
            if dist > 0.066:
                scale = 0.066 / dist
                wx *= scale
                wy *= scale
            # Arch gracefully out of broth in middle and dip below at ends
            arch = math.sin(t * math.pi)
            wave = 0.0012 * math.sin(t * math.pi * 3.0 + phase)
            wz = 0.0575 + (z_peak - 0.0575) * (arch ** 0.75) + wave
            spline.points[p].co = (wx, wy, wz, 1.0)

        spline.use_endpoint_u = True
        spline.order_u = 4

        c_obj = bpy.data.objects.new(f"Noodle_{idx}", curve_data)
        bpy.context.collection.objects.link(c_obj)

        # Convert curve to mesh so we can join & control normals/tris cleanly
        bpy.context.view_layer.objects.active = c_obj
        c_obj.select_set(True)
        bpy.ops.object.convert(target="MESH")
        c_obj.select_set(False)
        noodle_objs.append(c_obj)

    # Join all noodles into one object
    bpy.ops.object.select_all(action="DESELECT")
    for o in noodle_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = noodle_objs[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "NoodleStrands"
    joined.data.materials.append(mat_noodle)
    set_smooth_with_auto_normals(joined)
    return joined


def build_bok_choy_leaf(name, length=0.056, max_width=0.030, curl=0.010, thickness=0.0028):
    """Create a single fleshy, curved bok choy leaf with UV mapping."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    n_len = 8
    n_wid = 5  # across width: -1 .. 1

    top_grid = []
    bot_grid = []
    for i in range(n_len):
        v = i / (n_len - 1)
        # Width profile: narrow fleshy stem (v<0.35), wide rounded leaf blade (v~0.72), tapered tip
        if v < 0.35:
            half_w = max_width * (0.26 + 0.16 * (v / 0.35))
        else:
            bt = (v - 0.35) / 0.65
            half_w = max_width * (0.42 + 0.58 * math.sin(bt * math.pi * 0.85))
        # Natural upward/downward arch along length
        z_arch = math.sin(v * math.pi * 0.9) * 0.006 - (v ** 2.2) * curl
        y_pos = v * length

        row_top = []
        row_bot = []
        for j in range(n_wid):
            u = j / (n_wid - 1)
            lat = (u - 0.5) * 2.0  # -1 to 1
            x_pos = lat * half_w
            # Cupping: edges curl up slightly on stem, gently ruffled on blade
            cup = (lat ** 2) * (0.0038 * (1.0 - v * 0.4))
            ruffle = 0.0012 * math.sin(v * 14.0 + lat * 3.0) * max(0.0, v - 0.4)
            z_center = z_arch + cup + ruffle
            # Stem is thicker in center, thinner at leaf edges
            local_t = thickness * (1.0 - 0.68 * v) * (1.0 - 0.65 * (lat ** 2))
            local_t = max(local_t, 0.0007)

            vt = bm.verts.new((x_pos, y_pos, z_center + local_t * 0.5))
            vb = bm.verts.new((x_pos, y_pos, z_center - local_t * 0.5))
            row_top.append((vt, u, v))
            row_bot.append((vb, u, v))
        top_grid.append(row_top)
        bot_grid.append(row_bot)

    # Top and bottom faces
    for i in range(n_len - 1):
        for j in range(n_wid - 1):
            vt00, u00, v00 = top_grid[i][j]
            vt10, u10, v10 = top_grid[i + 1][j]
            vt11, u11, v11 = top_grid[i + 1][j + 1]
            vt01, u01, v01 = top_grid[i][j + 1]
            ft = bm.faces.new((vt00, vt01, vt11, vt10))
            ft.loops[0][uv_layer].uv = (u00, v00)
            ft.loops[1][uv_layer].uv = (u01, v01)
            ft.loops[2][uv_layer].uv = (u11, v11)
            ft.loops[3][uv_layer].uv = (u10, v10)

            vb00, _, _ = bot_grid[i][j]
            vb10, _, _ = bot_grid[i + 1][j]
            vb11, _, _ = bot_grid[i + 1][j + 1]
            vb01, _, _ = bot_grid[i][j + 1]
            fb = bm.faces.new((vb00, vb10, vb11, vb01))
            fb.loops[0][uv_layer].uv = (u00, v00)
            fb.loops[1][uv_layer].uv = (u10, v10)
            fb.loops[2][uv_layer].uv = (u11, v11)
            fb.loops[3][uv_layer].uv = (u01, v01)

    # Side perimeter walls
    for i in range(n_len - 1):
        # Left edge (j=0)
        f = bm.faces.new((top_grid[i][0][0], top_grid[i + 1][0][0], bot_grid[i + 1][0][0], bot_grid[i][0][0]))
        for lp in f.loops:
            lp[uv_layer].uv = (0.0, top_grid[i][0][2])
        # Right edge (j=n_wid-1)
        f = bm.faces.new((top_grid[i][-1][0], bot_grid[i][-1][0], bot_grid[i + 1][-1][0], top_grid[i + 1][-1][0]))
        for lp in f.loops:
            lp[uv_layer].uv = (1.0, top_grid[i][-1][2])

    for j in range(n_wid - 1):
        # Base stem cut (i=0)
        f = bm.faces.new((top_grid[0][j][0], bot_grid[0][j][0], bot_grid[0][j + 1][0], top_grid[0][j + 1][0]))
        for lp in f.loops:
            lp[uv_layer].uv = (top_grid[0][j][1], 0.0)
        # Tip edge (i=n_len-1)
        f = bm.faces.new((top_grid[-1][j][0], top_grid[-1][j + 1][0], bot_grid[-1][j + 1][0], bot_grid[-1][j][0]))
        for lp in f.loops:
            lp[uv_layer].uv = (top_grid[-1][j][1], 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_bok_choy_cluster(mat_bokchoy):
    """Place 3 layered bok choy leaves resting naturally on the right/back broth surface."""
    placements = [
        # (loc, rot_deg, length, width, curl)
        ((0.024, 0.002, 0.0625), (14.0, -6.0, -34.0), 0.052, 0.027, 0.008),
        ((0.030, 0.014, 0.0645), (17.0, 5.0, -66.0), 0.048, 0.025, 0.007),
        ((0.014, 0.018, 0.0635), (12.0, -10.0, 4.0), 0.046, 0.023, 0.006),
    ]
    leaves = []
    for idx, (loc, rot_deg, length, width, curl) in enumerate(placements):
        leaf = build_bok_choy_leaf(f"BokChoyLeaf_{idx}", length=length, max_width=width, curl=curl)
        leaf.location = loc
        leaf.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        leaves.append(leaf)

    bpy.ops.object.select_all(action="DESELECT")
    for o in leaves:
        o.select_set(True)
    bpy.context.view_layer.objects.active = leaves[0]
    bpy.ops.object.join()
    cluster = bpy.context.active_object
    cluster.name = "BokChoyLeaves"
    cluster.data.materials.append(mat_bokchoy)
    set_smooth_with_auto_normals(cluster)
    return cluster


def build_single_chopstick(name, length=0.242):
    """Build a tapered square-to-round bamboo chopstick along local X axis."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # 8-sided profile so it transitions smoothly from rounded-square handle to round tip
    n_sides = 8
    n_rings = 10
    rings = []

    for i in range(n_rings):
        v = i / (n_rings - 1)
        x = (v - 0.5) * length
        # Half-width tapers from 3.6 mm at handle (v=0) to 1.6 mm at tip (v=1)
        hw = 0.0036 * (1.0 - v) + 0.0016 * v
        # Squareness blends from 0.72 at handle to 0.0 (round) at tip
        sq = 0.72 * max(0.0, 1.0 - v * 1.4)

        ring = []
        for s in range(n_sides):
            ang = 2.0 * math.pi * s / n_sides + math.pi / n_sides
            ca, sa = math.cos(ang), math.sin(ang)
            # Superellipse-like blend between circle and chamfered square
            denom = (abs(ca) ** (2.0 + 3.0 * sq) + abs(sa) ** (2.0 + 3.0 * sq)) ** (1.0 / (2.0 + 3.0 * sq))
            r_eff = hw / max(denom, 1e-5)
            ring.append(bm.verts.new((x, r_eff * ca, r_eff * sa)))
        rings.append((ring, v))

    for i in range(n_rings - 1):
        r0, v0 = rings[i]
        r1, v1 = rings[i + 1]
        for s in range(n_sides):
            s_next = (s + 1) % n_sides
            f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
            f.loops[0][uv_layer].uv = (s / n_sides, v0)
            f.loops[1][uv_layer].uv = ((s + 1) / n_sides, v0)
            f.loops[2][uv_layer].uv = ((s + 1) / n_sides, v1)
            f.loops[3][uv_layer].uv = (s / n_sides, v1)

    # Cap ends
    f_back = bm.faces.new(list(reversed(rings[0][0])))
    for lp in f_back.loops:
        lp[uv_layer].uv = (0.5, 0.0)
    f_tip = bm.faces.new(rings[-1][0])
    for lp in f_tip.loops:
        lp[uv_layer].uv = (0.5, 1.0)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_chopsticks(mat_bamboo):
    """Place a pair of bamboo chopsticks resting cleanly on the bowl rim."""
    # Bowl rim top is at z = 0.0875, radius = 0.0915.
    # Place chopsticks across the back-left / upper rim chord so they rest flush on the rim
    # without clipping into the ceramic lip.
    cs1 = build_single_chopstick("Chopstick_1", length=0.242)
    cs1.location = (0.008, -0.044, 0.0901)
    cs1.rotation_euler = (0.0, 0.0, math.radians(-12.0))

    cs2 = build_single_chopstick("Chopstick_2", length=0.242)
    cs2.location = (0.012, -0.056, 0.0901)
    cs2.rotation_euler = (0.0, 0.0, math.radians(-16.5))

    bpy.ops.object.select_all(action="DESELECT")
    cs1.select_set(True)
    cs2.select_set(True)
    bpy.context.view_layer.objects.active = cs1
    bpy.ops.object.join()
    pair = bpy.context.active_object
    pair.name = "BambooChopsticks"
    pair.data.materials.append(mat_bamboo)
    set_smooth_with_auto_normals(pair)
    return pair


def setup_preview_scene_and_render(objects):
    """Render a warm 2700K turntable preview PNG (512x512) using Cycles CPU."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PREVIEW_PATH

    # Warm tabletop ground plane (excluded from GLB export!)
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "_PreviewGround"
    mat_ground = make_pbr_material("PreviewWoodGround", base_color=(0.36, 0.27, 0.20), roughness=0.72)
    ground.data.materials.append(mat_ground)

    # Warm 2700K key light + soft fill + rim light
    key_data = bpy.data.lights.new(name="WarmKeyLight", type="AREA")
    key_data.energy = 18.0
    key_data.color = (1.0, 0.80, 0.56)  # ~2700K warm tungsten
    key_data.size = 0.45
    key_obj = bpy.data.objects.new("WarmKeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.38, -0.42, 0.52)

    fill_data = bpy.data.lights.new(name="WarmFillLight", type="AREA")
    fill_data.energy = 6.5
    fill_data.color = (0.95, 0.86, 0.76)
    fill_data.size = 0.65
    fill_obj = bpy.data.objects.new("WarmFillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.45, -0.25, 0.36)

    rim_data = bpy.data.lights.new(name="WarmRimLight", type="AREA")
    rim_data.energy = 9.0
    rim_data.color = (1.0, 0.84, 0.62)
    rim_data.size = 0.35
    rim_obj = bpy.data.objects.new("WarmRimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.15, 0.45, 0.38)

    # Soft warm world background
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.16, 0.13, 0.10, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    # Camera angled 3/4 cozy tabletop view
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.24, -0.29, 0.24)
    scene.camera = cam_obj

    # Aim lights and camera at bowl center (0, 0, 0.055)
    target = Vector((0.0, -0.005, 0.052))
    for o in (key_obj, fill_obj, rim_obj, cam_obj):
        direction = target - o.location
        o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    bpy.ops.render.render(write_still=True)

    # Clean up preview-only objects before GLB export
    for o in (ground, key_obj, fill_obj, rim_obj, cam_obj):
        bpy.data.objects.remove(o, do_unlink=True)


def export_glb(prop_objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in prop_objects:
        o.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
        export_texcoords=True,
    )


def verify_glb(path):
    """Parse GLB header & JSON chunk to verify valid glTF 2.0 binary and count triangles."""
    with open(path, "rb") as f:
        data = f.read()

    magic, version, total_len = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert total_len == len(data), f"Length mismatch: {total_len} vs {len(data)}"

    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    assert chunk_type == 0x4E4F534A, "First chunk is not JSON"
    gltf_json = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))

    accessors = gltf_json.get("accessors", [])
    total_tris = 0
    for mesh in gltf_json.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if "indices" in prim:
                idx_acc = accessors[prim["indices"]]
                total_tris += idx_acc["count"] // 3
            else:
                pos_acc = accessors[prim["attributes"]["POSITION"]]
                total_tris += pos_acc["count"] // 3

    return {
        "file_size_bytes": len(data),
        "meshes": len(gltf_json.get("meshes", [])),
        "materials": len(gltf_json.get("materials", [])),
        "images": len(gltf_json.get("images", [])),
        "triangles": total_tris,
    }


def main():
    clear_scene()
    ensure_dirs()

    ceramic_tex = create_ceramic_texture()
    bamboo_tex = create_bamboo_texture()
    bokchoy_tex = create_bokchoy_texture()

    mat_ceramic = make_pbr_material("WarmSpeckledCeramic", image=ceramic_tex, roughness=0.26, specular=0.55)
    mat_broth = make_pbr_material("AmberBroth", base_color=(0.48, 0.24, 0.06), roughness=0.09, specular=0.62)
    mat_noodle = make_pbr_material("WheatNoodles", base_color=(0.93, 0.80, 0.48), roughness=0.44, specular=0.38)
    mat_bokchoy = make_pbr_material("BokChoyLeaf", image=bokchoy_tex, roughness=0.36, specular=0.45)
    mat_bamboo = make_pbr_material("BambooChopsticks", image=bamboo_tex, roughness=0.48, specular=0.42)

    bowl = build_bowl(mat_ceramic)
    broth = build_broth(mat_broth)
    noodles = build_noodles(mat_noodle)
    bok_choy = build_bok_choy_cluster(mat_bokchoy)
    chopsticks = build_chopsticks(mat_bamboo)

    prop_objects = [bowl, broth, noodles, bok_choy, chopsticks]

    # Compute combined bounding box for verification
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for o in prop_objects:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, wc.x)
            min_co.y = min(min_co.y, wc.y)
            min_co.z = min(min_co.z, wc.z)
            max_co.x = max(max_co.x, wc.x)
            max_co.y = max(max_co.y, wc.y)
            max_co.z = max(max_co.z, wc.z)

    dims = max_co - min_co
    print(f"[noodle_bowl_3d] Bounds min={tuple(round(v, 4) for v in min_co)} max={tuple(round(v, 4) for v in max_co)}")
    print(f"[noodle_bowl_3d] Dimensions (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")

    setup_preview_scene_and_render(prop_objects)
    export_glb(prop_objects)

    stats = verify_glb(GLB_PATH)
    print(f"[noodle_bowl_3d] GLB verified: {stats}")


if __name__ == "__main__":
    main()
