#!/usr/bin/env python3
"""
Builder for Prop 5: vintage_radio_3d
Retro cream-and-sage Chinese battery table radio with slatted speaker grille,
brass tuning knob, warm backlit dial strip, and telescoping chrome antenna.

Usage:
    blender --background --python tools/v10/blender/build_vintage_radio_3d.py
"""

import math
import os
import struct
import json
import bpy
import bmesh
from mathutils import Vector, Euler


# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", "vintage_radio_3d.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", "vintage_radio_3d_preview.png")


# ---------------------------------------------------------------------------
# Materials (Grounded cozy Chinese-realism PBR, zero harsh neon, zero black voids)
# ---------------------------------------------------------------------------
def make_principled_mat(
    name: str,
    base_color: tuple,
    roughness: float = 0.5,
    metallic: float = 0.0,
    specular: float = 0.5,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.1,
    emission_color: tuple = (0.0, 0.0, 0.0, 1.0),
    emission_strength: float = 0.0,
    alpha: float = 1.0,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = (*base_color[:3], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*emission_color[:3], 1.0)
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha

    if alpha < 1.0:
        mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else "OPAQUE"

    return mat


def create_materials():
    mats = {}
    # Warm retro cream Bakelite/enamel shell
    mats["cream_shell"] = make_principled_mat(
        "CreamShell",
        base_color=(0.84, 0.78, 0.66),
        roughness=0.34,
        metallic=0.0,
        specular=0.52,
        coat_weight=0.18,
        coat_roughness=0.22,
    )
    # Cozy sage green front bezel & trim
    mats["sage_trim"] = make_principled_mat(
        "SageTrim",
        base_color=(0.21, 0.35, 0.26),
        roughness=0.40,
        metallic=0.0,
        specular=0.45,
        coat_weight=0.12,
        coat_roughness=0.25,
    )
    # Dark warm acoustic cloth behind speaker slats (never pitch black)
    mats["speaker_cloth"] = make_principled_mat(
        "SpeakerCloth",
        base_color=(0.065, 0.055, 0.048),
        roughness=0.92,
        metallic=0.0,
        specular=0.15,
    )
    # Brushed warm brass (knobs, bezel accents, antenna base)
    mats["brass"] = make_principled_mat(
        "WarmBrass",
        base_color=(0.76, 0.57, 0.28),
        roughness=0.28,
        metallic=0.92,
        specular=0.65,
    )
    # Polished chrome (telescoping antenna)
    mats["chrome"] = make_principled_mat(
        "ChromeMetal",
        base_color=(0.80, 0.82, 0.84),
        roughness=0.16,
        metallic=0.96,
        specular=0.75,
    )
    # Warm backlit amber dial strip (cozy 2700K glow, not harsh neon)
    mats["dial_backlit"] = make_principled_mat(
        "DialBacklit",
        base_color=(0.95, 0.72, 0.36),
        roughness=0.35,
        metallic=0.0,
        emission_color=(1.0, 0.68, 0.26),
        emission_strength=2.2,
    )
    # Dial tick marks / dark bronze-brown indicator lines
    mats["dial_ticks"] = make_principled_mat(
        "DialTicks",
        base_color=(0.20, 0.14, 0.09),
        roughness=0.55,
        metallic=0.15,
    )
    # Red-orange tuning needle
    mats["needle_red"] = make_principled_mat(
        "NeedleRed",
        base_color=(0.74, 0.22, 0.14),
        roughness=0.38,
        metallic=0.0,
    )
    # Clear acrylic dial lens
    mats["dial_glass"] = make_principled_mat(
        "DialGlass",
        base_color=(0.94, 0.95, 0.92),
        roughness=0.08,
        metallic=0.0,
        specular=0.80,
        coat_weight=0.40,
        coat_roughness=0.05,
        alpha=0.24,
    )
    # Warm charcoal rubber feet & rear switch
    mats["rubber_dark"] = make_principled_mat(
        "RubberDark",
        base_color=(0.13, 0.11, 0.10),
        roughness=0.84,
        metallic=0.0,
        specular=0.20,
    )
    return mats


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------
def add_bevel_and_smooth(obj, width: float = 0.002, segments: int = 2, angle_deg: float = 35.0):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)

    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = width
    bev.segments = segments
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(30.0)
    bev.harden_normals = False

    bpy.ops.object.modifier_apply(modifier=bev.name)

    # Smooth shading by angle (Blender 4.1+ compatible)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle_deg))
    obj.select_set(False)


def create_box(name: str, size: tuple, center: tuple, mat, bevel: float = 0.002, segments: int = 2):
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
    if bevel > 0:
        add_bevel_and_smooth(obj, width=bevel, segments=segments)
    return obj


def create_cylinder(
    name: str,
    radius: float,
    depth: float,
    segments_cyl: int,
    center: tuple,
    rotation_euler: tuple,
    mat,
    bevel: float = 0.001,
    bevel_segments: int = 2,
):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments_cyl,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()

    obj.location = center
    obj.rotation_euler = rotation_euler
    obj.data.materials.append(mat)

    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    obj.select_set(False)

    if bevel > 0:
        add_bevel_and_smooth(obj, width=bevel, segments=bevel_segments)
    else:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38.0))
        obj.select_set(False)
    return obj


def create_knurled_knob(
    name: str,
    radius: float,
    depth: float,
    flutes: int,
    center: tuple,
    mat_body,
    mat_cap=None,
):
    """Create a tactile fluted/knurled brass tuning or control knob facing -Y (front)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    ring_verts = flutes * 2
    front_ring = []
    back_ring = []
    half_d = depth * 0.5
    for i in range(ring_verts):
        ang = (2.0 * math.pi * i) / ring_verts
        r = radius if (i % 2 == 0) else radius * 0.945
        x = r * math.cos(ang)
        z = r * math.sin(ang)
        front_ring.append(bm.verts.new((x, -half_d, z)))
        back_ring.append(bm.verts.new((x, half_d, z)))

    # Side quads
    for i in range(ring_verts):
        ni = (i + 1) % ring_verts
        bm.faces.new((back_ring[i], back_ring[ni], front_ring[ni], front_ring[i]))

    # Caps
    bm.faces.new(list(reversed(front_ring)))
    bm.faces.new(back_ring)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj.location = center
    obj.data.materials.append(mat_body)
    add_bevel_and_smooth(obj, width=0.0008, segments=1, angle_deg=35.0)
    return obj


# ---------------------------------------------------------------------------
# Radio Assembly (Blender Z-up, front facing -Y)
# ---------------------------------------------------------------------------
def build_radio():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = create_materials()
    parts = []

    # Overall dimensions (meters): ~0.24m wide (X), 0.086m deep (Y), 0.155m tall (Z)
    # Longest body dimension: 0.24m (with antenna ~0.275m), within 0.18 - 0.32 m!
    W = 0.240
    D = 0.086
    H = 0.148
    FOOT_H = 0.007
    BODY_Z = FOOT_H + H * 0.5  # Base of shell sits on feet at Z = 0.007

    # 1. Four rubber feet (bottom rests at Z = 0.0)
    foot_dx = W * 0.5 - 0.024
    foot_dy = D * 0.5 - 0.016
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts.append(
                create_cylinder(
                    f"Foot_{sx}_{sy}",
                    radius=0.009,
                    depth=FOOT_H,
                    segments_cyl=14,
                    center=(sx * foot_dx, sy * foot_dy, FOOT_H * 0.5),
                    rotation_euler=(0.0, 0.0, 0.0),
                    mat=mats["rubber_dark"],
                    bevel=0.0012,
                    bevel_segments=1,
                )
            )

    # 2. Rear/Main Cream Shell (slightly inset at front so sage bezel wraps cleanly)
    rear_d = D - 0.014
    rear_cy = 0.007
    parts.append(
        create_box(
            "MainCreamShell",
            size=(W, rear_d, H),
            center=(0.0, rear_cy, BODY_Z),
            mat=mats["cream_shell"],
            bevel=0.008,
            segments=3,
        )
    )

    # 3. Sage Green Front Bezel Frame (front face at Y = -D/2 = -0.043)
    front_d = 0.018
    front_cy = -D * 0.5 + front_d * 0.5
    parts.append(
        create_box(
            "SageFrontBezel",
            size=(W - 0.004, front_d, H - 0.004),
            center=(0.0, front_cy, BODY_Z),
            mat=mats["sage_trim"],
            bevel=0.006,
            segments=3,
        )
    )

    # 4. Cream Recessed Inner Faceplate (gives a crisp two-tone stepped lip)
    face_y = -D * 0.5 + 0.0015
    parts.append(
        create_box(
            "CreamInnerFace",
            size=(W - 0.022, 0.005, H - 0.022),
            center=(0.0, face_y, BODY_Z),
            mat=mats["cream_shell"],
            bevel=0.002,
            segments=2,
        )
    )

    # 5. Speaker Grille Backing (left 58% of front face)
    grille_w = 0.124
    grille_h = 0.104
    grille_cx = -0.040
    grille_cz = BODY_Z - 0.002
    parts.append(
        create_box(
            "SpeakerBacking",
            size=(grille_w, 0.004, grille_h),
            center=(grille_cx, -D * 0.5 - 0.0005, grille_cz),
            mat=mats["speaker_cloth"],
            bevel=0.001,
            segments=1,
        )
    )

    # 6. Slatted Speaker Grille Bars (9 crisp horizontal sage slats + 2 vertical side rails)
    num_slats = 9
    slat_span = grille_h - 0.014
    for i in range(num_slats):
        t = i / (num_slats - 1) - 0.5
        sz = grille_cz + t * slat_span
        parts.append(
            create_box(
                f"SpeakerSlat_{i}",
                size=(grille_w + 0.004, 0.0045, 0.0052),
                center=(grille_cx, -D * 0.5 - 0.0024, sz),
                mat=mats["sage_trim"],
                bevel=0.0009,
                segments=1,
            )
        )

    # Brass decorative speaker emblem bar (geometric accent, zero text)
    parts.append(
        create_box(
            "BrassSpeakerAccent",
            size=(0.032, 0.003, 0.0045),
            center=(grille_cx, -D * 0.5 - 0.0045, grille_cz + grille_h * 0.5 - 0.012),
            mat=mats["brass"],
            bevel=0.0008,
            segments=1,
        )
    )

    # 7. Warm Backlit Dial Strip (upper right quadrant)
    dial_w = 0.068
    dial_h = 0.034
    dial_cx = 0.064
    dial_cz = BODY_Z + 0.032

    # Brass dial frame
    parts.append(
        create_box(
            "DialBrassFrame",
            size=(dial_w + 0.007, 0.005, dial_h + 0.007),
            center=(dial_cx, -D * 0.5 - 0.0015, dial_cz),
            mat=mats["brass"],
            bevel=0.0012,
            segments=2,
        )
    )
    # Warm backlit amber dial plate
    parts.append(
        create_box(
            "DialBacklitPlate",
            size=(dial_w, 0.0025, dial_h),
            center=(dial_cx, -D * 0.5 - 0.0032, dial_cz),
            mat=mats["dial_backlit"],
            bevel=0.0,
            segments=1,
        )
    )
    # Dial frequency tick marks (geometric dashes, zero text)
    for idx in range(9):
        tx = dial_cx - dial_w * 0.40 + idx * (dial_w * 0.80 / 8.0)
        tick_h = 0.0065 if idx % 2 == 0 else 0.0040
        parts.append(
            create_box(
                f"DialTick_{idx}",
                size=(0.0014, 0.0012, tick_h),
                center=(tx, -D * 0.5 - 0.0042, dial_cz + 0.004),
                mat=mats["dial_ticks"],
                bevel=0.0,
                segments=1,
            )
        )
    # Horizontal baseline in dial
    parts.append(
        create_box(
            "DialBaseLine",
            size=(dial_w * 0.84, 0.0010, 0.0012),
            center=(dial_cx, -D * 0.5 - 0.0042, dial_cz - 0.005),
            mat=mats["dial_ticks"],
            bevel=0.0,
            segments=1,
        )
    )
    # Red-orange tuning needle
    parts.append(
        create_box(
            "DialNeedle",
            size=(0.0022, 0.0016, dial_h * 0.78),
            center=(dial_cx - 0.009, -D * 0.5 - 0.0045, dial_cz),
            mat=mats["needle_red"],
            bevel=0.0003,
            segments=1,
        )
    )
    # Clear acrylic dial lens
    parts.append(
        create_box(
            "DialGlassCover",
            size=(dial_w + 0.001, 0.0018, dial_h + 0.001),
            center=(dial_cx, -D * 0.5 - 0.0054, dial_cz),
            mat=mats["dial_glass"],
            bevel=0.0004,
            segments=1,
        )
    )

    # 8. Brass Tuning Knob (large tactile fluted knob below dial)
    tune_cx = 0.064
    tune_cz = BODY_Z - 0.022
    parts.append(
        create_cylinder(
            "TuningCollar",
            radius=0.0195,
            depth=0.004,
            segments_cyl=24,
            center=(tune_cx, -D * 0.5 - 0.002, tune_cz),
            rotation_euler=(math.radians(90.0), 0.0, 0.0),
            mat=mats["sage_trim"],
            bevel=0.0008,
            bevel_segments=1,
        )
    )
    parts.append(
        create_knurled_knob(
            "BrassTuningKnob",
            radius=0.0165,
            depth=0.014,
            flutes=20,
            center=(tune_cx, -D * 0.5 - 0.009, tune_cz),
            mat_body=mats["brass"],
        )
    )
    # Cream center cap on tuning knob
    parts.append(
        create_cylinder(
            "TuningKnobCap",
            radius=0.0105,
            depth=0.0025,
            segments_cyl=20,
            center=(tune_cx, -D * 0.5 - 0.0162, tune_cz),
            rotation_euler=(math.radians(90.0), 0.0, 0.0),
            mat=mats["cream_shell"],
            bevel=0.0006,
            bevel_segments=1,
        )
    )

    # 9. Secondary Volume / Power Knob (side-right or lower-right beside tuning knob)
    # Let's place a neat volume thumbwheel/knob on the right side panel + power indicator dot on front
    side_x = W * 0.5
    parts.append(
        create_knurled_knob(
            "VolumeKnobSide",
            radius=0.011,
            depth=0.009,
            flutes=16,
            center=(side_x + 0.003, -0.010, BODY_Z - 0.018),
            mat_body=mats["brass"],
        )
    )
    # Rotate side knob so its axis is along X
    vol_obj = parts[-1]
    vol_obj.rotation_euler = (0.0, 0.0, math.radians(90.0))
    bpy.context.view_layer.objects.active = vol_obj
    vol_obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    vol_obj.select_set(False)

    # Band selector slider switch on right side above volume knob
    parts.append(
        create_box(
            "BandSwitchTrack",
            size=(0.004, 0.022, 0.010),
            center=(side_x + 0.0005, -0.010, BODY_Z + 0.018),
            mat=mats["rubber_dark"],
            bevel=0.0008,
            segments=1,
        )
    )
    parts.append(
        create_box(
            "BandSwitchTab",
            size=(0.007, 0.008, 0.008),
            center=(side_x + 0.003, -0.014, BODY_Z + 0.018),
            mat=mats["brass"],
            bevel=0.0008,
            segments=1,
        )
    )

    # 10. Top Carry Handle / Trim Arch (classic retro chrome/sage strap handle)
    handle_z = FOOT_H + H
    for sx in (-1, 1):
        parts.append(
            create_box(
                f"HandlePost_{sx}",
                size=(0.012, 0.014, 0.016),
                center=(sx * 0.068, 0.004, handle_z + 0.006),
                mat=mats["brass"],
                bevel=0.0015,
                segments=1,
            )
        )
    parts.append(
        create_box(
            "HandleGrip",
            size=(0.148, 0.012, 0.009),
            center=(0.0, 0.004, handle_z + 0.015),
            mat=mats["sage_trim"],
            bevel=0.0028,
            segments=2,
        )
    )

    # 11. Rear Battery Compartment Door & Acoustic Vent Slots (for 360 turntable detail)
    rear_y = rear_cy + rear_d * 0.5
    parts.append(
        create_box(
            "RearBatteryDoor",
            size=(0.110, 0.003, 0.064),
            center=(-0.036, rear_y + 0.0005, BODY_Z - 0.022),
            mat=mats["sage_trim"],
            bevel=0.001,
            segments=1,
        )
    )
    for v_idx in range(4):
        vz = BODY_Z + 0.028 + v_idx * 0.008
        parts.append(
            create_box(
                f"RearVent_{v_idx}",
                size=(0.072, 0.002, 0.0032),
                center=(0.042, rear_y + 0.0002, vz),
                mat=mats["rubber_dark"],
                bevel=0.0004,
                segments=1,
            )
        )

    # 12. Telescoping Chrome Antenna (top-right rear corner, angled slightly outward)
    ant_base_x = W * 0.5 - 0.022
    ant_base_y = 0.018
    ant_base_z = FOOT_H + H

    # Brass swivel mount collar
    parts.append(
        create_cylinder(
            "AntennaBaseCollar",
            radius=0.0075,
            depth=0.008,
            segments_cyl=16,
            center=(ant_base_x, ant_base_y, ant_base_z + 0.002),
            rotation_euler=(0.0, 0.0, 0.0),
            mat=mats["brass"],
            bevel=0.001,
            bevel_segments=1,
        )
    )

    # Stepped telescoping segments tilted 12 deg outward in +X
    tilt = math.radians(12.0)
    dir_vec = (Euler((0.0, tilt, 0.0), "XYZ").to_matrix() @ Vector((0.0, 0.0, 1.0))).normalized()
    seg_specs = [
        (0.0042, 0.055),
        (0.0032, 0.050),
        (0.0023, 0.045),
    ]
    cur_pos = Vector((ant_base_x, ant_base_y, ant_base_z + 0.004))
    for s_idx, (rad, length) in enumerate(seg_specs):
        seg_center = cur_pos + dir_vec * (length * 0.5)
        parts.append(
            create_cylinder(
                f"AntennaSeg_{s_idx}",
                radius=rad,
                depth=length,
                segments_cyl=14,
                center=tuple(seg_center),
                rotation_euler=(0.0, tilt, 0.0),
                mat=mats["chrome"],
                bevel=0.0004,
                bevel_segments=1,
            )
        )
        cur_pos = cur_pos + dir_vec * (length - 0.003)

    # Chrome ball tip at top of antenna
    mesh_tip = bpy.data.meshes.new("AntennaTip")
    tip_obj = bpy.data.objects.new("AntennaTip", mesh_tip)
    bpy.context.collection.objects.link(tip_obj)
    bm_tip = bmesh.new()
    bmesh.ops.create_uvsphere(bm_tip, u_segments=14, v_segments=10, radius=0.0042)
    bmesh.ops.translate(bm_tip, vec=tuple(cur_pos + dir_vec * 0.003), verts=bm_tip.verts)
    bm_tip.to_mesh(mesh_tip)
    bm_tip.free()
    tip_obj.data.materials.append(mats["chrome"])
    bpy.context.view_layer.objects.active = tip_obj
    tip_obj.select_set(True)
    bpy.ops.object.shade_smooth()
    tip_obj.select_set(False)
    parts.append(tip_obj)

    # -----------------------------------------------------------------------
    # Normalize Pivot & Scale Verification
    # -----------------------------------------------------------------------
    mesh_objs = [o for o in parts if o.type == "MESH"]

    # Compute combined world bounding box
    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))
    total_tris = 0
    for o in mesh_objs:
        # Count triangulated faces
        bm_check = bmesh.new()
        bm_check.from_mesh(o.data)
        bmesh.ops.triangulate(bm_check, faces=bm_check.faces)
        total_tris += len(bm_check.faces)
        bm_check.free()

        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)

    # Center X/Y on 0, rest base cleanly on Z = 0
    shift = Vector((
        -0.5 * (min_v.x + max_v.x),
        -0.5 * (min_v.y + max_v.y),
        -min_v.z,
    ))
    for o in mesh_objs:
        o.location += shift

    bpy.context.view_layer.update()

    # Recompute final bounds
    dims = max_v - min_v
    print(f"[INFO] Mesh objects: {len(mesh_objs)}")
    print(f"[INFO] Total triangles: {total_tris}")
    print(f"[INFO] Dimensions (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")

    # -----------------------------------------------------------------------
    # Export GLB (only the radio mesh objects)
    # -----------------------------------------------------------------------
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

    return mesh_objs, total_tris, dims


# ---------------------------------------------------------------------------
# Warm 2700K Turntable Preview Render
# ---------------------------------------------------------------------------
def render_preview(dims: Vector):
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)

    # Soft warm studio backdrop plane at Z = 0
    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = make_principled_mat(
        "StudioFloor",
        base_color=(0.34, 0.30, 0.26),
        roughness=0.82,
        specular=0.20,
    )
    floor.data.materials.append(floor_mat)

    # World ambient (warm cozy interior bounce, never pitch black)
    world = bpy.data.worlds.new("WarmStudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.20, 0.17, 0.14, 1.0)
        bg.inputs["Strength"].default_value = 0.65

    # Warm 2700K Key Light (front-left-high)
    key_data = bpy.data.lights.new(name="WarmKey2700K", type="AREA")
    key_data.energy = 16.0
    key_data.color = (1.0, 0.78, 0.54)  # ~2700K warm tungsten
    key_data.size = 0.55
    key_obj = bpy.data.objects.new(name="WarmKey2700K", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (-0.42, -0.52, 0.48)
    direction = Vector((0.0, 0.0, dims.z * 0.42)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft Fill Light (front-right)
    fill_data = bpy.data.lights.new(name="SoftFill", type="AREA")
    fill_data.energy = 6.5
    fill_data.color = (0.95, 0.88, 0.78)
    fill_data.size = 0.75
    fill_obj = bpy.data.objects.new(name="SoftFill", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (0.50, -0.45, 0.26)
    direction = Vector((0.0, 0.0, dims.z * 0.40)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Subtle Rim Light (rear-top to separate silhouette & glint chrome antenna)
    rim_data = bpy.data.lights.new(name="WarmRim", type="AREA")
    rim_data.energy = 11.0
    rim_data.color = (1.0, 0.86, 0.70)
    rim_data.size = 0.45
    rim_obj = bpy.data.objects.new(name="WarmRim", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (0.28, 0.46, 0.42)
    direction = Vector((0.0, 0.0, dims.z * 0.45)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Camera (3/4 hero turntable view, framing entire antenna + ball tip)
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 45.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    bpy.context.scene.camera = cam_obj

    target = Vector((0.015, 0.0, dims.z * 0.48))
    cam_obj.location = Vector((0.32, -0.48, 0.28))
    cam_dir = target - cam_obj.location
    cam_obj.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()

    # Render Settings: Cycles CPU 32 samples at 512x512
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

    scene.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in scene.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
    scene.view_settings.look = "None"

    bpy.ops.render.render(write_still=True)
    print(f"[INFO] Rendered preview -> {PREVIEW_OUT}")


# ---------------------------------------------------------------------------
# GLB Binary Verification
# ---------------------------------------------------------------------------
def verify_glb(path: str):
    assert os.path.isfile(path), f"Missing GLB: {path}"
    size_bytes = os.path.getsize(path)
    assert size_bytes > 1000, f"GLB too small: {size_bytes} bytes"
    with open(path, "rb") as f:
        header = f.read(12)
        magic, version, length = struct.unpack("<4sII", header)
        assert magic == b"glTF", f"Invalid GLB magic: {magic}"
        assert version == 2, f"Unsupported glTF version: {version}"
        assert length == size_bytes, f"Header length {length} != file size {size_bytes}"
        chunk0_len, chunk0_type = struct.unpack("<I4s", f.read(8))
        assert chunk0_type == b"JSON", f"Expected JSON chunk, got {chunk0_type}"
        gltf_json = json.loads(f.read(chunk0_len).decode("utf-8"))
    meshes = gltf_json.get("meshes", [])
    materials = gltf_json.get("materials", [])
    print(
        f"[VERIFY] GLB valid: size={size_bytes} bytes, meshes={len(meshes)}, materials={len(materials)}"
    )


if __name__ == "__main__":
    _, tris, dims = build_radio()
    verify_glb(GLB_OUT)
    render_preview(dims)
