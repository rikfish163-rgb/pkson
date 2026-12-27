#!/usr/bin/env python3
"""Deterministic Blender 4.5.18 LTS builder for Wave 4: reading_glasses_3d.

Builds tortoiseshell round reading glasses resting half-folded on a soft linen cloth:
  - Gently rippled oatmeal-cream woven linen cloth with stitched hem & warm border stripe
  - Round acetate tortoiseshell rims with keyhole nose bridge & outer endpieces
  - Subtle glossy clear glass lenses
  - Antique brushed-brass hinges, decorative temple pins, and nose-pad arms
  - Two half-folded curved tortoiseshell temples (zero interpenetration)

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/reading_glasses_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/reading_glasses_3d_preview.png

Usage:
  blender --background --python tools/v10/blender/build_reading_glasses_3d.py
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector


SEED = 405
OUT_GLB = Path("/home/dianrobot/pkson/game/assets/models/v10/reading_glasses_3d.glb")
OUT_PREVIEW = Path("/home/dianrobot/pkson/build/v10/glb_previews/reading_glasses_3d_preview.png")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_image_from_rgba(name: str, rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel())
    img.pack()
    return img


def fbm_noise_2d(rng: np.random.Generator, h: int, w: int, octaves: int = 4) -> np.ndarray:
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


def make_tortoiseshell_texture(rng: np.random.Generator, size: int = 512) -> bpy.types.Image:
    """Rich mottled amber, honey-caramel, and dark espresso tortoiseshell acetate."""
    n1 = fbm_noise_2d(rng, size, size, octaves=4)
    n2 = fbm_noise_2d(rng, size, size, octaves=3)

    # Organic blotches
    mottle = np.clip((n1 * 0.65 + n2 * 0.35 - 0.30) / 0.42, 0.0, 1.0)
    amber_spot = np.clip((n2 - 0.55) / 0.25, 0.0, 1.0)

    col_dark = np.array([0.16, 0.08, 0.04], dtype=np.float32)      # deep warm espresso (never pitch black)
    col_mid = np.array([0.52, 0.24, 0.07], dtype=np.float32)       # warm chestnut-amber
    col_honey = np.array([0.85, 0.53, 0.17], dtype=np.float32)     # golden honey highlight

    rgb = col_dark * (1.0 - mottle[..., None]) + col_mid * mottle[..., None]
    rgb = rgb * (1.0 - 0.85 * amber_spot[..., None]) + col_honey * (0.85 * amber_spot[..., None])

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    return make_image_from_rgba("TortoiseshellAlbedo", rgba, "sRGB")


def make_linen_cloth_texture(rng: np.random.Generator, size: int = 512) -> bpy.types.Image:
    """Warm oatmeal-cream woven linen cloth with subtle terracotta border stripe."""
    v = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, size, dtype=np.float32)[None, :]
    slub = fbm_noise_2d(rng, size, size, octaves=4)

    # Fine woven warp & weft grid
    warp = 0.5 + 0.5 * np.sin(u * 140.0 * 2.0 * math.pi)
    weft = 0.5 + 0.5 * np.sin(v * 140.0 * 2.0 * math.pi)
    weave = 0.5 * warp + 0.5 * weft

    base = np.array([0.92, 0.87, 0.79], dtype=np.float32)
    thread_dark = np.array([0.81, 0.75, 0.65], dtype=np.float32)
    stripe_terra = np.array([0.74, 0.45, 0.30], dtype=np.float32)

    rgb = thread_dark * (1.0 - weave[..., None]) + base * weave[..., None]
    rgb = np.clip(rgb * (0.94 + 0.10 * slub[..., None]), 0.0, 1.0)

    # Delicate woven border stripe near all 4 edges
    d_edge = np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v))
    border = np.clip(1.0 - np.abs(d_edge - 0.075) / 0.009, 0.0, 1.0)
    rgb = rgb * (1.0 - 0.65 * border[..., None]) + stripe_terra * (0.65 * border[..., None])

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    return make_image_from_rgba("LinenClothAlbedo", rgba, "sRGB")


def create_image_material(
    name: str,
    image: bpy.types.Image,
    roughness: float = 0.5,
    specular: float = 0.5,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.08,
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
    coat_roughness: float = 0.04,
    ior: float = 1.50,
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


def assign_triplanar_uv(bm: bmesh.types.BMesh, scale: float = 18.0) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ay >= ax and ay >= az:
                u, v = co.x * scale, co.z * scale
            else:
                u, v = co.y * scale, co.z * scale
            loop[uv_layer].uv = (u + 0.5, v + 0.5)


def build_linen_cloth(mat: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    """Soft folded linen glasses cloth with gentle organic surface undulation."""
    w, d, h = 0.175, 0.128, 0.0036
    nx, ny = 24, 18

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    top_grid: list[list[bmesh.types.BMVert]] = []
    bot_grid: list[list[bmesh.types.BMVert]] = []

    for iy in range(ny + 1):
        v_norm = iy / ny
        y = (v_norm - 0.5) * d
        t_row = []
        b_row = []
        for ix in range(nx + 1):
            u_norm = ix / nx
            x = (u_norm - 0.5) * w
            # Soft natural cloth ripple (subtle, stays flat enough for glasses to rest cleanly)
            edge_fade = math.sin(u_norm * math.pi) * math.sin(v_norm * math.pi)
            ripple = 0.0012 * math.sin(u_norm * 5.2 + v_norm * 3.1) * edge_fade
            corner_lift = 0.0008 * ((2.0 * u_norm - 1.0) ** 2 * (2.0 * v_norm - 1.0) ** 2)
            z_top = h + ripple + corner_lift
            z_bot = max(0.0, corner_lift * 0.45)
            t_row.append(bm.verts.new((x, y, z_top)))
            b_row.append(bm.verts.new((x, y, z_bot)))
        top_grid.append(t_row)
        bot_grid.append(b_row)

    for iy in range(ny):
        for ix in range(nx):
            f_top = bm.faces.new((
                top_grid[iy][ix],
                top_grid[iy][ix + 1],
                top_grid[iy + 1][ix + 1],
                top_grid[iy + 1][ix],
            ))
            f_bot = bm.faces.new((
                bot_grid[iy][ix],
                bot_grid[iy + 1][ix],
                bot_grid[iy + 1][ix + 1],
                bot_grid[iy][ix + 1],
            ))
            for f in (f_top, f_bot):
                for loop in f.loops:
                    co = loop.vert.co
                    loop[uv_layer].uv = (co.x / w + 0.5, co.y / d + 0.5)

    # Stitch outer rim
    for ix in range(nx):
        bm.faces.new((bot_grid[0][ix], bot_grid[0][ix + 1], top_grid[0][ix + 1], top_grid[0][ix]))
        bm.faces.new((top_grid[ny][ix], top_grid[ny][ix + 1], bot_grid[ny][ix + 1], bot_grid[ny][ix]))
    for iy in range(ny):
        bm.faces.new((top_grid[iy][0], top_grid[iy + 1][0], bot_grid[iy + 1][0], bot_grid[iy][0]))
        bm.faces.new((bot_grid[iy][nx], bot_grid[iy + 1][nx], top_grid[iy + 1][nx], top_grid[iy][nx]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer].uv = (co.x / w + 0.5, co.y / d + 0.5)

    mesh = bpy.data.meshes.new("LinenCloth")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("LinenCloth", mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build_tube_along_points(
    bm: bmesh.types.BMesh,
    pts: list[Vector],
    radii_xy: list[tuple[float, float]],
    n_seg: int = 10,
    closed: bool = False,
    fixed_binorm: Vector | None = None,
) -> None:
    """Sweep an elliptical tube along a 3D polyline inside `bm` without twist pinches."""
    rings: list[list[bmesh.types.BMVert]] = []
    count = len(pts)
    prev_norm: Vector | None = None
    for i, p in enumerate(pts):
        if closed:
            tangent = (pts[(i + 1) % count] - pts[(i - 1) % count]).normalized()
        elif i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == count - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()

        if fixed_binorm is not None:
            binorm = fixed_binorm.normalized()
            norm = binorm.cross(tangent).normalized()
        elif prev_norm is None:
            ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.85 else Vector((1.0, 0.0, 0.0))
            binorm = tangent.cross(ref).normalized()
            norm = binorm.cross(tangent).normalized()
        else:
            # Parallel transport to prevent frame flips
            norm = (prev_norm - tangent * prev_norm.dot(tangent)).normalized()
            binorm = tangent.cross(norm).normalized()
        prev_norm = norm

        rx, ry = radii_xy[i]
        ring = []
        for s in range(n_seg):
            ang = (2.0 * math.pi * s) / n_seg
            offset = norm * (math.cos(ang) * rx) + binorm * (math.sin(ang) * ry)
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    num_links = count if closed else count - 1
    for i in range(num_links):
        r0 = rings[i]
        r1 = rings[(i + 1) % count]
        for s in range(n_seg):
            sn = (s + 1) % n_seg
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    if not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])


def build_glasses_assembly(
    mat_tortoise: bpy.types.Material,
    mat_lens: bpy.types.Material,
    mat_brass: bpy.types.Material,
    mat_pad: bpy.types.Material,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    """Build round tortoiseshell reading glasses resting half-folded on the cloth."""
    # Glasses root placed slightly angled on top of the linen cloth
    g_root = bpy.data.objects.new("ReadingGlasses", None)
    g_root.parent = parent
    # Glasses sit with bottom of rims resting on cloth (~z=0.0044), slight natural angle
    g_root.location = (0.003, -0.012, 0.0265)
    g_root.rotation_euler = Euler((math.radians(-4.0), 0.0, math.radians(-14.0)), "XYZ")
    bpy.context.collection.objects.link(g_root)

    rim_r = 0.0215
    rim_cx = 0.0305  # half-pupillary distance
    rim_seg = 36

    # 1. Front Frame (2 round rims + arched keyhole bridge + outer endpieces)
    bm_f = bmesh.new()
    for sign in (-1.0, 1.0):
        pts = []
        radii = []
        for i in range(rim_seg):
            ang = (2.0 * math.pi * i) / rim_seg
            # Slightly panto/vintage round silhouette (subtly wider at top)
            rx_local = rim_r * (1.0 + 0.03 * math.sin(ang))
            rz_local = rim_r * 0.96
            x = sign * rim_cx + rx_local * math.cos(ang)
            z = rz_local * math.sin(ang)
            pts.append(Vector((x, 0.0, z)))
            radii.append((0.0022, 0.0018))
        build_tube_along_points(bm_f, pts, radii, n_seg=10, closed=True, fixed_binorm=Vector((0.0, 1.0, 0.0)))

        # Outer endpiece lug (where temple attaches)
        ep_pts = [
            Vector((sign * (rim_cx + rim_r - 0.001), 0.0, 0.0055)),
            Vector((sign * (rim_cx + rim_r + 0.0055), 0.0015, 0.0055)),
            Vector((sign * (rim_cx + rim_r + 0.0065), 0.0055, 0.0055)),
        ]
        build_tube_along_points(bm_f, ep_pts, [(0.0025, 0.0020), (0.0026, 0.0021), (0.0022, 0.0019)], n_seg=8, closed=False)

    # Arched keyhole nose bridge
    bridge_pts = []
    bridge_r = []
    for i in range(9):
        t = i / 8.0
        x = (-1.0 + 2.0 * t) * (rim_cx - rim_r + 0.0015)
        z = 0.0055 + 0.0038 * math.sin(t * math.pi)
        y = -0.0012 * math.sin(t * math.pi)
        bridge_pts.append(Vector((x, y, z)))
        bridge_r.append((0.0022, 0.0018))
    build_tube_along_points(bm_f, bridge_pts, bridge_r, n_seg=8, closed=False)

    bmesh.ops.recalc_face_normals(bm_f, faces=bm_f.faces)
    assign_triplanar_uv(bm_f, scale=22.0)
    mesh_f = bpy.data.meshes.new("GlassesFrontFrame")
    bm_f.to_mesh(mesh_f)
    bm_f.free()
    obj_f = bpy.data.objects.new("GlassesFrontFrame", mesh_f)
    obj_f.data.materials.append(mat_tortoise)
    obj_f.parent = g_root
    bpy.context.collection.objects.link(obj_f)
    for p in obj_f.data.polygons:
        p.use_smooth = True

    # 2. Clear Reading Lenses (slightly convex discs)
    for side_name, sign in (("Left", -1.0), ("Right", 1.0)):
        bm_l = bmesh.new()
        bmesh.ops.create_cone(
            bm_l,
            cap_ends=True,
            cap_tris=False,
            segments=32,
            radius1=rim_r - 0.0012,
            radius2=rim_r - 0.0012,
            depth=0.0012,
        )
        bmesh.ops.rotate(bm_l, matrix=Matrix.Rotation(math.radians(90.0), 3, "X"), verts=bm_l.verts)
        bmesh.ops.translate(bm_l, vec=(sign * rim_cx, 0.0, 0.0), verts=bm_l.verts)
        bmesh.ops.recalc_face_normals(bm_l, faces=bm_l.faces)
        mesh_l = bpy.data.meshes.new(f"Lens_{side_name}")
        bm_l.to_mesh(mesh_l)
        bm_l.free()
        obj_l = bpy.data.objects.new(f"Lens_{side_name}", mesh_l)
        obj_l.data.materials.append(mat_lens)
        obj_l.parent = g_root
        bpy.context.collection.objects.link(obj_l)
        for p in obj_l.data.polygons:
            p.use_smooth = True

    # 3. Brass Hinges, Front Rivets, and Nose Pad Arms
    bm_b = bmesh.new()
    bm_p = bmesh.new()
    for sign in (-1.0, 1.0):
        hx = sign * (rim_cx + rim_r + 0.0058)
        # Hinge barrel
        ret = bmesh.ops.create_cone(bm_b, cap_ends=True, segments=10, radius1=0.0014, radius2=0.0014, depth=0.0046)
        bmesh.ops.translate(bm_b, vec=(hx, 0.0065, 0.0055), verts=ret["verts"])
        # Decorative twin front brass rivets
        for dz in (-0.0011, 0.0011):
            r_riv = bmesh.ops.create_uvsphere(bm_b, u_segments=8, v_segments=5, radius=0.00075)
            bmesh.ops.translate(bm_b, vec=(sign * (rim_cx + rim_r + 0.0032), -0.0018, 0.0055 + dz), verts=r_riv["verts"])
        # Nose pad arm + silicone pad
        arm_pts = [
            Vector((sign * (rim_cx - rim_r + 0.002), 0.0015, 0.002)),
            Vector((sign * (rim_cx - rim_r - 0.0025), 0.0055, -0.001)),
        ]
        build_tube_along_points(bm_b, arm_pts, [(0.0006, 0.0006), (0.0006, 0.0006)], n_seg=6, closed=False)
        r_pad = bmesh.ops.create_uvsphere(bm_p, u_segments=10, v_segments=6, radius=0.0032)
        bmesh.ops.scale(bm_p, vec=(0.45, 0.70, 1.35), verts=r_pad["verts"])
        bmesh.ops.translate(bm_p, vec=(sign * (rim_cx - rim_r - 0.0028), 0.0062, -0.0015), verts=r_pad["verts"])

    bmesh.ops.recalc_face_normals(bm_b, faces=bm_b.faces)
    mesh_b = bpy.data.meshes.new("BrassHardware")
    bm_b.to_mesh(mesh_b)
    bm_b.free()
    obj_b = bpy.data.objects.new("BrassHardware", mesh_b)
    obj_b.data.materials.append(mat_brass)
    obj_b.parent = g_root
    bpy.context.collection.objects.link(obj_b)
    for p in obj_b.data.polygons:
        p.use_smooth = True

    bmesh.ops.recalc_face_normals(bm_p, faces=bm_p.faces)
    mesh_p = bpy.data.meshes.new("NosePads")
    bm_p.to_mesh(mesh_p)
    bm_p.free()
    obj_p = bpy.data.objects.new("NosePads", mesh_p)
    obj_p.data.materials.append(mat_pad)
    obj_p.parent = g_root
    bpy.context.collection.objects.link(obj_p)
    for p in obj_p.data.polygons:
        p.use_smooth = True

    # 4. Two Half-Folded Tortoiseshell Temples (curved ear hooks, zero overlap)
    # Left temple: folded ~54 deg inward; Right temple: folded ~70 deg inward and pitched +5 deg so it rests cleanly above/behind
    temple_configs = [
        ("Temple_Left", -1.0, math.radians(-54.0), math.radians(-6.5)),
        ("Temple_Right", 1.0, math.radians(68.0), math.radians(-2.0)),
    ]
    for t_name, sign, yaw_rad, pitch_rad in temple_configs:
        bm_t = bmesh.new()
        # Local temple coords: starts at (0, 0, 0) hinge, extends along +Y, bends down (-Z) near ear tip
        pts = [
            Vector((0.0, 0.0, 0.0)),
            Vector((0.0, 0.025, 0.0005)),
            Vector((0.0, 0.060, 0.0010)),
            Vector((0.0, 0.092, 0.0002)),
            Vector((0.0, 0.106, -0.0045)),
            Vector((0.0, 0.116, -0.0135)),
            Vector((0.0, 0.122, -0.0225)),
        ]
        radii = [
            (0.0022, 0.0014),
            (0.0020, 0.0013),
            (0.0018, 0.0012),
            (0.0018, 0.0012),
            (0.0021, 0.0013),
            (0.0024, 0.0014),
            (0.0018, 0.0011),
        ]
        build_tube_along_points(bm_t, pts, radii, n_seg=8, closed=False)
        bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
        assign_triplanar_uv(bm_t, scale=22.0)

        mesh_t = bpy.data.meshes.new(t_name)
        bm_t.to_mesh(mesh_t)
        bm_t.free()
        obj_t = bpy.data.objects.new(t_name, mesh_t)
        obj_t.data.materials.append(mat_tortoise)
        obj_t.parent = g_root
        obj_t.location = (sign * (rim_cx + rim_r + 0.0058), 0.0068, 0.0055)
        obj_t.rotation_euler = Euler((pitch_rad, 0.0, yaw_rad), "XYZ")
        bpy.context.collection.objects.link(obj_t)
        for p in obj_t.data.polygons:
            p.use_smooth = True

    return g_root


def normalize_and_apply_all(root: bpy.types.Object) -> tuple[Vector, int]:
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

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

    total_tris = 0
    for obj in meshes:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)

    return max_co - min_co, total_tris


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
    magic, version, _ = struct.unpack("<4sII", data[:12])
    if magic != b"glTF" or version != 2:
        raise RuntimeError(f"Invalid GLB header: magic={magic!r}, version={version}")
    return len(data)


def render_warm_preview(path: Path, size: Vector) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(path)

    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Base Contrast"
    scene.view_settings.exposure = 0.15

    bpy.ops.mesh.primitive_plane_add(size=2.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.data.materials.append(create_simple_material("StudioFloor", (0.72, 0.63, 0.53, 1.0), roughness=0.78))

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.38, 0.30, 0.23, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    def add_area_light(name: str, loc: tuple[float, float, float], rot_deg: tuple[float, float, float], energy: float, lsize: float, color: tuple[float, float, float]) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = lsize
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        lobj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        scene.collection.objects.link(lobj)

    add_area_light("WarmKey", (-0.30, -0.35, 0.42), (48.0, 0.0, -38.0), energy=16.0, lsize=0.35, color=(1.0, 0.80, 0.58))
    add_area_light("WarmFill", (0.38, -0.30, 0.28), (62.0, 0.0, 48.0), energy=6.0, lsize=0.50, color=(1.0, 0.88, 0.76))
    add_area_light("WarmRim", (0.18, 0.36, 0.38), (-55.0, 0.0, 150.0), energy=8.5, lsize=0.28, color=(1.0, 0.85, 0.68))

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    target = Vector((0.0, 0.0, size.z * 0.35))
    cam_pos = Vector((0.12, -0.22, 0.16))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (target - cam_pos).normalized().to_track_quat("-Z", "Y").to_euler()

    bpy.ops.render.render(write_still=True)


def main() -> None:
    clear_scene()
    rng = np.random.default_rng(SEED)

    img_tortoise = make_tortoiseshell_texture(rng, size=512)
    img_linen = make_linen_cloth_texture(rng, size=512)

    mat_tortoise = create_image_material(
        "TortoiseshellAcetate", img_tortoise, roughness=0.16, specular=0.58, coat_weight=0.65, coat_roughness=0.06
    )
    mat_linen = create_image_material("SoftLinenCloth", img_linen, roughness=0.90, specular=0.18)
    mat_lens = create_simple_material(
        "ReadingLensGlass",
        base_color=(0.94, 0.97, 1.0, 1.0),
        metallic=0.0,
        roughness=0.03,
        alpha=0.07,
        coat_weight=0.75,
        coat_roughness=0.02,
        ior=1.52,
    )
    mat_brass = create_simple_material(
        "AntiqueBrass",
        base_color=(0.76, 0.58, 0.30, 1.0),
        metallic=0.92,
        roughness=0.28,
    )
    mat_pad = create_simple_material(
        "SiliconeNosePad",
        base_color=(0.93, 0.89, 0.82, 1.0),
        metallic=0.0,
        roughness=0.35,
        alpha=0.55,
    )

    root = bpy.data.objects.new("reading_glasses_3d", None)
    bpy.context.collection.objects.link(root)

    build_linen_cloth(mat_linen, root)
    build_glasses_assembly(mat_tortoise, mat_lens, mat_brass, mat_pad, root)

    size, total_tris = normalize_and_apply_all(root)
    export_glb(OUT_GLB)
    glb_bytes = verify_glb(OUT_GLB)

    print(
        f"EXPORTED: {OUT_GLB} | bytes={glb_bytes} | tris={total_tris} | "
        f"size=({size.x:.3f}, {size.y:.3f}, {size.z:.3f}) m"
    )

    render_warm_preview(OUT_PREVIEW, size)
    print(f"PREVIEW: {OUT_PREVIEW}")


if __name__ == "__main__":
    main()
