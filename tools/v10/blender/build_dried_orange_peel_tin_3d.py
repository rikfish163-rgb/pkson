"""Build diorama prop: dried_orange_peel_tin_3d.

Small vintage glazed ceramic chenpi (dried tangerine peel) jar with turned
wooden lid and curled dried peels resting beside it.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/dried_orange_peel_tin_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/dried_orange_peel_tin_3d_preview.png
"""

from __future__ import annotations

import math
import os
import struct
import bpy
import bmesh
from mathutils import Euler, Vector


OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/dried_orange_peel_tin_3d.glb"
OUT_PNG = "/home/dianrobot/pkson/build/v10/glb_previews/dried_orange_peel_tin_3d_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs() -> None:
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)


def create_material(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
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
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = coat_roughness

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def set_smooth(obj: bpy.types.Object) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_bevel(obj: bpy.types.Object, width: float = 0.001, segments: int = 2) -> None:
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)


def make_lathe(
    name: str,
    profile_rz: list[tuple[float, float]],
    segments: int,
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()

    rings: list[list[bmesh.types.BMVert]] = []
    for r, z in profile_rz:
        ring = []
        for s in range(segments):
            ang = 2.0 * math.pi * s / segments
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segments):
            sn = (s + 1) % segments
            bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])

    if cap_bottom and profile_rz[0][0] > 1e-5:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top and profile_rz[-1][0] > 1e-5:
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    set_smooth(obj)
    return obj


def make_swept_tube(
    name: str,
    spine: list[Vector],
    radius: float,
    ring_segs: int,
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    cap_ends: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []

    for i, pt in enumerate(spine):
        if i == 0:
            tangent = (spine[1] - pt).normalized()
        elif i == len(spine) - 1:
            tangent = (pt - spine[i - 1]).normalized()
        else:
            tangent = (spine[i + 1] - spine[i - 1]).normalized()

        ref = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        side = tangent.cross(ref).normalized()
        normal = side.cross(tangent).normalized()

        ring = []
        for s in range(ring_segs):
            ang = 2.0 * math.pi * s / ring_segs
            v_pos = pt + normal * (radius * math.cos(ang)) + side * (radius * math.sin(ang))
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(ring_segs):
            sn = (s + 1) % ring_segs
            bm.faces.new([r0[s], r1[s], r1[sn], r0[sn]])

    if cap_ends:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    set_smooth(obj)
    return obj


def make_curled_chenpi_petal(
    name: str,
    length: float,
    width: float,
    thickness: float,
    curl_angle: float,
    cup_depth: float,
    location: tuple[float, float, float],
    rotation_deg: tuple[float, float, float],
    mat_outer: bpy.types.Material,
    mat_pith: bpy.types.Material,
    collection: bpy.types.Collection,
) -> bpy.types.Object:
    """Create a thick, naturally curled dried tangerine peel petal with dual outer/pith materials."""
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()

    nu, nv = 12, 8
    top_grid: list[list[bmesh.types.BMVert]] = []
    bot_grid: list[list[bmesh.types.BMVert]] = []

    for iu in range(nu + 1):
        u = iu / nu  # 0 .. 1 along petal length
        # Tapered almond/petal width profile
        w_local = width * math.sin(math.pi * (0.08 + 0.84 * u)) ** 0.75
        # Longitudinal curl along an arc + organic wave
        theta = (u - 0.5) * curl_angle
        radius_curl = length / max(curl_angle, 0.2)
        cx = radius_curl * math.sin(theta)
        cz = radius_curl * (1.0 - math.cos(theta)) + 0.0018 * math.sin(u * math.pi * 2.5)

        t_row: list[bmesh.types.BMVert] = []
        b_row: list[bmesh.types.BMVert] = []
        for iv in range(nv + 1):
            v = (iv / nv) * 2.0 - 1.0  # -1 .. 1 across width
            y = v * 0.5 * w_local
            # Transverse cupping (edges curl upward toward inner pith)
            cup = cup_depth * (v * v) * math.sin(math.pi * u)
            # Local normal approx
            nx = -math.sin(theta)
            nz = math.cos(theta)

            p_inner = Vector((cx + nx * (0.5 * thickness), y, cz + cup + nz * (0.5 * thickness)))
            p_outer = Vector((cx - nx * (0.5 * thickness), y, cz + cup - nz * (0.5 * thickness)))
            t_row.append(bm.verts.new(p_inner))
            b_row.append(bm.verts.new(p_outer))
        top_grid.append(t_row)
        bot_grid.append(b_row)

    # Material slot 0 = outer dried rind, slot 1 = inner cream pith
    for iu in range(nu):
        for iv in range(nv):
            f_in = bm.faces.new([
                top_grid[iu][iv],
                top_grid[iu + 1][iv],
                top_grid[iu + 1][iv + 1],
                top_grid[iu][iv + 1],
            ])
            f_in.material_index = 1

            f_out = bm.faces.new([
                bot_grid[iu][iv],
                bot_grid[iu][iv + 1],
                bot_grid[iu + 1][iv + 1],
                bot_grid[iu + 1][iv],
            ])
            f_out.material_index = 0

    # Stitch perimeter rim
    for iu in range(nu):
        f1 = bm.faces.new([top_grid[iu][0], bot_grid[iu][0], bot_grid[iu + 1][0], top_grid[iu + 1][0]])
        f1.material_index = 0
        f2 = bm.faces.new([top_grid[iu][nv], top_grid[iu + 1][nv], bot_grid[iu + 1][nv], bot_grid[iu][nv]])
        f2.material_index = 0
    for iv in range(nv):
        f3 = bm.faces.new([top_grid[0][iv], top_grid[0][iv + 1], bot_grid[0][iv + 1], bot_grid[0][iv]])
        f3.material_index = 0
        f4 = bm.faces.new([top_grid[nu][iv], bot_grid[nu][iv], bot_grid[nu][iv + 1], top_grid[nu][iv + 1]])
        f4.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler([math.radians(a) for a in rotation_deg], "XYZ")
    obj.data.materials.append(mat_outer)
    obj.data.materials.append(mat_pith)
    collection.objects.link(obj)
    set_smooth(obj)
    return obj


def build_prop() -> tuple[list[bpy.types.Object], int]:
    ensure_dirs()
    clear_scene()

    col = bpy.data.collections.new("DriedOrangePeelTin")
    bpy.context.scene.collection.children.link(col)

    # Warm grounded Chinese everyday ceramic/oak/chenpi palette (proper linear RGB)
    mat_clay_foot = create_material("Mat_Unglazed_Clay", (0.28, 0.18, 0.11, 1.0), roughness=0.82)
    mat_glaze_jar = create_material(
        "Mat_Ceramic_Honey_Glaze",
        (0.24, 0.095, 0.038, 1.0),
        roughness=0.18,
        coat_weight=0.50,
        coat_roughness=0.08,
    )
    mat_glaze_band = create_material(
        "Mat_Ceramic_Cream_Glaze",
        (0.62, 0.54, 0.40, 1.0),
        roughness=0.22,
        coat_weight=0.45,
        coat_roughness=0.10,
    )
    mat_wood_lid = create_material("Mat_Warm_Oak_Lid", (0.17, 0.08, 0.03, 1.0), roughness=0.44)
    mat_twine = create_material("Mat_Hemp_Twine", (0.36, 0.26, 0.14, 1.0), roughness=0.88)
    mat_kraft_tag = create_material("Mat_Kraft_Tag", (0.48, 0.36, 0.21, 1.0), roughness=0.82)
    mat_peel_outer = create_material("Mat_Chenpi_Outer", (0.15, 0.038, 0.008, 1.0), roughness=0.58)
    mat_peel_pith = create_material("Mat_Chenpi_Pith", (0.50, 0.34, 0.16, 1.0), roughness=0.82)

    jar_x, jar_y = -0.026, 0.006

    # 1. Unglazed stoneware foot ring (Z = 0.0 .. 0.011)
    make_lathe(
        "Jar_Clay_Foot",
        [
            (0.036, 0.000),
            (0.041, 0.000),
            (0.043, 0.004),
            (0.045, 0.011),
            (0.034, 0.011),
        ],
        segments=36,
        mat=mat_clay_foot,
        collection=col,
        location=(jar_x, jar_y, 0.0),
    )

    # 2. Glazed Ceramic Chenpi Jar Body (Z = 0.010 .. 0.118)
    make_lathe(
        "Jar_Glazed_Body",
        [
            (0.0448, 0.010),
            (0.0520, 0.024),
            (0.0565, 0.046),
            (0.0570, 0.068),
            (0.0535, 0.088),
            (0.0450, 0.102),
            (0.0385, 0.108),
            (0.0385, 0.116),
            (0.0415, 0.119),
            (0.0360, 0.119),
            (0.0340, 0.112),
        ],
        segments=40,
        mat=mat_glaze_jar,
        collection=col,
        location=(jar_x, jar_y, 0.0),
        cap_bottom=False,
        cap_top=False,
    )

    # Decorative dipped warm cream-glaze shoulder collar band
    make_lathe(
        "Jar_Cream_Glaze_Band",
        [
            (0.0544, 0.084),
            (0.0528, 0.091),
            (0.0468, 0.100),
            (0.0404, 0.106),
            (0.0394, 0.108),
        ],
        segments=40,
        mat=mat_glaze_band,
        collection=col,
        location=(jar_x, jar_y, 0.0),
        cap_bottom=False,
        cap_top=False,
    )

    # 3. Turned Warm Oak Wooden Lid with Rounded Knob Finial (Z = 0.116 .. 0.148)
    make_lathe(
        "Wooden_Lid_Body",
        [
            (0.0345, 0.114),
            (0.0435, 0.118),
            (0.0450, 0.123),
            (0.0440, 0.129),
            (0.0360, 0.133),
            (0.0140, 0.135),
            (0.0085, 0.137),
            (0.0085, 0.141),
            (0.0135, 0.144),
            (0.0130, 0.149),
            (0.0070, 0.152),
            (0.0010, 0.153),
        ],
        segments=36,
        mat=mat_wood_lid,
        collection=col,
        location=(jar_x, jar_y, 0.0),
    )

    # 4. Hemp Twine Neck Wrap (2 loops) + Blank Kraft Paper Hang-Tag
    for loop_idx, z_off in enumerate((0.109, 0.1125)):
        pts = []
        segs = 32
        r_twine = 0.0402
        for s in range(segs + 1):
            ang = 2.0 * math.pi * s / segs
            pts.append(Vector((jar_x + r_twine * math.cos(ang), jar_y + r_twine * math.sin(ang), z_off + 0.0005 * math.sin(ang * 2))))
        make_swept_tube(f"Hemp_Twine_Loop_{loop_idx}", pts, 0.0014, 8, mat_twine, col, cap_ends=False)

    # Small hanging kraft tag on front-right of jar neck (ZERO text)
    tag_mesh = bpy.data.meshes.new("Kraft_Tag_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((0.020, 0.0016, 0.028)), verts=bm.verts)
    bm.to_mesh(tag_mesh)
    bm.free()
    tag = bpy.data.objects.new("Kraft_Tag", tag_mesh)
    tag.location = Vector((jar_x + 0.032, jar_y - 0.038, 0.092))
    tag.rotation_euler = Euler((math.radians(-16.0), math.radians(10.0), math.radians(36.0)), "XYZ")
    tag.data.materials.append(mat_kraft_tag)
    col.objects.link(tag)
    add_bevel(tag, width=0.0005, segments=1)
    set_smooth(tag)

    # Twine string connecting neck to tag
    make_swept_tube(
        "Twine_Tag_String",
        [
            Vector((jar_x + 0.025, jar_y - 0.031, 0.110)),
            Vector((jar_x + 0.029, jar_y - 0.035, 0.105)),
            Vector((jar_x + 0.031, jar_y - 0.037, 0.100)),
        ],
        0.0010,
        6,
        mat_twine,
        col,
    )

    # 5. Curled Dried Chenpi Peels Resting Beside the Jar (non-overlapping, showing both rind & pith)
    make_curled_chenpi_petal(
        "Chenpi_Petal_0",
        length=0.050,
        width=0.026,
        thickness=0.0025,
        curl_angle=1.55,
        cup_depth=0.0068,
        location=(0.068, -0.014, 0.005),
        rotation_deg=(14.0, -10.0, 28.0),
        mat_outer=mat_peel_outer,
        mat_pith=mat_peel_pith,
        collection=col,
    )
    make_curled_chenpi_petal(
        "Chenpi_Petal_1",
        length=0.048,
        width=0.025,
        thickness=0.0025,
        curl_angle=1.45,
        cup_depth=0.0065,
        location=(0.046, -0.052, 0.005),
        rotation_deg=(162.0, 12.0, -24.0),  # Rind-side up for rich contrast!
        mat_outer=mat_peel_outer,
        mat_pith=mat_peel_pith,
        collection=col,
    )
    make_curled_chenpi_petal(
        "Chenpi_Single_Curl",
        length=0.044,
        width=0.022,
        thickness=0.0023,
        curl_angle=1.80,
        cup_depth=0.0072,
        location=(0.014, -0.064, 0.005),
        rotation_deg=(20.0, -14.0, -52.0),
        mat_outer=mat_peel_outer,
        mat_pith=mat_peel_pith,
        collection=col,
    )

    # Apply modifiers & normalize X/Y center and Z=0 base
    bpy.context.view_layer.update()
    mesh_objs = [o for o in col.objects if o.type == "MESH"]
    for o in mesh_objs:
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # Ground each peel cleanly onto Z=0 before global centering
    for o in mesh_objs:
        if o.name.startswith("Chenpi_"):
            bpy.context.view_layer.update()
            mw = o.matrix_world
            z_min = min((mw @ v.co).z for v in o.data.vertices)
            o.location.z -= z_min

    bpy.context.view_layer.update()
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for o in mesh_objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            wc = mw @ v.co
            min_co.x = min(min_co.x, wc.x)
            min_co.y = min(min_co.y, wc.y)
            min_co.z = min(min_co.z, wc.z)
            max_co.x = max(max_co.x, wc.x)
            max_co.y = max(max_co.y, wc.y)
            max_co.z = max(max_co.z, wc.z)

    center_x = 0.5 * (min_co.x + max_co.x)
    center_y = 0.5 * (min_co.y + max_co.y)
    shift = Vector((-center_x, -center_y, -min_co.z))

    for o in col.objects:
        if o.parent is None:
            o.location += shift

    bpy.context.view_layer.update()

    total_tris = 0
    for o in mesh_objs:
        o.data.calc_loop_triangles()
        total_tris += len(o.data.loop_triangles)

    dims = max_co - min_co
    print(f"Normalized dims (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")
    print(f"Total triangles: {total_tris}")
    return mesh_objs, total_tris


def export_glb() -> None:
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview() -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = OUT_PNG

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.26, 0.22, 0.18, 1.0)
        bg.inputs["Strength"].default_value = 0.72

    bpy.ops.mesh.primitive_plane_add(size=2.5, location=(0.0, 0.0, -0.001))
    floor = bpy.context.active_object
    floor_mat = create_material("Preview_Floor", (0.34, 0.29, 0.24, 1.0), roughness=0.80)
    floor.data.materials.append(floor_mat)

    def add_area_light(name: str, loc: tuple[float, float, float], rot_deg: tuple[float, float, float], energy: float, color: tuple[float, float, float], size: float) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = Vector(loc)
        lobj.rotation_euler = Euler([math.radians(a) for a in rot_deg], "XYZ")
        scene.collection.objects.link(lobj)

    add_area_light("Key_2700K", (0.40, -0.46, 0.46), (50.0, 0.0, 38.0), 16.0, (1.0, 0.76, 0.52), 0.42)
    add_area_light("Fill_Warm", (-0.48, -0.38, 0.32), (60.0, 0.0, -50.0), 7.0, (1.0, 0.86, 0.72), 0.60)
    add_area_light("Rim_Light", (0.12, 0.50, 0.42), (-55.0, 0.0, 165.0), 9.0, (1.0, 0.82, 0.62), 0.38)

    cam_data = bpy.data.cameras.new("Preview_Cam")
    cam_data.lens = 54.0
    cam = bpy.data.objects.new("Preview_Cam", cam_data)
    cam.location = Vector((0.22, -0.30, 0.21))
    direction = Vector((0.0, 0.0, 0.068)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam

    bpy.ops.render.render(write_still=True)


def verify_glb(path: str) -> None:
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    assert magic == b"glTF", f"Invalid glTF magic: {magic!r}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == size, f"Length mismatch: header={length}, file={size}"
    print(f"Verified GLB: {path} ({size} bytes, glTF v{version})")


def main() -> None:
    _, total_tris = build_prop()
    assert 1500 <= total_tris <= 10000, f"Triangle count {total_tris} out of budget [1500, 10000]"
    export_glb()
    verify_glb(OUT_GLB)
    render_preview()
    print(f"Rendered preview: {OUT_PNG}")


if __name__ == "__main__":
    main()
