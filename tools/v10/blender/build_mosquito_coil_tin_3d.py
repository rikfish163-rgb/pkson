"""Deterministic Blender 4.5.18 LTS builder for mosquito_coil_tin_3d.glb.

Cozy contemporary Chinese-realism tabletop prop:
- Retro sage-green & cream round metal mosquito coil tin with rolled tinplate seams
- Embossed cream & muted-brass decorative rings on the slightly ajar lid (zero text)
- Authentic spiral dark-moss mosquito coil nestled inside on a tiny tinplate stand
- Normalized real-world tabletop scale (~0.195 m span), centered X/Z, resting at Y = 0
"""

from __future__ import annotations

import math
import os
import struct
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

OUTPUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/mosquito_coil_tin_3d.glb"
OUTPUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/mosquito_coil_tin_3d_preview.png"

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


def create_mosquito_coil(
    name: str,
    material: bpy.types.Material,
    z_center: float,
    turns: float = 4.2,
    r_start: float = 0.011,
    r_end: float = 0.064,
    half_w: float = 0.0029,
    half_h: float = 0.0022,
    steps: int = 140,
) -> bpy.types.Object:
    """Create a classic rectangular-beveled Archimedean spiral mosquito coil."""
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []

    # 8-point chamfered rectangular cross-section (radial_offset, z_offset)
    cham = 0.00055
    sec = [
        (-half_w + cham, -half_h),
        (half_w - cham, -half_h),
        (half_w, -half_h + cham),
        (half_w, half_h - cham),
        (half_w - cham, half_h),
        (-half_w + cham, half_h),
        (-half_w, half_h - cham),
        (-half_w, -half_h + cham),
    ]

    for i in range(steps + 1):
        t = i / steps
        ang = t * turns * 2.0 * math.pi
        r = r_start + (r_end - r_start) * t
        ca, sa = math.cos(ang), math.sin(ang)
        center = Vector((r * ca, r * sa, z_center))
        radial = Vector((ca, sa, 0.0))
        up = Vector((0.0, 0.0, 1.0))

        ring = []
        for dr, dz in sec:
            ring.append(bm.verts.new(center + radial * dr + up * dz))
        rings.append(ring)

    n_sec = len(sec)
    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(n_sec):
            jn = (j + 1) % n_sec
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))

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


def create_coil_stand(name: str, material: bpy.types.Material, z_base: float) -> bpy.types.Object:
    """Create a tiny folded tinplate triangular stand at the center of the tin."""
    bm = bmesh.new()
    # Flat circular base disc + vertical prong fin
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=20,
        radius1=0.010,
        radius2=0.009,
        depth=0.0012,
        matrix=Matrix.Translation((0.0, 0.0, z_base + 0.0006)),
    )
    # Small upright folded tab
    bmesh.ops.create_cube(
        bm,
        size=1.0,
        matrix=Matrix.Translation((0.0, 0.0, z_base + 0.0075))
        @ Matrix.Diagonal((0.0045, 0.0010, 0.013, 1.0)),
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    shade_smooth(obj)
    return obj


def build_mosquito_coil_tin() -> list[bpy.types.Object]:
    # Nostalgic retro Chinese sage-green & cream tinplate palette
    mat_sage = make_material(
        "RetroSageEnamel",
        base_color=(0.145, 0.255, 0.190, 1.0),
        metallic=0.22,
        roughness=0.30,
        specular=0.52,
        coat_weight=0.45,
        coat_roughness=0.14,
    )
    mat_cream = make_material(
        "VintageCreamEnamel",
        base_color=(0.82, 0.76, 0.63, 1.0),
        metallic=0.10,
        roughness=0.28,
        specular=0.52,
        coat_weight=0.45,
        coat_roughness=0.14,
    )
    mat_brass = make_material(
        "MutedBrassAccent",
        base_color=(0.60, 0.44, 0.18, 1.0),
        metallic=0.82,
        roughness=0.30,
        specular=0.60,
    )
    mat_tin = make_material(
        "BrushedTinInterior",
        base_color=(0.54, 0.53, 0.50, 1.0),
        metallic=0.86,
        roughness=0.34,
        specular=0.60,
    )
    mat_coil = make_material(
        "MosquitoCoilMatte",
        base_color=(0.080, 0.120, 0.072, 1.0),
        metallic=0.0,
        roughness=0.88,
        specular=0.20,
    )

    # Material slots: 0=sage, 1=cream, 2=brass, 3=tin
    mats = [mat_sage, mat_cream, mat_brass, mat_tin]
    parts: list[bpy.types.Object] = []

    # 1. Round metal tin base (0.155 m diameter, 0.044 m tall, resting at Z=0)
    base_profile = [
        (0.0000, 0.0018, 3),  # recessed bare tinplate underside
        (0.0700, 0.0018, 3),
        (0.0730, 0.0000, 3),  # bottom rolled bead touching Z=0
        (0.0762, 0.0000, 3),
        (0.0778, 0.0016, 3),
        (0.0778, 0.0036, 0),  # outer lower sage body
        (0.0772, 0.0055, 0),
        (0.0772, 0.0145, 2),  # subtle brass pinstripe near base
        (0.0772, 0.0165, 1),  # cream belly band
        (0.0772, 0.0290, 2),  # upper brass pinstripe
        (0.0772, 0.0310, 0),  # upper sage shoulder
        (0.0772, 0.0350, 3),  # step-in bare tinplate lid collar
        (0.0752, 0.0362, 3),
        (0.0752, 0.0428, 3),  # top rolled rim
        (0.0742, 0.0440, 3),
        (0.0728, 0.0434, 3),  # inner wall
        (0.0728, 0.0042, 3),  # inner tin floor
        (0.0000, 0.0040, 3),
    ]
    tin_base = create_lathe_with_materials("Tin_Base", base_profile, mats)
    parts.append(tin_base)

    # 2. Stacked mosquito coils nestled inside (2 coils for rich depth) + center stand
    stand = create_coil_stand("Coil_TinStand", mat_tin, z_base=0.0041)
    parts.append(stand)

    coil_bottom = create_mosquito_coil(
        "Mosquito_Coil_Lower",
        material=mat_coil,
        z_center=0.0175,
        turns=4.0,
        r_start=0.012,
        r_end=0.063,
    )
    coil_bottom.rotation_euler.z = math.radians(25.0)
    parts.append(coil_bottom)

    coil_top = create_mosquito_coil(
        "Mosquito_Coil_Upper",
        material=mat_coil,
        z_center=0.0255,
        turns=4.2,
        r_start=0.011,
        r_end=0.064,
    )
    coil_top.rotation_euler.z = math.radians(-18.0)
    parts.append(coil_top)

    # 3. Retro sage-green & cream embossed lid (resting slightly ajar on top-right of the tin)
    # Material slots: 0=sage, 1=cream, 2=brass, 3=tin
    lid_profile = [
        (0.0000, 0.0118, 3),  # inner underside center
        (0.0762, 0.0118, 3),  # inner roof
        (0.0772, 0.0108, 3),  # inner skirt
        (0.0772, 0.0012, 3),  # skirt bottom rolled lip
        (0.0786, 0.0000, 3),
        (0.0802, 0.0012, 0),  # outer rolled lip -> sage skirt
        (0.0796, 0.0030, 0),
        (0.0796, 0.0122, 0),  # outer skirt top
        (0.0782, 0.0144, 0),  # lid shoulder chamfer
        (0.0745, 0.0148, 0),  # outer sage rim
        (0.0670, 0.0148, 2),  # embossed outer brass decorative ring
        (0.0650, 0.0156, 2),
        (0.0630, 0.0148, 1),  # wide vintage cream field
        (0.0520, 0.0148, 0),  # inner sage ring accent
        (0.0480, 0.0155, 0),
        (0.0450, 0.0148, 1),  # cream center medallion
        (0.0260, 0.0148, 2),  # small brass center ring
        (0.0245, 0.0154, 2),
        (0.0230, 0.0148, 0),  # sage center dot medallion (no text!)
        (0.0000, 0.0148, 0),
    ]
    tin_lid = create_lathe_with_materials("Tin_Lid", lid_profile, mats)
    # Position lid slightly ajar: shifted +X/-Y and gently resting angled on the tin rim
    tin_lid.location = (0.042, 0.026, 0.0365)
    tin_lid.rotation_euler = Euler((math.radians(-6.5), math.radians(10.5), math.radians(-14.0)), "XYZ")
    parts.append(tin_lid)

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

    center_x = 0.5 * (min_v.x + max_v.x)
    center_y = 0.5 * (min_v.y + max_v.y)
    offset = Vector((-center_x, -center_y, -min_v.z))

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
        bg.inputs["Color"].default_value = (0.075, 0.062, 0.050, 1.0)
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
    key_data.energy = 11.5
    key_data.color = (1.0, 0.76, 0.48)
    key_data.size = 0.22
    key_obj = bpy.data.objects.new(name="WarmLampKey", object_data=key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (-0.24, -0.22, 0.28)
    direction = Vector((0.0, 0.0, 0.025)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft fill light
    fill_data = bpy.data.lights.new(name="SoftFill", type="AREA")
    fill_data.energy = 4.5
    fill_data.color = (0.95, 0.88, 0.80)
    fill_data.size = 0.36
    fill_obj = bpy.data.objects.new(name="SoftFill", object_data=fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (0.28, -0.20, 0.20)
    direction = Vector((0.0, 0.0, 0.025)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Warm rim light
    rim_data = bpy.data.lights.new(name="RimLight", type="AREA")
    rim_data.energy = 5.5
    rim_data.color = (1.0, 0.82, 0.60)
    rim_data.size = 0.24
    rim_obj = bpy.data.objects.new(name="RimLight", object_data=rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (0.08, 0.28, 0.20)
    direction = Vector((0.0, 0.0, 0.025)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Elevated 3/4 camera so both the ajar embossed lid AND the spiral coil inside are clearly visible
    cam_data = bpy.data.cameras.new(name="PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new(name="PreviewCamera", object_data=cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (-0.16, -0.24, 0.22)
    direction = Vector((0.0, 0.0, 0.024)) - cam_obj.location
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
    parts = build_mosquito_coil_tin()
    tris = count_triangles(parts)
    export_glb(parts, OUTPUT_GLB)
    ok, msg = verify_glb(OUTPUT_GLB)
    render_preview(OUTPUT_PREVIEW)
    print(f"[mosquito_coil_tin_3d] tris={tris} | {msg} | preview={OUTPUT_PREVIEW}")
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
