"""Deterministic Blender 4.5.18 LTS builder for Wave 4 Prop: peachwood_comb_3d.

Hand-carved warm polished peachwood fine-tooth crescent comb with carved
spine contour groove and a small terracotta braided silk cord loop + wood bead.
"""

import math
import os
import struct

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


OUTPUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/peachwood_comb_3d.glb"
OUTPUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/peachwood_comb_3d_preview.png"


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
    roughness=0.35,
    metallic=0.0,
    specular=0.5,
    coat_weight=0.0,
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


def spine_top_y(u):
    """Upper crescent arch Y(u) for u in [-1, 1]."""
    # High graceful moon arch peaking at center, tapering cleanly to rounded horns
    return 0.032 + 0.028 * math.cos(u * math.pi * 0.5) ** 1.25


def spine_bot_y(u):
    """Lower spine / tooth-root baseline Y(u) for u in [-1, 1]."""
    return 0.025 + 0.008 * math.cos(u * math.pi * 0.5) ** 1.4


def tooth_tip_y(u):
    """Bottom tip curve of teeth (very gentle ergonomic arc)."""
    return -0.004 + 0.006 * (u * u)


def build_comb_spine(mat_wood, mat_groove):
    """Build the sculpted crescent spine with beveled cross-section & carved groove."""
    bm = bmesh.new()

    n_u = 36
    # Cross-section profile around Y-Z (normalized v in [0, 1] from bottom root to top arch)
    # 10 points forming a rounded teardrop/lens cross-section with a subtle carved contour groove
    # Each entry: (v_frac, z_half_thick_scale, mat_idx)
    profile_top = [
        (0.00, 0.36, 0),  # root front
        (0.18, 0.62, 0),
        (0.38, 0.88, 0),
        (0.50, 0.78, 1),  # carved decorative groove
        (0.62, 0.96, 0),
        (0.82, 0.92, 0),
        (0.95, 0.62, 0),
        (1.00, 0.00, 0),  # crest ridge
    ]

    # Build full closed loop around cross-section (top side + bottom side)
    sec_pts = []
    # Bottom root center -> top side -> crest -> bottom side
    for v, zs, midx in profile_top:
        sec_pts.append((v, zs, midx))
    for v, zs, midx in reversed(profile_top[:-1]):
        sec_pts.append((v, -zs, midx))
    n_sec = len(sec_pts)

    half_len = 0.088
    max_half_z = 0.0062

    rings = []
    for iu in range(n_u):
        u = -1.0 + 2.0 * (iu / (n_u - 1))
        x = u * half_len
        y0 = spine_bot_y(u)
        y1 = spine_top_y(u)

        # Taper thickness slightly near the left/right ends
        end_taper = 0.72 + 0.28 * (math.cos(u * math.pi * 0.5) ** 0.7)
        hz = max_half_z * end_taper

        # Slight upward curve at ends for hand-carved organic feel
        z_center = 0.0065

        ring = []
        for v, zs, _ in sec_pts:
            y = y0 + (y1 - y0) * v
            z = z_center + zs * hz
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    # Connect rings
    for iu in range(n_u - 1):
        r0 = rings[iu]
        r1 = rings[iu + 1]
        for k in range(n_sec):
            nk = (k + 1) % n_sec
            f = bm.faces.new((r0[k], r1[k], r1[nk], r0[nk]))
            # Groove highlight in the carved valley (excluding very tips)
            u_mid = -1.0 + 2.0 * ((iu + 0.5) / (n_u - 1))
            if abs(u_mid) < 0.84 and (sec_pts[k][2] == 1 or sec_pts[nk][2] == 1):
                f.material_index = 1
            else:
                f.material_index = 0

    # Cap both ends smoothly
    for end_idx, flip in ((0, True), (-1, False)):
        ring = rings[end_idx]
        u = -1.0 if end_idx == 0 else 1.0
        cx = u * (half_len + 0.0022)
        cy = 0.5 * (spine_bot_y(u) + spine_top_y(u))
        c_vert = bm.verts.new((cx, cy, 0.0065))
        for k in range(n_sec):
            nk = (k + 1) % n_sec
            if flip:
                f = bm.faces.new((c_vert, ring[nk], ring[k]))
            else:
                f = bm.faces.new((c_vert, ring[k], ring[nk]))
            f.material_index = 0

    return create_mesh_object("PeachwoodComb_Spine", bm, materials=[mat_wood, mat_groove])


def add_carved_tooth(bm, x_center, half_w_root, half_w_tip, y_root, y_tip, z_center, hz_root, hz_tip):
    """Add a single smooth, rounded-profile tapered peachwood tooth."""
    n_y = 5
    n_seg = 8  # rounded diamond/oval cross-section

    rings = []
    for iy in range(n_y):
        t = iy / (n_y - 1)  # 0 = embedded in spine root, 1 = tooth tip
        y = y_root + (y_tip - y_root) * t
        # Smooth taper with rounded nose at tip
        if t < 0.85:
            u = t / 0.85
            hw = half_w_root + (half_w_tip - half_w_root) * u
            hz = hz_root + (hz_tip - hz_root) * u
        else:
            u = (t - 0.85) / 0.15
            bulb = math.cos(u * math.pi * 0.45)
            hw = half_w_tip * max(bulb, 0.25)
            hz = hz_tip * max(bulb, 0.25)

        ring = []
        for k in range(n_seg):
            ang = (k / n_seg) * 2.0 * math.pi
            vx = x_center + math.cos(ang) * hw
            vz = z_center + math.sin(ang) * hz
            ring.append(bm.verts.new((vx, y, vz)))
        rings.append(ring)

    for iy in range(n_y - 1):
        r0 = rings[iy]
        r1 = rings[iy + 1]
        for k in range(n_seg):
            nk = (k + 1) % n_seg
            bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))

    # Cap tip smoothly
    tip_c = bm.verts.new((x_center, y_tip - 0.0012, z_center))
    for k in range(n_seg):
        nk = (k + 1) % n_seg
        bm.faces.new((tip_c, rings[-1][k], rings[-1][nk]))

    # Cap root inside spine
    root_c = bm.verts.new((x_center, y_root + 0.001, z_center))
    for k in range(n_seg):
        nk = (k + 1) % n_seg
        bm.faces.new((root_c, rings[0][nk], rings[0][k]))


def build_comb_teeth(mat_wood):
    """Build 2 end guard teeth + 26 finely carved tapered peachwood teeth."""
    bm = bmesh.new()
    half_len = 0.088
    z_center = 0.0065

    # Two sturdy rounded outer guard teeth at left & right horns
    for sign in (-1.0, 1.0):
        u = sign * 0.945
        xc = u * half_len
        y_root = spine_bot_y(u) + 0.0045
        y_tip = tooth_tip_y(u) + 0.002
        add_carved_tooth(
            bm,
            x_center=xc,
            half_w_root=0.0042,
            half_w_tip=0.0022,
            y_root=y_root,
            y_tip=y_tip,
            z_center=z_center,
            hz_root=0.0036,
            hz_tip=0.0016,
        )

    # 26 fine teeth evenly spaced across the inner span
    n_teeth = 26
    x_min = -0.074
    x_max = 0.074
    for i in range(n_teeth):
        frac = i / (n_teeth - 1)
        xc = x_min + (x_max - x_min) * frac
        u = xc / half_len
        y_root = spine_bot_y(u) + 0.0038
        y_tip = tooth_tip_y(u)
        add_carved_tooth(
            bm,
            x_center=xc,
            half_w_root=0.00165,
            half_w_tip=0.00085,
            y_root=y_root,
            y_tip=y_tip,
            z_center=z_center,
            hz_root=0.0026,
            hz_tip=0.0011,
        )

    return create_mesh_object("PeachwoodComb_Teeth", bm, material=mat_wood)


def add_tube(bm, points, radius, n_sides=8, closed=False, mat_idx=0):
    rings = []
    n_pts = len(points)
    for i, p in enumerate(points):
        if closed:
            tangent = (points[(i + 1) % n_pts] - points[(i - 1) % n_pts]).normalized()
        elif i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        up = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(up)) > 0.92:
            up = Vector((1.0, 0.0, 0.0))
        side = tangent.cross(up).normalized()
        binorm = side.cross(tangent).normalized()

        ring = []
        for k in range(n_sides):
            ang = (k / n_sides) * 2.0 * math.pi
            pt = p + (side * math.cos(ang) + binorm * math.sin(ang)) * radius
            ring.append(bm.verts.new(pt))
        rings.append(ring)

    seg_count = n_pts if closed else n_pts - 1
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n_pts]
        for k in range(n_sides):
            nk = (k + 1) % n_sides
            f = bm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))
            f.material_index = mat_idx


def build_silk_cord_and_bead(mat_cord, mat_bead):
    """Add a small cozy terracotta silk cord loop & carved sandalwood bead on the right horn."""
    bm = bmesh.new()

    # Brass/wood eyelet collar sitting near right horn (x=0.079, y=0.036)
    # Cord emerges from right horn and rests gracefully on the tabletop
    cord_pts = []
    n_pts = 26
    for i in range(n_pts):
        u = i / (n_pts - 1)
        ang = u * 2.0 * math.pi
        # Teardrop loop resting softly to the right-top of the comb
        px = 0.083 + 0.022 * (1.0 - math.cos(ang)) * 0.5 + 0.006 * math.sin(ang)
        py = 0.036 + 0.011 * math.sin(ang) + 0.008 * (1.0 - math.cos(ang)) * 0.5
        pz = 0.0065 - 0.0038 * math.sin(ang * 0.5)
        cord_pts.append(Vector((px, py, max(pz, 0.0022))))
    add_tube(bm, cord_pts, radius=0.0014, n_sides=8, closed=True, mat_idx=0)

    # Small warm wooden bead near the knot
    bead_center = Vector((0.097, 0.041, 0.0046))
    bmesh.ops.create_uvsphere(
        bm,
        u_segments=14,
        v_segments=10,
        radius=0.0042,
        matrix=Matrix.Translation(bead_center) @ Matrix.Scale(0.85, 4, (0.0, 0.0, 1.0)),
    )
    for f in bm.faces:
        if f.calc_center_median().x > 0.092 and (f.calc_center_median() - bead_center).length < 0.0055:
            f.material_index = 1

    return create_mesh_object("PeachwoodComb_CordAndBead", bm, materials=[mat_cord, mat_bead])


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

    # Cozy warm matte linen tabletop backdrop
    floor_bm = bmesh.new()
    bmesh.ops.create_grid(floor_bm, x_segments=1, y_segments=1, size=1.0)
    mat_floor = make_material("PreviewFloor", (0.72, 0.66, 0.58), roughness=0.84, specular=0.22)
    create_mesh_object("Preview_Floor", floor_bm, material=mat_floor)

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
    add_area_light("KeyLight_2700K", (0.35, -0.35, 0.45), target, (1.0, 0.84, 0.64), 14.0, 0.38)
    add_area_light("FillLight_Warm", (-0.42, -0.25, 0.30), target, (0.96, 0.89, 0.78), 6.0, 0.48)
    add_area_light("RimLight_Warm", (-0.10, 0.42, 0.32), target, (1.0, 0.86, 0.66), 10.0, 0.35)

    world = bpy.data.worlds.new("WarmStudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.26, 0.22, 0.18, 1.0)
        bg.inputs["Strength"].default_value = 0.65

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 55.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    # High 3/4 tabletop angle so crescent arch, carved groove, fine teeth & cord shine clearly
    cam_pos = Vector((0.06, -0.22, 0.21))
    cam_obj.location = cam_pos
    cam_dir = Vector((0.0, 0.002, center_z)) - cam_pos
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

    mat_peachwood = make_material(
        "PolishedPeachwood",
        base_color=(0.54, 0.27, 0.11),
        roughness=0.28,
        specular=0.52,
        coat_weight=0.24,
    )
    mat_groove = make_material(
        "CarvedPeachwoodGroove",
        base_color=(0.35, 0.16, 0.06),
        roughness=0.45,
        specular=0.40,
        coat_weight=0.08,
    )
    mat_cord = make_material(
        "TerracottaSilkCord",
        base_color=(0.58, 0.18, 0.13),
        roughness=0.76,
        specular=0.28,
    )
    mat_bead = make_material(
        "SandalwoodBead",
        base_color=(0.68, 0.44, 0.21),
        roughness=0.30,
        specular=0.50,
        coat_weight=0.20,
    )

    prop_objs = [
        build_comb_spine(mat_peachwood, mat_groove),
        build_comb_teeth(mat_peachwood),
        build_silk_cord_and_bead(mat_cord, mat_bead),
    ]

    normalize_prop_objects(prop_objs)
    min_co, max_co = get_world_bbox(prop_objs)
    dims = max_co - min_co
    tri_count = count_evaluated_tris(prop_objs)

    export_glb(prop_objs, OUTPUT_GLB)
    file_bytes, gltf_len = verify_glb(OUTPUT_GLB)
    render_preview(prop_objs, OUTPUT_PREVIEW)

    print(
        f"[peachwood_comb_3d] dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})m "
        f"tris={tri_count} glb_bytes={file_bytes} gltf_len={gltf_len}"
    )


if __name__ == "__main__":
    main()
