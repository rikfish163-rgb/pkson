"""Build deterministic 3D glTF 2.0 asset: `parcel_box_twine_3d`.

Small warm kraft cardboard community delivery parcel tied neatly with
hemp twine (cross-wrap + top bow knot) and a tucked blank cotton-kraft tag.

Usage:
    blender --background --python tools/v10/blender/build_parcel_box_twine_3d.py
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
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/parcel_box_twine_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/parcel_box_twine_3d_preview.png")

SEED = 2024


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


def create_kraft_image(size: int = 512) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 1)
    y, x = np.mgrid[0:size, 0:size] / float(size)

    # Subtle corrugated rib + recycled paper grain
    flute = 0.014 * np.sin(2.0 * math.pi * x * 42.0)
    grain = (
        0.020 * np.sin(2.0 * math.pi * (x * 9.0 + y * 5.0))
        + rng.normal(0.0, 0.018, (size, size))
    )

    r = 0.71 + flute + grain
    g = 0.54 + flute * 0.8 + grain * 0.85
    b = 0.36 + flute * 0.6 + grain * 0.65

    # Recycled pulp fiber flecks
    fleck = rng.random((size, size))
    dark_f = fleck < 0.018
    light_f = (fleck >= 0.018) & (fleck < 0.030)
    r[dark_f], g[dark_f], b[dark_f] = 0.44, 0.31, 0.20
    r[light_f], g[light_f], b[light_f] = 0.80, 0.66, 0.48

    a = np.ones((size, size), dtype=np.float32)
    return _make_image("Tex_Kraft", np.stack([r, g, b, a], axis=-1))


def create_hemp_image(size: int = 256) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 2)
    y, x = np.mgrid[0:size, 0:size] / float(size)

    # Diagonal twisted fiber strands
    twist = 0.06 * np.sin(2.0 * math.pi * (x * 16.0 + y * 8.0))
    noise = rng.normal(0.0, 0.03, (size, size))
    r = 0.60 + twist + noise
    g = 0.47 + twist * 0.85 + noise * 0.85
    b = 0.31 + twist * 0.65 + noise * 0.65

    a = np.ones((size, size), dtype=np.float32)
    return _make_image("Tex_Hemp", np.stack([r, g, b, a], axis=-1))


def create_paper_image(name: str, base_rgb: tuple[float, float, float], size: int = 256) -> bpy.types.Image:
    rng = np.random.default_rng(SEED + 3)
    noise = rng.normal(0.0, 0.012, (size, size))
    r = base_rgb[0] + noise
    g = base_rgb[1] + noise
    b = base_rgb[2] + noise * 0.8
    a = np.ones((size, size), dtype=np.float32)
    return _make_image(name, np.stack([r, g, b, a], axis=-1))


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

def build_materials() -> dict[str, bpy.types.Material]:
    mats: dict[str, bpy.types.Material] = {}

    def make_tex_mat(name: str, image: bpy.types.Image, roughness: float, spec: float = 0.35) -> bpy.types.Material:
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        bsdf.inputs["Roughness"].default_value = roughness
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = spec
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        return mat

    mats["kraft"] = make_tex_mat("Mat_Kraft_Cardboard", create_kraft_image(), roughness=0.82, spec=0.28)
    mats["hemp"] = make_tex_mat("Mat_Hemp_Twine", create_hemp_image(), roughness=0.88, spec=0.22)
    mats["tag"] = make_tex_mat(
        "Mat_Cotton_Tag", create_paper_image("Tex_Tag", (0.91, 0.86, 0.76)), roughness=0.78, spec=0.25
    )
    mats["label"] = make_tex_mat(
        "Mat_Blank_Label", create_paper_image("Tex_Label", (0.94, 0.91, 0.85)), roughness=0.74, spec=0.28
    )

    tape = bpy.data.materials.new(name="Mat_Packing_Tape")
    tape.use_nodes = True
    bsdf = tape.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.76, 0.62, 0.42, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.36
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.42
    mats["tape"] = tape

    return mats


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------

def box_uv_project(obj: bpy.types.Object, scale: float = 4.0) -> None:
    """Assign clean box-projected UVs to a mesh object."""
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
                u, v = co.x * scale + 0.5, co.y * scale + 0.5
            elif ax >= ay and ax >= az:
                u, v = co.y * scale + 0.5, co.z * scale + 0.5
            else:
                u, v = co.x * scale + 0.5, co.z * scale + 0.5
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def eval_catmull_rom(pts: list[Vector], samples_per_seg: int = 8) -> list[Vector]:
    if len(pts) < 2:
        return pts
    padded = [pts[0] - (pts[1] - pts[0])] + pts + [pts[-1] + (pts[-1] - pts[-2])]
    out: list[Vector] = []
    for i in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[i - 1], padded[i], padded[i + 1], padded[i + 2]
        for s in range(samples_per_seg):
            t = s / float(samples_per_seg)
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
    bm: bmesh.types.BMesh,
    points: list[Vector],
    radius: float,
    sides: int = 8,
    closed: bool = False,
) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    n = len(points)
    if n < 2:
        return

    rings: list[list[bmesh.types.BMVert]] = []
    prev_normal = Vector((0.0, 0.0, 1.0))

    for i, pt in enumerate(points):
        if closed:
            tangent = (points[(i + 1) % n] - points[(i - 1) % n]).normalized()
        elif i == 0:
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

        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            offset = (side * math.cos(ang) + up * math.sin(ang)) * radius
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        i_next = (i + 1) % n
        v0 = (i / float(max(seg_count, 1))) * 8.0
        v1 = ((i + 1) / float(max(seg_count, 1))) * 8.0
        for s in range(sides):
            s_next = (s + 1) % sides
            f = bm.faces.new((rings[i][s], rings[i_next][s], rings[i_next][s_next], rings[i][s_next]))
            u0 = s / float(sides)
            u1 = (s + 1) / float(sides)
            for loop, uv in zip(f.loops, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)]):
                loop[uv_layer].uv = uv

    if not closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


def build_cardboard_box(W: float, D: float, H: float, mat: bpy.types.Material) -> list[bpy.types.Object]:
    """Build main corrugated parcel body + two folded top flaps with center seam."""
    objs: list[bpy.types.Object] = []

    # Main box body (slightly shorter than H so top flaps sit cleanly on top)
    body_h = H - 0.0025
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, body_h * 0.5))
    body = bpy.context.active_object
    body.name = "Parcel_Box_Body"
    body.scale = (W, D, body_h)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    add_bevel_and_apply(body, width=0.0022, segments=2)
    box_uv_project(body, scale=5.0)
    body.data.materials.append(mat)
    set_smooth_shading(body)
    objs.append(body)

    # Two top folded flaps meeting at Y = 0 with a subtle 1.8mm seam
    flap_w = W - 0.001
    flap_d = (D * 0.5) - 0.0012
    flap_h = 0.0026
    for idx, sign in enumerate((-1.0, 1.0)):
        cy = sign * (flap_d * 0.5 + 0.0009)
        cz = body_h + flap_h * 0.5 - 0.0003
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, cy, cz))
        flap = bpy.context.active_object
        flap.name = f"Parcel_Top_Flap_{idx}"
        flap.scale = (flap_w, flap_d, flap_h)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        add_bevel_and_apply(flap, width=0.0008, segments=2)
        box_uv_project(flap, scale=5.0)
        flap.data.materials.append(mat)
        set_smooth_shading(flap)
        objs.append(flap)

    return objs


def build_packing_tape(W: float, D: float, H: float, mat: bpy.types.Material) -> bpy.types.Object:
    """Build matte packing tape strip along the top seam and wrapping down the sides."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    tape_w = 0.036
    hw = W * 0.5 + 0.0007
    top_z = H + 0.0006
    drop_z = H - 0.034

    # Path profile along X-Z plane extruded across Y (-tape_w/2 .. +tape_w/2)
    xz_pts = [
        (-hw, drop_z),
        (-hw, top_z - 0.002),
        (-hw + 0.002, top_z),
        (hw - 0.002, top_z),
        (hw, top_z - 0.002),
        (hw, drop_z),
    ]

    v_front: list[bmesh.types.BMVert] = []
    v_back: list[bmesh.types.BMVert] = []
    for px, pz in xz_pts:
        v_front.append(bm.verts.new((px, -tape_w * 0.5, pz)))
        v_back.append(bm.verts.new((px, tape_w * 0.5, pz)))

    for i in range(len(xz_pts) - 1):
        f = bm.faces.new((v_front[i], v_front[i + 1], v_back[i + 1], v_back[i]))
        for loop in f.loops:
            loop[uv_layer].uv = (0.5, 0.5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Parcel_Packing_Tape")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Parcel_Packing_Tape", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    # Give tape subtle 0.4mm thickness
    mod = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    mod.thickness = 0.0004
    mod.offset = 1.0
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    set_smooth_shading(obj)
    return obj


def build_hemp_twine_and_bow(W: float, D: float, H: float, mat: bpy.types.Material) -> bpy.types.Object:
    """Build cross-wrapped hemp twine loops, center knot, bow loops, and draped tails."""
    bm = bmesh.new()
    r_twine = 0.0017
    pad = 0.0016  # hugs box outside tape/flaps cleanly
    hx = W * 0.5 + pad
    hy = D * 0.5 + pad
    z_top = H + 0.0020
    z_bot = 0.0012
    c = 0.0035  # corner chamfer

    # Loop 1: Transverse wrap (in Y-Z plane at X=0)
    loop_yz = [
        Vector((0.0, -hy + c, z_top)),
        Vector((0.0, 0.0, z_top + 0.0006)),
        Vector((0.0, hy - c, z_top)),
        Vector((0.0, hy, z_top - c)),
        Vector((0.0, hy, z_bot + c)),
        Vector((0.0, hy - c, z_bot)),
        Vector((0.0, 0.0, z_bot)),
        Vector((0.0, -hy + c, z_bot)),
        Vector((0.0, -hy, z_bot + c)),
        Vector((0.0, -hy, z_top - c)),
    ]
    add_tube_to_bmesh(bm, loop_yz, radius=r_twine, sides=8, closed=True)

    # Loop 2: Longitudinal wrap (in X-Z plane at Y=0)
    loop_xz = [
        Vector((-hx + c, 0.0, z_top + 0.0004)),
        Vector((0.0, 0.0, z_top + 0.0010)),
        Vector((hx - c, 0.0, z_top + 0.0004)),
        Vector((hx, 0.0, z_top - c)),
        Vector((hx, 0.0, z_bot + c)),
        Vector((hx - c, 0.0, z_bot)),
        Vector((0.0, 0.0, z_bot)),
        Vector((-hx + c, 0.0, z_bot)),
        Vector((-hx, 0.0, z_bot + c)),
        Vector((-hx, 0.0, z_top - c)),
    ]
    add_tube_to_bmesh(bm, loop_xz, radius=r_twine, sides=8, closed=True)

    # Center knot
    knot_z = z_top + 0.0022
    ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.0042)
    for v in ret["verts"]:
        v.co.z *= 0.72
        v.co += Vector((0.0, 0.0, knot_z))

    # Two natural bow loops resting on top lid
    bow_l = eval_catmull_rom([
        Vector((0.0, 0.0, knot_z)),
        Vector((-0.016, 0.012, knot_z + 0.006)),
        Vector((-0.028, 0.004, knot_z + 0.002)),
        Vector((-0.015, -0.008, knot_z + 0.001)),
        Vector((0.0, 0.0, knot_z)),
    ], samples_per_seg=6)
    add_tube_to_bmesh(bm, bow_l, radius=r_twine * 0.92, sides=7, closed=False)

    bow_r = eval_catmull_rom([
        Vector((0.0, 0.0, knot_z)),
        Vector((0.015, -0.011, knot_z + 0.0055)),
        Vector((0.027, -0.003, knot_z + 0.0018)),
        Vector((0.014, 0.009, knot_z + 0.001)),
        Vector((0.0, 0.0, knot_z)),
    ], samples_per_seg=6)
    add_tube_to_bmesh(bm, bow_r, radius=r_twine * 0.92, sides=7, closed=False)

    # Two relaxed twine tails draping on top lid
    tail_1 = eval_catmull_rom([
        Vector((0.0, 0.0, knot_z)),
        Vector((-0.010, -0.018, knot_z - 0.0005)),
        Vector((-0.024, -0.032, z_top + 0.0008)),
        Vector((-0.034, -0.044, z_top + 0.0004)),
    ], samples_per_seg=5)
    add_tube_to_bmesh(bm, tail_1, radius=r_twine * 0.88, sides=6, closed=False)

    tail_2 = eval_catmull_rom([
        Vector((0.0, 0.0, knot_z)),
        Vector((0.012, 0.016, knot_z - 0.0004)),
        Vector((0.026, 0.028, z_top + 0.0008)),
        Vector((0.038, 0.036, z_top + 0.0004)),
    ], samples_per_seg=5)
    add_tube_to_bmesh(bm, tail_2, radius=r_twine * 0.88, sides=6, closed=False)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Parcel_Hemp_Twine")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Parcel_Hemp_Twine", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_shading(obj)
    return obj


def build_tucked_tag(H: float, tag_mat: bpy.types.Material, twine_mat: bpy.types.Material) -> list[bpy.types.Object]:
    """Build a small blank cotton-kraft tag tucked neatly under the twine near center."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    tw = 0.048
    td = 0.029
    chamfer = 0.006
    pts = [
        (-tw * 0.5 + chamfer, -td * 0.5),
        (tw * 0.5, -td * 0.5),
        (tw * 0.5, td * 0.5),
        (-tw * 0.5 + chamfer, td * 0.5),
        (-tw * 0.5, td * 0.5 - chamfer),
        (-tw * 0.5, -td * 0.5 + chamfer),
    ]
    verts = [bm.verts.new((px, py, 0.0)) for px, py in pts]
    f = bm.faces.new(verts)
    for loop in f.loops:
        co = loop.vert.co
        loop[uv_layer].uv = (co.x / tw + 0.5, co.y / td + 0.5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Parcel_Tucked_Tag")
    bm.to_mesh(mesh)
    bm.free()

    tag = bpy.data.objects.new("Parcel_Tucked_Tag", mesh)
    bpy.context.collection.objects.link(tag)
    tag.data.materials.append(tag_mat)

    mod = tag.modifiers.new(name="Solidify", type="SOLIDIFY")
    mod.thickness = 0.0014
    mod.offset = 1.0
    bpy.context.view_layer.objects.active = tag
    bpy.ops.object.modifier_apply(modifier=mod.name)
    add_bevel_and_apply(tag, width=0.0004, segments=1)
    set_smooth_shading(tag)

    tag.location = Vector((0.032, -0.024, H + 0.0011))
    tag.rotation_euler = Euler((0.0, math.radians(-1.5), math.radians(-26.0)), "XYZ")

    # Small twine tie connecting tag corner to center knot
    tie_bm = bmesh.new()
    tie_pts = eval_catmull_rom([
        Vector((0.0, 0.0, H + 0.0038)),
        Vector((0.010, -0.008, H + 0.0036)),
        Vector((0.016, -0.016, H + 0.0024)),
    ], samples_per_seg=4)
    add_tube_to_bmesh(tie_bm, tie_pts, radius=0.0011, sides=6, closed=False)
    bmesh.ops.recalc_face_normals(tie_bm, faces=tie_bm.faces)
    tie_mesh = bpy.data.meshes.new("Parcel_Tag_Tie")
    tie_bm.to_mesh(tie_mesh)
    tie_bm.free()

    tie_obj = bpy.data.objects.new("Parcel_Tag_Tie", tie_mesh)
    bpy.context.collection.objects.link(tie_obj)
    tie_obj.data.materials.append(twine_mat)
    set_smooth_shading(tie_obj)

    return [tag, tie_obj]


def build_blank_label(H: float, mat: bpy.types.Material) -> bpy.types.Object:
    """Build a clean blank off-white delivery sticker on one corner of the lid."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.056, 0.040, H + 0.0011))
    label = bpy.context.active_object
    label.name = "Parcel_Blank_Label"
    label.scale = (0.064, 0.044, 0.0005)
    label.rotation_euler = Euler((0.0, 0.0, math.radians(3.5)), "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    add_bevel_and_apply(label, width=0.0002, segments=1)
    box_uv_project(label, scale=12.0)
    label.data.materials.append(mat)
    set_smooth_shading(label)
    return label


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
    bg.inputs["Color"].default_value = (0.20, 0.16, 0.13, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("Mat_Preview_Floor")
    floor_mat.use_nodes = True
    fbsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = (0.28, 0.21, 0.16, 1.0)
    fbsdf.inputs["Roughness"].default_value = 0.75
    floor.data.materials.append(floor_mat)

    key_data = bpy.data.lights.new("Warm_Key", type="AREA")
    key_data.energy = 16.0
    key_data.color = (1.0, 0.76, 0.52)
    key_data.size = 0.65
    key_obj = bpy.data.objects.new("Warm_Key", key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (0.42, -0.52, 0.60)
    key_obj.rotation_euler = (Vector((0.0, 0.0, 0.05)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new("Warm_Fill", type="AREA")
    fill_data.energy = 6.0
    fill_data.color = (1.0, 0.85, 0.70)
    fill_data.size = 0.8
    fill_obj = bpy.data.objects.new("Warm_Fill", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (-0.50, -0.28, 0.35)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, 0.05)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new("Warm_Rim", type="AREA")
    rim_data.energy = 8.0
    rim_data.color = (1.0, 0.80, 0.58)
    rim_data.size = 0.5
    rim_obj = bpy.data.objects.new("Warm_Rim", rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (-0.12, 0.55, 0.45)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, 0.06)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    center = 0.5 * (bounds_min + bounds_max)
    cam_data = bpy.data.cameras.new("Preview_Camera")
    cam_data.lens = 54.0
    cam_obj = bpy.data.objects.new("Preview_Camera", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.26, -0.31, center.z + 0.19)
    cam_obj.rotation_euler = (center - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def main() -> None:
    reset_scene()
    mats = build_materials()

    W, D, H = 0.21, 0.16, 0.108
    box_objs = build_cardboard_box(W, D, H, mats["kraft"])
    tape_obj = build_packing_tape(W, D, H, mats["tape"])
    twine_obj = build_hemp_twine_and_bow(W, D, H, mats["hemp"])
    tag_objs = build_tucked_tag(H, mats["tag"], mats["hemp"])
    label_obj = build_blank_label(H, mats["label"])

    all_objs = [*box_objs, tape_obj, twine_obj, *tag_objs, label_obj]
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
        f"[parcel_box_twine_3d] valid_glb={valid_glb} size={glb_size}B tris={tris} "
        f"dims=({dims.x:.3f}m, {dims.y:.3f}m, {dims.z:.3f}m) "
        f"z_range=({bmin.z:.4f}, {bmax.z:.4f})"
    )


if __name__ == "__main__":
    main()
