#!/usr/bin/env python3
"""
Build Prop 15: heart_wax_seal_3d
Matte terracotta-crimson wax seal stamp with turned warm walnut wood handle,
antique brass stamp head, and a folded cotton-paper envelope sealed with a
soft embossed matte crimson wax heart.

Usage:
  blender --background --python tools/v10/blender/build_heart_wax_seal_3d.py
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
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", "heart_wax_seal_3d.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", "heart_wax_seal_3d_preview.png")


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
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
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
def build_revolved_profile(name, profile_rz, segments, material, location=(0, 0, 0)):
    """
    Build a smooth watertight revolved mesh from a list of (radius, z) points.
    Bottom and top caps are closed cleanly with a tiny bevel/pole.
    """
    bm = bmesh.new()
    rings = []

    for idx, (r, z) in enumerate(profile_rz):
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
        if len(r0) == 1 and len(r1) > 1:
            pole = r0[0]
            for s in range(segments):
                s_next = (s + 1) % segments
                bm.faces.new((pole, r1[s_next], r1[s]))
        elif len(r0) > 1 and len(r1) == 1:
            pole = r1[0]
            for s in range(segments):
                s_next = (s + 1) % segments
                bm.faces.new((r0[s], r0[s_next], pole))
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(segments):
                s_next = (s + 1) % segments
                bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))

    return finalize_bmesh_object(name, bm, material, location=location)


def build_envelope_body(mat_outer, mat_inner):
    """
    Build a folded cotton-paper envelope body with beveled edges, subtle
    pillowed fullness, and a folded triangular top flap.
    Dimensions: ~0.21 m wide (X), ~0.142 m deep (Y), ~0.0085 m thick (Z).
    """
    objs = []

    # 1. Main envelope pocket (beveled rounded box with slight pillowing)
    bm = bmesh.new()
    w, d, h = 0.210, 0.142, 0.0072
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(w, d, h), verts=bm.verts)

    # Subdivide slightly for soft pillowing & bevel
    bmesh.ops.bevel(
        bm,
        geom=list(bm.edges),
        offset=0.0018,
        segments=3,
        affect="EDGES",
        clamp_overlap=True,
    )
    # Add gentle pillowing to top vertices
    for v in bm.verts:
        nx = v.co.x / (w * 0.5)
        ny = v.co.y / (d * 0.5)
        if v.co.z > 0:
            arch = max(0.0, 1.0 - 0.65 * (nx * nx + ny * ny) * 0.5)
            v.co.z += 0.0012 * arch
        v.co.z += h * 0.5

    obj_body = finalize_bmesh_object("Envelope_Body", bm, mat_outer)
    objs.append(obj_body)

    # 2. Inner folded card/letter edge peeking slightly at the side/top seam
    bm_inner = bmesh.new()
    bmesh.ops.create_cube(bm_inner, size=1.0)
    bmesh.ops.scale(bm_inner, vec=(0.196, 0.130, 0.0042), verts=bm_inner.verts)
    bmesh.ops.bevel(
        bm_inner,
        geom=list(bm_inner.edges),
        offset=0.0008,
        segments=2,
        affect="EDGES",
        clamp_overlap=True,
    )
    for v in bm_inner.verts:
        v.co.z += 0.0042
    obj_inner = finalize_bmesh_object("Envelope_InnerCard", bm_inner, mat_inner)
    objs.append(obj_inner)

    # 3. Folded triangular top flap
    # Spans from back edge (y = +d/2) down to rounded tip near y = -0.018
    bm_flap = bmesh.new()
    half_w = w * 0.495
    y_back = d * 0.492
    y_tip = -0.016
    tip_r = 0.012
    thickness = 0.0016

    # Build top surface polygon with rounded tip arc
    top_pts = [
        (-half_w, y_back, 0.0082),
        (half_w, y_back, 0.0082),
    ]
    # Rounded tip from right to left
    arc_steps = 9
    for i in range(arc_steps + 1):
        # Angle from -35 deg to -145 deg around tip center
        ang = math.radians(-32.0 - (116.0 * i / arc_steps))
        px = tip_r * math.cos(ang)
        py = (y_tip + tip_r * 0.65) + tip_r * math.sin(ang)
        # Slight upward arch near the fold, settling down at the tip
        t_y = (y_back - py) / (y_back - y_tip)
        pz = 0.0086 + 0.0010 * math.sin(math.pi * t_y) - 0.0004 * t_y
        top_pts.append((px, py, pz))

    # Create top and bottom faces of flap, then bevel edges
    top_verts = [bm_flap.verts.new(p) for p in top_pts]
    bot_verts = [bm_flap.verts.new((p[0], p[1], p[2] - thickness)) for p in top_pts]

    bm_flap.faces.new(top_verts)
    bm_flap.faces.new(list(reversed(bot_verts)))
    n_pts = len(top_pts)
    for i in range(n_pts):
        j = (i + 1) % n_pts
        bm_flap.faces.new((top_verts[i], top_verts[j], bot_verts[j], bot_verts[i]))

    bmesh.ops.bevel(
        bm_flap,
        geom=list(bm_flap.edges),
        offset=0.0005,
        segments=2,
        affect="EDGES",
        clamp_overlap=True,
    )

    obj_flap = finalize_bmesh_object("Envelope_Flap", bm_flap, mat_outer)
    objs.append(obj_flap)

    return objs


def build_wax_seal_with_heart(mat_wax, center_xy=(0.0, -0.015), base_z=0.0082):
    """
    Build an organic poured matte crimson wax seal puddle with a raised rim
    and a soft embossed 3D heart in the center.
    """
    objs = []

    # 1. Organic wax puddle with rolled rim & recessed bed
    bm = bmesh.new()
    seg = 44
    # Radial profile: center -> inner bed -> inner rim slope -> rim crest -> outer skirt -> base
    rings_spec = [
        (0.000, 0.0024),
        (0.008, 0.0024),
        (0.0135, 0.0028),
        (0.0165, 0.0052),
        (0.0195, 0.0055),
        (0.0220, 0.0036),
        (0.0230, 0.0009),
        (0.0222, 0.0000),
        (0.000, 0.0000),
    ]

    rings = []
    for r_base, z_val in rings_spec:
        if r_base <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, z_val))])
        else:
            ring = []
            for s in range(seg):
                ang = (2.0 * math.pi * s) / seg
                # Deterministic organic wax wobble (stronger near outer edge)
                edge_factor = min(1.0, r_base / 0.018)
                wobble = (
                    0.075 * math.sin(3.0 * ang + 0.4)
                    + 0.045 * math.cos(5.0 * ang - 0.8)
                    + 0.025 * math.sin(7.0 * ang + 1.2)
                ) * edge_factor
                r = r_base * (1.0 + wobble)
                z_wobble = 0.00025 * math.sin(4.0 * ang + 0.5) * edge_factor if z_val > 0.001 else 0.0
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z_val + z_wobble)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1:
            for s in range(seg):
                sn = (s + 1) % seg
                bm.faces.new((r0[0], r1[s], r1[sn]))
        elif len(r1) == 1:
            for s in range(seg):
                sn = (s + 1) % seg
                bm.faces.new((r0[s], r1[0], r0[sn]))
        else:
            for s in range(seg):
                sn = (s + 1) % seg
                bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))

    obj_puddle = finalize_bmesh_object(
        "WaxSeal_Puddle", bm, mat_wax, location=(center_xy[0], center_xy[1], base_z)
    )
    objs.append(obj_puddle)

    # 2. Embossed 3D wax heart inside the wax bed
    bm_heart = bmesh.new()
    h_seg = 48
    heart_scale = 0.00072
    heart_pts = []
    for s in range(h_seg):
        t = (2.0 * math.pi * s) / h_seg
        hx = 16.0 * (math.sin(t) ** 3)
        hy = (
            13.0 * math.cos(t)
            - 5.0 * math.cos(2.0 * t)
            - 2.0 * math.cos(3.0 * t)
            - math.cos(4.0 * t)
        )
        heart_pts.append((hx * heart_scale, (hy + 1.5) * heart_scale))

    # Build layered domed heart (base -> mid -> beveled top -> center dome)
    ring_base = [bm_heart.verts.new((x, y, 0.0022)) for x, y in heart_pts]
    ring_mid = [bm_heart.verts.new((x * 0.92, y * 0.92, 0.0045)) for x, y in heart_pts]
    ring_top = [bm_heart.verts.new((x * 0.68, y * 0.68, 0.0058)) for x, y in heart_pts]
    center_top = bm_heart.verts.new((0.0, 0.0, 0.0063))
    center_bot = bm_heart.verts.new((0.0, 0.0, 0.0022))

    for s in range(h_seg):
        sn = (s + 1) % h_seg
        bm_heart.faces.new((ring_base[s], ring_base[sn], ring_mid[sn], ring_mid[s]))
        bm_heart.faces.new((ring_mid[s], ring_mid[sn], ring_top[sn], ring_top[s]))
        bm_heart.faces.new((ring_top[s], ring_top[sn], center_top))
        bm_heart.faces.new((ring_base[sn], ring_base[s], center_bot))

    obj_heart = finalize_bmesh_object(
        "WaxSeal_Heart", bm_heart, mat_wax, location=(center_xy[0], center_xy[1], base_z)
    )
    objs.append(obj_heart)

    return objs


def build_wax_seal_stamp(mat_wood, mat_brass, mat_wax, location=(0.142, -0.028, 0.0)):
    """
    Build the wax seal stamp:
    - Antique brass stamp head (chamfered heavy base + stepped ferrule collar)
    - Turned warm walnut wood handle (graceful waist, swelled belly, rounded pommel)
    - Subtle matte terracotta-crimson wax accent ring on the lower brass rim
    Total height: ~0.094 m.
    """
    objs = []
    seg = 32

    # 1. Antique Brass Stamp Head & Collar (Z: 0.000 -> 0.028)
    brass_profile = [
        (0.0000, 0.0000),
        (0.0155, 0.0000),
        (0.0168, 0.0012),  # bottom chamfer
        (0.0170, 0.0055),  # stamp face rim
        (0.0162, 0.0068),
        (0.0132, 0.0095),  # concave waist
        (0.0112, 0.0135),
        (0.0124, 0.0155),  # stepped collar bead
        (0.0124, 0.0172),
        (0.0108, 0.0185),  # ferrule shoulder
        (0.0105, 0.0255),  # ferrule sleeve
        (0.0112, 0.0272),  # top ferrule lip
        (0.0096, 0.0282),
        (0.0000, 0.0282),
    ]
    objs.append(build_revolved_profile("Stamp_BrassHead", brass_profile, seg, mat_brass, location=location))

    # 2. Turned Warm Walnut Wood Handle (Z: 0.0265 -> 0.094)
    wood_profile = [
        (0.0000, 0.0265),
        (0.0095, 0.0265),
        (0.0098, 0.0285),
        (0.0115, 0.0310),  # lower decorative bead
        (0.0102, 0.0332),
        (0.0086, 0.0365),  # lower neck
        (0.0096, 0.0420),
        (0.0128, 0.0520),  # swelled grip lower
        (0.0146, 0.0620),  # belly widest
        (0.0138, 0.0700),
        (0.0108, 0.0770),  # upper waist
        (0.0125, 0.0820),  # pommel transition
        (0.0152, 0.0865),  # pommel widest
        (0.0142, 0.0905),
        (0.0105, 0.0930),  # rounded crown
        (0.0055, 0.0942),
        (0.0000, 0.0946),
    ]
    objs.append(build_revolved_profile("Stamp_WalnutHandle", wood_profile, seg, mat_wood, location=location))

    # 3. Subtle terracotta-crimson wax ring residue around the bottom chamfer of stamp head
    wax_ring_profile = [
        (0.0156, 0.0001),
        (0.0171, 0.0005),
        (0.0173, 0.0018),
        (0.0164, 0.0023),
        (0.0156, 0.0015),
    ]
    # Closed torus-like ring
    bm_ring = bmesh.new()
    ring_verts = []
    for r, z in wax_ring_profile:
        rv = []
        for s in range(seg):
            ang = (2.0 * math.pi * s) / seg
            wob = 1.0 + 0.025 * math.sin(5.0 * ang + 0.3)
            rv.append(bm_ring.verts.new((r * wob * math.cos(ang), r * wob * math.sin(ang), z)))
        ring_verts.append(rv)

    n_prof = len(ring_verts)
    for i in range(n_prof):
        j = (i + 1) % n_prof
        for s in range(seg):
            sn = (s + 1) % seg
            bm_ring.faces.new((ring_verts[i][s], ring_verts[i][sn], ring_verts[j][sn], ring_verts[j][s]))

    objs.append(finalize_bmesh_object("Stamp_WaxRim", bm_ring, mat_wax, location=location))

    return objs


# ---------------------------------------------------------------------------
# Normalization & Export
# ---------------------------------------------------------------------------
def normalize_scene_objects(objs):
    """
    Center all mesh objects in X/Y and rest the lowest vertex at Z = 0.0.
    Applies all transforms cleanly.
    """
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
    """
    Render a 512x512 warm 2700K tabletop preview PNG using Cycles CPU.
    """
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

    # Warm 2700K tabletop background & lighting
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = srgb_rgba(0.18, 0.14, 0.11, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    # Ground plane
    bm_floor = bmesh.new()
    bmesh.ops.create_grid(bm_floor, x_segments=1, y_segments=1, size=1.5)
    mat_floor = make_pbr_material("Preview_Table", (0.26, 0.20, 0.15), roughness=0.78)
    finalize_bmesh_object("Preview_Floor", bm_floor, mat_floor, location=(0, 0, -0.0002))

    # Key light (warm 2700K)
    key_data = bpy.data.lights.new("KeyLight", type="AREA")
    key_data.energy = 14.0
    key_data.size = 0.55
    key_data.color = (1.0, 0.78, 0.56)
    key_obj = bpy.data.objects.new("KeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.42, -0.45, 0.55)
    key_obj.rotation_euler = Euler((math.radians(48), 0.0, math.radians(42)), "XYZ")

    # Fill light (soft warm-neutral)
    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 5.5
    fill_data.size = 0.75
    fill_data.color = (0.95, 0.86, 0.76)
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.50, -0.30, 0.35)
    fill_obj.rotation_euler = Euler((math.radians(60), 0.0, math.radians(-58)), "XYZ")

    # Rim light
    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 8.0
    rim_data.size = 0.45
    rim_data.color = (1.0, 0.82, 0.62)
    rim_obj = bpy.data.objects.new("RimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.20, 0.48, 0.38)
    rim_obj.rotation_euler = Euler((math.radians(-55), 0.0, math.radians(-160)), "XYZ")

    # Camera 3/4 tabletop angle
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    target = Vector((0.0, 0.0, dims[2] * 0.30))
    cam_pos = Vector((0.20, -0.25, 0.18))
    cam_obj.location = cam_pos
    direction = target - cam_pos
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    scene.view_settings.view_transform = "AgX"
    bpy.ops.render.render(write_still=True)


def verify_glb_header(path):
    with open(path, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    return magic == b"glTF" and version == 2 and length == os.path.getsize(path)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Materials (grounded warm PBR)
    mat_cotton = make_pbr_material(
        "CottonPaper_Mat",
        (0.89, 0.83, 0.74),
        roughness=0.88,
        sheen_weight=0.25,
        sheen_roughness=0.72,
    )
    mat_cotton_inner = make_pbr_material(
        "CottonPaperInner_Mat",
        (0.82, 0.75, 0.65),
        roughness=0.90,
        sheen_weight=0.20,
        sheen_roughness=0.75,
    )
    mat_wax = make_pbr_material(
        "WaxTerracottaCrimson_Mat",
        (0.58, 0.15, 0.12),
        roughness=0.58,
        coat_weight=0.08,
        coat_roughness=0.45,
        subsurface_weight=0.12,
    )
    mat_walnut = make_pbr_material(
        "WarmWalnutWood_Mat",
        (0.24, 0.12, 0.065),
        roughness=0.46,
        coat_weight=0.12,
        coat_roughness=0.34,
    )
    mat_brass = make_pbr_material(
        "AntiqueBrass_Mat",
        (0.66, 0.48, 0.22),
        roughness=0.34,
        metallic=0.92,
    )

    # Build envelope + wax heart seal as a cohesive group, rotated gently
    env_objs = build_envelope_body(mat_cotton, mat_cotton_inner)
    wax_objs = build_wax_seal_with_heart(mat_wax, center_xy=(0.0, -0.015), base_z=0.0088)

    bpy.context.view_layer.update()
    env_rot = Euler((0.0, 0.0, math.radians(8.0)), "XYZ").to_matrix().to_4x4()
    env_shift = Matrix.Translation((-0.032, 0.008, 0.0))
    for obj in env_objs + wax_objs:
        obj.matrix_world = env_shift @ env_rot @ obj.matrix_world

    # Build wax seal stamp standing upright beside the envelope
    stamp_objs = build_wax_seal_stamp(
        mat_walnut, mat_brass, mat_wax, location=(0.105, -0.032, 0.0)
    )

    all_objs = env_objs + wax_objs + stamp_objs
    dims = normalize_scene_objects(all_objs)
    tris = count_triangles(all_objs)

    export_glb(all_objs, GLB_OUT)
    valid_glb = verify_glb_header(GLB_OUT)
    glb_size = os.path.getsize(GLB_OUT)

    render_preview(dims, PREVIEW_OUT)

    print("=== heart_wax_seal_3d BUILD SUMMARY ===")
    print(f"GLB: {GLB_OUT} ({glb_size} bytes, valid_gltf2={valid_glb})")
    print(f"Preview: {PREVIEW_OUT}")
    print(f"Dimensions (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"Triangle count: {tris}")


if __name__ == "__main__":
    main()
