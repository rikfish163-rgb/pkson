#!/usr/bin/env python3
"""
Deterministic Blender 4.5.18 LTS builder for `thermos_lunchbox_3d`.

Stacked stainless & warm cream cylindrical insulated Chinese lunch jar
(暖奶油不锈钢多层保温饭盒/保温桶) with:
- Matte warm-taupe anti-slip base resting flat at Z=0
- Warm-cream powder-coated cylindrical body with brushed stainless lower band
  and mid-tier seam ring
- Terracotta silicone lid gasket + domed insulated twist lid + top steam vent
- Dual brushed-stainless side snap-latch buckles & hinge lugs
- Ergonomic folding arch carry handle with warm caramel-taupe center grip

Outputs:
- /home/dianrobot/pkson/game/assets/models/v10/thermos_lunchbox_3d.glb
- /home/dianrobot/pkson/build/v10/glb_previews/thermos_lunchbox_3d_preview.png
"""

from __future__ import annotations

import math
import struct
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

import bmesh
import bpy
from mathutils import Matrix, Vector

REPO_ROOT = Path("/home/dianrobot/pkson")
GLB_OUT = REPO_ROOT / "game/assets/models/v10/thermos_lunchbox_3d.glb"
PREVIEW_OUT = REPO_ROOT / "build/v10/glb_previews/thermos_lunchbox_3d_preview.png"

BODY_R = 0.066


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj: bpy.types.Object) -> None:
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()


def create_materials() -> Dict[str, bpy.types.Material]:
    mats: Dict[str, bpy.types.Material] = {}

    # 0: Warm oat-cream enamel body
    m_cream = bpy.data.materials.new("Mat_WarmCreamEnamel")
    m_cream.use_nodes = True
    b = m_cream.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.86, 0.80, 0.70, 1.0)
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Roughness"].default_value = 0.34
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 0.14
        b.inputs["Coat Roughness"].default_value = 0.22
    mats["cream"] = m_cream

    # 1: Brushed stainless steel
    m_steel = bpy.data.materials.new("Mat_BrushedStainless")
    m_steel.use_nodes = True
    b = m_steel.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.74, 0.72, 0.68, 1.0)
    b.inputs["Metallic"].default_value = 0.90
    b.inputs["Roughness"].default_value = 0.28
    mats["steel"] = m_steel

    # 2: Terracotta silicone seal & vent button
    m_terra = bpy.data.materials.new("Mat_TerracottaSilicone")
    m_terra.use_nodes = True
    b = m_terra.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.60, 0.19, 0.11, 1.0)
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Roughness"].default_value = 0.50
    mats["terracotta"] = m_terra

    # 3: Warm taupe matte foot pad & handle grip
    m_taupe = bpy.data.materials.new("Mat_WarmTaupeGrip")
    m_taupe.use_nodes = True
    b = m_taupe.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.34, 0.26, 0.20, 1.0)
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Roughness"].default_value = 0.68
    mats["taupe"] = m_taupe

    return mats


def build_lathe_body(mats: Dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Build the multi-tier insulated cylinder, stainless bands, gasket, lid & vent."""
    bm = bmesh.new()
    n_seg = 48

    # Profile: (radius, z, mat_idx) -> 0=cream, 1=steel, 2=terracotta, 3=taupe
    profile: List[Tuple[float, float, int]] = [
        # Anti-slip base pad resting at Z = 0.000
        (0.0560, 0.0000, 3),
        (0.0605, 0.0000, 3),
        (0.0630, 0.0035, 3),
        (0.0632, 0.0110, 3),
        # Brushed stainless lower base collar
        (0.0645, 0.0125, 1),
        (0.0660, 0.0160, 1),
        (0.0662, 0.0360, 1),
        (0.0652, 0.0375, 1),
        # Lower cream insulated tier
        (0.0660, 0.0390, 0),
        (0.0665, 0.0440, 0),
        (0.0665, 0.1040, 0),
        (0.0656, 0.1060, 0),
        # Mid-tier brushed stainless stacking band
        (0.0666, 0.1075, 1),
        (0.0666, 0.1145, 1),
        (0.0654, 0.1160, 1),
        # Upper cream insulated tier
        (0.0663, 0.1175, 0),
        (0.0665, 0.1230, 0),
        (0.0665, 0.1680, 0),
        (0.0652, 0.1705, 0),
        # Upper stainless neck rim
        (0.0658, 0.1720, 1),
        (0.0658, 0.1775, 1),
        # Terracotta silicone sealing ring
        (0.0664, 0.1785, 2),
        (0.0664, 0.1825, 2),
        (0.0650, 0.1835, 2),
        # Domed warm-cream insulated lid
        (0.0668, 0.1850, 0),
        (0.0672, 0.1890, 0),
        (0.0670, 0.2050, 0),
        (0.0645, 0.2125, 0),
        (0.0585, 0.2175, 0),
        # Brushed stainless lid top inset ring
        (0.0550, 0.2185, 1),
        (0.0525, 0.2170, 1),
        (0.0480, 0.2172, 1),
        # Cream recessed top plateau
        (0.0465, 0.2174, 0),
        (0.0125, 0.2180, 0),
        # Center terracotta steam-release vent button
        (0.0115, 0.2185, 2),
        (0.0110, 0.2215, 2),
        (0.0085, 0.2228, 2),
        (0.0030, 0.2230, 2),
    ]

    rings: List[List[bmesh.types.BMVert]] = []
    for rad, z, _ in profile:
        ring = []
        for i in range(n_seg):
            a = (2.0 * math.pi * i) / n_seg
            ring.append(bm.verts.new((rad * math.cos(a), rad * math.sin(a), z)))
        rings.append(ring)

    for s in range(len(rings) - 1):
        r0, r1 = rings[s], rings[s + 1]
        mat_idx = profile[s][2]
        for i in range(n_seg):
            inext = (i + 1) % n_seg
            f = bm.faces.new((r0[i], r0[inext], r1[inext], r1[i]))
            f.material_index = mat_idx

    # Cap bottom at Z=0 and top center vent
    bot_c = bm.verts.new((0.0, 0.0, 0.0))
    for i in range(n_seg):
        inext = (i + 1) % n_seg
        f = bm.faces.new((bot_c, rings[0][inext], rings[0][i]))
        f.material_index = 3

    top_c = bm.verts.new((0.0, 0.0, 0.2230))
    for i in range(n_seg):
        inext = (i + 1) % n_seg
        f = bm.faces.new((top_c, rings[-1][i], rings[-1][inext]))
        f.material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("LunchboxBodyMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("LunchboxBody", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mats["cream"])
    obj.data.materials.append(mats["steel"])
    obj.data.materials.append(mats["terracotta"])
    obj.data.materials.append(mats["taupe"])
    set_smooth(obj)
    return obj


def build_buckles_and_lugs(mats: Dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Build two side snap-latch buckles (+/-Y) and two handle hinge lugs (+/-X)."""
    bm = bmesh.new()

    # 1. Dual snap-latch buckles on +Y and -Y sides spanning lid to upper body
    for sign_y in (-1.0, 1.0):
        # Curved strap profile along Z
        strap_stations = [
            (0.156, 0.0668, 0.0695, 0.0110),  # bottom lip tab
            (0.160, 0.0672, 0.0725, 0.0125),  # flared finger pull
            (0.168, 0.0665, 0.0715, 0.0125),  # lower latch body
            (0.181, 0.0668, 0.0722, 0.0130),  # seam bridge
            (0.195, 0.0670, 0.0720, 0.0125),  # upper latch body
            (0.203, 0.0662, 0.0695, 0.0110),  # top hinge anchor
        ]
        rings = []
        for z, r_in, r_out, hw in strap_stations:
            r = [
                bm.verts.new((-hw, sign_y * r_in, z)),
                bm.verts.new((hw, sign_y * r_in, z)),
                bm.verts.new((hw * 0.88, sign_y * r_out, z)),
                bm.verts.new((-hw * 0.88, sign_y * r_out, z)),
            ]
            rings.append(r)

        for s in range(len(rings) - 1):
            r0, r1 = rings[s], rings[s + 1]
            for i in range(4):
                inext = (i + 1) % 4
                f = bm.faces.new((r0[i], r0[inext], r1[inext], r1[i]))
                f.material_index = 0
        f_b = bm.faces.new(list(reversed(rings[0])))
        f_b.material_index = 0
        f_t = bm.faces.new(rings[-1])
        f_t.material_index = 0

    # 2. Cylindrical handle pivot lugs on +X and -X sides of the lid
    n_lug = 16
    lug_z = 0.197
    lug_r = 0.0080
    for sign_x in (-1.0, 1.0):
        x_in = sign_x * 0.0650
        x_out = sign_x * 0.0735
        r0 = [
            bm.verts.new((x_in, lug_r * math.cos(2 * math.pi * i / n_lug), lug_z + lug_r * math.sin(2 * math.pi * i / n_lug)))
            for i in range(n_lug)
        ]
        r1 = [
            bm.verts.new((x_out, lug_r * 0.86 * math.cos(2 * math.pi * i / n_lug), lug_z + lug_r * 0.86 * math.sin(2 * math.pi * i / n_lug)))
            for i in range(n_lug)
        ]
        for i in range(n_lug):
            inext = (i + 1) % n_lug
            f = bm.faces.new((r0[i], r0[inext], r1[inext], r1[i]))
            f.material_index = 0
        cap_v = bm.verts.new((x_out + sign_x * 0.0012, 0.0, lug_z))
        for i in range(n_lug):
            inext = (i + 1) % n_lug
            f = bm.faces.new((r1[i], r1[inext], cap_v))
            f.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BucklesAndLugsMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("BucklesAndLugs", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mats["steel"])
    set_smooth(obj)
    return obj


def build_folding_handle(mats: Dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Build ergonomic folding stainless arch carry handle with warm taupe center grip."""
    bm = bmesh.new()

    pivot_z = 0.197
    arch_r = 0.0745
    tilt_rad = math.radians(24.0)  # Resting gracefully tilted forward-upward
    n_path = 32
    n_tube = 14

    path_pts: List[Vector] = []
    for i in range(n_path + 1):
        # Angle from 0 (+X pivot) over the top (pi/2) to pi (-X pivot)
        a = math.pi * (i / n_path)
        lx = arch_r * math.cos(a)
        lz_rel = (arch_r * 0.82) * math.sin(a)
        # Rotate arch around X-axis by tilt_rad
        wy = -lz_rel * math.sin(tilt_rad)
        wz = pivot_z + lz_rel * math.cos(tilt_rad)
        path_pts.append(Vector((lx, wy, wz)))

    rings: List[Tuple[List[bmesh.types.BMVert], int]] = []
    for idx, p in enumerate(path_pts):
        t_param = idx / n_path
        # Tangent
        if idx == 0:
            tang = (path_pts[1] - path_pts[0]).normalized()
        elif idx == n_path:
            tang = (path_pts[-1] - path_pts[-2]).normalized()
        else:
            tang = (path_pts[idx + 1] - path_pts[idx - 1]).normalized()

        # Stable frame
        ref = Vector((0.0, 1.0, 0.0))
        if abs(tang.dot(ref)) > 0.95:
            ref = Vector((0.0, 0.0, 1.0))
        normal = tang.cross(ref).normalized()
        binormal = tang.cross(normal).normalized()

        # Center warm-taupe grip sleeve occupies middle 42% of the arch
        in_grip = 0.29 <= t_param <= 0.71
        tube_r = 0.0064 if in_grip else 0.0036
        mat_idx = 1 if in_grip else 0

        ring = []
        for j in range(n_tube):
            ang = (2.0 * math.pi * j) / n_tube
            offset = (normal * math.cos(ang) + binormal * math.sin(ang)) * tube_r
            ring.append(bm.verts.new(p + offset))
        rings.append((ring, mat_idx))

    for s in range(len(rings) - 1):
        r0, m0 = rings[s]
        r1, m1 = rings[s + 1]
        mat_idx = 1 if (m0 == 1 and m1 == 1) else 0
        for j in range(n_tube):
            jn = (j + 1) % n_tube
            f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
            f.material_index = mat_idx

    # Cap both ends inside the pivot lugs
    f_start = bm.faces.new(list(reversed(rings[0][0])))
    f_start.material_index = 0
    f_end = bm.faces.new(rings[-1][0])
    f_end.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("FoldingHandleMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("FoldingHandle", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mats["steel"])
    obj.data.materials.append(mats["taupe"])
    set_smooth(obj)
    return obj


def export_glb(objs: Sequence[bpy.types.Object], out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=False,
    )


def render_preview(out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(out_path)
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.20

    world = bpy.data.worlds.new("WarmLunchboxStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.045, 0.036, 0.030, 1.0)
    bg.inputs["Strength"].default_value = 0.90

    bpy.ops.mesh.primitive_plane_add(size=1.6, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    f_mat = bpy.data.materials.new("PreviewFloorMat")
    f_mat.use_nodes = True
    f_bsdf = f_mat.node_tree.nodes.get("Principled BSDF")
    f_bsdf.inputs["Base Color"].default_value = (0.075, 0.058, 0.046, 1.0)
    f_bsdf.inputs["Roughness"].default_value = 0.78
    floor.data.materials.append(f_mat)

    # Warm 2700K key light
    bpy.ops.object.light_add(type="AREA", location=(0.45, -0.45, 0.62))
    key = bpy.context.active_object
    key.data.energy = 20.0
    key.data.size = 0.42
    key.data.color = (1.0, 0.80, 0.58)
    key.rotation_euler = (Vector((0.0, 0.0, 0.12)) - key.location).to_track_quat("-Z", "Y").to_euler()

    # Soft fill
    bpy.ops.object.light_add(type="AREA", location=(-0.48, -0.28, 0.42))
    fill = bpy.context.active_object
    fill.data.energy = 9.0
    fill.data.size = 0.65
    fill.data.color = (1.0, 0.86, 0.74)
    fill.rotation_euler = (Vector((0.0, 0.0, 0.12)) - fill.location).to_track_quat("-Z", "Y").to_euler()

    # Rim light for stainless highlights
    bpy.ops.object.light_add(type="AREA", location=(-0.22, 0.48, 0.46))
    rim = bpy.context.active_object
    rim.data.energy = 14.0
    rim.data.size = 0.36
    rim.data.color = (1.0, 0.84, 0.68)
    rim.rotation_euler = (Vector((0.0, 0.0, 0.13)) - rim.location).to_track_quat("-Z", "Y").to_euler()

    # 3/4 camera showing stacked tiers, side buckle, lid steam vent & folding handle
    bpy.ops.object.camera_add(location=(0.28, -0.35, 0.29))
    cam = bpy.context.active_object
    cam.data.lens = 50.0
    cam.rotation_euler = (Vector((0.0, 0.0, 0.125)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    bpy.ops.render.render(write_still=True)


def verify_and_report(objs: Sequence[bpy.types.Object], glb_path: Path) -> None:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))

    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        for v in mesh.vertices:
            wv = obj.matrix_world @ v.co
            min_v.x = min(min_v.x, wv.x)
            min_v.y = min(min_v.y, wv.y)
            min_v.z = min(min_v.z, wv.z)
            max_v.x = max(max_v.x, wv.x)
            max_v.y = max(max_v.y, wv.y)
            max_v.z = max(max_v.z, wv.z)
        eval_obj.to_mesh_clear()

    data = glb_path.read_bytes()
    magic, version, length = struct.unpack("<4sII", data[:12])
    assert magic == b"glTF", f"Invalid glTF magic: {magic!r}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == len(data), f"Length mismatch: {length} vs {len(data)}"
    assert 1500 <= total_tris <= 10000, f"Triangle budget out of range: {total_tris}"

    size_vec = max_v - min_v
    print(f"[VERIFIED] glTF={magic.decode()} v{version} bytes={len(data)} tris={total_tris}")
    print(
        f"[BOUNDS] min=({min_v.x:.4f}, {min_v.y:.4f}, {min_v.z:.4f}) "
        f"max=({max_v.x:.4f}, {max_v.y:.4f}, {max_v.z:.4f}) "
        f"size=({size_vec.x:.4f}, {size_vec.y:.4f}, {size_vec.z:.4f}) m"
    )


def main() -> None:
    clear_scene()
    mats = create_materials()

    body = build_lathe_body(mats)
    buckles = build_buckles_and_lugs(mats)
    handle = build_folding_handle(mats)
    objs = [body, buckles, handle]

    export_glb(objs, GLB_OUT)
    verify_and_report(objs, GLB_OUT)
    render_preview(PREVIEW_OUT)


if __name__ == "__main__":
    main()
