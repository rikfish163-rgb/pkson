"""Build keepsake_wooden_tray_3d.glb and 512x512 warm 2700K preview PNG.

Handcrafted warm honey-oak tabletop keepsake tray with chamfered raised walls,
interlocking corner finger joints, subtle side carry scoops, recessed oak base,
felt corner pads, and a soft cream cotton liner mat with piped border trim.
"""

import math
import os
import struct
import bpy
import bmesh
import numpy as np
from mathutils import Vector

# ---------------------------------------------------------------------------
# Output Paths
# ---------------------------------------------------------------------------
ROOT_DIR = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(ROOT_DIR, "game/assets/models/v10/keepsake_wooden_tray_3d.glb")
PREVIEW_PATH = os.path.join(ROOT_DIR, "build/v10/glb_previews/keepsake_wooden_tray_3d_preview.png")

os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)

# ---------------------------------------------------------------------------
# Tray Dimensions (meters, Blender Z-up -> glTF +Y up)
# ---------------------------------------------------------------------------
OUTER_W = 0.280       # X span: -0.140 .. +0.140
OUTER_D = 0.200       # Y span: -0.100 .. +0.100
TOTAL_H = 0.036       # Z span: 0.000 .. 0.036
WALL_T = 0.011        # Wall thickness
PAD_H = 0.0015        # Felt pad height (base rests at Z=0)
WALL_Z0 = PAD_H       # 0.0015
WALL_Z1 = TOTAL_H     # 0.0360
WALL_H = WALL_Z1 - WALL_Z0
N_FINGERS = 5         # Alternating interlocking corner fingers
BASE_Z0 = WALL_Z0 + 0.0015
BASE_Z1 = BASE_Z0 + 0.0065  # 0.0095
LINER_Z0 = BASE_Z1
LINER_Z1 = LINER_Z0 + 0.0055  # 0.0150


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------------------
# Procedural Texture Generation (deterministic numpy -> packed bpy.data.images)
# ---------------------------------------------------------------------------
def make_image_from_rgba(name: str, rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel())
    img.pack()
    return img


def generate_oak_textures(name_prefix: str, tint_scale: float = 1.0, seed: int = 42):
    """Generate deterministic warm honey-oak longitudinal grain albedo + roughness + bump."""
    size = 512
    y_idx, x_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    # Grain runs along U (horizontal in UV space)
    u = x_idx
    v = y_idx

    rng = np.random.default_rng(seed)
    # Subtle organic cathedrals & longitudinal fibers (no harsh sine zebra stripes)
    warp = (
        0.025 * np.sin(2.0 * math.pi * u * 1.0 + 0.4)
        + 0.012 * np.sin(2.0 * math.pi * u * 2.0 + 1.7)
        + 0.005 * np.sin(2.0 * math.pi * v * 4.0)
    )
    rings = 0.5 + 0.5 * np.sin((v * 14.0 + warp * 10.0) * 2.0 * math.pi)
    rings = np.power(rings, 0.75)

    # Fine longitudinal oak pores
    fine_fibers = 0.5 + 0.5 * np.sin((v * 95.0 + u * 2.0 + warp * 6.0) * 2.0 * math.pi)
    pore_noise = rng.normal(0.0, 0.028, (size, size)).astype(np.float32)
    # Stretch noise along U by averaging horizontally
    pore_streak = 0.5 * pore_noise + 0.5 * np.roll(pore_noise, 1, axis=1)

    grain = np.clip(0.52 * rings + 0.30 * fine_fibers + pore_streak + 0.08, 0.0, 1.0)

    # Warm honey-oak palette
    dark_oak = np.array([0.46, 0.25, 0.10], dtype=np.float32) * tint_scale
    light_oak = np.array([0.72, 0.44, 0.18], dtype=np.float32) * tint_scale
    rgb = dark_oak[None, None, :] * (1.0 - grain[:, :, None]) + light_oak[None, None, :] * grain[:, :, None]
    alpha = np.ones((size, size, 1), dtype=np.float32)
    albedo_img = make_image_from_rgba(f"{name_prefix}_albedo", np.concatenate([rgb, alpha], axis=-1), "sRGB")

    rough_val = 0.48 - 0.12 * grain
    rough_rgba = np.stack([rough_val, rough_val, rough_val, np.ones_like(rough_val)], axis=-1)
    rough_img = make_image_from_rgba(f"{name_prefix}_rough", rough_rgba, "Non-Color")

    bump_val = 0.42 + 0.40 * grain
    bump_rgba = np.stack([bump_val, bump_val, bump_val, np.ones_like(bump_val)], axis=-1)
    bump_img = make_image_from_rgba(f"{name_prefix}_bump", bump_rgba, "Non-Color")

    return albedo_img, rough_img, bump_img


def generate_cotton_textures(name_prefix: str, base_rgb=(0.86, 0.80, 0.69)):
    """Generate deterministic soft cream woven cotton albedo + roughness + bump."""
    size = 512
    y_idx, x_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size

    # Fine plain-weave cross-hatch pattern (high frequency, soft contrast)
    freq = 160.0
    warp = 0.5 + 0.5 * np.sin(x_idx * freq * 2.0 * math.pi)
    weft = 0.5 + 0.5 * np.sin(y_idx * freq * 2.0 * math.pi)
    checker = ((np.floor(x_idx * freq) + np.floor(y_idx * freq)) % 2.0)
    weave = checker * warp + (1.0 - checker) * weft

    rng = np.random.default_rng(108)
    slub = 0.015 * np.sin(x_idx * 18.0 * 2.0 * math.pi + 0.4) + 0.015 * np.sin(y_idx * 15.0 * 2.0 * math.pi)
    noise = rng.normal(0.0, 0.015, (size, size)).astype(np.float32)

    tone = np.clip(0.94 + 0.05 * weave + slub + noise, 0.82, 1.02)
    base = np.array(base_rgb, dtype=np.float32)
    rgb = np.clip(base[None, None, :] * tone[:, :, None], 0.0, 1.0)
    alpha = np.ones((size, size, 1), dtype=np.float32)
    albedo_img = make_image_from_rgba(f"{name_prefix}_albedo", np.concatenate([rgb, alpha], axis=-1), "sRGB")

    rough_val = np.clip(0.89 + 0.05 * (1.0 - weave), 0.82, 0.96)
    rough_rgba = np.stack([rough_val, rough_val, rough_val, np.ones_like(rough_val)], axis=-1)
    rough_img = make_image_from_rgba(f"{name_prefix}_rough", rough_rgba, "Non-Color")

    bump_val = np.clip(0.38 + 0.46 * weave + 0.12 * noise, 0.0, 1.0)
    bump_rgba = np.stack([bump_val, bump_val, bump_val, np.ones_like(bump_val)], axis=-1)
    bump_img = make_image_from_rgba(f"{name_prefix}_bump", bump_rgba, "Non-Color")

    return albedo_img, rough_img, bump_img


def create_textured_material(
    name: str,
    albedo_img: bpy.types.Image,
    rough_img: bpy.types.Image,
    bump_img: bpy.types.Image,
    bump_strength: float = 0.08,
    sheen_weight: float = 0.0,
    coat_weight: float = 0.0,
    uv_scale: float = 1.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    bsdf.inputs["Sheen Weight"].default_value = sheen_weight
    bsdf.inputs["Sheen Roughness"].default_value = 0.65
    bsdf.inputs["Coat Weight"].default_value = coat_weight
    bsdf.inputs["Coat Roughness"].default_value = 0.35
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-600, 0)
    mapping = nodes.new("ShaderNodeMapping")
    mapping.location = (-400, 0)
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    tex_alb = nodes.new("ShaderNodeTexImage")
    tex_alb.image = albedo_img
    tex_alb.location = (-120, 240)
    links.new(mapping.outputs["Vector"], tex_alb.inputs["Vector"])
    links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])

    tex_rgh = nodes.new("ShaderNodeTexImage")
    tex_rgh.image = rough_img
    tex_rgh.location = (-120, -20)
    links.new(mapping.outputs["Vector"], tex_rgh.inputs["Vector"])
    links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    tex_bmp = nodes.new("ShaderNodeTexImage")
    tex_bmp.image = bump_img
    tex_bmp.location = (-120, -280)
    links.new(mapping.outputs["Vector"], tex_bmp.inputs["Vector"])

    bump = nodes.new("ShaderNodeBump")
    bump.location = (80, -240)
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.002
    links.new(tex_bmp.outputs["Color"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def create_simple_material(name: str, rgba, roughness: float = 0.9) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


# ---------------------------------------------------------------------------
# UV Projection Helper
# ---------------------------------------------------------------------------
def assign_box_uvs(obj: bpy.types.Object, scale: float = 3.5):
    """Assign clean deterministic box-projected UVs in bmesh."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                # Side walls run along Y, so Y is the longitudinal U axis
                u, v = co.y * scale, co.z * scale
            else:
                # Front/Back walls run along X, so X is the longitudinal U axis
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u + 0.5, v + 0.5)
    bm.to_mesh(mesh)
    bm.free()


def finalize_mesh_object(obj: bpy.types.Object, bevel_width: float = 0.0008, bevel_segments: int = 2):
    """Apply smooth shading and a clean chamfer bevel modifier."""
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True

    if bevel_width > 0.0:
        bev = obj.modifiers.new(name="Chamfer", type="BEVEL")
        bev.width = bevel_width
        bev.segments = bevel_segments
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(32.0)
        bev.harden_normals = False
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=bev.name)

    assign_box_uvs(obj)


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------
def build_finger_jointed_wall(
    name: str,
    axis: str,
    sign: int,
    mat: bpy.types.Material,
    add_handle_scoop: bool = False,
) -> bpy.types.Object:
    """Build a raised oak wall with real 3D interlocking corner finger joints.

    axis == 'Y': Front/Back wall (runs along X, placed at Y = sign * (OUTER_D/2 - WALL_T/2))
                 Extends to full OUTER_W/2 on even finger bands (0, 2, 4).
    axis == 'X': Left/Right wall (runs along Y, placed at X = sign * (OUTER_W/2 - WALL_T/2))
                 Extends to full OUTER_D/2 on odd finger bands (1, 3).
    """
    bm = bmesh.new()
    finger_h = WALL_H / N_FINGERS
    half_w = OUTER_W * 0.5
    half_d = OUTER_D * 0.5

    # Build each Z finger band as a clean box segment, then merge doubles
    for i in range(N_FINGERS):
        z0 = WALL_Z0 + i * finger_h
        z1 = WALL_Z0 + (i + 1) * finger_h

        if axis == "Y":
            is_extended = (i % 2 == 0)
            x_ext = half_w if is_extended else (half_w - WALL_T)
            y0 = sign * (half_d - WALL_T)
            y1 = sign * half_d
            ymin, ymax = min(y0, y1), max(y0, y1)
            xmin, xmax = -x_ext, x_ext
            nx_segs = 1
            ny_segs = 1
        else:
            is_extended = (i % 2 == 1)
            y_ext = half_d if is_extended else (half_d - WALL_T)
            x0 = sign * (half_w - WALL_T)
            x1 = sign * half_w
            xmin, xmax = min(x0, x1), max(x0, x1)
            ymin, ymax = -y_ext, y_ext
            nx_segs = 1
            ny_segs = 18 if (add_handle_scoop and i == N_FINGERS - 1) else 1

        # Subdivided grid along Y for smooth thumb scoop on top band of side walls
        ys = [ymin + (ymax - ymin) * k / ny_segs for k in range(ny_segs + 1)]
        xs = [xmin + (xmax - xmin) * k / nx_segs for k in range(nx_segs + 1)]

        for ix in range(nx_segs):
            for iy in range(ny_segs):
                vx0, vx1 = xs[ix], xs[ix + 1]
                vy0, vy1 = ys[iy], ys[iy + 1]

                def top_z(y_val: float) -> float:
                    if not (add_handle_scoop and i == N_FINGERS - 1):
                        return z1
                    # Smooth central finger-grip scoop (cos bell over |y| < 0.042)
                    scoop_r = 0.042
                    if abs(y_val) >= scoop_r:
                        return z1
                    t = 0.5 * (1.0 + math.cos(math.pi * y_val / scoop_r))
                    return z1 - 0.0055 * t

                tz0 = top_z(vy0)
                tz1 = top_z(vy1)

                v000 = bm.verts.new((vx0, vy0, z0))
                v100 = bm.verts.new((vx1, vy0, z0))
                v110 = bm.verts.new((vx1, vy1, z0))
                v010 = bm.verts.new((vx0, vy1, z0))

                v001 = bm.verts.new((vx0, vy0, tz0))
                v101 = bm.verts.new((vx1, vy0, tz0))
                v111 = bm.verts.new((vx1, vy1, tz1))
                v011 = bm.verts.new((vx0, vy1, tz1))

                bm.faces.new((v000, v010, v110, v100))  # bottom
                bm.faces.new((v001, v101, v111, v011))  # top
                bm.faces.new((v000, v100, v101, v001))  # -y
                bm.faces.new((v010, v011, v111, v110))  # +y
                bm.faces.new((v000, v001, v011, v010))  # -x
                bm.faces.new((v100, v110, v111, v101))  # +x

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    finalize_mesh_object(obj, bevel_width=0.00075, bevel_segments=2)
    return obj


def build_oak_bottom_panel(mat: bpy.types.Material) -> bpy.types.Object:
    """Recessed warm oak base panel fitted neatly inside the lower walls."""
    bm = bmesh.new()
    in_w = OUTER_W - 2.0 * WALL_T + 0.0004
    in_d = OUTER_D - 2.0 * WALL_T + 0.0004
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= in_w
        v.co.y *= in_d
        v.co.z = BASE_Z0 + (v.co.z + 0.5) * (BASE_Z1 - BASE_Z0)

    mesh = bpy.data.meshes.new("OakBottomPanel")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("OakBottomPanel", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    finalize_mesh_object(obj, bevel_width=0.0005, bevel_segments=1)
    return obj


def build_felt_pads(mat: bpy.types.Material) -> bpy.types.Object:
    """Four thin warm-taupe felt corner pads so base rests cleanly at Z = 0."""
    bm = bmesh.new()
    pad_r = 0.0085
    cx_off = OUTER_W * 0.5 - 0.018
    cy_off = OUTER_D * 0.5 - 0.018

    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            res = bmesh.ops.create_cone(
                bm,
                cap_ends=True,
                cap_tris=False,
                segments=16,
                radius1=pad_r,
                radius2=pad_r * 0.94,
                depth=PAD_H,
            )
            for v in res["verts"]:
                v.co.x += sx * cx_off
                v.co.y += sy * cy_off
                v.co.z += PAD_H * 0.5

    mesh = bpy.data.meshes.new("FeltCornerPads")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("FeltCornerPads", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    finalize_mesh_object(obj, bevel_width=0.0, bevel_segments=1)
    return obj


def build_cotton_liner_mat(mat_cotton: bpy.types.Material, mat_trim: bpy.types.Material) -> tuple:
    """Soft cream cotton liner mat with gently pillowed surface and piped border trim."""
    in_w = OUTER_W - 2.0 * WALL_T - 0.0028
    in_d = OUTER_D - 2.0 * WALL_T - 0.0028
    hx = in_w * 0.5
    hy = in_d * 0.5
    corner_r = 0.010

    # Create subdivided grid for soft organic cotton pillowing & rounded corners
    nx, ny = 28, 20
    bm = bmesh.new()
    top_grid = []
    bot_grid = []

    def clamp_rounded_rect(x: float, y: float) -> tuple:
        # Clamp point into rounded rectangle boundary
        cx = max(-(hx - corner_r), min(hx - corner_r, x))
        cy = max(-(hy - corner_r), min(hy - corner_r, y))
        dx, dy = x - cx, y - cy
        dist = math.hypot(dx, dy)
        if dist > corner_r and dist > 1e-7:
            return cx + dx / dist * corner_r, cy + dy / dist * corner_r
        return x, y

    for ix in range(nx + 1):
        row_top = []
        row_bot = []
        ux = -1.0 + 2.0 * ix / nx
        for iy in range(ny + 1):
            uy = -1.0 + 2.0 * iy / ny
            px, py = clamp_rounded_rect(ux * hx, uy * hy)

            # Edge falloff for soft cushion pillowing + subtle stitched quilted undulation
            edge_x = 1.0 - ux * ux
            edge_y = 1.0 - uy * uy
            pillow = math.sqrt(max(0.0, edge_x * edge_y))
            ripple = 0.00035 * math.sin(ux * 3.0 * math.pi) * math.cos(uy * 2.0 * math.pi)
            tz = LINER_Z1 + 0.0014 * pillow + ripple * pillow
            bz = LINER_Z0

            row_top.append(bm.verts.new((px, py, tz)))
            row_bot.append(bm.verts.new((px, py, bz)))
        top_grid.append(row_top)
        bot_grid.append(row_bot)

    for ix in range(nx):
        for iy in range(ny):
            bm.faces.new((top_grid[ix][iy], top_grid[ix + 1][iy], top_grid[ix + 1][iy + 1], top_grid[ix][iy + 1]))
            bm.faces.new((bot_grid[ix][iy], bot_grid[ix][iy + 1], bot_grid[ix + 1][iy + 1], bot_grid[ix + 1][iy]))

    # Stitch outer perimeter
    for ix in range(nx):
        bm.faces.new((bot_grid[ix][0], bot_grid[ix + 1][0], top_grid[ix + 1][0], top_grid[ix][0]))
        bm.faces.new((bot_grid[ix + 1][ny], bot_grid[ix][ny], top_grid[ix][ny], top_grid[ix + 1][ny]))
    for iy in range(ny):
        bm.faces.new((bot_grid[0][iy + 1], bot_grid[0][iy], top_grid[0][iy], top_grid[0][iy + 1]))
        bm.faces.new((bot_grid[nx][iy], bot_grid[nx][iy + 1], top_grid[nx][iy + 1], top_grid[nx][iy]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("CottonLinerMat")
    bm.to_mesh(mesh)
    bm.free()

    liner_obj = bpy.data.objects.new("CottonLinerMat", mesh)
    bpy.context.collection.objects.link(liner_obj)
    liner_obj.data.materials.append(mat_cotton)
    finalize_mesh_object(liner_obj, bevel_width=0.0, bevel_segments=1)

    # Piped cotton border trim loop around the mat perimeter
    curve_data = bpy.data.curves.new("CottonPipingTrimCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.0014
    curve_data.bevel_resolution = 2
    curve_data.resolution_u = 8

    spline = curve_data.splines.new("POLY")
    pts = []
    # Trace rounded rectangle perimeter
    inset = 0.0018
    rx = hx - inset
    ry = hy - inset
    rc = max(0.003, corner_r - inset)
    corners = [
        (rx - rc, ry - rc, 0.0, math.pi * 0.5),
        (-(rx - rc), ry - rc, math.pi * 0.5, math.pi),
        (-(rx - rc), -(ry - rc), math.pi, math.pi * 1.5),
        (rx - rc, -(ry - rc), math.pi * 1.5, math.pi * 2.0),
    ]
    z_trim = LINER_Z1 + 0.0005
    for cx, cy, a0, a1 in corners:
        for k in range(6):
            ang = a0 + (a1 - a0) * k / 5.0
            pts.append((cx + rc * math.cos(ang), cy + rc * math.sin(ang), z_trim))

    spline.points.add(len(pts) - 1)
    for idx, (px, py, pz) in enumerate(pts):
        spline.points[idx].co = (px, py, pz, 1.0)
    spline.use_cyclic_u = True

    curve_obj = bpy.data.objects.new("CottonPipingTrim", curve_data)
    bpy.context.collection.objects.link(curve_obj)
    bpy.context.view_layer.objects.active = curve_obj
    curve_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    trim_obj = bpy.context.active_object
    trim_obj.data.materials.append(mat_trim)
    finalize_mesh_object(trim_obj, bevel_width=0.0, bevel_segments=1)

    return liner_obj, trim_obj


# ---------------------------------------------------------------------------
# Build Assembly, Export GLB, Render 2700K Preview
# ---------------------------------------------------------------------------
def build_tray():
    oak_h_alb, oak_h_rgh, oak_h_bmp = generate_oak_textures("OakLong", tint_scale=1.0, seed=42)
    oak_v_alb, oak_v_rgh, oak_v_bmp = generate_oak_textures("OakSide", tint_scale=0.90, seed=84)
    cot_alb, cot_rgh, cot_bmp = generate_cotton_textures("CreamCotton", base_rgb=(0.86, 0.80, 0.69))
    trm_alb, trm_rgh, trm_bmp = generate_cotton_textures("CottonTrim", base_rgb=(0.76, 0.68, 0.56))

    mat_oak_long = create_textured_material(
        "HoneyOak_Long", oak_h_alb, oak_h_rgh, oak_h_bmp, bump_strength=0.07, coat_weight=0.12, uv_scale=1.2
    )
    mat_oak_side = create_textured_material(
        "HoneyOak_Side", oak_v_alb, oak_v_rgh, oak_v_bmp, bump_strength=0.08, coat_weight=0.12, uv_scale=1.2
    )
    mat_cotton = create_textured_material(
        "CreamCotton_Liner", cot_alb, cot_rgh, cot_bmp, bump_strength=0.09, sheen_weight=0.38, uv_scale=1.6
    )
    mat_trim = create_textured_material(
        "CreamCotton_Trim", trm_alb, trm_rgh, trm_bmp, bump_strength=0.08, sheen_weight=0.42, uv_scale=2.0
    )
    mat_felt = create_simple_material("Felt_Pad", (0.24, 0.19, 0.15, 1.0), roughness=0.95)

    parts = [
        build_finger_jointed_wall("Wall_Front", "Y", -1, mat_oak_long, add_handle_scoop=False),
        build_finger_jointed_wall("Wall_Back", "Y", 1, mat_oak_long, add_handle_scoop=False),
        build_finger_jointed_wall("Wall_Left", "X", -1, mat_oak_side, add_handle_scoop=True),
        build_finger_jointed_wall("Wall_Right", "X", 1, mat_oak_side, add_handle_scoop=True),
        build_oak_bottom_panel(mat_oak_long),
        build_felt_pads(mat_felt),
    ]
    liner_obj, trim_obj = build_cotton_liner_mat(mat_cotton, mat_trim)
    parts.extend([liner_obj, trim_obj])

    # Parent all parts under an empty root at origin (0, 0, 0)
    root = bpy.data.objects.new("keepsake_wooden_tray_3d", None)
    bpy.context.collection.objects.link(root)
    for p in parts:
        p.parent = root

    # Count total triangles
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for p in parts:
        eval_obj = p.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        eval_obj.to_mesh_clear()

    print(f"[TRAY] Total triangles: {total_tris}")
    return root, parts, total_tris


def export_glb():
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"[TRAY] Exported GLB -> {GLB_PATH}")


def setup_preview_scene_and_render():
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

    # Warm tabletop backdrop (cozy neutral warm cream-taupe, no pitch-black void)
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.38, 0.31, 0.24, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    # Ground plane
    bpy.ops.mesh.primitive_plane_add(size=2.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "PreviewTabletop"
    g_mat = create_simple_material("Tabletop_Mat", (0.28, 0.22, 0.17, 1.0), roughness=0.82)
    ground.data.materials.append(g_mat)

    # Warm 2700K Key Light
    key_data = bpy.data.lights.new("WarmKey2700K", type="AREA")
    key_data.energy = 13.0
    key_data.color = (1.0, 0.76, 0.48)  # ~2700K warm amber-white
    key_data.size = 0.45
    key_obj = bpy.data.objects.new("WarmKey2700K", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.38, -0.36, 0.42)
    direction = Vector((0.0, 0.0, 0.015)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft Fill Light
    fill_data = bpy.data.lights.new("SoftFill", type="AREA")
    fill_data.energy = 6.5
    fill_data.color = (1.0, 0.87, 0.72)
    fill_data.size = 0.65
    fill_obj = bpy.data.objects.new("SoftFill", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.40, -0.25, 0.28)
    direction = Vector((0.0, 0.0, 0.015)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Rim Light to highlight chamfered oak edges & finger joints
    rim_data = bpy.data.lights.new("WarmRim", type="AREA")
    rim_data.energy = 9.0
    rim_data.color = (1.0, 0.80, 0.54)
    rim_data.size = 0.40
    rim_obj = bpy.data.objects.new("WarmRim", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.18, 0.40, 0.30)
    direction = Vector((0.0, 0.0, 0.018)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Camera: 3/4 tabletop angle
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.28, -0.29, 0.21)
    direction = Vector((0.0, 0.0, 0.015)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    bpy.ops.render.render(write_still=True)
    print(f"[TRAY] Rendered preview -> {PREVIEW_PATH}")


def verify_glb_header(path: str):
    with open(path, "rb") as f:
        data = f.read(20)
    magic, version, length = struct.unpack("<4sII", data[:12])
    assert magic == b"glTF", f"Invalid glTF magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    size_bytes = os.path.getsize(path)
    print(f"[TRAY] Verified GLB header: magic={magic.decode()}, version={version}, size={size_bytes} bytes")


def main():
    clear_scene()
    _, _, total_tris = build_tray()
    export_glb()
    verify_glb_header(GLB_PATH)
    setup_preview_scene_and_render()
    print(f"[TRAY] DONE tris={total_tris}")


if __name__ == "__main__":
    main()
