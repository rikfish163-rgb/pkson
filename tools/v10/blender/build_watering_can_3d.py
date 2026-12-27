#!/usr/bin/env python3
"""
Builder for Wave 2B Prop: watering_can_3d
Cozy sage-green small balcony plastic/enamel watering can with slender spout
and brass-faced shower rose.

Usage:
    blender --background --python tools/v10/blender/build_watering_can_3d.py
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", "watering_can_3d.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", "watering_can_3d_preview.png")


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------
def make_principled_mat(
    name: str,
    base_color: tuple,
    roughness: float = 0.45,
    metallic: float = 0.0,
    specular: float = 0.5,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.15,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = mat.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color[:3], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    return mat


def create_materials():
    return {
        "sage_body": make_principled_mat(
            "SageCanBody",
            base_color=(0.22, 0.37, 0.27),
            roughness=0.38,
            metallic=0.0,
            specular=0.48,
            coat_weight=0.14,
            coat_roughness=0.22,
        ),
        "sage_dark": make_principled_mat(
            "SageInterior",
            base_color=(0.14, 0.24, 0.18),
            roughness=0.58,
            metallic=0.0,
            specular=0.30,
        ),
        "cream_trim": make_principled_mat(
            "CreamEnamelTrim",
            base_color=(0.86, 0.80, 0.68),
            roughness=0.34,
            metallic=0.0,
            specular=0.50,
            coat_weight=0.15,
            coat_roughness=0.20,
        ),
        "brass_rose": make_principled_mat(
            "BrassShowerRose",
            base_color=(0.76, 0.57, 0.28),
            roughness=0.28,
            metallic=0.90,
            specular=0.65,
        ),
        "nozzle_dark": make_principled_mat(
            "NozzleDark",
            base_color=(0.16, 0.13, 0.10),
            roughness=0.70,
            metallic=0.25,
        ),
    }


# ---------------------------------------------------------------------------
# Procedural Mesh Helpers
# ---------------------------------------------------------------------------
def smooth_by_angle(obj, angle_deg: float = 38.0):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle_deg))
    obj.select_set(False)


def build_swept_tube(
    name: str,
    points: list,
    radii: list,
    ring_segs: int,
    mat,
    cap_start: bool = True,
    cap_end: bool = True,
):
    """Sweep a circular cross-section along 3D points with per-point radius."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    rings = []
    n = len(points)
    prev_up = Vector((0.0, 0.0, 1.0))

    for i in range(n):
        p = points[i]
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        # Parallel-transport frame
        side = tangent.cross(prev_up)
        if side.length < 1e-5:
            side = tangent.cross(Vector((1.0, 0.0, 0.0)))
        side.normalize()
        up = side.cross(tangent).normalized()
        prev_up = up

        r = radii[i]
        ring = []
        for s in range(ring_segs):
            ang = (2.0 * math.pi * s) / ring_segs
            offset = (side * math.cos(ang) + up * math.sin(ang)) * r
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(ring_segs):
            ns = (s + 1) % ring_segs
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))

    if cap_start:
        bm.faces.new(list(reversed(rings[0])))
    if cap_end:
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mat)
    smooth_by_angle(obj, 45.0)
    return obj


def build_lathe_profile(name: str, profile_rz: list, segs: int, mat, closed_bottom: bool = True):
    """Revolve a 2D (radius, z) profile around the Z axis."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for s in range(segs):
            ns = (s + 1) % segs
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))

    if closed_bottom:
        bm.faces.new(list(reversed(rings[0])))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mat)
    smooth_by_angle(obj, 42.0)
    return obj


# ---------------------------------------------------------------------------
# Watering Can Assembly (Blender Z-up, spout pointing toward -Y)
# ---------------------------------------------------------------------------
def build_watering_can():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = create_materials()
    parts = []

    # 1. Main Vessel Body (lathe with rolled foot, gentle belly, neck, and inner wall)
    # Height ~0.132 m, max diameter ~0.116 m
    body_profile = [
        (0.048, 0.000),  # bottom foot outer
        (0.054, 0.004),  # foot flare
        (0.057, 0.016),  # lower belly
        (0.058, 0.055),  # mid belly
        (0.054, 0.105),  # upper taper
        (0.051, 0.124),  # neck
        (0.054, 0.130),  # outer rolled lip
        (0.053, 0.134),  # top lip crest
        (0.049, 0.132),  # inner lip
        (0.047, 0.122),  # inner neck
        (0.050, 0.055),  # inner wall
        (0.044, 0.008),  # inner bottom edge
        (0.001, 0.008),  # inner bottom center
    ]
    body = build_lathe_profile("CanVesselBody", body_profile, segs=32, mat=mats["sage_body"], closed_bottom=True)
    parts.append(body)

    # 2. Cream Enamel Decorative Rim Ring (hugging top lip)
    rim_profile = [
        (0.0515, 0.126),
        (0.0552, 0.129),
        (0.0552, 0.1335),
        (0.0525, 0.1355),
        (0.0485, 0.1335),
        (0.0485, 0.129),
        (0.0515, 0.126),
    ]
    rim = build_lathe_profile("CanCreamRim", rim_profile, segs=32, mat=mats["cream_trim"], closed_bottom=False)
    parts.append(rim)

    # 3. Half-moon Front Splash Guard (covers front half of top opening toward -Y)
    mesh_sg = bpy.data.meshes.new("FrontSplashGuard")
    sg_obj = bpy.data.objects.new("FrontSplashGuard", mesh_sg)
    bpy.context.collection.objects.link(sg_obj)
    bm_sg = bmesh.new()
    sg_segs = 16
    sg_r = 0.049
    sg_z_bot = 0.126
    sg_z_top = 0.130
    top_arc = []
    bot_arc = []
    for i in range(sg_segs + 1):
        # Angle from pi to 2*pi (-X -> -Y -> +X)
        ang = math.pi + (math.pi * i) / sg_segs
        x = sg_r * math.cos(ang)
        y = sg_r * math.sin(ang)
        top_arc.append(bm_sg.verts.new((x, y, sg_z_top)))
        bot_arc.append(bm_sg.verts.new((x, y, sg_z_bot)))
    # Straight chord edge at Y = -0.004
    bm_sg.faces.new(top_arc)
    bm_sg.faces.new(list(reversed(bot_arc)))
    for i in range(sg_segs):
        bm_sg.faces.new((bot_arc[i], bot_arc[i + 1], top_arc[i + 1], top_arc[i]))
    bm_sg.faces.new((bot_arc[-1], bot_arc[0], top_arc[0], top_arc[-1]))
    bmesh.ops.recalc_face_normals(bm_sg, faces=bm_sg.faces)
    bm_sg.to_mesh(mesh_sg)
    bm_sg.free()
    sg_obj.data.materials.append(mats["sage_body"])
    smooth_by_angle(sg_obj, 35.0)
    parts.append(sg_obj)

    # 4. Slender Curved Spout (sweeping from lower-front -Y out and up)
    spout_pts = []
    spout_rads = []
    num_spout = 16
    for i in range(num_spout):
        t = i / (num_spout - 1)
        # Quadratic Bezier from (0, -0.048, 0.028) -> (0, -0.105, 0.068) -> (0, -0.142, 0.142)
        p0 = Vector((0.0, -0.047, 0.028))
        p1 = Vector((0.0, -0.108, 0.056))
        p2 = Vector((0.0, -0.144, 0.140))
        pt = ((1 - t) ** 2) * p0 + 2 * (1 - t) * t * p1 + (t ** 2) * p2
        rad = 0.0135 * (1.0 - t) + 0.0058 * t
        spout_pts.append(pt)
        spout_rads.append(rad)
    spout = build_swept_tube("SlenderSpout", spout_pts, spout_rads, ring_segs=18, mat=mats["sage_body"])
    parts.append(spout)

    # Spout base reinforcing collar
    collar_pts = [Vector((0.0, -0.045, 0.027)), Vector((0.0, -0.056, 0.032))]
    collar = build_swept_tube("SpoutBaseCollar", collar_pts, [0.0165, 0.0145], ring_segs=18, mat=mats["cream_trim"])
    parts.append(collar)

    # 5. Shower Rose (flared nozzle head at tip of spout)
    tip_pos = spout_pts[-1]
    tip_dir = (spout_pts[-1] - spout_pts[-2]).normalized()
    rose_pts = [
        tip_pos - tip_dir * 0.004,
        tip_pos + tip_dir * 0.004,
        tip_pos + tip_dir * 0.014,
        tip_pos + tip_dir * 0.020,
    ]
    rose_rads = [0.0068, 0.0085, 0.0185, 0.0200]
    rose_body = build_swept_tube("ShowerRoseBody", rose_pts, rose_rads, ring_segs=22, mat=mats["cream_trim"])
    parts.append(rose_body)

    # Brass perforated faceplate at the end of the shower rose
    face_pts = [
        tip_pos + tip_dir * 0.0195,
        tip_pos + tip_dir * 0.0225,
    ]
    rose_face = build_swept_tube("ShowerRoseBrassFace", face_pts, [0.0192, 0.0178], ring_segs=22, mat=mats["brass_rose"])
    parts.append(rose_face)

    # Small nozzle dot accents on the brass faceplate (2 concentric rings of subtle dots)
    # Build an orthonormal basis around tip_dir
    up_ref = Vector((1.0, 0.0, 0.0))
    u_ax = tip_dir.cross(up_ref).normalized()
    v_ax = u_ax.cross(tip_dir).normalized()
    face_center = tip_pos + tip_dir * 0.0226

    dot_mesh = bpy.data.meshes.new("RoseNozzleDots")
    dot_obj = bpy.data.objects.new("RoseNozzleDots", dot_mesh)
    bpy.context.collection.objects.link(dot_obj)
    bm_dots = bmesh.new()

    dot_positions = [face_center]
    for ring_r, count in ((0.0065, 6), (0.0125, 10)):
        for k in range(count):
            a = (2.0 * math.pi * k) / count
            dot_positions.append(face_center + (u_ax * math.cos(a) + v_ax * math.sin(a)) * ring_r)

    for dp in dot_positions:
        res = bmesh.ops.create_icosphere(bm_dots, subdivisions=1, radius=0.0012)
        bmesh.ops.translate(bm_dots, vec=tuple(dp), verts=res["verts"])

    bm_dots.to_mesh(dot_mesh)
    bm_dots.free()
    dot_obj.data.materials.append(mats["nozzle_dark"])
    smooth_by_angle(dot_obj, 45.0)
    parts.append(dot_obj)

    # 6. Ergonomic Swept Handle (rear +Y side, from upper rim down to lower rear)
    handle_pts = []
    handle_rads = []
    num_h = 20
    h0 = Vector((0.0, 0.050, 0.125))
    h1 = Vector((0.0, 0.118, 0.140))
    h2 = Vector((0.0, 0.116, 0.036))
    h3 = Vector((0.0, 0.052, 0.034))
    for i in range(num_h):
        t = i / (num_h - 1)
        mt = 1.0 - t
        pt = (mt ** 3) * h0 + 3 * (mt ** 2) * t * h1 + 3 * mt * (t ** 2) * h2 + (t ** 3) * h3
        # Slight comfortable thickening in the middle grip
        rad = 0.0068 + 0.0018 * math.sin(math.pi * t)
        handle_pts.append(pt)
        handle_rads.append(rad)
    handle = build_swept_tube("CanHandle", handle_pts, handle_rads, ring_segs=14, mat=mats["sage_body"])
    parts.append(handle)

    # Cream handle grip sleeve at upper-rear curve
    grip_pts = handle_pts[5:13]
    grip_rads = [r + 0.0012 for r in handle_rads[5:13]]
    grip = build_swept_tube("CanHandleGrip", grip_pts, grip_rads, ring_segs=14, mat=mats["cream_trim"])
    parts.append(grip)

    # -----------------------------------------------------------------------
    # Normalize Pivot & Verify Bounds / Tri Count
    # -----------------------------------------------------------------------
    mesh_objs = [o for o in parts if o.type == "MESH"]

    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))
    total_tris = 0

    for o in mesh_objs:
        bm_chk = bmesh.new()
        bm_chk.from_mesh(o.data)
        bmesh.ops.triangulate(bm_chk, faces=bm_chk.faces)
        total_tris += len(bm_chk.faces)
        bm_chk.free()

        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)

    shift = Vector((
        -0.5 * (min_v.x + max_v.x),
        -0.5 * (min_v.y + max_v.y),
        -min_v.z,
    ))
    for o in mesh_objs:
        o.location += shift

    bpy.context.view_layer.update()
    dims = max_v - min_v
    print(f"[INFO] Mesh objects: {len(mesh_objs)}")
    print(f"[INFO] Total triangles: {total_tris}")
    print(f"[INFO] Dimensions (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")

    # Export GLB
    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"[INFO] Exported GLB -> {GLB_OUT}")
    return total_tris, dims


# ---------------------------------------------------------------------------
# Warm 2700K Turntable Preview Render
# ---------------------------------------------------------------------------
def render_preview(dims: Vector):
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)

    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = make_principled_mat(
        "StudioFloor",
        base_color=(0.34, 0.30, 0.26),
        roughness=0.82,
        specular=0.20,
    )
    floor.data.materials.append(floor_mat)

    world = bpy.data.worlds.new("WarmStudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.22, 0.19, 0.16, 1.0)
        bg.inputs["Strength"].default_value = 0.70

    key_data = bpy.data.lights.new(name="WarmKey2700K", type="AREA")
    key_data.energy = 18.0
    key_data.color = (1.0, 0.78, 0.54)
    key_data.size = 0.55
    key_obj = bpy.data.objects.new(name="WarmKey2700K", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (-0.45, -0.42, 0.45)
    key_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.45)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new(name="SoftFill", type="AREA")
    fill_data.energy = 7.0
    fill_data.color = (0.95, 0.88, 0.78)
    fill_data.size = 0.75
    fill_obj = bpy.data.objects.new(name="SoftFill", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (0.48, -0.40, 0.26)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.42)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new(name="WarmRim", type="AREA")
    rim_data.energy = 12.0
    rim_data.color = (1.0, 0.86, 0.70)
    rim_data.size = 0.45
    rim_obj = bpy.data.objects.new(name="WarmRim", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (0.30, 0.44, 0.40)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.45)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 48.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    target = Vector((0.0, 0.0, dims.z * 0.48))
    cam_obj.location = Vector((0.36, -0.34, 0.25))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PREVIEW_OUT
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "None"

    bpy.ops.render.render(write_still=True)
    print(f"[INFO] Rendered preview -> {PREVIEW_OUT}")


def verify_glb(path: str):
    assert os.path.isfile(path), f"Missing GLB: {path}"
    size_bytes = os.path.getsize(path)
    assert size_bytes > 1000, f"GLB too small: {size_bytes} bytes"
    with open(path, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF", f"Invalid GLB magic: {magic}"
        assert version == 2, f"Unsupported glTF version: {version}"
        assert length == size_bytes, f"Header length {length} != file size {size_bytes}"
        chunk0_len, chunk0_type = struct.unpack("<I4s", f.read(8))
        assert chunk0_type == b"JSON", f"Expected JSON chunk, got {chunk0_type}"
        gltf_json = json.loads(f.read(chunk0_len).decode("utf-8"))
    print(
        f"[VERIFY] GLB valid: size={size_bytes} bytes, meshes={len(gltf_json.get('meshes', []))}, materials={len(gltf_json.get('materials', []))}"
    )


if __name__ == "__main__":
    tris, dims = build_watering_can()
    verify_glb(GLB_OUT)
    render_preview(dims)
