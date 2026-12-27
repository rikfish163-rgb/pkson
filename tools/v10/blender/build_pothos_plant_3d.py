"""Build deterministic 3D glTF 2.0 asset: Prop 12 `pothos_plant_3d`.

Warm speckled terracotta pot + matching saucer, dark loamy potting soil,
and 18 gracefully trailing & crowning heart-shaped green pothos leaves
curving over the rim.

Usage:
    blender --background --python tools/v10/blender/build_pothos_plant_3d.py
"""

from __future__ import annotations

import math
import os
import random
import struct

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/pothos_plant_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/pothos_plant_3d_preview.png")

SEED = 1012


# ---------------------------------------------------------------------------
# Scene & Mesh Utilities
# ---------------------------------------------------------------------------

def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_shading(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_bevel_and_apply(obj: bpy.types.Object, width: float, segments: int = 2) -> None:
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


# ---------------------------------------------------------------------------
# Procedural Texture Generators (packed PNGs -> clean glTF 2.0 export)
# ---------------------------------------------------------------------------

def _make_image(name: str, rgba: np.ndarray) -> bpy.types.Image:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    # Blender expects bottom-to-top flattened float array in [0, 1]
    flat = np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel()
    img.pixels.foreach_set(flat)
    img.pack()
    return img


def create_terracotta_image(size: int = 512) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 1)
    y, x = np.mgrid[0:size, 0:size] / float(size)

    # Subtle multi-frequency clay grain
    grain = (
        0.035 * np.sin(2.0 * math.pi * (x * 7.0 + y * 3.0))
        + 0.025 * np.cos(2.0 * math.pi * (x * 13.0 - y * 11.0))
        + rng.normal(0.0, 0.022, (size, size))
    )

    # Warm terracotta base (#BC6B48 in linear-ish sRGB)
    r = 0.74 + grain
    g = 0.41 + grain * 0.75
    b = 0.27 + grain * 0.55

    # Vertical patina / kiln warmth gradient (slightly richer at base & rim)
    patina = 0.06 * np.cos(2.0 * math.pi * y)
    r -= patina * 0.5
    g -= patina * 0.45
    b -= patina * 0.35

    # Mineral speckles (dark iron oxide + warm pale sand specks)
    speck_mask = rng.random((size, size))
    dark_specks = speck_mask < 0.012
    pale_specks = (speck_mask >= 0.012) & (speck_mask < 0.020)

    r[dark_specks] = 0.30
    g[dark_specks] = 0.17
    b[dark_specks] = 0.12

    r[pale_specks] = 0.86
    g[pale_specks] = 0.68
    b[pale_specks] = 0.54

    a = np.ones((size, size), dtype=np.float32)
    rgba = np.stack([r, g, b, a], axis=-1)
    return _make_image("Tex_Terracotta", rgba)


def create_soil_image(size: int = 256) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 2)
    y, x = np.mgrid[0:size, 0:size] / float(size)

    clump = (
        0.04 * np.sin(2.0 * math.pi * (x * 9.0 + y * 5.0))
        + 0.03 * np.cos(2.0 * math.pi * (x * 15.0 - y * 17.0))
        + rng.normal(0.0, 0.035, (size, size))
    )

    # Rich dark loamy umber (never pitch black)
    r = 0.19 + clump
    g = 0.14 + clump * 0.8
    b = 0.10 + clump * 0.6

    # Perlite & organic bark flecks
    fleck = rng.random((size, size))
    perlite = fleck < 0.014
    bark = (fleck >= 0.014) & (fleck < 0.040)

    r[perlite], g[perlite], b[perlite] = 0.68, 0.64, 0.56
    r[bark], g[bark], b[bark] = 0.30, 0.21, 0.14

    a = np.ones((size, size), dtype=np.float32)
    rgba = np.stack([r, g, b, a], axis=-1)
    return _make_image("Tex_Soil", rgba)


def create_leaf_image(variant: str, size: int = 512) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + hash(variant) % 1000)
    # v: 0 = base (petiole), 1 = tip; u: 0..1 across width (0.5 = midrib)
    v, u = np.mgrid[0:size, 0:size] / float(size)
    dist_mid = np.abs(u - 0.5) * 2.0  # 0 at center, 1 at edge

    if variant == "lush":
        base_r, base_g, base_b = 0.16, 0.42, 0.17
        vein_r, vein_g, vein_b = 0.30, 0.58, 0.24
    elif variant == "variegated":
        base_r, base_g, base_b = 0.19, 0.45, 0.18
        vein_r, vein_g, vein_b = 0.36, 0.62, 0.26
    else:  # young
        base_r, base_g, base_b = 0.29, 0.56, 0.20
        vein_r, vein_g, vein_b = 0.46, 0.72, 0.29

    # Subtle organic mottling
    noise = (
        0.03 * np.sin(2.0 * math.pi * (u * 5.0 + v * 3.0))
        + 0.02 * np.cos(2.0 * math.pi * (u * 11.0 - v * 9.0))
        + rng.normal(0.0, 0.012, (size, size))
    )

    r = base_r + noise * 0.7
    g = base_g + noise
    b = base_b + noise * 0.5

    # Central midrib vein
    midrib = np.exp(-((dist_mid / 0.028) ** 2)) * (1.0 - 0.35 * v)
    # Lateral curved veins
    lat_phase = (v - 0.28 * dist_mid) * 7.5
    lat_wave = np.exp(-(((lat_phase - np.round(lat_phase)) / 0.09) ** 2))
    lat_mask = lat_wave * np.clip(1.0 - dist_mid * 0.85, 0.0, 1.0) * np.clip(v * 3.0, 0.0, 1.0) * 0.55

    vein_blend = np.clip(midrib + lat_mask, 0.0, 1.0)
    r = r * (1.0 - vein_blend) + vein_r * vein_blend
    g = g * (1.0 - vein_blend) + vein_g * vein_blend
    b = b * (1.0 - vein_blend) + vein_b * vein_blend

    # Golden-cream pothos variegation splashes
    if variant == "variegated":
        patch_field = (
            np.sin(u * 9.0 + 1.2) * np.cos(v * 7.0 - 0.6)
            + 0.5 * np.sin((u - v) * 14.0)
        )
        splash = np.clip((patch_field - 0.35) * 2.4, 0.0, 1.0) * (0.25 + 0.75 * dist_mid)
        r = r * (1.0 - splash) + 0.78 * splash
        g = g * (1.0 - splash) + 0.81 * splash
        b = b * (1.0 - splash) + 0.38 * splash

    # Slightly warmer/paler tip transition
    tip = np.clip((v - 0.82) / 0.18, 0.0, 1.0) * 0.15
    r += tip * 0.18
    g += tip * 0.16

    a = np.ones((size, size), dtype=np.float32)
    rgba = np.stack([r, g, b, a], axis=-1)
    return _make_image(f"Tex_Leaf_{variant}", rgba)


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

def build_materials() -> dict[str, bpy.types.Material]:
    mats: dict[str, bpy.types.Material] = {}

    def make_tex_mat(
        name: str,
        image: bpy.types.Image,
        roughness: float,
        double_sided: bool = False,
    ) -> bpy.types.Material:
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        mat.use_backface_culling = not double_sided
        nt = mat.node_tree
        nt.nodes.clear()

        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image

        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = 0.32
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        return mat

    mats["terracotta"] = make_tex_mat("Mat_Terracotta", create_terracotta_image(), roughness=0.78)
    mats["soil"] = make_tex_mat("Mat_Soil", create_soil_image(), roughness=0.90)
    mats["leaf_lush"] = make_tex_mat(
        "Mat_Leaf_Lush", create_leaf_image("lush"), roughness=0.44, double_sided=True
    )
    mats["leaf_variegated"] = make_tex_mat(
        "Mat_Leaf_Variegated", create_leaf_image("variegated"), roughness=0.46, double_sided=True
    )
    mats["leaf_young"] = make_tex_mat(
        "Mat_Leaf_Young", create_leaf_image("young"), roughness=0.42, double_sided=True
    )

    stem_mat = bpy.data.materials.new(name="Mat_Stem")
    stem_mat.use_nodes = True
    bsdf = stem_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.24, 0.44, 0.16, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.45
    mats["stem"] = stem_mat

    return mats


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------

def create_lathe_mesh(
    name: str,
    profile: list[tuple[float, float]],
    segments: int,
    mat: bpy.types.Material,
    uv_scale_v: float = 1.0,
) -> bpy.types.Object:
    """Create a revolved mesh from an (r, z) profile with clean cylindrical UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings: list[list[bmesh.types.BMVert]] = []
    # Compute cumulative arc length for clean V coordinates
    arc_lengths = [0.0]
    for i in range(1, len(profile)):
        dr = profile[i][0] - profile[i - 1][0]
        dz = profile[i][1] - profile[i - 1][1]
        arc_lengths.append(arc_lengths[-1] + math.hypot(dr, dz))
    total_len = max(arc_lengths[-1], 1e-6)

    for r, z in profile:
        if r <= 1e-6:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for s in range(segments):
                ang = (2.0 * math.pi * s) / segments
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = (arc_lengths[i] / total_len) * uv_scale_v
        v1 = (arc_lengths[i + 1] / total_len) * uv_scale_v

        if len(r0) == 1 and len(r1) > 1:
            center = r0[0]
            for s in range(segments):
                s_next = (s + 1) % segments
                f = bm.faces.new((center, r1[s], r1[s_next]))
                u0 = s / segments
                u1 = (s + 1) / segments
                uvs = [(0.5 * (u0 + u1), v0), (u0, v1), (u1, v1)]
                for loop, uv in zip(f.loops, uvs):
                    loop[uv_layer].uv = uv
        elif len(r0) > 1 and len(r1) == 1:
            center = r1[0]
            for s in range(segments):
                s_next = (s + 1) % segments
                f = bm.faces.new((r0[s], center, r0[s_next]))
                u0 = s / segments
                u1 = (s + 1) / segments
                uvs = [(u0, v0), (0.5 * (u0 + u1), v1), (u1, v0)]
                for loop, uv in zip(f.loops, uvs):
                    loop[uv_layer].uv = uv
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(segments):
                s_next = (s + 1) % segments
                f = bm.faces.new((r0[s], r1[s], r1[s_next], r0[s_next]))
                u0 = s / segments
                u1 = (s + 1) / segments
                uvs = [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
                for loop, uv in zip(f.loops, uvs):
                    loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_shading(obj)
    return obj


def build_terracotta_saucer(mat: bpy.types.Material) -> bpy.types.Object:
    profile = [
        (0.0, 0.000),
        (0.056, 0.000),
        (0.068, 0.002),
        (0.079, 0.011),
        (0.083, 0.018),
        (0.081, 0.020),
        (0.076, 0.019),
        (0.071, 0.010),
        (0.060, 0.005),
        (0.0, 0.005),
    ]
    saucer = create_lathe_mesh("Terracotta_Saucer", profile, segments=26, mat=mat)
    add_bevel_and_apply(saucer, width=0.0008, segments=2)
    return saucer


def build_terracotta_pot(mat: bpy.types.Material) -> bpy.types.Object:
    # Rests cleanly on saucer inner bed at Z = 0.005
    profile = [
        (0.0, 0.005),
        (0.044, 0.005),
        (0.048, 0.006),
        (0.051, 0.014),
        (0.058, 0.052),
        (0.066, 0.095),
        (0.070, 0.118),
        # Thickened rolled collar rim
        (0.076, 0.121),
        (0.078, 0.130),
        (0.077, 0.141),
        (0.072, 0.144),
        (0.066, 0.143),
        (0.064, 0.132),
        (0.061, 0.110),
        (0.0, 0.106),
    ]
    pot = create_lathe_mesh("Terracotta_Pot", profile, segments=28, mat=mat)
    add_bevel_and_apply(pot, width=0.0009, segments=2)
    return pot


def build_soil_mound(mat: bpy.types.Material) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings = 6
    segs = 24
    max_r = 0.063
    base_z = 0.120

    center_v = bm.verts.new((0.0, 0.0, base_z + 0.012))
    ring_verts: list[list[bmesh.types.BMVert]] = []

    for ri in range(1, rings + 1):
        t = ri / rings
        r = max_r * t
        ring = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs
            x = r * math.cos(ang)
            y = r * math.sin(ang)
            # Gentle dome + deterministic organic unevenness
            dome = 0.012 * (1.0 - t * t)
            bump = (
                0.0028 * math.sin(x * 75.0 + 0.5) * math.cos(y * 80.0 - 0.3)
                + 0.0018 * math.sin((x + y) * 120.0)
            ) * (1.0 - 0.5 * t)
            z = base_z + dome + bump
            ring.append(bm.verts.new((x, y, z)))
        ring_verts.append(ring)

    # Center fan
    for s in range(segs):
        s_next = (s + 1) % segs
        f = bm.faces.new((center_v, ring_verts[0][s], ring_verts[0][s_next]))
        for loop in f.loops:
            vx, vy, _ = loop.vert.co
            loop[uv_layer].uv = (0.5 + vx / (2.0 * max_r), 0.5 + vy / (2.0 * max_r))

    # Concentric quads
    for ri in range(rings - 1):
        for s in range(segs):
            s_next = (s + 1) % segs
            f = bm.faces.new((
                ring_verts[ri][s],
                ring_verts[ri + 1][s],
                ring_verts[ri + 1][s_next],
                ring_verts[ri][s_next],
            ))
            for loop in f.loops:
                vx, vy, _ = loop.vert.co
                loop[uv_layer].uv = (0.5 + vx / (2.0 * max_r), 0.5 + vy / (2.0 * max_r))

    # Add 10 subtle organic soil clods on the surface
    rng = random.Random(SEED + 10)
    for i in range(10):
        ang = rng.uniform(0.0, 2.0 * math.pi)
        rad = rng.uniform(0.012, 0.048)
        cx = rad * math.cos(ang)
        cy = rad * math.sin(ang)
        cz = base_z + 0.011 * (1.0 - (rad / max_r) ** 2) + 0.001
        clod_r = rng.uniform(0.0035, 0.0065)
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=clod_r)
        for v in ret["verts"]:
            v.co.z *= 0.62
            v.co += Vector((cx, cy, cz))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Soil_Mound")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Soil_Mound", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_shading(obj)
    return obj


# ---------------------------------------------------------------------------
# Pothos Vines, Petioles & Heart-Shaped Leaves
# ---------------------------------------------------------------------------

def eval_catmull_rom(pts: list[Vector], samples_per_seg: int = 8) -> list[Vector]:
    """Sample a smooth Catmull-Rom spline through control points."""
    if len(pts) < 2:
        return pts
    padded = [pts[0] - (pts[1] - pts[0])] + pts + [pts[-1] + (pts[-1] - pts[-2])]
    out: list[Vector] = []
    for i in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[i - 1], padded[i], padded[i + 1], padded[i + 2]
        steps = samples_per_seg
        for s in range(steps):
            t = s / float(steps)
            t2 = t * t
            t3 = t2 * t
            pos = 0.5 * (
                (2.0 * p1)
                + (-p0 + p2) * t
                + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
            )
            out.append(pos)
    out.append(pts[-1])
    return out


def add_tube_to_bmesh(
    bm: bmesh.types.BMVertSeq | bmesh.types.BMesh,
    points: list[Vector],
    r_start: float,
    r_end: float,
    sides: int = 6,
) -> None:
    """Sweep a tapered smooth tube along `points` into an existing BMesh."""
    n = len(points)
    if n < 2:
        return

    rings: list[list[bmesh.types.BMVert]] = []
    prev_normal = Vector((0.0, 0.0, 1.0))

    for i, pt in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        if abs(tangent.dot(prev_normal)) > 0.96:
            prev_normal = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.9 else Vector((0.0, 1.0, 0.0))

        side = tangent.cross(prev_normal).normalized()
        up = side.cross(tangent).normalized()
        prev_normal = up

        t = i / float(n - 1)
        radius = r_start * (1.0 - t) + r_end * t

        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            offset = (side * math.cos(ang) + up * math.sin(ang)) * radius
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    for i in range(n - 1):
        for s in range(sides):
            s_next = (s + 1) % sides
            bm.faces.new((rings[i][s], rings[i + 1][s], rings[i + 1][s_next], rings[i][s_next]))

    # Cap ends
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def create_heart_leaf(
    name: str,
    length: float,
    width: float,
    droop: float,
    cup: float,
    twist: float,
    mat: bpy.types.Material,
    location: Vector,
    rotation_euler: Euler,
) -> bpy.types.Object:
    """Build a sculpted heart-shaped pothos leaf in local space (+Y forward), then place it."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Longitudinal rows (from basal sinus v=0 to drip tip v=1)
    v_steps = 9
    # Cross-sectional columns across half-leaf (midrib=0 -> margin=4)
    u_half = 4

    grid: list[list[bmesh.types.BMVert]] = []

    for iv in range(v_steps):
        v = iv / float(v_steps - 1)
        # Cordate (heart) half-width profile
        # Basal lobes dip slightly backward near v=0..0.18 on the outer columns
        if v < 0.25:
            w_env = math.sin((v / 0.25) * (math.pi * 0.5)) * 0.94 + 0.06
        else:
            # Smooth taper to an acuminate drip tip
            vt = (v - 0.25) / 0.75
            w_env = (1.0 - vt ** 1.35) ** 0.85

        half_w = 0.5 * width * w_env

        # Longitudinal arch/droop along midrib
        y_mid = v * length
        z_mid = math.sin(v * math.pi) * (0.08 * length) - (v ** 1.8) * droop * length

        row: list[bmesh.types.BMVert] = []
        for iu in range(-u_half, u_half + 1):
            u_norm = iu / float(u_half)  # -1..1
            abs_u = abs(u_norm)

            x = u_norm * half_w
            # Basal cordate notch: outer lobes extend backward (-Y) near base
            lobe_dip = (1.0 - min(v / 0.42, 1.0)) ** 1.6 * (abs_u ** 1.2) * (0.19 * length)
            y = y_mid - lobe_dip

            # Subtle V-fold along midrib + gentle margin wave/cupping
            v_fold = abs_u * cup * width * 0.14 * (1.0 - 0.55 * v)
            margin_curl = -(abs_u ** 2.4) * cup * width * 0.08
            twist_z = u_norm * twist * width * 0.12 * v
            z = z_mid + v_fold + margin_curl + twist_z

            row.append(bm.verts.new((x, y, z)))
        grid.append(row)

    cols = 2 * u_half + 1
    for iv in range(v_steps - 1):
        v0 = iv / float(v_steps - 1)
        v1 = (iv + 1) / float(v_steps - 1)
        for ic in range(cols - 1):
            u0 = ic / float(cols - 1)
            u1 = (ic + 1) / float(cols - 1)
            f = bm.faces.new((
                grid[iv][ic],
                grid[iv + 1][ic],
                grid[iv + 1][ic + 1],
                grid[iv][ic + 1],
            ))
            uvs = [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = location
    obj.rotation_euler = rotation_euler
    set_smooth_shading(obj)
    return obj


def build_pothos_foliage(mats: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    """Build 5 main stems (3 trailing over rim, 2 upright crown) + 18 sculpted leaves."""
    stem_bm = bmesh.new()
    created_objs: list[bpy.types.Object] = []

    # Define 5 stems as smooth control point paths in Blender Z-up meters
    # Pot rim is at radius ~0.072-0.078, Z ~0.144; soil center at Z ~0.122
    stems_spec = [
        # Stem 0: Long graceful front-right trailing vine (6 leaves)
        {
            "pts": [
                Vector((0.015, -0.015, 0.126)),
                Vector((0.042, -0.045, 0.158)),
                Vector((0.070, -0.068, 0.145)),
                Vector((0.088, -0.082, 0.108)),
                Vector((0.095, -0.084, 0.072)),
                Vector((0.099, -0.078, 0.048)),
            ],
            "leaves": [
                # (t_along_stem, petiole_vec, length, width, yaw_deg, pitch_deg, roll_deg, mat_key)
                (0.24, Vector((0.012, -0.020, 0.032)), 0.060, 0.052, -35, 14, 12, "leaf_lush"),
                (0.42, Vector((0.022, -0.012, 0.018)), 0.064, 0.055, -58, -14, -14, "leaf_variegated"),
                (0.58, Vector((0.014, -0.020, 0.004)), 0.060, 0.052, -28, -24, 16, "leaf_lush"),
                (0.74, Vector((0.018, -0.008, -0.004)), 0.054, 0.046, -72, -26, -10, "leaf_variegated"),
                (0.88, Vector((0.006, -0.018, -0.004)), 0.046, 0.040, -18, -24, 8, "leaf_young"),
                (1.00, Vector((0.008, -0.008, -0.002)), 0.038, 0.033, -48, -18, 4, "leaf_young"),
            ],
        },
        # Stem 1: Front-left trailing vine (5 leaves)
        {
            "pts": [
                Vector((-0.018, -0.012, 0.126)),
                Vector((-0.048, -0.038, 0.158)),
                Vector((-0.075, -0.055, 0.140)),
                Vector((-0.090, -0.064, 0.102)),
                Vector((-0.097, -0.060, 0.062)),
            ],
            "leaves": [
                (0.25, Vector((-0.014, -0.022, 0.030)), 0.062, 0.053, 32, 12, -10, "leaf_variegated"),
                (0.46, Vector((-0.022, -0.010, 0.016)), 0.064, 0.054, 68, -16, 15, "leaf_lush"),
                (0.66, Vector((-0.012, -0.022, -0.002)), 0.056, 0.048, 24, -24, -12, "leaf_lush"),
                (0.84, Vector((-0.018, -0.010, -0.004)), 0.048, 0.041, 55, -26, 10, "leaf_young"),
                (1.00, Vector((-0.008, -0.010, -0.002)), 0.040, 0.034, 38, -20, -6, "leaf_young"),
            ],
        },
        # Stem 2: Back-left/side trailing vine (3 leaves, balances 360° silhouette)
        {
            "pts": [
                Vector((-0.016, 0.020, 0.126)),
                Vector((-0.045, 0.046, 0.156)),
                Vector((-0.074, 0.066, 0.138)),
                Vector((-0.088, 0.076, 0.094)),
            ],
            "leaves": [
                (0.32, Vector((-0.018, 0.016, 0.024)), 0.060, 0.052, 130, 8, -12, "leaf_lush"),
                (0.65, Vector((-0.014, 0.020, 0.004)), 0.056, 0.048, 148, -20, 14, "leaf_variegated"),
                (1.00, Vector((-0.012, 0.012, -0.004)), 0.045, 0.038, 135, -24, -6, "leaf_young"),
            ],
        },
        # Stem 3: Upright arching crown stem - center/back-right (2 leaves)
        {
            "pts": [
                Vector((0.010, 0.016, 0.128)),
                Vector((0.022, 0.030, 0.170)),
                Vector((0.036, 0.040, 0.198)),
            ],
            "leaves": [
                (0.55, Vector((0.014, 0.018, 0.024)), 0.064, 0.055, -142, -10, 10, "leaf_lush"),
                (1.00, Vector((0.016, 0.014, 0.018)), 0.056, 0.048, -120, -18, -12, "leaf_variegated"),
            ],
        },
        # Stem 4: Upright arching crown stem - center/front-top (2 leaves)
        {
            "pts": [
                Vector((-0.006, 0.002, 0.128)),
                Vector((-0.008, -0.008, 0.176)),
                Vector((0.006, -0.014, 0.208)),
            ],
            "leaves": [
                (0.60, Vector((-0.016, 0.010, 0.022)), 0.062, 0.053, 165, -8, -8, "leaf_young"),
                (1.00, Vector((0.010, -0.014, 0.018)), 0.054, 0.046, -22, -12, 8, "leaf_variegated"),
            ],
        },
    ]

    leaf_idx = 0
    for stem_spec in stems_spec:
        sampled = eval_catmull_rom(stem_spec["pts"], samples_per_seg=6)
        add_tube_to_bmesh(stem_bm, sampled, r_start=0.0032, r_end=0.0020, sides=6)

        for (t_pos, pet_vec, l_len, l_wid, yaw_d, pitch_d, roll_d, mat_key) in stem_spec["leaves"]:
            idx = min(int(round(t_pos * (len(sampled) - 1))), len(sampled) - 1)
            anchor = sampled[idx]
            tip = anchor + pet_vec
            mid_pet = anchor + pet_vec * 0.5 + Vector((0.0, 0.0, 0.005))
            pet_pts = eval_catmull_rom([anchor, mid_pet, tip], samples_per_seg=4)
            add_tube_to_bmesh(stem_bm, pet_pts, r_start=0.0020, r_end=0.0014, sides=5)

            # Leaf local +Y points away from petiole; yaw_d=0 faces -Y (front) when offset by 180 deg
            yaw_rad = math.radians(yaw_d + 180.0)
            pitch_rad = math.radians(pitch_d)
            roll_rad = math.radians(roll_d)
            rot = Euler((pitch_rad, roll_rad, yaw_rad), "XYZ")

            leaf_obj = create_heart_leaf(
                name=f"Pothos_Leaf_{leaf_idx:02d}",
                length=l_len,
                width=l_wid,
                droop=0.22 + (leaf_idx % 3) * 0.04,
                cup=0.9 + (leaf_idx % 2) * 0.2,
                twist=(-1.0 if leaf_idx % 2 == 0 else 1.0) * 0.35,
                mat=mats[mat_key],
                location=tip,
                rotation_euler=rot,
            )
            created_objs.append(leaf_obj)
            leaf_idx += 1

    bmesh.ops.recalc_face_normals(stem_bm, faces=stem_bm.faces)
    stem_mesh = bpy.data.meshes.new("Pothos_Stems")
    stem_bm.to_mesh(stem_mesh)
    stem_bm.free()

    stem_obj = bpy.data.objects.new("Pothos_Stems", stem_mesh)
    bpy.context.collection.objects.link(stem_obj)
    stem_obj.data.materials.append(mats["stem"])
    set_smooth_shading(stem_obj)
    created_objs.append(stem_obj)

    return created_objs


# ---------------------------------------------------------------------------
# Normalization, Export & Verification
# ---------------------------------------------------------------------------

def normalize_root_transform(objs: list[bpy.types.Object]) -> tuple[Vector, Vector]:
    """Center X/Y at 0 and rest lowest vertex at Z = 0."""
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))
    for obj in objs:
        if obj.type != "MESH":
            continue
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wp = mw @ v.co
            min_v.x = min(min_v.x, wp.x)
            min_v.y = min(min_v.y, wp.y)
            min_v.z = min(min_v.z, wp.z)
            max_v.x = max(max_v.x, wp.x)
            max_v.y = max(max_v.y, wp.y)
            max_v.z = max(max_v.z, wp.z)

    center_x = 0.5 * (min_v.x + max_v.x)
    center_y = 0.5 * (min_v.y + max_v.y)
    shift = Vector((-center_x, -center_y, -min_v.z))

    for obj in objs:
        obj.location += shift

    bpy.context.view_layer.update()
    return min_v + shift, max_v + shift


def count_triangles(objs: list[bpy.types.Object]) -> int:
    total = 0
    for obj in objs:
        if obj.type != "MESH":
            continue
        mesh = obj.data
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
    return total


def verify_glb(path: str) -> tuple[bool, int]:
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    return (magic == b"glTF" and version == 2 and length == size), size


# ---------------------------------------------------------------------------
# Warm 2700K Preview Render
# ---------------------------------------------------------------------------

def render_preview(bounds_min: Vector, bounds_max: Vector, out_path: str) -> None:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    scene = bpy.context.scene

    # Use EEVEE Next in Blender 4.5 (fast, crisp, GPU/headless-compatible)
    if "BLENDER_EEVEE_NEXT" in [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    else:
        scene.render.engine = "CYCLES"

    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = out_path

    # Warm cozy background
    world = bpy.data.worlds.new("Preview_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.20, 0.16, 0.13, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    # Subtle tabletop plane for grounded contact shadow
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("Mat_Preview_Floor")
    floor_mat.use_nodes = True
    fbsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.28, 0.21, 0.16, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.75
    floor.data.materials.append(floor_mat)

    # Warm 2700K key light
    key_data = bpy.data.lights.new("Warm_Key", type="AREA")
    key_data.energy = 18.0
    key_data.color = (1.0, 0.76, 0.52)  # ~2700K warm tungsten
    key_data.size = 0.65
    key_obj = bpy.data.objects.new("Warm_Key", key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (0.45, -0.55, 0.65)
    direction = Vector((0.0, 0.0, 0.12)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft warm fill light
    fill_data = bpy.data.lights.new("Warm_Fill", type="AREA")
    fill_data.energy = 6.5
    fill_data.color = (1.0, 0.85, 0.70)
    fill_data.size = 0.8
    fill_obj = bpy.data.objects.new("Warm_Fill", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (-0.55, -0.30, 0.38)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, 0.12)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Rim light
    rim_data = bpy.data.lights.new("Warm_Rim", type="AREA")
    rim_data.energy = 9.0
    rim_data.color = (1.0, 0.80, 0.58)
    rim_data.size = 0.5
    rim_obj = bpy.data.objects.new("Warm_Rim", rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (-0.15, 0.60, 0.52)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, 0.14)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Camera framing 3/4 view
    center = 0.5 * (bounds_min + bounds_max)
    cam_data = bpy.data.cameras.new("Preview_Camera")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("Preview_Camera", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.31, -0.37, center.z + 0.17)
    cam_dir = (center + Vector((0.0, 0.0, -0.01))) - cam_obj.location
    cam_obj.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main() -> None:
    reset_scene()
    mats = build_materials()

    saucer = build_terracotta_saucer(mats["terracotta"])
    pot = build_terracotta_pot(mats["terracotta"])
    soil = build_soil_mound(mats["soil"])
    foliage = build_pothos_foliage(mats)

    all_objs = [saucer, pot, soil, *foliage]
    bmin, bmax = normalize_root_transform(all_objs)
    tris = count_triangles(all_objs)
    dims = bmax - bmin

    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    valid_glb, glb_size = verify_glb(GLB_PATH)
    render_preview(bmin, bmax, PREVIEW_PATH)

    print(
        f"[pothos_plant_3d] valid_glb={valid_glb} size={glb_size}B tris={tris} "
        f"dims=({dims.x:.3f}m, {dims.y:.3f}m, {dims.z:.3f}m) "
        f"z_range=({bmin.z:.4f}, {bmax.z:.4f})"
    )


if __name__ == "__main__":
    main()
