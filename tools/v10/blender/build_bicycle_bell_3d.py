"""Builder for Wave 4 Prop: bicycle_bell_3d.

Brushed-brass & chrome vintage Chinese bicycle dome handlebar bell.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/bicycle_bell_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/bicycle_bell_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/bicycle_bell_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/bicycle_bell_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def make_metal_material(name, srgb_color, metallic=0.92, roughness=0.25, use_vcol=True):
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
        bsdf.inputs["Coat Weight"].default_value = 0.15
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.18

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


def build_lathe_mesh(name, profile, n_u, mat, color_fn):
    """Revolves a list of (r, z) points around the Z axis."""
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
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_color(mesh, color_fn)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_and_normals(obj)
    return obj


def build_brass_dome(mat_brass):
    """Spun vintage brushed-brass bell dome with turned lower shoulder bead."""
    profile = []
    # Inner bottom lip -> outer rolled rim -> subtle turned groove -> smooth dome crown
    profile.append((0.0680, 0.0670))
    profile.append((0.0725, 0.0670))
    profile.append((0.0745, 0.0695))
    profile.append((0.0745, 0.0735))
    profile.append((0.0732, 0.0755))  # classic turned decorative bead groove
    profile.append((0.0740, 0.0778))

    n_arc = 18
    for i in range(1, n_arc + 1):
        t = i / n_arc
        ang = t * (math.pi * 0.5)
        r = 0.0738 * math.cos(ang)
        # Slightly flattened classic vintage Chinese bike bell dome profile
        z = 0.0778 + 0.0485 * (math.sin(ang) ** 0.92)
        if i == n_arc:
            r = 0.0
        profile.append((r, z))

    def dome_col(co, n):
        # Warm subtle patina darkening near lower rim and crown nut seat
        r = math.hypot(co.x, co.y)
        patina_rim = 0.88 + 0.12 * min(1.0, max(0.0, (co.z - 0.067) / 0.015))
        patina_top = 0.90 + 0.10 * min(1.0, r / 0.018)
        v = patina_rim * patina_top
        return (v, v * 0.98, v * 0.94)

    return build_lathe_mesh("Bell_BrassDome", profile, 64, mat_brass, dome_col)


def build_chrome_base_and_cap(mat_chrome, mat_dark_steel):
    """Lower chrome cup, internal chime mechanism ring, and top center cap nut."""
    objs = []

    # Lower chrome base cup (z = 0.044 .. 0.064)
    cup_profile = [
        (0.000, 0.0440),
        (0.036, 0.0445),
        (0.056, 0.0480),
        (0.068, 0.0545),
        (0.0725, 0.0615),
        (0.0720, 0.0640),
        (0.0670, 0.0640),
        (0.0640, 0.0600),
        (0.000, 0.0590),
    ]
    objs.append(
        build_lathe_mesh(
            "Bell_BaseCup",
            cup_profile,
            56,
            mat_chrome,
            lambda co, n: (0.94, 0.94, 0.95) if co.z > 0.050 else (0.86, 0.86, 0.88),
        )
    )

    # Dark aged-steel inner mechanism core visible through the 3mm chime gap
    core_profile = [
        (0.000, 0.058),
        (0.063, 0.058),
        (0.063, 0.070),
        (0.000, 0.070),
    ]
    objs.append(
        build_lathe_mesh(
            "Bell_InnerCore",
            core_profile,
            32,
            mat_dark_steel,
            lambda co, n: (0.85, 0.85, 0.86),
        )
    )

    # Top washer + rounded acorn cap nut at crown (z = 0.125 .. 0.139)
    cap_profile = [
        (0.0165, 0.1255),
        (0.0170, 0.1275),
        (0.0125, 0.1280),
        (0.0125, 0.1335),
        (0.0110, 0.1365),
        (0.0075, 0.1385),
        (0.0000, 0.1395),
    ]
    objs.append(
        build_lathe_mesh(
            "Bell_CapNut",
            cap_profile,
            24,
            mat_chrome,
            lambda co, n: (0.96, 0.96, 0.97),
        )
    )

    return objs


def build_handlebar_clamp(mat_chrome, mat_brass):
    """Stamped chrome C-clamp saddle beneath the bell + two side clamping bolts."""
    objs = []

    # Curved handlebar clamp band along X-Z plane (extruded along Y = -0.022 .. +0.022)
    bm = bmesh.new()
    n_arc = 28
    r_in = 0.0215
    r_out = 0.0265
    half_y = 0.022
    cz = 0.0265  # so bottom of outer ring sits right at z = 0.000

    # Build a clean C-band with lower saddle tabs extending outward at bottom
    ring_front_in = []
    ring_front_out = []
    ring_back_in = []
    ring_back_out = []

    for i in range(n_arc + 1):
        t = i / n_arc
        # Sweep from -130 deg to +130 deg around top, leaving a narrow bottom tightening gap
        ang = math.radians(-145.0 + t * 290.0)
        sx = math.sin(ang)
        sz = math.cos(ang)
        p_in = Vector((sx * r_in, 0.0, cz + sz * r_in))
        p_out = Vector((sx * r_out, 0.0, cz + sz * r_out))
        ring_front_in.append(bm.verts.new((p_in.x, -half_y, p_in.z)))
        ring_front_out.append(bm.verts.new((p_out.x, -half_y, p_out.z)))
        ring_back_in.append(bm.verts.new((p_in.x, half_y, p_in.z)))
        ring_back_out.append(bm.verts.new((p_out.x, half_y, p_out.z)))

    for i in range(n_arc):
        # Outer wall
        bm.faces.new((ring_front_out[i], ring_front_out[i + 1], ring_back_out[i + 1], ring_back_out[i]))
        # Inner wall
        bm.faces.new((ring_front_in[i + 1], ring_front_in[i], ring_back_in[i], ring_back_in[i + 1]))
        # Front face
        bm.faces.new((ring_front_in[i], ring_front_in[i + 1], ring_front_out[i + 1], ring_front_out[i]))
        # Back face
        bm.faces.new((ring_back_in[i + 1], ring_back_in[i], ring_back_out[i], ring_back_out[i + 1]))

    # Cap ends
    bm.faces.new((ring_front_in[0], ring_front_out[0], ring_back_out[0], ring_back_in[0]))
    bm.faces.new((ring_front_out[-1], ring_front_in[-1], ring_back_in[-1], ring_back_out[-1]))

    # Add sturdy flat resting foot pad / bottom clamp bridge so it sits solidly on Z=0
    ret = bmesh.ops.create_cube(bm, size=1.0)
    for v in ret["verts"]:
        v.co.x = v.co.x * 0.044
        v.co.y = v.co.y * 0.044
        v.co.z = v.co.z * 0.008 + 0.004

    # Add central stem neck connecting clamp top to base cup
    ret_neck = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=24, radius1=0.019, radius2=0.024, depth=0.018
    )
    for v in ret_neck["verts"]:
        v.co.z += 0.045

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Bell_Clamp")
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_color(mesh, lambda co, n: (0.88, 0.88, 0.90) if co.z < 0.025 else (0.94, 0.94, 0.95))
    clamp_obj = bpy.data.objects.new("Bell_Clamp", mesh)
    bpy.context.collection.objects.link(clamp_obj)
    clamp_obj.data.materials.append(mat_chrome)
    set_smooth_and_normals(clamp_obj)
    objs.append(clamp_obj)

    # Two brass side clamping bolts + hex nuts on the lower clamp saddle
    bm_bolts = bmesh.new()
    for y_sign in (-1.0, 1.0):
        # Bolt shaft + pan head on +X, hex nut on -X
        ret_b = bmesh.ops.create_cone(
            bm_bolts, cap_ends=True, cap_tris=False, segments=16, radius1=0.0055, radius2=0.0055, depth=0.052
        )
        rot_y = Matrix.Rotation(math.radians(90.0), 3, "Y")
        for v in ret_b["verts"]:
            v.co = (rot_y @ v.co) + Vector((0.0, y_sign * 0.012, 0.010))
        # Hex nut
        ret_n = bmesh.ops.create_cone(
            bm_bolts, cap_ends=True, cap_tris=False, segments=6, radius1=0.0085, radius2=0.0085, depth=0.008
        )
        for v in ret_n["verts"]:
            v.co = (rot_y @ v.co) + Vector((-0.024, y_sign * 0.012, 0.010))
        # Rounded screw head
        ret_h = bmesh.ops.create_cone(
            bm_bolts, cap_ends=True, cap_tris=False, segments=16, radius1=0.0085, radius2=0.0065, depth=0.006
        )
        for v in ret_h["verts"]:
            v.co = (rot_y @ v.co) + Vector((0.025, y_sign * 0.012, 0.010))

    bmesh.ops.recalc_face_normals(bm_bolts, faces=bm_bolts.faces)
    mesh_b = bpy.data.meshes.new("Bell_ClampBolts")
    bm_bolts.to_mesh(mesh_b)
    bm_bolts.free()
    apply_vertex_color(mesh_b, lambda co, n: (0.93, 0.90, 0.85))
    bolts_obj = bpy.data.objects.new("Bell_ClampBolts", mesh_b)
    bpy.context.collection.objects.link(bolts_obj)
    bolts_obj.data.materials.append(mat_brass)
    set_smooth_and_normals(bolts_obj)
    objs.append(bolts_obj)

    return objs


def build_thumb_lever(mat_chrome, mat_brass):
    """Curved vintage thumb striker lever emerging from the bell's side slot."""
    objs = []

    # Curved flat chrome arm sweeping out from (0.055, 0, 0.064) to (0.106, -0.020, 0.070)
    bm = bmesh.new()
    n_seg = 14
    rings = []
    for i in range(n_seg):
        t = i / (n_seg - 1)
        x = 0.056 + t * 0.048
        y = -0.022 * (t ** 1.45)
        z = 0.0645 + 0.006 * math.sin(t * math.pi * 0.75)

        w_y = 0.0075 + 0.0045 * (t ** 1.8)
        h_z = 0.0028 * (1.0 - 0.15 * t)
        # Beveled rectangular cross-section (8 verts)
        c = Vector((x, y, z))
        pts = [
            Vector((0.0, -w_y, -h_z * 0.7)),
            Vector((0.0, -w_y * 0.75, -h_z)),
            Vector((0.0, w_y * 0.75, -h_z)),
            Vector((0.0, w_y, -h_z * 0.7)),
            Vector((0.0, w_y, h_z * 0.7)),
            Vector((0.0, w_y * 0.75, h_z)),
            Vector((0.0, -w_y * 0.75, h_z)),
            Vector((0.0, -w_y, h_z * 0.7)),
        ]
        rings.append([bm.verts.new(c + p) for p in pts])

    for i in range(n_seg - 1):
        for j in range(8):
            jn = (j + 1) % 8
            bm.faces.new((rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j]))

    # Cap ends
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("Bell_LeverArm")
    bm.to_mesh(mesh)
    bm.free()
    apply_vertex_color(mesh, lambda co, n: (0.94, 0.94, 0.96))
    arm_obj = bpy.data.objects.new("Bell_LeverArm", mesh)
    bpy.context.collection.objects.link(arm_obj)
    arm_obj.data.materials.append(mat_chrome)
    set_smooth_and_normals(arm_obj)
    objs.append(arm_obj)

    # Ergonomic curved brass thumb paddle at the tip of the lever
    bm_pad = bmesh.new()
    bmesh.ops.create_uvsphere(bm_pad, u_segments=20, v_segments=12, radius=1.0)
    rot_p = Matrix.Rotation(math.radians(-26.0), 3, "Z") @ Matrix.Rotation(math.radians(18.0), 3, "Y")
    for v in bm_pad.verts:
        p = Vector((v.co.x * 0.015, v.co.y * 0.012, v.co.z * 0.0042))
        # Subtle ribbed thumb-grip texture on top face
        if p.z > 0.001:
            p.z += 0.0007 * math.sin(p.x * 900.0)
        v.co = (rot_p @ p) + Vector((0.106, -0.023, 0.069))

    bmesh.ops.recalc_face_normals(bm_pad, faces=bm_pad.faces)
    mesh_p = bpy.data.meshes.new("Bell_ThumbPaddle")
    bm_pad.to_mesh(mesh_p)
    bm_pad.free()
    apply_vertex_color(mesh_p, lambda co, n: (0.96, 0.93, 0.88))
    pad_obj = bpy.data.objects.new("Bell_ThumbPaddle", mesh_p)
    bpy.context.collection.objects.link(pad_obj)
    pad_obj.data.materials.append(mat_brass)
    set_smooth_and_normals(pad_obj)
    objs.append(pad_obj)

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
    print(f"[bicycle_bell_3d] Bounds (m): X={dims[0]:.4f}, Y={dims[1]:.4f}, Z={dims[2]:.4f}")
    print(f"[bicycle_bell_3d] Total triangles: {total_tris}")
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
    print(f"[bicycle_bell_3d] Exported GLB -> {filepath}")


def verify_glb_header(filepath):
    with open(filepath, "rb") as f:
        data = f.read(12)
    magic, version, length = struct.unpack("<4sII", data)
    file_size = os.path.getsize(filepath)
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == file_size, f"GLB length mismatch: {length} vs {file_size}"
    print(f"[bicycle_bell_3d] Verified GLB v{version}, size={file_size} bytes")
    return file_size


def render_preview(filepath, dims):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=0.45, depth=0.01, location=(0.0, 0.0, -0.005))
    table = bpy.context.active_object
    mat_table = make_metal_material("Preview_Table", (0.34, 0.25, 0.19), metallic=0.0, roughness=0.72, use_vcol=False)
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
    add_area_light("Key_2700K", (0.38, -0.40, 0.42), center, energy=22.0, size=0.45, rgb=(1.0, 0.82, 0.62))
    add_area_light("Fill_Warm", (-0.42, -0.25, 0.28), center, energy=9.0, size=0.60, rgb=(1.0, 0.90, 0.78))
    add_area_light("Rim_Light", (-0.15, 0.45, 0.36), center, energy=14.0, size=0.35, rgb=(1.0, 0.88, 0.72))

    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.115, 0.095, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_pos = Vector((0.22, -0.30, 0.20))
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
    print(f"[bicycle_bell_3d] Rendered preview -> {filepath}")


def main():
    clear_scene()

    mat_brass = make_metal_material("BrushedVintageBrass", (0.85, 0.69, 0.38), metallic=0.92, roughness=0.26, use_vcol=True)
    mat_chrome = make_metal_material("BrushedChromeSteel", (0.82, 0.81, 0.79), metallic=0.94, roughness=0.22, use_vcol=True)
    mat_dark_steel = make_metal_material("AgedInnerSteel", (0.32, 0.30, 0.28), metallic=0.80, roughness=0.45, use_vcol=True)

    objects = []
    objects.append(build_brass_dome(mat_brass))
    objects.extend(build_chrome_base_and_cap(mat_chrome, mat_dark_steel))
    objects.extend(build_handlebar_clamp(mat_chrome, mat_brass))
    objects.extend(build_thumb_lever(mat_chrome, mat_brass))

    dims, total_tris = normalize_and_verify(objects)
    export_glb(GLB_PATH)
    verify_glb_header(GLB_PATH)
    render_preview(PREVIEW_PATH, dims)


if __name__ == "__main__":
    main()
