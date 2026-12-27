#!/usr/bin/env python3
"""
Deterministic Blender 4.5.18 LTS builder for `retro_table_fan_3d`.
Mint-cream 1990s Chinese small desk fan with wire safety cage, 3 pitched blades,
bullet motor housing with chrome oscillation knob, tilted neck & thumb-screw,
and sloped base with 3 tactile push buttons (0/1/2, zero baked text).

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/retro_table_fan_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/retro_table_fan_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/retro_table_fan_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/retro_table_fan_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_collection(name="RetroTableFan"):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_obj(obj, col):
    col.objects.link(obj)
    return obj


def create_materials():
    mats = {}

    def make_pbr(name, color, roughness=0.45, metallic=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        return m

    # Classic 1990s Chinese mint-cream enamel body
    mats["mint"] = make_pbr("Mat_MintCreamEnamel", (0.46, 0.66, 0.56), roughness=0.34, metallic=0.05)
    # Warm ivory/cream plastic trim & blades
    mats["cream"] = make_pbr("Mat_WarmCream", (0.86, 0.79, 0.64), roughness=0.38, metallic=0.0)
    # Vintage terracotta-red OFF button
    mats["red_btn"] = make_pbr("Mat_TerracottaButton", (0.64, 0.16, 0.12), roughness=0.34, metallic=0.0)
    # Coated wire cage (soft off-white enamel wire)
    mats["wire"] = make_pbr("Mat_CageWire", (0.84, 0.81, 0.73), roughness=0.32, metallic=0.32)
    # Brushed chrome / steel hardware
    mats["chrome"] = make_pbr("Mat_BrushedChrome", (0.82, 0.81, 0.78), roughness=0.22, metallic=0.92)
    # Warm antique brass center badge accent
    mats["brass"] = make_pbr("Mat_AntiqueBrass", (0.76, 0.58, 0.28), roughness=0.28, metallic=0.88)
    # Warm dark rubber feet & cord
    mats["rubber"] = make_pbr("Mat_WarmRubber", (0.22, 0.20, 0.18), roughness=0.82, metallic=0.0)
    # Cream-grey cord
    mats["cord"] = make_pbr("Mat_VintageCord", (0.64, 0.60, 0.54), roughness=0.72, metallic=0.0)
    return mats


def apply_smooth(obj, weighted=True):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    if weighted:
        mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
        mod.keep_sharp = True
    obj.select_set(False)


def build_lathe(name, profile_rz, segments, mat, col, axis="Z", loc=(0, 0, 0), cap_bot=True, cap_top=True):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    rings = []
    for r, z in profile_rz:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            x, y = r * math.cos(ang), r * math.sin(ang)
            if axis == "Z":
                pt = (x, y, z)
            elif axis == "Y":
                pt = (x, z, y)
            else:
                pt = (z, x, y)
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    for j in range(len(rings) - 1):
        r0, r1 = rings[j], rings[j + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_bot and profile_rz[0][0] > 1e-5:
        z0 = profile_rz[0][1]
        c = bm.verts.new((0, 0, z0) if axis == "Z" else ((0, z0, 0) if axis == "Y" else (z0, 0, 0)))
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((rings[0][ni], rings[0][i], c))

    if cap_top and profile_rz[-1][0] > 1e-5:
        z1 = profile_rz[-1][1]
        c = bm.verts.new((0, 0, z1) if axis == "Z" else ((0, z1, 0) if axis == "Y" else (z1, 0, 0)))
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((rings[-1][i], rings[-1][ni], c))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.data.materials.append(mat)
    link_obj(obj, col)
    apply_smooth(obj)
    return obj


def add_tube_along_points(bm, pts, radius, sides=6, closed=False):
    """Add a clean cylindrical tube along a polyline of 3D Vectors."""
    n = len(pts)
    rings = []
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
        elif i == 0:
            t = (pts[1] - pts[0]).normalized()
        elif i == n - 1:
            t = (pts[-1] - pts[-2]).normalized()
        else:
            t = (pts[i + 1] - pts[i - 1]).normalized()

        up = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        b1 = t.cross(up).normalized()
        b2 = t.cross(b1).normalized()
        ring = []
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            v = p + radius * (math.cos(ang) * b1 + math.sin(ang) * b2)
            ring.append(bm.verts.new(v))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n]
        for s in range(sides):
            ns = (s + 1) % sides
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))


def build_base_and_buttons(mats, col):
    # 4 rubber feet resting cleanly at Z = 0.000 to 0.004
    feet_mesh = bpy.data.meshes.new("Base_Feet_Mesh")
    bm = bmesh.new()
    for sx in (-0.048, 0.048):
        for sy in (-0.042, 0.042):
            bmesh.ops.create_cone(
                bm,
                cap_ends=True,
                segments=12,
                radius1=0.011,
                radius2=0.010,
                depth=0.004,
                matrix=Matrix.Translation((sx, sy, 0.002)),
            )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(feet_mesh)
    bm.free()
    feet_obj = bpy.data.objects.new("Base_RubberFeet", feet_mesh)
    feet_obj.data.materials.append(mats["rubber"])
    link_obj(feet_obj, col)
    apply_smooth(feet_obj)

    # Rounded retro trapezoid/pill base (Z = 0.004 to 0.040), front faces -Y
    base_mesh = bpy.data.meshes.new("Base_Body_Mesh")
    bm = bmesh.new()
    # Build a tapered rounded box via create_cube + bevel
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # Bottom wider, top narrower & sloped down toward front (-Y)
        if z > 0:
            v.co.x = x * 0.118
            v.co.y = y * 0.106 + 0.006
            v.co.z = 0.032 if y < 0 else 0.042
        else:
            v.co.x = x * 0.146
            v.co.y = y * 0.132
            v.co.z = 0.004
    bmesh.ops.bevel(
        bm,
        geom=list(bm.edges),
        offset=0.0055,
        segments=2,
        affect="EDGES",
        clamp_overlap=True,
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(base_mesh)
    bm.free()
    base_obj = bpy.data.objects.new("Base_MintCream", base_mesh)
    base_obj.data.materials.append(mats["mint"])
    link_obj(base_obj, col)
    apply_smooth(base_obj)

    # Cream recessed button faceplate on front slope (-Y)
    plate_mesh = bpy.data.meshes.new("ButtonPlate_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= 0.078
        v.co.y *= 0.028
        v.co.z *= 0.006
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.002, segments=2, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(plate_mesh)
    bm.free()
    plate_obj = bpy.data.objects.new("Base_ButtonPlate", plate_mesh)
    plate_obj.location = (0.0, -0.030, 0.035)
    plate_obj.rotation_euler = (math.radians(8.0), 0.0, 0.0)
    plate_obj.data.materials.append(mats["cream"])
    link_obj(plate_obj, col)
    apply_smooth(plate_obj)

    # 3 tactile push buttons: [0: terracotta-red, 1: cream, 2: cream (slightly pressed)]
    btn_specs = [
        ("Button_0_Off", -0.022, 0.0085, mats["red_btn"]),
        ("Button_1_Low", 0.000, 0.0085, mats["cream"]),
        ("Button_2_High", 0.022, 0.0058, mats["cream"]),
    ]
    for bname, bx, bh, bmat in btn_specs:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co.x *= 0.015
            v.co.y *= 0.014
            v.co.z = (v.co.z + 0.5) * bh
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.0018, segments=2, affect="EDGES")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        m = bpy.data.meshes.new(bname + "_Mesh")
        bm.to_mesh(m)
        bm.free()
        bo = bpy.data.objects.new(bname, m)
        bo.location = (bx, -0.031, 0.0365)
        bo.rotation_euler = (math.radians(8.0), 0.0, 0.0)
        bo.data.materials.append(bmat)
        link_obj(bo, col)
        apply_smooth(bo)


def build_neck_and_motor(mats, col):
    # Tapered neck rising from rear-center of base up to pivot at (0, 0.015, 0.145)
    neck_mesh = bpy.data.meshes.new("Neck_Mesh")
    bm = bmesh.new()
    neck_profile = [
        (0.024, 0.034, 0.020),
        (0.020, 0.068, 0.024),
        (0.017, 0.105, 0.022),
        (0.015, 0.142, 0.016),
    ]
    segs = 20
    rings = []
    for r, z, y_off in neck_profile:
        ring = []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            ring.append(bm.verts.new((r * 0.85 * math.cos(ang), y_off + r * math.sin(ang), z)))
        rings.append(ring)
    for j in range(len(rings) - 1):
        for i in range(segs):
            ni = (i + 1) % segs
            bm.faces.new((rings[j][i], rings[j][ni], rings[j + 1][ni], rings[j + 1][i]))
    # Top cap
    c_top = bm.verts.new((0.0, 0.016, 0.144))
    for i in range(segs):
        ni = (i + 1) % segs
        bm.faces.new((rings[-1][i], rings[-1][ni], c_top))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(neck_mesh)
    bm.free()
    neck_obj = bpy.data.objects.new("Neck_MintCream", neck_mesh)
    neck_obj.data.materials.append(mats["mint"])
    link_obj(neck_obj, col)
    apply_smooth(neck_obj)

    # Pivot cylinder & chrome tilt thumb-screw on +X side
    build_lathe(
        "Pivot_ChromeScrew",
        [(0.008, -0.020), (0.008, 0.020), (0.013, 0.022), (0.013, 0.028), (0.004, 0.029)],
        16,
        mats["chrome"],
        col,
        axis="X",
        loc=(0.0, 0.016, 0.145),
    )

    # Upper neck bracket connecting pivot (0, 0.016, 0.145) to motor center (0, 0.018, 0.188)
    br_mesh = bpy.data.meshes.new("MotorBracket_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        segments=16,
        radius1=0.013,
        radius2=0.016,
        depth=0.044,
        matrix=Matrix.Translation((0.0, 0.017, 0.166)),
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(br_mesh)
    bm.free()
    br_obj = bpy.data.objects.new("MotorBracket_Mint", br_mesh)
    br_obj.data.materials.append(mats["mint"])
    link_obj(br_obj, col)
    apply_smooth(br_obj)

    # Bullet-shaped rear motor housing centered at Z = 0.188, facing -Y (rear is +Y)
    motor_profile = [
        (0.036, -0.006),
        (0.040, 0.002),
        (0.041, 0.022),
        (0.038, 0.042),
        (0.031, 0.056),
        (0.020, 0.064),
        (0.007, 0.068),
    ]
    build_lathe(
        "MotorHousing_MintCream",
        motor_profile,
        28,
        mats["mint"],
        col,
        axis="Y",
        loc=(0.0, 0.012, 0.188),
    )

    # Chrome oscillation pull-knob sticking up on top of motor housing
    osc_profile = [
        (0.0045, 0.000),
        (0.0045, 0.014),
        (0.0095, 0.016),
        (0.0095, 0.023),
        (0.0050, 0.025),
    ]
    build_lathe(
        "OscillationKnob_Chrome",
        osc_profile,
        16,
        mats["chrome"],
        col,
        axis="Z",
        loc=(0.0, 0.044, 0.224),
    )


def build_blades_and_cage(mats, col):
    hub_center = Vector((0.0, -0.018, 0.188))

    # Central chrome spinner hub
    spinner_profile = [
        (0.019, 0.010),
        (0.019, -0.004),
        (0.016, -0.012),
        (0.009, -0.017),
        (0.002, -0.019),
    ]
    build_lathe(
        "BladeHub_Chrome",
        spinner_profile,
        20,
        mats["chrome"],
        col,
        axis="Y",
        loc=hub_center,
    )

    # 3 classic broad rounded-paddle 1990s fan blades
    blades_mesh = bpy.data.meshes.new("FanBlades_Mesh")
    bm = bmesh.new()
    for k in range(3):
        base_ang = 2.0 * math.pi * k / 3.0 + math.radians(20.0)
        # Blade built in local space: X = radial out (0.016 -> 0.082), Z = width, Y = pitch
        r_steps = [0.016, 0.032, 0.052, 0.070, 0.082]
        w_half = [0.010, 0.022, 0.032, 0.030, 0.016]
        cols_v = []
        rot_blade = Matrix.Rotation(base_ang, 4, "Y")
        for r_val, wh in zip(r_steps, w_half):
            row = []
            for j in range(5):
                u = (j / 4.0) * 2.0 - 1.0  # -1 to 1
                z_local = u * wh
                # Gentle 22-deg pitch + slight scoop
                y_local = u * wh * 0.36 - 0.003 * (1.0 - u * u)
                p = Vector((r_val, y_local, z_local))
                p_world = hub_center + (rot_blade @ p)
                row.append(bm.verts.new(p_world))
            cols_v.append(row)
        for ri in range(len(cols_v) - 1):
            for ji in range(4):
                bm.faces.new(
                    (cols_v[ri][ji], cols_v[ri + 1][ji], cols_v[ri + 1][ji + 1], cols_v[ri][ji + 1])
                )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(blades_mesh)
    bm.free()
    blades_obj = bpy.data.objects.new("FanBlades_Cream", blades_mesh)
    blades_obj.data.materials.append(mats["cream"])
    link_obj(blades_obj, col)
    solid = blades_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0022
    solid.offset = 0.0
    apply_smooth(blades_obj)

    # Wire safety cage centered around hub_center (radius 0.102m, total top Z = 0.188 + 0.105 = 0.293m)
    cage_mesh = bpy.data.meshes.new("WireCage_Mesh")
    bm = bmesh.new()

    cage_r = 0.102
    rim_y = hub_center.y  # -0.018
    front_y = rim_y - 0.028  # -0.046
    rear_y = rim_y + 0.022   # +0.004

    # Outer thicker clamp rim ring
    rim_pts = []
    for i in range(36):
        a = 2.0 * math.pi * i / 36
        rim_pts.append(Vector((cage_r * math.cos(a), rim_y, hub_center.z + cage_r * math.sin(a))))
    add_tube_along_points(bm, rim_pts, radius=0.0032, sides=8, closed=True)

    # Front & rear concentric rings
    ring_specs = [
        (0.088, rim_y - 0.017),
        (0.066, rim_y - 0.025),
        (0.042, rim_y - 0.027),
        (0.084, rim_y + 0.015),
        (0.052, rim_y + 0.021),
    ]
    for rr, ry in ring_specs:
        pts = [
            Vector((rr * math.cos(2.0 * math.pi * i / 32), ry, hub_center.z + rr * math.sin(2.0 * math.pi * i / 32)))
            for i in range(32)
        ]
        add_tube_along_points(bm, pts, radius=0.0014, sides=6, closed=True)

    # 12 front radial spokes + 12 rear radial spokes
    num_spokes = 12
    for s in range(num_spokes):
        a = 2.0 * math.pi * s / num_spokes
        ca, sa = math.cos(a), math.sin(a)
        # Front spoke from center badge (r=0.020) to outer rim (r=0.101)
        f_pts = []
        for t_i in range(6):
            t = t_i / 5.0
            r = 0.020 + t * (cage_r - 0.021)
            y = front_y + (rim_y - front_y) * (t ** 2.2)
            f_pts.append(Vector((r * ca, y, hub_center.z + r * sa)))
        add_tube_along_points(bm, f_pts, radius=0.0013, sides=5, closed=False)

        # Rear spoke from motor collar (r=0.036) to outer rim (r=0.101)
        r_pts = []
        for t_i in range(5):
            t = t_i / 4.0
            r = 0.036 + t * (cage_r - 0.037)
            y = rear_y + (rim_y - rear_y) * (t ** 2.0)
            r_pts.append(Vector((r * ca, y, hub_center.z + r * sa)))
        add_tube_along_points(bm, r_pts, radius=0.0013, sides=5, closed=False)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(cage_mesh)
    bm.free()
    cage_obj = bpy.data.objects.new("Cage_Wire", cage_mesh)
    cage_obj.data.materials.append(mats["wire"])
    link_obj(cage_obj, col)
    apply_smooth(cage_obj, weighted=False)

    # Center front medallion (mint-cream enamel disc + antique brass outer bezel, zero text)
    badge_profile = [
        (0.022, 0.002),
        (0.022, -0.002),
        (0.019, -0.004),
        (0.004, -0.0045),
    ]
    build_lathe(
        "Cage_Badge_Mint",
        badge_profile,
        24,
        mats["mint"],
        col,
        axis="Y",
        loc=(0.0, front_y, hub_center.z),
    )
    bezel_pts = [
        Vector((0.022 * math.cos(2.0 * math.pi * i / 24), front_y - 0.001, hub_center.z + 0.022 * math.sin(2.0 * math.pi * i / 24)))
        for i in range(24)
    ]
    bez_mesh = bpy.data.meshes.new("Cage_BadgeBezel_Mesh")
    bm = bmesh.new()
    add_tube_along_points(bm, bezel_pts, radius=0.0022, sides=6, closed=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(bez_mesh)
    bm.free()
    bez_obj = bpy.data.objects.new("Cage_BadgeBezel_Brass", bez_mesh)
    bez_obj.data.materials.append(mats["brass"])
    link_obj(bez_obj, col)
    apply_smooth(bez_obj, weighted=False)


def build_cord(mats, col):
    curve_data = bpy.data.curves.new("FanCord_Curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.0030
    curve_data.bevel_resolution = 2
    curve_data.resolution_u = 8

    spline = curve_data.splines.new("BEZIER")
    pts = [
        Vector((0.000, 0.062, 0.012)),
        Vector((0.006, 0.082, 0.0045)),
        Vector((0.036, 0.095, 0.0045)),
        Vector((0.062, 0.084, 0.0045)),
    ]
    spline.bezier_points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        bp = spline.bezier_points[i]
        bp.co = p
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"

    c_obj = bpy.data.objects.new("FanCord_Temp", curve_data)
    link_obj(c_obj, col)
    bpy.context.view_layer.objects.active = c_obj
    c_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    cord_obj = bpy.context.active_object
    cord_obj.name = "PowerCord"
    cord_obj.data.materials.append(mats["cord"])
    apply_smooth(cord_obj)
    cord_obj.select_set(False)


def export_glb(col):
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=True,
        export_lights=False,
        export_cameras=False,
    )


def verify_glb(col):
    with open(GLB_PATH, "rb") as f:
        magic, version, _ = struct.unpack("<4sII", f.read(12))
    assert magic == b"glTF" and version == 2, f"Invalid GLB header: {magic} v{version}"

    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for obj in col.objects:
        eo = obj.evaluated_get(depsgraph)
        m = eo.to_mesh()
        m.calc_loop_triangles()
        total_tris += len(m.loop_triangles)
        for v in m.vertices:
            w = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)
        eo.to_mesh_clear()

    dims = max_co - min_co
    longest = max(dims.x, dims.y, dims.z)
    size_bytes = os.path.getsize(GLB_PATH)
    print(
        f"[VERIFIED] glTF v{version} | {size_bytes} bytes | {total_tris} tris | "
        f"bounds Z=[{min_co.z:.4f}, {max_co.z:.4f}] | "
        f"dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})m | longest={longest:.3f}m"
    )
    assert 1500 <= total_tris <= 10000, f"Triangle count {total_tris} out of budget!"
    assert 0.18 <= longest <= 0.32, f"Longest dim {longest:.3f}m out of budget!"
    assert abs(min_co.z) < 0.002, f"Base Z={min_co.z:.4f} does not rest on 0!"


def render_preview():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PREVIEW_PATH

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.11, 0.095, 0.08, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    fmat = bpy.data.materials.new("_FloorMat")
    fmat.use_nodes = True
    fmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.24, 0.19, 0.14, 1.0)
    fmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.68
    floor.data.materials.append(fmat)

    bpy.ops.object.light_add(type="AREA", location=(0.42, -0.46, 0.50))
    key = bpy.context.active_object
    key.data.energy = 22.0
    key.data.color = (1.0, 0.88, 0.72)
    key.data.size = 0.45
    key.rotation_euler = (math.radians(52), 0.0, math.radians(42))

    bpy.ops.object.light_add(type="AREA", location=(-0.48, -0.22, 0.35))
    fill = bpy.context.active_object
    fill.data.energy = 8.0
    fill.data.color = (0.82, 0.89, 1.0)
    fill.data.size = 0.6
    fill.rotation_euler = (math.radians(66), 0.0, math.radians(-64))

    bpy.ops.object.camera_add(location=(0.24, -0.40, 0.25))
    cam = bpy.context.active_object
    target = Vector((0.0, 0.0, 0.145))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50.0
    scene.camera = cam

    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)
    bpy.ops.render.render(write_still=True)


def main():
    clear_scene()
    col = ensure_collection("RetroTableFan")
    mats = create_materials()

    build_base_and_buttons(mats, col)
    build_neck_and_motor(mats, col)
    build_blades_and_cage(mats, col)
    build_cord(mats, col)

    export_glb(col)
    verify_glb(col)
    render_preview()


if __name__ == "__main__":
    main()
