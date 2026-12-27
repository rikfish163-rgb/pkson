#!/usr/bin/env python3
"""Deterministic Blender 4.5.18 LTS builder for Prop 13: wooden_photo_frame_3d.

Builds a warm honey-oak tabletop wooden photo frame with:
  - 4 mitered honey-oak rails with stepped molding & procedural oak grain texture
  - Subtle glass pane with realistic gloss
  - Beveled cream cotton mat board (45-degree inner window bevel)
  - Warm sunset watercolor horizon print (procedural watercolor texture, zero text)
  - Recessed kraft MDF backing board with 4 brass swivel turn-buttons & screws
  - Brass hinge, angled honey-oak rear kickstand with foot pad, and linen ribbon

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/wooden_photo_frame_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/wooden_photo_frame_3d_preview.png

Usage:
  blender --background --python tools/v10/blender/build_wooden_photo_frame_3d.py
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector


SEED = 13
OUT_GLB = Path("/home/dianrobot/pkson/game/assets/models/v10/wooden_photo_frame_3d.glb")
OUT_PREVIEW = Path("/home/dianrobot/pkson/build/v10/glb_previews/wooden_photo_frame_3d_preview.png")

# Frame dimensions in meters (portrait 5x7 tabletop proportion)
FRAME_W = 0.176
FRAME_H = 0.226
RAIL_W = 0.020
RAIL_D = 0.018
RABBET_W = 0.005
RABBET_D = 0.008

OPEN_W = FRAME_W - 2.0 * RAIL_W
OPEN_H = FRAME_H - 2.0 * RAIL_W
INSERT_W = OPEN_W + 2.0 * RABBET_W - 0.001
INSERT_H = OPEN_H + 2.0 * RABBET_W - 0.001

MAT_WIN_W = 0.098
MAT_WIN_H = 0.144
MAT_THICK = 0.0020
MAT_BEVEL = 0.0022

TILT_DEG = 13.5


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c: np.ndarray) -> np.ndarray:
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def make_image_from_rgba(name: str, rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    """Create a packed Blender image from a float32 (H, W, 4) array in [0, 1]."""
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel())
    img.pack()
    return img


def fbm_noise_2d(rng: np.random.Generator, h: int, w: int, octaves: int = 4) -> np.ndarray:
    """Fast deterministic value-noise FBM in [0, 1] using numpy bilinear upsampling."""
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    for i in range(octaves):
        freq = 4 * (2 ** i)
        gh = max(2, min(h, freq))
        gw = max(2, min(w, freq))
        grid = rng.random((gh, gw), dtype=np.float32)
        ys = np.linspace(0, gh - 1, h, dtype=np.float32)
        xs = np.linspace(0, gw - 1, w, dtype=np.float32)
        y0 = np.floor(ys).astype(np.int32)
        x0 = np.floor(xs).astype(np.int32)
        y1 = np.minimum(y0 + 1, gh - 1)
        x1 = np.minimum(x0 + 1, gw - 1)
        fy = (ys - y0)[:, None]
        fx = (xs - x0)[None, :]
        fy = fy * fy * (3.0 - 2.0 * fy)
        fx = fx * fx * (3.0 - 2.0 * fx)
        v00 = grid[y0[:, None], x0[None, :]]
        v10 = grid[y1[:, None], x0[None, :]]
        v01 = grid[y0[:, None], x1[None, :]]
        v11 = grid[y1[:, None], x1[None, :]]
        interp = (v00 * (1 - fy) + v10 * fy) * (1 - fx) + (v01 * (1 - fy) + v11 * fy) * fx
        acc += interp * amp
        norm += amp
        amp *= 0.5
    return acc / max(norm, 1e-6)


def make_honey_oak_texture(rng: np.random.Generator, size: int = 512) -> bpy.types.Image:
    """Warm honey-oak wood grain texture with grain running along U (X)."""
    y = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None]
    x = np.linspace(0.0, 1.0, size, dtype=np.float32)[None, :]

    # Stretched noise for longitudinal oak fibers
    n_low = fbm_noise_2d(rng, size // 4, size // 16, octaves=3)
    n_low = np.repeat(np.repeat(n_low, 4, axis=0), 16, axis=1)[:size, :size]
    n_fine = fbm_noise_2d(rng, size, size // 8, octaves=2)
    n_fine = np.repeat(n_fine, 8, axis=1)[:size, :size]

    # Cathedral growth rings + fine pore streaks
    rings = 0.5 + 0.5 * np.sin((y * 18.0 + n_low * 3.8 + 0.25 * np.sin(x * math.pi * 2.0)) * math.pi)
    rings = rings ** 1.4
    pores = np.clip((n_fine - 0.58) * 3.2, 0.0, 1.0)

    # Honey-oak sRGB palette (rich warm amber-caramel oak)
    light = np.array([0.66, 0.41, 0.19], dtype=np.float32)
    mid = np.array([0.50, 0.28, 0.12], dtype=np.float32)
    dark = np.array([0.30, 0.15, 0.05], dtype=np.float32)

    t = np.clip(0.58 * rings + 0.42 * n_low, 0.0, 1.0)[..., None]
    rgb = mid * (1.0 - t) + light * t
    rgb = rgb * (1.0 - 0.42 * pores[..., None]) + dark * (0.42 * pores[..., None])

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    return make_image_from_rgba("HoneyOakAlbedo", rgba, "sRGB")


def make_watercolor_sunset_texture(rng: np.random.Generator, w: int = 512, h: int = 640) -> bpy.types.Image:
    """Warm sunset watercolor horizon print on textured cotton paper (zero text)."""
    # v=0 bottom, v=1 top in Blender image coordinates
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    paper = fbm_noise_2d(rng, h, w, octaves=4)
    wash = fbm_noise_2d(rng, h // 2, w // 2, octaves=4)
    wash = np.repeat(np.repeat(wash, 2, axis=0), 2, axis=1)[:h, :w]

    # Sky gradient (v >= 0.36)
    sky_t = np.clip((v - 0.36) / 0.64, 0.0, 1.0)
    col_sky_top = np.array([0.92, 0.78, 0.64], dtype=np.float32)      # warm cream-peach
    col_sky_mid = np.array([0.93, 0.56, 0.32], dtype=np.float32)      # rich apricot-amber
    col_sky_low = np.array([0.86, 0.36, 0.24], dtype=np.float32)      # warm coral-terracotta sunset

    sky = np.where(
        sky_t[..., None] > 0.45,
        col_sky_mid * (1.0 - (sky_t[..., None] - 0.45) / 0.55) + col_sky_top * ((sky_t[..., None] - 0.45) / 0.55),
        col_sky_low * (1.0 - sky_t[..., None] / 0.45) + col_sky_mid * (sky_t[..., None] / 0.45),
    )

    # Soft glowing sun disc near horizon
    sun_u, sun_v = 0.54, 0.48
    dist_sun = np.sqrt(((u - sun_u) * 1.0) ** 2 + ((v - sun_v) * (h / w)) ** 2)
    sun_glow = np.exp(-dist_sun * 7.5)[..., None]
    sun_core = np.clip(1.0 - dist_sun / 0.065, 0.0, 1.0) ** 1.8
    col_sun = np.array([1.00, 0.92, 0.74], dtype=np.float32)
    sky = sky * (1.0 - 0.45 * sun_glow) + col_sun * (0.45 * sun_glow)
    sky = sky * (1.0 - 0.75 * sun_core[..., None]) + col_sun * (0.75 * sun_core[..., None])

    # Watercolor cloud blooms
    cloud_mask = np.clip((wash - 0.52) * 2.4, 0.0, 1.0) * np.clip((v - 0.42) / 0.35, 0.0, 1.0)
    col_cloud = np.array([0.97, 0.83, 0.71], dtype=np.float32)
    canvas = sky * (1.0 - 0.35 * cloud_mask[..., None]) + col_cloud * (0.35 * cloud_mask[..., None])

    # Distant misty mountain ridge 1 (further, warmer mauve-taupe)
    ridge1 = 0.44 + 0.055 * np.sin(u * 4.2 + 0.7) + 0.025 * np.cos(u * 9.5) + 0.025 * (wash - 0.5)
    m1_mask = np.clip((ridge1 - v) * 45.0, 0.0, 1.0) * np.clip((v - 0.34) * 60.0, 0.0, 1.0)
    col_m1 = np.array([0.48, 0.33, 0.34], dtype=np.float32)
    canvas = canvas * (1.0 - 0.78 * m1_mask[..., None]) + col_m1 * (0.78 * m1_mask[..., None])

    # Closer hill ridge 2 (warm dusty umber-plum)
    ridge2 = 0.39 + 0.038 * np.cos(u * 5.1 - 0.4) + 0.018 * np.sin(u * 11.0 + 1.2) + 0.02 * (wash - 0.5)
    m2_mask = np.clip((ridge2 - v) * 55.0, 0.0, 1.0) * np.clip((v - 0.35) * 70.0, 0.0, 1.0)
    col_m2 = np.array([0.33, 0.21, 0.22], dtype=np.float32)
    canvas = canvas * (1.0 - 0.88 * m2_mask[..., None]) + col_m2 * (0.88 * m2_mask[..., None])

    # Calm reflective water band (v in [0.14, 0.36])
    water_mask = np.clip((0.365 - v) * 65.0, 0.0, 1.0) * np.clip((v - 0.13) * 35.0, 0.0, 1.0)
    water_t = np.clip((0.36 - v) / 0.22, 0.0, 1.0)
    col_water_far = np.array([0.78, 0.42, 0.30], dtype=np.float32)
    col_water_near = np.array([0.46, 0.30, 0.28], dtype=np.float32)
    water_col = col_water_far * (1.0 - water_t[..., None]) + col_water_near * water_t[..., None]

    # Sun reflection shimmer on water
    ripple = 0.5 + 0.5 * np.sin(v * 180.0 + wash * 6.0)
    sun_path = np.exp(-np.abs(u - sun_u) / (0.045 + 0.10 * water_t)) * ripple
    water_col = water_col * (1.0 - 0.65 * sun_path[..., None]) + col_sun * (0.65 * sun_path[..., None])
    canvas = canvas * (1.0 - water_mask[..., None]) + water_col * water_mask[..., None]

    # Warm foreground shoreline / meadow (v < 0.16)
    shore_h = 0.145 + 0.025 * np.sin(u * 3.8 + 1.5) + 0.018 * (wash - 0.5)
    shore_mask = np.clip((shore_h - v) * 50.0, 0.0, 1.0)
    col_shore = np.array([0.36, 0.28, 0.22], dtype=np.float32)
    col_shore_warm = np.array([0.49, 0.37, 0.25], dtype=np.float32)
    shore_col = col_shore * (1.0 - wash[..., None]) + col_shore_warm * wash[..., None]
    canvas = canvas * (1.0 - shore_mask[..., None]) + shore_col * shore_mask[..., None]

    # Watercolor paper grain & subtle pigment granulation
    paper_mod = 0.94 + 0.10 * paper[..., None]
    canvas = np.clip(canvas * paper_mod, 0.0, 1.0)

    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = canvas
    return make_image_from_rgba("WatercolorSunsetPrint", rgba, "sRGB")


def make_paper_texture(
    rng: np.random.Generator, name: str, base_rgb: tuple[float, float, float], variation: float = 0.045, size: int = 256
) -> bpy.types.Image:
    n = fbm_noise_2d(rng, size, size, octaves=4)
    base = np.array(base_rgb, dtype=np.float32)[None, None, :]
    rgb = np.clip(base + (n[..., None] - 0.5) * variation, 0.0, 1.0)
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = rgb
    return make_image_from_rgba(name, rgba, "sRGB")


def create_image_material(
    name: str,
    image: bpy.types.Image,
    roughness: float = 0.5,
    specular: float = 0.5,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.2,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image

    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = specular
    bsdf.inputs["Coat Weight"].default_value = coat_weight
    bsdf.inputs["Coat Roughness"].default_value = coat_roughness

    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def create_simple_material(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
    alpha: float = 1.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.05,
    ior: float = 1.45,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    bsdf.inputs["Coat Weight"].default_value = coat_weight
    bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    bsdf.inputs["IOR"].default_value = ior
    if alpha < 0.999:
        mat.blend_method = "BLEND"
    return mat


def add_bevel_and_smooth(obj: bpy.types.Object, width: float = 0.0010, segments: int = 2) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = width
    bev.segments = segments
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(32.0)
    bev.harden_normals = False
    bev.use_clamp_overlap = True

    wn = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    wn.keep_sharp = True


def assign_box_uv(bm: bmesh.types.BMesh, grain_axis: str = "X", scale: float = 6.0) -> None:
    """Assign clean box-projected UVs with grain running along `grain_axis` ('X' or 'Z')."""
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if grain_axis == "X":
                if ay >= ax and ay >= az:
                    u, v = co.x * scale, co.z * scale
                elif az >= ax and az >= ay:
                    u, v = co.x * scale, co.y * scale
                else:
                    u, v = co.y * scale, co.z * scale
            else:  # grain along Z (vertical rails & kickstand)
                if ay >= ax and ay >= az:
                    u, v = co.z * scale, co.x * scale
                elif ax >= ay and ax >= az:
                    u, v = co.z * scale, co.y * scale
                else:
                    u, v = co.x * scale, co.y * scale
            loop[uv_layer].uv = (u + 0.5, v + 0.5)


def build_mitered_rail(
    name: str,
    side: str,
    mat: bpy.types.Material,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    """Build one of 4 mitered oak rails ('top', 'bottom', 'left', 'right') in local frame space.

    Local frame space:
      X: width (-FRAME_W/2 .. +FRAME_W/2)
      Y: depth (-RAIL_D/2 front .. +RAIL_D/2 back)
      Z: height (0 bottom .. FRAME_H top)
    """
    hw = FRAME_W * 0.5
    iw = OPEN_W * 0.5
    rw = iw + RABBET_W
    yf = -RAIL_D * 0.5
    yb = RAIL_D * 0.5
    yr = yb - RABBET_D  # rabbet step depth

    # Build horizontal rail along X first (as 'bottom' or 'top'), or vertical along Z ('left'/'right')
    # Cross-section in (perp_outer_to_inner, y_front_to_back)
    # Using a stepped molding profile with outer chamfer and rear rabbet:
    # Points ordered counter-clockwise in (s_inward, y):
    #   outer edge at s=0, inner edge at s=RAIL_W
    #   front at yf, back at yb
    profile_pts = [
        (0.0, yf + 0.0022),        # 0: outer front chamfer start
        (0.0022, yf),              # 1: outer front face
        (RAIL_W - 0.0025, yf),     # 2: inner front lip before step
        (RAIL_W - 0.0012, yf + 0.0018),  # 3: subtle inner cove step
        (RAIL_W, yf + 0.0024),     # 4: inner opening front
        (RAIL_W, yr),              # 5: inner opening to rabbet shelf
        (RAIL_W - RABBET_W, yr),   # 6: rabbet shelf
        (RAIL_W - RABBET_W, yb),   # 7: rabbet back wall
        (0.0, yb),                 # 8: outer back corner
    ]

    bm = bmesh.new()
    if side in ("bottom", "top"):
        z_outer = 0.0 if side == "bottom" else FRAME_H
        sign_z = 1.0 if side == "bottom" else -1.0
        verts_start = []
        verts_end = []
        for s, y in profile_pts:
            z = z_outer + sign_z * s
            x_left = -hw + s
            x_right = hw - s
            verts_start.append(bm.verts.new((x_left, y, z)))
            verts_end.append(bm.verts.new((x_right, y, z)))
        grain_axis = "X"
    else:
        x_outer = -hw if side == "left" else hw
        sign_x = 1.0 if side == "left" else -1.0
        verts_start = []
        verts_end = []
        for s, y in profile_pts:
            x = x_outer + sign_x * s
            z_bot = s
            z_top = FRAME_H - s
            verts_start.append(bm.verts.new((x, y, z_bot)))
            verts_end.append(bm.verts.new((x, y, z_top)))
        grain_axis = "Z"

    n = len(profile_pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((verts_start[i], verts_start[j], verts_end[j], verts_end[i]))
    bm.faces.new(verts_start[::-1])
    bm.faces.new(verts_end)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_box_uv(bm, grain_axis=grain_axis, scale=5.5)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    add_bevel_and_smooth(obj, width=0.0008, segments=2)
    return obj


def build_beveled_mat_board(mat: bpy.types.Material, parent: bpy.types.Object, y_front: float) -> bpy.types.Object:
    """Build passe-partout mat board with 45-degree beveled inner cutout."""
    bm = bmesh.new()
    zc = FRAME_H * 0.5
    ohw, ohh = INSERT_W * 0.5, INSERT_H * 0.5
    ihw, ihh = MAT_WIN_W * 0.5, MAT_WIN_H * 0.5
    yf = y_front
    yb = y_front + MAT_THICK

    # Outer ring front & back
    out_f = [
        bm.verts.new((-ohw, yf, zc - ohh)),
        bm.verts.new((ohw, yf, zc - ohh)),
        bm.verts.new((ohw, yf, zc + ohh)),
        bm.verts.new((-ohw, yf, zc + ohh)),
    ]
    out_b = [
        bm.verts.new((-ohw, yb, zc - ohh)),
        bm.verts.new((ohw, yb, zc - ohh)),
        bm.verts.new((ohw, yb, zc + ohh)),
        bm.verts.new((-ohw, yb, zc + ohh)),
    ]
    # Inner window front (wider) & back (tighter) -> 45-deg bevel
    in_f = [
        bm.verts.new((-ihw - MAT_BEVEL, yf, zc - ihh - MAT_BEVEL)),
        bm.verts.new((ihw + MAT_BEVEL, yf, zc - ihh - MAT_BEVEL)),
        bm.verts.new((ihw + MAT_BEVEL, yf, zc + ihh + MAT_BEVEL)),
        bm.verts.new((-ihw - MAT_BEVEL, yf, zc + ihh + MAT_BEVEL)),
    ]
    in_b = [
        bm.verts.new((-ihw, yb, zc - ihh)),
        bm.verts.new((ihw, yb, zc - ihh)),
        bm.verts.new((ihw, yb, zc + ihh)),
        bm.verts.new((-ihw, yb, zc + ihh)),
    ]

    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((out_f[i], out_f[j], in_f[j], in_f[i]))  # front face
        bm.faces.new((in_b[i], in_b[j], out_b[j], out_b[i]))  # back face
        bm.faces.new((out_b[i], out_b[j], out_f[j], out_f[i]))  # outer rim
        bm.faces.new((in_f[i], in_f[j], in_b[j], in_b[i]))  # beveled inner lip

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_box_uv(bm, grain_axis="X", scale=5.0)

    mesh = bpy.data.meshes.new("MatBoard")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("MatBoard", mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    add_bevel_and_smooth(obj, width=0.0003, segments=1)
    return obj


def build_planar_insert(
    name: str,
    width: float,
    height: float,
    thick: float,
    y_front: float,
    mat: bpy.types.Material,
    parent: bpy.types.Object,
    map_uv_to_mat_window: bool = False,
) -> bpy.types.Object:
    """Build a thin rectangular plate (glass, watercolor print, or backing board)."""
    bm = bmesh.new()
    zc = FRAME_H * 0.5
    hw, hh = width * 0.5, height * 0.5
    yf, yb = y_front, y_front + thick

    vf = [
        bm.verts.new((-hw, yf, zc - hh)),
        bm.verts.new((hw, yf, zc - hh)),
        bm.verts.new((hw, yf, zc + hh)),
        bm.verts.new((-hw, yf, zc + hh)),
    ]
    vb = [
        bm.verts.new((-hw, yb, zc - hh)),
        bm.verts.new((hw, yb, zc - hh)),
        bm.verts.new((hw, yb, zc + hh)),
        bm.verts.new((-hw, yb, zc + hh)),
    ]
    bm.faces.new(vf[::-1])  # front (-Y)
    bm.faces.new(vb)        # back (+Y)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((vf[i], vf[j], vb[j], vb[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.verify()
    if map_uv_to_mat_window:
        # Map the visible watercolor artwork cleanly across the mat window + slight bleed
        span_w = MAT_WIN_W * 1.08
        span_h = MAT_WIN_H * 1.08
        for face in bm.faces:
            for loop in face.loops:
                co = loop.vert.co
                u = (co.x / span_w) + 0.5
                v = ((co.z - zc) / span_h) + 0.5
                loop[uv_layer].uv = (u, v)
    else:
        assign_box_uv(bm, grain_axis="X", scale=5.0)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build_turn_button(
    idx: int,
    pos: tuple[float, float, float],
    rot_y_deg: float,
    mat: bpy.types.Material,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    """Build a small brass swivel turn-button clip & dome screw on the rear backing."""
    bm = bmesh.new()
    # Small paddle tab in XZ plane (extruded along +Y)
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.007, 0.0018, 0.017), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0.0, 0.0009, -0.0045), verts=bm.verts)

    # Small dome screw head on top of the paddle
    ret = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.0022)
    bmesh.ops.scale(bm, vec=(1.0, 0.55, 1.0), verts=ret["verts"])
    bmesh.ops.translate(bm, vec=(0.0, 0.0020, 0.0), verts=ret["verts"])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"TurnButton_{idx}")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(f"TurnButton_{idx}", mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    obj.location = pos
    obj.rotation_euler = Euler((0.0, math.radians(rot_y_deg), 0.0), "XYZ")
    bpy.context.collection.objects.link(obj)
    add_bevel_and_smooth(obj, width=0.0003, segments=1)
    return obj


def build_kickstand_assembly(
    mat_oak: bpy.types.Material,
    mat_brass: bpy.types.Material,
    mat_ribbon: bpy.types.Material,
    mat_foot: bpy.types.Material,
    parent: bpy.types.Object,
    y_back: float,
) -> None:
    """Build brass hinge, angled honey-oak kickstand, foot pad, and linen restraint ribbon.

    Computes the exact kickstand angle so that when the parent frame tilts back
    by TILT_DEG, the kickstand's bottom foot tip lands at Z = 0 in the tilted frame!
    """
    hinge_z = FRAME_H * 0.62
    hinge_y = y_back + 0.0015

    # In frame local coords, the floor plane (normal = (0, -sin(T), cos(T)), passing through (0, yf, 0))
    # has equation: (z - 0) * cos(T) - (y - yf) * sin(T) = 0  =>  z = (y - yf) * tan(T)
    # Wait: tilting back around +X by -TILT_DEG rotates +Y slightly down (-Z) and +Z slightly back (+Y).
    # Let's use exact 2D rotation math:
    # Tilted around X by -theta (theta = radians(TILT_DEG)):
    #   y_world = y * cos(theta) + z * sin(theta)
    #   z_world = -y * sin(theta) + z * cos(theta)
    # Bottom-front corner of frame is at (y = -RAIL_D/2, z = 0):
    #   z_world_front = -(-RAIL_D/2) * sin(theta) = + (RAIL_D/2) * sin(theta)
    # For the kickstand tip at (y_tip, z_tip) to have the SAME z_world as z_world_front:
    #   -y_tip * sin(theta) + z_tip * cos(theta) = (RAIL_D/2) * sin(theta)
    theta = math.radians(TILT_DEG)
    z_world_front = (RAIL_D * 0.5) * math.sin(theta)

    # Choose kickstand angle alpha from the backing board (+Y/+Z):
    # Let leg length = L = 0.148 m from hinge_z down-and-back at angle alpha from -Z toward +Y:
    #   y_tip = hinge_y + L * sin(alpha)
    #   z_tip = hinge_z - L * cos(alpha)
    # Solve for alpha (e.g. alpha = 24 deg -> find exact L so z_world_tip == z_world_front!)
    alpha = math.radians(23.5)
    denom = math.sin(theta) * math.sin(alpha) + math.cos(theta) * math.cos(alpha)  # cos(alpha - theta)
    numer = hinge_z * math.cos(theta) - hinge_y * math.sin(theta) - z_world_front
    leg_len = numer / denom

    # 1. Brass Hinge Plate + Barrel
    bm_h = bmesh.new()
    bmesh.ops.create_cube(bm_h, size=1.0)
    bmesh.ops.scale(bm_h, vec=(0.028, 0.0020, 0.014), verts=bm_h.verts)
    bmesh.ops.translate(bm_h, vec=(0.0, y_back + 0.0010, hinge_z + 0.004), verts=bm_h.verts)
    ret = bmesh.ops.create_cone(
        bm_h, cap_ends=True, cap_tris=False, segments=12, radius1=0.0024, radius2=0.0024, depth=0.030
    )
    bmesh.ops.rotate(bm_h, matrix=Matrix.Rotation(math.radians(90.0), 3, "Y"), verts=ret["verts"])
    bmesh.ops.translate(bm_h, vec=(0.0, hinge_y + 0.0012, hinge_z), verts=ret["verts"])
    bmesh.ops.recalc_face_normals(bm_h, faces=bm_h.faces)

    mesh_h = bpy.data.meshes.new("BrassHinge")
    bm_h.to_mesh(mesh_h)
    bm_h.free()
    obj_h = bpy.data.objects.new("BrassHinge", mesh_h)
    obj_h.data.materials.append(mat_brass)
    obj_h.parent = parent
    bpy.context.collection.objects.link(obj_h)
    add_bevel_and_smooth(obj_h, width=0.0003, segments=1)

    # 2. Tapered Honey-Oak Kickstand Leg (built in local leg coords: top at 0, bottom at -leg_len)
    bm_k = bmesh.new()
    top_hw, bot_hw = 0.0145, 0.0105
    thick = 0.0085
    # Create tapered box along -Z, thickness along +Y (0 .. thick)
    v_top = [
        bm_k.verts.new((-top_hw, 0.0, 0.0)),
        bm_k.verts.new((top_hw, 0.0, 0.0)),
        bm_k.verts.new((top_hw, thick, 0.0)),
        bm_k.verts.new((-top_hw, thick, 0.0)),
    ]
    # Cut bottom face parallel to floor plane when rotated by (alpha)
    # Bottom tip in leg space: z = -leg_len
    v_bot = [
        bm_k.verts.new((-bot_hw, 0.0, -leg_len)),
        bm_k.verts.new((bot_hw, 0.0, -leg_len)),
        bm_k.verts.new((bot_hw, thick, -leg_len)),
        bm_k.verts.new((-bot_hw, thick, -leg_len)),
    ]
    bm_k.faces.new(v_top)
    bm_k.faces.new(v_bot[::-1])
    for i in range(4):
        j = (i + 1) % 4
        bm_k.faces.new((v_top[i], v_top[j], v_bot[j], v_bot[i]))
    bmesh.ops.recalc_face_normals(bm_k, faces=bm_k.faces)
    assign_box_uv(bm_k, grain_axis="Z", scale=6.0)

    mesh_k = bpy.data.meshes.new("KickstandLeg")
    bm_k.to_mesh(mesh_k)
    bm_k.free()
    obj_k = bpy.data.objects.new("KickstandLeg", mesh_k)
    obj_k.data.materials.append(mat_oak)
    obj_k.parent = parent
    obj_k.location = (0.0, hinge_y, hinge_z)
    # Rotate around +X by +alpha so -Z swings toward +Y
    obj_k.rotation_euler = Euler((alpha, 0.0, 0.0), "XYZ")
    bpy.context.collection.objects.link(obj_k)
    add_bevel_and_smooth(obj_k, width=0.0008, segments=2)

    # 3. Non-slip Foot Pad at bottom of kickstand
    bm_f = bmesh.new()
    bmesh.ops.create_cube(bm_f, size=1.0)
    bmesh.ops.scale(bm_f, vec=(bot_hw * 2.02, thick * 1.04, 0.0035), verts=bm_f.verts)
    bmesh.ops.translate(bm_f, vec=(0.0, thick * 0.5, -leg_len - 0.0012), verts=bm_f.verts)
    bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
    mesh_f = bpy.data.meshes.new("KickstandFootPad")
    bm_f.to_mesh(mesh_f)
    bm_f.free()
    obj_f = bpy.data.objects.new("KickstandFootPad", mesh_f)
    obj_f.data.materials.append(mat_foot)
    obj_f.parent = obj_k
    bpy.context.collection.objects.link(obj_f)
    add_bevel_and_smooth(obj_f, width=0.0004, segments=1)

    # 4. Linen Restraint Ribbon connecting backing board to kickstand at 65% down
    rib_frac = 0.65
    p_back = Vector((0.0, y_back + 0.0005, hinge_z - leg_len * rib_frac * 0.85))
    p_leg = Vector((0.0, hinge_y + (leg_len * rib_frac) * math.sin(alpha), hinge_z - (leg_len * rib_frac) * math.cos(alpha)))
    mid = (p_back + p_leg) * 0.5
    vec = p_leg - p_back
    r_len = vec.length

    bm_r = bmesh.new()
    bmesh.ops.create_cube(bm_r, size=1.0)
    bmesh.ops.scale(bm_r, vec=(0.0085, r_len, 0.0010), verts=bm_r.verts)
    bmesh.ops.recalc_face_normals(bm_r, faces=bm_r.faces)
    mesh_r = bpy.data.meshes.new("RestraintRibbon")
    bm_r.to_mesh(mesh_r)
    bm_r.free()
    obj_r = bpy.data.objects.new("RestraintRibbon", mesh_r)
    obj_r.data.materials.append(mat_ribbon)
    obj_r.parent = parent
    obj_r.location = mid
    rib_pitch = math.atan2(vec.z, vec.y)
    obj_r.rotation_euler = Euler((rib_pitch, 0.0, 0.0), "XYZ")
    bpy.context.collection.objects.link(obj_r)
    add_bevel_and_smooth(obj_r, width=0.0002, segments=1)


def normalize_and_apply_all(root: bpy.types.Object) -> tuple[Vector, int]:
    """Apply all transforms & modifiers, ground at Z=0, center X/Y at 0, and return (size, total_tris)."""
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

    # Apply modifiers first
    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # Compute combined world-space AABB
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

    center_x = (min_co.x + max_co.x) * 0.5
    center_y = (min_co.y + max_co.y) * 0.5
    root.location -= Vector((center_x, center_y, min_co.z))
    bpy.context.view_layer.update()

    # Count total triangles
    total_tris = 0
    for obj in meshes:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)

    size = max_co - min_co
    return size, total_tris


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


def verify_glb(path: Path) -> int:
    data = path.read_bytes()
    magic, version, length = struct.unpack("<4sII", data[:12])
    if magic != b"glTF" or version != 2:
        raise RuntimeError(f"Invalid GLB header: magic={magic!r}, version={version}")
    return len(data)


def render_warm_preview(path: Path, frame_size: Vector) -> None:
    """Render a 512x512 warm 2700K studio preview PNG (after GLB export)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(path)

    # AgX warm studio look
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Base Contrast"
    scene.view_settings.exposure = 0.15

    # Warm cream tabletop plane & soft backdrop
    bpy.ops.mesh.primitive_plane_add(size=2.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = create_simple_material("StudioFloor", (0.76, 0.68, 0.58, 1.0), roughness=0.78)
    floor.data.materials.append(floor_mat)

    # World warm ambient (2700K soft bounce, never pitch-black)
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.38, 0.30, 0.23, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    # 3-point warm 2700K lighting
    def add_area_light(name: str, loc: tuple[float, float, float], rot_deg: tuple[float, float, float], energy: float, size: float, color: tuple[float, float, float]) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        lobj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        scene.collection.objects.link(lobj)

    # Key light (2700K warm tungsten-amber from front-left-above)
    add_area_light("WarmKey", (-0.42, -0.52, 0.55), (52.0, 0.0, -38.0), energy=22.0, size=0.45, color=(1.0, 0.80, 0.58))
    # Soft warm fill (front-right)
    add_area_light("WarmFill", (0.48, -0.45, 0.32), (65.0, 0.0, 46.0), energy=7.5, size=0.60, color=(1.0, 0.88, 0.76))
    # Rim light (back-top-right to catch oak bevels & brass hinge)
    add_area_light("WarmRim", (0.28, 0.45, 0.48), (-55.0, 0.0, 148.0), energy=10.0, size=0.35, color=(1.0, 0.85, 0.68))

    # Camera: 3/4 cozy hero angle showing frame, beveled mat, watercolor print, glass gloss & kickstand hint
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    target = Vector((0.0, 0.0, frame_size.z * 0.48))
    cam_pos = Vector((0.25, -0.39, frame_size.z * 0.72))
    cam_obj.location = cam_pos
    direction = (target - cam_pos).normalized()
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    bpy.ops.render.render(write_still=True)


def main() -> None:
    clear_scene()
    rng = np.random.default_rng(SEED)

    # Procedural textures
    img_oak = make_honey_oak_texture(rng, size=512)
    img_sunset = make_watercolor_sunset_texture(rng, w=512, h=640)
    img_mat = make_paper_texture(rng, "MatBoardPaper", (0.95, 0.92, 0.86), variation=0.035, size=256)
    img_kraft = make_paper_texture(rng, "KraftBacking", (0.29, 0.21, 0.15), variation=0.05, size=256)

    # Materials
    mat_oak = create_image_material("HoneyOak", img_oak, roughness=0.45, specular=0.45, coat_weight=0.06, coat_roughness=0.35)
    mat_sunset = create_image_material("SunsetWatercolorPrint", img_sunset, roughness=0.78, specular=0.28)
    mat_matboard = create_image_material("BeveledMatBoard", img_mat, roughness=0.86, specular=0.25)
    mat_backing = create_image_material("KraftBackingBoard", img_kraft, roughness=0.82, specular=0.30)
    mat_glass = create_simple_material(
        "SubtleGlass",
        base_color=(0.92, 0.96, 1.0, 1.0),
        metallic=0.0,
        roughness=0.03,
        alpha=0.04,
        coat_weight=0.70,
        coat_roughness=0.02,
        ior=1.50,
    )
    mat_brass = create_simple_material(
        "AntiqueBrass",
        base_color=(0.74, 0.56, 0.28, 1.0),
        metallic=0.92,
        roughness=0.32,
    )
    mat_ribbon = create_simple_material(
        "LinenRibbon",
        base_color=(0.76, 0.69, 0.58, 1.0),
        metallic=0.0,
        roughness=0.90,
    )
    mat_foot = create_simple_material(
        "RubberFootPad",
        base_color=(0.15, 0.12, 0.10, 1.0),
        metallic=0.0,
        roughness=0.88,
    )

    # Root empty tilted back by -TILT_DEG around X
    root = bpy.data.objects.new("wooden_photo_frame_3d", None)
    bpy.context.collection.objects.link(root)
    root.rotation_euler = Euler((-math.radians(TILT_DEG), 0.0, 0.0), "XYZ")

    # 1. 4 Mitered Honey-Oak Rails
    for side in ("bottom", "top", "left", "right"):
        build_mitered_rail(f"OakRail_{side}", side, mat_oak, root)

    # Rabbet start Y = RAIL_D/2 - RABBET_D = 0.001
    y_rabbet = RAIL_D * 0.5 - RABBET_D
    glass_thick = 0.0012
    print_thick = 0.0008
    back_thick = 0.0032

    # 2. Glass Pane
    build_planar_insert("GlassPane", INSERT_W, INSERT_H, glass_thick, y_rabbet, mat_glass, root)

    # 3. Beveled Mat Board
    y_mat = y_rabbet + glass_thick + 0.0002
    build_beveled_mat_board(mat_matboard, root, y_mat)

    # 4. Warm Sunset Watercolor Print
    y_print = y_mat + MAT_THICK + 0.0001
    build_planar_insert(
        "SunsetPrint", INSERT_W, INSERT_H, print_thick, y_print, mat_sunset, root, map_uv_to_mat_window=True
    )

    # 5. Recessed Backing Board
    y_back_front = y_print + print_thick + 0.0002
    build_planar_insert("BackingBoard", INSERT_W, INSERT_H, back_thick, y_back_front, mat_backing, root)
    y_back_rear = y_back_front + back_thick

    # 6. 4 Brass Swivel Turn-Buttons
    zc = FRAME_H * 0.5
    tb_positions = [
        ((-INSERT_W * 0.5 + 0.002, y_back_rear, zc), 90.0),
        ((INSERT_W * 0.5 - 0.002, y_back_rear, zc), -90.0),
        ((0.0, y_back_rear, zc + INSERT_H * 0.5 - 0.002), 180.0),
        ((0.0, y_back_rear, zc - INSERT_H * 0.5 + 0.002), 0.0),
    ]
    for idx, (pos, rot_y) in enumerate(tb_positions):
        build_turn_button(idx, pos, rot_y, mat_brass, root)

    # 7. Rear Brass Hinge, Honey-Oak Kickstand, Foot Pad & Linen Ribbon
    build_kickstand_assembly(mat_oak, mat_brass, mat_ribbon, mat_foot, root, y_back_rear)

    # Normalize & export GLB
    size, total_tris = normalize_and_apply_all(root)
    export_glb(OUT_GLB)
    glb_bytes = verify_glb(OUT_GLB)

    print(
        f"EXPORTED: {OUT_GLB} | bytes={glb_bytes} | tris={total_tris} | "
        f"size=({size.x:.3f}, {size.y:.3f}, {size.z:.3f}) m"
    )

    # Render 512x512 warm 2700K preview
    render_warm_preview(OUT_PREVIEW, size)
    print(f"PREVIEW: {OUT_PREVIEW}")


if __name__ == "__main__":
    main()
