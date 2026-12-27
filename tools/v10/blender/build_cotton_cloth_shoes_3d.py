#!/usr/bin/env python3
"""Deterministic Blender 4.5.18 LTS script for Wave 4 Prop: cotton_cloth_shoes_3d.

Pair of handmade dark-navy & cream canvas Beijing cloth shoes (千层底布鞋)
resting naturally side-by-side.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/cotton_cloth_shoes_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/cotton_cloth_shoes_3d_preview.png

Usage:
  blender --background --python tools/v10/blender/build_cotton_cloth_shoes_3d.py
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Vector

REPO_ROOT = Path("/home/dianrobot/pkson")
GLB_OUT = REPO_ROOT / "game/assets/models/v10/cotton_cloth_shoes_3d.glb"
PREVIEW_OUT = REPO_ROOT / "build/v10/glb_previews/cotton_cloth_shoes_3d_preview.png"

TARGET_MAX_DIM_M = 0.25  # ~25 cm tabletop/entryway shoe pair


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True
    obj.data.update()


def make_canvas_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.88,
    sheen_weight: float = 0.35,
    noise_scale: float = 140.0,
    bump_strength: float = 0.20,
    wave_scale: float = 0.0,
    wave_dir: str = "Z",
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
        noise.inputs["Roughness"].default_value = 0.72

        bump = nt.nodes.new("ShaderNodeBump")
        bump.location = (-100, -120)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.0015

        nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

        if wave_scale > 0.0:
            wave = nt.nodes.new("ShaderNodeTexWave")
            wave.location = (-340, 20)
            wave.wave_type = "BANDS"
            wave.bands_direction = wave_dir
            wave.wave_profile = "SIN"
            wave.inputs["Scale"].default_value = wave_scale
            wave.inputs["Distortion"].default_value = 0.8
            wave.inputs["Detail"].default_value = 2.0

            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "FLOAT"
            mix.location = (-180, -60)
            mix.inputs["Factor"].default_value = 0.40

            nt.links.new(tex_coord.outputs["Object"], wave.inputs["Vector"])
            nt.links.new(wave.outputs["Fac"], mix.inputs["A"])
            nt.links.new(noise.outputs["Fac"], mix.inputs["B"])
            nt.links.new(mix.outputs["Result"], bump.inputs["Height"])
        else:
            nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])

        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def shoe_outline(t: float, mirror_x: float) -> tuple[float, float]:
    """Return (center_x, half_width) along normalized foot length t in [0, 1] (0=heel, 1=toe)."""
    arch_curve = mirror_x * 0.0045 * math.sin(math.pi * t)
    if t < 0.22:
        u = t / 0.22
        hw = 0.031 * math.sqrt(max(0.05, 1.0 - (1.0 - u) ** 2))
    elif t < 0.52:
        u = (t - 0.22) / 0.30
        hw = 0.031 + 0.011 * (u ** 1.1)
    elif t < 0.80:
        u = (t - 0.52) / 0.28
        hw = 0.042 + 0.002 * math.sin(u * math.pi)
    else:
        u = (t - 0.80) / 0.20
        hw = 0.042 * math.sqrt(max(0.04, 1.0 - u ** 2))
    return arch_curve, max(0.007, hw)


def perimeter_xy(ang: float, length: float, mirror_x: float, scale_w: float = 1.0, t_span: float = 0.495) -> tuple[float, float, float]:
    """Compute smooth rounded (x, y, t) on shoe perimeter for angle ang in [0, 2*pi]."""
    t = 0.5 - t_span * math.cos(ang)
    cx, hw = shoe_outline(t, mirror_x)
    y = (t - 0.5) * length
    s_ang = math.sin(ang)
    denom = max(0.25, abs(s_ang) ** 0.72) if abs(s_ang) > 1e-4 else 1.0
    x = cx + s_ang * hw * scale_w / denom
    return x, y, t


def build_single_cloth_shoe(
    prefix: str,
    mirror_x: float,
    location: Vector,
    rot_z_deg: float,
    mat_sole: bpy.types.Material,
    mat_tread: bpy.types.Material,
    mat_navy: bpy.types.Material,
    mat_piping: bpy.types.Material,
    mat_insole: bpy.types.Material,
    mat_tag: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Build one handmade Beijing cloth shoe (千层底布鞋)."""
    objs: list[bpy.types.Object] = []
    length = 0.242
    sole_h = 0.0145
    segs = 36

    pivot = bpy.data.objects.new(f"{prefix}_Pivot", None)
    bpy.context.collection.objects.link(pivot)
    pivot.location = location
    pivot.rotation_euler = Euler((0.0, 0.0, math.radians(rot_z_deg)), "XYZ")

    # 1. Cream Multi-layer Stitched Sole (千层底 sidewall)
    bm_sole = bmesh.new()
    sole_layers: list[list[bmesh.types.BMVert]] = []
    for z_val, sw in [(0.0025, 0.96), (0.0055, 1.01), (0.0105, 1.02), (sole_h, 0.99)]:
        ring = []
        for s in range(segs):
            ang = (s / segs) * 2.0 * math.pi
            x, y, t = perimeter_xy(ang, length, mirror_x, scale_w=sw)
            toe_lift = 0.0045 * max(0.0, (t - 0.78) / 0.22) ** 1.6
            ring.append(bm_sole.verts.new(Vector((x, y, z_val + toe_lift))))
        sole_layers.append(ring)

    for l in range(len(sole_layers) - 1):
        for s in range(segs):
            ns = (s + 1) % segs
            bm_sole.faces.new((sole_layers[l][s], sole_layers[l][ns], sole_layers[l + 1][ns], sole_layers[l + 1][s]))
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

    # 2. Thin Grounded Outsole Tread (bottom 2.5mm in warm hemp-tan)
    bm_tr = bmesh.new()
    tr_layers: list[list[bmesh.types.BMVert]] = []
    for z_val, sw in [(0.0, 0.91), (0.0028, 0.97)]:
        ring = []
        for s in range(segs):
            ang = (s / segs) * 2.0 * math.pi
            x, y, t = perimeter_xy(ang, length, mirror_x, scale_w=sw)
            toe_lift = 0.0045 * max(0.0, (t - 0.78) / 0.22) ** 1.6
            ring.append(bm_tr.verts.new(Vector((x, y, z_val + toe_lift))))
        tr_layers.append(ring)
    for s in range(segs):
        ns = (s + 1) % segs
        bm_tr.faces.new((tr_layers[0][s], tr_layers[0][ns], tr_layers[1][ns], tr_layers[1][s]))
    bm_tr.faces.new(list(reversed(tr_layers[0])))
    bm_tr.faces.new(tr_layers[1])
    bmesh.ops.recalc_face_normals(bm_tr, faces=bm_tr.faces)
    tr_mesh = bpy.data.meshes.new(f"{prefix}_Tread_Mesh")
    bm_tr.to_mesh(tr_mesh)
    bm_tr.free()
    tr_obj = bpy.data.objects.new(f"{prefix}_Tread", tr_mesh)
    bpy.context.collection.objects.link(tr_obj)
    tr_obj.parent = pivot
    tr_obj.data.materials.append(mat_tread)
    set_smooth(tr_obj)
    objs.append(tr_obj)

    # 3. Cream Cotton Insole Lining (visible through ankle opening)
    bm_in = bmesh.new()
    in_ring = []
    for s in range(segs):
        ang = (s / segs) * 2.0 * math.pi
        x, y, t = perimeter_xy(ang, length, mirror_x, scale_w=0.88, t_span=0.46)
        toe_lift = 0.0045 * max(0.0, (t - 0.78) / 0.22) ** 1.6
        in_ring.append(bm_in.verts.new(Vector((x, y, sole_h + 0.002 + toe_lift))))
    bm_in.faces.new(in_ring)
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

    # 4. Dark-Navy Canvas Upper (full wrap: heel counter + sidewalls + rounded toe box)
    bm_up = bmesh.new()
    h_levels = 8
    up_rings: list[list[bmesh.types.BMVert]] = []

    # Define collar opening curve in (x, y, z) as a function of angle ang around perimeter:
    # - Heel (ang ~ 0): collar rises to z = sole_h + 0.056, tucked slightly inward
    # - Midfoot sides (ang ~ pi/2, 3pi/2): dips softly to z = sole_h + 0.036
    # - Front instep (ang ~ pi): arches up to z = sole_h + 0.052 at t ~ 0.56 (leaving toe box closed!)
    collar_pts: list[Vector] = []
    for s in range(segs):
        ang = (s / segs) * 2.0 * math.pi
        # Base point on sole edge
        bx, by, bt = perimeter_xy(ang, length, mirror_x, scale_w=0.98)
        toe_lift = 0.0045 * max(0.0, (bt - 0.78) / 0.22) ** 1.6

        # Target top-collar point (oval opening over heel & midfoot: t in [0.05, 0.58])
        t_col = 0.315 - 0.265 * math.cos(ang)  # 0.05 at heel -> 0.58 at instep tongue
        cx_c, hw_c = shoe_outline(t_col, mirror_x)
        cy = (t_col - 0.5) * length
        s_ang = math.sin(ang)
        cx = cx_c + s_ang * (hw_c * 0.74)

        # Collar height profile: taller at heel & instep, lower at ankle sides
        heel_boost = 0.017 * (max(0.0, math.cos(ang)) ** 1.6)
        instep_boost = 0.014 * (max(0.0, -math.cos(ang)) ** 1.4)
        cz = sole_h + 0.035 + heel_boost + instep_boost
        collar_pts.append(Vector((cx, cy, cz)))

    for hi in range(h_levels + 1):
        f = hi / h_levels  # 0 at sole -> 1 at collar opening
        ring = []
        for s in range(segs):
            ang = (s / segs) * 2.0 * math.pi
            bx, by, bt = perimeter_xy(ang, length, mirror_x, scale_w=0.98)
            toe_lift = 0.0045 * max(0.0, (bt - 0.78) / 0.22) ** 1.6
            base_pt = Vector((bx, by, sole_h - 0.001 + toe_lift))
            col_pt = collar_pts[s]

            # Smooth dome-like interpolation from sole perimeter up & over the toe box to collar
            # Toe region (cos(ang) < 0) bulges forward/upward nicely like a full rounded toe box
            toe_weight = max(0.0, -math.cos(ang))
            f_xy = f ** (1.0 + 0.65 * toe_weight)
            f_z = math.sin(f * math.pi * 0.5) ** (0.85 - 0.25 * toe_weight)

            px = base_pt.x + (col_pt.x - base_pt.x) * f_xy
            py = base_pt.y + (col_pt.y - base_pt.y) * f_xy
            pz = base_pt.z + (col_pt.z - base_pt.z) * f_z

            # Slight plump toe dome lift in middle of vamp
            if toe_weight > 0.1:
                pz += 0.011 * toe_weight * math.sin(f * math.pi)

            ring.append(bm_up.verts.new(Vector((px, py, pz))))
        up_rings.append(ring)

    for hi in range(h_levels):
        for s in range(segs):
            ns = (s + 1) % segs
            bm_up.faces.new((up_rings[hi][s], up_rings[hi][ns], up_rings[hi + 1][ns], up_rings[hi + 1][s]))

    bmesh.ops.recalc_face_normals(bm_up, faces=bm_up.faces)
    up_mesh = bpy.data.meshes.new(f"{prefix}_Upper_Mesh")
    bm_up.to_mesh(up_mesh)
    bm_up.free()

    up_obj = bpy.data.objects.new(f"{prefix}_Upper", up_mesh)
    bpy.context.collection.objects.link(up_obj)
    up_obj.parent = pivot
    up_obj.data.materials.append(mat_navy)

    solid = up_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0038
    solid.offset = -1.0
    bpy.context.view_layer.objects.active = up_obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
    set_smooth(up_obj)
    objs.append(up_obj)

    # 5. Cream Cotton Bias-Tape Piping around Collar Opening (滚边)
    bm_pip = bmesh.new()
    tube_segs = 8
    pip_rings: list[list[bmesh.types.BMVert]] = []
    r_pip = 0.0032
    for s in range(segs):
        p_prev = collar_pts[(s - 1) % segs]
        p_curr = collar_pts[s]
        p_next = collar_pts[(s + 1) % segs]
        tangent = (p_next - p_prev).normalized()
        up_vec = Vector((0.0, 0.0, 1.0))
        binorm = tangent.cross(up_vec)
        if binorm.length < 1e-4:
            binorm = Vector((1.0, 0.0, 0.0))
        binorm.normalize()
        norm = binorm.cross(tangent).normalized()

        ring = []
        for ti in range(tube_segs):
            phi = (ti / tube_segs) * 2.0 * math.pi
            pt = p_curr + (norm * math.cos(phi) + binorm * math.sin(phi)) * r_pip
            ring.append(bm_pip.verts.new(pt))
        pip_rings.append(ring)

    for s in range(segs):
        ns = (s + 1) % segs
        for ti in range(tube_segs):
            nti = (ti + 1) % tube_segs
            bm_pip.faces.new((pip_rings[s][ti], pip_rings[s][nti], pip_rings[ns][nti], pip_rings[ns][ti]))
    bmesh.ops.recalc_face_normals(bm_pip, faces=bm_pip.faces)
    pip_mesh = bpy.data.meshes.new(f"{prefix}_CollarPiping_Mesh")
    bm_pip.to_mesh(pip_mesh)
    bm_pip.free()
    pip_obj = bpy.data.objects.new(f"{prefix}_CollarPiping", pip_mesh)
    bpy.context.collection.objects.link(pip_obj)
    pip_obj.parent = pivot
    pip_obj.data.materials.append(mat_piping)
    set_smooth(pip_obj)
    objs.append(pip_obj)

    # 6. Classic Center Toe-Box Stitched Rib (鞋梁线) in subtle cream/navy accent
    bm_rib = bmesh.new()
    rib_pts: list[Vector] = []
    s_toe = segs // 2  # ang = pi (center front toe)
    for hi in range(1, h_levels + 1):
        # Match front center profile of upper
        f = hi / h_levels
        ang = math.pi
        bx, by, bt = perimeter_xy(ang, length, mirror_x, scale_w=0.98)
        toe_lift = 0.0045 * max(0.0, (bt - 0.78) / 0.22) ** 1.6
        base_pt = Vector((bx, by, sole_h - 0.001 + toe_lift))
        col_pt = collar_pts[s_toe]
        f_xy = f ** 1.65
        f_z = math.sin(f * math.pi * 0.5) ** 0.60
        px = base_pt.x + (col_pt.x - base_pt.x) * f_xy
        py = base_pt.y + (col_pt.y - base_pt.y) * f_xy
        pz = base_pt.z + (col_pt.z - base_pt.z) * f_z + 0.011 * math.sin(f * math.pi) + 0.0010
        rib_pts.append(Vector((px, py, pz)))

    rib_rings: list[list[bmesh.types.BMVert]] = []
    for i, pt in enumerate(rib_pts):
        if i == 0:
            tan = (rib_pts[1] - rib_pts[0]).normalized()
        elif i == len(rib_pts) - 1:
            tan = (rib_pts[-1] - rib_pts[-2]).normalized()
        else:
            tan = (rib_pts[i + 1] - rib_pts[i - 1]).normalized()
        side_v = Vector((1.0, 0.0, 0.0))
        norm_v = tan.cross(side_v).normalized()
        r_rad = 0.0018
        ring = []
        for ti in range(6):
            phi = (ti / 6) * 2.0 * math.pi
            ring.append(bm_rib.verts.new(pt + (side_v * math.cos(phi) + norm_v * math.sin(phi)) * r_rad))
        rib_rings.append(ring)

    for i in range(len(rib_rings) - 1):
        for ti in range(6):
            nti = (ti + 1) % 6
            bm_rib.faces.new((rib_rings[i][ti], rib_rings[i][nti], rib_rings[i + 1][nti], rib_rings[i + 1][ti]))
    bmesh.ops.recalc_face_normals(bm_rib, faces=bm_rib.faces)
    rib_mesh = bpy.data.meshes.new(f"{prefix}_VampSeam_Mesh")
    bm_rib.to_mesh(rib_mesh)
    bm_rib.free()
    rib_obj = bpy.data.objects.new(f"{prefix}_VampSeam", rib_mesh)
    bpy.context.collection.objects.link(rib_obj)
    rib_obj.parent = pivot
    rib_obj.data.materials.append(mat_piping)
    set_smooth(rib_obj)
    objs.append(rib_obj)

    # 7. Small Woven Terracotta Heel Patch inside insole (zero text)
    bm_tag = bmesh.new()
    bmesh.ops.create_cube(bm_tag, size=1.0)
    for v in bm_tag.verts:
        v.co.x *= 0.022
        v.co.y *= 0.014
        v.co.z *= 0.0016
    bmesh.ops.bevel(bm_tag, geom=list(bm_tag.edges), offset=0.0005, segments=2, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm_tag, faces=bm_tag.faces)
    tag_mesh = bpy.data.meshes.new(f"{prefix}_HeelPatch_Mesh")
    bm_tag.to_mesh(tag_mesh)
    bm_tag.free()
    tag_obj = bpy.data.objects.new(f"{prefix}_HeelPatch", tag_mesh)
    bpy.context.collection.objects.link(tag_obj)
    tag_obj.parent = pivot
    cx_h, _ = shoe_outline(0.20, mirror_x)
    tag_obj.location = Vector((cx_h, (0.20 - 0.5) * length, sole_h + 0.0032))
    tag_obj.data.materials.append(mat_tag)
    set_smooth(tag_obj)
    objs.append(tag_obj)

    return objs


def normalize_and_center(max_dim_m: float) -> tuple[Vector, Vector, int]:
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

    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        obj.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")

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
        bg.inputs["Strength"].default_value = 0.78

    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, -0.0002))
    stage = bpy.context.active_object
    mat_stage = make_canvas_material(
        "Studio_WarmOakFloor",
        base_color=(0.25, 0.18, 0.13, 1.0),
        roughness=0.74,
        sheen_weight=0.0,
        bump_strength=0.0,
    )
    stage.data.materials.append(mat_stage)

    key_data = bpy.data.lights.new("WarmKey2700K", type="AREA")
    key_data.energy = 18.0
    key_data.color = (1.0, 0.78, 0.56)
    key_data.size = 0.50
    key_obj = bpy.data.objects.new("WarmKey2700K", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.34, 0.36, 0.48)
    key_obj.rotation_euler = (Vector((0.0, 0.0, 0.03)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new("WarmFill", type="AREA")
    fill_data.energy = 7.5
    fill_data.color = (1.0, 0.88, 0.75)
    fill_data.size = 0.70
    fill_obj = bpy.data.objects.new("WarmFill", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.36, 0.28, 0.30)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, 0.03)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new("WarmRim", type="AREA")
    rim_data.energy = 9.0
    rim_data.color = (1.0, 0.84, 0.65)
    rim_data.size = 0.40
    rim_obj = bpy.data.objects.new("WarmRim", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.18, -0.42, 0.34)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, 0.03)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 48.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.28, 0.32, 0.22)
    target = Vector((0.0, 0.0, max_co.z * 0.42))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.render.render(write_still=True)


def main() -> None:
    clear_scene()

    mat_sole = make_canvas_material(
        "Mat_ClothShoe_LayeredSole",
        base_color=(0.86, 0.81, 0.71, 1.0),  # Unbleached cream layered cloth sole
        roughness=0.84,
        sheen_weight=0.25,
        noise_scale=120.0,
        bump_strength=0.24,
        wave_scale=95.0,
        wave_dir="Z",
    )
    mat_tread = make_canvas_material(
        "Mat_ClothShoe_Tread",
        base_color=(0.30, 0.22, 0.15, 1.0),
        roughness=0.82,
        sheen_weight=0.05,
        noise_scale=100.0,
        bump_strength=0.18,
    )
    mat_navy = make_canvas_material(
        "Mat_ClothShoe_NavyCanvas",
        base_color=(0.014, 0.026, 0.082, 1.0),  # Deep grounded dark-navy handmade canvas
        roughness=0.86,
        sheen_weight=0.14,
        noise_scale=180.0,
        bump_strength=0.22,
    )
    mat_piping = make_canvas_material(
        "Mat_ClothShoe_CreamPiping",
        base_color=(0.88, 0.83, 0.73, 1.0),
        roughness=0.82,
        sheen_weight=0.35,
        noise_scale=160.0,
        bump_strength=0.16,
    )
    mat_insole = make_canvas_material(
        "Mat_ClothShoe_CreamInsole",
        base_color=(0.82, 0.76, 0.64, 1.0),
        roughness=0.90,
        sheen_weight=0.35,
        noise_scale=140.0,
        bump_strength=0.18,
    )
    mat_tag = make_canvas_material(
        "Mat_ClothShoe_TerracottaPatch",
        base_color=(0.46, 0.16, 0.085, 1.0),
        roughness=0.70,
        sheen_weight=0.20,
        bump_strength=0.08,
    )

    build_single_cloth_shoe(
        "ClothShoe_L",
        mirror_x=-1.0,
        location=Vector((-0.058, -0.008, 0.0)),
        rot_z_deg=5.0,
        mat_sole=mat_sole,
        mat_tread=mat_tread,
        mat_navy=mat_navy,
        mat_piping=mat_piping,
        mat_insole=mat_insole,
        mat_tag=mat_tag,
    )
    build_single_cloth_shoe(
        "ClothShoe_R",
        mirror_x=1.0,
        location=Vector((0.058, 0.011, 0.0)),
        rot_z_deg=-7.0,
        mat_sole=mat_sole,
        mat_tread=mat_tread,
        mat_navy=mat_navy,
        mat_piping=mat_piping,
        mat_insole=mat_insole,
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
