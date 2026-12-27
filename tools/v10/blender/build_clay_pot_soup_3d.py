"""Deterministic Blender 4.5 LTS builder for clay_pot_soup_3d.

Glaze-lidded Cantonese terracotta sandpot casserole (瓦煲 / 砂锅)
with unglazed sandy terracotta lower belly, glossy chestnut-amber
upper glaze, traditional waist wire band, sculpted side ear handles,
and domed glazed lid with knob & steam vent.

Exports:
  /home/dianrobot/pkson/game/assets/models/v10/clay_pot_soup_3d.glb
Preview:
  /home/dianrobot/pkson/build/v10/glb_previews/clay_pot_soup_3d_preview.png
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

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/clay_pot_soup_3d.glb"
OUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/clay_pot_soup_3d_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.45,
    metallic: float = 0.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.12,
    bump_scale: float = 0.0,
    bump_strength: float = 0.0,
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
    if bump_scale > 0.0 and bump_strength > 0.0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = bump_scale
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.72
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.0012
        nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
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


def create_lathe_object(
    name: str,
    profile: list[tuple[float, float]],
    segments: int,
    material: bpy.types.Material,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> bpy.types.Object:
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []
    for r, z in profile:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    if cap_bottom and profile[0][0] > 1e-5:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile[-1][0] > 1e-5:
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    apply_smooth_and_weighted_normals(obj)
    return obj


def create_ear_handle(
    name: str,
    side_sign: float,
    material: bpy.types.Material,
) -> bpy.types.Object:
    """Create a sculpted Cantonese claypot ear handle on +X or -X."""
    curve_data = bpy.data.curves.new(f"{name}_Curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.resolution_u = 10
    curve_data.bevel_depth = 0.0085
    curve_data.bevel_resolution = 3

    spline = curve_data.splines.new("BEZIER")
    # Arch curving horizontally out from the pot shoulder
    s = side_sign
    pts = [
        ((s * 0.094, -0.026, 0.074), (s * 0.088, -0.028, 0.074), (s * 0.108, -0.024, 0.077)),
        ((s * 0.118, 0.000, 0.080), (s * 0.118, -0.015, 0.080), (s * 0.118, 0.015, 0.080)),
        ((s * 0.094, 0.026, 0.074), (s * 0.108, 0.024, 0.077), (s * 0.088, 0.028, 0.074)),
    ]
    spline.bezier_points.add(len(pts) - 1)
    for idx, (co, hl, hr) in enumerate(pts):
        bp = spline.bezier_points[idx]
        bp.co = co
        bp.handle_left_type = "FREE"
        bp.handle_right_type = "FREE"
        bp.handle_left = hl
        bp.handle_right = hr

    obj = bpy.data.objects.new(name, curve_data)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    mesh_obj = bpy.context.active_object
    mesh_obj.name = name
    # Slightly flatten vertically for sturdy clay lug feel
    for v in mesh_obj.data.vertices:
        dz = v.co.z - 0.077
        v.co.z = 0.077 + dz * 0.72
    mesh_obj.data.materials.append(material)
    apply_smooth_and_weighted_normals(mesh_obj)
    return mesh_obj


def build_clay_pot() -> list[bpy.types.Object]:
    mat_terracotta = make_pbr_material(
        "Clay_RawTerracotta",
        base_color=(0.48, 0.22, 0.12, 1.0),
        roughness=0.82,
        bump_scale=110.0,
        bump_strength=0.16,
    )
    mat_glaze = make_pbr_material(
        "Glaze_ChestnutBrown",
        base_color=(0.17, 0.062, 0.028, 1.0),
        roughness=0.18,
        coat_weight=0.50,
        coat_roughness=0.10,
    )
    mat_rim_cream = make_pbr_material(
        "Clay_RimBuff",
        base_color=(0.66, 0.50, 0.34, 1.0),
        roughness=0.72,
    )
    mat_wire = make_pbr_material(
        "Metal_IronWire",
        base_color=(0.32, 0.30, 0.28, 1.0),
        roughness=0.42,
        metallic=0.82,
    )

    segs = 40
    objs: list[bpy.types.Object] = []

    # 1. Unglazed sandy terracotta lower belly & foot ring (resting cleanly at Z = 0.0)
    objs.append(
        create_lathe_object(
            "Pot_Terracotta_Base",
            [
                (0.058, 0.002),
                (0.068, 0.000),
                (0.075, 0.000),
                (0.084, 0.006),
                (0.094, 0.018),
                (0.101, 0.035),
                (0.103, 0.052),
                (0.102, 0.058),
            ],
            segs,
            mat_terracotta,
            cap_bottom=True,
            cap_top=False,
        )
    )

    # 2. Glazed chestnut-brown upper shoulder, rolled lip, and inner rim seat
    objs.append(
        create_lathe_object(
            "Pot_Glazed_Upper",
            [
                (0.1025, 0.055),
                (0.1032, 0.064),
                (0.1015, 0.076),
                (0.0985, 0.086),
                (0.1020, 0.092),
                (0.1022, 0.096),
                (0.0965, 0.097),
                (0.0905, 0.092),
                (0.0885, 0.084),
            ],
            segs,
            mat_glaze,
            cap_bottom=False,
            cap_top=True,
        )
    )

    # 3. Traditional Cantonese sandpot waist reinforcement wire band
    objs.append(
        create_lathe_object(
            "Pot_Wire_Band",
            [
                (0.1025, 0.0532),
                (0.1046, 0.0542),
                (0.1048, 0.0558),
                (0.1025, 0.0568),
            ],
            segs,
            mat_wire,
            cap_bottom=False,
            cap_top=False,
        )
    )

    # 4. Sculpted glazed side ear handles (+X and -X)
    objs.append(create_ear_handle("Ear_Handle_R", 1.0, mat_glaze))
    objs.append(create_ear_handle("Ear_Handle_L", -1.0, mat_glaze))

    # 5. Lid unglazed buff clay seating flange
    objs.append(
        create_lathe_object(
            "Lid_Clay_Rim",
            [
                (0.0890, 0.090),
                (0.0965, 0.094),
                (0.0972, 0.0975),
                (0.0958, 0.1005),
            ],
            segs,
            mat_rim_cream,
            cap_bottom=True,
            cap_top=False,
        )
    )

    # 6. Domed glossy chestnut-brown glazed lid
    objs.append(
        create_lathe_object(
            "Lid_Glazed_Dome",
            [
                (0.0962, 0.0995),
                (0.0920, 0.1065),
                (0.0810, 0.1145),
                (0.0640, 0.1215),
                (0.0440, 0.1258),
                (0.0240, 0.1280),
                (0.0120, 0.1285),
            ],
            segs,
            mat_glaze,
            cap_bottom=False,
            cap_top=True,
        )
    )

    # 7. Plump clay lid knob
    objs.append(
        create_lathe_object(
            "Lid_Knob",
            [
                (0.0115, 0.127),
                (0.0100, 0.132),
                (0.0165, 0.136),
                (0.0185, 0.141),
                (0.0160, 0.145),
                (0.0085, 0.1465),
            ],
            28,
            mat_glaze,
            cap_bottom=False,
            cap_top=True,
        )
    )

    # 8. Small recessed brass/iron steam vent grommet on the lid dome
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16,
        radius=0.0042,
        depth=0.0035,
        location=(0.040, -0.022, 0.1255),
        rotation=Euler((math.radians(11.0), math.radians(18.0), 0.0), "XYZ"),
    )
    vent = bpy.context.active_object
    vent.name = "Lid_Steam_Vent"
    vent.data.materials.append(mat_wire)
    apply_smooth_and_weighted_normals(vent)
    objs.append(vent)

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

    target = Vector((0.0, 0.0, 0.072))
    add_area_light("Key_2700K", (0.40, -0.45, 0.48), target, 18.0, (1.0, 0.78, 0.56), 0.42)
    add_area_light("Fill_Warm", (-0.48, -0.32, 0.30), target, 7.0, (1.0, 0.86, 0.72), 0.58)
    add_area_light("Rim_Warm", (-0.20, 0.48, 0.42), target, 14.0, (1.0, 0.80, 0.60), 0.36)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_loc = Vector((0.20, -0.36, 0.22))
    cam_obj.location = cam_loc
    cam_obj.rotation_euler = (Vector((0.0, 0.0, 0.070)) - cam_loc).to_track_quat("-Z", "Y").to_euler()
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
    build_clay_pot()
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
