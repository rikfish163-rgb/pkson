"""Builder for Wave 2B Prop: steamed_bun_plate_3d.

Small speckled saucer holding a warm split sweet steamed bun (甜馒头)
on folded wax paper.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/steamed_bun_plate_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/steamed_bun_plate_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/steamed_bun_plate_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/steamed_bun_plate_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hash_3d(x, y, z):
    n = math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453123
    return n - math.floor(n)


def make_pbr_material(name, srgb_color, roughness=0.75, coat=0.0, sheen=0.0, use_vcol=True):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (400, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (100, 0)
    lin = tuple(srgb_to_linear(x) for x in srgb_color) + (1.0,)
    bsdf.inputs["Base Color"].default_value = lin
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.18
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.35

    if use_vcol:
        vcol = nodes.new("ShaderNodeVertexColor")
        vcol.layer_name = "Col"
        vcol.location = (-320, 120)

        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["A"].default_value = lin
        mix.location = (-120, 120)

        links.new(vcol.outputs["Color"], mix.inputs["B"])
        links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])

    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def set_smooth_and_normals(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.select_set(False)


def apply_vertex_color(mesh, color_fn):
    if "Col" not in mesh.color_attributes:
        mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    col_layer = mesh.color_attributes["Col"]
    verts = mesh.vertices
    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            v = verts[mesh.loops[loop_idx].vertex_index]
            c = color_fn(v.co, v.normal)
            col_layer.data[loop_idx].color = (c[0], c[1], c[2], 1.0)


def build_speckled_saucer(mat_saucer):
    """Builds a small hand-thrown speckled ceramic saucer with foot ring."""
    bm = bmesh.new()

    # Cross-section profile (r, z) from inner center -> rim -> outer underside -> foot ring -> center
    profile = [
        (0.000, 0.0075),
        (0.025, 0.0075),
        (0.048, 0.0085),
        (0.068, 0.0125),
        (0.084, 0.0185),
        (0.091, 0.0220),
        (0.0925, 0.0215),
        (0.0915, 0.0185),
        (0.080, 0.0125),
        (0.062, 0.0065),
        (0.048, 0.0020),
        (0.045, 0.0000),  # foot ring bottom
        (0.041, 0.0000),
        (0.039, 0.0025),
        (0.020, 0.0032),
        (0.000, 0.0032),
    ]

    n_u = 64
    rings = []
    for ip, (r_base, z_base) in enumerate(profile):
        if r_base < 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z_base))])
            continue
        ring = []
        for iu in range(n_u):
            theta = (iu / n_u) * 2.0 * math.pi
            # Subtle hand-thrown organic wobble on rim
            wobble = 1.0 + 0.008 * math.sin(3.0 * theta + 0.4) + 0.004 * math.cos(5.0 * theta)
            r = r_base * (wobble if r_base > 0.055 else 1.0)
            z = z_base + (0.0005 * math.sin(2.0 * theta + 0.7) if z_base > 0.015 else 0.0)
            ring.append(bm.verts.new((r * math.cos(theta), r * math.sin(theta), z)))
        rings.append(ring)

    # Connect rings
    for ip in range(len(profile) - 1):
        r0 = rings[ip]
        r1 = rings[ip + 1]
        if len(r0) == 1:
            v_c = r0[0]
            for iu in range(n_u):
                iun = (iu + 1) % n_u
                bm.faces.new((v_c, r1[iun], r1[iu]))
        elif len(r1) == 1:
            v_c = r1[0]
            for iu in range(n_u):
                iun = (iu + 1) % n_u
                bm.faces.new((r0[iu], r0[iun], v_c))
        else:
            for iu in range(n_u):
                iun = (iu + 1) % n_u
                bm.faces.new((r0[iu], r0[iun], r1[iun], r1[iu]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SteamedBun_Saucer")
    bm.to_mesh(mesh)
    bm.free()

    def saucer_col(co, n):
        # Subtle stoneware speckles + warm toasted rim accent
        r = math.hypot(co.x, co.y)
        speck = hash_3d(round(co.x * 160.0), round(co.y * 160.0), round(co.z * 160.0))
        if speck > 0.78:
            return (0.48, 0.40, 0.34)
        rim_t = max(0.0, (r - 0.080) / 0.013)
        # Warm toasted stoneware rim glaze
        base = 1.0 - 0.16 * rim_t
        return (base, base * 0.96, base * 0.90)

    apply_vertex_color(mesh, saucer_col)
    obj = bpy.data.objects.new("SteamedBun_Saucer", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_saucer)
    set_smooth_and_normals(obj)
    return obj


def build_wax_paper(mat_paper):
    """Builds a folded parchment/wax paper sheet resting inside the saucer."""
    bm = bmesh.new()
    n = 16
    half = 0.064
    thick = 0.0007

    # Top and bottom surfaces for clean thickness
    top_grid = []
    bot_grid = []
    rot = Matrix.Rotation(math.radians(22.0), 3, "Z")

    for iy in range(n):
        vy = (iy / (n - 1) - 0.5) * 2.0 * half
        row_t = []
        row_b = []
        for ix in range(n):
            vx = (ix / (n - 1) - 0.5) * 2.0 * half
            r = math.hypot(vx, vy)
            # Dish curvature + soft diagonal fold + lifted corners
            dish_z = 0.0082 + 0.0055 * min(1.0, (r / 0.072) ** 2.2)
            corner_lift = 0.0045 * max(0.0, (abs(vx) + abs(vy)) / (2.0 * half) - 0.55) ** 1.4
            fold_crease = 0.0012 * abs(vx - vy * 0.6) / half
            crinkle = 0.0007 * math.sin(vx * 75.0 + vy * 55.0)
            z = dish_z + corner_lift + fold_crease + crinkle

            p_top = rot @ Vector((vx, vy, z + thick * 0.5))
            p_bot = rot @ Vector((vx, vy, z - thick * 0.5))
            row_t.append(bm.verts.new(p_top))
            row_b.append(bm.verts.new(p_bot))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for iy in range(n - 1):
        for ix in range(n - 1):
            bm.faces.new((top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]))
            bm.faces.new((bot_grid[iy][ix], bot_grid[iy + 1][ix], bot_grid[iy + 1][ix + 1], bot_grid[iy][ix + 1]))

    # Stitch outer rim
    for ix in range(n - 1):
        bm.faces.new((top_grid[0][ix + 1], top_grid[0][ix], bot_grid[0][ix], bot_grid[0][ix + 1]))
        bm.faces.new((top_grid[-1][ix], top_grid[-1][ix + 1], bot_grid[-1][ix + 1], bot_grid[-1][ix]))
    for iy in range(n - 1):
        bm.faces.new((top_grid[iy][0], top_grid[iy + 1][0], bot_grid[iy + 1][0], bot_grid[iy][0]))
        bm.faces.new((top_grid[iy + 1][-1], top_grid[iy][-1], bot_grid[iy][-1], bot_grid[iy + 1][-1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SteamedBun_WaxPaper")
    bm.to_mesh(mesh)
    bm.free()

    def paper_col(co, n):
        r = math.hypot(co.x, co.y)
        ao = 0.90 + 0.10 * min(1.0, r / 0.045)
        return (ao, ao * 0.99, ao * 0.97)

    apply_vertex_color(mesh, paper_col)
    obj = bpy.data.objects.new("SteamedBun_WaxPaper", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_paper)
    set_smooth_and_normals(obj)
    return obj


def build_bun_half(name, side_sign, tilt_deg, offset_vec, mat_skin, mat_crumb):
    """Builds one half of a softly torn sweet steamed bun (甜馒头) with outer skin & torn inner crumb."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=20, radius=0.045)

    skin_faces = []
    crumb_faces = []

    for v in bm.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # Squash bottom flat, dome top into a plump mantou shape
        y *= 0.84
        if z < 0.0:
            z *= 0.28
        else:
            z *= 1.12

        # Split along x = 0 plane: push vertices on the cut side to x = 0 with organic tear texture
        is_cut = (x * side_sign) < 0.002
        if is_cut:
            tear_noise = (
                0.0024 * math.sin(y * 140.0 + z * 110.0)
                + 0.0014 * math.cos(y * 230.0 - z * 190.0)
            )
            x = side_sign * tear_noise
        else:
            # Plump outer cheek
            x *= 1.06

        # Shift so bottom sits at z = 0
        v.co = Vector((x, y, z + 0.0125))

    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        cx = f.calc_center_median().x
        # Faces near the split plane get the airy crumb material
        if (cx * side_sign) < 0.0038:
            f.material_index = 1
            crumb_faces.append(f)
        else:
            f.material_index = 0
            skin_faces.append(f)

    # Apply tilt and placement onto the wax paper
    rot = Matrix.Rotation(math.radians(tilt_deg), 3, "Y") @ Matrix.Rotation(math.radians(side_sign * 6.0), 3, "Z")
    for v in bm.verts:
        v.co = (rot @ v.co) + offset_vec

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    def bun_col(co, n):
        # Subtle warm golden-cream base & soft AO near the wax paper contact
        z_ao = 0.89 + 0.11 * min(1.0, max(0.0, (co.z - 0.009) / 0.020))
        return (z_ao, z_ao * 0.99, z_ao * 0.96)

    apply_vertex_color(mesh, bun_col)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_skin)
    obj.data.materials.append(mat_crumb)
    set_smooth_and_normals(obj)
    return obj


def build_crumbs(mat_crumb):
    """Adds 4 tiny soft steamed-bun crumbs resting on the wax paper."""
    bm = bmesh.new()
    crumb_specs = [
        (Vector((0.004, -0.024, 0.0105)), 0.0022),
        (Vector((-0.006, -0.018, 0.0103)), 0.0016),
        (Vector((0.010, 0.022, 0.0104)), 0.0018),
        (Vector((-0.002, 0.005, 0.0102)), 0.0014),
    ]
    for pos, rad in crumb_specs:
        ret = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rad)
        for v in ret["verts"]:
            v.co.z *= 0.65
            v.co += pos

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SteamedBun_Crumbs")
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_color(mesh, lambda co, n: (0.96, 0.95, 0.92))
    obj = bpy.data.objects.new("SteamedBun_Crumbs", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_crumb)
    set_smooth_and_normals(obj)
    return obj


def normalize_and_verify(objects):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_x = min_y = min_z = 1e9
    max_x = max_y = max_z = -1e9
    total_tris = 0

    for obj in objects:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        for v in mesh.vertices:
            wco = obj.matrix_world @ v.co
            min_x = min(min_x, wco.x)
            min_y = min(min_y, wco.y)
            min_z = min(min_z, wco.z)
            max_x = max(max_x, wco.x)
            max_y = max(max_y, wco.y)
            max_z = max(max_z, wco.z)
        eval_obj.to_mesh_clear()

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    for obj in objects:
        obj.location.x -= cx
        obj.location.y -= cy
        obj.location.z -= min_z

    dims = (max_x - min_x, max_y - min_y, max_z - min_z)
    print(f"[steamed_bun_plate_3d] Bounds (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"[steamed_bun_plate_3d] Total triangles: {total_tris}")
    return dims, total_tris


def export_glb(filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_attributes=True,
    )
    print(f"[steamed_bun_plate_3d] Exported GLB -> {filepath}")


def verify_glb_header(filepath):
    with open(filepath, "rb") as f:
        data = f.read(12)
    magic, version, length = struct.unpack("<4sII", data)
    file_size = os.path.getsize(filepath)
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == file_size, f"GLB length mismatch: {length} vs {file_size}"
    print(f"[steamed_bun_plate_3d] Verified GLB v{version}, size={file_size} bytes")
    return file_size


def render_preview(filepath, dims):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.45, depth=0.01, location=(0.0, 0.0, -0.005))
    table = bpy.context.active_object
    mat_table = make_pbr_material("Preview_Table", (0.34, 0.25, 0.19), roughness=0.72, use_vcol=False)
    table.data.materials.append(mat_table)

    def add_area_light(name, loc, target, energy, size, rgb):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = rgb
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        return lobj

    center = (0.0, 0.0, dims[2] * 0.42)
    add_area_light("Key_2700K", (0.36, -0.38, 0.42), center, energy=16.0, size=0.40, rgb=(1.0, 0.80, 0.58))
    add_area_light("Fill_Warm", (-0.42, -0.20, 0.26), center, energy=6.0, size=0.55, rgb=(1.0, 0.88, 0.74))
    add_area_light("Rim_Light", (-0.12, 0.44, 0.36), center, energy=9.0, size=0.30, rgb=(1.0, 0.86, 0.70))

    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.068, 0.055, 1.0)
        bg.inputs["Strength"].default_value = 0.8

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_pos = Vector((0.20, -0.26, 0.19))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (Vector(center) - cam_pos).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"

    bpy.ops.render.render(write_still=True)
    print(f"[steamed_bun_plate_3d] Rendered preview -> {filepath}")


def main():
    clear_scene()

    mat_saucer = make_pbr_material("SpeckledStoneware", (0.83, 0.79, 0.71), roughness=0.28, coat=0.32, use_vcol=True)
    mat_paper = make_pbr_material("FoldedWaxPaper", (0.92, 0.88, 0.78), roughness=0.58, use_vcol=True)
    mat_skin = make_pbr_material("MantouSkin", (0.96, 0.92, 0.84), roughness=0.74, sheen=0.18, use_vcol=True)
    mat_crumb = make_pbr_material("MantouCrumb", (0.98, 0.96, 0.91), roughness=0.88, sheen=0.25, use_vcol=True)

    objects = []
    objects.append(build_speckled_saucer(mat_saucer))
    objects.append(build_wax_paper(mat_paper))
    objects.append(build_bun_half("SteamedBun_LeftHalf", -1.0, 20.0, Vector((-0.017, 0.004, 0.011)), mat_skin, mat_crumb))
    objects.append(build_bun_half("SteamedBun_RightHalf", 1.0, -22.0, Vector((0.018, -0.003, 0.011)), mat_skin, mat_crumb))
    objects.append(build_crumbs(mat_crumb))

    dims, total_tris = normalize_and_verify(objects)
    export_glb(GLB_PATH)
    verify_glb_header(GLB_PATH)
    render_preview(PREVIEW_PATH, dims)


if __name__ == "__main__":
    main()
