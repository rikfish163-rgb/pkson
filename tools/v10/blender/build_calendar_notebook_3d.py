"""Build Prop 14: calendar_notebook_3d.

Open warm unbleached-linen keepsake journal with subtle curved pages,
stitched spine, terracotta ribbon bookmark, and resting brass-clip pen.

Outputs:
- /home/dianrobot/pkson/game/assets/models/v10/calendar_notebook_3d.glb
- /home/dianrobot/pkson/build/v10/glb_previews/calendar_notebook_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Matrix, Vector, Euler

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/calendar_notebook_3d.glb"
OUT_PNG = "/home/dianrobot/pkson/build/v10/glb_previews/calendar_notebook_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color, roughness=0.6, metallic=0.0, specular=0.45):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    return mat


def create_materials():
    # Note: Blender Principled BSDF Base Color inputs are in linear RGB space.
    return {
        "linen": make_material("UnbleachedLinen", (0.28, 0.21, 0.14), roughness=0.88, metallic=0.0, specular=0.20),
        "linen_inner": make_material("LinenEndpaper", (0.22, 0.16, 0.11), roughness=0.84, metallic=0.0, specular=0.22),
        "stitch": make_material("LinenStitchThread", (0.58, 0.48, 0.35), roughness=0.76, metallic=0.0, specular=0.25),
        "paper": make_material("WarmCottonPaper", (0.86, 0.80, 0.68), roughness=0.78, metallic=0.0, specular=0.26),
        "paper_edge": make_material("PaperBlockEdge", (0.62, 0.53, 0.41), roughness=0.86, metallic=0.0, specular=0.20),
        "ribbon": make_material("TerracottaRibbon", (0.38, 0.07, 0.035), roughness=0.72, metallic=0.0, specular=0.35),
        "headband": make_material("WovenHeadband", (0.34, 0.06, 0.03), roughness=0.80, metallic=0.0, specular=0.25),
        "kraft_tab": make_material("KraftIndexTab", (0.44, 0.27, 0.14), roughness=0.82, metallic=0.0, specular=0.25),
        "pen_barrel": make_material("SageLacquerBarrel", (0.10, 0.16, 0.12), roughness=0.32, metallic=0.05, specular=0.60),
        "pen_grip": make_material("WarmCharcoalGrip", (0.06, 0.055, 0.05), roughness=0.44, metallic=0.05, specular=0.45),
        "brass": make_material("BrushedBrass", (0.76, 0.53, 0.18), roughness=0.26, metallic=0.92, specular=0.72),
    }


def add_bevel(obj, width=0.0012, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(30.0)
    mod.harden_normals = False
    return mod


def set_smooth(obj):
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True


def link_object(obj, collection):
    collection.objects.link(obj)
    return obj


def build_cover_board(name, side, mat, col):
    """Create left (side=-1) or right (side=1) hardcover board with slight open cant."""
    w = 0.142
    d = 0.208
    h = 0.0042
    gap_half = 0.007

    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    link_object(obj, col)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(w, d, h), verts=bm.verts)
    # Shift so inner edge starts at gap_half
    bmesh.ops.translate(bm, vec=(side * (gap_half + w * 0.5), 0.0, h * 0.5), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()

    # Very subtle upward tilt outward (~1.6 deg) so spine sits lowest
    tilt = math.radians(1.6) * (-side)
    obj.rotation_euler = (0.0, tilt, 0.0)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    obj.select_set(False)

    add_bevel(obj, width=0.0009, segments=2)
    set_smooth(obj)
    obj.data.materials.append(mat)
    return obj


def build_spine(mat, col):
    """Create curved spine strip bridging the left and right cover boards."""
    mesh = bpy.data.meshes.new("JournalSpine")
    obj = bpy.data.objects.new("JournalSpine", mesh)
    link_object(obj, col)

    bm = bmesh.new()
    segs_x = 10
    d = 0.2084
    h = 0.0044
    half_w = 0.012

    top_verts = []
    bot_verts = []
    for y_sign in (-1.0, 1.0):
        y = y_sign * d * 0.5
        row_top = []
        row_bot = []
        for i in range(segs_x + 1):
            t = i / segs_x
            x = -half_w + t * (2.0 * half_w)
            # Gentle downward cradle curve in the middle
            arch = -0.0012 * math.cos((t - 0.5) * math.pi)
            vb = bm.verts.new((x, y, max(0.0, 0.0012 + arch)))
            vt = bm.verts.new((x, y, 0.0012 + arch + h))
            row_bot.append(vb)
            row_top.append(vt)
        bot_verts.append(row_bot)
        top_verts.append(row_top)

    for i in range(segs_x):
        # Top face
        bm.faces.new((top_verts[0][i], top_verts[0][i + 1], top_verts[1][i + 1], top_verts[1][i]))
        # Bottom face
        bm.faces.new((bot_verts[1][i], bot_verts[1][i + 1], bot_verts[0][i + 1], bot_verts[0][i]))
        # Front/back rims
        bm.faces.new((bot_verts[0][i], bot_verts[0][i + 1], top_verts[0][i + 1], top_verts[0][i]))
        bm.faces.new((top_verts[1][i], top_verts[1][i + 1], bot_verts[1][i + 1], bot_verts[1][i]))

    # Side caps
    bm.faces.new((bot_verts[1][0], bot_verts[0][0], top_verts[0][0], top_verts[1][0]))
    bm.faces.new((bot_verts[0][-1], bot_verts[1][-1], top_verts[1][-1], top_verts[0][-1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mat)
    return obj


def build_spine_stitching(mat_stitch, mat_headband, col):
    """Create visible center-gutter saddle stitches, cover border stitches, and woven headbands."""
    mesh = bpy.data.meshes.new("SpineStitching")
    obj = bpy.data.objects.new("SpineStitching", mesh)
    link_object(obj, col)

    bm = bmesh.new()
    # 1. Center gutter binding stitches nestled in the valley between pages
    gutter_z = page_arch_z(0.0, 1.0) - 0.0002
    for yc in (-0.072, -0.044, -0.016, 0.016, 0.044, 0.072):
        ret = bmesh.ops.create_cube(bm, size=1.0)
        verts = ret["verts"]
        bmesh.ops.scale(bm, vec=(0.0014, 0.012, 0.0012), verts=verts)
        bmesh.ops.translate(bm, vec=(0.0, yc, gutter_z), verts=verts)

    # 2. Top-stitched linen border dashes along exposed front/back cover rims
    for side in (-1.0, 1.0):
        for y_sign in (-1.0, 1.0):
            y_pos = y_sign * 0.1005
            for i in range(9):
                xc = side * (0.018 + i * 0.014)
                u = min(1.0, (abs(xc) - 0.007) / 0.142)
                z_top = 0.0044 + u * 0.142 * math.sin(math.radians(1.6))
                ret = bmesh.ops.create_cube(bm, size=1.0)
                verts = ret["verts"]
                bmesh.ops.scale(bm, vec=(0.008, 0.0012, 0.0009), verts=verts)
                bmesh.ops.translate(bm, vec=(xc, y_pos, z_top), verts=verts)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    add_bevel(obj, width=0.00025, segments=1)
    set_smooth(obj)
    obj.data.materials.append(mat_stitch)

    # Woven headbands at top and bottom of spine
    hb_mesh = bpy.data.meshes.new("SpineHeadbands")
    hb_obj = bpy.data.objects.new("SpineHeadbands", hb_mesh)
    link_object(hb_obj, col)

    bm = bmesh.new()
    for y_sign in (-1.0, 1.0):
        ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        verts = ret["verts"]
        bmesh.ops.scale(bm, vec=(0.0085, 0.0022, 0.0022), verts=verts)
        bmesh.ops.translate(bm, vec=(0.0, y_sign * 0.0975, 0.0068), verts=verts)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(hb_mesh)
    bm.free()
    set_smooth(hb_obj)
    hb_obj.data.materials.append(mat_headband)
    return [obj, hb_obj]


def page_arch_z(u, side):
    """Height profile of the open page block from gutter (u=0) to fore-edge (u=1).

    Creates a realistic gull-wing open book curve.
    """
    # Base resting on cover board (~0.0045m)
    base = 0.0048 + 0.0036 * u  # outer board rises slightly or stays level
    # Open book arch peaks around u=0.22 and slopes gently to outer edge
    arch = 0.0175 * (math.sin(u * math.pi * 0.85) ** 0.78) * (1.0 - 0.18 * u)
    # Slight asymmetry between left (thicker read stack) and right
    thickness = 0.0115 if side < 0 else 0.0135
    # Gutter dip at u=0
    gutter_dip = 0.0055 * (1.0 - math.exp(-u * 9.0))
    return base + thickness * (1.0 - 0.12 * u) + arch * 0.55 + gutter_dip * 0.4


def build_page_block(name, side, mat_top, mat_edge, col):
    """Create curved left or right page stack with stepped fore-edge detail."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    link_object(obj, col)

    bm = bmesh.new()
    segs_u = 18
    segs_v = 10
    segs_z = 3  # subtle page-stack layering along the edges

    w = 0.133
    d = 0.196
    x_start = side * 0.0015
    x_end = side * (0.0015 + w)

    # Build a 3D grid (u across width, v along depth, k along thickness)
    grid = []
    for k in range(segs_z + 1):
        tk = k / segs_z
        layer = []
        for j in range(segs_v + 1):
            tv = j / segs_v
            y = -d * 0.5 + tv * d
            row = []
            for i in range(segs_u + 1):
                tu = i / segs_u
                # Slight step-in on upper layers at fore-edge for realistic page fan
                fan_offset = (1.0 - tk) * 0.0016 * (tu ** 2)
                x = x_start + (x_end - x_start) * tu - side * fan_offset
                z_bot = 0.0046 + 0.0032 * tu
                z_top = page_arch_z(tu, side)
                z = z_bot + (z_top - z_bot) * tk
                row.append(bm.verts.new((x, y, z)))
            layer.append(row)
        grid.append(layer)

    # Top faces (material 0 = paper)
    for j in range(segs_v):
        for i in range(segs_u):
            v00 = grid[segs_z][j][i]
            v10 = grid[segs_z][j][i + 1]
            v11 = grid[segs_z][j + 1][i + 1]
            v01 = grid[segs_z][j + 1][i]
            f = bm.faces.new((v00, v10, v11, v01) if side > 0 else (v00, v01, v11, v10))
            f.material_index = 0

    # Bottom faces (material 1 = paper_edge)
    for j in range(segs_v):
        for i in range(segs_u):
            v00 = grid[0][j][i]
            v10 = grid[0][j][i + 1]
            v11 = grid[0][j + 1][i + 1]
            v01 = grid[0][j + 1][i]
            f = bm.faces.new((v00, v01, v11, v10) if side > 0 else (v00, v10, v11, v01))
            f.material_index = 1

    # Outer fore-edge (i = segs_u)
    for k in range(segs_z):
        for j in range(segs_v):
            v00 = grid[k][j][segs_u]
            v01 = grid[k][j + 1][segs_u]
            v11 = grid[k + 1][j + 1][segs_u]
            v10 = grid[k + 1][j][segs_u]
            f = bm.faces.new((v00, v01, v11, v10) if side > 0 else (v00, v10, v11, v01))
            f.material_index = 1

    # Inner gutter edge (i = 0)
    for k in range(segs_z):
        for j in range(segs_v):
            v00 = grid[k][j][0]
            v01 = grid[k][j + 1][0]
            v11 = grid[k + 1][j + 1][0]
            v10 = grid[k + 1][j][0]
            f = bm.faces.new((v00, v10, v11, v01) if side > 0 else (v00, v01, v11, v10))
            f.material_index = 1

    # Top and bottom edges (j = 0 and j = segs_v)
    for k in range(segs_z):
        for i in range(segs_u):
            # j = 0 (front)
            v00 = grid[k][0][i]
            v10 = grid[k][0][i + 1]
            v11 = grid[k + 1][0][i + 1]
            v01 = grid[k + 1][0][i]
            f = bm.faces.new((v00, v10, v11, v01) if side > 0 else (v00, v01, v11, v10))
            f.material_index = 1

            # j = segs_v (back)
            v00 = grid[k][segs_v][i]
            v10 = grid[k][segs_v][i + 1]
            v11 = grid[k + 1][segs_v][i + 1]
            v01 = grid[k + 1][segs_v][i]
            f = bm.faces.new((v00, v01, v11, v10) if side > 0 else (v00, v10, v11, v01))
            f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mat_top)
    obj.data.materials.append(mat_edge)
    return obj


def build_lifted_sheet(mat_paper, col):
    """Create one gently curled top sheet on the right page for organic lived-in feel."""
    mesh = bpy.data.meshes.new("CurledTopSheet")
    obj = bpy.data.objects.new("CurledTopSheet", mesh)
    link_object(obj, col)

    bm = bmesh.new()
    segs_u = 18
    segs_v = 12
    w = 0.132
    d = 0.194
    x_start = 0.0018
    x_end = 0.0018 + w
    thick = 0.00045

    top_grid = []
    bot_grid = []
    for j in range(segs_v + 1):
        tv = j / segs_v
        y = -d * 0.5 + tv * d
        row_t = []
        row_b = []
        for i in range(segs_u + 1):
            tu = i / segs_u
            x = x_start + (x_end - x_start) * tu
            # Gentle curl up at the lower-right corner (tu near 1, tv near 0)
            corner_factor = (max(0.0, tu - 0.55) / 0.45) ** 1.8 * (max(0.0, 0.45 - tv) / 0.45) ** 1.6
            lift = 0.0008 + 0.0065 * corner_factor + 0.0010 * math.sin(tu * math.pi)
            z = page_arch_z(tu, 1.0) + lift
            row_b.append(bm.verts.new((x, y, z)))
            row_t.append(bm.verts.new((x, y, z + thick)))
        bot_grid.append(row_b)
        top_grid.append(row_t)

    for j in range(segs_v):
        for i in range(segs_u):
            bm.faces.new((top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]))
            bm.faces.new((bot_grid[j][i], bot_grid[j + 1][i], bot_grid[j + 1][i + 1], bot_grid[j][i + 1]))

    # Perimeter rim
    for i in range(segs_u):
        bm.faces.new((bot_grid[0][i], bot_grid[0][i + 1], top_grid[0][i + 1], top_grid[0][i]))
        bm.faces.new((top_grid[segs_v][i], top_grid[segs_v][i + 1], bot_grid[segs_v][i + 1], bot_grid[segs_v][i]))
    for j in range(segs_v):
        bm.faces.new((bot_grid[j][0], top_grid[j][0], top_grid[j + 1][0], bot_grid[j + 1][0]))
        bm.faces.new((top_grid[j][segs_u], bot_grid[j][segs_u], bot_grid[j + 1][segs_u], top_grid[j + 1][segs_u]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mat_paper)
    return obj


def build_kraft_tab(mat_tab, col):
    """Create a small warm kraft-paper index tab peeking from the right page edge."""
    mesh = bpy.data.meshes.new("KraftIndexTab")
    obj = bpy.data.objects.new("KraftIndexTab", mesh)
    link_object(obj, col)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.016, 0.022, 0.0007), verts=bm.verts)
    z_edge = page_arch_z(0.98, 1.0) - 0.0035
    bmesh.ops.translate(bm, vec=(0.136, 0.038, z_edge), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()

    add_bevel(obj, width=0.0003, segments=1)
    set_smooth(obj)
    obj.data.materials.append(mat_tab)
    return obj


def build_ribbon_bookmark(mat_ribbon, col):
    """Create a terracotta ribbon bookmark emerging from the spine and draping off the bottom."""
    mesh = bpy.data.meshes.new("TerracottaRibbon")
    obj = bpy.data.objects.new("TerracottaRibbon", mesh)
    link_object(obj, col)

    bm = bmesh.new()
    segs_len = 32
    ribbon_w = 0.0095
    ribbon_t = 0.00075

    # Path points from top of spine (y=+0.098), curving across left-center page, draping off bottom (y=-0.128)
    path_pts = []
    for i in range(segs_len + 1):
        t = i / segs_len
        y = 0.098 - t * 0.226
        # Gentle S-curve drifting onto the left page around x = -0.026 then out bottom
        x = -0.004 - 0.026 * math.sin(t * math.pi * 0.72) + 0.006 * math.sin(t * math.pi * 1.9)
        if y >= -0.098:
            tu = min(1.0, abs(x) / 0.133)
            z = page_arch_z(tu, -1.0) + 0.0006
        else:
            # Drape smoothly down to tabletop (z = 0.0008)
            drop_t = min(1.0, (-0.098 - y) / 0.022)
            z_edge = page_arch_z(min(1.0, abs(x) / 0.133), -1.0) + 0.0006
            # Smoothstep descent
            s = drop_t * drop_t * (3.0 - 2.0 * drop_t)
            z = z_edge * (1.0 - s) + 0.0008 * s
        path_pts.append(Vector((x, y, z)))

    top_rows = []
    bot_rows = []
    for i, p in enumerate(path_pts):
        if i < len(path_pts) - 1:
            tangent = (path_pts[i + 1] - p).normalized()
        else:
            tangent = (p - path_pts[i - 1]).normalized()
        side_vec = tangent.cross(Vector((0.0, 0.0, 1.0)))
        if side_vec.length < 1e-5:
            side_vec = Vector((1.0, 0.0, 0.0))
        else:
            side_vec.normalize()
        up_vec = side_vec.cross(tangent).normalized()

        # Swallowtail V-notch at the very last segment
        half_w = ribbon_w * 0.5
        if i == len(path_pts) - 1:
            # 3 vertices across width for V-notch
            p_l = p - side_vec * half_w
            p_m = p - tangent * 0.0055
            p_r = p + side_vec * half_w
            bot_rows.append([bm.verts.new(p_l), bm.verts.new(p_m), bm.verts.new(p_r)])
            top_rows.append([
                bm.verts.new(p_l + up_vec * ribbon_t),
                bm.verts.new(p_m + up_vec * ribbon_t),
                bm.verts.new(p_r + up_vec * ribbon_t),
            ])
        else:
            p_l = p - side_vec * half_w
            p_m = p
            p_r = p + side_vec * half_w
            bot_rows.append([bm.verts.new(p_l), bm.verts.new(p_m), bm.verts.new(p_r)])
            top_rows.append([
                bm.verts.new(p_l + up_vec * ribbon_t),
                bm.verts.new(p_m + up_vec * ribbon_t),
                bm.verts.new(p_r + up_vec * ribbon_t),
            ])

    for i in range(segs_len):
        for c in range(2):
            bm.faces.new((top_rows[i][c], top_rows[i][c + 1], top_rows[i + 1][c + 1], top_rows[i + 1][c]))
            bm.faces.new((bot_rows[i][c], bot_rows[i + 1][c], bot_rows[i + 1][c + 1], bot_rows[i][c + 1]))
        # Left & right edges
        bm.faces.new((bot_rows[i][0], top_rows[i][0], top_rows[i + 1][0], bot_rows[i + 1][0]))
        bm.faces.new((top_rows[i][2], bot_rows[i][2], bot_rows[i + 1][2], top_rows[i + 1][2]))

    # End caps
    for c in range(2):
        bm.faces.new((bot_rows[0][c], bot_rows[0][c + 1], top_rows[0][c + 1], top_rows[0][c]))
        bm.faces.new((top_rows[-1][c], top_rows[-1][c + 1], bot_rows[-1][c + 1], bot_rows[-1][c]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mat_ribbon)
    return obj


def add_lathe_part(bm, profile_rz, segments=20, mat_index=0):
    """Revolve a list of (r, z) points around the local Z axis into bm."""
    rings = []
    for r, z in profile_rz:
        if r <= 1e-6:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for s in range(segments):
                ang = (2.0 * math.pi * s) / segments
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for idx in range(len(rings) - 1):
        r0 = rings[idx]
        r1 = rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            for s in range(segments):
                f = bm.faces.new((r0[0], r1[s], r1[(s + 1) % segments]))
                f.material_index = mat_index
        elif len(r0) > 1 and len(r1) == 1:
            for s in range(segments):
                f = bm.faces.new((r0[s], r1[0], r0[(s + 1) % segments]))
                f.material_index = mat_index
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mat_index


def build_brass_clip_pen(mats, col):
    """Create a multi-part resting pen with brass clip, band, finial, and tip."""
    mesh = bpy.data.meshes.new("BrassClipPen")
    obj = bpy.data.objects.new("BrassClipPen", mesh)
    link_object(obj, col)

    bm = bmesh.new()
    segs = 20

    # Pen aligned along local Z from z=-0.070 (tail finial) to z=+0.072 (tip)
    # 0: pen_barrel, 1: brass, 2: pen_grip
    barrel_prof = [
        (0.0038, -0.064),
        (0.0048, -0.056),
        (0.0054, -0.020),
        (0.0055, 0.018),
    ]
    add_lathe_part(bm, barrel_prof, segs, mat_index=0)

    # Brass tail finial
    finial_prof = [
        (0.0000, -0.0695),
        (0.0030, -0.0690),
        (0.0041, -0.0665),
        (0.0038, -0.0640),
    ]
    add_lathe_part(bm, finial_prof, segs, mat_index=1)

    # Brass center ring
    ring_prof = [
        (0.0055, 0.018),
        (0.0058, 0.019),
        (0.0058, 0.0235),
        (0.0055, 0.0245),
    ]
    add_lathe_part(bm, ring_prof, segs, mat_index=1)

    # Warm charcoal grip section
    grip_prof = [
        (0.0053, 0.0245),
        (0.0049, 0.036),
        (0.0045, 0.048),
    ]
    add_lathe_part(bm, grip_prof, segs, mat_index=2)

    # Brass tip cone + dark writing tip
    cone_prof = [
        (0.0045, 0.048),
        (0.0033, 0.058),
        (0.0014, 0.067),
    ]
    add_lathe_part(bm, cone_prof, segs, mat_index=1)

    tip_prof = [
        (0.0014, 0.067),
        (0.0007, 0.0705),
        (0.0000, 0.0720),
    ]
    add_lathe_part(bm, tip_prof, segs, mat_index=2)

    # Brass pocket clip attached near tail (-0.061 to -0.014) on +X side
    clip_verts_info = [
        # (x_inner, x_outer, z_bot, z_top, half_w)
        (0.0045, 0.0068, -0.061, -0.057, 0.0016),
        (0.0066, 0.0080, -0.057, -0.020, 0.0014),
        (0.0062, 0.0076, -0.020, -0.014, 0.0011),
    ]
    for xi, xo, zb, zt, hw in clip_verts_info:
        ret = bmesh.ops.create_cube(bm, size=1.0)
        verts = ret["verts"]
        bmesh.ops.scale(bm, vec=(xo - xi, hw * 2.0, zt - zb), verts=verts)
        bmesh.ops.translate(bm, vec=((xi + xo) * 0.5, 0.0, (zb + zt) * 0.5), verts=verts)
        for v in verts:
            for f in v.link_faces:
                f.material_index = 1

    # Small brass ball at clip tip
    ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.0015)
    bmesh.ops.translate(bm, vec=(0.0065, 0.0, -0.014), verts=ret["verts"])
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mats["pen_barrel"])
    obj.data.materials.append(mats["brass"])
    obj.data.materials.append(mats["pen_grip"])

    # Orient pen horizontally, resting tangentially on the right-hand open page
    # Local Z points along XY diagonal; match local slope of page_arch_z around u=0.50
    u_mid = 0.50
    z_a = page_arch_z(u_mid - 0.12, 1.0)
    z_b = page_arch_z(u_mid + 0.12, 1.0)
    slope_rad = math.atan2(z_b - z_a, 0.24 * 0.133)
    obj.rotation_euler = (math.radians(90.0), -slope_rad * 0.55, math.radians(24.0))
    # Place on right page with barrel radius (0.0055m) + curled sheet offset resting directly on paper
    z_rest = page_arch_z(u_mid, 1.0) + 0.0058
    obj.location = (0.068, -0.016, z_rest)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.select_set(False)
    return obj


def normalize_prop_objects(objs):
    """Center X/Y and place lowest Z at Z = 0.0."""
    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))

    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            wv = obj.matrix_world @ v.co
            min_v.x = min(min_v.x, wv.x)
            min_v.y = min(min_v.y, wv.y)
            min_v.z = min(min_v.z, wv.z)
            max_v.x = max(max_v.x, wv.x)
            max_v.y = max(max_v.y, wv.y)
            max_v.z = max(max_v.z, wv.z)
        eval_obj.to_mesh_clear()

    cx = (min_v.x + max_v.x) * 0.5
    cy = (min_v.y + max_v.y) * 0.5
    dz = -min_v.z

    for obj in objs:
        obj.location.x -= cx
        obj.location.y -= cy
        obj.location.z += dz

    bpy.context.view_layer.update()
    return (max_v.x - min_v.x, max_v.y - min_v.y, max_v.z - min_v.z)


def count_triangles(objs):
    total_tris = 0
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


def export_glb(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview(filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath

    # Warm 2700K-balanced Filmic / AgX look
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Base Contrast"
    scene.view_settings.exposure = 0.25

    # Soft warm studio world
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    # Warm matte studio tabletop plane
    bpy.ops.mesh.primitive_plane_add(size=2.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "StudioGround"
    ground_mat = make_material("WarmTabletop", (0.29, 0.22, 0.16), roughness=0.72, metallic=0.0, specular=0.30)
    ground.data.materials.append(ground_mat)

    # 2700K Key light
    key_data = bpy.data.lights.new(name="Key2700K", type="AREA")
    key_data.energy = 14.0
    key_data.color = (1.0, 0.76, 0.50)
    key_data.size = 0.55
    key_obj = bpy.data.objects.new(name="Key2700K", object_data=key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (0.42, -0.45, 0.55)
    key_obj.rotation_euler = (math.radians(46), math.radians(15), math.radians(38))

    # Soft warm fill light
    fill_data = bpy.data.lights.new(name="FillWarm", type="AREA")
    fill_data.energy = 5.5
    fill_data.color = (0.95, 0.84, 0.72)
    fill_data.size = 0.85
    fill_obj = bpy.data.objects.new(name="FillWarm", object_data=fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (-0.50, -0.35, 0.40)
    fill_obj.rotation_euler = (math.radians(52), math.radians(-18), math.radians(-48))

    # Subtle rim light
    rim_data = bpy.data.lights.new(name="RimWarm", type="AREA")
    rim_data.energy = 4.0
    rim_data.color = (1.0, 0.82, 0.62)
    rim_data.size = 0.50
    rim_obj = bpy.data.objects.new(name="RimWarm", object_data=rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (-0.15, 0.52, 0.38)
    rim_obj.rotation_euler = (math.radians(-52), 0.0, math.radians(165))

    # Camera framed at cozy 3/4 tabletop angle
    cam_data = bpy.data.cameras.new(name="PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new(name="PreviewCam", object_data=cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.20, -0.33, 0.25)

    target = Vector((0.0, -0.005, 0.014))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def verify_glb_header(filepath):
    with open(filepath, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
    assert magic == b"glTF", f"Invalid glTF magic: {magic!r}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return length


def main():
    clear_scene()
    col = bpy.context.scene.collection
    mats = create_materials()

    objs = []
    objs.append(build_cover_board("CoverLeft", -1.0, mats["linen"], col))
    objs.append(build_cover_board("CoverRight", 1.0, mats["linen"], col))
    objs.append(build_spine(mats["linen"], col))
    objs.extend(build_spine_stitching(mats["stitch"], mats["headband"], col))
    objs.append(build_page_block("PagesLeft", -1.0, mats["paper"], mats["paper_edge"], col))
    objs.append(build_page_block("PagesRight", 1.0, mats["paper"], mats["paper_edge"], col))
    objs.append(build_lifted_sheet(mats["paper"], col))
    objs.append(build_kraft_tab(mats["kraft_tab"], col))
    objs.append(build_ribbon_bookmark(mats["ribbon"], col))
    objs.append(build_brass_clip_pen(mats, col))

    dims = normalize_prop_objects(objs)
    tris = count_triangles(objs)

    export_glb(objs, OUT_GLB)
    glb_bytes = verify_glb_header(OUT_GLB)
    render_preview(OUT_PNG)

    print(
        f"BUILT calendar_notebook_3d | dims=({dims[0]:.3f}, {dims[1]:.3f}, {dims[2]:.3f})m | "
        f"tris={tris} | glb_bytes={glb_bytes}"
    )


if __name__ == "__main__":
    main()
