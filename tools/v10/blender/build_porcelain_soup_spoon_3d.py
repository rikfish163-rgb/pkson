"""Build `porcelain_soup_spoon_3d.glb` — cream celadon ceramic Chinese soup spoon resting on small dish.

Self-contained Blender 4.5.18 LTS headless builder script:
- Builds a small flared cream-celadon ceramic dish with a classic stoneware foot ring
  (unglazed warm biscuit-clay underside rim) and a delicate kiln iron-brown rim accent.
- Builds an authentic Chinese ceramic soup spoon (`调羹`) with a deep rounded bowl,
  smoothly swept curved handle with subtle concave channel, and rounded tip resting
  naturally across the dish.
- Normalizes scale (longest dimension ~0.19 m), centers X/Z, rests base cleanly on Z=0
  (glTF +Y up).
- Exports binary glTF 2.0 to `game/assets/models/v10/porcelain_soup_spoon_3d.glb`.
- Renders a 512x512 warm 2700K preview to `build/v10/glb_previews/porcelain_soup_spoon_3d_preview.png`.
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/porcelain_soup_spoon_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/porcelain_soup_spoon_3d_preview.png")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_shading(obj):
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def make_material_celadon():
    """Warm cream-celadon porcelain glaze (Song/contemporary Chinese ceramic)."""
    mat = bpy.data.materials.new(name="Celadon_Glaze")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (440, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (140, 0)
    # Soft pale cream-celadon green-ivory
    bsdf.inputs["Base Color"].default_value = (0.76, 0.80, 0.71, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.14
    bsdf.inputs["IOR"].default_value = 1.52
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.55
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.35
        bsdf.inputs["Coat Roughness"].default_value = 0.08

    # Ultra-subtle handmade glaze undulation
    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-460, -120)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-250, -120)
    noise.inputs["Scale"].default_value = 28.0
    noise.inputs["Detail"].default_value = 3.0

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-40, -120)
    bump.inputs["Strength"].default_value = 0.025
    bump.inputs["Distance"].default_value = 0.0005

    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_material_iron_rim():
    """Delicate kiln iron-brown ceramic rim line."""
    mat = bpy.data.materials.new(name="Kiln_Iron_Rim")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.24, 0.15, 0.085, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.24
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.25
        bsdf.inputs["Coat Roughness"].default_value = 0.12
    return mat


def make_material_biscuit():
    """Unglazed warm stoneware clay foot ring."""
    mat = bpy.data.materials.new(name="Stoneware_Biscuit")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.58, 0.48, 0.37, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.86
    return mat


def build_small_dish(mat_celadon, mat_rim, mat_biscuit):
    """Build small flared cream-celadon spoon dish with foot ring and iron-brown rim."""
    mesh = bpy.data.meshes.new("Celadon_Dish_Mesh")
    obj = bpy.data.objects.new("Celadon_Dish", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_celadon)  # 0
    obj.data.materials.append(mat_rim)      # 1
    obj.data.materials.append(mat_biscuit)  # 2

    bm = bmesh.new()
    n_seg = 48

    # Profile (r, z, mat_idx_for_segment_to_next)
    # Outer diameter ~0.116m (r=0.058m), height ~0.0185m
    profile = [
        (0.0,    0.0022, 0),  # inner recessed bottom center
        (0.025,  0.0022, 2),  # inner edge of foot ring
        (0.0265, 0.0000, 2),  # foot ring bottom inner
        (0.0305, 0.0000, 2),  # foot ring bottom outer
        (0.0320, 0.0028, 0),  # foot ring outer heel
        (0.0440, 0.0065, 0),  # outer belly
        (0.0545, 0.0130, 0),  # outer flare
        (0.0585, 0.0172, 1),  # outer lip (iron rim)
        (0.0582, 0.0188, 1),  # top lip (iron rim)
        (0.0558, 0.0188, 1),  # inner lip (iron rim)
        (0.0515, 0.0145, 0),  # inner flare
        (0.0405, 0.0085, 0),  # inner curve
        (0.0260, 0.0056, 0),  # inner flat well edge
        (0.0,    0.0052, 0),  # inner center
    ]

    rings = []
    for r, z, _ in profile:
        if r <= 1e-6:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            ring = []
            for j in range(n_seg):
                ang = 2.0 * math.pi * (j / n_seg)
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        mat_i = profile[i][2]
        if len(r0) == 1 and len(r1) > 1:
            vc = r0[0]
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                f = bm.faces.new((vc, r1[jn], r1[j]))
                f.material_index = mat_i
        elif len(r0) > 1 and len(r1) == 1:
            vc = r1[0]
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                f = bm.faces.new((r0[j], r0[jn], vc))
                f.material_index = mat_i
        else:
            for j in range(n_seg):
                jn = (j + 1) % n_seg
                f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
                f.material_index = mat_i

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth_shading(obj)
    return obj


def build_chinese_soup_spoon(mat_celadon, mat_rim):
    """Build authentic Chinese ceramic soup spoon (`调羹`) as a smooth solid shell.

    Built parametrically along length `u in [0, 1]` (0 = rounded front bowl tip,
    ~0.42 = bowl-to-handle neck, 1.0 = curved handle tail) and cross-section `v in [-1, 1]`.
    """
    mesh = bpy.data.meshes.new("Porcelain_Soup_Spoon_Mesh")
    obj = bpy.data.objects.new("Porcelain_Soup_Spoon", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_celadon)  # 0
    obj.data.materials.append(mat_rim)      # 1

    bm = bmesh.new()

    n_u = 34
    n_v = 11  # across width (-1 to +1)
    spoon_len = 0.148  # ~14.8 cm real Chinese soup spoon

    def spoon_profile(u):
        """Return (x, half_width, z_bottom, depth, thickness) along length u in [0, 1]."""
        x = (u - 0.30) * spoon_len  # bowl centered roughly over x=0

        if u < 0.44:
            # Bowl section: smooth teardrop/oval widening nicely then narrowing to neck
            t = u / 0.44  # 0..1
            # Rounded front tip, widest around t=0.45 (u~0.20), narrowing to handle neck
            w_bowl = 0.0225 * (math.sin(math.pi * (0.04 + 0.88 * t)) ** 0.72)
            # Blend smoothly into handle width near t=1
            half_w = max(0.0072, w_bowl) if t > 0.75 else max(0.0022, w_bowl)
            if t > 0.72:
                bt = (t - 0.72) / 0.28
                bt_s = bt * bt * (3.0 - 2.0 * bt)
                half_w = w_bowl * (1.0 - bt_s) + 0.0074 * bt_s

            # Bowl depth: flat-bottomed Chinese soup spoon well!
            depth = 0.0155 * (math.sin(math.pi * (0.06 + 0.86 * t)) ** 0.75)
            # Bottom z: sits flat at 0.0058 (just touching dish inner floor), curves up gently at front & neck
            z_bot = 0.0058 + 0.0055 * (max(0.0, 0.25 - t) / 0.25) ** 2.0 + 0.0065 * (max(0.0, t - 0.65) / 0.35) ** 2.0
            thick = 0.0028
        else:
            # Handle section: rises smoothly at ~22 deg, tapers gently then rounds cleanly at tail
            t = (u - 0.44) / 0.56  # 0..1
            # Subtle widening toward the tail, then rounded tip
            w_base = 0.0074 + 0.0026 * math.sin(t * math.pi * 0.82)
            if t > 0.84:
                tt = (t - 0.84) / 0.16
                w_base *= math.sqrt(max(0.04, 1.0 - tt * tt))
            half_w = max(0.0018, w_base)

            # Subtle concave channel along handle
            depth = 0.0042 * (1.0 - 0.55 * t)
            # Sweeping upward curve resting over the dish rim, with slight graceful hook at tip
            z_bot = (
                0.0123
                + 0.031 * (t ** 1.08)
                - 0.0035 * math.sin(t * math.pi)
                + 0.0030 * (max(0.0, t - 0.72) / 0.28) ** 2.0
            )
            thick = 0.0032 - 0.0005 * t

        return x, half_w, z_bot, depth, thick

    out_grid = []
    in_grid = []

    for iu in range(n_u):
        u = iu / (n_u - 1)
        x, half_w, z_bot, depth, thick = spoon_profile(u)

        # Estimate tangent along x-z for smooth thickness normal
        u_p = max(0.0, u - 0.01)
        u_n = min(1.0, u + 0.01)
        xp, _, zbp, _, _ = spoon_profile(u_p)
        xn, _, zbn, _, _ = spoon_profile(u_n)
        tang_x = Vector((xn - xp, 0.0, zbn - zbp)).normalized()
        up_n = Vector((-tang_x.z, 0.0, tang_x.x)).normalized()

        row_out = []
        row_in = []
        for iv in range(n_v):
            v = (iv / (n_v - 1)) * 2.0 - 1.0  # -1..+1
            y = v * half_w
            # Cross-section bowl curve: flat-ish bottom in center, rising smoothly to rim at |v|=1
            wall_rise = depth * (abs(v) ** 2.2)
            # Outer surface
            p_out = Vector((x, y, z_bot + wall_rise))
            # Inner surface offset along up_n + inward toward center slightly near rim
            inward_y = -0.0014 * v * (abs(v) ** 1.5) if half_w > 0.006 else 0.0
            p_in = p_out + up_n * thick + Vector((0.0, inward_y, 0.0))

            row_out.append(bm.verts.new(p_out))
            row_in.append(bm.verts.new(p_in))

        out_grid.append(row_out)
        in_grid.append(row_in)

    # Outer (bottom/back) faces and Inner (top/well) faces
    for iu in range(n_u - 1):
        for iv in range(n_v - 1):
            # Outer bottom face (normal pointing down)
            f_out = bm.faces.new((
                out_grid[iu][iv],
                out_grid[iu][iv + 1],
                out_grid[iu + 1][iv + 1],
                out_grid[iu + 1][iv],
            ))
            f_out.material_index = 0

            # Inner top face (normal pointing up)
            f_in = bm.faces.new((
                in_grid[iu][iv],
                in_grid[iu + 1][iv],
                in_grid[iu + 1][iv + 1],
                in_grid[iu][iv + 1],
            ))
            f_in.material_index = 0

    # Stitch rim edges around entire spoon perimeter (delicate kiln iron-brown rim!)
    for iu in range(n_u - 1):
        f_l = bm.faces.new((out_grid[iu][0], out_grid[iu + 1][0], in_grid[iu + 1][0], in_grid[iu][0]))
        f_l.material_index = 1
        f_r = bm.faces.new((out_grid[iu][-1], in_grid[iu][-1], in_grid[iu + 1][-1], out_grid[iu + 1][-1]))
        f_r.material_index = 1

    # Stitch front tip (iu=0) and tail tip (iu=n_u-1)
    for iv in range(n_v - 1):
        f_f = bm.faces.new((out_grid[0][iv], in_grid[0][iv], in_grid[0][iv + 1], out_grid[0][iv + 1]))
        f_f.material_index = 1
        f_b = bm.faces.new((out_grid[-1][iv], out_grid[-1][iv + 1], in_grid[-1][iv + 1], in_grid[-1][iv]))
        f_b.material_index = 1

    # Pose spoon gently diagonally across the dish (bowl nestled in dish well, handle over rim)
    rot_m = Euler((0.0, math.radians(-2.5), math.radians(-18.0))).to_matrix().to_4x4()
    trans_m = Matrix.Translation((-0.004, 0.002, 0.0005))
    bmesh.ops.transform(bm, matrix=trans_m @ rot_m, verts=bm.verts)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    set_smooth_shading(obj)
    return obj


def normalize_prop_transform(objs, target_max_dim=0.19):
    """Scale uniformly so longest dimension == target_max_dim, center X/Y, base at Z=0."""
    bpy.context.view_layer.update()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))

    for obj in objs:
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    dims = max_co - min_co
    longest = max(dims.x, dims.y, dims.z)
    scale = target_max_dim / longest

    center_x = 0.5 * (min_co.x + max_co.x)
    center_y = 0.5 * (min_co.y + max_co.y)

    for obj in objs:
        for v in obj.data.vertices:
            v.co.x = (v.co.x - center_x) * scale
            v.co.y = (v.co.y - center_y) * scale
            v.co.z = (v.co.z - min_co.z) * scale
        obj.data.update()

    bpy.context.view_layer.update()


def count_triangles(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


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
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def render_preview(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in objs:
        for v in obj.data.vertices:
            min_co.x = min(min_co.x, v.co.x)
            min_co.y = min(min_co.y, v.co.y)
            min_co.z = min(min_co.z, v.co.z)
            max_co.x = max(max_co.x, v.co.x)
            max_co.y = max(max_co.y, v.co.y)
            max_co.z = max(max_co.z, v.co.z)

    center = 0.5 * (min_co + max_co)

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("Preview_Table")
    floor_mat.use_nodes = True
    bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.085, 0.048, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(floor_mat)

    key_data = bpy.data.lights.new(name="KeyLight", type="AREA")
    key_data.energy = 4.4
    key_data.size = 0.35
    key_data.color = (1.0, 0.79, 0.56)
    key_obj = bpy.data.objects.new(name="KeyLight", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.28, -0.26, 0.36)
    key_obj.rotation_euler = (center - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new(name="FillLight", type="AREA")
    fill_data.energy = 1.5
    fill_data.size = 0.50
    fill_data.color = (1.0, 0.90, 0.78)
    fill_obj = bpy.data.objects.new(name="FillLight", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.30, -0.20, 0.24)
    fill_obj.rotation_euler = (center - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new(name="RimLight", type="AREA")
    rim_data.energy = 2.4
    rim_data.size = 0.28
    rim_data.color = (1.0, 0.84, 0.64)
    rim_obj = bpy.data.objects.new(name="RimLight", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.08, 0.32, 0.26)
    rim_obj.rotation_euler = (center - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.10, 0.07, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.18, -0.22, 0.19)
    cam_obj.rotation_euler = (center - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath):
    if not os.path.exists(filepath):
        raise RuntimeError(f"GLB file missing: {filepath}")
    size = os.path.getsize(filepath)
    if size < 1024:
        raise RuntimeError(f"GLB file unexpectedly small ({size} bytes): {filepath}")
    with open(filepath, "rb") as f:
        header = f.read(12)
    magic, version, total_len = struct.unpack("<4sII", header)
    if magic != b"glTF" or version != 2 or total_len != size:
        raise RuntimeError(f"Invalid GLB header: magic={magic}, version={version}, len={total_len} vs size={size}")
    return size


def main():
    clear_scene()
    mat_celadon = make_material_celadon()
    mat_rim = make_material_iron_rim()
    mat_biscuit = make_material_biscuit()

    dish = build_small_dish(mat_celadon, mat_rim, mat_biscuit)
    spoon = build_chinese_soup_spoon(mat_celadon, mat_rim)

    prop_objs = [dish, spoon]
    normalize_prop_transform(prop_objs, target_max_dim=0.19)

    tri_count = count_triangles(prop_objs)
    print(f"[porcelain_soup_spoon_3d] Triangle count: {tri_count}")
    if not (1500 <= tri_count <= 10000):
        raise RuntimeError(f"Triangle count {tri_count} outside budget [1500, 10000]")

    export_glb(prop_objs, GLB_PATH)
    glb_size = verify_glb(GLB_PATH)
    print(f"[porcelain_soup_spoon_3d] Exported GLB: {GLB_PATH} ({glb_size} bytes)")

    render_preview(prop_objs, PREVIEW_PATH)
    print(f"[porcelain_soup_spoon_3d] Rendered preview: {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
