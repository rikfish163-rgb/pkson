"""Build diorama prop: outage_lantern_3d.

Compact retro Chinese rechargeable warm-amber 2700K blackout emergency
hand-lantern for Act II.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/outage_lantern_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/outage_lantern_3d_preview.png
"""

from __future__ import annotations

import math
import os
import struct
import bpy
import bmesh
from mathutils import Euler, Vector


OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/outage_lantern_3d.glb"
OUT_PNG = "/home/dianrobot/pkson/build/v10/glb_previews/outage_lantern_3d_preview.png"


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
    alpha: float = 1.0,
    ior: float = 1.45,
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
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    bsdf.inputs["IOR"].default_value = ior
    if emission_color is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_bevel(obj: bpy.types.Object, width: float = 0.0012, segments: int = 2) -> None:
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(30.0)


def set_smooth(obj: bpy.types.Object) -> None:
    for poly in obj.data.polygons:
        poly.use_smooth = True


def make_lathe(
    name: str,
    profile_rz: list[tuple[float, float]],
    segments: int,
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    bevel: float = 0.0,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> bpy.types.Object:
    """Create a revolved mesh around Z from (radius, z) profile points."""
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
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=2)
    set_smooth(obj)
    return obj


def make_cylinder(
    name: str,
    radius1: float,
    radius2: float,
    depth: float,
    location: tuple[float, float, float],
    rotation_euler: tuple[float, float, float],
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    segments: int = 20,
    bevel: float = 0.0006,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation_euler, "XYZ")
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=2)
    set_smooth(obj)
    return obj


def make_box(
    name: str,
    size: tuple[float, float, float],
    location: tuple[float, float, float],
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    rotation_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    bevel: float = 0.001,
    segments: int = 2,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation_euler, "XYZ")
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=segments)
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

        ref = Vector((0.0, 1.0, 0.0)) if abs(tangent.y) < 0.9 else Vector((1.0, 0.0, 0.0))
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


def build_prop() -> tuple[list[bpy.types.Object], int]:
    ensure_dirs()
    clear_scene()

    col = bpy.data.collections.new("OutageLantern")
    bpy.context.scene.collection.children.link(col)

    # Grounded warm retro Chinese appliance PBR materials
    mat_cream = create_material("Mat_Retro_Cream", (0.87, 0.83, 0.73, 1.0), metallic=0.0, roughness=0.42)
    mat_olive = create_material("Mat_Retro_Olive", (0.29, 0.39, 0.34, 1.0), metallic=0.05, roughness=0.38)
    mat_amber_switch = create_material("Mat_Switch_Terracotta", (0.72, 0.32, 0.22, 1.0), metallic=0.0, roughness=0.44)
    mat_steel = create_material("Mat_Brushed_Steel", (0.76, 0.78, 0.80, 1.0), metallic=0.90, roughness=0.26)
    mat_brass = create_material("Mat_Warm_Brass", (0.80, 0.64, 0.34, 1.0), metallic=0.88, roughness=0.28)
    mat_rubber = create_material("Mat_Rubber_Dark", (0.16, 0.16, 0.18, 1.0), metallic=0.0, roughness=0.78)
    mat_glass = create_material(
        "Mat_Lantern_Glass",
        (0.96, 0.92, 0.84, 1.0),
        metallic=0.0,
        roughness=0.14,
        alpha=0.28,
        ior=1.50,
    )
    mat_bulb_glow = create_material(
        "Mat_Warm_2700K_Glow",
        (1.0, 0.78, 0.44, 1.0),
        metallic=0.0,
        roughness=0.25,
        emission_color=(1.0, 0.70, 0.34, 1.0),
        emission_strength=3.2,
    )

    # 1. Four Rubber Feet (Z = 0.0 .. 0.005)
    for sx in (-0.036, 0.036):
        for sy in (-0.032, 0.032):
            make_cylinder(
                "Rubber_Foot",
                radius1=0.0085,
                radius2=0.0095,
                depth=0.005,
                location=(sx, sy, 0.0025),
                rotation_euler=(0.0, 0.0, 0.0),
                mat=mat_rubber,
                collection=col,
                segments=12,
                bevel=0.0005,
            )

    # 2. Retro Rounded Battery Base Housing (Z = 0.004 .. 0.056)
    make_box(
        "Battery_Base_Lower",
        (0.104, 0.092, 0.038),
        (0.0, 0.0, 0.023),
        mat_cream,
        col,
        bevel=0.006,
        segments=3,
    )
    # Olive-teal mid-collar accent band
    make_box(
        "Battery_Base_Collar",
        (0.108, 0.096, 0.015),
        (0.0, 0.0, 0.049),
        mat_olive,
        col,
        bevel=0.0035,
        segments=3,
    )

    # Front Control Panel: Rocker Switch + Warm Indicator Dot
    make_box(
        "Switch_Bezel",
        (0.022, 0.006, 0.014),
        (-0.016, -0.046, 0.023),
        mat_rubber,
        col,
        bevel=0.0008,
        segments=2,
    )
    make_box(
        "Switch_Rocker",
        (0.014, 0.007, 0.009),
        (-0.016, -0.048, 0.023),
        mat_amber_switch,
        col,
        rotation_euler=(math.radians(12.0), 0.0, 0.0),
        bevel=0.0010,
        segments=2,
    )
    # Charge indicator jewel
    make_cylinder(
        "Charge_Indicator",
        radius1=0.0032,
        radius2=0.0032,
        depth=0.005,
        location=(0.014, -0.046, 0.023),
        rotation_euler=(math.radians(90.0), 0.0, 0.0),
        mat=mat_bulb_glow,
        collection=col,
        segments=12,
        bevel=0.0006,
    )

    # Side AC Charging Port Recess (two brass pins)
    make_box(
        "Charge_Port_Housing",
        (0.005, 0.020, 0.012),
        (0.052, 0.0, 0.022),
        mat_rubber,
        col,
        bevel=0.0010,
        segments=2,
    )
    for py in (-0.004, 0.004):
        make_cylinder(
            "Charge_Pin",
            radius1=0.0014,
            radius2=0.0014,
            depth=0.004,
            location=(0.054, py, 0.022),
            rotation_euler=(0.0, math.radians(90.0), 0.0),
            mat=mat_brass,
            collection=col,
            segments=10,
            bevel=0.0002,
        )

    # 3. Lower Reflector Dish & Brass Bulb Socket (Z = 0.056 .. 0.082)
    make_lathe(
        "Lower_Reflector_Dish",
        [
            (0.045, 0.056),
            (0.048, 0.060),
            (0.036, 0.066),
            (0.015, 0.062),
            (0.015, 0.056),
        ],
        segments=28,
        mat=mat_steel,
        collection=col,
        bevel=0.0005,
    )
    make_cylinder(
        "Brass_Bulb_Socket",
        radius1=0.011,
        radius2=0.010,
        depth=0.016,
        location=(0.0, 0.0, 0.070),
        rotation_euler=(0.0, 0.0, 0.0),
        mat=mat_brass,
        collection=col,
        segments=18,
        bevel=0.0006,
    )

    # 4. Warm 2700K Glowing Bulb Core (Z = 0.078 .. 0.118)
    make_lathe(
        "Warm_2700K_Bulb",
        [
            (0.007, 0.078),
            (0.013, 0.088),
            (0.016, 0.100),
            (0.014, 0.112),
            (0.008, 0.118),
            (0.001, 0.120),
        ],
        segments=20,
        mat=mat_bulb_glow,
        collection=col,
        cap_bottom=True,
        cap_top=True,
    )

    # 5. Translucent Glass Globe (Z = 0.062 .. 0.146)
    make_lathe(
        "Lantern_Glass_Globe",
        [
            (0.041, 0.062),
            (0.046, 0.078),
            (0.050, 0.104),
            (0.047, 0.128),
            (0.040, 0.146),
        ],
        segments=32,
        mat=mat_glass,
        collection=col,
        cap_bottom=False,
        cap_top=False,
    )

    # 6. Top Cap / Louvered Vent Hood (Z = 0.145 .. 0.194)
    make_lathe(
        "Top_Hood_Lower_Rim",
        [
            (0.042, 0.144),
            (0.052, 0.149),
            (0.052, 0.157),
            (0.044, 0.160),
        ],
        segments=32,
        mat=mat_olive,
        collection=col,
        bevel=0.0008,
    )
    # Louvered vent cylinder
    make_cylinder(
        "Top_Vent_Neck",
        radius1=0.036,
        radius2=0.034,
        depth=0.018,
        location=(0.0, 0.0, 0.167),
        rotation_euler=(0.0, 0.0, 0.0),
        mat=mat_steel,
        collection=col,
        segments=24,
        bevel=0.0006,
    )
    # Domed top rain cap
    make_lathe(
        "Top_Rain_Cap",
        [
            (0.048, 0.174),
            (0.051, 0.177),
            (0.038, 0.184),
            (0.018, 0.188),
            (0.002, 0.189),
        ],
        segments=32,
        mat=mat_olive,
        collection=col,
        bevel=0.0006,
    )
    # Brass finial nut on top
    make_cylinder(
        "Top_Brass_Finial",
        radius1=0.007,
        radius2=0.005,
        depth=0.010,
        location=(0.0, 0.0, 0.193),
        rotation_euler=(0.0, 0.0, 0.0),
        mat=mat_brass,
        collection=col,
        segments=12,
        bevel=0.0008,
    )

    # 7. Protective Wire Guard Cage (4 vertical curved ribs + 2 mid guard rings)
    for i in range(4):
        ang = math.radians(45.0 + 90.0 * i)
        ca, sa = math.cos(ang), math.sin(ang)
        rib_pts = [
            Vector((0.048 * ca, 0.048 * sa, 0.058)),
            Vector((0.054 * ca, 0.054 * sa, 0.078)),
            Vector((0.057 * ca, 0.057 * sa, 0.104)),
            Vector((0.054 * ca, 0.054 * sa, 0.130)),
            Vector((0.047 * ca, 0.047 * sa, 0.150)),
        ]
        make_swept_tube(f"Wire_Guard_Rib_{i}", rib_pts, 0.0018, 8, mat_steel, col)

    # Horizontal mid wire ring
    ring_segs = 28
    ring_pts = [
        Vector((0.0565 * math.cos(2.0 * math.pi * s / ring_segs), 0.0565 * math.sin(2.0 * math.pi * s / ring_segs), 0.104))
        for s in range(ring_segs + 1)
    ]
    make_swept_tube("Wire_Guard_Mid_Ring", ring_pts, 0.0016, 8, mat_steel, col, cap_ends=False)

    # 8. Pivoting Bail Carrying Handle + Cream Ergonomic Grip Sleeve
    # Two side ear lugs on top hood
    for sx in (-0.053, 0.053):
        make_cylinder(
            "Handle_Lug",
            radius1=0.0045,
            radius2=0.0045,
            depth=0.007,
            location=(sx, 0.0, 0.155),
            rotation_euler=(0.0, math.radians(90.0), 0.0),
            mat=mat_steel,
            collection=col,
            segments=12,
            bevel=0.0005,
        )

    bail_pivot = bpy.data.objects.new("Bail_Handle_Pivot", None)
    bail_pivot.location = Vector((0.0, 0.0, 0.155))
    bail_pivot.rotation_euler = Euler((math.radians(-18.0), 0.0, 0.0), "XYZ")
    col.objects.link(bail_pivot)

    bail_pts = []
    bail_steps = 16
    for s in range(bail_steps + 1):
        t = s / bail_steps
        ang = math.pi * t
        x = -0.055 * math.cos(ang)
        z = 0.088 * math.sin(ang)
        bail_pts.append(Vector((x, 0.0, z)))
    bail_wire = make_swept_tube("Bail_Handle_Wire", bail_pts, 0.0024, 10, mat_steel, col)
    bail_wire.parent = bail_pivot

    # Cream ergonomic grip sleeve at top center of bail
    grip = make_cylinder(
        "Bail_Handle_Grip",
        radius1=0.0062,
        radius2=0.0062,
        depth=0.044,
        location=(0.0, 0.0, 0.088),
        rotation_euler=(0.0, math.radians(90.0), 0.0),
        mat=mat_cream,
        collection=col,
        segments=16,
        bevel=0.0018,
    )
    grip.parent = bail_pivot

    # Apply modifiers & normalize X/Y center and Z=0 base
    bpy.context.view_layer.update()
    mesh_objs = [o for o in col.objects if o.type == "MESH"]
    for o in mesh_objs:
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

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
        bg.inputs["Color"].default_value = (0.20, 0.17, 0.14, 1.0)
        bg.inputs["Strength"].default_value = 0.60

    bpy.ops.mesh.primitive_plane_add(size=2.5, location=(0.0, 0.0, -0.001))
    floor = bpy.context.active_object
    floor_mat = create_material("Preview_Floor", (0.28, 0.24, 0.20, 1.0), roughness=0.82)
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

    add_area_light("Key_2700K", (0.42, -0.50, 0.50), (50.0, 0.0, 38.0), 14.0, (1.0, 0.76, 0.52), 0.45)
    add_area_light("Fill_Warm", (-0.50, -0.40, 0.35), (60.0, 0.0, -50.0), 6.0, (1.0, 0.86, 0.72), 0.65)
    add_area_light("Rim_Light", (0.15, 0.55, 0.45), (-55.0, 0.0, 165.0), 8.5, (1.0, 0.82, 0.62), 0.40)

    cam_data = bpy.data.cameras.new("Preview_Cam")
    cam_data.lens = 52.0
    cam = bpy.data.objects.new("Preview_Cam", cam_data)
    cam.location = Vector((0.27, -0.34, 0.26))
    direction = Vector((0.0, 0.0, 0.115)) - cam.location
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
    assert 1500 <= total_tris <= 12000, f"Triangle count {total_tris} out of budget [1500, 12000]"
    export_glb()
    verify_glb(OUT_GLB)
    render_preview()
    print(f"Rendered preview: {OUT_PNG}")


if __name__ == "__main__":
    main()
