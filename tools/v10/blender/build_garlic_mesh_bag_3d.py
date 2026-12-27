#!/usr/bin/env python3
"""
Build Prop (Wave 2B): garlic_mesh_bag_3d
Woven cream-red string mesh bag cradling 4 sculpted pale-ivory garlic bulbs.

Usage:
  blender --background --python tools/v10/blender/build_garlic_mesh_bag_3d.py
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
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", "garlic_mesh_bag_3d.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", "garlic_mesh_bag_3d_preview.png")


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
    subsurface_weight=0.0,
    sheen_weight=0.0,
    sheen_roughness=0.5,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_rgba(*base_srgb)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = subsurface_weight
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen_weight
        bsdf.inputs["Sheen Roughness"].default_value = sheen_roughness
    return mat


def finalize_bmesh_object(name, bm, material, location=(0, 0, 0), rotation=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    obj.location = location
    obj.rotation_euler = rotation
    return obj


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------
def build_garlic_bulb(name, mat_paper, mat_stem, mat_root, center, rot_euler, scale_xyz=(1.0, 1.0, 1.0), cloves=7, phase=0.0):
    """
    Build a sculpted pale-ivory garlic bulb with distinct clove lobes,
    a dimpled root base, and a curved dry papery stem tip.
    """
    objs = []

    # 1. Multi-lobed garlic body
    bm = bmesh.new()
    seg = 24
    # Profile (r, z) from bottom root dimple to top neck
    profile = [
        (0.0000, -0.022),
        (0.0070, -0.023),
        (0.0170, -0.021),
        (0.0260, -0.015),
        (0.0305, -0.006),
        (0.0295, 0.004),
        (0.0235, 0.014),
        (0.0145, 0.022),
        (0.0075, 0.028),
        (0.0045, 0.034),
        (0.0000, 0.035),
    ]

    rings = []
    for r_base, z_val in profile:
        if r_base <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, z_val))])
        else:
            ring = []
            # Clove lobing is strongest around the belly and fades at neck/root
            belly_factor = math.exp(-((z_val + 0.002) ** 2) / (2.0 * 0.016 ** 2))
            for s in range(seg):
                ang = (2.0 * math.pi * s) / seg
                lobe = abs(math.cos(0.5 * cloves * ang + phase))
                r = r_base * (1.0 + 0.13 * belly_factor * (lobe - 0.5))
                # Subtle organic asymmetry
                r *= 1.0 + 0.04 * math.sin(2.0 * ang + phase)
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z_val)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1:
            for s in range(seg):
                sn = (s + 1) % seg
                bm.faces.new((r0[0], r1[sn], r1[s]))
        elif len(r1) == 1:
            for s in range(seg):
                sn = (s + 1) % seg
                bm.faces.new((r0[s], r0[sn], r1[0]))
        else:
            for s in range(seg):
                sn = (s + 1) % seg
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    bmesh.ops.scale(bm, vec=scale_xyz, verts=bm.verts)
    objs.append(finalize_bmesh_object(name + "_Body", bm, mat_paper, location=center, rotation=rot_euler))

    # 2. Dry papery stem stalk
    bm_stem = bmesh.new()
    stem_seg = 10
    stem_pts = [
        (0.0046, 0.032, 0.000, 0.000),
        (0.0040, 0.038, 0.001, 0.0005),
        (0.0033, 0.044, 0.003, 0.0015),
        (0.0026, 0.049, 0.0055, 0.0025),
        (0.0000, 0.050, 0.006, 0.0027),
    ]
    s_rings = []
    for r, z, ox, oy in stem_pts:
        if r <= 1e-6:
            s_rings.append([bm_stem.verts.new((ox, oy, z))])
        else:
            s_rings.append([
                bm_stem.verts.new((ox + r * math.cos(2 * math.pi * s / stem_seg),
                                   oy + r * math.sin(2 * math.pi * s / stem_seg), z))
                for s in range(stem_seg)
            ])
    for i in range(len(s_rings) - 1):
        r0, r1 = s_rings[i], s_rings[i + 1]
        if len(r1) == 1:
            for s in range(stem_seg):
                sn = (s + 1) % stem_seg
                bm_stem.faces.new((r0[s], r0[sn], r1[0]))
        else:
            for s in range(stem_seg):
                sn = (s + 1) % stem_seg
                bm_stem.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bmesh.ops.scale(bm_stem, vec=scale_xyz, verts=bm_stem.verts)
    objs.append(finalize_bmesh_object(name + "_Stem", bm_stem, mat_stem, location=center, rotation=rot_euler))

    # 3. Root tuft pad at bottom
    bm_root = bmesh.new()
    bmesh.ops.create_icosphere(bm_root, subdivisions=1, radius=0.0065)
    bmesh.ops.scale(bm_root, vec=(1.0, 1.0, 0.45), verts=bm_root.verts)
    for v in bm_root.verts:
        v.co.z -= 0.0225
    bmesh.ops.scale(bm_root, vec=scale_xyz, verts=bm_root.verts)
    objs.append(finalize_bmesh_object(name + "_Root", bm_root, mat_root, location=center, rotation=rot_euler))

    return objs


def add_tube_along_points(bm, pts, radius=0.0014, sides=5):
    """
    Sweep a closed polygonal tube along a 3D polyline inside an existing bmesh.
    """
    rings = []
    n_pts = len(pts)
    for i, p in enumerate(pts):
        if i == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif i == n_pts - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[i + 1] - pts[i - 1]).normalized()

        up = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(up)) > 0.95:
            up = Vector((1.0, 0.0, 0.0))
        binorm = tangent.cross(up).normalized()
        norm = binorm.cross(tangent).normalized()

        ring = []
        for s in range(sides):
            ang = (2.0 * math.pi * s) / sides
            offset = (math.cos(ang) * binorm + math.sin(ang) * norm) * radius
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(sides):
            sn = (s + 1) % sides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    # Cap ends
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def bag_envelope_point(t, theta):
    """
    Parametric surface of the mesh bag cradling the 4 garlic bulbs.
    t in [0, 1]: 0 = bottom gathered knot, 1 = top ruffled collar above cinch.
    """
    # Radius profile along height
    if t < 0.12:
        u = t / 0.12
        r = 0.008 + 0.044 * math.sin(u * math.pi * 0.5)
    elif t < 0.72:
        u = (t - 0.12) / 0.60
        # Wide belly cradling the bulbs, tapering to the cinch
        r = 0.052 + 0.024 * math.sin(u * math.pi * 0.85) - 0.036 * (u ** 1.6)
    elif t < 0.84:
        u = (t - 0.72) / 0.12
        # Cinch neck
        r = 0.016 - 0.003 * math.sin(u * math.pi)
    else:
        u = (t - 0.84) / 0.16
        # Top ruffled flare above the tie
        r = 0.016 + 0.015 * (u ** 1.2)

    # Slight organic squircle/bulge matching the 4-bulb cluster
    bulge = 1.0 + 0.08 * math.cos(3.0 * theta + 0.5) * math.sin(t * math.pi)
    rx = r * 1.12 * bulge
    ry = r * 0.96 * bulge
    z = -0.005 + t * 0.168
    return Vector((rx * math.cos(theta), ry * math.sin(theta), z))


def build_woven_mesh_bag(mat_cream, mat_red):
    """
    Build the woven cream-red string mesh bag:
    - 12 clockwise + 12 counter-clockwise helical cords (alternating cream & red)
    - Red cinched drawstring cord + knot at neck
    - Gathered bottom cord button
    """
    objs = []
    bm_cream = bmesh.new()
    bm_red = bmesh.new()

    n_strands = 12
    steps = 22
    twist = 1.15 * math.pi  # total angular sweep from bottom to top

    for idx in range(n_strands):
        base_theta = (2.0 * math.pi * idx) / n_strands
        target_bm = bm_cream if (idx % 2 == 0) else bm_red

        # Clockwise spiral
        pts_cw = []
        for k in range(steps + 1):
            t = k / steps
            theta = base_theta + twist * t
            pts_cw.append(bag_envelope_point(t, theta))
        add_tube_along_points(target_bm, pts_cw, radius=0.00145, sides=5)

        # Counter-clockwise spiral (offset slightly in radius so strands weave cleanly)
        pts_ccw = []
        for k in range(steps + 1):
            t = k / steps
            theta = base_theta - twist * t
            p = bag_envelope_point(t, theta)
            radial = Vector((p.x, p.y, 0.0))
            if radial.length > 1e-5:
                p += radial.normalized() * 0.0009
            pts_ccw.append(p)
        target_bm_ccw = bm_red if (idx % 2 == 0) else bm_cream
        add_tube_along_points(target_bm_ccw, pts_ccw, radius=0.00145, sides=5)

    # Drawstring tie cord around the cinch neck (t = 0.78)
    tie_pts = []
    for s in range(25):
        ang = (2.0 * math.pi * s) / 24
        p = bag_envelope_point(0.78, ang)
        radial = Vector((p.x, p.y, 0.0)).normalized()
        tie_pts.append(p + radial * 0.0022)
    add_tube_along_points(bm_red, tie_pts, radius=0.0022, sides=6)

    # Two trailing tie tails at the front of the knot
    knot_base = bag_envelope_point(0.78, -math.pi * 0.35)
    tail1 = [
        knot_base,
        knot_base + Vector((0.007, -0.009, -0.005)),
        knot_base + Vector((0.012, -0.014, -0.014)),
    ]
    tail2 = [
        knot_base,
        knot_base + Vector((-0.005, -0.010, -0.006)),
        knot_base + Vector((-0.009, -0.015, -0.016)),
    ]
    add_tube_along_points(bm_red, tail1, radius=0.0018, sides=5)
    add_tube_along_points(bm_red, tail2, radius=0.0018, sides=5)

    # Small gathered bottom ring/knot
    bmesh.ops.create_icosphere(bm_red, subdivisions=1, radius=0.0085)
    for v in bm_red.verts:
        if (v.co - Vector((0, 0, 0))).length < 0.012:
            v.co.z = v.co.z * 0.55 - 0.005

    objs.append(finalize_bmesh_object("MeshBag_CreamStrands", bm_cream, mat_cream))
    objs.append(finalize_bmesh_object("MeshBag_RedStrands", bm_red, mat_red))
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

    # Warm 2700K Key + Fill + Rim
    key_data = bpy.data.lights.new("KeyLight", type="AREA")
    key_data.energy = 14.0
    key_data.size = 0.50
    key_data.color = (1.0, 0.78, 0.56)
    key_obj = bpy.data.objects.new("KeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.38, -0.40, 0.48)
    key_obj.rotation_euler = Euler((math.radians(48), 0.0, math.radians(42)), "XYZ")

    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 6.0
    fill_data.size = 0.70
    fill_data.color = (0.95, 0.86, 0.76)
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.45, -0.32, 0.34)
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
    cam_pos = Vector((0.20, -0.24, 0.17))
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

    mat_garlic_paper = make_pbr_material(
        "GarlicPaper_Mat",
        (0.91, 0.87, 0.79),
        roughness=0.78,
        subsurface_weight=0.10,
        sheen_weight=0.25,
        sheen_roughness=0.70,
    )
    mat_garlic_stem = make_pbr_material(
        "GarlicStem_Mat",
        (0.76, 0.67, 0.53),
        roughness=0.86,
    )
    mat_garlic_root = make_pbr_material(
        "GarlicRoot_Mat",
        (0.52, 0.43, 0.33),
        roughness=0.92,
    )
    mat_mesh_cream = make_pbr_material(
        "MeshStringCream_Mat",
        (0.88, 0.82, 0.71),
        roughness=0.84,
        sheen_weight=0.20,
    )
    mat_mesh_red = make_pbr_material(
        "MeshStringRed_Mat",
        (0.66, 0.21, 0.17),
        roughness=0.78,
        sheen_weight=0.18,
    )

    all_objs = []

    # 4 sculpted pale-ivory garlic bulbs nestled inside the bag
    bulb_specs = [
        ("Garlic_1", (-0.025, -0.014, 0.028), (math.radians(14), math.radians(-18), math.radians(15)), (1.02, 0.98, 0.96), 7, 0.0),
        ("Garlic_2", (0.026, -0.012, 0.029), (math.radians(-12), math.radians(20), math.radians(85)), (0.98, 1.00, 0.95), 6, 0.7),
        ("Garlic_3", (0.002, 0.026, 0.032), (math.radians(18), math.radians(8), math.radians(145)), (1.00, 0.96, 1.00), 7, 1.3),
        ("Garlic_4", (-0.003, -0.002, 0.072), (math.radians(-16), math.radians(-14), math.radians(210)), (0.92, 0.92, 0.94), 6, 2.1),
    ]
    for bname, pos, rot, scl, cloves, phase in bulb_specs:
        all_objs.extend(
            build_garlic_bulb(
                bname, mat_garlic_paper, mat_garlic_stem, mat_garlic_root, pos, rot, scl, cloves, phase
            )
        )

    # Woven cream-red string mesh bag cradling the bulbs
    all_objs.extend(build_woven_mesh_bag(mat_mesh_cream, mat_mesh_red))

    dims = normalize_scene_objects(all_objs)
    tris = count_triangles(all_objs)

    export_glb(all_objs, GLB_OUT)
    valid_glb = verify_glb_header(GLB_OUT)
    glb_size = os.path.getsize(GLB_OUT)

    render_preview(dims, PREVIEW_OUT)

    print("=== garlic_mesh_bag_3d BUILD SUMMARY ===")
    print(f"GLB: {GLB_OUT} ({glb_size} bytes, valid_gltf2={valid_glb})")
    print(f"Preview: {PREVIEW_OUT}")
    print(f"Dimensions (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"Triangle count: {tris}")


if __name__ == "__main__":
    main()
