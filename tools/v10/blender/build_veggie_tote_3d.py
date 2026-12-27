"""Deterministic Blender 4.5.18 LTS builder for Prop 16: veggie_tote_3d.

Semi-translucent frosted-cream Chinese grocery bag holding crisp layered
bok choy stalks and bundled green scallions.
"""

import math
import os
import random
import struct

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


OUTPUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/veggie_tote_3d.glb"
OUTPUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/veggie_tote_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def make_material(
    name,
    base_color,
    roughness=0.55,
    metallic=0.0,
    specular=0.5,
    alpha=1.0,
    coat_weight=0.0,
    double_sided=False,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = (*base_color[:3], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    bsdf.inputs["Alpha"].default_value = alpha

    if alpha < 1.0:
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"

    mat.use_backface_culling = not double_sided
    return mat


def create_mesh_object(name, bm, material=None, materials=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if materials:
        for m in materials:
            obj.data.materials.append(m)
    elif material is not None:
        obj.data.materials.append(material)
    set_smooth(obj)
    return obj


def superellipse_point(theta, rx, ry, power=2.6):
    c = math.cos(theta)
    s = math.sin(theta)
    x = math.copysign(abs(c) ** (2.0 / power), c) * rx
    y = math.copysign(abs(s) ** (2.0 / power), s) * ry
    return x, y


def build_grocery_bag(mat_bag):
    """Build a soft, crinkled frosted-cream Chinese vest-style grocery bag."""
    bm = bmesh.new()

    n_seg = 32
    n_rings = 12
    bag_h = 0.172

    rings = []
    for iz in range(n_rings):
        t = iz / (n_rings - 1)
        z = 0.002 + t * (bag_h - 0.002)

        # Profile: rounded base -> gentle belly bulge -> slightly gathered waist -> flared rim
        if t < 0.12:
            k = math.sin((t / 0.12) * (math.pi * 0.5))
            rx = 0.072 + 0.022 * k
            ry = 0.052 + 0.018 * k
        elif t < 0.72:
            u = (t - 0.12) / 0.60
            bulge = math.sin(u * math.pi) * 0.012
            rx = 0.094 + bulge
            ry = 0.070 + bulge * 0.9
        else:
            u = (t - 0.72) / 0.28
            rx = 0.094 - 0.005 * math.sin(u * math.pi) + 0.006 * u
            ry = 0.070 - 0.004 * math.sin(u * math.pi) + 0.006 * u

        ring_verts = []
        for i in range(n_seg):
            theta = (i / n_seg) * 2.0 * math.pi
            x, y = superellipse_point(theta, rx, ry, power=2.8)

            # Side gusset inward pleat at left (-X) and right (+X)
            gusset = math.exp(-((abs(math.sin(theta))) ** 2) * 10.0)
            pleat_depth = 0.009 * math.sin(t * math.pi * 0.9) * gusset
            x -= math.copysign(pleat_depth, x) if abs(x) > 1e-4 else 0.0

            # Organic crinkles & veggie push-out
            crinkle = (
                0.0022 * math.sin(theta * 6.0 + t * 5.0)
                + 0.0014 * math.cos(theta * 11.0 - t * 8.0)
            ) * math.sin(t * math.pi)
            # Subtle asymmetric bump from bok choy (-X) and scallions (+X)
            asym = 0.004 * math.sin(theta - 0.4) * math.sin(t * math.pi)
            r_len = math.hypot(x, y) + 1e-6
            x += (x / r_len) * (crinkle + asym)
            y += (y / r_len) * (crinkle + asym)

            # Slight wavy rim at top
            z_off = 0.0
            if t > 0.75:
                u = (t - 0.75) / 0.25
                z_off = 0.0045 * u * (math.sin(theta * 2.0 + 0.5) * 0.5 + math.cos(theta * 5.0) * 0.35)
                # Dip slightly in front/back center like a vest-style bag opening
                z_off -= 0.012 * u * (math.sin(theta) ** 2)

            v = bm.verts.new((x, y, z + z_off))
            ring_verts.append(v)
        rings.append(ring_verts)

    # Connect rings
    for iz in range(n_rings - 1):
        r0 = rings[iz]
        r1 = rings[iz + 1]
        for i in range(n_seg):
            ni = (i + 1) % n_seg
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    # Close bottom cleanly with a center vertex
    bottom_center = bm.verts.new((0.0, 0.0, 0.001))
    r_bot = rings[0]
    for i in range(n_seg):
        ni = (i + 1) % n_seg
        bm.faces.new((bottom_center, r_bot[ni], r_bot[i]))

    bag_obj = create_mesh_object("VeggieTote_BagBody", bm, material=mat_bag)

    # Add subtle thickness via Solidify so the rim and sides read as real frosted plastic
    sol = bag_obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    sol.thickness = 0.0012
    sol.offset = 0.0
    sol.use_rim = True

    # Build two vest-style loop handles (left -X and right +X)
    handle_objs = []
    for side_idx, side_sign in enumerate((-1.0, 1.0)):
        hbm = bmesh.new()
        steps = 20
        # Loop arches from y = -0.040 to y = +0.040, seated flush into the bag rim
        loop_rings = []
        for s in range(steps):
            u = s / (steps - 1)
            ang = u * math.pi  # 0 (back) -> pi (front)
            y = -0.040 * math.cos(ang)
            arch = math.sin(ang)
            z = 0.154 + 0.100 * (arch ** 0.85)
            # Slight outward drape so handles frame the veggies nicely
            x = side_sign * (0.088 + 0.010 * arch)

            # Strip width tapers from 0.030 at base to 0.014 at top grip
            half_w = 0.015 - 0.008 * arch
            # Subtle curl across the strap
            curl = 0.002 * arch

            # 4 vertices across strap width for smooth curved cross-section
            row = []
            for k in range(4):
                kv = (k / 3.0) * 2.0 - 1.0  # -1..1
                dy = 0.040 * math.sin(ang)
                dz = 0.100 * 0.85 * (max(arch, 0.05) ** -0.15) * math.cos(ang)
                t_len = math.hypot(dy, dz) + 1e-6
                ny, nz = -dz / t_len, dy / t_len
                px = x + side_sign * curl * (1.0 - kv * kv)
                py = y + ny * kv * half_w
                pz = z + nz * kv * half_w
                row.append(hbm.verts.new((px, py, pz)))
            loop_rings.append(row)

        for s in range(steps - 1):
            r0 = loop_rings[s]
            r1 = loop_rings[s + 1]
            for k in range(3):
                hbm.faces.new((r0[k], r0[k + 1], r1[k + 1], r1[k]))

        h_obj = create_mesh_object(f"VeggieTote_Handle_{side_idx}", hbm, material=mat_bag)
        h_sol = h_obj.modifiers.new(name="Solidify", type="SOLIDIFY")
        h_sol.thickness = 0.0012
        h_sol.offset = 0.0
        handle_objs.append(h_obj)

    return [bag_obj] + handle_objs


def add_bok_choy_leaf(bm, base_radius, angle, height, width, flare, curl, is_inner=False):
    """Add a single spoon-shaped bok choy stalk + ruffled leaf blade to bmesh."""
    n_len = 8
    n_wid = 4  # cross-section across leaf width

    ca = math.cos(angle)
    sa = math.sin(angle)

    grid = []
    for il in range(n_len):
        t = il / (n_len - 1)  # 0 at root base, 1 at leaf tip

        # Radial profile: plump bulbous waist at t=0.22, narrows at neck t=0.50, flares out at leaf blade
        if t < 0.25:
            r = base_radius + 0.014 * math.sin((t / 0.25) * math.pi * 0.65)
        elif t < 0.55:
            u = (t - 0.25) / 0.30
            r = base_radius + 0.014 * math.sin(math.pi * 0.65) - 0.005 * u
        else:
            u = (t - 0.55) / 0.45
            r = base_radius + 0.008 + flare * (u ** 1.35)

        z = height * t - (0.008 * curl * (max(0.0, t - 0.65) / 0.35) ** 2)

        # Width profile: narrow base -> thick petiole -> broad spoon blade -> rounded tip
        if t < 0.48:
            w = width * (0.42 + 0.16 * math.sin((t / 0.48) * math.pi))
        else:
            u = (t - 0.48) / 0.52
            w = width * (0.45 + 0.72 * math.sin(u * math.pi * 0.85))
        if il == n_len - 1:
            w *= 0.22

        # Cupping depth: deeper spoon on lower stalk, gentler ripple on blade
        cup = 0.0045 * (1.0 - 0.5 * t)
        # Thickness of petiole vs thin leaf blade
        thick = 0.0038 * (1.0 - 0.72 * (t ** 1.4))
        if is_inner:
            thick *= 0.8

        row_top = []
        row_bot = []
        for iw in range(n_wid):
            kw = (iw / (n_wid - 1)) * 2.0 - 1.0  # -1..1
            # Ruffle on outer leaf blade edges
            ruffle = 0.0
            if t > 0.60 and abs(kw) > 0.4:
                ruffle = 0.0022 * math.sin(t * 18.0 + angle * 3.0) * (abs(kw) - 0.4)

            # Local radial + tangential coordinates
            dr = -cup * (1.0 - kw * kw) + ruffle
            dt = kw * (w * 0.5)

            px = (r + dr) * ca - dt * sa
            py = (r + dr) * sa + dt * ca
            pz = z + ruffle * 0.6

            # Outer (back) surface slightly offset radially outward for thickness
            midrib_boost = 0.0018 * (1.0 - abs(kw)) * (1.0 - 0.4 * t)
            ox = px + (thick + midrib_boost) * ca
            oy = py + (thick + midrib_boost) * sa
            oz = pz

            row_top.append(bm.verts.new((px, py, pz)))
            row_bot.append(bm.verts.new((ox, oy, oz)))
        grid.append((row_top, row_bot, t))

    # Material index: 0 = pale-jade stalk (t < 0.54), 1 = lush green leaf blade (t >= 0.54)
    for il in range(n_len - 1):
        t_mid = 0.5 * (grid[il][2] + grid[il + 1][2])
        mat_idx = 1 if t_mid >= 0.52 else 0
        top0, bot0, _ = grid[il]
        top1, bot1, _ = grid[il + 1]

        for iw in range(n_wid - 1):
            f1 = bm.faces.new((top0[iw], top0[iw + 1], top1[iw + 1], top1[iw]))
            f1.material_index = mat_idx
            f2 = bm.faces.new((bot0[iw + 1], bot0[iw], bot1[iw], bot1[iw + 1]))
            f2.material_index = mat_idx

        # Side rims
        fl = bm.faces.new((bot0[0], top0[0], top1[0], bot1[0]))
        fl.material_index = mat_idx
        fr = bm.faces.new((top0[-1], bot0[-1], bot1[-1], top1[-1]))
        fr.material_index = mat_idx

    # Cap tip and base
    top_last, bot_last, _ = grid[-1]
    for iw in range(n_wid - 1):
        ft = bm.faces.new((top_last[iw], top_last[iw + 1], bot_last[iw + 1], bot_last[iw]))
        ft.material_index = 1
    top_first, bot_first, _ = grid[0]
    for iw in range(n_wid - 1):
        fb = bm.faces.new((bot_first[iw], bot_first[iw + 1], top_first[iw + 1], top_first[iw]))
        fb.material_index = 0


def build_bok_choy(name, location, rotation_euler, scale, mat_stalk, mat_leaf, seed=1):
    rng = random.Random(seed)
    bm = bmesh.new()

    # Tight central heart bud
    for i in range(3):
        ang = (i / 3.0) * 2.0 * math.pi + rng.uniform(-0.2, 0.2)
        add_bok_choy_leaf(
            bm,
            base_radius=0.004,
            angle=ang,
            height=0.092 + rng.uniform(-0.005, 0.005),
            width=0.020,
            flare=0.008,
            curl=0.2,
            is_inner=True,
        )

    # Inner whorl (4 upright stalks)
    for i in range(4):
        ang = (i / 4.0) * 2.0 * math.pi + 0.35 + rng.uniform(-0.15, 0.15)
        add_bok_choy_leaf(
            bm,
            base_radius=0.009,
            angle=ang,
            height=0.125 + rng.uniform(-0.008, 0.008),
            width=0.028,
            flare=0.018,
            curl=0.6,
            is_inner=True,
        )

    # Outer whorl (6 lush spoon stalks)
    for i in range(6):
        ang = (i / 6.0) * 2.0 * math.pi + rng.uniform(-0.12, 0.12)
        add_bok_choy_leaf(
            bm,
            base_radius=0.015,
            angle=ang,
            height=0.148 + rng.uniform(-0.010, 0.010),
            width=0.036,
            flare=0.028 + rng.uniform(-0.004, 0.005),
            curl=1.1 + rng.uniform(-0.2, 0.3),
            is_inner=False,
        )

    obj = create_mesh_object(name, bm, materials=[mat_stalk, mat_leaf])
    obj.location = location
    obj.rotation_euler = rotation_euler
    obj.scale = (scale, scale, scale)
    return obj


def add_tube_segment(bm, points, radii, n_sides=8, mat_idx=0):
    """Sweep a circular cross-section along 3D points with given radii."""
    rings = []
    n_pts = len(points)
    for i, p in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        up = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(up)) > 0.95:
            up = Vector((1.0, 0.0, 0.0))
        side = tangent.cross(up).normalized()
        binorm = side.cross(tangent).normalized()

        r = radii[i]
        ring = []
        for k in range(n_sides):
            ang = (k / n_sides) * 2.0 * math.pi
            v_pos = p + (side * math.cos(ang) + binorm * math.sin(ang)) * r
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(n_sides):
            nk = (k + 1) % n_sides
            f = bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
            f.material_index = mat_idx

    # Cap ends
    c0 = bm.verts.new(points[0])
    for k in range(n_sides):
        nk = (k + 1) % n_sides
        f = bm.faces.new((c0, rings[0][nk], rings[0][k]))
        f.material_index = mat_idx

    c1 = bm.verts.new(points[-1])
    for k in range(n_sides):
        nk = (k + 1) % n_sides
        f = bm.faces.new((c1, rings[-1][k], rings[-1][nk]))
        f.material_index = mat_idx


def build_scallion_bundle(location, rotation_euler, mat_root, mat_sheath, mat_leaf, mat_tie):
    """Build a tied bundle of 8 slender Chinese green scallions (香葱)."""
    rng = random.Random(42)
    bm = bmesh.new()

    offsets = [
        (0.0, 0.0),
        (0.011, 0.002),
        (-0.010, 0.004),
        (0.004, 0.011),
        (-0.005, -0.010),
        (0.012, -0.008),
        (-0.012, -0.005),
        (0.002, -0.013),
    ]

    for idx, (ox, oy) in enumerate(offsets):
        length_scale = rng.uniform(0.90, 1.12)
        fan_x = ox * 1.4 + rng.uniform(-0.008, 0.008)
        fan_y = oy * 1.4 + rng.uniform(-0.008, 0.008)

        # Lower white root bulb -> pale green sheath (z = 0.0 to 0.11)
        pts_base = [
            Vector((ox * 0.9, oy * 0.9, 0.0)),
            Vector((ox * 0.95, oy * 0.95, 0.022)),
            Vector((ox, oy, 0.060)),
            Vector((ox + fan_x * 0.15, oy + fan_y * 0.15, 0.105)),
        ]
        rad_base = [0.0042, 0.0054, 0.0043, 0.0038]
        # White root part
        add_tube_segment(bm, pts_base[:3], rad_base[:3], n_sides=8, mat_idx=0)
        # Pale-green transition sheath
        add_tube_segment(bm, pts_base[2:], rad_base[2:], n_sides=8, mat_idx=1)

        # Two hollow-looking green tubular leaves fanning with a gentle natural arch
        for b in range(2):
            ang = (idx * 1.3 + b * 2.7) % (2.0 * math.pi)
            b_dx = math.cos(ang) * (0.012 + 0.007 * b) + fan_x * 0.9
            b_dy = math.sin(ang) * (0.012 + 0.007 * b) + fan_y * 0.9
            top_z = (0.195 + 0.040 * b) * length_scale

            start = pts_base[-1] + Vector((math.cos(ang) * 0.0012, math.sin(ang) * 0.0012, -0.004))
            mid1 = start.lerp(Vector((ox + b_dx * 0.35, oy + b_dy * 0.35, top_z * 0.72)), 0.55)
            mid2 = Vector((ox + b_dx * 0.68, oy + b_dy * 0.68, top_z * 0.90))
            tip = Vector((ox + b_dx * 1.05, oy + b_dy * 1.05, top_z - 0.008))
            add_tube_segment(
                bm,
                [start, mid1, mid2, tip],
                [0.0031, 0.0027, 0.0019, 0.0006],
                n_sides=7,
                mat_idx=2,
            )

    # Coiled twine / rubber tie band around z = 0.115..0.123 (visible at bag rim)
    tie_pts = []
    tie_rad = []
    n_tie = 28
    for i in range(n_tie):
        u = i / (n_tie - 1)
        ang = u * 4.0 * math.pi
        r_tie = 0.0185 + 0.0006 * math.sin(ang * 2.0)
        z_tie = 0.114 + u * 0.009
        tie_pts.append(Vector((math.cos(ang) * r_tie, math.sin(ang) * r_tie, z_tie)))
        tie_rad.append(0.0024)
    add_tube_segment(bm, tie_pts, tie_rad, n_sides=6, mat_idx=3)

    obj = create_mesh_object(
        "VeggieTote_ScallionBundle",
        bm,
        materials=[mat_root, mat_sheath, mat_leaf, mat_tie],
    )
    obj.location = location
    obj.rotation_euler = rotation_euler
    return obj


def get_world_bbox(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            co = eval_obj.matrix_world @ v.co
            min_co.x = min(min_co.x, co.x)
            min_co.y = min(min_co.y, co.y)
            min_co.z = min(min_co.z, co.z)
            max_co.x = max(max_co.x, co.x)
            max_co.y = max(max_co.y, co.y)
            max_co.z = max(max_co.z, co.z)
        eval_obj.to_mesh_clear()
    return min_co, max_co


def count_evaluated_tris(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total = 0
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total


def normalize_prop_objects(objs):
    min_co, max_co = get_world_bbox(objs)
    cx = 0.5 * (min_co.x + max_co.x)
    cy = 0.5 * (min_co.y + max_co.y)
    shift = Vector((-cx, -cy, -min_co.z))
    for obj in objs:
        obj.location += shift
    bpy.context.view_layer.update()


def export_glb(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview(prop_objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    min_co, max_co = get_world_bbox(prop_objs)
    center_z = 0.5 * (min_co.z + max_co.z)

    # Studio warm tabletop floor
    floor_bm = bmesh.new()
    bmesh.ops.create_grid(floor_bm, x_segments=1, y_segments=1, size=1.4)
    mat_floor = make_material("PreviewFloor", (0.76, 0.70, 0.62), roughness=0.82, specular=0.25)
    create_mesh_object("Preview_Floor", floor_bm, material=mat_floor)

    # Warm 2700K 3-point lighting
    def add_area_light(name, loc, target, color, energy, size):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.color = color
        ldata.energy = energy
        ldata.size = size
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        direction = Vector(target) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    target = (0.0, 0.0, center_z)
    add_area_light("KeyLight_2700K", (0.65, -0.55, 0.72), target, (1.0, 0.84, 0.64), 24.0, 0.55)
    add_area_light("FillLight_Warm", (-0.65, -0.45, 0.45), target, (0.96, 0.89, 0.78), 9.0, 0.70)
    add_area_light("RimLight_Warm", (-0.30, 0.70, 0.55), target, (1.0, 0.86, 0.66), 16.0, 0.50)

    # Soft warm world ambient
    world = bpy.data.worlds.new("WarmStudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.28, 0.24, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 0.7

    # Camera
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_pos = Vector((0.36, -0.44, 0.34))
    cam_obj.location = cam_pos
    cam_dir = Vector((0.0, 0.0, center_z + 0.01)) - cam_pos
    cam_obj.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath):
    with open(filepath, "rb") as f:
        header = f.read(12)
    magic, version, total_len = struct.unpack("<4sII", header)
    assert magic == b"glTF", f"Invalid glTF magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return os.path.getsize(filepath), total_len


def main():
    clear_scene()

    # Grounded warm PBR materials (zero harsh neon, zero pitch-black void)
    mat_bag = make_material(
        "FrostedCreamBag",
        base_color=(0.91, 0.86, 0.75),
        roughness=0.44,
        specular=0.52,
        alpha=0.58,
        coat_weight=0.10,
        double_sided=False,
    )
    mat_bok_stalk = make_material(
        "BokChoyStalk",
        base_color=(0.74, 0.85, 0.60),
        roughness=0.36,
        specular=0.58,
        coat_weight=0.15,
    )
    mat_bok_leaf = make_material(
        "BokChoyLeaf",
        base_color=(0.14, 0.37, 0.13),
        roughness=0.46,
        specular=0.45,
        coat_weight=0.08,
    )
    mat_scallion_root = make_material(
        "ScallionRoot",
        base_color=(0.90, 0.87, 0.78),
        roughness=0.44,
        specular=0.48,
    )
    mat_scallion_sheath = make_material(
        "ScallionSheath",
        base_color=(0.52, 0.70, 0.36),
        roughness=0.42,
        specular=0.50,
    )
    mat_scallion_leaf = make_material(
        "ScallionLeaf",
        base_color=(0.15, 0.39, 0.14),
        roughness=0.38,
        specular=0.52,
        coat_weight=0.10,
    )
    mat_tie = make_material(
        "HempTwineTie",
        base_color=(0.64, 0.27, 0.19),
        roughness=0.76,
        specular=0.30,
    )

    prop_objs = []
    prop_objs.extend(build_grocery_bag(mat_bag))

    # 3 layered bok choy heads nestled on the left/center of the bag
    prop_objs.append(
        build_bok_choy(
            "VeggieTote_BokChoy_Hero",
            location=(-0.028, 0.006, 0.068),
            rotation_euler=Euler((0.12, -0.18, 0.35), "XYZ"),
            scale=1.06,
            mat_stalk=mat_bok_stalk,
            mat_leaf=mat_bok_leaf,
            seed=11,
        )
    )
    prop_objs.append(
        build_bok_choy(
            "VeggieTote_BokChoy_Side",
            location=(-0.042, -0.022, 0.060),
            rotation_euler=Euler((-0.22, -0.12, -0.60), "XYZ"),
            scale=0.88,
            mat_stalk=mat_bok_stalk,
            mat_leaf=mat_bok_leaf,
            seed=23,
        )
    )
    prop_objs.append(
        build_bok_choy(
            "VeggieTote_BokChoy_Back",
            location=(-0.005, 0.028, 0.058),
            rotation_euler=Euler((0.20, 0.05, 1.15), "XYZ"),
            scale=0.92,
            mat_stalk=mat_bok_stalk,
            mat_leaf=mat_bok_leaf,
            seed=37,
        )
    )

    # Bundled green scallions leaning cleanly through the top opening (no wall/handle clipping)
    prop_objs.append(
        build_scallion_bundle(
            location=(0.032, -0.010, 0.052),
            rotation_euler=Euler((-0.22, 0.06, -0.25), "XYZ"),
            mat_root=mat_scallion_root,
            mat_sheath=mat_scallion_sheath,
            mat_leaf=mat_scallion_leaf,
            mat_tie=mat_tie,
        )
    )

    normalize_prop_objects(prop_objs)
    min_co, max_co = get_world_bbox(prop_objs)
    dims = max_co - min_co
    tri_count = count_evaluated_tris(prop_objs)

    export_glb(prop_objs, OUTPUT_GLB)
    file_bytes, gltf_len = verify_glb(OUTPUT_GLB)
    render_preview(prop_objs, OUTPUT_PREVIEW)

    print(
        f"[veggie_tote_3d] dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})m "
        f"tris={tri_count} glb_bytes={file_bytes} gltf_len={gltf_len}"
    )


if __name__ == "__main__":
    main()
