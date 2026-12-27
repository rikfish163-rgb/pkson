#!/usr/bin/env python3
"""Deterministic Blender 4.5.18 LTS script for Wave 3 Prop: home_slippers_3d.

Pair of cozy knitted oatmeal-cream indoor cotton slippers resting naturally
side-by-side.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/home_slippers_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/home_slippers_3d_preview.png

Usage:
  blender --background --python tools/v10/blender/build_home_slippers_3d.py
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector

REPO_ROOT = Path("/home/dianrobot/pkson")
GLB_OUT = REPO_ROOT / "game/assets/models/v10/home_slippers_3d.glb"
PREVIEW_OUT = REPO_ROOT / "build/v10/glb_previews/home_slippers_3d_preview.png"

TARGET_MAX_DIM_M = 0.25  # Cozy ~25 cm slipper pair (within 0.16–0.38 m)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True
    obj.data.update()


def make_fabric_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.88,
    sheen_weight: float = 0.45,
    noise_scale: float = 80.0,
    bump_strength: float = 0.22,
    wave_scale: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (450, 0)

    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (120, 0)
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen_weight
        if "Sheen Roughness" in bsdf.inputs:
            bsdf.inputs["Sheen Roughness"].default_value = 0.65

    if bump_strength > 0.0:
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        tex_coord.location = (-560, -120)

        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.location = (-340, -160)
        noise.inputs["Scale"].default_value = noise_scale
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.7

        bump = nt.nodes.new("ShaderNodeBump")
        bump.location = (-100, -120)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.0018

        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

        if wave_scale > 0.0:
            wave = nt.nodes.new("ShaderNodeTexWave")
            wave.location = (-340, 20)
            wave.wave_type = "BANDS"
            wave.bands_direction = "Y"
            wave.wave_profile = "SIN"
            wave.inputs["Scale"].default_value = wave_scale
            wave.inputs["Distortion"].default_value = 1.6
            wave.inputs["Detail"].default_value = 2.0

            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "FLOAT"
            mix.location = (-180, -60)
            mix.inputs["Factor"].default_value = 0.45

            nt.links.new(tex_coord.outputs["Object"], wave.inputs["Vector"])
            nt.links.new(wave.outputs["Fac"], mix.inputs["A"])
            nt.links.new(noise.outputs["Fac"], mix.inputs["B"])
            nt.links.new(mix.outputs["Result"], bump.inputs["Height"])
        else:
            nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])

        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def foot_outline(t: float, mirror_x: float) -> tuple[float, float]:
    """Return (center_x, half_width) along normalized foot length t in [0, 1] (0=heel, 1=toe)."""
    arch_curve = mirror_x * 0.005 * math.sin(math.pi * t)
    if t < 0.22:
        # Broad rounded U-shaped heel
        u = t / 0.22  # 0..1
        hw = 0.032 * math.sqrt(max(0.05, 1.0 - (1.0 - u) ** 2))
    elif t < 0.55:
        # Midfoot slight waist to forefoot
        u = (t - 0.22) / 0.33
        hw = 0.032 + 0.011 * (u ** 1.1)
    elif t < 0.82:
        # Forefoot ball
        u = (t - 0.55) / 0.27
        hw = 0.043 + 0.002 * math.sin(u * math.pi)
    else:
        # Broad rounded toe cap
        u = (t - 0.82) / 0.18
        hw = 0.043 * math.sqrt(max(0.04, 1.0 - u ** 2))
    return arch_curve, max(0.008, hw)


def build_single_slipper(
    prefix: str,
    mirror_x: float,
    location: Vector,
    rot_z_deg: float,
    mat_sole: bpy.types.Material,
    mat_insole: bpy.types.Material,
    mat_upper: bpy.types.Material,
    mat_collar: bpy.types.Material,
    mat_tag: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Build one complete cozy knitted slipper with sole, insole, knitted vamp, rolled collar & heel tag."""
    objs: list[bpy.types.Object] = []
    length = 0.245
    sole_h = 0.017

    # Parent empty for clean placement
    pivot = bpy.data.objects.new(f"{prefix}_Pivot", None)
    bpy.context.collection.objects.link(pivot)
    pivot.location = location
    pivot.rotation_euler = Euler((0.0, 0.0, math.radians(rot_z_deg)), "XYZ")

    # 1. Cushioned Sole
    bm_sole = bmesh.new()
    segs = 32
    sole_layers: list[list[bmesh.types.BMVert]] = []
    for layer_idx, (z_val, scale_w) in enumerate(
        [
            (0.0, 0.90),
            (0.004, 1.00),
            (0.012, 1.02),
            (sole_h, 0.98),
        ]
    ):
        ring_verts = []
        for s in range(segs):
            ang = (s / segs) * 2.0 * math.pi
            t = 0.5 - 0.495 * math.cos(ang)
            side = 1.0 if math.sin(ang) >= 0 else -1.0
            # At heel/toe tips, sin(ang) smoothly tapers to 0, while foot_outline already has sqrt rounded cap
            # Use pure sign * abs(sin)^0.35 or just evaluate x directly at t with side=sign?
            # Better: t = 0.5 - 0.5*cos(ang), and scale_x = sin(ang) / sqrt(1 - cos^2(ang)) = +-1!
            # Wait: at ang=0, t=0, hw from sqrt(0.05) gives rounded cap; using sgn * (abs(sin(ang))**0.15) keeps it broad!
            cx, hw = foot_outline(t, mirror_x)
            y = (t - 0.5) * length
            x = cx + math.sin(ang) * hw * scale_w / max(0.25, abs(math.sin(ang)) ** 0.72 if abs(math.sin(ang)) > 1e-4 else 1.0)
            toe_lift = 0.004 * max(0.0, (t - 0.78) / 0.22) ** 1.6
            ring_verts.append(bm_sole.verts.new(Vector((x, y, z_val + toe_lift))))
        sole_layers.append(ring_verts)

    for l in range(len(sole_layers) - 1):
        for s in range(segs):
            ns = (s + 1) % segs
            bm_sole.faces.new((sole_layers[l][s], sole_layers[l][ns], sole_layers[l + 1][ns], sole_layers[l + 1][s]))

    # Cap bottom & top
    bm_sole.faces.new(list(reversed(sole_layers[0])))
    bm_sole.faces.new(sole_layers[-1])
    bmesh.ops.recalc_face_normals(bm_sole, faces=bm_sole.faces)

    sole_mesh = bpy.data.meshes.new(f"{prefix}_Sole_Mesh")
    bm_sole.to_mesh(sole_mesh)
    bm_sole.free()
    sole_obj = bpy.data.objects.new(f"{prefix}_Sole", sole_mesh)
    bpy.context.collection.objects.link(sole_obj)
    sole_obj.parent = pivot
    sole_obj.data.materials.append(mat_sole)
    set_smooth(sole_obj)
    objs.append(sole_obj)

    # 2. Soft Quilted Insole Pad
    bm_in = bmesh.new()
    in_layers: list[list[bmesh.types.BMVert]] = []
    for z_val, scale_w in [(sole_h - 0.002, 0.92), (sole_h + 0.0045, 0.89)]:
        ring_verts = []
        for s in range(segs):
            ang = (s / segs) * 2.0 * math.pi
            t = 0.5 - 0.47 * math.cos(ang)
            cx, hw = foot_outline(t, mirror_x)
            y = (t - 0.5) * length
            x = cx + math.sin(ang) * hw * scale_w / max(0.25, abs(math.sin(ang)) ** 0.72 if abs(math.sin(ang)) > 1e-4 else 1.0)
            toe_lift = 0.004 * max(0.0, (t - 0.78) / 0.22) ** 1.6
            ring_verts.append(bm_in.verts.new(Vector((x, y, z_val + toe_lift))))
        in_layers.append(ring_verts)

    for s in range(segs):
        ns = (s + 1) % segs
        bm_in.faces.new((in_layers[0][s], in_layers[0][ns], in_layers[1][ns], in_layers[1][s]))
    bm_in.faces.new(in_layers[1])
    bmesh.ops.recalc_face_normals(bm_in, faces=bm_in.faces)

    in_mesh = bpy.data.meshes.new(f"{prefix}_Insole_Mesh")
    bm_in.to_mesh(in_mesh)
    bm_in.free()
    in_obj = bpy.data.objects.new(f"{prefix}_Insole", in_mesh)
    bpy.context.collection.objects.link(in_obj)
    in_obj.parent = pivot
    in_obj.data.materials.append(mat_insole)
    set_smooth(in_obj)
    objs.append(in_obj)

    # 3. Cozy Knitted Upper Vamp (covers t from 0.42 to 0.99)
    bm_up = bmesh.new()
    u_steps = 16  # along foot length (opening -> toe)
    v_steps = 14  # arch over foot (left sole -> dome -> right sole)
    up_grid: list[list[bmesh.types.BMVert]] = []

    for ui in range(u_steps + 1):
        fu = ui / u_steps
        t = 0.42 + fu * 0.56  # 0.42 (collar opening) -> 0.98 (toe tip)
        cx, hw = foot_outline(t, mirror_x)
        y_base = (t - 0.5) * length
        toe_lift = 0.004 * max(0.0, (t - 0.78) / 0.22) ** 1.6

        # Arch height peaks around t=0.55 and tapers smoothly to toe
        arch_h = 0.052 * math.sin(math.pi * (0.18 + 0.82 * (1.0 - fu)))
        arch_h = max(0.012, arch_h)
        # Subtle knitted rib waves along the vamp
        rib = 0.0012 * math.sin(fu * math.pi * 10.0)

        row_verts = []
        for vi in range(v_steps + 1):
            theta = (vi / v_steps) * math.pi  # 0 (right edge) -> pi (left edge)
            x = cx + math.cos(theta) * hw * 1.01
            z = sole_h + toe_lift + math.sin(theta) * (arch_h + rib * math.sin(theta))
            # Curve opening slightly backward on top
            y = y_base - 0.012 * (1.0 - fu) * math.sin(theta)
            row_verts.append(bm_up.verts.new(Vector((x, y, z))))
        up_grid.append(row_verts)

    for ui in range(u_steps):
        for vi in range(v_steps):
            bm_up.faces.new(
                (up_grid[ui][vi], up_grid[ui][vi + 1], up_grid[ui + 1][vi + 1], up_grid[ui + 1][vi])
            )

    # Close front toe cap cleanly to sole
    toe_row = up_grid[-1]
    cx_t, _ = foot_outline(0.985, mirror_x)
    toe_tip = bm_up.verts.new(Vector((cx_t, 0.49 * length, sole_h + 0.005)))
    for vi in range(v_steps):
        bm_up.faces.new((toe_row[vi], toe_row[vi + 1], toe_tip))

    bmesh.ops.recalc_face_normals(bm_up, faces=bm_up.faces)
    up_mesh = bpy.data.meshes.new(f"{prefix}_Upper_Mesh")
    bm_up.to_mesh(up_mesh)
    bm_up.free()

    up_obj = bpy.data.objects.new(f"{prefix}_Upper", up_mesh)
    bpy.context.collection.objects.link(up_obj)
    up_obj.parent = pivot
    up_obj.data.materials.append(mat_upper)

    solid = up_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0055
    solid.offset = -1.0
    bpy.context.view_layer.objects.active = up_obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
    set_smooth(up_obj)
    objs.append(up_obj)

    # 4. Rolled Knitted Collar Cuff around the opening (t = 0.42)
    bm_col = bmesh.new()
    col_segs = 14
    tube_segs = 8
    col_rings: list[list[bmesh.types.BMVert]] = []
    t_open = 0.42
    cx_o, hw_o = foot_outline(t_open, mirror_x)
    y_open = (t_open - 0.5) * length
    arch_o = 0.052 * math.sin(math.pi * 0.99)

    for ci in range(col_segs + 1):
        theta = (ci / col_segs) * math.pi
        center_pt = Vector((
            cx_o + math.cos(theta) * hw_o * 1.00,
            y_open - 0.012 * math.sin(theta),
            sole_h + math.sin(theta) * arch_o,
        ))
        tangent_dir = Vector((-math.sin(theta) * hw_o, -0.012 * math.cos(theta), math.cos(theta) * arch_o)).normalized()
        up_dir = Vector((0.0, 1.0, 0.0))
        binorm = tangent_dir.cross(up_dir).normalized()
        norm = binorm.cross(tangent_dir).normalized()

        # Taper tube radius softly at the two ends so it tucks cleanly into the sole
        end_taper = math.sin(theta) ** 0.35
        r_tube = 0.0062 * max(0.35, end_taper)
        t_ring = []
        for ti in range(tube_segs):
            phi = (ti / tube_segs) * 2.0 * math.pi
            pt = center_pt + (norm * math.cos(phi) + binorm * math.sin(phi)) * r_tube
            t_ring.append(bm_col.verts.new(pt))
        col_rings.append(t_ring)

    for ci in range(col_segs):
        for ti in range(tube_segs):
            nti = (ti + 1) % tube_segs
            bm_col.faces.new((col_rings[ci][ti], col_rings[ci][nti], col_rings[ci + 1][nti], col_rings[ci + 1][ti]))

    bmesh.ops.recalc_face_normals(bm_col, faces=bm_col.faces)
    col_mesh = bpy.data.meshes.new(f"{prefix}_Collar_Mesh")
    bm_col.to_mesh(col_mesh)
    bm_col.free()

    col_obj = bpy.data.objects.new(f"{prefix}_Collar", col_mesh)
    bpy.context.collection.objects.link(col_obj)
    col_obj.parent = pivot
    col_obj.data.materials.append(mat_collar)
    set_smooth(col_obj)
    objs.append(col_obj)

    # 5. Small Woven Terracotta Heel Tag (no text)
    bm_tag = bmesh.new()
    bmesh.ops.create_cube(bm_tag, size=1.0)
    for v in bm_tag.verts:
        v.co.x *= 0.024
        v.co.y *= 0.015
        v.co.z *= 0.0018
    bmesh.ops.bevel(bm_tag, geom=list(bm_tag.edges), offset=0.0006, segments=2, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm_tag, faces=bm_tag.faces)
    tag_mesh = bpy.data.meshes.new(f"{prefix}_HeelTag_Mesh")
    bm_tag.to_mesh(tag_mesh)
    bm_tag.free()

    tag_obj = bpy.data.objects.new(f"{prefix}_HeelTag", tag_mesh)
    bpy.context.collection.objects.link(tag_obj)
    tag_obj.parent = pivot
    cx_h, _ = foot_outline(0.18, mirror_x)
    tag_obj.location = Vector((cx_h, (0.18 - 0.5) * length, sole_h + 0.0046))
    tag_obj.data.materials.append(mat_tag)
    set_smooth(tag_obj)
    objs.append(tag_obj)

    return objs


def normalize_and_center(max_dim_m: float) -> tuple[Vector, Vector, int]:
    """Scale uniformly so max(X, Y) == max_dim_m, center X/Y at 0, and rest base at Z=0."""
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    depsgraph = bpy.context.evaluated_depsgraph_get()

    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        for corner in eval_obj.bound_box:
            w = eval_obj.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    size = max_co - min_co
    cur_max = max(size.x, size.y)
    scale = max_dim_m / cur_max if cur_max > 1e-6 else 1.0
    center_base = Vector(((min_co.x + max_co.x) * 0.5, (min_co.y + max_co.y) * 0.5, min_co.z))

    # Clear parent keeping transform so transform_apply works cleanly on all meshes
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")

    # Remove empty pivots
    for obj in list(bpy.context.scene.objects):
        if obj.type == "EMPTY":
            bpy.data.objects.remove(obj, do_unlink=True)

    for obj in meshes:
        obj.location = (obj.location - center_base) * scale
        obj.scale = obj.scale * scale

    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    total_tris = 0
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        eval_mesh = eval_obj.to_mesh()
        eval_mesh.calc_loop_triangles()
        total_tris += len(eval_mesh.loop_triangles)
        eval_obj.to_mesh_clear()
        for corner in eval_obj.bound_box:
            w = eval_obj.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    return min_co, max_co, total_tris


def export_glb(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def render_warm_preview(path: Path, max_co: Vector) -> None:
    scene = bpy.context.scene
    available_engines = {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items}
    if "BLENDER_EEVEE_NEXT" in available_engines:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    elif "BLENDER_EEVEE" in available_engines:
        scene.render.engine = "BLENDER_EEVEE"
    else:
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 32

    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(path)

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.11, 0.09, 1.0)
        bg.inputs["Strength"].default_value = 0.75

    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, -0.0002))
    stage = bpy.context.active_object
    mat_stage = make_fabric_material(
        "Studio_WarmFloor",
        base_color=(0.24, 0.18, 0.14, 1.0),
        roughness=0.76,
        sheen_weight=0.0,
        bump_strength=0.0,
    )
    stage.data.materials.append(mat_stage)

    key_data = bpy.data.lights.new("WarmKey2700K", type="AREA")
    key_data.energy = 16.0
    key_data.color = (1.0, 0.77, 0.54)
    key_data.size = 0.50
    key_obj = bpy.data.objects.new("WarmKey2700K", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.36, 0.34, 0.48)
    key_obj.rotation_euler = (Vector((0.0, 0.0, 0.025)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new("WarmFill", type="AREA")
    fill_data.energy = 6.5
    fill_data.color = (1.0, 0.87, 0.73)
    fill_data.size = 0.70
    fill_obj = bpy.data.objects.new("WarmFill", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.38, 0.28, 0.30)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, 0.025)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new("WarmRim", type="AREA")
    rim_data.energy = 8.0
    rim_data.color = (1.0, 0.82, 0.62)
    rim_data.size = 0.40
    rim_obj = bpy.data.objects.new("WarmRim", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.18, -0.42, 0.34)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, 0.025)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 48.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.28, -0.34, 0.24)
    target = Vector((0.0, 0.0, max_co.z * 0.42))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    clear_scene()

    mat_sole = make_fabric_material(
        "Mat_Slipper_Sole",
        base_color=(0.24, 0.16, 0.10, 1.0),
        roughness=0.80,
        sheen_weight=0.1,
        noise_scale=110.0,
        bump_strength=0.16,
    )
    mat_insole = make_fabric_material(
        "Mat_Slipper_Insole",
        base_color=(0.76, 0.68, 0.54, 1.0),
        roughness=0.90,
        sheen_weight=0.4,
        noise_scale=130.0,
        bump_strength=0.18,
    )
    mat_upper = make_fabric_material(
        "Mat_Slipper_KnitOatmeal",
        base_color=(0.82, 0.74, 0.61, 1.0),
        roughness=0.92,
        sheen_weight=0.60,
        noise_scale=160.0,
        bump_strength=0.28,
        wave_scale=52.0,
    )
    mat_collar = make_fabric_material(
        "Mat_Slipper_KnitCollar",
        base_color=(0.77, 0.69, 0.56, 1.0),
        roughness=0.92,
        sheen_weight=0.55,
        noise_scale=150.0,
        bump_strength=0.26,
        wave_scale=64.0,
    )
    mat_tag = make_fabric_material(
        "Mat_Slipper_HeelTag",
        base_color=(0.46, 0.17, 0.09, 1.0),
        roughness=0.68,
        sheen_weight=0.2,
        bump_strength=0.08,
    )

    # Left & right slippers resting naturally side-by-side
    build_single_slipper(
        "Slipper_L",
        mirror_x=-1.0,
        location=Vector((-0.058, -0.008, 0.0)),
        rot_z_deg=5.0,
        mat_sole=mat_sole,
        mat_insole=mat_insole,
        mat_upper=mat_upper,
        mat_collar=mat_collar,
        mat_tag=mat_tag,
    )
    build_single_slipper(
        "Slipper_R",
        mirror_x=1.0,
        location=Vector((0.058, 0.010, 0.0)),
        rot_z_deg=-8.0,
        mat_sole=mat_sole,
        mat_insole=mat_insole,
        mat_upper=mat_upper,
        mat_collar=mat_collar,
        mat_tag=mat_tag,
    )

    min_co, max_co, total_tris = normalize_and_center(TARGET_MAX_DIM_M)
    export_glb(GLB_OUT)
    render_warm_preview(PREVIEW_OUT, max_co)

    glb_bytes = GLB_OUT.read_bytes()
    magic, version, length = struct.unpack("<4sII", glb_bytes[:12])
    size_vec = max_co - min_co
    print(
        f"GLB_OK path={GLB_OUT} bytes={len(glb_bytes)} magic={magic!r} v={version} "
        f"tris={total_tris} aabb_m=({size_vec.x:.3f}, {size_vec.y:.3f}, {size_vec.z:.3f}) "
        f"min_z={min_co.z:.5f}"
    )


if __name__ == "__main__":
    main()
