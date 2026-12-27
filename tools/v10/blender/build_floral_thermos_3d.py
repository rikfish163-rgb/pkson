"""Deterministic Blender 4.5 LTS builder for floral_thermos_3d.

Classic vintage Chinese cream-enamel hot-water thermos flask with
terracotta-coral floral band, red/wood handle, tapered spout collar,
and cork-lined cap.

Exports:
  /home/dianrobot/pkson/game/assets/models/v10/floral_thermos_3d.glb
Preview:
  /home/dianrobot/pkson/build/v10/glb_previews/floral_thermos_3d_preview.png
"""

from __future__ import annotations

import math
import os
import struct
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/floral_thermos_3d.glb"
OUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/floral_thermos_3d_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.4,
    metallic: float = 0.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.15,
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
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_cork_material(name: str = "Cork_Natural") -> bpy.types.Material:
    mat = make_pbr_material(
        name=name,
        base_color=(0.38, 0.22, 0.095, 1.0),
        roughness=0.84,
        metallic=0.0,
    )
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 90.0
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.7
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.18
    bump.inputs["Distance"].default_value = 0.0015
    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def apply_smooth_and_weighted_normals(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    mesh = obj.data
    for poly in mesh.polygons:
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
    """Create a closed or open rotational mesh from (radius, z) profile points."""
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []
    for r, z in profile:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            v = bm.verts.new((r * math.cos(ang), r * math.sin(ang), z))
            ring.append(v)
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


def create_spout_collar(material: bpy.types.Material) -> bpy.types.Object:
    """Tapered brushed-steel spout collar with a sculpted pouring lip at +X."""
    segments = 36
    profile = [
        (0.0448, 0.217),
        (0.0445, 0.221),
        (0.0405, 0.232),
        (0.0372, 0.242),
        (0.0398, 0.249),
        (0.0406, 0.252),
        (0.0384, 0.253),
        (0.0358, 0.248),
        (0.0355, 0.236),
    ]
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []
    for ring_idx, (r, z) in enumerate(profile):
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            # Pouring lip flare on +X side (ang near 0) at upper rim rings
            lip_factor = max(0.0, math.cos(ang)) ** 5
            r_local = r
            z_local = z
            if ring_idx in (4, 5, 6):
                r_local += 0.0085 * lip_factor
                z_local += 0.0032 * lip_factor
            elif ring_idx == 3:
                r_local += 0.0035 * lip_factor
            v = bm.verts.new((r_local * math.cos(ang), r_local * math.sin(ang), z_local))
            ring.append(v)
        rings.append(ring)

    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("Spout_Collar")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Spout_Collar", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    apply_smooth_and_weighted_normals(obj)
    return obj


def build_curved_petal(
    bm: bmesh.types.BMVert,
    center_ang: float,
    center_z: float,
    band_r: float,
    length: float,
    width: float,
    tilt_rad: float,
    mat_idx: int,
) -> None:
    """Append a low-poly curved 3D petal/leaf sitting cleanly on the cylindrical band."""
    # Local 2D petal points (u along petal axis, v across width, w radial thickness)
    pts = [
        (0.0, 0.0, 0.0005),
        (length * 0.35, -width * 0.5, 0.0014),
        (length * 0.35, 0.0, 0.0020),
        (length * 0.35, width * 0.5, 0.0014),
        (length * 0.78, -width * 0.36, 0.0013),
        (length * 0.78, 0.0, 0.0018),
        (length * 0.78, width * 0.36, 0.0013),
        (length, 0.0, 0.0006),
    ]
    cos_t = math.cos(tilt_rad)
    sin_t = math.sin(tilt_rad)

    verts = []
    for u, v, w in pts:
        du = u * cos_t - v * sin_t
        dv = u * sin_t + v * cos_t
        ang = center_ang + (du / band_r)
        z = center_z + dv
        r = band_r + w
        verts.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))

    faces_idx = [
        (0, 1, 2),
        (0, 2, 3),
        (1, 4, 5, 2),
        (2, 5, 6, 3),
        (4, 7, 5),
        (5, 7, 6),
    ]
    for f_idx in faces_idx:
        f = bm.faces.new([verts[k] for k in f_idx])
        f.material_index = mat_idx


def create_floral_motifs(
    mat_petal: bpy.types.Material,
    mat_gold: bpy.types.Material,
    mat_leaf: bpy.types.Material,
) -> bpy.types.Object:
    """Create 4 vintage Chinese floral medallions around the terracotta-coral band."""
    bm = bmesh.new()
    band_r = 0.0666
    center_z = 0.140
    # Place at 45, 135, 225, 315 deg so they frame the front/sides and avoid handle at 180 deg
    angles_deg = [45.0, 135.0, 225.0, 315.0]

    for deg in angles_deg:
        base_ang = math.radians(deg)
        # 5 petals around center
        for p in range(5):
            p_ang = math.radians(p * 72.0 + 18.0)
            off_ang = base_ang + (0.0042 * math.cos(p_ang)) / band_r
            off_z = center_z + 0.0042 * math.sin(p_ang)
            build_curved_petal(
                bm=bm,
                center_ang=off_ang,
                center_z=off_z,
                band_r=band_r,
                length=0.0125,
                width=0.0085,
                tilt_rad=p_ang,
                mat_idx=0,
            )

        # 2 sage leaves flanking each blossom
        for side, leaf_tilt in ((-1.0, math.radians(195.0)), (1.0, math.radians(-15.0))):
            leaf_ang = base_ang + (side * 0.0135) / band_r
            leaf_z = center_z - 0.0055
            build_curved_petal(
                bm=bm,
                center_ang=leaf_ang,
                center_z=leaf_z,
                band_r=band_r,
                length=0.0155,
                width=0.0072,
                tilt_rad=leaf_tilt,
                mat_idx=2,
            )

        # Gold center pistil dome (octagonal button)
        pistil_r = 0.0042
        pistil_ring = []
        for k in range(8):
            ka = 2.0 * math.pi * k / 8
            ang = base_ang + (pistil_r * math.cos(ka)) / band_r
            z = center_z + pistil_r * math.sin(ka)
            r = band_r + 0.0018
            pistil_ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        center_v = bm.verts.new(
            ((band_r + 0.0030) * math.cos(base_ang), (band_r + 0.0030) * math.sin(base_ang), center_z)
        )
        for k in range(8):
            f = bm.faces.new((pistil_ring[k], pistil_ring[(k + 1) % 8], center_v))
            f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Floral_Motifs")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Floral_Motifs", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_petal)
    obj.data.materials.append(mat_gold)
    obj.data.materials.append(mat_leaf)
    apply_smooth_and_weighted_normals(obj)
    return obj


def create_handle(
    mat_red: bpy.types.Material,
    mat_wood: bpy.types.Material,
    mat_metal: bpy.types.Material,
) -> list[bpy.types.Object]:
    """Create curved vintage red-bracket & warm-wood side handle on -X."""
    objs: list[bpy.types.Object] = []

    # 1. Curved wood grip using a beveled curve converted to mesh
    curve_data = bpy.data.curves.new("Handle_Wood_Curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.resolution_u = 10
    curve_data.bevel_depth = 0.0072
    curve_data.bevel_resolution = 3

    spline = curve_data.splines.new("BEZIER")
    pts = [
        ((-0.090, 0.0, 0.184), (-0.078, 0.0, 0.184), (-0.104, 0.0, 0.182)),
        ((-0.112, 0.0, 0.120), (-0.112, 0.0, 0.148), (-0.112, 0.0, 0.092)),
        ((-0.090, 0.0, 0.056), (-0.104, 0.0, 0.058), (-0.078, 0.0, 0.056)),
    ]
    spline.bezier_points.add(len(pts) - 1)
    for idx, (co, hl, hr) in enumerate(pts):
        bp = spline.bezier_points[idx]
        bp.co = co
        bp.handle_left_type = "FREE"
        bp.handle_right_type = "FREE"
        bp.handle_left = hl
        bp.handle_right = hr

    curve_obj = bpy.data.objects.new("Handle_Wood_Grip", curve_data)
    bpy.context.collection.objects.link(curve_obj)
    bpy.context.view_layer.objects.active = curve_obj
    curve_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    grip_obj = bpy.context.active_object
    grip_obj.data.materials.append(mat_wood)
    # Slightly flatten grip width along Y for ergonomic feel
    for v in grip_obj.data.vertices:
        v.co.y *= 0.82
    apply_smooth_and_weighted_normals(grip_obj)
    objs.append(grip_obj)

    # 2. Upper and lower red lacquer mounting brackets + metal collar ferrules
    for idx, z_pos in enumerate((0.184, 0.056)):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(-0.076, 0.0, z_pos))
        br = bpy.context.active_object
        br.name = f"Handle_Bracket_{idx}"
        br.scale = (0.032, 0.016, 0.018)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bev = br.modifiers.new(name="Bevel", type="BEVEL")
        bev.width = 0.0025
        bev.segments = 2
        br.data.materials.append(mat_red)
        apply_smooth_and_weighted_normals(br)
        objs.append(br)

        # Metal ferrule ring where wood meets red bracket
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=20,
            radius=0.0086,
            depth=0.008,
            location=(-0.091, 0.0, z_pos),
            rotation=(0.0, math.pi / 2.0, 0.0),
        )
        fer = bpy.context.active_object
        fer.name = f"Handle_Ferrule_{idx}"
        bev_f = fer.modifiers.new(name="Bevel", type="BEVEL")
        bev_f.width = 0.0012
        bev_f.segments = 2
        fer.data.materials.append(mat_metal)
        apply_smooth_and_weighted_normals(fer)
        objs.append(fer)

    return objs


def build_thermos() -> list[bpy.types.Object]:
    mat_cream = make_pbr_material(
        "Enamel_Cream",
        base_color=(0.86, 0.79, 0.65, 1.0),
        roughness=0.28,
        coat_weight=0.25,
        coat_roughness=0.14,
    )
    mat_coral = make_pbr_material(
        "Enamel_CoralBand",
        base_color=(0.52, 0.13, 0.075, 1.0),
        roughness=0.34,
        coat_weight=0.18,
    )
    mat_red = make_pbr_material(
        "Enamel_Red",
        base_color=(0.38, 0.045, 0.035, 1.0),
        roughness=0.30,
        coat_weight=0.22,
    )
    mat_wood = make_pbr_material(
        "Handle_Wood",
        base_color=(0.18, 0.075, 0.032, 1.0),
        roughness=0.52,
    )
    mat_metal = make_pbr_material(
        "Metal_BrushedSteel",
        base_color=(0.74, 0.71, 0.66, 1.0),
        roughness=0.30,
        metallic=0.86,
    )
    mat_gold = make_pbr_material(
        "Trim_AntiqueGold",
        base_color=(0.68, 0.50, 0.22, 1.0),
        roughness=0.32,
        metallic=0.72,
    )
    mat_petal = make_pbr_material(
        "Floral_CreamPetal",
        base_color=(0.92, 0.87, 0.76, 1.0),
        roughness=0.36,
    )
    mat_leaf = make_pbr_material(
        "Floral_SageLeaf",
        base_color=(0.24, 0.34, 0.21, 1.0),
        roughness=0.45,
    )
    mat_cork = make_cork_material("Cork_Natural")

    segs = 36
    objs: list[bpy.types.Object] = []

    # 1. Base foot rim (resting cleanly on Z = 0.0)
    objs.append(
        create_lathe_object(
            "Base_Foot_Rim",
            [
                (0.056, 0.002),
                (0.064, 0.000),
                (0.0672, 0.000),
                (0.0678, 0.004),
                (0.0672, 0.012),
                (0.0655, 0.015),
            ],
            segs,
            mat_metal,
        )
    )

    # 2. Main Cream-Enamel Body + Shoulder
    objs.append(
        create_lathe_object(
            "Body_Cream_Enamel",
            [
                (0.0645, 0.012),
                (0.0660, 0.018),
                (0.0660, 0.194),
                (0.0648, 0.200),
                (0.0595, 0.208),
                (0.0510, 0.215),
                (0.0445, 0.219),
            ],
            segs,
            mat_cream,
        )
    )

    # 3. Terracotta-Coral Floral Band + Gold Trim Rings
    objs.append(
        create_lathe_object(
            "Floral_Band_Coral",
            [
                (0.0659, 0.108),
                (0.0666, 0.110),
                (0.0666, 0.170),
                (0.0659, 0.172),
            ],
            segs,
            mat_coral,
            cap_bottom=False,
            cap_top=False,
        )
    )
    for idx, z_ring in enumerate((0.108, 0.172)):
        objs.append(
            create_lathe_object(
                f"Band_Gold_Trim_{idx}",
                [
                    (0.0659, z_ring - 0.0022),
                    (0.0672, z_ring - 0.0012),
                    (0.0672, z_ring + 0.0012),
                    (0.0659, z_ring + 0.0022),
                ],
                segs,
                mat_gold,
                cap_bottom=False,
                cap_top=False,
            )
        )

    # 4. 3D Floral Medallions on the Band
    objs.append(create_floral_motifs(mat_petal, mat_gold, mat_leaf))

    # 5. Tapered Spout Collar
    objs.append(create_spout_collar(mat_metal))

    # 6. Cork Stopper / Lining visible between collar and cap
    objs.append(
        create_lathe_object(
            "Cork_Liner_Stopper",
            [
                (0.0335, 0.244),
                (0.0352, 0.251),
                (0.0365, 0.259),
                (0.0362, 0.265),
                (0.0342, 0.267),
            ],
            32,
            mat_cork,
        )
    )

    # 7. Red Enamel Cup-Cap + Metal Lower Rim
    objs.append(
        create_lathe_object(
            "Cap_Metal_Rim",
            [
                (0.0360, 0.261),
                (0.0402, 0.261),
                (0.0406, 0.264),
                (0.0402, 0.266),
            ],
            segs,
            mat_metal,
            cap_top=False,
        )
    )
    objs.append(
        create_lathe_object(
            "Cap_Red_Enamel",
            [
                (0.0402, 0.265),
                (0.0398, 0.278),
                (0.0384, 0.295),
                (0.0362, 0.300),
                (0.0310, 0.302),
                (0.0150, 0.302),
            ],
            segs,
            mat_red,
            cap_bottom=False,
        )
    )

    # 8. Side Handle (Red Brackets + Ferrules + Wood Grip)
    objs.extend(create_handle(mat_red, mat_wood, mat_metal))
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


def count_scene_tris() -> int:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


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

    # Warm 2700K turntable backdrop
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    # Subtle warm tabletop disk
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.22, depth=0.012, location=(0.0, 0.0, -0.006))
    table = bpy.context.active_object
    table.data.materials.append(
        make_pbr_material("Table_WarmOak", (0.28, 0.18, 0.11, 1.0), roughness=0.65)
    )

    # 3-point warm 2700K studio lighting
    def add_area_light(name: str, loc: tuple[float, float, float], target: Vector, energy: float, color: tuple[float, float, float], size: float) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        direction = target - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    target = Vector((0.0, 0.0, 0.15))
    add_area_light("Key_2700K", (0.48, -0.52, 0.56), target, 16.0, (1.0, 0.78, 0.56), 0.45)
    add_area_light("Fill_Warm", (-0.55, -0.35, 0.35), target, 6.0, (1.0, 0.86, 0.72), 0.65)
    add_area_light("Rim_Warm", (-0.25, 0.55, 0.50), target, 12.0, (1.0, 0.80, 0.60), 0.40)

    # Camera framed at 3/4 view showing floral band, handle, spout lip, and cork-lined cap
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_loc = Vector((0.26, -0.44, 0.25))
    cam_obj.location = cam_loc
    cam_obj.rotation_euler = (Vector((-0.015, 0.0, 0.155)) - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def verify_glb_header(filepath: str) -> tuple[bool, int, int]:
    with open(filepath, "rb") as f:
        header = f.read(12)
        if len(header) < 12:
            return False, 0, 0
        magic, version, length = struct.unpack("<4sII", header)
        return magic == b"glTF", version, length


def main() -> None:
    clear_scene()
    build_thermos()
    bpy.context.view_layer.update()

    tris = count_scene_tris()
    export_glb(OUT_GLB)
    valid, ver, glb_len = verify_glb_header(OUT_GLB)
    if not valid or ver != 2 or glb_len <= 0:
        print(f"ERROR: Invalid GLB exported at {OUT_GLB}", file=sys.stderr)
        sys.exit(1)

    render_preview(OUT_PREVIEW)
    print(f"GLB_OK path={OUT_GLB} bytes={glb_len} tris={tris} preview={OUT_PREVIEW}")


if __name__ == "__main__":
    main()
