"""Build Wave 3 Prop: folded_towels_3d.

Neat warm sun-dried cream and pale-sage cotton towel stack with soft fabric folds,
U-folded rounded edges, subtle dobby hem bands, and a woven cotton hanging loop.

Outputs:
- /home/dianrobot/pkson/game/assets/models/v10/folded_towels_3d.glb
- /home/dianrobot/pkson/build/v10/glb_previews/folded_towels_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/folded_towels_3d.glb"
OUT_PNG = "/home/dianrobot/pkson/build/v10/glb_previews/folded_towels_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name, base_color, roughness=0.92, metallic=0.0, specular=0.16):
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
        "cream_cotton": make_material("SunDriedCreamCotton", (0.76, 0.67, 0.53), roughness=0.92, specular=0.16),
        "cream_hem": make_material("CreamDobbyHem", (0.64, 0.55, 0.42), roughness=0.90, specular=0.18),
        "sage_cotton": make_material("PaleSageCotton", (0.34, 0.42, 0.31), roughness=0.92, specular=0.16),
        "sage_hem": make_material("SageDobbyHem", (0.26, 0.34, 0.24), roughness=0.90, specular=0.18),
        "oatmeal_cotton": make_material("WarmOatmealCotton", (0.62, 0.52, 0.39), roughness=0.92, specular=0.16),
        "stripe_terracotta": make_material("WovenTerracottaStripe", (0.42, 0.14, 0.08), roughness=0.88, specular=0.20),
        "loop_tag": make_material("WovenCottonTag", (0.72, 0.65, 0.54), roughness=0.86, specular=0.18),
    }


def set_smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True


def build_folded_towel_layer(
    name,
    width,
    depth,
    height,
    z_base,
    yaw_deg,
    offset_xy,
    fold_side,
    mat_body,
    mat_hem,
    col,
    phase=0.0,
):
    """Build a single plush folded towel with rounded U-fold profile and soft fabric waves.

    fold_side: +1 means the rounded U-fold faces +Y (front/back), or -1 faces -Y.
    """
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    segs_x = 18
    segs_y = 14
    segs_z = 8  # enough vertical resolution for smooth U-fold & middle crease

    hw = width * 0.5
    hd = depth * 0.5
    hh = height * 0.5

    # Build a rounded superellipsoid-like grid with a subtle horizontal fold crease
    # on the open-edge side and a smooth U-bend on the folded-edge side.
    grid = []
    for k in range(segs_z + 1):
        tz = k / segs_z  # 0..1
        sz = tz * 2.0 - 1.0  # -1..1
        layer = []
        for j in range(segs_y + 1):
            ty = j / segs_y
            sy = ty * 2.0 - 1.0  # -1..1
            row = []
            for i in range(segs_x + 1):
                tx = i / segs_x
                sx = tx * 2.0 - 1.0  # -1..1

                # Pillow profile: round off corners and vertical sides
                r_xy = math.sqrt((sx ** 2) * 0.5 + (sy ** 2) * 0.5)
                corner_round = 1.0 - 0.14 * (sx ** 4) * (sy ** 4)

                # Vertical bulge (barrel shape on sides)
                side_bulge = math.sqrt(max(0.15, 1.0 - 0.65 * (sz ** 2)))
                x = sx * hw * corner_round * (0.94 + 0.06 * side_bulge)
                y = sy * hd * corner_round * (0.94 + 0.06 * side_bulge)

                # Folded U-edge vs open double-layer edge
                # On the open side (sy * fold_side < 0), indent slightly at sz=0 to show 2 stacked layers
                open_factor = max(0.0, -sy * fold_side)
                crease = 0.0045 * open_factor * math.exp(-((sz / 0.28) ** 2))
                # Pull open edges slightly inward at the crease
                y -= fold_side * crease * 0.85

                # Soft organic fabric pillow + gentle wrinkle waves on top/bottom
                edge_taper = (1.0 - 0.22 * (sx ** 4)) * (1.0 - 0.22 * (sy ** 4))
                wave = (
                    0.0014 * math.sin(sx * 3.8 + phase) * math.cos(sy * 2.6 + phase * 0.7)
                    + 0.0009 * math.sin(sx * 6.5 - sy * 3.1 + phase * 1.3)
                ) * (1.0 - 0.4 * (sx ** 2))

                z_local = sz * hh * edge_taper + tz * wave
                # Flatten bottom slightly so layers nest cleanly
                if sz < 0.0:
                    z_local *= 0.88

                v = bm.verts.new((x, y, z_base + hh + z_local))
                row.append(v)
            layer.append(row)
        grid.append(layer)

    # Outer skin faces from the 3D boundary of the grid
    # Top (k = segs_z) & Bottom (k = 0)
    for j in range(segs_y):
        for i in range(segs_x):
            f_top = bm.faces.new((
                grid[segs_z][j][i],
                grid[segs_z][j][i + 1],
                grid[segs_z][j + 1][i + 1],
                grid[segs_z][j + 1][i],
            ))
            f_top.material_index = 1 if (phase > 2.0 and j in (2, 3)) else 0
            f_bot = bm.faces.new((
                grid[0][j][i],
                grid[0][j + 1][i],
                grid[0][j + 1][i + 1],
                grid[0][j][i + 1],
            ))
            f_bot.material_index = 0

    # Front (j = 0) & Back (j = segs_y)
    for k in range(segs_z):
        for i in range(segs_x):
            f_f = bm.faces.new((
                grid[k][0][i],
                grid[k][0][i + 1],
                grid[k + 1][0][i + 1],
                grid[k + 1][0][i],
            ))
            # Assign dobby hem accent near bottom/top edge of open face
            f_f.material_index = 1 if (k in (1, segs_z - 2) and fold_side > 0) else 0

            f_b = bm.faces.new((
                grid[k][segs_y][i],
                grid[k + 1][segs_y][i],
                grid[k + 1][segs_y][i + 1],
                grid[k][segs_y][i + 1],
            ))
            f_b.material_index = 1 if (k in (1, segs_z - 2) and fold_side < 0) else 0

    # Left (i = 0) & Right (i = segs_x)
    for k in range(segs_z):
        for j in range(segs_y):
            f_l = bm.faces.new((
                grid[k][j][0],
                grid[k + 1][j][0],
                grid[k + 1][j + 1][0],
                grid[k][j + 1][0],
            ))
            f_l.material_index = 0
            f_r = bm.faces.new((
                grid[k][j][segs_x],
                grid[k][j + 1][segs_x],
                grid[k + 1][j + 1][segs_x],
                grid[k + 1][j][segs_x],
            ))
            f_r.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth(obj)
    obj.data.materials.append(mat_body)
    obj.data.materials.append(mat_hem)

    obj.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    obj.location = (offset_xy[0], offset_xy[1], 0.0)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    obj.select_set(False)
    return obj


def build_woven_stripe_band(name, width, depth, z_pos, y_offset, yaw_deg, offset_xy, mat_stripe, col):
    """Create a subtle woven accent stripe band hugging the top of the upper towel."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    segs_x = 16
    band_d = 0.016
    band_h = 0.0012
    hw = width * 0.46

    top_row_f = []
    top_row_b = []
    bot_row_f = []
    bot_row_b = []
    for i in range(segs_x + 1):
        tx = i / segs_x
        sx = tx * 2.0 - 1.0
        x = sx * hw
        taper = 1.0 - 0.16 * (sx ** 4)
        z = z_pos * taper + 0.0005 * math.sin(sx * 3.8 + 2.1)
        yf = y_offset - band_d * 0.5
        yb = y_offset + band_d * 0.5
        bot_row_f.append(bm.verts.new((x, yf, z - band_h * 0.5)))
        bot_row_b.append(bm.verts.new((x, yb, z - band_h * 0.5)))
        top_row_f.append(bm.verts.new((x, yf, z + band_h * 0.5)))
        top_row_b.append(bm.verts.new((x, yb, z + band_h * 0.5)))

    for i in range(segs_x):
        bm.faces.new((top_row_f[i], top_row_f[i + 1], top_row_b[i + 1], top_row_b[i]))
        bm.faces.new((bot_row_b[i], bot_row_b[i + 1], bot_row_f[i + 1], bot_row_f[i]))
        bm.faces.new((bot_row_f[i], bot_row_f[i + 1], top_row_f[i + 1], top_row_f[i]))
        bm.faces.new((top_row_b[i], top_row_b[i + 1], bot_row_b[i + 1], bot_row_b[i]))

    bm.faces.new((bot_row_b[0], bot_row_f[0], top_row_f[0], top_row_b[0]))
    bm.faces.new((bot_row_f[-1], bot_row_b[-1], top_row_b[-1], top_row_f[-1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(obj)
    obj.data.materials.append(mat_stripe)

    obj.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    obj.location = (offset_xy[0], offset_xy[1], 0.0)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    obj.select_set(False)
    return obj


def build_cotton_loop_tag(mat_tag, col):
    """Create a small folded woven cotton loop tag peeking out from the middle towel edge."""
    mesh = bpy.data.meshes.new("CottonLoopTag")
    obj = bpy.data.objects.new("CottonLoopTag", mesh)
    col.objects.link(obj)

    bm = bmesh.new()
    segs = 14
    loop_w = 0.0085
    loop_t = 0.0012

    top_pts = []
    bot_pts = []
    for i in range(segs + 1):
        t = i / segs
        ang = t * math.pi  # U-loop sticking out +X
        lx = 0.015 * math.sin(ang)
        lz = 0.0030 * math.cos(ang)
        p = Vector((lx, 0.0, lz))
        tangent = Vector((math.cos(ang), 0.0, -math.sin(ang))).normalized()
        normal = Vector((-tangent.z, 0.0, tangent.x)).normalized()

        v_bl = bm.verts.new(p - Vector((0.0, loop_w * 0.5, 0.0)))
        v_br = bm.verts.new(p + Vector((0.0, loop_w * 0.5, 0.0)))
        v_tl = bm.verts.new(p + normal * loop_t - Vector((0.0, loop_w * 0.5, 0.0)))
        v_tr = bm.verts.new(p + normal * loop_t + Vector((0.0, loop_w * 0.5, 0.0)))
        bot_pts.append((v_bl, v_br))
        top_pts.append((v_tl, v_tr))

    for i in range(segs):
        bm.faces.new((top_pts[i][0], top_pts[i][1], top_pts[i + 1][1], top_pts[i + 1][0]))
        bm.faces.new((bot_pts[i][1], bot_pts[i][0], bot_pts[i + 1][0], bot_pts[i + 1][1]))
        bm.faces.new((bot_pts[i][0], top_pts[i][0], top_pts[i + 1][0], bot_pts[i + 1][0]))
        bm.faces.new((top_pts[i][1], bot_pts[i][1], bot_pts[i + 1][1], top_pts[i + 1][1]))

    bm.faces.new((bot_pts[0][0], bot_pts[0][1], top_pts[0][1], top_pts[0][0]))
    bm.faces.new((top_pts[-1][0], top_pts[-1][1], bot_pts[-1][1], bot_pts[-1][0]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth(obj)
    obj.data.materials.append(mat_tag)

    obj.rotation_euler = (math.radians(8.0), math.radians(10.0), math.radians(-18.0))
    obj.location = (0.105, -0.052, 0.052)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    obj.select_set(False)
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
    key_data.energy = 14.0
    key_data.color = (1.0, 0.76, 0.50)
    key_data.size = 0.55
    key_obj = bpy.data.objects.new(name="Key2700K", object_data=key_data)
    scene.collection.objects.link(key_obj)
    key_obj.location = (0.40, -0.42, 0.52)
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
    cam_obj.location = (0.24, -0.34, 0.24)

    target = Vector((0.0, 0.0, 0.048))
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

    objs = []
    # 1. Bottom sun-dried cream bath towel
    objs.append(
        build_folded_towel_layer(
            "TowelBottomCream",
            width=0.250,
            depth=0.195,
            height=0.040,
            z_base=0.000,
            yaw_deg=-2.5,
            offset_xy=(0.0, 0.0),
            fold_side=-1.0,
            mat_body=mats["cream_cotton"],
            mat_hem=mats["cream_hem"],
            col=col,
            phase=0.4,
        )
    )

    # 2. Middle pale-sage cotton towel
    objs.append(
        build_folded_towel_layer(
            "TowelMiddleSage",
            width=0.232,
            depth=0.180,
            height=0.036,
            z_base=0.035,
            yaw_deg=3.5,
            offset_xy=(0.004, 0.003),
            fold_side=1.0,
            mat_body=mats["sage_cotton"],
            mat_hem=mats["sage_hem"],
            col=col,
            phase=1.3,
        )
    )

    # 3. Top warm cream-oatmeal hand towel (with woven terracotta stripe band on top faces)
    objs.append(
        build_folded_towel_layer(
            "TowelTopOatmeal",
            width=0.205,
            depth=0.158,
            height=0.031,
            z_base=0.067,
            yaw_deg=-4.2,
            offset_xy=(-0.004, -0.003),
            fold_side=-1.0,
            mat_body=mats["cream_cotton"],
            mat_hem=mats["stripe_terracotta"],
            col=col,
            phase=2.1,
        )
    )

    # 4. Woven cotton hanging loop tag on middle towel
    objs.append(build_cotton_loop_tag(mats["loop_tag"], col))

    dims = normalize_prop_objects(objs)
    tris = count_triangles(objs)

    export_glb(objs, OUT_GLB)
    glb_bytes = verify_glb_header(OUT_GLB)
    render_preview(OUT_PNG)

    print(
        f"BUILT folded_towels_3d | dims=({dims[0]:.3f}, {dims[1]:.3f}, {dims[2]:.3f})m | "
        f"tris={tris} | glb_bytes={glb_bytes}"
    )


if __name__ == "__main__":
    main()
