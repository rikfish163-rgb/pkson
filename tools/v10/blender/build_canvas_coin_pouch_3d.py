#!/usr/bin/env python3
"""
Build Prop (Wave 4): canvas_coin_pouch_3d
Warm terracotta-striped cotton clasp coin pouch with antique brass kiss-lock.

Usage:
  blender --background --python tools/v10/blender/build_canvas_coin_pouch_3d.py
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler


# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", "canvas_coin_pouch_3d.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", "canvas_coin_pouch_3d_preview.png")


# ---------------------------------------------------------------------------
# Color & Material Helpers
# ---------------------------------------------------------------------------
def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def srgb_rgba(r, g, b, a=1.0):
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), a)


def make_pbr_material(
    name,
    base_srgb,
    roughness=0.5,
    metallic=0.0,
    coat_weight=0.0,
    coat_roughness=0.3,
    sheen_weight=0.0,
    sheen_roughness=0.6,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_rgba(*base_srgb)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen_weight
        bsdf.inputs["Sheen Roughness"].default_value = sheen_roughness
    return mat


def finalize_bmesh_object(name, bm, materials, location=(0, 0, 0), rotation=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if isinstance(materials, (list, tuple)):
        for m in materials:
            obj.data.materials.append(m)
    else:
        obj.data.materials.append(materials)
    obj.location = location
    obj.rotation_euler = rotation
    return obj


def add_tube_along_points(bm, pts, radius=0.004, sides=10, closed_loop=False):
    rings = []
    n_pts = len(pts)
    for i, p in enumerate(pts):
        if closed_loop:
            prev_p = pts[(i - 1) % n_pts]
            next_p = pts[(i + 1) % n_pts]
            tangent = (next_p - prev_p).normalized()
        elif i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()

        up = Vector((0.0, 1.0, 0.0))
        if abs(tangent.dot(up)) > 0.92:
            up = Vector((0.0, 0.0, 1.0))
        binorm = tangent.cross(up).normalized()
        norm = binorm.cross(tangent).normalized()

        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            offset = (math.cos(ang) * binorm + math.sin(ang) * norm) * radius
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    seg_count = n_pts if closed_loop else n_pts - 1
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n_pts]
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    if not closed_loop:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------
def clasp_arch_point(u, y_offset=0.0):
    """
    Parametric arch for the antique brass kiss-lock clasp frame.
    u in [-1, 1]: left hinge (-1) -> top center (0) -> right hinge (+1).
    """
    half_span = 0.056
    z_hinge = 0.072
    arch_h = 0.040
    # Smooth flattened dome arch
    ang = u * (math.pi * 0.5)
    x = half_span * math.sin(ang)
    z = z_hinge + arch_h * (math.cos(ang) ** 0.72)
    return Vector((x, y_offset, z))


def build_pouch_body(mat_cream, mat_terracotta):
    """
    Build a plump, softly gathered cotton canvas coin pouch body with
    alternating oatmeal-cream and warm terracotta vertical stripes
    (native glTF multi-material face assignment).
    """
    bm = bmesh.new()
    u_seg = 48  # circumferential segments (divisible by 3 for 16 stripes)
    v_seg = 16  # vertical rings from bottom center to clasp arch

    rings = []
    # Bottom pole
    v_bot = bm.verts.new((0.0, 0.0, 0.0))

    for iv in range(1, v_seg + 1):
        t = iv / v_seg  # 0 = bottom, 1 = tucked into clasp frame
        ring = []
        for iu in range(u_seg):
            ang = (2.0 * math.pi * iu) / u_seg
            ca = math.cos(ang)
            sa = math.sin(ang)

            # Width (X) profile: wide plump rounded base tapering to clasp span
            if t < 0.25:
                u_b = t / 0.25
                rx = 0.076 * math.sin(u_b * math.pi * 0.5)
            else:
                u_m = (t - 0.25) / 0.75
                rx = 0.076 - 0.021 * (u_m ** 1.35)

            # Thickness (Y) profile: plump belly, flat-ish bottom, pinched into clasp
            if t < 0.20:
                u_b = t / 0.20
                ry = 0.036 * math.sin(u_b * math.pi * 0.5)
            else:
                u_m = (t - 0.20) / 0.80
                ry = 0.036 * (1.0 - 0.78 * (u_m ** 1.5)) + 0.004

            # Subtle gathered pleats radiating from the top clasp frame
            pleat_strength = 0.0022 * (t ** 1.4) * (1.0 - 0.35 * t) * (abs(sa) ** 0.7)
            pleat = pleat_strength * math.sin(10.0 * ang)

            x = rx * ca
            y = (ry + pleat) * sa

            # Z height follows the arched clasp at the top, flat-ish base at bottom
            # At t=1, z matches the clasp arch height at x
            x_norm = max(-1.0, min(1.0, x / 0.056))
            z_top = 0.072 + 0.039 * (math.cos(math.asin(x_norm)) ** 0.72)
            # Soft rounded bottom curve
            if t < 0.14:
                z = 0.005 * (t / 0.14) ** 1.4
            else:
                z = 0.005 + (z_top - 0.005) * ((t - 0.14) / 0.86)

            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    # Top inner seam cap (closed inside the clasp)
    v_top = bm.verts.new((0.0, 0.0, 0.106))

    # Helper for vertical terracotta stripe pattern:
    # Wide cream (2 cols) + warm terracotta stripe (1 col) repeating around pouch
    def stripe_mat_index(iu):
        return 1 if (iu % 3 == 1) else 0

    # Bottom cap triangles
    r_first = rings[0]
    for iu in range(u_seg):
        iun = (iu + 1) % u_seg
        f = bm.faces.new((v_bot, r_first[iun], r_first[iu]))
        f.material_index = stripe_mat_index(iu)

    # Main body quads
    for iv in range(len(rings) - 1):
        r0, r1 = rings[iv], rings[iv + 1]
        for iu in range(u_seg):
            iun = (iu + 1) % u_seg
            f = bm.faces.new((r0[iu], r0[iun], r1[iun], r1[iu]))
            f.material_index = stripe_mat_index(iu)

    # Top cap (tucked inside clasp)
    r_last = rings[-1]
    for iu in range(u_seg):
        iun = (iu + 1) % u_seg
        f = bm.faces.new((r_last[iu], r_last[iun], v_top))
        f.material_index = stripe_mat_index(iu)

    return finalize_bmesh_object("Pouch_StripedBody", bm, [mat_cream, mat_terracotta])


def build_brass_kiss_lock(mat_brass):
    """
    Build the antique brass kiss-lock clasp assembly:
    - Twin arched U-channel clasp bars (front & back)
    - Left & right side hinge barrels + rivets
    - Symmetrical crossed kiss-lock ball knobs at top center
    """
    bm = bmesh.new()

    # 1. Front & back arched clasp frame bars
    arch_steps = 24
    for side_sign in (-1.0, 1.0):
        pts = []
        for i in range(arch_steps + 1):
            u = -1.0 + (2.0 * i) / arch_steps
            # Slight pinch closer together at the hinges, small gap at top seam
            y_off = side_sign * (0.0038 + 0.0020 * (1.0 - u * u))
            pts.append(clasp_arch_point(u, y_offset=y_off))
        add_tube_along_points(bm, pts, radius=0.0034, sides=10, closed_loop=False)

    # 2. Left & right hinge barrels
    for x_sign in (-1.0, 1.0):
        p_hinge = clasp_arch_point(x_sign, y_offset=0.0)
        hinge_pts = [
            p_hinge + Vector((0.0, -0.0085, 0.0)),
            p_hinge + Vector((0.0, 0.0085, 0.0)),
        ]
        add_tube_along_points(bm, hinge_pts, radius=0.0044, sides=12, closed_loop=False)

    # 3. Symmetrical kiss-lock stems & ball knobs
    top_center = clasp_arch_point(0.0, y_offset=0.0)
    for sign in (-1.0, 1.0):
        # Stem emerges from front/back bar and curves up & slightly sideways to kiss-ball
        p0 = clasp_arch_point(0.0, y_offset=sign * 0.0055)
        p1 = top_center + Vector((sign * 0.0045, sign * 0.0040, 0.0065))
        p2 = top_center + Vector((sign * 0.0092, sign * 0.0012, 0.0135))
        add_tube_along_points(bm, [p0, p1, p2], radius=0.0022, sides=10, closed_loop=False)

        # Ball knob at stem tip
        res = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.0068)
        for v in res["verts"]:
            v.co += p2 + Vector((sign * 0.0006, 0.0, 0.0028))

    return finalize_bmesh_object("Pouch_BrassKissLock", bm, mat_brass)


def build_side_tab_and_loop(mat_trim, mat_brass, mat_cord):
    """
    Build a stitched cotton side fabric tab, small antique brass D-ring,
    and a resting cotton wrist/key cord loop beside the pouch on Z = 0.
    """
    objs = []

    # 1. Small folded cotton side tab on right hinge side
    bm_tab = bmesh.new()
    bmesh.ops.create_cube(bm_tab, size=1.0)
    bmesh.ops.scale(bm_tab, vec=(0.014, 0.008, 0.011), verts=bm_tab.verts)
    bmesh.ops.bevel(bm_tab, geom=list(bm_tab.edges), offset=0.0018, segments=2, affect="EDGES", clamp_overlap=True)
    for v in bm_tab.verts:
        v.co += Vector((0.062, 0.0, 0.066))
    objs.append(finalize_bmesh_object("Pouch_SideTab", bm_tab, mat_trim))

    # 2. Small antique brass ring attached to the side tab
    bm_ring = bmesh.new()
    ring_pts = []
    r_center = Vector((0.073, 0.0, 0.064))
    r_rad = 0.0075
    for s in range(18):
        ang = (2.0 * math.pi * s) / 18
        ring_pts.append(r_center + Vector((r_rad * math.cos(ang), 0.0, r_rad * math.sin(ang))))
    add_tube_along_points(bm_ring, ring_pts, radius=0.0014, sides=8, closed_loop=True)
    objs.append(finalize_bmesh_object("Pouch_BrassRing", bm_ring, mat_brass))

    # 3. Soft cotton cord loop draping from the brass ring down onto the tabletop (Z = 0.003)
    bm_cord = bmesh.new()
    cord_pts = [
        Vector((0.079, 0.000, 0.060)),
        Vector((0.088, -0.006, 0.042)),
        Vector((0.095, -0.014, 0.018)),
        Vector((0.104, -0.022, 0.004)),
        Vector((0.118, -0.012, 0.003)),
        Vector((0.122, 0.008, 0.003)),
        Vector((0.108, 0.020, 0.004)),
        Vector((0.094, 0.014, 0.016)),
        Vector((0.086, 0.007, 0.040)),
        Vector((0.079, 0.001, 0.059)),
    ]
    add_tube_along_points(bm_cord, cord_pts, radius=0.0022, sides=8, closed_loop=False)
    objs.append(finalize_bmesh_object("Pouch_CottonCord", bm_cord, mat_cord))

    return objs


# ---------------------------------------------------------------------------
# Normalization & Export
# ---------------------------------------------------------------------------
def normalize_scene_objects(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    min_x = min_y = min_z = float("inf")
    max_x = max_y = max_z = float("-inf")
    for obj in objs:
        for v in obj.data.vertices:
            min_x = min(min_x, v.co.x)
            max_x = max(max_x, v.co.x)
            min_y = min(min_y, v.co.y)
            max_y = max(max_y, v.co.y)
            min_z = min(min_z, v.co.z)
            max_z = max(max_z, v.co.z)

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    cz = min_z
    offset = Vector((-cx, -cy, -cz))

    for obj in objs:
        for v in obj.data.vertices:
            v.co += offset
        obj.data.update()

    return (max_x - min_x, max_y - min_y, max_z - min_z)


def count_triangles(objs):
    total = 0
    for obj in objs:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        total += len(bm.faces)
        bm.free()
    return total


def export_glb(objs, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview(dims, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = out_path

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = srgb_rgba(0.19, 0.15, 0.12, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    bm_floor = bmesh.new()
    bmesh.ops.create_grid(bm_floor, x_segments=1, y_segments=1, size=1.5)
    mat_floor = make_pbr_material("Preview_Table", (0.26, 0.20, 0.15), roughness=0.78)
    finalize_bmesh_object("Preview_Floor", bm_floor, mat_floor, location=(0, 0, -0.0002))

    # Warm 2700K 3-point studio lighting
    key_data = bpy.data.lights.new("KeyLight", type="AREA")
    key_data.energy = 14.0
    key_data.size = 0.50
    key_data.color = (1.0, 0.78, 0.56)
    key_obj = bpy.data.objects.new("KeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.36, -0.40, 0.46)
    key_obj.rotation_euler = Euler((math.radians(48), 0.0, math.radians(42)), "XYZ")

    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 6.0
    fill_data.size = 0.70
    fill_data.color = (0.95, 0.86, 0.76)
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.44, -0.32, 0.34)
    fill_obj.rotation_euler = Euler((math.radians(58), 0.0, math.radians(-55)), "XYZ")

    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 8.5
    rim_data.size = 0.45
    rim_data.color = (1.0, 0.82, 0.62)
    rim_obj = bpy.data.objects.new("RimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.18, 0.44, 0.36)
    rim_obj.rotation_euler = Euler((math.radians(-55), 0.0, math.radians(-160)), "XYZ")

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    target = Vector((0.0, 0.0, dims[2] * 0.46))
    cam_pos = Vector((0.15, -0.25, 0.14))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (target - cam_pos).to_track_quat("-Z", "Y").to_euler()

    scene.view_settings.view_transform = "AgX"
    bpy.ops.render.render(write_still=True)


def verify_glb_header(path):
    with open(path, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    return magic == b"glTF" and version == 2 and length == os.path.getsize(path)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    mat_canvas_cream = make_pbr_material(
        "CanvasOatmeal_Mat",
        (0.88, 0.82, 0.72),
        roughness=0.88,
        sheen_weight=0.35,
        sheen_roughness=0.72,
    )
    mat_canvas_terracotta = make_pbr_material(
        "CanvasTerracotta_Mat",
        (0.66, 0.27, 0.19),
        roughness=0.85,
        sheen_weight=0.30,
        sheen_roughness=0.70,
    )
    mat_canvas_trim = make_pbr_material(
        "CanvasTrim_Mat",
        (0.76, 0.67, 0.54),
        roughness=0.88,
        sheen_weight=0.25,
    )
    mat_brass = make_pbr_material(
        "AntiqueBrass_Mat",
        (0.68, 0.50, 0.24),
        roughness=0.32,
        metallic=0.92,
    )
    mat_cord = make_pbr_material(
        "CottonCord_Mat",
        (0.84, 0.77, 0.66),
        roughness=0.90,
        sheen_weight=0.30,
    )

    all_objs = []
    all_objs.append(build_pouch_body(mat_canvas_cream, mat_canvas_terracotta))
    all_objs.append(build_brass_kiss_lock(mat_brass))
    all_objs.extend(build_side_tab_and_loop(mat_canvas_trim, mat_brass, mat_cord))

    # Slight cozy tabletop yaw
    bpy.context.view_layer.update()
    rot_m = Euler((0.0, 0.0, math.radians(-10.0)), "XYZ").to_matrix().to_4x4()
    for obj in all_objs:
        obj.matrix_world = rot_m @ obj.matrix_world

    dims = normalize_scene_objects(all_objs)
    tris = count_triangles(all_objs)

    export_glb(all_objs, GLB_OUT)
    valid_glb = verify_glb_header(GLB_OUT)
    glb_size = os.path.getsize(GLB_OUT)

    render_preview(dims, PREVIEW_OUT)

    print("=== canvas_coin_pouch_3d BUILD SUMMARY ===")
    print(f"GLB: {GLB_OUT} ({glb_size} bytes, valid_gltf2={valid_glb})")
    print(f"Preview: {PREVIEW_OUT}")
    print(f"Dimensions (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"Triangle count: {tris}")


if __name__ == "__main__":
    main()
