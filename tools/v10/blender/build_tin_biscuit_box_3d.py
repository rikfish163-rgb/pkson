"""Builder for Wave 5 Prop: tin_biscuit_box_3d.

Vintage embossed warm cream-and-terracotta round tin biscuit box (zero text).

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/tin_biscuit_box_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/tin_biscuit_box_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/tin_biscuit_box_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/tin_biscuit_box_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def make_tin_material(name, srgb_color, metallic=0.22, roughness=0.34, coat=0.25, use_vcol=True):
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
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.22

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


def build_lathe_multi_mat(name, profile, n_u, materials, mat_idx_fn, color_fn):
    """Revolves (r, z) profile around Z with per-face material assignment."""
    bm = bmesh.new()
    rings = []
    for r_base, z_base in profile:
        if r_base < 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z_base))])
            continue
        ring = []
        for iu in range(n_u):
            theta = (iu / n_u) * 2.0 * math.pi
            ring.append(bm.verts.new((r_base * math.cos(theta), r_base * math.sin(theta), z_base)))
        rings.append(ring)

    for ip in range(len(profile) - 1):
        r0 = rings[ip]
        r1 = rings[ip + 1]
        z_mid = 0.5 * (profile[ip][1] + profile[ip + 1][1])
        r_mid = 0.5 * (profile[ip][0] + profile[ip + 1][0])
        m_idx = mat_idx_fn(r_mid, z_mid, ip)
        if len(r0) == 1:
            v_c = r0[0]
            for iu in range(n_u):
                iun = (iu + 1) % n_u
                f = bm.faces.new((v_c, r1[iun], r1[iu]))
                f.material_index = m_idx
        elif len(r1) == 1:
            v_c = r1[0]
            for iu in range(n_u):
                iun = (iu + 1) % n_u
                f = bm.faces.new((r0[iu], r0[iun], v_c))
                f.material_index = m_idx
        else:
            for iu in range(n_u):
                iun = (iu + 1) % n_u
                f = bm.faces.new((r0[iu], r0[iun], r1[iun], r1[iu]))
                f.material_index = m_idx

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_color(mesh, color_fn)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for m in materials:
        obj.data.materials.append(m)
    set_smooth_and_normals(obj)
    return obj


def build_tin_body(mat_cream, mat_terracotta, mat_gold, mat_tin_raw):
    """Cylindrical vintage painted tin body with rolled base seam & terracotta waist band."""
    profile = [
        (0.000, 0.0025),
        (0.086, 0.0025),
        (0.091, 0.0000),  # bottom resting seam
        (0.095, 0.0000),
        (0.0975, 0.0030),
        (0.0965, 0.0065),
        (0.0965, 0.0220),  # lower cream body
        (0.0970, 0.0240),  # subtle gold pinstripe bead
        (0.0965, 0.0260),
        (0.0965, 0.0440),  # terracotta waist band
        (0.0970, 0.0460),  # upper gold pinstripe bead
        (0.0965, 0.0480),
        (0.0965, 0.0620),  # upper cream body
        (0.0950, 0.0660),  # tapered inner neck under lid
        (0.0950, 0.0700),
        (0.000, 0.0700),
    ]

    def body_mat(r, z, ip):
        if ip <= 2:
            return 3  # raw tin underside
        if ip in (6, 7, 9, 10):
            return 2  # brass-gold pinstripe bead
        if ip == 8:
            return 1  # terracotta waist stripe
        return 0  # warm cream enamel

    def body_col(co, n):
        # Soft AO near bottom and under lid overhang
        ao_bot = 0.88 + 0.12 * min(1.0, co.z / 0.015)
        ao_top = 0.85 + 0.15 * min(1.0, max(0.0, (0.064 - co.z) / 0.014))
        v = ao_bot * ao_top
        return (v, v * 0.99, v * 0.97)

    return build_lathe_multi_mat("TinBox_Body", profile, 64, [mat_cream, mat_terracotta, mat_gold, mat_tin_raw], body_mat, body_col)


def build_tin_lid(mat_cream, mat_terracotta, mat_gold):
    """Fitted round slip-on lid with rolled curl, stepped rim, and embossed concentric rings."""
    profile = [
        (0.0960, 0.0585),
        (0.1005, 0.0585),  # rolled lower lip
        (0.1018, 0.0605),
        (0.1000, 0.0630),
        (0.1000, 0.0775),  # terracotta lid skirt
        (0.0985, 0.0805),
        (0.0940, 0.0815),  # outer shoulder
        (0.0890, 0.0815),
        (0.0865, 0.0835),  # raised gold embossed ring
        (0.0835, 0.0835),
        (0.0815, 0.0818),
        (0.0740, 0.0818),  # cream inner medallion
        (0.0715, 0.0832),  # inner embossed step
        (0.0690, 0.0832),
        (0.0670, 0.0820),
        (0.0250, 0.0825),  # subtle gently domed center
        (0.0000, 0.0830),
    ]

    def lid_mat(r, z, ip):
        if ip in (7, 8, 9, 11, 12, 13):
            return 2  # embossed brass-gold rings
        if ip <= 6:
            return 1  # warm terracotta lid skirt & shoulder
        return 0  # warm cream center medallion

    def lid_col(co, n):
        ao_lip = 0.88 + 0.12 * min(1.0, max(0.0, (co.z - 0.058) / 0.008))
        return (ao_lip, ao_lip * 0.99, ao_lip * 0.97)

    return build_lathe_multi_mat("TinBox_Lid", profile, 64, [mat_cream, mat_terracotta, mat_gold], lid_mat, lid_col)


def build_embossed_ornament(mat_gold, mat_terracotta):
    """Builds raised vintage embossed botanical/scallop medallion on the lid top (zero text)."""
    objs = []

    # 12 embossed gold scallop beads in a wreath ring + 8 inner petals around a central medallion
    bm = bmesh.new()
    for i in range(12):
        ang = (i / 12.0) * 2.0 * math.pi
        cx = 0.052 * math.cos(ang)
        cy = 0.052 * math.sin(ang)
        ret = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=1.0)
        rot = Matrix.Rotation(ang, 3, "Z")
        for v in ret["verts"]:
            p = Vector((v.co.x * 0.0042, v.co.y * 0.0085, v.co.z * 0.0018))
            v.co = (rot @ p) + Vector((cx, cy, 0.0825))

    # 8 inner embossed rosette petals
    for i in range(8):
        ang = (i / 8.0) * 2.0 * math.pi
        cx = 0.020 * math.cos(ang)
        cy = 0.020 * math.sin(ang)
        ret = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=1.0)
        rot = Matrix.Rotation(ang, 3, "Z")
        for v in ret["verts"]:
            p = Vector((v.co.x * 0.011, v.co.y * 0.0055, v.co.z * 0.0020))
            v.co = (rot @ p) + Vector((cx, cy, 0.0828))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("TinBox_EmbossedWreath")
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_color(mesh, lambda co, n: (0.98, 0.95, 0.90))
    obj = bpy.data.objects.new("TinBox_EmbossedWreath", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_gold)
    set_smooth_and_normals(obj)
    objs.append(obj)

    # Central raised terracotta-enamel button boss
    bm_c = bmesh.new()
    ret = bmesh.ops.create_uvsphere(bm_c, u_segments=20, v_segments=10, radius=1.0)
    for v in ret["verts"]:
        v.co = Vector((v.co.x * 0.0105, v.co.y * 0.0105, v.co.z * 0.0026 + 0.0830))
    bmesh.ops.recalc_face_normals(bm_c, faces=bm_c.faces)
    mesh_c = bpy.data.meshes.new("TinBox_CenterBoss")
    bm_c.to_mesh(mesh_c)
    bm_c.free()
    apply_vertex_color(mesh_c, lambda co, n: (0.96, 0.94, 0.92))
    obj_c = bpy.data.objects.new("TinBox_CenterBoss", mesh_c)
    bpy.context.collection.objects.link(obj_c)
    obj_c.data.materials.append(mat_terracotta)
    set_smooth_and_normals(obj_c)
    objs.append(obj_c)

    return objs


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
    print(f"[tin_biscuit_box_3d] Bounds (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"[tin_biscuit_box_3d] Total triangles: {total_tris}")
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
    print(f"[tin_biscuit_box_3d] Exported GLB -> {filepath}")


def verify_glb_header(filepath):
    with open(filepath, "rb") as f:
        data = f.read(12)
    magic, version, length = struct.unpack("<4sII", data)
    file_size = os.path.getsize(filepath)
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == file_size, f"GLB length mismatch: {length} vs {file_size}"
    print(f"[tin_biscuit_box_3d] Verified GLB v{version}, size={file_size} bytes")
    return file_size


def render_preview(filepath, dims):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.45, depth=0.01, location=(0.0, 0.0, -0.005))
    table = bpy.context.active_object
    mat_table = make_tin_material("Preview_Table", (0.34, 0.25, 0.19), metallic=0.0, roughness=0.72, coat=0.0, use_vcol=False)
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

    center = (0.0, 0.0, dims[2] * 0.48)
    add_area_light("Key_2700K", (0.38, -0.40, 0.44), center, energy=20.0, size=0.45, rgb=(1.0, 0.82, 0.62))
    add_area_light("Fill_Warm", (-0.42, -0.25, 0.28), center, energy=8.5, size=0.60, rgb=(1.0, 0.90, 0.78))
    add_area_light("Rim_Light", (-0.15, 0.45, 0.36), center, energy=12.0, size=0.35, rgb=(1.0, 0.88, 0.72))

    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.12, 0.10, 0.085, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_pos = Vector((0.22, -0.28, 0.22))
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
    print(f"[tin_biscuit_box_3d] Rendered preview -> {filepath}")


def main():
    clear_scene()

    mat_cream = make_tin_material("TinCreamEnamel", (0.91, 0.86, 0.76), metallic=0.18, roughness=0.34, coat=0.25, use_vcol=True)
    mat_terracotta = make_tin_material("TinTerracottaEnamel", (0.68, 0.31, 0.22), metallic=0.22, roughness=0.32, coat=0.28, use_vcol=True)
    mat_gold = make_tin_material("TinEmbossedGold", (0.84, 0.67, 0.35), metallic=0.88, roughness=0.26, coat=0.15, use_vcol=True)
    mat_tin_raw = make_tin_material("TinRawUnderside", (0.76, 0.75, 0.73), metallic=0.88, roughness=0.30, coat=0.05, use_vcol=True)

    objects = []
    objects.append(build_tin_body(mat_cream, mat_terracotta, mat_gold, mat_tin_raw))
    objects.append(build_tin_lid(mat_cream, mat_terracotta, mat_gold))
    objects.extend(build_embossed_ornament(mat_gold, mat_terracotta))

    dims, total_tris = normalize_and_verify(objects)
    export_glb(GLB_PATH)
    verify_glb_header(GLB_PATH)
    render_preview(PREVIEW_PATH, dims)


if __name__ == "__main__":
    main()
