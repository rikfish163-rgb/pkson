"""Deterministic Blender 4.5 LTS builder for ceramic_incense_holder_3d.

Celadon boat-shaped ceramic incense tray with unglazed stoneware foot,
antique-brass incense socket, warm sandalwood incense stick with subtle
ember & ash tip, and a small fallen ash bed along the channel.

Exports:
  /home/dianrobot/pkson/game/assets/models/v10/ceramic_incense_holder_3d.glb
Preview:
  /home/dianrobot/pkson/build/v10/glb_previews/ceramic_incense_holder_3d_preview.png
"""

from __future__ import annotations

import json
import math
import os
import struct
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/ceramic_incense_holder_3d.glb"
OUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/ceramic_incense_holder_3d_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.45,
    metallic: float = 0.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.10,
    emission_color: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs and coat_weight > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if emission_color is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_color
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def apply_smooth_and_weighted_normals(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 50


def create_celadon_boat_tray(
    mat_celadon: bpy.types.Material,
    mat_foot: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Create a sculpted leaf/boat-shaped celadon ceramic tray resting at Z = 0.0."""
    objs: list[bpy.types.Object] = []
    bm = bmesh.new()

    # Longitudinal stations u in [-1, 1] along X = [-0.118, +0.118]
    u_steps = 28
    # Cross-section stations around closed hull profile (outer bottom -> outer rim -> inner rim -> inner floor)
    # 12 cross-section points symmetric around Y = 0
    # Normalized cross-section (ny in [-1, 1], nz_outer_or_inner)
    sec_pts = [
        (0.00, 0.000),   # 0: outer bottom center
        (0.42, 0.001),   # 1: outer foot edge +Y
        (0.78, 0.008),   # 2: outer belly +Y
        (0.98, 0.017),   # 3: outer rim +Y
        (1.00, 0.020),   # 4: rim crest +Y
        (0.88, 0.021),   # 5: inner rim +Y
        (0.55, 0.012),   # 6: inner slope +Y
        (0.00, 0.0075),  # 7: inner channel center
        (-0.55, 0.012),  # 8: inner slope -Y
        (-0.88, 0.021),  # 9: inner rim -Y
        (-1.00, 0.020),  # 10: rim crest -Y
        (-0.98, 0.017),  # 11: outer rim -Y
        (-0.78, 0.008),  # 12: outer belly -Y
        (-0.42, 0.001),  # 13: outer foot edge -Y
    ]
    n_sec = len(sec_pts)
    rings: list[list[bmesh.types.BMVert]] = []

    half_len = 0.118
    max_half_w = 0.028

    for ui in range(u_steps + 1):
        u = -1.0 + 2.0 * (ui / u_steps)
        x = u * half_len
        # Smooth boat taper (pointed-oval ends)
        w_env = max(0.06, math.sin(math.acos(max(-0.998, min(0.998, u)))) ** 0.85)
        # Gentle upturned prow lift near both ends (|u| > 0.45)
        prow_lift = 0.0125 * (max(0.0, abs(u) - 0.35) / 0.65) ** 2.1
        # Flat resting base zone in middle |u| <= 0.45 so base rests cleanly at Z = 0.0
        ring = []
        for ny, nz in sec_pts:
            y = ny * max_half_w * w_env
            # Scale height slightly near the tip while keeping smooth crest
            z = nz * (0.72 + 0.28 * w_env) + prow_lift
            if abs(u) <= 0.45 and abs(ny) <= 0.43 and nz <= 0.002:
                z = 0.000
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for ui in range(u_steps):
        r0 = rings[ui]
        r1 = rings[ui + 1]
        for si in range(n_sec):
            sj = (si + 1) % n_sec
            bm.faces.new((r0[si], r1[si], r1[sj], r0[sj]))

    # Cap both prow tips cleanly
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Celadon_Boat_Tray")
    bm.to_mesh(mesh)
    bm.free()

    tray = bpy.data.objects.new("Celadon_Boat_Tray", mesh)
    bpy.context.collection.objects.link(tray)
    tray.data.materials.append(mat_celadon)
    apply_smooth_and_weighted_normals(tray)
    objs.append(tray)

    # Subtle unglazed stoneware foot oval underneath (Z = 0.000..0.0018)
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.015, depth=0.0016, location=(0.0, 0.0, 0.0008))
    foot = bpy.context.active_object
    foot.name = "Tray_Stoneware_Foot"
    foot.scale = (3.4, 0.85, 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    foot.data.materials.append(mat_foot)
    apply_smooth_and_weighted_normals(foot)
    objs.append(foot)

    return objs


def create_socket_and_stick(
    mat_brass: bpy.types.Material,
    mat_bamboo: bpy.types.Material,
    mat_sandalwood: bpy.types.Material,
    mat_ash: bpy.types.Material,
    mat_ember: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Create antique-brass incense socket, angled sandalwood stick, ash tip & fallen ash bed."""
    objs: list[bpy.types.Object] = []

    # 1. Brass teardrop/bud socket nestled inside the right prow
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=20,
        ring_count=12,
        radius=0.0075,
        location=(0.078, 0.0, 0.0135),
    )
    sock = bpy.context.active_object
    sock.name = "Incense_Brass_Socket"
    sock.scale = (1.15, 0.92, 0.85)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    sock.data.materials.append(mat_brass)
    apply_smooth_and_weighted_normals(sock)
    objs.append(sock)

    # 2. Angled incense stick emerging from socket at +X toward -X
    # Angle: 19 degrees above -X axis
    elev = math.radians(19.0)
    origin = Vector((0.078, 0.0, 0.0145))
    dir_vec = Vector((-math.cos(elev), 0.0, math.sin(elev))).normalized()

    def add_stick_segment(
        name: str,
        t0: float,
        t1: float,
        radius: float,
        material: bpy.types.Material,
    ) -> bpy.types.Object:
        seg_len = t1 - t0
        mid = origin + dir_vec * ((t0 + t1) * 0.5)
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=14,
            radius=radius,
            depth=seg_len,
            location=mid,
        )
        seg = bpy.context.active_object
        seg.name = name
        seg.rotation_euler = dir_vec.to_track_quat("Z", "Y").to_euler()
        seg.data.materials.append(material)
        apply_smooth_and_weighted_normals(seg)
        return seg

    # Bamboo tail stem inside/near socket (0.0 .. 0.028 m)
    objs.append(add_stick_segment("Stick_Bamboo_Tail", 0.000, 0.028, 0.0010, mat_bamboo))
    # Main warm sandalwood incense body (0.027 .. 0.160 m)
    objs.append(add_stick_segment("Stick_Sandalwood_Body", 0.027, 0.160, 0.0016, mat_sandalwood))
    # Warm ember band (0.160 .. 0.163 m)
    objs.append(add_stick_segment("Stick_Warm_Ember", 0.160, 0.163, 0.00155, mat_ember))
    # Soft pale-grey ash tip (0.163 .. 0.172 m)
    objs.append(add_stick_segment("Stick_Ash_Tip", 0.163, 0.172, 0.00145, mat_ash))

    # 3. Small gentle pile of fallen pale ash in the boat channel beneath the tip
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=18,
        ring_count=10,
        radius=0.011,
        location=(-0.056, 0.0, 0.0082),
    )
    ash_bed = bpy.context.active_object
    ash_bed.name = "Fallen_Ash_Bed"
    ash_bed.scale = (2.1, 0.65, 0.18)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    ash_bed.data.materials.append(mat_ash)
    apply_smooth_and_weighted_normals(ash_bed)
    objs.append(ash_bed)

    return objs


def build_incense_holder() -> list[bpy.types.Object]:
    mat_celadon = make_pbr_material(
        "Glaze_Celadon",
        base_color=(0.45, 0.56, 0.47, 1.0),
        roughness=0.18,
        coat_weight=0.55,
        coat_roughness=0.08,
    )
    mat_foot = make_pbr_material(
        "Clay_StonewareFoot",
        base_color=(0.56, 0.46, 0.34, 1.0),
        roughness=0.80,
    )
    mat_brass = make_pbr_material(
        "Metal_AntiqueBrass",
        base_color=(0.64, 0.47, 0.20, 1.0),
        roughness=0.34,
        metallic=0.84,
    )
    mat_bamboo = make_pbr_material(
        "Wood_BambooCore",
        base_color=(0.68, 0.54, 0.32, 1.0),
        roughness=0.62,
    )
    mat_sandalwood = make_pbr_material(
        "Incense_Sandalwood",
        base_color=(0.38, 0.21, 0.10, 1.0),
        roughness=0.86,
    )
    mat_ash = make_pbr_material(
        "Incense_Ash",
        base_color=(0.62, 0.60, 0.56, 1.0),
        roughness=0.92,
    )
    mat_ember = make_pbr_material(
        "Incense_Ember",
        base_color=(0.82, 0.24, 0.06, 1.0),
        roughness=0.60,
        emission_color=(1.0, 0.34, 0.08, 1.0),
        emission_strength=2.2,
    )

    objs: list[bpy.types.Object] = []
    objs.extend(create_celadon_boat_tray(mat_celadon, mat_foot))
    objs.extend(create_socket_and_stick(mat_brass, mat_bamboo, mat_sandalwood, mat_ash, mat_ember))
    return objs


def export_glb(filepath: str) -> None:
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=True,
    )


def render_preview(filepath: str) -> None:
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.filepath = filepath
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.22, depth=0.012, location=(0.0, 0.0, -0.006))
    table = bpy.context.active_object
    table.data.materials.append(make_pbr_material("Table_WarmOak", (0.28, 0.18, 0.11, 1.0), roughness=0.65))

    def add_area_light(name: str, loc: tuple[float, float, float], target: Vector, energy: float, color: tuple[float, float, float], size: float) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = (target - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    target = Vector((0.0, 0.0, 0.03))
    add_area_light("Key_2700K", (0.36, -0.42, 0.44), target, 16.0, (1.0, 0.78, 0.56), 0.40)
    add_area_light("Fill_Warm", (-0.42, -0.28, 0.28), target, 6.0, (1.0, 0.86, 0.72), 0.55)
    add_area_light("Rim_Warm", (-0.18, 0.44, 0.38), target, 12.0, (1.0, 0.80, 0.60), 0.34)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_loc = Vector((0.18, -0.29, 0.18))
    cam_obj.location = cam_loc
    cam_obj.rotation_euler = (Vector((-0.005, 0.0, 0.028)) - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath: str) -> tuple[bool, int, int, int]:
    with open(filepath, "rb") as f:
        header = f.read(12)
        if len(header) < 12:
            return False, 0, 0, 0
        magic, ver, length = struct.unpack("<4sII", header)
        clen, _ = struct.unpack("<II", f.read(8))
        j = json.loads(f.read(clen))
        tris = sum(
            j["accessors"][pr["indices"]]["count"] // 3
            for m in j.get("meshes", [])
            for pr in m.get("primitives", [])
        )
        return magic == b"glTF", ver, length, tris


def main() -> None:
    clear_scene()
    build_incense_holder()
    bpy.context.view_layer.update()

    export_glb(OUT_GLB)
    valid, ver, glb_len, tris = verify_glb(OUT_GLB)
    if not valid or ver != 2 or glb_len <= 0:
        print(f"ERROR: Invalid GLB exported at {OUT_GLB}", file=sys.stderr)
        sys.exit(1)

    render_preview(OUT_PREVIEW)
    print(f"GLB_OK path={OUT_GLB} bytes={glb_len} tris={tris} preview={OUT_PREVIEW}")


if __name__ == "__main__":
    main()
