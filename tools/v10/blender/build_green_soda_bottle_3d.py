"""Build Wave 4 Prop: green_soda_bottle_3d.glb

Classic Chinese thick emerald-tinted glass soda bottle with embossed shoulder
rings, sparkling soda liquid & bubbles inside, blank warm vintage striped
paper label (zero text), condensation beads, and 21-flute crimped metal crown cap.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/green_soda_bottle_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/green_soda_bottle_3d_preview.png

Run with:
  blender --background --python /home/dianrobot/pkson/tools/v10/blender/build_green_soda_bottle_3d.py
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/green_soda_bottle_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/green_soda_bottle_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs():
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def set_smooth_shading(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def make_materials():
    mats = {}

    # 1. Thick Emerald-Tinted Glass
    mat_glass = bpy.data.materials.new("Mat_EmeraldGlass")
    mat_glass.use_nodes = True
    mat_glass.blend_method = "BLEND" if hasattr(mat_glass, "blend_method") else "OPAQUE"
    nt = mat_glass.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.055, 0.30, 0.145, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.09
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Specular IOR Level"].default_value = 0.78
    bsdf.inputs["Alpha"].default_value = 0.44
    bsdf.inputs["Coat Weight"].default_value = 0.55
    bsdf.inputs["Coat Roughness"].default_value = 0.06
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["glass"] = mat_glass

    # 2. Inner Soda Liquid (warm pale citrus-amber soda tint seen through emerald glass)
    mat_liquid = bpy.data.materials.new("Mat_SodaLiquid")
    mat_liquid.use_nodes = True
    mat_liquid.blend_method = "BLEND" if hasattr(mat_liquid, "blend_method") else "OPAQUE"
    nt = mat_liquid.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.42, 0.20, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.06
    bsdf.inputs["IOR"].default_value = 1.333
    bsdf.inputs["Alpha"].default_value = 0.62
    bsdf.inputs["Coat Weight"].default_value = 0.25
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["liquid"] = mat_liquid

    # 3. Effervescent Bubbles & Condensation Beads
    mat_bubble = bpy.data.materials.new("Mat_Bubble")
    mat_bubble.use_nodes = True
    mat_bubble.blend_method = "BLEND" if hasattr(mat_bubble, "blend_method") else "OPAQUE"
    nt = mat_bubble.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.86, 0.96, 0.90, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.03
    bsdf.inputs["Alpha"].default_value = 0.58
    bsdf.inputs["Specular IOR Level"].default_value = 0.90
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["bubble"] = mat_bubble

    # 4. Crimped Metal Crown Cap (warm aged brushed brass-tin)
    mat_cap_metal = bpy.data.materials.new("Mat_CrownCapMetal")
    mat_cap_metal.use_nodes = True
    nt = mat_cap_metal.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.76, 0.68, 0.48, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.88
    bsdf.inputs["Roughness"].default_value = 0.28
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["cap_metal"] = mat_cap_metal

    # 5. Painted Cap Top (cozy vintage terracotta-red enamel)
    mat_cap_top = bpy.data.materials.new("Mat_CrownCapTop")
    mat_cap_top.use_nodes = True
    nt = mat_cap_top.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.56, 0.19, 0.12, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = 0.34
    bsdf.inputs["Coat Weight"].default_value = 0.25
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["cap_top"] = mat_cap_top

    # 6. Blank Cream Paper Label (zero text)
    mat_label_cream = bpy.data.materials.new("Mat_LabelCream")
    mat_label_cream.use_nodes = True
    nt = mat_label_cream.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.86, 0.81, 0.70, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["label_cream"] = mat_label_cream

    # 7. Label Accent Stripe (warm vintage terracotta)
    mat_label_stripe = bpy.data.materials.new("Mat_LabelStripe")
    mat_label_stripe.use_nodes = True
    nt = mat_label_stripe.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.64, 0.25, 0.14, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.74
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["label_stripe"] = mat_label_stripe

    return mats


def create_bottle_body(mat_glass):
    """Create classic thick emerald soda bottle with recessed punt, subtle ribs & crown finish."""
    bm = bmesh.new()
    n_theta = 36

    # (z, radius, has_ribs) profile from recessed punt up to crown lip
    profile = [
        (0.0085, 0.0001, False),  # punt apex
        (0.0080, 0.0110, False),
        (0.0045, 0.0195, False),
        (0.0000, 0.0238, False),  # contact foot ring
        (0.0000, 0.0265, False),
        (0.0035, 0.0285, False),
        (0.0110, 0.0294, False),  # heavy glass heel
        (0.0160, 0.0290, True),   # lower ribbed band start
        (0.0260, 0.0288, True),
        (0.0360, 0.0286, False),  # label recess start
        (0.0560, 0.0285, False),
        (0.0780, 0.0285, False),
        (0.0980, 0.0286, False),  # label recess end
        (0.1040, 0.0291, True),   # upper ribbed shoulder band
        (0.1140, 0.0289, True),
        (0.1240, 0.0276, True),
        (0.1350, 0.0246, False),  # curved shoulder taper
        (0.1460, 0.0205, False),
        (0.1580, 0.0164, False),
        (0.1720, 0.0136, False),  # slender neck
        (0.1860, 0.0124, False),
        (0.1970, 0.0121, False),
        (0.2015, 0.0134, False),  # neck collar bead
        (0.2045, 0.0123, False),
        (0.2085, 0.0134, False),  # crown finish lip
        (0.2120, 0.0126, False),
        (0.2120, 0.0092, False),  # inner lip rim
        (0.2060, 0.0090, False),
    ]

    rings = []
    for z, r, has_ribs in profile:
        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            rr = r
            if has_ribs:
                rr += 0.00055 * math.cos(18 * theta)
            ring.append(bm.verts.new((rr * math.cos(theta), rr * math.sin(theta), z)))
        rings.append(ring)

    for iz in range(len(rings) - 1):
        r0 = rings[iz]
        r1 = rings[iz + 1]
        for it in range(n_theta):
            it_next = (it + 1) % n_theta
            bm.faces.new((r0[it], r0[it_next], r1[it_next], r1[it]))

    # Close inner neck plug gently below cap
    top_center = bm.verts.new((0.0, 0.0, 0.205))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((rings[-1][it], rings[-1][it_next], top_center))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("EmeraldBottleMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("EmeraldBottle", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_glass)
    set_smooth_shading(obj)
    return obj


def create_soda_liquid_and_bubbles(mat_liquid, mat_bubble):
    """Create inner sparkling soda volume and tiny rising carbonation bubbles."""
    objs = []
    bm = bmesh.new()
    n_theta = 28

    liq_profile = [
        (0.0125, 0.0235),
        (0.0180, 0.0252),
        (0.0550, 0.0252),
        (0.0980, 0.0252),
        (0.1180, 0.0246),
        (0.1340, 0.0212),
        (0.1480, 0.0168),
        (0.1620, 0.0126),
        (0.1660, 0.0116),  # liquid meniscus edge
        (0.1648, 0.0085),  # slight concave meniscus
    ]

    rings = []
    for z, r in liq_profile:
        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            ring.append(bm.verts.new((r * math.cos(theta), r * math.sin(theta), z)))
        rings.append(ring)

    for iz in range(len(rings) - 1):
        r0 = rings[iz]
        r1 = rings[iz + 1]
        for it in range(n_theta):
            it_next = (it + 1) % n_theta
            bm.faces.new((r0[it], r0[it_next], r1[it_next], r1[it]))

    bot_c = bm.verts.new((0.0, 0.0, 0.0125))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((bot_c, rings[0][it_next], rings[0][it]))

    top_c = bm.verts.new((0.0, 0.0, 0.1642))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((rings[-1][it], rings[-1][it_next], top_c))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SodaLiquidMesh")
    bm.to_mesh(mesh)
    bm.free()

    liq_obj = bpy.data.objects.new("SodaLiquid", mesh)
    bpy.context.collection.objects.link(liq_obj)
    liq_obj.data.materials.append(mat_liquid)
    set_smooth_shading(liq_obj)
    objs.append(liq_obj)

    # Subtle condensation beads on outer shoulder/neck & a few internal bubbles
    beads = [
        ((0.0255, -0.0128, 0.118), 0.0014),
        ((0.0142, -0.0242, 0.125), 0.0011),
        ((-0.0165, -0.0218, 0.128), 0.0015),
        ((0.0055, -0.0205, 0.145), 0.0012),
        ((-0.0105, -0.0162, 0.152), 0.0010),
        ((0.0112, -0.0085, 0.174), 0.0011),
        ((-0.0068, -0.0115, 0.180), 0.0009),
        ((0.0272, -0.0095, 0.024), 0.0013),
        ((-0.0195, -0.0212, 0.022), 0.0012),
    ]
    for idx, (loc, rad) in enumerate(beads):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=rad, location=loc)
        b = bpy.context.active_object
        b.name = f"CondensationBead_{idx}"
        b.data.materials.append(mat_bubble)
        set_smooth_shading(b)
        objs.append(b)

    return objs


def create_paper_label(mat_cream, mat_stripe):
    """Create blank vintage striped paper wrap label (zero text) around the bottle waist."""
    bm = bmesh.new()
    n_theta = 36
    r = 0.02895
    # Z bands: bottom terracotta stripe, wide cream middle, top terracotta stripe
    z_bands = [
        (0.042, 0.047, 1),
        (0.047, 0.087, 0),
        (0.087, 0.092, 1),
    ]
    # Wrap 94% around circumference with a slight seam gap at the back (+Y)
    gap = 0.14
    for z0, z1, mat_idx in z_bands:
        ring0 = []
        ring1 = []
        for it in range(n_theta):
            theta = (math.pi * 0.5 + gap) + (2.0 * math.pi - 2.0 * gap) * (it / (n_theta - 1))
            ring0.append(bm.verts.new((r * math.cos(theta), r * math.sin(theta), z0)))
            ring1.append(bm.verts.new((r * math.cos(theta), r * math.sin(theta), z1)))
        for it in range(n_theta - 1):
            f = bm.faces.new((ring0[it], ring0[it + 1], ring1[it + 1], ring1[it]))
            f.material_index = mat_idx

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("PaperLabelMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PaperLabel", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_cream)
    obj.data.materials.append(mat_stripe)
    solid = obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.00035
    solid.offset = 1.0
    set_smooth_shading(obj)
    return obj


def create_crimped_crown_cap(mat_metal, mat_top):
    """Create an authentic 21-flute crimped metal crown bottle cap at z ~ 0.207..0.216."""
    bm = bmesh.new()
    flutes = 21
    n_theta = flutes * 4  # 84 verts around for crisp smooth crimp waves

    # (z, base_r, crimp_amp, mat_idx)
    cap_profile = [
        (0.2068, 0.0144, 0.00105, 0),  # flared crimped skirt bottom
        (0.2085, 0.0140, 0.00095, 0),
        (0.2108, 0.0136, 0.00060, 0),
        (0.2130, 0.0132, 0.00020, 0),  # shoulder of cap
        (0.2146, 0.0124, 0.00000, 1),  # painted top edge
        (0.2153, 0.0110, 0.00000, 1),  # slightly domed top
    ]

    rings = []
    for z, r_base, amp, mat_idx in cap_profile:
        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            r = r_base + amp * math.cos(flutes * theta)
            ring.append(bm.verts.new((r * math.cos(theta), r * math.sin(theta), z)))
        rings.append((ring, mat_idx))

    for iz in range(len(rings) - 1):
        r0, m0 = rings[iz]
        r1, m1 = rings[iz + 1]
        for it in range(n_theta):
            it_next = (it + 1) % n_theta
            f = bm.faces.new((r0[it], r0[it_next], r1[it_next], r1[it]))
            f.material_index = m1

    # Close painted top center
    top_c = bm.verts.new((0.0, 0.0, 0.2156))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        f = bm.faces.new((rings[-1][0][it], rings[-1][0][it_next], top_c))
        f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("CrownCapMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CrownCap", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_top)
    solid = obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.00045
    solid.offset = -1.0
    set_smooth_shading(obj)
    return obj


def normalize_prop_objects(prop_objs):
    """Center prop in X/Y and rest minimum Z at Z=0.0 (which maps to Y=0 in glTF)."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_x = min_y = min_z = float("inf")
    max_x = max_y = max_z = float("-inf")

    for obj in prop_objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            co = eval_obj.matrix_world @ v.co
            min_x = min(min_x, co.x)
            min_y = min(min_y, co.y)
            min_z = min(min_z, co.z)
            max_x = max(max_x, co.x)
            max_y = max(max_y, co.y)
            max_z = max(max_z, co.z)
        eval_obj.to_mesh_clear()

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    shift = Vector((-cx, -cy, -min_z))

    for obj in prop_objs:
        obj.location += shift

    bpy.context.view_layer.update()
    return Vector((max_x - min_x, max_y - min_y, max_z - min_z))


def count_triangles(prop_objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in prop_objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


def export_glb(prop_objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in prop_objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
    )


def setup_preview_studio_and_render(dims):
    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "StudioFloor"
    mat_floor = bpy.data.materials.new("Mat_StudioFloor")
    mat_floor.use_nodes = True
    bsdf = mat_floor.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.21, 0.165, 0.125, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.86
    floor.data.materials.append(mat_floor)

    world = bpy.data.worlds.new("StudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.35

    key_data = bpy.data.lights.new("KeyLight", type="AREA")
    key_data.energy = 3.2
    key_data.color = (1.0, 0.78, 0.56)
    key_data.size = 0.45
    key_obj = bpy.data.objects.new("KeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.26, -0.34, 0.36)
    key_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.5)) - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 1.0
    fill_data.color = (0.88, 0.84, 0.78)
    fill_data.size = 0.6
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.34, -0.22, 0.25)
    fill_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.5)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Warm backlight rim to make emerald glass glow gently
    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 2.8
    rim_data.color = (0.98, 0.88, 0.72)
    rim_data.size = 0.35
    rim_obj = bpy.data.objects.new("RimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.10, 0.35, 0.22)
    rim_obj.rotation_euler = (Vector((0.0, 0.0, dims.z * 0.5)) - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 54.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.14, -0.34, 0.20)
    target = Vector((0.0, 0.0, dims.z * 0.48))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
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
    scene.render.filepath = PREVIEW_PATH

    bpy.ops.render.render(write_still=True)


def verify_glb_header(path):
    with open(path, "rb") as f:
        header = f.read(12)
        magic, version, length = struct.unpack("<4sII", header)
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        json_bytes = f.read(chunk_len)
        gltf = json.loads(json_bytes.decode("utf-8"))
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return {
        "file_size": os.path.getsize(path),
        "meshes": len(gltf.get("meshes", [])),
        "materials": len(gltf.get("materials", [])),
    }


def main():
    clear_scene()
    ensure_dirs()
    mats = make_materials()

    prop_objs = []
    prop_objs.append(create_bottle_body(mats["glass"]))
    prop_objs.extend(create_soda_liquid_and_bubbles(mats["liquid"], mats["bubble"]))
    prop_objs.append(create_paper_label(mats["label_cream"], mats["label_stripe"]))
    prop_objs.append(create_crimped_crown_cap(mats["cap_metal"], mats["cap_top"]))

    dims = normalize_prop_objects(prop_objs)
    tris = count_triangles(prop_objs)

    export_glb(prop_objs)
    glb_info = verify_glb_header(GLB_PATH)
    setup_preview_studio_and_render(dims)

    print(
        f"PROP_REPORT: path={GLB_PATH} size={glb_info['file_size']} "
        f"tris={tris} dims=({dims.x:.4f}, {dims.y:.4f}, {dims.z:.4f}) "
        f"meshes={glb_info['meshes']} materials={glb_info['materials']}"
    )


if __name__ == "__main__":
    main()
