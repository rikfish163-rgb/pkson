"""Deterministic Blender 4.5.18 LTS builder for enamel_teacup_set_3d.glb.

Cozy contemporary Chinese-realism tabletop prop:
- Vintage Chinese cream-enamel teacup with rolled crimson-red rim & ear-loop handle
- Matching cream-enamel saucer with recessed cup well & crimson-red rolled lip
- Warm amber oolong tea meniscus inside the cup
- Normalized real-world tabletop scale (~0.195 m diameter), centered X/Z, resting at Y = 0
"""

from __future__ import annotations

import math
import os
import struct
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OUTPUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/enamel_teacup_set_3d.glb"
OUTPUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/enamel_teacup_set_3d_preview.png"

RADIAL_SEGMENTS = 48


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


def shade_smooth(obj: bpy.types.Object) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 50


def create_lathe_with_materials(
    name: str,
    profile: list[tuple[float, float, int]],
    materials: list[bpy.types.Material],
    segments: int = RADIAL_SEGMENTS,
) -> bpy.types.Object:
    """Create a closed lathe mesh from (r, z, mat_idx_for_segment_to_next) points."""
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []

    for r, z, _ in profile:
        if r <= 1e-6:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for s in range(segments):
                ang = (2.0 * math.pi * s) / segments
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for i in range(len(profile) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        mat_idx = profile[i][2]
        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((c, r1[s], r1[sn]))
                f.material_index = mat_idx
        elif len(r0) > 1 and len(r1) == 1:
            c = r1[0]
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((r0[s], c, r0[sn]))
                f.material_index = mat_idx
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(segments):
                sn = (s + 1) % segments
                f = bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
                f.material_index = mat_idx

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in materials:
        obj.data.materials.append(m)
    shade_smooth(obj)
    return obj


def cubic_bezier(p0: Vector, p1: Vector, p2: Vector, p3: Vector, t: float) -> Vector:
    u = 1.0 - t
    return (u ** 3) * p0 + 3.0 * (u ** 2) * t * p1 + 3.0 * u * (t ** 2) * p2 + (t ** 3) * p3


def create_handle(
    name: str,
    material: bpy.types.Material,
    steps: int = 20,
    ring_segs: int = 12,
) -> bpy.types.Object:
    """Create an authentic rolled-strap enamel ear handle along a smooth Bezier."""
    p0 = Vector((0.048, 0.0, 0.074))
    p1 = Vector((0.084, 0.0, 0.078))
    p2 = Vector((0.082, 0.0, 0.025))
    p3 = Vector((0.043, 0.0, 0.024))

    pts = [cubic_bezier(p0, p1, p2, p3, i / steps) for i in range(steps + 1)]
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []

    half_w = 0.0052  # strap width along Y
    half_t = 0.0028  # strap thickness radial

    for i, pt in enumerate(pts):
        if i == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[i + 1] - pts[i - 1]).normalized()

        side = Vector((0.0, 1.0, 0.0))
        norm = tan.cross(side).normalized()

        ring = []
        for j in range(ring_segs):
            ang = (2.0 * math.pi * j) / ring_segs
            # Rounded-rectangle-like superellipse cross-section
            ca = math.cos(ang)
            sa = math.sin(ang)
            off_n = math.copysign(abs(ca) ** 0.75, ca) * half_t
            off_s = math.copysign(abs(sa) ** 0.75, sa) * half_w
            v = bm.verts.new(pt + norm * off_n + side * off_s)
            ring.append(v)
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(ring_segs):
            jn = (j + 1) % ring_segs
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))

    # Cap ends cleanly inside the cup wall
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    shade_smooth(obj)
    return obj


def build_teacup_set() -> list[bpy.types.Object]:
    # Vintage Chinese cream enamelware palette (warm, tactile, zero harsh neon)
    mat_cream = make_material(
        "CreamEnamelBody",
        base_color=(0.86, 0.80, 0.69, 1.0),
        metallic=0.0,
        roughness=0.22,
        specular=0.55,
        coat_weight=0.75,
        coat_roughness=0.08,
    )
    mat_crimson = make_material(
        "CrimsonEnamelRim",
        base_color=(0.28, 0.025, 0.022, 1.0),
        metallic=0.0,
        roughness=0.24,
        specular=0.55,
        coat_weight=0.72,
        coat_roughness=0.09,
    )
    mat_foot = make_material(
        "EnamelFootSteel",
        base_color=(0.17, 0.16, 0.15, 1.0),
        metallic=0.35,
        roughness=0.58,
        specular=0.40,
    )
    mat_tea = make_material(
        "WarmOolongTea",
        base_color=(0.24, 0.095, 0.025, 1.0),
        metallic=0.0,
        roughness=0.04,
        specular=0.65,
        coat_weight=1.0,
        coat_roughness=0.02,
    )

    mats = [mat_cream, mat_crimson, mat_foot]
    parts: list[bpy.types.Object] = []

    # 1. Matching saucer (0.195 m diameter, base resting at Z = 0.0)
    # Material indices: 0=cream, 1=crimson rim, 2=foot ring
    saucer_profile = [
        (0.0000, 0.0018, 0),  # underside center
        (0.0480, 0.0018, 0),  # inner foot base
        (0.0500, 0.0000, 2),  # foot ring bottom (touches Y=0)
        (0.0535, 0.0000, 2),  # foot ring outer bottom
        (0.0555, 0.0022, 0),  # foot ring outer transition
        (0.0740, 0.0068, 0),  # lower bowl curve
        (0.0885, 0.0145, 0),  # flared rim underside
        (0.0955, 0.0195, 1),  # outer rolled crimson lip start
        (0.0975, 0.0218, 1),  # outer lip peak
        (0.0962, 0.0235, 1),  # top rolled lip
        (0.0935, 0.0232, 1),  # inner lip crest
        (0.0910, 0.0212, 0),  # inner crimson rim end -> cream
        (0.0780, 0.0140, 0),  # saucer slope
        (0.0560, 0.0072, 0),  # well rim
        (0.0480, 0.0052, 0),  # cup seating well edge
        (0.0000, 0.0050, 0),  # well center
    ]
    saucer = create_lathe_with_materials("Saucer", saucer_profile, mats)
    parts.append(saucer)

    # 2. Vintage Chinese cream-enamel teacup (0.108 m outer rim diameter, seated in saucer well)
    cup_z0 = 0.0051
    cup_profile = [
        (0.0000, cup_z0 + 0.0015, 0),  # underside center
        (0.0365, cup_z0 + 0.0015, 0),  # underside outer
        (0.0385, cup_z0 + 0.0000, 2),  # foot ring bottom
        (0.0410, cup_z0 + 0.0000, 2),  # foot ring outer
        (0.0422, cup_z0 + 0.0030, 0),  # lower belly start
        (0.0445, cup_z0 + 0.0180, 0),  # gentle waist
        (0.0485, cup_z0 + 0.0520, 0),  # mid wall
        (0.0512, cup_z0 + 0.0780, 0),  # upper wall
        (0.0522, cup_z0 + 0.0835, 1),  # crimson rim band start
        (0.0548, cup_z0 + 0.0865, 1),  # rolled lip outer
        (0.0545, cup_z0 + 0.0890, 1),  # rolled lip top
        (0.0515, cup_z0 + 0.0892, 1),  # rolled lip inner top
        (0.0492, cup_z0 + 0.0862, 1),  # inner crimson rim
        (0.0484, cup_z0 + 0.0825, 0),  # inner wall cream start
        (0.0450, cup_z0 + 0.0500, 0),  # inner mid wall
        (0.0395, cup_z0 + 0.0160, 0),  # inner lower curve
        (0.0320, cup_z0 + 0.0065, 0),  # inner floor curve
        (0.0000, cup_z0 + 0.0055, 0),  # inner floor center
    ]
    cup = create_lathe_with_materials("Teacup_Body", cup_profile, mats)
    cup.rotation_euler.z = math.radians(-16.0)
    parts.append(cup)

    # 3. Rolled enamel handle (rotated with cup)
    handle = create_handle("Teacup_Handle", mat_cream)
    handle.location.z = cup_z0
    handle.rotation_euler.z = math.radians(-16.0)
    parts.append(handle)

    # 4. Warm oolong tea liquid surface inside the cup
    tea_z = cup_z0 + 0.0710
    tea_profile = [
        (0.0000, tea_z - 0.0004, 0),
        (0.0440, tea_z - 0.0004, 0),
        (0.0472, tea_z + 0.0006, 0),  # subtle meniscus climb at wall
        (0.0472, tea_z + 0.0012, 0),
        (0.0440, tea_z + 0.0002, 0),
        (0.0000, tea_z + 0.0000, 0),
    ]
    tea = create_lathe_with_materials("Teacup_TeaLiquid", tea_profile, [mat_tea])
    parts.append(tea)

    # Flush transforms and normalize pivot: centered X/Y, min Z = 0.0
    bpy.context.view_layer.update()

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

    # Keep saucer centered on X/Y (so cup+saucer sits centered around saucer center)
    offset = Vector((0.0, 0.0, -min_v.z))
    for obj in parts:
        world_with_offset = Matrix.Translation(offset) @ obj.matrix_world
        obj.data.transform(world_with_offset)
        obj.matrix_world = Matrix.Identity(4)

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


def render_preview(path: str) -> None:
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

    world = bpy.data.worlds.new("WarmCozyWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.08, 0.065, 0.052, 1.0)
        bg.inputs["Strength"].default_value = 0.55

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, -0.0001))
    table = bpy.context.active_object
    table.name = "Preview_Tabletop"
    table_mat = make_material(
        "WarmTabletop",
        base_color=(0.30, 0.22, 0.16, 1.0),
        metallic=0.0,
        roughness=0.72,
        specular=0.35,
    )
    table.data.materials.append(table_mat)

    # Warm 2700K key light
    key_data = bpy.data.lights.new(name="WarmLampKey", type="AREA")
    key_data.energy = 11.0
    key_data.color = (1.0, 0.76, 0.48)
    key_data.size = 0.22
    key_obj = bpy.data.objects.new(name="WarmLampKey", object_data=key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (-0.24, -0.20, 0.26)
    direction = Vector((0.0, 0.0, 0.045)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft fill light
    fill_data = bpy.data.lights.new(name="SoftFill", type="AREA")
    fill_data.energy = 4.5
    fill_data.color = (0.95, 0.88, 0.80)
    fill_data.size = 0.38
    fill_obj = bpy.data.objects.new(name="SoftFill", object_data=fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (0.28, -0.22, 0.18)
    direction = Vector((0.0, 0.0, 0.045)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Rim light
    rim_data = bpy.data.lights.new(name="RimLight", type="AREA")
    rim_data.energy = 5.5
    rim_data.color = (1.0, 0.82, 0.60)
    rim_data.size = 0.24
    rim_obj = bpy.data.objects.new(name="RimLight", object_data=rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (0.10, 0.28, 0.18)
    direction = Vector((0.0, 0.0, 0.045)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new(name="PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new(name="PreviewCamera", object_data=cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.18, -0.24, 0.18)
    direction = Vector((0.006, 0.0, 0.042)) - cam_obj.location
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
    parts = build_teacup_set()
    tris = count_triangles(parts)
    export_glb(parts, OUTPUT_GLB)
    ok, msg = verify_glb(OUTPUT_GLB)
    render_preview(OUTPUT_PREVIEW)
    print(f"[enamel_teacup_set_3d] tris={tris} | {msg} | preview={OUTPUT_PREVIEW}")
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
