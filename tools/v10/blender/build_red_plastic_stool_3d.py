#!/usr/bin/env python3
"""
Deterministic Blender 4.5.18 LTS builder for Prop 9: `red_plastic_stool_3d`.

Iconic Chinese night-stall molded terracotta-red plastic four-legged stackable
stool (大排档红塑料凳) with:
- Rounded-square ergonomic seat with rolled perimeter skirt & stacking lip
- Rounded center finger hole with smooth beveled inner rim
- Four flared C-channel molded legs with stacking shoulders & scuffed foot pads
- Under-seat radial/cross reinforcement ribs & inner leg-channel stiffening webs

Outputs:
- /home/dianrobot/pkson/game/assets/models/v10/red_plastic_stool_3d.glb
- /home/dianrobot/pkson/build/v10/glb_previews/red_plastic_stool_3d_preview.png
"""

from __future__ import annotations

import math
import os
import struct
from pathlib import Path
from typing import List, Sequence, Tuple

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO_ROOT = Path("/home/dianrobot/pkson")
GLB_OUT = REPO_ROOT / "game/assets/models/v10/red_plastic_stool_3d.glb"
PREVIEW_OUT = REPO_ROOT / "build/v10/glb_previews/red_plastic_stool_3d_preview.png"

# Normalized tabletop proportions (~0.30 m tall, ~0.27 m footprint)
STOOL_HEIGHT = 0.300
SEAT_HALF_W = 0.105
SEAT_CORNER_R = 0.028
HOLE_HALF_X = 0.024
HOLE_HALF_Y = 0.014
HOLE_CORNER_R = 0.011


def clear_scene() -> None:
    """Reset Blender scene completely."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_with_weighted_normals(obj: bpy.types.Object) -> None:
    """Enable smooth shading on all faces for clean molded plastic highlights."""
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()


def create_materials() -> Tuple[bpy.types.Material, bpy.types.Material, bpy.types.Material]:
    """Create grounded warm PBR Principled BSDF materials (zero harsh neon)."""
    # 1. Main molded terracotta-red polypropylene
    mat_main = bpy.data.materials.new(name="Mat_TerracottaRedPlastic")
    mat_main.use_nodes = True
    bsdf_main = mat_main.node_tree.nodes.get("Principled BSDF")
    bsdf_main.inputs["Base Color"].default_value = (0.455, 0.052, 0.026, 1.0)
    bsdf_main.inputs["Metallic"].default_value = 0.0
    bsdf_main.inputs["Roughness"].default_value = 0.36
    if "Specular IOR Level" in bsdf_main.inputs:
        bsdf_main.inputs["Specular IOR Level"].default_value = 0.52
    if "Coat Weight" in bsdf_main.inputs:
        bsdf_main.inputs["Coat Weight"].default_value = 0.10
        bsdf_main.inputs["Coat Roughness"].default_value = 0.25

    # 2. Inner ribs & recessed channels (slightly deeper matte tone for visual depth)
    mat_ribs = bpy.data.materials.new(name="Mat_TerracottaRedPlastic_Ribs")
    mat_ribs.use_nodes = True
    bsdf_ribs = mat_ribs.node_tree.nodes.get("Principled BSDF")
    bsdf_ribs.inputs["Base Color"].default_value = (0.375, 0.039, 0.019, 1.0)
    bsdf_ribs.inputs["Metallic"].default_value = 0.0
    bsdf_ribs.inputs["Roughness"].default_value = 0.48
    if "Specular IOR Level" in bsdf_ribs.inputs:
        bsdf_ribs.inputs["Specular IOR Level"].default_value = 0.45

    # 3. Scuffed foot pads (warm chalky worn plastic at ground contact)
    mat_feet = bpy.data.materials.new(name="Mat_TerracottaRedPlastic_ScuffedFeet")
    mat_feet.use_nodes = True
    bsdf_feet = mat_feet.node_tree.nodes.get("Principled BSDF")
    bsdf_feet.inputs["Base Color"].default_value = (0.510, 0.088, 0.052, 1.0)
    bsdf_feet.inputs["Metallic"].default_value = 0.0
    bsdf_feet.inputs["Roughness"].default_value = 0.72
    if "Specular IOR Level" in bsdf_feet.inputs:
        bsdf_feet.inputs["Specular IOR Level"].default_value = 0.35

    return mat_main, mat_ribs, mat_feet


def rounded_rect_point(theta: float, hx: float, hy: float, r: float) -> Tuple[float, float]:
    """Sample a point on a rounded rectangle centered at (0, 0) by ray angle theta."""
    r = min(r, hx * 0.98, hy * 0.98)
    cx = math.cos(theta)
    sy = math.sin(theta)
    # Ray-box intersection with inner core, then project onto corner circle if needed
    ix = hx - r
    iy = hy - r

    # Intersect ray (cx, sy) with outer box [-hx, hx] x [-hy, hy]
    tx = hx / abs(cx) if abs(cx) > 1e-8 else 1e9
    ty = hy / abs(sy) if abs(sy) > 1e-8 else 1e9
    t = min(tx, ty)
    px = cx * t
    py = sy * t

    # Clamp to inner rectangle and push out by radius r along radial from inner corner
    clamped_x = max(-ix, min(ix, px))
    clamped_y = max(-iy, min(iy, py))
    dx = px - clamped_x
    dy = py - clamped_y
    d = math.hypot(dx, dy)
    if d > 1e-8:
        return clamped_x + (dx / d) * r, clamped_y + (dy / d) * r
    return px, py


def build_seat_mesh(mat_main: bpy.types.Material) -> bpy.types.Object:
    """Build watertight squircle seat with rolled center finger hole and flared skirt."""
    bm = bmesh.new()
    n_seg = 48

    # Profile stations: (radial_blend_t, z_offset_from_top)
    # t=0.0 is inner finger hole perimeter; t=1.0 is outer seat perimeter
    stations: List[Tuple[float, float]] = [
        (0.000, -0.0110),  # 0: hole underside inner lip
        (0.000, -0.0045),  # 1: hole inner wall
        (0.025, -0.0005),  # 2: hole top bevel
        (0.140, 0.0014),   # 3: ergonomic seat crown inner
        (0.500, 0.0016),   # 4: ergonomic seat crown mid
        (0.860, 0.0002),   # 5: seat outer shoulder
        (0.975, -0.0028),  # 6: top edge bevel
        (1.005, -0.0085),  # 7: skirt upper
        (1.028, -0.0240),  # 8: skirt mid (flared for stacking)
        (1.044, -0.0305),  # 9: skirt bottom bead outer
        (1.032, -0.0330),  # 10: skirt bottom bead bottom
        (1.012, -0.0305),  # 11: skirt inner lip
        (0.970, -0.0060),  # 12: underside ceiling outer
        (0.065, -0.0065),  # 13: underside ceiling near hole
        (0.025, -0.0115),  # 14: hole underside bead
    ]

    rings: List[List[bmesh.types.BMVert]] = []
    for t, dz in stations:
        ring: List[bmesh.types.BMVert] = []
        for i in range(n_seg):
            theta = (2.0 * math.pi * i) / n_seg
            hx_in, hy_in = rounded_rect_point(theta, HOLE_HALF_X, HOLE_HALF_Y, HOLE_CORNER_R)
            hx_out, hy_out = rounded_rect_point(theta, SEAT_HALF_W, SEAT_HALF_W, SEAT_CORNER_R)
            x = hx_in + (hx_out - hx_in) * t
            y = hy_in + (hy_out - hy_in) * t
            z = STOOL_HEIGHT + dz
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    n_rings = len(rings)
    for r_idx in range(n_rings):
        r_curr = rings[r_idx]
        r_next = rings[(r_idx + 1) % n_rings]
        for i in range(n_seg):
            i_next = (i + 1) % n_seg
            bm.faces.new((r_curr[i], r_curr[i_next], r_next[i_next], r_next[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SeatPlateMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SeatPlate", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_main)
    set_smooth_with_weighted_normals(obj)
    return obj


def c_channel_profile(
    outer_r: float,
    flange_len: float,
    wall_t: float,
    arc_segs: int = 6,
) -> List[Tuple[float, float]]:
    """
    Generate a closed 2D C-channel cross-section in local leg coordinates.
    Local +X and +Y point outward toward the leg corner; channel opens toward (-X, -Y).
    Origin (0, 0) is the outer corner center of curvature.
    """
    pts: List[Tuple[float, float]] = []
    # Outer corner arc from 0 deg (+X) to 90 deg (+Y)
    for i in range(arc_segs + 1):
        a = (math.pi * 0.5) * (i / arc_segs)
        pts.append((outer_r * math.cos(a), outer_r * math.sin(a)))

    # +Y flange going inward along -X
    pts.append((-flange_len, outer_r))
    # Rounded tip of +Y flange
    pts.append((-flange_len - wall_t * 0.35, outer_r - wall_t * 0.5))
    pts.append((-flange_len, outer_r - wall_t))

    # Inner corner arc from 90 deg back to 0 deg
    inner_r = max(0.002, outer_r - wall_t)
    for i in range(arc_segs, -1, -1):
        a = (math.pi * 0.5) * (i / arc_segs)
        pts.append((inner_r * math.cos(a), inner_r * math.sin(a)))

    # +X flange going outward to tip along -Y
    pts.append((outer_r - wall_t, -flange_len))
    # Rounded tip of +X flange
    pts.append((outer_r - wall_t * 0.5, -flange_len - wall_t * 0.35))
    pts.append((outer_r, -flange_len))

    return pts


def build_legs_mesh(
    mat_main: bpy.types.Material, mat_feet: bpy.types.Material
) -> bpy.types.Object:
    """Build 4 flared molded C-channel legs with stacking shoulders and scuffed feet."""
    bm = bmesh.new()

    # Vertical stations: (z, corner_offset_xy, outer_r, flange_len, wall_t, is_foot)
    leg_stations: List[Tuple[float, float, float, float, float, bool]] = [
        (0.0000, 0.1235, 0.0110, 0.0165, 0.0052, True),   # 0: ground contact foot
        (0.0035, 0.1232, 0.0112, 0.0168, 0.0052, True),   # 1: foot collar bevel
        (0.0140, 0.1210, 0.0102, 0.0160, 0.0045, True),   # 2: top of scuffed foot
        (0.0160, 0.1205, 0.0102, 0.0162, 0.0044, False),  # 3: lower leg shaft
        (0.1100, 0.1070, 0.0115, 0.0190, 0.0045, False),  # 4: mid leg shaft
        (0.2150, 0.0920, 0.0130, 0.0225, 0.0046, False),  # 5: upper shaft
        (0.2480, 0.0875, 0.0136, 0.0242, 0.0048, False),  # 6: below stacking lug
        (0.2520, 0.0885, 0.0146, 0.0252, 0.0050, False),  # 7: stacking shoulder step
        (0.2680, 0.0862, 0.0148, 0.0258, 0.0050, False),  # 8: upper shoulder
        (0.2940, 0.0825, 0.0152, 0.0265, 0.0050, False),  # 9: tucked into seat underside
    ]

    # 4 corner quadrants rotated by 0, 90, 180, 270 degrees
    for q_idx in range(4):
        rot_angle = q_idx * (math.pi * 0.5)
        cos_a = math.cos(rot_angle)
        sin_a = math.sin(rot_angle)

        rings: List[List[bmesh.types.BMVert]] = []
        for z, c_xy, outer_r, flange_len, wall_t, _ in leg_stations:
            prof = c_channel_profile(outer_r, flange_len, wall_t, arc_segs=6)
            ring: List[bmesh.types.BMVert] = []
            for lx, ly in prof:
                wx_local = c_xy + lx
                wy_local = c_xy + ly
                wx = wx_local * cos_a - wy_local * sin_a
                wy = wx_local * sin_a + wy_local * cos_a
                ring.append(bm.verts.new((wx, wy, z)))
            rings.append(ring)

        n_prof = len(rings[0])
        for s_idx in range(len(rings) - 1):
            r0 = rings[s_idx]
            r1 = rings[s_idx + 1]
            mat_idx = 1 if leg_stations[s_idx][5] else 0
            for i in range(n_prof):
                i_next = (i + 1) % n_prof
                f = bm.faces.new((r0[i], r0[i_next], r1[i_next], r1[i]))
                f.material_index = mat_idx

        # Cap bottom (foot) and top (inside seat)
        f_bot = bm.faces.new(list(reversed(rings[0])))
        f_bot.material_index = 1
        f_top = bm.faces.new(rings[-1])
        f_top.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("LegsMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Legs", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_main)
    obj.data.materials.append(mat_feet)
    set_smooth_with_weighted_normals(obj)
    return obj


def add_rib_bar(
    bm: bmesh.types.BMVert,
    p0: Vector,
    p1: Vector,
    width: float,
    z_top: float,
    z_bot: float,
) -> None:
    """Add a beveled rectangular reinforcement rib between p0 and p1 in XY."""
    d = Vector((p1.x - p0.x, p1.y - p0.y, 0.0))
    length = d.length
    if length < 1e-6:
        return
    d.normalize()
    perp = Vector((-d.y, d.x, 0.0))

    hw = width * 0.5
    hw_bot = hw * 0.72  # slight draft angle like real injection molding

    # 4 corner verts at top, 4 at bottom
    v_t0 = bm.verts.new((p0.x + perp.x * hw, p0.y + perp.y * hw, z_top))
    v_t1 = bm.verts.new((p1.x + perp.x * hw, p1.y + perp.y * hw, z_top))
    v_t2 = bm.verts.new((p1.x - perp.x * hw, p1.y - perp.y * hw, z_top))
    v_t3 = bm.verts.new((p0.x - perp.x * hw, p0.y - perp.y * hw, z_top))

    v_b0 = bm.verts.new((p0.x + perp.x * hw_bot, p0.y + perp.y * hw_bot, z_bot))
    v_b1 = bm.verts.new((p1.x + perp.x * hw_bot, p1.y + perp.y * hw_bot, z_bot))
    v_b2 = bm.verts.new((p1.x - perp.x * hw_bot, p1.y - perp.y * hw_bot, z_bot))
    v_b3 = bm.verts.new((p0.x - perp.x * hw_bot, p0.y - perp.y * hw_bot, z_bot))

    bm.faces.new((v_t0, v_t1, v_t2, v_t3))
    bm.faces.new((v_b3, v_b2, v_b1, v_b0))
    bm.faces.new((v_t0, v_b0, v_b1, v_t1))
    bm.faces.new((v_t1, v_b1, v_b2, v_t2))
    bm.faces.new((v_t2, v_b2, v_b3, v_t3))
    bm.faces.new((v_t3, v_b3, v_b0, v_t0))


def build_ribs_mesh(mat_ribs: bpy.types.Material) -> bpy.types.Object:
    """Build under-seat radial/cross reinforcement ribs & inner leg-channel webs."""
    bm = bmesh.new()

    z_ceil = STOOL_HEIGHT - 0.0055
    z_rib_deep = STOOL_HEIGHT - 0.0175
    z_rib_mid = STOOL_HEIGHT - 0.0145

    # 1. Central reinforcement collar around the finger hole
    n_col = 32
    ring_in_t: List[bmesh.types.BMVert] = []
    ring_out_t: List[bmesh.types.BMVert] = []
    ring_in_b: List[bmesh.types.BMVert] = []
    ring_out_b: List[bmesh.types.BMVert] = []
    for i in range(n_col):
        theta = (2.0 * math.pi * i) / n_col
        ix, iy = rounded_rect_point(theta, HOLE_HALF_X + 0.005, HOLE_HALF_Y + 0.005, HOLE_CORNER_R + 0.003)
        ox, oy = rounded_rect_point(theta, HOLE_HALF_X + 0.010, HOLE_HALF_Y + 0.010, HOLE_CORNER_R + 0.005)
        ring_in_t.append(bm.verts.new((ix, iy, z_ceil)))
        ring_out_t.append(bm.verts.new((ox, oy, z_ceil)))
        ring_in_b.append(bm.verts.new((ix + (ox - ix) * 0.15, iy + (oy - iy) * 0.15, z_rib_deep)))
        ring_out_b.append(bm.verts.new((ox - (ox - ix) * 0.15, oy - (oy - iy) * 0.15, z_rib_deep)))

    for i in range(n_col):
        jn = (i + 1) % n_col
        bm.faces.new((ring_in_t[i], ring_out_t[i], ring_out_t[jn], ring_in_t[jn]))
        bm.faces.new((ring_in_b[jn], ring_out_b[jn], ring_out_b[i], ring_in_b[i]))
        bm.faces.new((ring_in_t[i], ring_in_t[jn], ring_in_b[jn], ring_in_b[i]))
        bm.faces.new((ring_out_t[jn], ring_out_t[i], ring_out_b[i], ring_out_b[jn]))

    # 2. Four diagonal X-ribs from collar out to the 4 leg corners
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            p0 = Vector((sx * 0.018, sy * 0.013, 0.0))
            p1 = Vector((sx * 0.088, sy * 0.088, 0.0))
            add_rib_bar(bm, p0, p1, width=0.0042, z_top=z_ceil, z_bot=z_rib_deep)

    # 3. Four orthogonal +-ribs from collar out to the seat skirt walls
    ortho_dirs = [
        (Vector((0.028, 0.0, 0.0)), Vector((0.102, 0.0, 0.0))),
        (Vector((-0.028, 0.0, 0.0)), Vector((-0.102, 0.0, 0.0))),
        (Vector((0.0, 0.018, 0.0)), Vector((0.0, 0.102, 0.0))),
        (Vector((0.0, -0.018, 0.0)), Vector((0.0, -0.102, 0.0))),
    ]
    for p0, p1 in ortho_dirs:
        add_rib_bar(bm, p0, p1, width=0.0038, z_top=z_ceil, z_bot=z_rib_mid)

    # 4. Inner leg-channel horizontal stiffening ribs (3 tiers per leg)
    leg_rib_tiers = [
        (0.080, 0.111, 0.016),
        (0.160, 0.099, 0.019),
        (0.235, 0.089, 0.022),
    ]
    for q_idx in range(4):
        rot_angle = q_idx * (math.pi * 0.5)
        cos_a = math.cos(rot_angle)
        sin_a = math.sin(rot_angle)
        for z_r, c_xy, flen in leg_rib_tiers:
            # Diagonal web bridging the two flanges inside the C-channel
            lx0, ly0 = c_xy + 0.006, c_xy - flen * 0.65
            lx1, ly1 = c_xy - flen * 0.65, c_xy + 0.006
            wx0 = lx0 * cos_a - ly0 * sin_a
            wy0 = lx0 * sin_a + ly0 * cos_a
            wx1 = lx1 * cos_a - ly1 * sin_a
            wy1 = lx1 * sin_a + ly1 * cos_a
            add_rib_bar(
                bm,
                Vector((wx0, wy0, 0.0)),
                Vector((wx1, wy1, 0.0)),
                width=0.0035,
                z_top=z_r + 0.0022,
                z_bot=z_r - 0.0022,
            )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("ReinforcementRibsMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("ReinforcementRibs", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_ribs)
    set_smooth_with_weighted_normals(obj)
    return obj


def export_glb(objs: Sequence[bpy.types.Object], out_path: Path) -> None:
    """Export only the stool objects to a clean glTF 2.0 binary (.glb)."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=False,
    )


def render_preview(out_path: Path) -> None:
    """Render a 512x512 warm 2700K studio preview PNG of the stool."""
    out_path.parent.mkdir(parents=True, exist_ok=True)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(out_path)

    # Color management: AgX or Filmic warm look
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.25

    # Warm dusk-interior world background (not pitch black)
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.045, 0.036, 0.030, 1.0)
    bg.inputs["Strength"].default_value = 0.9

    # Subtle warm tabletop ground plane for contact shadow
    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("PreviewFloorMat")
    floor_mat.use_nodes = True
    floor_bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    floor_bsdf.inputs["Base Color"].default_value = (0.075, 0.058, 0.046, 1.0)
    floor_bsdf.inputs["Roughness"].default_value = 0.78
    floor.data.materials.append(floor_mat)

    # Warm 2700K key light (3000K-2700K warm amber-white)
    bpy.ops.object.light_add(type="AREA", location=(0.55, -0.50, 0.72))
    key_light = bpy.context.active_object
    key_light.data.energy = 26.0
    key_light.data.size = 0.45
    key_light.data.color = (1.0, 0.78, 0.56)  # ~2700K warm incandescent
    direction = Vector((0.0, 0.0, 0.14)) - key_light.location
    key_light.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft warm fill light
    bpy.ops.object.light_add(type="AREA", location=(-0.55, -0.35, 0.45))
    fill_light = bpy.context.active_object
    fill_light.data.energy = 10.0
    fill_light.data.size = 0.75
    fill_light.data.color = (1.0, 0.85, 0.72)
    direction = Vector((0.0, 0.0, 0.14)) - fill_light.location
    fill_light.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Subtle rim light from behind to separate silhouette & highlight beveled skirt
    bpy.ops.object.light_add(type="AREA", location=(-0.25, 0.58, 0.48))
    rim_light = bpy.context.active_object
    rim_light.data.energy = 14.0
    rim_light.data.size = 0.40
    rim_light.data.color = (1.0, 0.82, 0.64)
    direction = Vector((0.0, 0.0, 0.16)) - rim_light.location
    rim_light.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Camera at 3/4 elevated angle showing finger hole, rolled skirt & flared C-legs
    bpy.ops.object.camera_add(location=(0.39, -0.43, 0.38))
    cam = bpy.context.active_object
    cam.data.lens = 50.0
    cam_dir = Vector((0.0, 0.0, 0.145)) - cam.location
    cam.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    bpy.ops.render.render(write_still=True)


def verify_and_report(objs: Sequence[bpy.types.Object], glb_path: Path) -> None:
    """Verify valid glTF binary header, bounding box, and exact triangle count."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))

    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        for v in mesh.vertices:
            wv = obj.matrix_world @ v.co
            min_v.x = min(min_v.x, wv.x)
            min_v.y = min(min_v.y, wv.y)
            min_v.z = min(min_v.z, wv.z)
            max_v.x = max(max_v.x, wv.x)
            max_v.y = max(max_v.y, wv.y)
            max_v.z = max(max_v.z, wv.z)
        eval_obj.to_mesh_clear()

    data = glb_path.read_bytes()
    magic, version, length = struct.unpack("<4sII", data[:12])
    assert magic == b"glTF", f"Invalid glTF magic: {magic!r}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == len(data), f"Length mismatch: {length} vs {len(data)}"
    assert 1500 <= total_tris <= 14000, f"Triangle budget out of range: {total_tris}"

    size_vec = max_v - min_v
    print(f"[VERIFIED] glTF={magic.decode()} v{version} bytes={len(data)} tris={total_tris}")
    print(
        f"[BOUNDS] min=({min_v.x:.4f}, {min_v.y:.4f}, {min_v.z:.4f}) "
        f"max=({max_v.x:.4f}, {max_v.y:.4f}, {max_v.z:.4f}) "
        f"size=({size_vec.x:.4f}, {size_vec.y:.4f}, {size_vec.z:.4f}) m"
    )


def main() -> None:
    clear_scene()
    mat_main, mat_ribs, mat_feet = create_materials()

    seat = build_seat_mesh(mat_main)
    legs = build_legs_mesh(mat_main, mat_feet)
    ribs = build_ribs_mesh(mat_ribs)
    stool_objs = [seat, legs, ribs]

    export_glb(stool_objs, GLB_OUT)
    verify_and_report(stool_objs, GLB_OUT)
    render_preview(PREVIEW_OUT)


if __name__ == "__main__":
    main()
