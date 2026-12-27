"""Deterministic Blender 4.5.18 LTS builder for smartphone_3d.glb.

Cozy contemporary Chinese-realism tabletop prop:
- Matte slate-charcoal anodized frame with rounded corners and chamfered edges
- Glass display bezel with low-roughness clearcoat reflecting warm lamp glow
- Clean rear dual-lens camera bump with gunmetal rings, coated optics, and flash
- Side power/volume buttons, antenna bands, earpiece slit, and USB-C/speaker detail
- Normalized real-world scale (~0.19 m long), centered on X/Z, resting at Y = 0
"""

from __future__ import annotations

import math
import os
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUTPUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/smartphone_3d.glb"
OUTPUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/smartphone_3d_preview.png"

# Real-world slightly stylized tabletop dimensions (meters)
PHONE_LENGTH = 0.190  # along local Y before yaw
PHONE_WIDTH = 0.092   # along local X before yaw
PHONE_THICKNESS = 0.0096
CORNER_RADIUS = 0.0125
YAW_RAD = math.radians(14.0)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_bsdf_input(bsdf: bpy.types.Node, name: str, value) -> None:
    sock = bsdf.inputs.get(name)
    if sock is not None:
        sock.default_value = value


def make_material(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
    specular: float = 0.5,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.05,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    set_bsdf_input(bsdf, "Base Color", base_color)
    set_bsdf_input(bsdf, "Metallic", metallic)
    set_bsdf_input(bsdf, "Roughness", roughness)
    set_bsdf_input(bsdf, "Specular IOR Level", specular)
    set_bsdf_input(bsdf, "Coat Weight", coat_weight)
    set_bsdf_input(bsdf, "Coat Roughness", coat_roughness)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def rounded_rect_points(
    width: float,
    length: float,
    radius: float,
    segments_per_corner: int = 8,
) -> list[tuple[float, float]]:
    """Return 2D CCW points for a centered rounded rectangle."""
    hx = width * 0.5
    hy = length * 0.5
    r = min(radius, hx * 0.9, hy * 0.9)
    corners = [
        (hx - r, hy - r, 0.0),
        (-hx + r, hy - r, math.pi * 0.5),
        (-hx + r, -hy + r, math.pi),
        (hx - r, -hy + r, math.pi * 1.5),
    ]
    pts: list[tuple[float, float]] = []
    for cx, cy, start_ang in corners:
        for i in range(segments_per_corner + 1):
            ang = start_ang + (math.pi * 0.5) * (i / segments_per_corner)
            pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return pts


def create_rounded_slab(
    name: str,
    width: float,
    length: float,
    thickness: float,
    radius: float,
    bevel_width: float = 0.0,
    bevel_segments: int = 2,
    corner_segments: int = 8,
    material: bpy.types.Material | None = None,
) -> bpy.types.Object:
    """Create a centered rounded-rectangle slab from Z=0 to Z=thickness."""
    bm = bmesh.new()
    pts = rounded_rect_points(width, length, radius, corner_segments)
    bottom_verts = [bm.verts.new((x, y, 0.0)) for x, y in pts]
    bm.faces.new(bottom_verts[::-1])

    top_verts = [bm.verts.new((x, y, thickness)) for x, y in pts]
    bm.faces.new(top_verts)

    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bottom_verts[i], bottom_verts[j], top_verts[j], top_verts[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    if bevel_width > 0.0:
        cap_edges = [
            e
            for e in bm.edges
            if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6
        ]
        bmesh.ops.bevel(
            bm,
            geom=cap_edges,
            offset=bevel_width,
            segments=bevel_segments,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if material is not None:
        obj.data.materials.append(material)
    shade_smooth_auto(obj)
    return obj


def create_cylinder(
    name: str,
    radius: float,
    depth: float,
    segments: int = 28,
    bevel_width: float = 0.0,
    material: bpy.types.Material | None = None,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    if bevel_width > 0.0:
        cap_edges = [
            e
            for e in bm.edges
            if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6
        ]
        bmesh.ops.bevel(
            bm,
            geom=cap_edges,
            offset=bevel_width,
            segments=2,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if material is not None:
        obj.data.materials.append(material)
    shade_smooth_auto(obj)
    return obj


def create_ring(
    name: str,
    outer_r: float,
    inner_r: float,
    depth: float,
    segments: int = 28,
    material: bpy.types.Material | None = None,
) -> bpy.types.Object:
    """Create a hollow cylindrical bezel ring centered at origin."""
    bm = bmesh.new()
    hz = depth * 0.5
    out_bot, out_top, in_bot, in_top = [], [], [], []
    for i in range(segments):
        ang = (2.0 * math.pi * i) / segments
        ca, sa = math.cos(ang), math.sin(ang)
        out_bot.append(bm.verts.new((outer_r * ca, outer_r * sa, -hz)))
        out_top.append(bm.verts.new((outer_r * ca, outer_r * sa, hz)))
        in_bot.append(bm.verts.new((inner_r * ca, inner_r * sa, -hz)))
        in_top.append(bm.verts.new((inner_r * ca, inner_r * sa, hz)))

    for i in range(segments):
        j = (i + 1) % segments
        bm.faces.new((out_bot[i], out_bot[j], out_top[j], out_top[i]))
        bm.faces.new((in_top[i], in_top[j], in_bot[j], in_bot[i]))
        bm.faces.new((out_top[i], out_top[j], in_top[j], in_top[i]))
        bm.faces.new((in_bot[i], in_bot[j], out_bot[j], out_bot[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if material is not None:
        obj.data.materials.append(material)
    shade_smooth_auto(obj)
    return obj


def shade_smooth_auto(obj: bpy.types.Object, angle_deg: float = 35.0) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True
    # Weighted normal modifier for crisp hard-surface shading in Blender 4.5
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 50


def build_smartphone() -> list[bpy.types.Object]:
    # Cozy contemporary matte slate-charcoal material palette (no pure black voids)
    mat_frame = make_material(
        "SlateCharcoalFrame",
        base_color=(0.105, 0.112, 0.126, 1.0),
        metallic=0.75,
        roughness=0.40,
        specular=0.50,
    )
    mat_antenna = make_material(
        "AntennaBand",
        base_color=(0.115, 0.122, 0.135, 1.0),
        metallic=0.05,
        roughness=0.55,
        specular=0.45,
    )
    mat_back_glass = make_material(
        "MatteSlateBack",
        base_color=(0.062, 0.067, 0.078, 1.0),
        metallic=0.08,
        roughness=0.44,
        specular=0.50,
        coat_weight=0.15,
        coat_roughness=0.25,
    )
    mat_bezel = make_material(
        "DisplayGlassBezel",
        base_color=(0.018, 0.020, 0.024, 1.0),
        metallic=0.0,
        roughness=0.14,
        specular=0.45,
        coat_weight=0.35,
        coat_roughness=0.08,
    )
    mat_screen = make_material(
        "DisplayGlassScreen",
        base_color=(0.032, 0.038, 0.050, 1.0),
        metallic=0.02,
        roughness=0.09,
        specular=0.55,
        coat_weight=0.55,
        coat_roughness=0.05,
    )
    mat_camera_island = make_material(
        "CameraIslandSlate",
        base_color=(0.072, 0.078, 0.090, 1.0),
        metallic=0.65,
        roughness=0.32,
        specular=0.55,
    )
    mat_lens_ring = make_material(
        "LensGunmetalRing",
        base_color=(0.130, 0.136, 0.148, 1.0),
        metallic=0.88,
        roughness=0.24,
        specular=0.65,
    )
    mat_lens_glass = make_material(
        "LensCoatedOptic",
        base_color=(0.042, 0.052, 0.082, 1.0),
        metallic=0.10,
        roughness=0.03,
        specular=0.80,
        coat_weight=1.0,
        coat_roughness=0.02,
    )
    mat_flash = make_material(
        "WarmLedFlash",
        base_color=(0.76, 0.64, 0.44, 1.0),
        metallic=0.0,
        roughness=0.18,
        specular=0.60,
        coat_weight=0.60,
        coat_roughness=0.05,
    )
    mat_port_recess = make_material(
        "PortDarkRecess",
        base_color=(0.032, 0.034, 0.038, 1.0),
        metallic=0.20,
        roughness=0.65,
        specular=0.30,
    )

    parts: list[bpy.types.Object] = []

    # 1. Main unibody frame (Z from 0.0014 to 0.0014 + PHONE_THICKNESS; camera bump sits at Z=0)
    bump_protrusion = 0.0014
    frame_z0 = bump_protrusion
    frame = create_rounded_slab(
        "Frame_Body",
        width=PHONE_WIDTH,
        length=PHONE_LENGTH,
        thickness=PHONE_THICKNESS,
        radius=CORNER_RADIUS,
        bevel_width=0.0016,
        bevel_segments=3,
        corner_segments=8,
        material=mat_frame,
    )
    frame.location.z = frame_z0
    parts.append(frame)

    # 2. Matte slate-charcoal back glass panel (inset cleanly on bottom of frame)
    back_panel = create_rounded_slab(
        "Back_MattePanel",
        width=PHONE_WIDTH - 0.0060,
        length=PHONE_LENGTH - 0.0060,
        thickness=0.0008,
        radius=CORNER_RADIUS - 0.0026,
        bevel_width=0.00025,
        bevel_segments=1,
        corner_segments=8,
        material=mat_back_glass,
    )
    back_panel.location.z = frame_z0 - 0.00025
    parts.append(back_panel)

    # 3. Front display glass bezel (inset inside chamfered metal rim so frame lip is visible)
    bezel = create_rounded_slab(
        "Front_DisplayBezel",
        width=PHONE_WIDTH - 0.0068,
        length=PHONE_LENGTH - 0.0068,
        thickness=0.0008,
        radius=CORNER_RADIUS - 0.0028,
        bevel_width=0.00025,
        bevel_segments=2,
        corner_segments=8,
        material=mat_bezel,
    )
    bezel.location.z = frame_z0 + PHONE_THICKNESS - 0.0001
    parts.append(bezel)

    # 4. Active OLED glass screen surface (distinct inset inside bezel)
    screen = create_rounded_slab(
        "Front_DisplayScreen",
        width=PHONE_WIDTH - 0.0144,
        length=PHONE_LENGTH - 0.0168,
        thickness=0.00035,
        radius=CORNER_RADIUS - 0.0052,
        bevel_width=0.00010,
        bevel_segments=1,
        corner_segments=8,
        material=mat_screen,
    )
    screen.location.z = frame_z0 + PHONE_THICKNESS + 0.00048
    parts.append(screen)

    # 5. Subtle front earpiece slit + front camera lens on top bezel
    earpiece = create_rounded_slab(
        "Front_EarpieceSlit",
        width=0.015,
        length=0.0016,
        thickness=0.00035,
        radius=0.0007,
        bevel_width=0.00008,
        bevel_segments=1,
        corner_segments=4,
        material=mat_port_recess,
    )
    earpiece.location = (0.0, PHONE_LENGTH * 0.5 - 0.0052, frame_z0 + PHONE_THICKNESS + 0.00060)
    parts.append(earpiece)

    front_cam = create_cylinder(
        "Front_CameraLens",
        radius=0.0020,
        depth=0.00035,
        segments=18,
        material=mat_lens_glass,
    )
    front_cam.location = (0.0, PHONE_LENGTH * 0.5 - 0.0125, frame_z0 + PHONE_THICKNESS + 0.00078)
    parts.append(front_cam)

    # 6. Rear dual-lens camera bump (upper-left rear corner, protruding down to Z = 0.0)
    island_w = 0.032
    island_l = 0.044
    island_x = -PHONE_WIDTH * 0.5 + 0.023
    island_y = PHONE_LENGTH * 0.5 - 0.029
    island_h = 0.0016
    island = create_rounded_slab(
        "Rear_CameraIsland",
        width=island_w,
        length=island_l,
        thickness=island_h,
        radius=0.0085,
        bevel_width=0.00045,
        bevel_segments=2,
        corner_segments=6,
        material=mat_camera_island,
    )
    island.location = (island_x, island_y, frame_z0 - island_h + 0.0003)
    parts.append(island)

    # Two rear camera lenses (stacked vertically inside the island)
    lens_positions = [
        (island_x - 0.0045, island_y + 0.0105),
        (island_x - 0.0045, island_y - 0.0105),
    ]
    for idx, (lx, ly) in enumerate(lens_positions):
        ring = create_ring(
            f"Rear_LensRing_{idx}",
            outer_r=0.0076,
            inner_r=0.0056,
            depth=0.0009,
            segments=26,
            material=mat_lens_ring,
        )
        ring.location = (lx, ly, frame_z0 - island_h + 0.0001)
        parts.append(ring)

        optic = create_cylinder(
            f"Rear_LensOptic_{idx}",
            radius=0.0057,
            depth=0.0005,
            segments=24,
            material=mat_lens_glass,
        )
        optic.location = (lx, ly, frame_z0 - island_h + 0.00025)
        parts.append(optic)

    # Warm LED flash & tiny rear mic beside the dual lenses
    flash = create_cylinder(
        "Rear_Flash",
        radius=0.0024,
        depth=0.0003,
        segments=18,
        material=mat_flash,
    )
    flash.location = (island_x + 0.0085, island_y + 0.006, frame_z0 - island_h + 0.00025)
    parts.append(flash)

    rear_mic = create_cylinder(
        "Rear_MicHole",
        radius=0.0009,
        depth=0.0003,
        segments=12,
        material=mat_port_recess,
    )
    rear_mic.location = (island_x + 0.0085, island_y - 0.006, frame_z0 - island_h + 0.00025)
    parts.append(rear_mic)

    # 7. Side hardware buttons (power on +X, volume up/down on -X)
    btn_z = frame_z0 + PHONE_THICKNESS * 0.5
    power_btn = create_rounded_slab(
        "Side_PowerButton",
        width=0.0018,
        length=0.017,
        thickness=0.0026,
        radius=0.0008,
        bevel_width=0.00025,
        bevel_segments=1,
        corner_segments=4,
        material=mat_frame,
    )
    power_btn.location = (PHONE_WIDTH * 0.5 + 0.0002, 0.016, btn_z - 0.0013)
    parts.append(power_btn)

    for idx, vy in enumerate((0.028, 0.008)):
        vol_btn = create_rounded_slab(
            f"Side_VolumeButton_{idx}",
            width=0.0018,
            length=0.014,
            thickness=0.0026,
            radius=0.0008,
            bevel_width=0.00025,
            bevel_segments=1,
            corner_segments=4,
            material=mat_frame,
        )
        vol_btn.location = (-PHONE_WIDTH * 0.5 - 0.0002, vy, btn_z - 0.0013)
        parts.append(vol_btn)

    # 8. Subtle side antenna bands (4 strips near corners)
    for idx, (ax, ay) in enumerate(
        [
            (-PHONE_WIDTH * 0.5 + 0.0001, PHONE_LENGTH * 0.5 - 0.019),
            (PHONE_WIDTH * 0.5 - 0.0001, PHONE_LENGTH * 0.5 - 0.019),
            (-PHONE_WIDTH * 0.5 + 0.0001, -PHONE_LENGTH * 0.5 + 0.019),
            (PHONE_WIDTH * 0.5 - 0.0001, -PHONE_LENGTH * 0.5 + 0.019),
        ]
    ):
        band = create_rounded_slab(
            f"Side_AntennaBand_{idx}",
            width=0.0008,
            length=0.0018,
            thickness=0.0044,
            radius=0.0002,
            material=mat_antenna,
        )
        band.location = (ax, ay, btn_z - 0.0022)
        parts.append(band)

    # 9. Bottom USB-C port & speaker slots on -Y edge
    usbc_rim = create_rounded_slab(
        "Bottom_USBC_Rim",
        width=0.0096,
        length=0.0008,
        thickness=0.0034,
        radius=0.0003,
        material=mat_lens_ring,
    )
    usbc_rim.location = (0.0, -PHONE_LENGTH * 0.5 + 0.0001, btn_z - 0.0017)
    parts.append(usbc_rim)

    usbc_hole = create_rounded_slab(
        "Bottom_USBC_Recess",
        width=0.0080,
        length=0.0010,
        thickness=0.0022,
        radius=0.0003,
        material=mat_port_recess,
    )
    usbc_hole.location = (0.0, -PHONE_LENGTH * 0.5, btn_z - 0.0011)
    parts.append(usbc_hole)

    for idx, sx in enumerate((-0.022, 0.022)):
        spk = create_rounded_slab(
            f"Bottom_SpeakerSlot_{idx}",
            width=0.011,
            length=0.0008,
            thickness=0.0018,
            radius=0.0003,
            material=mat_port_recess,
        )
        spk.location = (sx, -PHONE_LENGTH * 0.5, btn_z - 0.0009)
        parts.append(spk)

    # Flush location edits into matrix_world before applying yaw rotation
    bpy.context.view_layer.update()

    # Apply slight resting angle (yaw around Z), then normalize pivot: centered X/Y, min Z = 0
    rot_mat = Matrix.Rotation(YAW_RAD, 4, "Z")
    for obj in parts:
        obj.matrix_world = rot_mat @ obj.matrix_world

    bpy.context.view_layer.update()

    # Compute exact world-space bounding box across all mesh vertices
    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in parts:
        for v in obj.data.vertices:
            wv = obj.matrix_world @ v.co
            min_v.x = min(min_v.x, wv.x)
            min_v.y = min(min_v.y, wv.y)
            min_v.z = min(min_v.z, wv.z)
            max_v.x = max(max_v.x, wv.x)
            max_v.y = max(max_v.y, wv.y)
            max_v.z = max(max_v.z, wv.z)

    center_x = 0.5 * (min_v.x + max_v.x)
    center_y = 0.5 * (min_v.y + max_v.y)
    offset = Vector((-center_x, -center_y, -min_v.z))

    # Bake transforms into mesh data so every exported node has clean identity/baked coordinates
    for obj in parts:
        world_with_offset = Matrix.Translation(offset) @ obj.matrix_world
        obj.data.transform(world_with_offset)
        obj.matrix_world = Matrix.Identity(4)

    # Apply WeightedNormal modifiers cleanly before export
    bpy.ops.object.select_all(action="DESELECT")
    for obj in parts:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.convert(target="MESH")
        obj.select_set(False)

    return parts


def count_triangles(objs: list[bpy.types.Object]) -> int:
    total = 0
    for obj in objs:
        if obj.type != "MESH":
            continue
        mesh = obj.data
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
    return total


def export_glb(objs: list[bpy.types.Object], path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def render_preview(objs: list[bpy.types.Object], path: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = path

    # Warm cozy tabletop world background (dim ambient so glass doesn't wash out)
    world = bpy.data.worlds.new("WarmCozyWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.055, 0.045, 0.036, 1.0)
        bg.inputs["Strength"].default_value = 0.45

    # Warm oak/linen tabletop plane for grounding shadow (created AFTER glb export)
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, -0.0001))
    table = bpy.context.active_object
    table.name = "Preview_Tabletop"
    table_mat = make_material(
        "WarmTabletop",
        base_color=(0.34, 0.25, 0.18, 1.0),
        metallic=0.0,
        roughness=0.72,
        specular=0.35,
    )
    table.data.materials.append(table_mat)

    # Warm 2700K key lamp positioned for a soft diagonal warm highlight on the glass & frame
    key_data = bpy.data.lights.new(name="WarmLampKey", type="AREA")
    key_data.energy = 8.5
    key_data.color = (1.0, 0.74, 0.46)  # ~2700K warm glow
    key_data.size = 0.09
    key_obj = bpy.data.objects.new(name="WarmLampKey", object_data=key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (-0.26, 0.08, 0.22)
    direction = Vector((0.0, 0.0, 0.006)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft warm-neutral fill light from front-right
    fill_data = bpy.data.lights.new(name="SoftFill", type="AREA")
    fill_data.energy = 4.0
    fill_data.color = (0.95, 0.88, 0.80)
    fill_data.size = 0.30
    fill_obj = bpy.data.objects.new(name="SoftFill", object_data=fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (0.28, -0.22, 0.18)
    direction = Vector((0.0, 0.0, 0.006)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Subtle warm rim light to catch the rounded slate-charcoal frame
    rim_data = bpy.data.lights.new(name="RimLight", type="AREA")
    rim_data.energy = 4.5
    rim_data.color = (1.0, 0.80, 0.58)
    rim_data.size = 0.15
    rim_obj = bpy.data.objects.new(name="RimLight", object_data=rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (0.14, 0.24, 0.12)
    direction = Vector((0.0, 0.0, 0.006)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # 3/4 tabletop camera framing the smartphone clearly
    cam_data = bpy.data.cameras.new(name="PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new(name="PreviewCamera", object_data=cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.16, -0.19, 0.17)
    direction = Vector((0.0, 0.0, 0.004)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    scene.view_settings.view_transform = "AgX"
    bpy.ops.render.render(write_still=True)


def verify_glb(path: str) -> tuple[bool, str]:
    if not os.path.isfile(path):
        return False, "GLB file missing"
    size = os.path.getsize(path)
    if size < 1024:
        return False, f"GLB too small ({size} bytes)"
    with open(path, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    if magic != b"glTF" or version != 2 or length != size:
        return False, f"Invalid glTF header: magic={magic!r}, version={version}, length={length}, size={size}"
    return True, f"Valid glTF 2.0 binary ({size} bytes)"


def main() -> None:
    clear_scene()
    parts = build_smartphone()
    tris = count_triangles(parts)
    export_glb(parts, OUTPUT_GLB)
    ok, msg = verify_glb(OUTPUT_GLB)
    render_preview(parts, OUTPUT_PREVIEW)
    print(f"[smartphone_3d] tris={tris} | {msg} | preview={OUTPUT_PREVIEW}")
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
