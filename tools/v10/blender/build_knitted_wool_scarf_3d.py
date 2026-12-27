"""Build Wave 4 Prop: knitted_wool_scarf_3d.

Cozy folded oatmeal-and-terracotta ribbed knit wool scarf with organic S-fold drape,
geometric knit ribbing, woven accent stripes, stitched leather corner tag, and soft wool fringe.

Outputs:
- /home/dianrobot/pkson/game/assets/models/v10/knitted_wool_scarf_3d.glb
- /home/dianrobot/pkson/build/v10/glb_previews/knitted_wool_scarf_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/knitted_wool_scarf_3d.glb"
OUT_PNG = "/home/dianrobot/pkson/build/v10/glb_previews/knitted_wool_scarf_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color, roughness=0.94, metallic=0.0, specular=0.14):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    return mat


def create_materials():
    # Linear RGB values tuned for warm 2700K cozy Chinese-realism
    return {
        "oatmeal_wool": make_material("OatmealRibbedWool", (0.58, 0.49, 0.37), roughness=0.94, specular=0.14),
        "terracotta_wool": make_material("TerracottaRibbedWool", (0.38, 0.085, 0.042), roughness=0.93, specular=0.15),
        "espresso_stripe": make_material("WarmEspressoStripe", (0.13, 0.095, 0.072), roughness=0.92, specular=0.16),
        "fringe_oatmeal": make_material("OatmealFringeWool", (0.63, 0.54, 0.42), roughness=0.95, specular=0.12),
        "leather_tag": make_material("WarmSuedeTag", (0.28, 0.15, 0.08), roughness=0.72, specular=0.25),
    }


def set_smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def scarf_centerline_point(s):
    """Parametric S-fold centerline (s in [0, 1]) in the X-Z plane.

    Traces a plush, three-tier folded winter scarf:
    - s in [0.00, 0.34]: bottom tier running from x=-0.105 to x=+0.095 at z≈0.011
    - s in [0.34, 0.46]: rounded U-bend on the right (+X) rising to z≈0.036
    - s in [0.46, 0.72]: middle tier running back from x=+0.095 to x=-0.088 at z≈0.037
    - s in [0.72, 0.82]: rounded U-bend on the left (-X) rising to z≈0.062
    - s in [0.82, 1.00]: top draped flap curving right across the top and gently dipping down
    """
    if s <= 0.34:
        t = s / 0.34
        x = -0.102 + t * 0.194
        z = 0.011 + 0.0018 * math.sin(t * math.pi)
    elif s <= 0.46:
        t = (s - 0.34) / 0.12
        ang = -0.5 * math.pi + t * math.pi
        x = 0.092 + 0.015 * math.cos(ang)
        z = 0.0245 + 0.0135 * math.sin(ang)
    elif s <= 0.72:
        t = (s - 0.46) / 0.26
        x = 0.092 - t * 0.180
        z = 0.038 + 0.0025 * math.sin(t * math.pi)
    elif s <= 0.82:
        t = (s - 0.72) / 0.10
        ang = 0.5 * math.pi + t * math.pi
        x = -0.088 + 0.014 * math.cos(ang)
        z = 0.0505 - 0.0125 * math.sin(ang)
    else:
        t = (s - 0.82) / 0.18
        x = -0.088 + t * 0.168
        # Gentle organic drape settling onto the middle tier
        z = 0.063 + 0.003 * math.sin(t * math.pi) - 0.010 * (t ** 1.7)
    return Vector((x, 0.0, z))


def build_folded_scarf_body(mats, col):
    """Sweep a plush ribbed knit cross-section along the S-fold centerline."""
    mesh = bpy.data.meshes.new("KnittedScarfBody")
    obj = bpy.data.objects.new("KnittedScarfBody", mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    segs_s = 76
    segs_w = 18  # across scarf width (Y)
    width = 0.168
    half_thick = 0.0085

    # Precompute centerline samples and tangents/normals in XZ
    pts = [scarf_centerline_point(i / segs_s) for i in range(segs_s + 1)]
    normals = []
    for i in range(segs_s + 1):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == segs_s:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            tang = (pts[i + 1] - pts[i - 1]).normalized()
        # Normal in XZ plane pointing outward/upward
        n = Vector((-tang.z, 0.0, tang.x)).normalized()
        normals.append(n)

    # Build top & bottom surface grids
    top_grid = []
    bot_grid = []
    for i in range(segs_s + 1):
        s = i / segs_s
        p = pts[i]
        n = normals[i]
        # Subtle organic skew/shift in Y per tier so fold looks hand-placed
        y_shift = 0.006 * math.sin(s * math.pi * 2.5)
        row_t = []
        row_b = []
        for j in range(segs_w + 1):
            tv = j / segs_w
            sy = tv * 2.0 - 1.0  # -1..1
            y = sy * (width * 0.5) + y_shift

            # Edge rounding along scarf width + subtle knit rib fluting
            edge_taper = math.sqrt(max(0.18, 1.0 - 0.72 * (sy ** 6)))
            rib = 0.0011 * math.cos(tv * math.pi * 14.0)
            wave = 0.0016 * math.sin(s * 14.0 + sy * 2.4)

            th = (half_thick + rib) * edge_taper
            pt_top = p + Vector((0.0, y, 0.0)) + n * (th + wave * 0.35)
            pt_bot = p + Vector((0.0, y, 0.0)) - n * (th - wave * 0.35)
            row_t.append(bm.verts.new(pt_top))
            row_b.append(bm.verts.new(pt_bot))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    def stripe_mat_index(s_mid):
        # Terracotta broad stripes + thin espresso accent stripes near both ends & middle
        if (0.04 <= s_mid <= 0.11) or (0.86 <= s_mid <= 0.94) or (0.50 <= s_mid <= 0.56):
            return 1  # terracotta_wool
        if (0.125 <= s_mid <= 0.145) or (0.83 <= s_mid <= 0.848):
            return 2  # espresso_stripe
        return 0  # oatmeal_wool

    # Top and bottom faces
    for i in range(segs_s):
        mat_idx = stripe_mat_index((i + 0.5) / segs_s)
        for j in range(segs_w):
            ft = bm.faces.new((top_grid[i][j], top_grid[i + 1][j], top_grid[i + 1][j + 1], top_grid[i][j + 1]))
            ft.material_index = mat_idx
            fb = bm.faces.new((bot_grid[i][j], bot_grid[i][j + 1], bot_grid[i + 1][j + 1], bot_grid[i + 1][j]))
            fb.material_index = mat_idx

        # Left and right selvedge edges
        fl = bm.faces.new((bot_grid[i][0], bot_grid[i + 1][0], top_grid[i + 1][0], top_grid[i][0]))
        fl.material_index = mat_idx
        fr = bm.faces.new((top_grid[i][segs_w], top_grid[i + 1][segs_w], bot_grid[i + 1][segs_w], bot_grid[i][segs_w]))
        fr.material_index = mat_idx

    # Start and end caps
    for j in range(segs_w):
        f0 = bm.faces.new((bot_grid[0][j], top_grid[0][j], top_grid[0][j + 1], bot_grid[0][j + 1]))
        f0.material_index = 0
        f1 = bm.faces.new((top_grid[segs_s][j], bot_grid[segs_s][j], bot_grid[segs_s][j + 1], top_grid[segs_s][j + 1]))
        f1.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mats["oatmeal_wool"])
    obj.data.materials.append(mats["terracotta_wool"])
    obj.data.materials.append(mats["espresso_stripe"])
    return obj


def add_fringe_strand(bm, start_pt, direction_xy, length, drop_z, radius, mat_index, phase):
    """Add one softly curved wool fringe tassel tube into bm."""
    segs_len = 7
    segs_rad = 6

    pts = []
    for k in range(segs_len + 1):
        t = k / segs_len
        # Gentle organic wave + gravity drape
        lateral = Vector((-direction_xy.y, direction_xy.x, 0.0))
        wiggle = 0.0028 * math.sin(t * math.pi * 1.4 + phase) * t
        p = (
            start_pt
            + direction_xy * (t * length)
            + lateral * wiggle
            + Vector((0.0, 0.0, -drop_z * (t ** 1.45)))
        )
        p.z = max(0.0022, p.z)
        pts.append(p)

    rings = []
    for k, p in enumerate(pts):
        if k < len(pts) - 1:
            tang = (pts[k + 1] - p).normalized()
        else:
            tang = (p - pts[k - 1]).normalized()
        up = Vector((0.0, 0.0, 1.0))
        side = tang.cross(up)
        if side.length < 1e-4:
            side = Vector((1.0, 0.0, 0.0))
        else:
            side.normalize()
        up_ortho = side.cross(tang).normalized()

        # Slightly tapered at tip
        r = radius * (1.0 - 0.25 * (k / segs_len))
        ring = []
        for a in range(segs_rad):
            ang = 2.0 * math.pi * a / segs_rad
            v = bm.verts.new(p + side * (r * math.cos(ang)) + up_ortho * (r * math.sin(ang)))
            ring.append(v)
        rings.append(ring)

    for k in range(segs_len):
        for a in range(segs_rad):
            an = (a + 1) % segs_rad
            f = bm.faces.new((rings[k][a], rings[k][an], rings[k + 1][an], rings[k + 1][a]))
            f.material_index = mat_index

    # End caps
    f_start = bm.faces.new(list(reversed(rings[0])))
    f_start.material_index = mat_index
    f_end = bm.faces.new(rings[-1])
    f_end.material_index = mat_index


def build_fringe_tassels(mats, col):
    """Build soft wool fringe strands emerging from both ends of the folded scarf."""
    mesh = bpy.data.meshes.new("WoolFringeTassels")
    obj = bpy.data.objects.new("WoolFringeTassels", mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    width = 0.160
    num_strands = 15

    # 1. Upper draped end (s = 1.0, pointing +X and draping gently down)
    p_end = scarf_centerline_point(1.0)
    y_shift_end = 0.006 * math.sin(1.0 * math.pi * 2.5)
    for idx in range(num_strands):
        tv = idx / (num_strands - 1)
        y = (tv * 2.0 - 1.0) * (width * 0.48) + y_shift_end
        start = Vector((p_end.x - 0.001, y, p_end.z + 0.0015))
        angle_spread = (tv - 0.5) * 0.22 + 0.08 * math.sin(idx * 1.9)
        dir_xy = Vector((math.cos(angle_spread), math.sin(angle_spread), 0.0)).normalized()
        mat_idx = 1 if (idx % 4 == 1) else 0
        add_fringe_strand(
            bm,
            start_pt=start,
            direction_xy=dir_xy,
            length=0.036 + 0.004 * math.sin(idx * 2.3),
            drop_z=0.0085,
            radius=0.0021,
            mat_index=mat_idx,
            phase=idx * 0.85,
        )

    # 2. Lower base end (s = 0.0, pointing -X resting along the tabletop)
    p_start = scarf_centerline_point(0.0)
    for idx in range(num_strands):
        tv = idx / (num_strands - 1)
        y = (tv * 2.0 - 1.0) * (width * 0.48)
        start = Vector((p_start.x + 0.002, y, p_start.z - 0.001))
        angle_spread = math.pi + (tv - 0.5) * 0.20 + 0.07 * math.cos(idx * 2.1)
        dir_xy = Vector((math.cos(angle_spread), math.sin(angle_spread), 0.0)).normalized()
        mat_idx = 1 if (idx % 4 == 2) else 0
        add_fringe_strand(
            bm,
            start_pt=start,
            direction_xy=dir_xy,
            length=0.030 + 0.004 * math.cos(idx * 1.7),
            drop_z=0.008,
            radius=0.0021,
            mat_index=mat_idx,
            phase=idx * 1.15 + 1.2,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mats["fringe_oatmeal"])
    obj.data.materials.append(mats["terracotta_wool"])
    return obj


def build_suede_corner_tag(mat_tag, col):
    """Small stitched suede knitwear label tucked on the top scarf corner."""
    mesh = bpy.data.meshes.new("SuedeCornerTag")
    obj = bpy.data.objects.new("SuedeCornerTag", mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.024, 0.013, 0.0022), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()

    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = 0.0005
    mod.segments = 2

    p_top = scarf_centerline_point(0.92)
    obj.location = (p_top.x - 0.008, -0.064, p_top.z + 0.0088)
    obj.rotation_euler = (math.radians(4.0), math.radians(5.5), math.radians(-6.0))
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    obj.select_set(False)

    set_smooth(obj)
    obj.data.materials.append(mat_tag)
    return obj


def normalize_prop_objects(objs):
    """Center X/Y and place lowest Z at Z = 0.0."""
    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))

    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            wv = obj.matrix_world @ v.co
            min_v.x = min(min_v.x, wv.x)
            min_v.y = min(min_v.y, wv.y)
            min_v.z = min(min_v.z, wv.z)
            max_v.x = max(max_v.x, wv.x)
            max_v.y = max(max_v.y, wv.y)
            max_v.z = max(max_v.z, wv.z)
        eval_obj.to_mesh_clear()

    cx = (min_v.x + max_v.x) * 0.5
    cy = (min_v.y + max_v.y) * 0.5
    dz = -min_v.z

    for obj in objs:
        obj.location.x -= cx
        obj.location.y -= cy
        obj.location.z += dz

    bpy.context.view_layer.update()
    return (max_v.x - min_v.x, max_v.y - min_v.y, max_v.z - min_v.z)


def count_triangles(objs):
    total_tris = 0
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


def export_glb(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview(filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath

    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Base Contrast"
    scene.view_settings.exposure = 0.25

    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    bpy.ops.mesh.primitive_plane_add(size=6.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "StudioGround"
    ground_mat = make_material("WarmTabletop", (0.29, 0.22, 0.16), roughness=0.72, metallic=0.0, specular=0.30)
    ground.data.materials.append(ground_mat)

    key_data = bpy.data.lights.new(name="Key2700K", type="AREA")
    key_data.energy = 14.5
    key_data.color = (1.0, 0.76, 0.50)
    key_data.size = 0.55
    key_obj = bpy.data.objects.new(name="Key2700K", object_data=key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (0.40, -0.44, 0.52)
    key_obj.rotation_euler = (math.radians(48), math.radians(15), math.radians(40))

    fill_data = bpy.data.lights.new(name="FillWarm", type="AREA")
    fill_data.energy = 5.5
    fill_data.color = (0.95, 0.84, 0.72)
    fill_data.size = 0.85
    fill_obj = bpy.data.objects.new(name="FillWarm", object_data=fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.location = (-0.48, -0.35, 0.38)
    fill_obj.rotation_euler = (math.radians(52), math.radians(-18), math.radians(-48))

    rim_data = bpy.data.lights.new(name="RimWarm", type="AREA")
    rim_data.energy = 4.5
    rim_data.color = (1.0, 0.82, 0.62)
    rim_data.size = 0.50
    rim_obj = bpy.data.objects.new(name="RimWarm", object_data=rim_data)
    scene.collection.objects.link(rim_obj)
    rim_obj.location = (-0.15, 0.50, 0.36)
    rim_obj.rotation_euler = (math.radians(-52), 0.0, math.radians(165))

    cam_data = bpy.data.cameras.new(name="PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new(name="PreviewCam", object_data=cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.24, -0.35, 0.22)

    target = Vector((0.0, 0.0, 0.032))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def verify_glb_header(filepath):
    with open(filepath, "rb") as f:
        magic, version, length = struct.unpack("<4sII", f.read(12))
    assert magic == b"glTF", f"Invalid glTF magic: {magic!r}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return length


def main():
    clear_scene()
    col = bpy.context.scene.collection
    mats = create_materials()

    objs = [
        build_folded_scarf_body(mats, col),
        build_fringe_tassels(mats, col),
        build_suede_corner_tag(mats["leather_tag"], col),
    ]

    dims = normalize_prop_objects(objs)
    tris = count_triangles(objs)

    export_glb(objs, OUT_GLB)
    glb_bytes = verify_glb_header(OUT_GLB)
    render_preview(OUT_PNG)

    print(
        f"BUILT knitted_wool_scarf_3d | dims=({dims[0]:.3f}, {dims[1]:.3f}, {dims[2]:.3f})m | "
        f"tris={tris} | glb_bytes={glb_bytes}"
    )


if __name__ == "__main__":
    main()
