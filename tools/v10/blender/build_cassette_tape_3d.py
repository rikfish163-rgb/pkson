#!/usr/bin/env python3
"""
Builder for Wave 4 Prop: cassette_tape_3d
Warm amber-cream vintage audio cassette tape nestled in a hinged clear jewel case
with a warm cream-and-terracotta paper J-card insert (zero baked text).

Usage:
    blender --background --python tools/v10/blender/build_cassette_tape_3d.py
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler


# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", "cassette_tape_3d.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10/glb_previews", "cassette_tape_3d_preview.png")


# ---------------------------------------------------------------------------
# Materials (Warm terracotta-oak-cream Chinese everyday palette, zero neon/text)
# ---------------------------------------------------------------------------
def make_principled_mat(
    name: str,
    base_color: tuple,
    roughness: float = 0.45,
    metallic: float = 0.0,
    specular: float = 0.5,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.12,
    alpha: float = 1.0,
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
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0 and hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def create_materials():
    return {
        "cream_shell": make_principled_mat(
            "CassetteCreamShell",
            base_color=(0.86, 0.79, 0.66),
            roughness=0.36,
            specular=0.50,
            coat_weight=0.14,
            coat_roughness=0.20,
        ),
        "amber_label": make_principled_mat(
            "LabelWarmAmber",
            base_color=(0.74, 0.40, 0.14),
            roughness=0.72,
            specular=0.25,
        ),
        "terracotta_stripe": make_principled_mat(
            "LabelTerracotta",
            base_color=(0.52, 0.19, 0.12),
            roughness=0.70,
            specular=0.25,
        ),
        "paper_cream": make_principled_mat(
            "PaperCream",
            base_color=(0.91, 0.86, 0.75),
            roughness=0.80,
            specular=0.20,
        ),
        "tape_umber": make_principled_mat(
            "MagneticTapeUmber",
            base_color=(0.14, 0.09, 0.07),
            roughness=0.32,
            metallic=0.18,
            specular=0.55,
        ),
        "window_dark": make_principled_mat(
            "CassetteInteriorWarmDark",
            base_color=(0.19, 0.15, 0.12),
            roughness=0.65,
            specular=0.30,
        ),
        "reel_ivory": make_principled_mat(
            "ReelHubIvory",
            base_color=(0.90, 0.85, 0.76),
            roughness=0.34,
            specular=0.45,
        ),
        "brass": make_principled_mat(
            "WarmBrass",
            base_color=(0.76, 0.57, 0.28),
            roughness=0.28,
            metallic=0.92,
            specular=0.65,
        ),
        "clear_acrylic": make_principled_mat(
            "JewelCaseClearAcrylic",
            base_color=(0.92, 0.91, 0.87),
            roughness=0.08,
            metallic=0.0,
            specular=0.82,
            coat_weight=0.45,
            coat_roughness=0.05,
            alpha=0.26,
        ),
        "smoked_tray": make_principled_mat(
            "JewelCaseSmokedAmber",
            base_color=(0.52, 0.45, 0.36),
            roughness=0.14,
            metallic=0.0,
            specular=0.75,
            coat_weight=0.35,
            coat_roughness=0.08,
            alpha=0.52,
        ),
    }


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------
def add_bevel_and_smooth(obj, width: float = 0.0015, segments: int = 2, angle_deg: float = 36.0):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    if width > 0.0:
        bev = obj.modifiers.new(name="Bevel", type="BEVEL")
        bev.width = width
        bev.segments = segments
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(30.0)
        bpy.ops.object.modifier_apply(modifier=bev.name)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle_deg))
    obj.select_set(False)


def create_box(name: str, size: tuple, center: tuple, mat, bevel: float = 0.0015, segments: int = 2):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    add_bevel_and_smooth(obj, width=bevel, segments=segments)
    return obj


def create_cylinder(
    name: str,
    radius: float,
    depth: float,
    segs: int,
    center: tuple,
    mat,
    bevel: float = 0.0006,
    bevel_segs: int = 1,
):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    add_bevel_and_smooth(obj, width=bevel, segments=bevel_segs)
    return obj


def create_toothed_reel(name: str, outer_r: float, inner_r: float, height: float, teeth: int, center: tuple, mat):
    """Build a vintage cassette drive hub with 6 inward radial gear teeth."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    segs = teeth * 4
    z_bot = center[2] - height * 0.5
    z_top = center[2] + height * 0.5
    cx, cy = center[0], center[1]

    out_b, out_t, in_b, in_t = [], [], [], []
    for i in range(segs):
        ang = (2.0 * math.pi * i) / segs
        r_in = inner_r * (0.76 if (i % 4 in (0, 1)) else 1.0)
        ox, oy = cx + outer_r * math.cos(ang), cy + outer_r * math.sin(ang)
        ix, iy = cx + r_in * math.cos(ang), cy + r_in * math.sin(ang)
        out_b.append(bm.verts.new((ox, oy, z_bot)))
        out_t.append(bm.verts.new((ox, oy, z_top)))
        in_b.append(bm.verts.new((ix, iy, z_bot)))
        in_t.append(bm.verts.new((ix, iy, z_top)))

    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((out_b[i], out_b[ni], out_t[ni], out_t[i]))
        bm.faces.new((in_b[ni], in_b[i], in_t[i], in_t[ni]))
        bm.faces.new((out_t[i], out_t[ni], in_t[ni], in_t[i]))
        bm.faces.new((in_b[i], in_b[ni], out_b[ni], out_b[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj.data.materials.append(mat)
    add_bevel_and_smooth(obj, width=0.0003, segments=1)
    return obj


def rotate_parts_around_pivot(objs: list, pivot: Vector, euler_rad: tuple):
    rot_mat = Euler(euler_rad, "XYZ").to_matrix().to_4x4()
    t_to = Matrix.Translation(-pivot)
    t_back = Matrix.Translation(pivot)
    xform = t_back @ rot_mat @ t_to
    for o in objs:
        o.matrix_world = xform @ o.matrix_world


# ---------------------------------------------------------------------------
# Cassette Tape + Clear Jewel Case Assembly (Blender Z-up)
# ---------------------------------------------------------------------------
def build_cassette_tape():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = create_materials()
    parts = []

    # Scale: tabletop keepsake (~0.205m wide x 0.138m deep, open lid ~0.115m tall)
    CASE_W = 0.204
    CASE_D = 0.130
    WALL_T = 0.004
    TRAY_H = 0.022

    # 1. Jewel Case Bottom Tray (resting on Z = 0)
    parts.append(create_box("CaseBasePlate", (CASE_W, CASE_D, WALL_T), (0.0, 0.0, WALL_T * 0.5), mats["smoked_tray"], bevel=0.0012, segments=2))
    # Back spine wall (+Y)
    parts.append(create_box("CaseSpineWall", (CASE_W, WALL_T, TRAY_H), (0.0, CASE_D * 0.5 - WALL_T * 0.5, TRAY_H * 0.5), mats["smoked_tray"], bevel=0.0010, segments=1))
    # Front lip (-Y)
    parts.append(create_box("CaseFrontLip", (CASE_W, WALL_T, 0.011), (0.0, -CASE_D * 0.5 + WALL_T * 0.5, 0.0055), mats["smoked_tray"], bevel=0.0009, segments=1))
    # Left & right side rails
    for sx in (-1, 1):
        parts.append(create_box(f"CaseSideRail_{sx}", (WALL_T, CASE_D - WALL_T * 2, TRAY_H * 0.82), (sx * (CASE_W * 0.5 - WALL_T * 0.5), 0.0, TRAY_H * 0.41), mats["smoked_tray"], bevel=0.0009, segments=1))

    # 2. Folded Paper J-Card Insert tucked inside tray & spine (zero baked text)
    jcard_z = WALL_T + 0.0012
    parts.append(create_box("JCardBase", (CASE_W - 0.012, CASE_D - 0.012, 0.0012), (0.0, 0.0, jcard_z), mats["paper_cream"], bevel=0.0, segments=1))
    parts.append(create_box("JCardAmberBand", (CASE_W - 0.014, 0.024, 0.0014), (0.0, 0.036, jcard_z + 0.0002), mats["amber_label"], bevel=0.0, segments=1))
    parts.append(create_box("JCardTerracottaLine", (CASE_W - 0.014, 0.007, 0.0014), (0.0, 0.018, jcard_z + 0.0002), mats["terracotta_stripe"], bevel=0.0, segments=1))
    # Spine paper strip
    parts.append(create_box("JCardSpine", (CASE_W - 0.012, 0.0012, TRAY_H - 0.005), (0.0, CASE_D * 0.5 - WALL_T - 0.001, TRAY_H * 0.5), mats["paper_cream"], bevel=0.0, segments=1))

    # 3. Vintage Warm Amber-Cream Cassette Tape (resting inside tray)
    CAS_W = 0.184
    CAS_D = 0.114
    CAS_H = 0.020
    CAS_Z = WALL_T + 0.0025 + CAS_H * 0.5  # sits cleanly on top of J-card

    # Main cream ABS cassette shell
    parts.append(create_box("CassetteBody", (CAS_W, CAS_D, CAS_H), (0.0, -0.002, CAS_Z), mats["cream_shell"], bevel=0.0028, segments=2))

    # Classic bottom trapezoidal magnetic-head bulge (along -Y edge, cleanly proud of body)
    parts.append(create_box("CassetteHeadBulge", (CAS_W * 0.68, 0.020, CAS_H + 0.0024), (0.0, -CAS_D * 0.5 + 0.0055, CAS_Z), mats["cream_shell"], bevel=0.0014, segments=2))

    # Guide pin holes & brass pressure pad on bottom bulge
    for hx in (-0.044, -0.022, 0.022, 0.044):
        parts.append(create_cylinder(f"GuideHole_{hx:.3f}", 0.0036, CAS_H + 0.0032, 12, (hx, -CAS_D * 0.5 + 0.006, CAS_Z), mats["window_dark"], bevel=0.0003))
    parts.append(create_box("BrassPressurePad", (0.018, 0.0035, 0.009), (0.0, -CAS_D * 0.5 - 0.0048, CAS_Z), mats["brass"], bevel=0.0004, segments=1))

    # Top paper label (warm cream + amber + terracotta geometric bands, zero text)
    top_z = CAS_Z + CAS_H * 0.5
    lbl_w = CAS_W - 0.018
    lbl_d = 0.072
    lbl_y = 0.010
    parts.append(create_box("LabelPaperBase", (lbl_w, lbl_d, 0.0012), (0.0, lbl_y, top_z + 0.0003), mats["paper_cream"], bevel=0.0004, segments=1))
    parts.append(create_box("LabelAmberTopBand", (lbl_w - 0.002, 0.020, 0.0014), (0.0, lbl_y + 0.024, top_z + 0.0004), mats["amber_label"], bevel=0.0, segments=1))
    parts.append(create_box("LabelTerracottaStrip", (lbl_w - 0.002, 0.006, 0.0014), (0.0, lbl_y + 0.010, top_z + 0.0004), mats["terracotta_stripe"], bevel=0.0, segments=1))
    parts.append(create_box("LabelAmberBottomStrip", (lbl_w - 0.002, 0.008, 0.0014), (0.0, lbl_y - 0.030, top_z + 0.0004), mats["amber_label"], bevel=0.0, segments=1))

    # Center Tape Window Frame & Interior
    win_w = 0.098
    win_d = 0.034
    win_y = 0.004
    parts.append(create_box("TapeWindowInterior", (win_w, win_d, 0.0022), (0.0, win_y, top_z + 0.0002), mats["window_dark"], bevel=0.0005, segments=1))
    # Clear window lens over tape reels
    parts.append(create_box("TapeWindowGlass", (win_w + 0.002, win_d + 0.002, 0.0012), (0.0, win_y, top_z + 0.0024), mats["clear_acrylic"], bevel=0.0003, segments=1))

    # Two uneven dark-umber magnetic tape packs + toothed ivory reel hubs (sized cleanly inside window)
    reel_specs = [
        ("Left", -0.030, 0.0155),   # fuller left reel
        ("Right", 0.030, 0.0125),   # smaller right reel
    ]
    for side_name, rx, pack_r in reel_specs:
        # Dark umber wound tape pack (cleanly inside window)
        parts.append(
            create_cylinder(
                f"TapePack_{side_name}",
                radius=pack_r,
                depth=0.0036,
                segs=24,
                center=(rx, win_y, top_z - 0.0002),
                mat=mats["tape_umber"],
                bevel=0.0004,
            )
        )
        # Ivory toothed reel hub
        parts.append(
            create_toothed_reel(
                f"ReelHub_{side_name}",
                outer_r=0.0096,
                inner_r=0.0062,
                height=0.0048,
                teeth=6,
                center=(rx, win_y, top_z + 0.0001),
                mat=mats["reel_ivory"],
            )
        )
        # Case spindle post visible inside reel center
        parts.append(
            create_cylinder(
                f"CaseHubPin_{side_name}",
                radius=0.0034,
                depth=CAS_H + 0.002,
                segs=12,
                center=(rx, win_y, CAS_Z),
                mat=mats["smoked_tray"],
                bevel=0.0005,
            )
        )

    # 5 tiny warm brass shell screws
    screw_coords = [
        (-CAS_W * 0.45, -CAS_D * 0.43),
        (CAS_W * 0.45, -CAS_D * 0.43),
        (-CAS_W * 0.45, CAS_D * 0.42),
        (CAS_W * 0.45, CAS_D * 0.42),
        (0.0, -CAS_D * 0.41),
    ]
    for idx, (sx, sy) in enumerate(screw_coords):
        parts.append(
            create_cylinder(
                f"CassetteScrew_{idx}",
                radius=0.0024,
                depth=0.0014,
                segs=10,
                center=(sx, sy, top_z + 0.0005),
                mat=mats["brass"],
                bevel=0.0003,
            )
        )

    # 4. Hinged Clear Acrylic Jewel Case Lid (propped open 34° around rear +Y hinge)
    lid_parts = []
    lid_z = TRAY_H + WALL_T * 0.5
    lid_parts.append(create_box("CaseLidTop", (CASE_W + 0.002, CASE_D + 0.002, WALL_T), (0.0, 0.0, lid_z), mats["clear_acrylic"], bevel=0.0012, segments=2))
    lid_parts.append(create_box("CaseLidFrontLip", (CASE_W + 0.002, WALL_T, 0.012), (0.0, -CASE_D * 0.5 + WALL_T * 0.5, lid_z - 0.006), mats["clear_acrylic"], bevel=0.0008, segments=1))
    for sx in (-1, 1):
        lid_parts.append(create_box(f"CaseLidSide_{sx}", (WALL_T, CASE_D, 0.012), (sx * (CASE_W * 0.5), 0.0, lid_z - 0.006), mats["clear_acrylic"], bevel=0.0008, segments=1))

    # Hinge pivot along rear top edge (+Y); negative X rotation swings front -Y edge UPWARD
    hinge_pivot = Vector((0.0, CASE_D * 0.5 - 0.003, TRAY_H))
    rotate_parts_around_pivot(lid_parts, hinge_pivot, (math.radians(-38.0), 0.0, 0.0))
    parts.extend(lid_parts)

    # -----------------------------------------------------------------------
    # Normalize Pivot (centered X/Y, base resting at Z = 0) & Verify
    # -----------------------------------------------------------------------
    mesh_objs = [o for o in parts if o.type == "MESH"]
    bpy.context.view_layer.update()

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
# Warm 2700K Turntable Studio Preview Render
# ---------------------------------------------------------------------------
def render_preview(dims: Vector):
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)

    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.data.materials.append(
        make_principled_mat("StudioFloor", base_color=(0.34, 0.29, 0.25), roughness=0.82, specular=0.20)
    )

    world = bpy.data.worlds.new("WarmStudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.22, 0.19, 0.16, 1.0)
        bg.inputs["Strength"].default_value = 0.72

    key_data = bpy.data.lights.new(name="WarmKey2700K", type="AREA")
    key_data.energy = 18.0
    key_data.color = (1.0, 0.78, 0.54)
    key_data.size = 0.55
    key_obj = bpy.data.objects.new(name="WarmKey2700K", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (-0.42, -0.45, 0.46)
    key_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.40)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new(name="SoftFill", type="AREA")
    fill_data.energy = 7.5
    fill_data.color = (0.95, 0.88, 0.78)
    fill_data.size = 0.75
    fill_obj = bpy.data.objects.new(name="SoftFill", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (0.48, -0.38, 0.28)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.35)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new(name="WarmRim", type="AREA")
    rim_data.energy = 12.0
    rim_data.color = (1.0, 0.86, 0.70)
    rim_data.size = 0.45
    rim_obj = bpy.data.objects.new(name="WarmRim", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (0.22, 0.48, 0.40)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.42)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    target = Vector((0.0, 0.0, dims.z * 0.38))
    cam_obj.location = Vector((0.24, -0.33, 0.24))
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
    tris, dims = build_cassette_tape()
    verify_glb(GLB_OUT)
    render_preview(dims)
