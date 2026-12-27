"""Build deterministic 3D glTF 2.0 asset: `warm_paper_lantern_3d`.

Small folded cream rice-paper accordion bedside lantern with turned
honey-oak wooden base & top collar, brushed-brass dimmer knob & bail handle,
and soft warm 2700K internal glow.

Usage:
    blender --background --python tools/v10/blender/build_warm_paper_lantern_3d.py
"""

from __future__ import annotations

import math
import os
import struct

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Vector

REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/warm_paper_lantern_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/warm_paper_lantern_3d_preview.png")

SEED = 4012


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
    flat = np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel()
    img.pixels.foreach_set(flat)
    img.pack()
    return img


def create_wood_image(size: int = 512) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 1)
    y, x = np.mgrid[0:size, 0:size] / float(size)

    # Warm honey-oak wood grain bands
    warp = 0.04 * np.sin(2.0 * math.pi * y * 3.0) + 0.02 * np.cos(2.0 * math.pi * x * 5.0)
    rings = 0.5 + 0.5 * np.sin(2.0 * math.pi * (x * 10.0 + warp * 8.0))
    fine = rng.normal(0.0, 0.015, (size, size))

    r = 0.50 + 0.11 * rings + fine
    g = 0.34 + 0.08 * rings + fine * 0.8
    b = 0.20 + 0.05 * rings + fine * 0.6
    a = np.ones((size, size), dtype=np.float32)
    return _make_image("Tex_Lantern_Wood", np.stack([r, g, b, a], axis=-1))


def create_rice_paper_image(size: int = 512) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 2)
    # v: 0=bottom, 1=top; u: 0..1 around circumference
    v, u = np.mgrid[0:size, 0:size] / float(size)

    # Soft mulberry / rice-paper fiber clouding
    fiber = (
        0.022 * np.sin(2.0 * math.pi * (u * 13.0 + v * 7.0))
        + 0.016 * np.cos(2.0 * math.pi * (u * 29.0 - v * 19.0))
        + rng.normal(0.0, 0.014, (size, size))
    )

    # Warm 2700K internal glow gradient (brighter/warmer toward waist v=0.48)
    glow = np.exp(-(((v - 0.48) / 0.36) ** 2))

    # Subtle horizontal rib bands
    rib = 0.028 * np.abs(np.sin(math.pi * v * 10.0))

    r = 0.90 + 0.07 * glow + fiber - rib * 0.5
    g = 0.80 + 0.06 * glow + fiber * 0.9 - rib * 0.65
    b = 0.62 + 0.01 * glow + fiber * 0.7 - rib * 0.85

    # Delicate scattered natural plant fiber flecks
    fleck = rng.random((size, size)) < 0.008
    r[fleck] *= 0.86
    g[fleck] *= 0.82
    b[fleck] *= 0.76

    a = np.ones((size, size), dtype=np.float32)
    return _make_image("Tex_Rice_Paper", np.stack([r, g, b, a], axis=-1))


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

def build_materials() -> dict[str, bpy.types.Material]:
    mats: dict[str, bpy.types.Material] = {}

    # Turned honey-oak wood
    wood_mat = bpy.data.materials.new("Mat_Honey_Oak")
    wood_mat.use_nodes = True
    nt = wood_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = create_wood_image()
    bsdf.inputs["Roughness"].default_value = 0.52
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.35
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["wood"] = wood_mat

    # Folded cream rice paper (soft warm bedside glow, zero neon)
    paper_mat = bpy.data.materials.new("Mat_Rice_Paper")
    paper_mat.use_nodes = True
    paper_mat.use_backface_culling = False
    nt = paper_mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = create_rice_paper_image()
    bsdf.inputs["Roughness"].default_value = 0.78
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    # Gentle warm 2700K internal self-illumination
    if "Emission Color" in bsdf.inputs:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.38
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["paper"] = paper_mat

    # Brushed antique brass (dimmer knob, bail handle, lugs)
    brass_mat = bpy.data.materials.new("Mat_Brushed_Brass")
    brass_mat.use_nodes = True
    bsdf = brass_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.76, 0.59, 0.31, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.85
    bsdf.inputs["Roughness"].default_value = 0.34
    mats["brass"] = brass_mat

    # Warm frosted inner bulb core
    bulb_mat = bpy.data.materials.new("Mat_Warm_Bulb")
    bulb_mat.use_nodes = True
    bsdf = bulb_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 0.86, 0.62, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.30
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (1.0, 0.74, 0.44, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.6
    mats["bulb"] = bulb_mat

    return mats


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------

def create_lathe_mesh(
    name: str,
    profile: list[tuple[float, float]],
    segments: int,
    mat: bpy.types.Material,
) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings: list[list[bmesh.types.BMVert]] = []
    arc_lengths = [0.0]
    for i in range(1, len(profile)):
        dr = profile[i][0] - profile[i - 1][0]
        dz = profile[i][1] - profile[i - 1][1]
        arc_lengths.append(arc_lengths[-1] + math.hypot(dr, dz))
    total_len = max(arc_lengths[-1], 1e-6)

    for r, z in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            ring = []
            for s in range(segments):
                ang = (2.0 * math.pi * s) / segments
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0 = arc_lengths[i] / total_len
        v1 = arc_lengths[i + 1] / total_len
        if len(r0) == 1 and len(r1) > 1:
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((r0[0], r1[s], r1[sn]))
                u0, u1 = s / segments, (s + 1) / segments
                for loop, uv in zip(f.loops, [(0.5 * (u0 + u1), v0), (u0, v1), (u1, v1)]):
                    loop[uv_layer].uv = uv
        elif len(r0) > 1 and len(r1) == 1:
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((r0[s], r1[0], r0[sn]))
                u0, u1 = s / segments, (s + 1) / segments
                for loop, uv in zip(f.loops, [(u0, v0), (0.5 * (u0 + u1), v1), (u1, v0)]):
                    loop[uv_layer].uv = uv
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
                u0, u1 = s / segments, (s + 1) / segments
                for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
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


def build_wood_base(mat: bpy.types.Material) -> bpy.types.Object:
    profile = [
        (0.0, 0.000),
        (0.062, 0.000),
        (0.066, 0.002),
        (0.069, 0.007),
        (0.069, 0.017),
        (0.066, 0.022),
        (0.058, 0.023),
        (0.055, 0.019),
        (0.022, 0.019),
        (0.0, 0.019),
    ]
    base = create_lathe_mesh("Lantern_Wood_Base", profile, segments=32, mat=mat)
    add_bevel_and_apply(base, width=0.0008, segments=2)
    return base


def build_wood_top_ring(mat: bpy.types.Material) -> bpy.types.Object:
    # Open crown collar sitting cleanly at top of accordion shade
    profile = [
        (0.044, 0.212),
        (0.056, 0.212),
        (0.060, 0.215),
        (0.060, 0.223),
        (0.056, 0.227),
        (0.046, 0.227),
        (0.043, 0.224),
        (0.043, 0.215),
        (0.044, 0.212),
    ]
    ring = create_lathe_mesh("Lantern_Wood_Top_Ring", profile, segments=32, mat=mat)
    add_bevel_and_apply(ring, width=0.0007, segments=2)
    return ring


def build_accordion_shade(mat: bpy.types.Material) -> bpy.types.Object:
    """Build a crisp 24-pleat folded cream rice-paper accordion lantern shade."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    pleats = 24
    radial_steps = pleats * 2  # alternating outer ridge & inner valley
    z_rings = 14
    z_bot = 0.020
    z_top = 0.215

    rings: list[list[bmesh.types.BMVert]] = []
    for iz in range(z_rings):
        v = iz / float(z_rings - 1)
        z = z_bot + (z_top - z_bot) * v

        # Soft barrel / lantern silhouette
        barrel = math.sin(v * math.pi)
        base_r = 0.054 + 0.022 * barrel
        # Pleat depth peaks gracefully in the middle, tucks neatly into wooden rings
        pleat_amp = 0.0055 + 0.0045 * barrel

        ring = []
        for s in range(radial_steps):
            ang = (2.0 * math.pi * s) / radial_steps
            is_ridge = (s % 2 == 0)
            r = base_r + (pleat_amp if is_ridge else -pleat_amp)
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for iz in range(z_rings - 1):
        v0 = iz / float(z_rings - 1)
        v1 = (iz + 1) / float(z_rings - 1)
        for s in range(radial_steps):
            sn = (s + 1) % radial_steps
            f = bm.faces.new((rings[iz][s], rings[iz + 1][s], rings[iz + 1][sn], rings[iz][sn]))
            u0 = s / float(radial_steps)
            u1 = (s + 1) / float(radial_steps)
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Lantern_Paper_Shade")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Lantern_Paper_Shade", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    # Keep flat-ish crisp origami creases on the pleats!
    for poly in obj.data.polygons:
        poly.use_smooth = False
    return obj


def build_inner_bulb(mat: bpy.types.Material, brass_mat: bpy.types.Material) -> list[bpy.types.Object]:
    # Small brass socket + frosted warm bulb resting on base center
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.011, depth=0.020, location=(0.0, 0.0, 0.028))
    socket = bpy.context.active_object
    socket.name = "Lantern_Bulb_Socket"
    socket.data.materials.append(brass_mat)
    set_smooth_shading(socket)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=12, radius=0.022, location=(0.0, 0.0, 0.062))
    bulb = bpy.context.active_object
    bulb.name = "Lantern_Inner_Bulb"
    bulb.scale = (1.0, 1.0, 1.35)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bulb.data.materials.append(mat)
    set_smooth_shading(bulb)

    return [socket, bulb]


def build_brass_hardware(mat: bpy.types.Material) -> list[bpy.types.Object]:
    """Build front rotary dimmer knob, side bail handle lugs, and curved brass handle."""
    objs: list[bpy.types.Object] = []

    # Rotary dimmer knob on front-right of wooden base
    ang_knob = math.radians(-58.0)
    kr = 0.0695
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16,
        radius=0.0046,
        depth=0.0065,
        location=(kr * math.cos(ang_knob), kr * math.sin(ang_knob), 0.011),
        rotation=(0.0, math.pi * 0.5, ang_knob),
    )
    knob = bpy.context.active_object
    knob.name = "Lantern_Dimmer_Knob"
    add_bevel_and_apply(knob, width=0.0008, segments=2)
    knob.data.materials.append(mat)
    set_smooth_shading(knob)
    objs.append(knob)

    # Two small brass lugs on opposite sides of top wooden ring
    for idx, sign in enumerate((-1.0, 1.0)):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=12,
            radius=0.0032,
            depth=0.007,
            location=(sign * 0.060, 0.0, 0.220),
            rotation=(0.0, math.pi * 0.5, 0.0),
        )
        lug = bpy.context.active_object
        lug.name = f"Lantern_Handle_Lug_{idx}"
        lug.data.materials.append(mat)
        set_smooth_shading(lug)
        objs.append(lug)

    # Curved brass bail handle (arched gently upward & tilted 16 deg backward)
    bm = bmesh.new()
    segs = 22
    sides = 8
    r_wire = 0.0018
    arch_r = 0.062
    tilt = math.radians(16.0)
    pts: list[Vector] = []
    for i in range(segs + 1):
        t = i / float(segs)
        theta = math.pi * (1.0 - t)  # pi -> 0
        x = arch_r * math.cos(theta)
        z_local = arch_r * 0.78 * math.sin(theta)
        y = z_local * math.sin(tilt)
        z = 0.220 + z_local * math.cos(tilt)
        pts.append(Vector((x, y, z)))

    rings: list[list[bmesh.types.BMVert]] = []
    prev_n = Vector((0.0, 1.0, 0.0))
    for i, pt in enumerate(pts):
        if i == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[i + 1] - pts[i - 1]).normalized()
        if abs(tan.dot(prev_n)) > 0.96:
            prev_n = Vector((0.0, 0.0, 1.0))
        side = tan.cross(prev_n).normalized()
        up = side.cross(tan).normalized()
        prev_n = up
        ring = []
        for s in range(sides):
            a = (2.0 * math.pi * s) / sides
            ring.append(bm.verts.new(pt + (side * math.cos(a) + up * math.sin(a)) * r_wire))
        rings.append(ring)

    for i in range(len(rings) - 1):
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((rings[i][s], rings[i + 1][s], rings[i + 1][sn], rings[i][sn]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    h_mesh = bpy.data.meshes.new("Lantern_Brass_Handle")
    bm.to_mesh(h_mesh)
    bm.free()

    handle = bpy.data.objects.new("Lantern_Brass_Handle", h_mesh)
    bpy.context.collection.objects.link(handle)
    handle.data.materials.append(mat)
    set_smooth_shading(handle)
    objs.append(handle)

    return objs


# ---------------------------------------------------------------------------
# Normalization, Export & Verification
# ---------------------------------------------------------------------------

def normalize_root_transform(objs: list[bpy.types.Object]) -> tuple[Vector, Vector]:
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

    cx = 0.5 * (min_v.x + max_v.x)
    cy = 0.5 * (min_v.y + max_v.y)
    shift = Vector((-cx, -cy, -min_v.z))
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


def render_preview(bounds_min: Vector, bounds_max: Vector, out_path: str) -> None:
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    scene = bpy.context.scene
    if "BLENDER_EEVEE_NEXT" in [e.identifier for e in scene.render.bl_rna.properties["engine"].enum_items]:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    else:
        scene.render.engine = "CYCLES"

    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = out_path

    world = bpy.data.worlds.new("Preview_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.15, 0.12, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("Mat_Preview_Floor")
    floor_mat.use_nodes = True
    fbsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.24, 0.18, 0.14, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(floor_mat)

    # Soft warm 2700K key
    key_data = bpy.data.lights.new("Warm_Key", type="AREA")
    key_data.energy = 12.0
    key_data.color = (1.0, 0.76, 0.52)
    key_data.size = 0.65
    key_obj = bpy.data.objects.new("Warm_Key", key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (0.42, -0.52, 0.55)
    key_obj.rotation_euler = (Vector((0.0, 0.0, 0.12)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Soft fill
    fill_data = bpy.data.lights.new("Warm_Fill", type="AREA")
    fill_data.energy = 4.5
    fill_data.color = (1.0, 0.85, 0.70)
    fill_data.size = 0.8
    fill_obj = bpy.data.objects.new("Warm_Fill", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (-0.50, -0.25, 0.35)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, 0.12)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Gentle warm point light at lantern center for tabletop warm bounce in preview
    inner_l = bpy.data.lights.new("Lantern_Preview_Glow", type="POINT")
    inner_l.energy = 1.6
    inner_l.color = (1.0, 0.72, 0.40)
    inner_l.shadow_soft_size = 0.04
    inner_obj = bpy.data.objects.new("Lantern_Preview_Glow", inner_l)
    scene.collection.objects.link(inner_obj)
    inner_obj.location = (0.0, -0.09, 0.10)

    center = 0.5 * (bounds_min + bounds_max)
    cam_data = bpy.data.cameras.new("Preview_Camera")
    cam_data.lens = 54.0
    cam_obj = bpy.data.objects.new("Preview_Camera", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.28, -0.35, center.z + 0.12)
    cam_obj.rotation_euler = (center - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def main() -> None:
    reset_scene()
    mats = build_materials()

    base = build_wood_base(mats["wood"])
    top_ring = build_wood_top_ring(mats["wood"])
    shade = build_accordion_shade(mats["paper"])
    bulb_objs = build_inner_bulb(mats["bulb"], mats["brass"])
    hw_objs = build_brass_hardware(mats["brass"])

    all_objs = [base, top_ring, shade, *bulb_objs, *hw_objs]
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
        f"[warm_paper_lantern_3d] valid_glb={valid_glb} size={glb_size}B tris={tris} "
        f"dims=({dims.x:.3f}m, {dims.y:.3f}m, {dims.z:.3f}m) "
        f"z_range=({bmin.z:.4f}, {bmax.z:.4f})"
    )


if __name__ == "__main__":
    main()
