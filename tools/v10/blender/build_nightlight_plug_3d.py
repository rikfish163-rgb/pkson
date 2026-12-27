#!/usr/bin/env python3
"""
Deterministic Blender 4.5.18 LTS builder for `nightlight_plug_3d`.

Cozy Chinese apartment plug-in bedside/hallway nightlight (暖光插电小夜灯):
- Rounded matte warm-ivory ABS pebble housing with flat resting base at Z=0
- Front chamfered bezel framing a soft-glowing frosted 2700K warm-amber dome
- Inner warm reflector ring & subtle LED core
- Tiny front dusk-sensor lens + tactile side slide switch
- Rear insulator boss with authentic flat two-prong Chinese plug blades

Outputs:
- /home/dianrobot/pkson/game/assets/models/v10/nightlight_plug_3d.glb
- /home/dianrobot/pkson/build/v10/glb_previews/nightlight_plug_3d_preview.png
"""

from __future__ import annotations

import math
import struct
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

import bmesh
import bpy
from mathutils import Vector

REPO_ROOT = Path("/home/dianrobot/pkson")
GLB_OUT = REPO_ROOT / "game/assets/models/v10/nightlight_plug_3d.glb"
PREVIEW_OUT = REPO_ROOT / "build/v10/glb_previews/nightlight_plug_3d_preview.png"

# Normalized tabletop proportions (~0.175 m tall, ~0.140 m wide, resting at Z=0)
BODY_W = 0.140
BODY_H = 0.172
BODY_D = 0.044
DOME_R = 0.049
CENTER_Z = BODY_H * 0.50


def clear_scene() -> None:
    """Reset Blender scene completely."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj: bpy.types.Object) -> None:
    """Enable smooth shading on all mesh faces."""
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.update()


def create_materials() -> Dict[str, bpy.types.Material]:
    """Create grounded warm PBR Principled BSDF materials."""
    mats: Dict[str, bpy.types.Material] = {}

    # 1. Warm ivory-cream matte ABS housing
    m_body = bpy.data.materials.new("Mat_WarmIvoryHousing")
    m_body.use_nodes = True
    b = m_body.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.86, 0.80, 0.71, 1.0)
    b.inputs["Roughness"].default_value = 0.42
    if "Specular IOR Level" in b.inputs:
        b.inputs["Specular IOR Level"].default_value = 0.45
    mats["housing"] = m_body

    # 2. Slightly darker warm-taupe trim / rear boss / switch
    m_trim = bpy.data.materials.new("Mat_WarmTaupeTrim")
    m_trim.use_nodes = True
    b = m_trim.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.64, 0.57, 0.49, 1.0)
    b.inputs["Roughness"].default_value = 0.50
    mats["trim"] = m_trim

    # 3. Frosted warm-amber 2700K translucent dome
    m_dome = bpy.data.materials.new("Mat_FrostedAmberDome")
    m_dome.use_nodes = True
    b = m_dome.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.96, 0.68, 0.34, 1.0)
    b.inputs["Roughness"].default_value = 0.34
    if "Transmission Weight" in b.inputs:
        b.inputs["Transmission Weight"].default_value = 0.18
    if "Subsurface Weight" in b.inputs:
        b.inputs["Subsurface Weight"].default_value = 0.35
    b.inputs["Emission Color"].default_value = (1.0, 0.56, 0.18, 1.0)
    b.inputs["Emission Strength"].default_value = 1.65
    mats["dome"] = m_dome

    # 4. Warm champagne-gold inner reflector ring
    m_refl = bpy.data.materials.new("Mat_WarmGoldReflector")
    m_refl.use_nodes = True
    b = m_refl.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.85, 0.68, 0.42, 1.0)
    b.inputs["Metallic"].default_value = 0.75
    b.inputs["Roughness"].default_value = 0.28
    mats["reflector"] = m_refl

    # 5. Brushed nickel-brass plug blades
    m_metal = bpy.data.materials.new("Mat_BrushedPlugMetal")
    m_metal.use_nodes = True
    b = m_metal.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.76, 0.73, 0.67, 1.0)
    b.inputs["Metallic"].default_value = 0.92
    b.inputs["Roughness"].default_value = 0.26
    mats["metal"] = m_metal

    # 6. Dark-amber dusk sensor eye
    m_sensor = bpy.data.materials.new("Mat_AmberSensorEye")
    m_sensor.use_nodes = True
    b = m_sensor.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (0.24, 0.12, 0.06, 1.0)
    b.inputs["Roughness"].default_value = 0.15
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 0.6
    mats["sensor"] = m_sensor

    return mats


def rounded_rect_pt(theta: float, hx: float, hz: float, r: float) -> Tuple[float, float]:
    """Sample a 2D point on a rounded rectangle centered at (0, 0)."""
    r = min(r, hx * 0.96, hz * 0.96)
    cx, sz = math.cos(theta), math.sin(theta)
    tx = hx / abs(cx) if abs(cx) > 1e-8 else 1e9
    tz = hz / abs(sz) if abs(sz) > 1e-8 else 1e9
    t = min(tx, tz)
    px, pz = cx * t, sz * t
    ix, iz = hx - r, hz - r
    cx_clamped = max(-ix, min(ix, px))
    cz_clamped = max(-iz, min(iz, pz))
    dx, dz = px - cx_clamped, pz - cz_clamped
    d = math.hypot(dx, dz)
    if d > 1e-8:
        return cx_clamped + (dx / d) * r, cz_clamped + (dz / d) * r
    return px, pz


def build_housing(mats: Dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Build rounded pebble ABS housing with flat bottom at Z=0 and front bezel."""
    bm = bmesh.new()
    n_seg = 48

    # Profile stations along Y (front is -Y, back is +Y): (y_pos, scale_x, scale_z, corner_r)
    # Note: we keep the bottom edge flat at Z=0 by clamping Z >= 0 after scaling!
    stations = [
        (-0.0220, 0.80, 0.82, 0.038),  # front face inner edge
        (-0.0205, 0.90, 0.91, 0.042),  # front bevel 1
        (-0.0165, 0.97, 0.97, 0.045),  # front bevel 2
        (-0.0080, 1.00, 1.00, 0.046),  # main body front
        (0.0080, 1.00, 1.00, 0.046),   # main body mid
        (0.0170, 0.97, 0.97, 0.045),   # rear bevel 1
        (0.0210, 0.90, 0.91, 0.042),   # rear bevel 2
        (0.0220, 0.82, 0.84, 0.038),   # rear face outer edge
    ]

    hx_base = BODY_W * 0.5
    hz_base = BODY_H * 0.5

    rings: List[List[bmesh.types.BMVert]] = []
    for y_pos, sx, sz, cr in stations:
        ring: List[bmesh.types.BMVert] = []
        for i in range(n_seg):
            theta = (2.0 * math.pi * i) / n_seg
            px, pz_rel = rounded_rect_pt(theta, hx_base * sx, hz_base * sz, cr)
            pz = max(0.0, CENTER_Z + pz_rel)
            ring.append(bm.verts.new((px, y_pos, pz)))
        rings.append(ring)

    for s in range(len(rings) - 1):
        r0, r1 = rings[s], rings[s + 1]
        for i in range(n_seg):
            inext = (i + 1) % n_seg
            bm.faces.new((r0[i], r0[inext], r1[inext], r1[i]))

    # Cap front face & rear face cleanly with a center pole ring
    front_center = bm.verts.new((0.0, -0.0220, CENTER_Z))
    for i in range(n_seg):
        inext = (i + 1) % n_seg
        bm.faces.new((front_center, rings[0][inext], rings[0][i]))

    rear_center = bm.verts.new((0.0, 0.0220, CENTER_Z))
    for i in range(n_seg):
        inext = (i + 1) % n_seg
        bm.faces.new((rear_center, rings[-1][i], rings[-1][inext]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("NightlightHousingMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("NightlightHousing", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mats["housing"])
    set_smooth(obj)
    return obj


def build_bezel_and_dome(
    mats: Dict[str, bpy.types.Material],
) -> Tuple[bpy.types.Object, bpy.types.Object]:
    """Build front metallic/taupe bezel ring + inner reflector + frosted 2700K dome."""
    # 1. Bezel & reflector ring
    bm_b = bmesh.new()
    n_seg = 48
    dome_cz = CENTER_Z + 0.008

    bezel_profile = [
        (DOME_R + 0.0070, -0.0215, 0),
        (DOME_R + 0.0065, -0.0245, 0),
        (DOME_R + 0.0025, -0.0265, 0),
        (DOME_R - 0.0005, -0.0255, 1),  # inner rim transitions to warm gold reflector
        (DOME_R - 0.0025, -0.0215, 1),
    ]
    b_rings: List[List[bmesh.types.BMVert]] = []
    for rad, y_p, _ in bezel_profile:
        ring = []
        for i in range(n_seg):
            a = (2.0 * math.pi * i) / n_seg
            ring.append(bm_b.verts.new((rad * math.cos(a), y_p, dome_cz + rad * math.sin(a))))
        b_rings.append(ring)

    for s in range(len(b_rings) - 1):
        r0, r1 = b_rings[s], b_rings[s + 1]
        mat_idx = bezel_profile[s][2]
        for i in range(n_seg):
            inext = (i + 1) % n_seg
            f = bm_b.faces.new((r0[i], r0[inext], r1[inext], r1[i]))
            f.material_index = mat_idx

    bmesh.ops.recalc_face_normals(bm_b, faces=bm_b.faces)
    mesh_b = bpy.data.meshes.new("BezelReflectorMesh")
    bm_b.to_mesh(mesh_b)
    bm_b.free()
    obj_b = bpy.data.objects.new("BezelReflector", mesh_b)
    bpy.context.collection.objects.link(obj_b)
    obj_b.data.materials.append(mats["trim"])
    obj_b.data.materials.append(mats["reflector"])
    set_smooth(obj_b)

    # 2. Frosted translucent warm-amber dome (smooth pillowed hemisphere)
    bm_d = bmesh.new()
    n_lat = 14
    n_lon = 48
    dome_depth = 0.030

    d_rings: List[List[bmesh.types.BMVert]] = []
    for j in range(n_lat):
        phi = (math.pi * 0.5) * (j / n_lat)  # 0 at base, pi/2 at apex
        rad = DOME_R * math.cos(phi)
        # Slightly pillowed profile
        y_p = -0.0235 - dome_depth * math.sin(phi) ** 0.85
        ring = []
        for i in range(n_lon):
            a = (2.0 * math.pi * i) / n_lon
            ring.append(bm_d.verts.new((rad * math.cos(a), y_p, dome_cz + rad * math.sin(a))))
        d_rings.append(ring)

    apex = bm_d.verts.new((0.0, -0.0235 - dome_depth, dome_cz))
    for s in range(len(d_rings) - 1):
        r0, r1 = d_rings[s], d_rings[s + 1]
        for i in range(n_lon):
            inext = (i + 1) % n_lon
            bm_d.faces.new((r0[i], r1[i], r1[inext], r0[inext]))

    last_ring = d_rings[-1]
    for i in range(n_lon):
        inext = (i + 1) % n_lon
        bm_d.faces.new((last_ring[i], apex, last_ring[inext]))

    bmesh.ops.recalc_face_normals(bm_d, faces=bm_d.faces)
    mesh_d = bpy.data.meshes.new("FrostedDomeMesh")
    bm_d.to_mesh(mesh_d)
    bm_d.free()
    obj_d = bpy.data.objects.new("FrostedDome", mesh_d)
    bpy.context.collection.objects.link(obj_d)
    obj_d.data.materials.append(mats["dome"])
    set_smooth(obj_d)

    return obj_b, obj_d


def build_plug_and_details(mats: Dict[str, bpy.types.Material]) -> bpy.types.Object:
    """Build rear plug insulator boss, 2 flat Chinese plug blades, sensor eye, and side switch."""
    bm = bmesh.new()

    # 1. Rear circular plug insulator boss
    n_boss = 32
    boss_r = 0.030
    boss_cz = CENTER_Z + 0.004
    boss_rings = []
    for rad, y_p in [(boss_r + 0.003, 0.0215), (boss_r, 0.0265), (boss_r * 0.94, 0.0275)]:
        ring = []
        for i in range(n_boss):
            a = (2.0 * math.pi * i) / n_boss
            ring.append(bm.verts.new((rad * math.cos(a), y_p, boss_cz + rad * math.sin(a))))
        boss_rings.append(ring)

    for s in range(len(boss_rings) - 1):
        r0, r1 = boss_rings[s], boss_rings[s + 1]
        for i in range(n_boss):
            inext = (i + 1) % n_boss
            f = bm.faces.new((r0[i], r1[i], r1[inext], r0[inext]))
            f.material_index = 0
    boss_cap = bm.verts.new((0.0, 0.0275, boss_cz))
    for i in range(n_boss):
        inext = (i + 1) % n_boss
        f = bm.faces.new((boss_rings[-1][i], boss_cap, boss_rings[-1][inext]))
        f.material_index = 0

    # 2. Two flat Chinese Type-A plug blades (+Y rear)
    blade_x_offsets = (-0.013, 0.013)
    blade_hw = 0.0016  # 3.2 mm thick
    blade_hh = 0.0075  # 15 mm tall
    y_start = 0.0265
    y_mid = 0.0540
    y_tip = 0.0585

    for bx in blade_x_offsets:
        # Base, mid, and chamfered tip
        r_base = [
            bm.verts.new((bx - blade_hw, y_start, boss_cz - blade_hh)),
            bm.verts.new((bx + blade_hw, y_start, boss_cz - blade_hh)),
            bm.verts.new((bx + blade_hw, y_start, boss_cz + blade_hh)),
            bm.verts.new((bx - blade_hw, y_start, boss_cz + blade_hh)),
        ]
        r_mid = [
            bm.verts.new((bx - blade_hw, y_mid, boss_cz - blade_hh)),
            bm.verts.new((bx + blade_hw, y_mid, boss_cz - blade_hh)),
            bm.verts.new((bx + blade_hw, y_mid, boss_cz + blade_hh)),
            bm.verts.new((bx - blade_hw, y_mid, boss_cz + blade_hh)),
        ]
        r_tip = [
            bm.verts.new((bx - blade_hw * 0.5, y_tip, boss_cz - blade_hh * 0.72)),
            bm.verts.new((bx + blade_hw * 0.5, y_tip, boss_cz - blade_hh * 0.72)),
            bm.verts.new((bx + blade_hw * 0.5, y_tip, boss_cz + blade_hh * 0.72)),
            bm.verts.new((bx - blade_hw * 0.5, y_tip, boss_cz + blade_hh * 0.72)),
        ]
        for ra, rb in [(r_base, r_mid), (r_mid, r_tip)]:
            for i in range(4):
                inext = (i + 1) % 4
                f = bm.faces.new((ra[i], rb[i], rb[inext], ra[inext]))
                f.material_index = 1
        f_tip = bm.faces.new((r_tip[0], r_tip[1], r_tip[2], r_tip[3]))
        f_tip.material_index = 1

    # 3. Front lower dusk-to-dawn sensor eye
    n_sen = 20
    sen_r = 0.0055
    sen_cz = 0.024
    s_ring0 = [
        bm.verts.new((sen_r * math.cos(2 * math.pi * i / n_sen), -0.0215, sen_cz + sen_r * math.sin(2 * math.pi * i / n_sen)))
        for i in range(n_sen)
    ]
    s_ring1 = [
        bm.verts.new((sen_r * 0.78 * math.cos(2 * math.pi * i / n_sen), -0.0238, sen_cz + sen_r * 0.78 * math.sin(2 * math.pi * i / n_sen)))
        for i in range(n_sen)
    ]
    s_center = bm.verts.new((0.0, -0.0244, sen_cz))
    for i in range(n_sen):
        inext = (i + 1) % n_sen
        f0 = bm.faces.new((s_ring0[i], s_ring0[inext], s_ring1[inext], s_ring1[i]))
        f0.material_index = 2
        f1 = bm.faces.new((s_ring1[i], s_ring1[inext], s_center))
        f1.material_index = 2

    # 4. Side tactile toggle switch on +X edge
    sw_x0 = BODY_W * 0.5 - 0.001
    sw_x1 = BODY_W * 0.5 + 0.0045
    sw_y0, sw_y1 = -0.005, 0.005
    sw_z0, sw_z1 = CENTER_Z - 0.011, CENTER_Z + 0.011
    v_sw = [
        bm.verts.new((sw_x0, sw_y0, sw_z0)),
        bm.verts.new((sw_x1, sw_y0 + 0.0015, sw_z0 + 0.002)),
        bm.verts.new((sw_x1, sw_y1 - 0.0015, sw_z0 + 0.002)),
        bm.verts.new((sw_x0, sw_y1, sw_z0)),
        bm.verts.new((sw_x0, sw_y0, sw_z1)),
        bm.verts.new((sw_x1, sw_y0 + 0.0015, sw_z1 - 0.002)),
        bm.verts.new((sw_x1, sw_y1 - 0.0015, sw_z1 - 0.002)),
        bm.verts.new((sw_x0, sw_y1, sw_z1)),
    ]
    sw_faces = [
        (0, 1, 2, 3),
        (7, 6, 5, 4),
        (1, 5, 6, 2),
        (0, 4, 5, 1),
        (2, 6, 7, 3),
    ]
    for f_idx in sw_faces:
        f = bm.faces.new([v_sw[k] for k in f_idx])
        f.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("PlugAndDetailsMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PlugAndDetails", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mats["trim"])
    obj.data.materials.append(mats["metal"])
    obj.data.materials.append(mats["sensor"])
    set_smooth(obj)
    return obj


def export_glb(objs: Sequence[bpy.types.Object], out_path: Path) -> None:
    """Export only the nightlight objects to a clean glTF 2.0 binary (.glb)."""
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
    """Render a 512x512 warm 2700K studio preview PNG."""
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
    scene.view_settings.exposure = 0.15

    world = bpy.data.worlds.new("WarmNightStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.040, 0.032, 0.028, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    f_mat = bpy.data.materials.new("PreviewFloorMat")
    f_mat.use_nodes = True
    f_bsdf = f_mat.node_tree.nodes.get("Principled BSDF")
    f_bsdf.inputs["Base Color"].default_value = (0.072, 0.056, 0.044, 1.0)
    f_bsdf.inputs["Roughness"].default_value = 0.78
    floor.data.materials.append(f_mat)

    # Warm 2700K key light
    bpy.ops.object.light_add(type="AREA", location=(0.35, -0.40, 0.42))
    key = bpy.context.active_object
    key.data.energy = 12.0
    key.data.size = 0.35
    key.data.color = (1.0, 0.78, 0.56)
    key.rotation_euler = (Vector((0.0, 0.0, 0.085)) - key.location).to_track_quat("-Z", "Y").to_euler()

    # Soft fill
    bpy.ops.object.light_add(type="AREA", location=(-0.38, -0.25, 0.28))
    fill = bpy.context.active_object
    fill.data.energy = 5.5
    fill.data.size = 0.55
    fill.data.color = (1.0, 0.86, 0.74)
    fill.rotation_euler = (Vector((0.0, 0.0, 0.085)) - fill.location).to_track_quat("-Z", "Y").to_euler()

    # Warm rim light to highlight side switch & rear plug prongs
    bpy.ops.object.light_add(type="AREA", location=(0.25, 0.38, 0.30))
    rim = bpy.context.active_object
    rim.data.energy = 10.0
    rim.data.size = 0.30
    rim.data.color = (1.0, 0.82, 0.64)
    rim.rotation_euler = (Vector((0.0, 0.0, 0.085)) - rim.location).to_track_quat("-Z", "Y").to_euler()

    # Local warm point light just in front of dome to cast cozy amber bounce onto the floor
    bpy.ops.object.light_add(type="POINT", location=(0.0, -0.075, CENTER_Z + 0.008))
    glow = bpy.context.active_object
    glow.data.energy = 0.65
    glow.data.shadow_soft_size = 0.04
    glow.data.color = (1.0, 0.68, 0.30)

    # 3/4 camera showing front frosted dome, sensor eye, side switch & hint of rear prongs
    bpy.ops.object.camera_add(location=(0.23, -0.30, 0.195))
    cam = bpy.context.active_object
    cam.data.lens = 50.0
    cam.rotation_euler = (Vector((0.0, 0.005, 0.086)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    bpy.ops.render.render(write_still=True)


def verify_and_report(objs: Sequence[bpy.types.Object], glb_path: Path) -> None:
    """Verify valid glTF binary header, bounding box, and exact triangle count."""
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
    assert 1500 <= total_tris <= 12000, f"Triangle budget out of range: {total_tris}"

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

    housing = build_housing(mats)
    bezel, dome = build_bezel_and_dome(mats)
    details = build_plug_and_details(mats)
    objs = [housing, bezel, dome, details]

    export_glb(objs, GLB_OUT)
    verify_and_report(objs, GLB_OUT)
    render_preview(PREVIEW_OUT)


if __name__ == "__main__":
    main()
