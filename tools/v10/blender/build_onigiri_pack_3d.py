#!/usr/bin/env python3
"""Deterministic Blender 4.5.18 LTS script for Prop 11: onigiri_pack_3d.

24h convenience-store triangular nori riceball wrapped in crisp
slightly-translucent triangular film with a warm terracotta pull-tab strip.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/onigiri_pack_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/onigiri_pack_3d_preview.png

Usage:
  blender --background --python tools/v10/blender/build_onigiri_pack_3d.py
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO_ROOT = Path("/home/dianrobot/pkson")
GLB_OUT = REPO_ROOT / "game/assets/models/v10/onigiri_pack_3d.glb"
PREVIEW_OUT = REPO_ROOT / "build/v10/glb_previews/onigiri_pack_3d_preview.png"

TARGET_HEIGHT_M = 0.19  # Tabletop hero prop within 0.16–0.38 m


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_with_auto_normals(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()


def make_principled_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.5,
    metallic: float = 0.0,
    alpha: float = 1.0,
    ior: float = 1.45,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.1,
    subsurface_weight: float = 0.0,
    noise_scale: float = 0.0,
    bump_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["IOR"].default_value = ior
    bsdf.inputs["Alpha"].default_value = alpha

    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if "Subsurface Weight" in bsdf.inputs and subsurface_weight > 0.0:
        bsdf.inputs["Subsurface Weight"].default_value = subsurface_weight
        if "Subsurface Scale" in bsdf.inputs:
            bsdf.inputs["Subsurface Scale"].default_value = 0.004

    if noise_scale > 0.0 and bump_strength > 0.0:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        tex_coord.location = (-500, -120)
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.location = (-300, -120)
        noise.inputs["Scale"].default_value = noise_scale
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.65

        bump = nt.nodes.new("ShaderNodeBump")
        bump.location = (-100, -120)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.002

        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if alpha < 0.999 and hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"

    return mat


def rounded_triangle_point(u: float, v: float, width: float, height: float, corner_r: float) -> tuple[float, float]:
    """Map normalized (u in [-1,1], v in [0,1]) to a plump rounded onigiri triangle."""
    # Triangle base at z=0, apex at z=height
    # Half-width tapers smoothly from base to apex
    half_w = (width * 0.5) * (1.0 - 0.86 * (v ** 1.15))
    x = u * half_w
    z = v * height

    # Soften corners by pulling extreme corners inward slightly
    edge_factor = abs(u)
    if v < 0.18 and edge_factor > 0.72:
        t = (0.18 - v) / 0.18 * (edge_factor - 0.72) / 0.28
        z += corner_r * 0.35 * t
        x *= 1.0 - 0.06 * t
    if v > 0.84:
        t = (v - 0.84) / 0.16
        z -= corner_r * 0.25 * (t ** 1.5)
    return x, z


def build_rice_core(mat: bpy.types.Material) -> bpy.types.Object:
    """Create plump hand-pressed triangular riceball core."""
    bm = bmesh.new()
    # Start from a subdivided UV sphere or icosphere and sculpt into a plump rounded triangle
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)

    width = 0.168
    height = 0.154
    depth = 0.068

    for v in bm.verts:
        nx, ny, nz = v.co.x, v.co.y, v.co.z
        # Map sphere coords to rounded triangle
        # Vertical t in [0, 1] from nz in [-1, 1]
        t_z = (nz + 1.0) * 0.5
        # Curve t_z slightly for fuller lower belly
        t_z = t_z ** 0.92

        # Triangle width envelope at height t_z
        tri_half_w = (width * 0.5) * (1.0 - 0.84 * (t_z ** 1.22))
        # Rounded base corners
        base_arch = 0.008 * math.sin(math.pi * min(1.0, max(0.0, (nx + 1.0) * 0.5)))
        x = nx * tri_half_w
        z = t_z * height + (1.0 - t_z) * base_arch

        # Plump thickness in Y, thicker near lower-middle, tapering toward edges
        belly = math.sin(math.pi * (0.12 + 0.78 * t_z))
        edge_taper = max(0.28, 1.0 - 0.55 * (abs(nx) ** 1.6))
        y = ny * (depth * 0.5) * (0.55 + 0.55 * belly) * edge_taper

        # Subtle organic rice-mound micro-undulation
        ripple = 0.0011 * math.sin(nx * 19.0 + nz * 15.0) * math.cos(ny * 17.0)
        v.co = Vector((x, y + ripple, z))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Onigiri_Rice_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Onigiri_Rice", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_with_auto_normals(obj)
    return obj


def build_nori_wrap(mat: bpy.types.Material) -> bpy.types.Object:
    """Create roasted nori seaweed sheet wrapping the riceball with realistic bottom-corner cutouts."""
    bm = bmesh.new()

    # Build a 2D grid wrapped around front, bottom, and back of the rice
    cols = 24
    rows = 30  # wraps from top-front -> bottom -> top-back

    width = 0.164
    height = 0.150
    half_d = 0.0355

    verts_grid: list[list[bmesh.types.BMVert]] = []
    for r in range(rows + 1):
        # s goes 0.0 (top front) -> 0.5 (bottom center) -> 1.0 (top back)
        s = r / rows
        row_verts = []
        for c in range(cols + 1):
            u = (c / cols) * 2.0 - 1.0  # -1..1

            if s <= 0.5:
                # Front face: top (v=0.95) down to bottom (v=0.04)
                v = 0.95 - (s / 0.5) * 0.91
                side = 1.0
            else:
                # Back face: bottom (v=0.04) up to top (v=0.95)
                v = 0.04 + ((s - 0.5) / 0.5) * 0.91
                side = -1.0

            # Nori narrows slightly at bottom corners so plump white rice peeks out
            corner_cut = 1.0 - 0.14 * ((1.0 - v) ** 2.2) * (abs(u) ** 1.8)
            tri_half_w = (width * 0.5) * (1.0 - 0.85 * (v ** 1.2)) * corner_cut
            x = u * tri_half_w

            # Follow rice belly contour
            belly = math.sin(math.pi * (0.10 + 0.80 * v))
            edge_taper = max(0.30, 1.0 - 0.55 * (abs(u) ** 1.6))
            y_mag = half_d * (0.55 + 0.55 * belly) * edge_taper

            # Smooth wrap around bottom edge (near s = 0.5)
            dist_bottom = abs(s - 0.5)
            if dist_bottom < 0.08:
                angle = (s - 0.5) / 0.08 * (math.pi * 0.5)
                y = -math.sin(angle) * y_mag
                z = 0.008 + 0.006 * (1.0 - math.cos(angle))
            else:
                y = side * y_mag
                z = v * height + 0.007

            # Slight crinkle along nori surface
            crinkle = 0.0007 * math.sin(u * 14.0 + s * 22.0)
            row_verts.append(bm.verts.new(Vector((x, y + side * crinkle, z))))
        verts_grid.append(row_verts)

    for r in range(rows):
        for c in range(cols):
            v1 = verts_grid[r][c]
            v2 = verts_grid[r][c + 1]
            v3 = verts_grid[r + 1][c + 1]
            v4 = verts_grid[r + 1][c]
            bm.faces.new((v1, v2, v3, v4))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    # Give nori subtle paper-thin thickness via solidify
    mesh = bpy.data.meshes.new("Onigiri_Nori_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Onigiri_Nori", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)

    solid = obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0014
    solid.offset = 1.0
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=solid.name)

    set_smooth_with_auto_normals(obj)
    return obj


def build_triangular_film_wrapper(mat_film: bpy.types.Material, mat_crimp: bpy.types.Material) -> list[bpy.types.Object]:
    """Create crisp slightly-translucent triangular outer wrapper with heat-sealed seams and corner ears."""
    objs: list[bpy.types.Object] = []

    # 1. Main crisp triangular film shell (front & back joined at crisp flanged edges)
    bm = bmesh.new()
    cols = 26
    rows = 24

    width = 0.198
    height = 0.178
    half_d = 0.0445

    front_grid: list[list[bmesh.types.BMVert]] = []
    back_grid: list[list[bmesh.types.BMVert]] = []

    for r in range(rows + 1):
        v = r / rows  # 0 at bottom seam, 1 at top peak
        f_row = []
        b_row = []
        for c in range(cols + 1):
            u = (c / cols) * 2.0 - 1.0  # -1..1

            # Triangular outer silhouette with crisp flat-ish heat-seal flange at edges
            tri_half_w = (width * 0.5) * (1.0 - 0.94 * (v ** 1.04))
            x = u * tri_half_w
            z = v * height

            # Inner bubble vs outer heat-seal margin
            edge_dist = min(1.0 - abs(u), v / 0.08 if v < 0.08 else 1.0, (1.0 - v) / 0.06 if v > 0.94 else 1.0)
            margin_blend = min(1.0, max(0.0, edge_dist / 0.14))
            smooth_blend = margin_blend * margin_blend * (3.0 - 2.0 * margin_blend)

            belly = math.sin(math.pi * (0.08 + 0.82 * v))
            # Film has slightly tauter, crisper planar facets than the soft rice
            y_offset = half_d * (0.48 + 0.52 * belly) * smooth_blend + 0.0012

            # Subtle crisp film tension crease radiating from center
            crease = 0.0008 * math.sin(u * 12.0 - v * 9.0) * smooth_blend

            f_row.append(bm.verts.new(Vector((x, y_offset + crease, z))))
            b_row.append(bm.verts.new(Vector((x, -y_offset - crease, z))))
        front_grid.append(f_row)
        back_grid.append(b_row)

    # Front faces
    for r in range(rows):
        for c in range(cols):
            bm.faces.new((front_grid[r][c], front_grid[r][c + 1], front_grid[r + 1][c + 1], front_grid[r + 1][c]))

    # Back faces (reversed winding)
    for r in range(rows):
        for c in range(cols):
            bm.faces.new((back_grid[r][c], back_grid[r + 1][c], back_grid[r + 1][c + 1], back_grid[r][c + 1]))

    # Stitch outer perimeter (left edge, right edge, bottom edge, top tip)
    for r in range(rows):
        bm.faces.new((front_grid[r][0], front_grid[r + 1][0], back_grid[r + 1][0], back_grid[r][0]))
        bm.faces.new((front_grid[r][cols], back_grid[r][cols], back_grid[r + 1][cols], front_grid[r + 1][cols]))
    for c in range(cols):
        bm.faces.new((front_grid[0][c], back_grid[0][c], back_grid[0][c + 1], front_grid[0][c + 1]))
        bm.faces.new((front_grid[rows][c], front_grid[rows][c + 1], back_grid[rows][c + 1], back_grid[rows][c]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Onigiri_Film_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    film_obj = bpy.data.objects.new("Onigiri_Film", mesh)
    bpy.context.collection.objects.link(film_obj)
    film_obj.data.materials.append(mat_film)
    set_smooth_with_auto_normals(film_obj)
    objs.append(film_obj)

    # 2. Left & Right folded corner ear-flaps (distinctive convenience-store wrapper silhouette)
    for side_sign, side_name in ((-1.0, "Left"), (1.0, "Right")):
        bm_ear = bmesh.new()
        ear_pts = [
            Vector((side_sign * 0.088, 0.002, 0.001)),
            Vector((side_sign * 0.104, 0.005, 0.003)),
            Vector((side_sign * 0.097, 0.008, 0.022)),
            Vector((side_sign * 0.082, 0.004, 0.018)),
        ]
        v_top = [bm_ear.verts.new(p) for p in ear_pts]
        v_bot = [bm_ear.verts.new(Vector((p.x, -p.y, p.z))) for p in ear_pts]
        bm_ear.faces.new(v_top)
        bm_ear.faces.new(list(reversed(v_bot)))
        for i in range(4):
            j = (i + 1) % 4
            bm_ear.faces.new((v_top[i], v_bot[i], v_bot[j], v_top[j]))
        bmesh.ops.recalc_face_normals(bm_ear, faces=bm_ear.faces)
        ear_mesh = bpy.data.meshes.new(f"Onigiri_FilmEar_{side_name}_Mesh")
        bm_ear.to_mesh(ear_mesh)
        bm_ear.free()

        ear_obj = bpy.data.objects.new(f"Onigiri_FilmEar_{side_name}", ear_mesh)
        bpy.context.collection.objects.link(ear_obj)
        ear_obj.data.materials.append(mat_crimp)
        set_smooth_with_auto_normals(ear_obj)
        objs.append(ear_obj)

    return objs


def build_terracotta_pull_tab(
    mat_terracotta: bpy.types.Material,
    mat_trim: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Create the iconic center terracotta tear-strip & top pull-tab."""
    objs: list[bpy.types.Object] = []

    height = 0.178
    half_d = 0.0456
    strip_half_w = 0.0095

    # 1. Center vertical tear strip wrapping front -> bottom -> back
    bm = bmesh.new()
    steps = 36
    cols = 4
    grid: list[list[bmesh.types.BMVert]] = []

    for i in range(steps + 1):
        # s in [0, 1]: 0 = top-front, 0.5 = bottom-center, 1.0 = top-back
        s = i / steps
        row = []
        for c in range(cols + 1):
            u = (c / cols) * 2.0 - 1.0
            x = u * strip_half_w

            if s <= 0.5:
                v = 1.0 - (s / 0.5) * 0.98
                side = 1.0
            else:
                v = 0.02 + ((s - 0.5) / 0.5) * 0.98
                side = -1.0

            edge_dist = min(1.0, v / 0.08 if v < 0.08 else 1.0, (1.0 - v) / 0.06 if v > 0.94 else 1.0)
            smooth_blend = edge_dist * edge_dist * (3.0 - 2.0 * edge_dist)
            belly = math.sin(math.pi * (0.08 + 0.82 * v))
            y_mag = half_d * (0.48 + 0.52 * belly) * smooth_blend + 0.0022

            dist_bottom = abs(s - 0.5)
            if dist_bottom < 0.07:
                angle = (s - 0.5) / 0.07 * (math.pi * 0.5)
                y = -math.sin(angle) * y_mag
                z = 0.0005 + 0.004 * (1.0 - math.cos(angle))
            else:
                y = side * y_mag
                z = v * height

            row.append(bm.verts.new(Vector((x, y, z))))
        grid.append(row)

    for i in range(steps):
        for c in range(cols):
            bm.faces.new((grid[i][c], grid[i][c + 1], grid[i + 1][c + 1], grid[i + 1][c]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Onigiri_PullStrip_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    strip_obj = bpy.data.objects.new("Onigiri_PullStrip", mesh)
    bpy.context.collection.objects.link(strip_obj)
    strip_obj.data.materials.append(mat_terracotta)

    solid = strip_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0009
    solid.offset = 1.0
    bpy.context.view_layer.objects.active = strip_obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
    set_smooth_with_auto_normals(strip_obj)
    objs.append(strip_obj)

    # 2. Raised top pull-tab grip at the apex (tilted slightly forward for tactile silhouette)
    bm_tab = bmesh.new()
    bmesh.ops.create_cube(bm_tab, size=1.0)
    for v in bm_tab.verts:
        # Taper slightly toward top of tab
        taper = 0.85 if v.co.z > 0 else 1.0
        v.co.x *= 0.021 * taper
        v.co.y *= 0.0024
        v.co.z *= 0.022
        v.co.z += 0.011
    bmesh.ops.bevel(
        bm_tab,
        geom=list(bm_tab.edges),
        offset=0.0009,
        segments=2,
        affect="EDGES",
    )
    bmesh.ops.recalc_face_normals(bm_tab, faces=bm_tab.faces)
    tab_mesh = bpy.data.meshes.new("Onigiri_PullTab_Top_Mesh")
    bm_tab.to_mesh(tab_mesh)
    bm_tab.free()

    tab_obj = bpy.data.objects.new("Onigiri_PullTab_Top", tab_mesh)
    bpy.context.collection.objects.link(tab_obj)
    tab_obj.location = Vector((0.0, 0.004, height - 0.008))
    tab_obj.rotation_euler = (math.radians(28.0), 0.0, 0.0)
    tab_obj.data.materials.append(mat_terracotta)
    set_smooth_with_auto_normals(tab_obj)
    objs.append(tab_obj)

    # 3. Thin cream-white border accents flanking the terracotta strip on the front
    for side_sign, side_name in ((-1.0, "L"), (1.0, "R")):
        bm_line = bmesh.new()
        line_steps = 16
        l_grid = []
        for i in range(line_steps + 1):
            v = 0.06 + (i / line_steps) * 0.88
            belly = math.sin(math.pi * (0.08 + 0.82 * v))
            edge_dist = min(1.0, v / 0.08 if v < 0.08 else 1.0, (1.0 - v) / 0.06 if v > 0.94 else 1.0)
            smooth_blend = edge_dist * edge_dist * (3.0 - 2.0 * edge_dist)
            y = half_d * (0.48 + 0.52 * belly) * smooth_blend + 0.0028
            z = v * 0.178
            x0 = side_sign * 0.0088
            x1 = side_sign * 0.0108
            v0 = bm_line.verts.new(Vector((min(x0, x1), y, z)))
            v1 = bm_line.verts.new(Vector((max(x0, x1), y, z)))
            l_grid.append((v0, v1))
        for i in range(line_steps):
            bm_line.faces.new((l_grid[i][0], l_grid[i][1], l_grid[i + 1][1], l_grid[i + 1][0]))
        bmesh.ops.recalc_face_normals(bm_line, faces=bm_line.faces)
        l_mesh = bpy.data.meshes.new(f"Onigiri_PullTab_Trim_{side_name}_Mesh")
        bm_line.to_mesh(l_mesh)
        bm_line.free()

        l_obj = bpy.data.objects.new(f"Onigiri_PullTab_Trim_{side_name}", l_mesh)
        bpy.context.collection.objects.link(l_obj)
        l_obj.data.materials.append(mat_trim)
        set_smooth_with_auto_normals(l_obj)
        objs.append(l_obj)

    return objs


def build_corner_sticker(mat_label: bpy.types.Material, mat_accent: bpy.types.Material) -> list[bpy.types.Object]:
    """Create a minimalist warm cream & terracotta geometric shelf sticker (zero text)."""
    objs: list[bpy.types.Object] = []

    # Curved patch conforming to lower-front face (outside the film)
    bm = bmesh.new()
    cols, rows = 6, 6
    x_min, x_max = -0.056, -0.022
    z_min, z_max = 0.024, 0.056
    half_d = 0.0445

    grid = []
    for r in range(rows + 1):
        tz = r / rows
        z = z_min + tz * (z_max - z_min)
        v = z / 0.178
        belly = math.sin(math.pi * (0.08 + 0.82 * v))
        row = []
        for c in range(cols + 1):
            tx = c / cols
            x = x_min + tx * (x_max - x_min)
            u = x / (0.099 * (1.0 - 0.94 * (v ** 1.04)))
            edge_dist = min(1.0 - abs(u), v / 0.08 if v < 0.08 else 1.0)
            smooth_blend = edge_dist * edge_dist * (3.0 - 2.0 * edge_dist)
            y = half_d * (0.48 + 0.52 * belly) * smooth_blend + 0.0030
            row.append(bm.verts.new(Vector((x, y, z))))
        grid.append(row)

    for r in range(rows):
        for c in range(cols):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Onigiri_Sticker_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    sticker_obj = bpy.data.objects.new("Onigiri_Sticker", mesh)
    bpy.context.collection.objects.link(sticker_obj)
    sticker_obj.data.materials.append(mat_label)
    solid = sticker_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0005
    solid.offset = 1.0
    bpy.context.view_layer.objects.active = sticker_obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
    set_smooth_with_auto_normals(sticker_obj)
    objs.append(sticker_obj)

    # Small terracotta header bar on the sticker
    bm_bar = bmesh.new()
    b_rows, b_cols = 2, 6
    z_b0, z_b1 = 0.047, 0.054
    b_grid = []
    for r in range(b_rows + 1):
        z = z_b0 + (r / b_rows) * (z_b1 - z_b0)
        v = z / 0.178
        belly = math.sin(math.pi * (0.08 + 0.82 * v))
        row = []
        for c in range(b_cols + 1):
            x = x_min + (c / b_cols) * (x_max - x_min)
            u = x / (0.099 * (1.0 - 0.94 * (v ** 1.04)))
            edge_dist = min(1.0 - abs(u), v / 0.08 if v < 0.08 else 1.0)
            smooth_blend = edge_dist * edge_dist * (3.0 - 2.0 * edge_dist)
            y = half_d * (0.48 + 0.52 * belly) * smooth_blend + 0.0038
            row.append(bm_bar.verts.new(Vector((x, y, z))))
        b_grid.append(row)

    for r in range(b_rows):
        for c in range(b_cols):
            bm_bar.faces.new((b_grid[r][c], b_grid[r][c + 1], b_grid[r + 1][c + 1], b_grid[r + 1][c]))

    bmesh.ops.recalc_face_normals(bm_bar, faces=bm_bar.faces)
    b_mesh = bpy.data.meshes.new("Onigiri_StickerAccent_Mesh")
    bm_bar.to_mesh(b_mesh)
    bm_bar.free()

    bar_obj = bpy.data.objects.new("Onigiri_StickerAccent", b_mesh)
    bpy.context.collection.objects.link(bar_obj)
    bar_obj.data.materials.append(mat_accent)
    set_smooth_with_auto_normals(bar_obj)
    objs.append(bar_obj)

    return objs


def normalize_and_center(target_height: float) -> tuple[Vector, Vector, int]:
    """Scale uniformly to target_height, center X/Y at 0, and rest base at Z=0."""
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    depsgraph = bpy.context.evaluated_depsgraph_get()

    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        for corner in eval_obj.bound_box:
            w = eval_obj.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    size = max_co - min_co
    scale = target_height / size.z if size.z > 1e-6 else 1.0
    center_base = Vector(((min_co.x + max_co.x) * 0.5, (min_co.y + max_co.y) * 0.5, min_co.z))

    for obj in meshes:
        obj.location = (obj.location - center_base) * scale
        obj.scale = obj.scale * scale

    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Recompute exact AABB & tri count
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    total_tris = 0
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        eval_mesh = eval_obj.to_mesh()
        eval_mesh.calc_loop_triangles()
        total_tris += len(eval_mesh.loop_triangles)
        eval_obj.to_mesh_clear()
        for corner in eval_obj.bound_box:
            w = eval_obj.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    return min_co, max_co, total_tris


def export_glb(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def render_warm_preview(path: Path, max_co: Vector) -> None:
    """Render a 512x512 warm 2700K studio preview PNG (does not affect exported GLB)."""
    scene = bpy.context.scene

    # Try EEVEE Next or Cycles CPU fallback
    available_engines = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    if "BLENDER_EEVEE_NEXT" in available_engines:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    elif "BLENDER_EEVEE" in available_engines:
        scene.render.engine = "BLENDER_EEVEE"
    else:
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 32

    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(path)

    # Warm ambient world (never pitch black)
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.11, 0.09, 1.0)
        bg.inputs["Strength"].default_value = 0.7

    # Cozy warm tabletop stage plane
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, -0.0002))
    stage = bpy.context.active_object
    mat_stage = make_principled_material(
        "Studio_WarmWood_Stage",
        base_color=(0.24, 0.17, 0.13, 1.0),
        roughness=0.72,
    )
    stage.data.materials.append(mat_stage)

    # 2700K Warm Key Light (area light)
    key_data = bpy.data.lights.new("WarmKey2700K", type="AREA")
    key_data.energy = 14.0
    key_data.color = (1.0, 0.76, 0.52)  # ~2700K warm tungsten
    key_data.size = 0.45
    key_obj = bpy.data.objects.new("WarmKey2700K", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.34, 0.38, 0.42)
    direction = Vector((0.0, 0.0, max_co.z * 0.45)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft warm fill light
    fill_data = bpy.data.lights.new("WarmFill", type="AREA")
    fill_data.energy = 5.5
    fill_data.color = (1.0, 0.86, 0.72)
    fill_data.size = 0.65
    fill_obj = bpy.data.objects.new("WarmFill", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.36, 0.25, 0.24)
    direction = Vector((0.0, 0.0, max_co.z * 0.45)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Rim light to highlight crisp translucent film edges
    rim_data = bpy.data.lights.new("WarmRim", type="AREA")
    rim_data.energy = 9.0
    rim_data.color = (1.0, 0.82, 0.62)
    rim_data.size = 0.35
    rim_obj = bpy.data.objects.new("WarmRim", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.22, -0.38, 0.32)
    direction = Vector((0.0, 0.0, max_co.z * 0.5)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Camera 3/4 cozy hero angle
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.24, 0.31, 0.17)
    target = Vector((0.0, 0.0, max_co.z * 0.48))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    clear_scene()

    # Grounded warm PBR materials
    mat_rice = make_principled_material(
        "Mat_Onigiri_Rice",
        base_color=(0.94, 0.90, 0.81, 1.0),
        roughness=0.64,
        subsurface_weight=0.25,
        noise_scale=95.0,
        bump_strength=0.18,
    )
    mat_nori = make_principled_material(
        "Mat_Onigiri_Nori",
        base_color=(0.022, 0.032, 0.018, 1.0),  # Deep roasted olive-charcoal seaweed
        roughness=0.80,
        noise_scale=140.0,
        bump_strength=0.26,
    )
    mat_film = make_principled_material(
        "Mat_Onigiri_Film",
        base_color=(0.94, 0.92, 0.87, 1.0),
        roughness=0.16,
        alpha=0.14,
        ior=1.50,
        coat_weight=0.35,
        coat_roughness=0.08,
    )
    mat_crimp = make_principled_material(
        "Mat_Onigiri_FilmCrimp",
        base_color=(0.96, 0.94, 0.89, 1.0),
        roughness=0.22,
        alpha=0.32,
        ior=1.49,
        coat_weight=0.5,
        coat_roughness=0.10,
    )
    mat_terracotta = make_principled_material(
        "Mat_Onigiri_TerracottaTab",
        base_color=(0.48, 0.12, 0.055, 1.0),  # Rich warm terracotta pull-tab strip
        roughness=0.40,
        coat_weight=0.15,
        coat_roughness=0.18,
    )
    mat_trim = make_principled_material(
        "Mat_Onigiri_TabTrim",
        base_color=(0.95, 0.91, 0.83, 1.0),
        roughness=0.42,
    )
    mat_sticker = make_principled_material(
        "Mat_Onigiri_StickerCream",
        base_color=(0.94, 0.89, 0.79, 1.0),
        roughness=0.55,
    )

    build_rice_core(mat_rice)
    build_nori_wrap(mat_nori)
    build_triangular_film_wrapper(mat_film, mat_crimp)
    build_terracotta_pull_tab(mat_terracotta, mat_trim)
    build_corner_sticker(mat_sticker, mat_terracotta)

    min_co, max_co, total_tris = normalize_and_center(TARGET_HEIGHT_M)
    export_glb(GLB_OUT)
    render_warm_preview(PREVIEW_OUT, max_co)

    # Verify GLB header
    glb_bytes = GLB_OUT.read_bytes()
    magic, version, length = struct.unpack("<4sII", glb_bytes[:12])
    size_vec = max_co - min_co
    print(
        f"GLB_OK path={GLB_OUT} bytes={len(glb_bytes)} magic={magic!r} v={version} "
        f"tris={total_tris} aabb_m=({size_vec.x:.3f}, {size_vec.y:.3f}, {size_vec.z:.3f}) "
        f"min_z={min_co.z:.5f}"
    )


if __name__ == "__main__":
    main()
