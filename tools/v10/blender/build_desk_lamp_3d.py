#!/usr/bin/env python3
"""
Deterministic Blender 4.5.18 LTS builder for Prop 3: `desk_lamp_3d`.
Warm 2700K cozy Chinese apartment bedside/desk lamp with honey-oak base,
brushed brass stem, pleated cream fabric shade with soft warm inner glow,
beaded pull-chain with honey-oak acorn fob, and short braided power cord.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/desk_lamp_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/desk_lamp_3d_preview.png
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Vector, Matrix


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/desk_lamp_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/desk_lamp_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_collection(name="DeskLamp"):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_obj(obj, col):
    col.objects.link(obj)
    return obj


def make_wood_texture(name="HoneyOakTex", width=256, height=256):
    """Generate a deterministic, seamless warm honey-oak wood grain image."""
    img = bpy.data.images.new(name, width=width, height=height, alpha=False)
    pixels = [0.0] * (width * height * 4)
    for y in range(height):
        v = y / height
        for x in range(width):
            u = x / width
            # Concentric + wavy wood grain rings
            ring = math.sin(
                (u * 14.0 + 0.35 * math.sin(v * 2.0 * math.pi * 2.0)) * math.pi
            )
            fine = math.sin((u * 48.0 + v * 6.0) * math.pi) * 0.15
            grain = 0.5 + 0.35 * ring + fine
            grain = max(0.0, min(1.0, grain))
            # Warm honey-oak palette (linear-ish sRGB)
            r = 0.44 + 0.18 * grain
            g = 0.24 + 0.12 * grain
            b = 0.09 + 0.05 * grain
            idx = (y * width + x) * 4
            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = 1.0
    img.pixels.foreach_set(pixels)
    img.pack()
    return img


def make_linen_texture(name="CreamLinenTex", width=128, height=128):
    """Generate a subtle warm cream woven linen texture."""
    img = bpy.data.images.new(name, width=width, height=height, alpha=False)
    pixels = [0.0] * (width * height * 4)
    for y in range(height):
        for x in range(width):
            weave_x = math.sin(x * math.pi * 0.5)
            weave_y = math.sin(y * math.pi * 0.5)
            w = 0.5 + 0.035 * (weave_x + weave_y)
            idx = (y * width + x) * 4
            pixels[idx] = min(1.0, 0.94 * (0.95 + 0.08 * w))
            pixels[idx + 1] = min(1.0, 0.86 * (0.95 + 0.08 * w))
            pixels[idx + 2] = min(1.0, 0.72 * (0.95 + 0.08 * w))
            pixels[idx + 3] = 1.0
    img.pixels.foreach_set(pixels)
    img.pack()
    return img


def create_materials():
    mats = {}

    # 1. Honey-oak wood (satin-matte lacquered wood)
    wood_mat = bpy.data.materials.new("Mat_HoneyOak")
    wood_mat.use_nodes = True
    nt = wood_mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = make_wood_texture()
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.42
    bsdf.inputs["Metallic"].default_value = 0.0
    mats["oak"] = wood_mat

    # 2. Felt pad underside
    felt_mat = bpy.data.materials.new("Mat_FeltPad")
    felt_mat.use_nodes = True
    bsdf = felt_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.14, 0.11, 0.09, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.95
    mats["felt"] = felt_mat

    # 3. Brushed antique brass
    brass_mat = bpy.data.materials.new("Mat_BrushedBrass")
    brass_mat.use_nodes = True
    bsdf = brass_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.78, 0.58, 0.26, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.92
    bsdf.inputs["Roughness"].default_value = 0.28
    mats["brass"] = brass_mat

    # 4. Pleated cream fabric shade (with soft warm 2700K inner glow)
    shade_mat = bpy.data.materials.new("Mat_PleatedCreamShade")
    shade_mat.use_nodes = True
    nt = shade_mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = make_linen_texture()
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.86
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.35
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.68, 0.30, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 0.60
    mats["shade"] = shade_mat

    # 5. Shade bias-tape trim (slightly warmer cream, gentler glow)
    trim_mat = bpy.data.materials.new("Mat_ShadeTrim")
    trim_mat.use_nodes = True
    bsdf = trim_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.88, 0.78, 0.62, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.70, 0.34, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 0.22
    mats["trim"] = trim_mat

    # 6. Warm 2700K frosted bulb
    bulb_mat = bpy.data.materials.new("Mat_WarmBulb2700K")
    bulb_mat.use_nodes = True
    bsdf = bulb_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (1.0, 0.88, 0.68, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.75, 0.40, 1.0)
    bsdf.inputs["Emission Strength"].default_value = 2.4
    mats["bulb"] = bulb_mat

    # 7. Braided linen power cord
    cord_mat = bpy.data.materials.new("Mat_BraidedCord")
    cord_mat.use_nodes = True
    bsdf = cord_mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.36, 0.29, 0.23, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    mats["cord"] = cord_mat

    return mats


def apply_smooth_and_weighted_normals(obj):
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    obj.select_set(False)


def build_lathe_mesh(name, profile_rz, segments, mat, col, cap_bottom=True, cap_top=True):
    """Build a radially symmetric mesh from [(r, z), ...] profile points."""
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()

    rings = []
    for r, z in profile_rz:
        ring = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            v = bm.verts.new((r * math.cos(ang), r * math.sin(ang), z))
            ring.append(v)
        rings.append(ring)

    for j in range(len(rings) - 1):
        r0 = rings[j]
        r1 = rings[j + 1]
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    if cap_bottom and profile_rz[0][0] > 1e-5:
        c_bot = bm.verts.new((0.0, 0.0, profile_rz[0][1]))
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((rings[0][ni], rings[0][i], c_bot))

    if cap_top and profile_rz[-1][0] > 1e-5:
        c_top = bm.verts.new((0.0, 0.0, profile_rz[-1][1]))
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((rings[-1][i], rings[-1][ni], c_top))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    # Cylindrical UV projection for wood grain
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            ang = math.atan2(co.y, co.x) / (2.0 * math.pi) + 0.5
            uv_layer.data[li].uv = (ang, co.z * 8.0)

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    link_obj(obj, col)
    apply_smooth_and_weighted_normals(obj)
    return obj


def build_base_and_stem(mats, col):
    # Felt pad resting cleanly on Z = 0.0
    felt_profile = [
        (0.058, 0.000),
        (0.059, 0.002),
    ]
    build_lathe_mesh("Base_FeltPad", felt_profile, 36, mats["felt"], col)

    # Honey-oak turned base (Z = 0.002 to 0.036)
    oak_profile = [
        (0.060, 0.002),
        (0.064, 0.005),
        (0.065, 0.011),
        (0.063, 0.016),
        (0.057, 0.020),
        (0.054, 0.025),
        (0.049, 0.031),
        (0.043, 0.035),
        (0.024, 0.036),
    ]
    build_lathe_mesh("Base_HoneyOak", oak_profile, 40, mats["oak"], col)

    # Brass base collar + stem + mid-ring + socket housing (Z = 0.035 to 0.214)
    brass_profile = [
        (0.024, 0.035),
        (0.023, 0.039),
        (0.017, 0.043),
        (0.011, 0.046),
        (0.007, 0.049),
        # Slender stem
        (0.0068, 0.105),
        # Decorative mid-ring
        (0.0105, 0.108),
        (0.0110, 0.112),
        (0.0105, 0.116),
        (0.0068, 0.119),
        # Upper stem
        (0.0068, 0.178),
        # Socket neck & cup
        (0.0110, 0.182),
        (0.0145, 0.187),
        (0.0165, 0.195),
        (0.0165, 0.205),
        (0.0185, 0.210),
        (0.0180, 0.215),
        (0.0140, 0.215),
        (0.0135, 0.204),
    ]
    build_lathe_mesh("Stem_Brass", brass_profile, 28, mats["brass"], col, cap_top=False)

    # Top brass cap & finial (Z = 0.276 to 0.295)
    finial_profile = [
        (0.014, 0.276),
        (0.016, 0.279),
        (0.012, 0.282),
        (0.005, 0.284),
        (0.0085, 0.288),
        (0.0075, 0.292),
        (0.0025, 0.295),
    ]
    build_lathe_mesh("Finial_Brass", finial_profile, 24, mats["brass"], col)

    # Warm 2700K frosted bulb inside shade (Z = 0.204 to 0.248)
    bulb_profile = [
        (0.012, 0.204),
        (0.014, 0.212),
        (0.021, 0.222),
        (0.023, 0.231),
        (0.020, 0.240),
        (0.013, 0.246),
        (0.004, 0.248),
    ]
    build_lathe_mesh("Bulb_Warm2700K", bulb_profile, 20, mats["bulb"], col, cap_bottom=False)


def build_spider_arms(mats, col):
    """Build 3 slender brass spider arms connecting socket collar to top shade ring."""
    mesh = bpy.data.meshes.new("SpiderArms_Mesh")
    bm = bmesh.new()

    r_in, z_in = 0.015, 0.206
    r_out, z_out = 0.049, 0.274
    arm_r = 0.0018

    for k in range(3):
        ang = 2.0 * math.pi * k / 3.0 + math.pi / 6.0
        p0 = Vector((r_in * math.cos(ang), r_in * math.sin(ang), z_in))
        p1 = Vector((r_out * math.cos(ang), r_out * math.sin(ang), z_out))
        vec = p1 - p0
        length = vec.length
        mid = (p0 + p1) * 0.5
        rot = vec.to_track_quat("Z", "Y").to_matrix().to_4x4()
        mat = Matrix.Translation(mid) @ rot
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=8,
            radius1=arm_r,
            radius2=arm_r,
            depth=length,
            matrix=mat,
        )

    # Top inner hub ring
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=20,
        radius1=0.010,
        radius2=0.010,
        depth=0.005,
        matrix=Matrix.Translation((0.0, 0.0, 0.275)),
    )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SpiderArms_Brass", mesh)
    obj.data.materials.append(mats["brass"])
    link_obj(obj, col)
    apply_smooth_and_weighted_normals(obj)
    return obj


def build_pleated_shade(mats, col):
    """Build a crisp pleated cream fabric shade with bias-tape trim rings."""
    num_pleats = 36
    samples_per_pleat = 4
    total_segs = num_pleats * samples_per_pleat  # 144
    z_bot, z_top = 0.160, 0.278
    r_bot, r_top = 0.086, 0.052
    pleat_amp_bot = 0.0048
    pleat_amp_top = 0.0030
    height_steps = 5

    mesh = bpy.data.meshes.new("Shade_PleatedCream_Mesh")
    bm = bmesh.new()

    rings = []
    for h_i in range(height_steps + 1):
        t = h_i / height_steps
        z = z_bot + t * (z_top - z_bot)
        r_base = r_bot + t * (r_top - r_bot)
        amp = pleat_amp_bot + t * (pleat_amp_top - pleat_amp_bot)
        ring = []
        for s in range(total_segs):
            ang = 2.0 * math.pi * s / total_segs
            # Softened triangle/sine pleat wave
            phase = (s % samples_per_pleat) / samples_per_pleat
            wave = math.cos(phase * 2.0 * math.pi)
            r = r_base + amp * wave
            v = bm.verts.new((r * math.cos(ang), r * math.sin(ang), z))
            ring.append(v)
        rings.append(ring)

    for j in range(height_steps):
        r0 = rings[j]
        r1 = rings[j + 1]
        for i in range(total_segs):
            ni = (i + 1) % total_segs
            bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    uv_layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            ang = math.atan2(co.y, co.x) / (2.0 * math.pi) + 0.5
            uv_layer.data[li].uv = (ang * 6.0, (co.z - z_bot) * 8.0)

    obj = bpy.data.objects.new("Shade_PleatedCream", mesh)
    obj.data.materials.append(mats["shade"])
    link_obj(obj, col)

    # Solidify so the shade has real inner/outer thickness and clean normals from below
    solid = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    solid.thickness = 0.0022
    solid.offset = 0.0
    apply_smooth_and_weighted_normals(obj)

    # Top and bottom bias-tape trim rings
    for label, z_c, r_c, tube_r in [
        ("Shade_Trim_Bottom", z_bot, r_bot, 0.0030),
        ("Shade_Trim_Top", z_top, r_top, 0.0026),
    ]:
        t_mesh = bpy.data.meshes.new(label + "_Mesh")
        t_bm = bmesh.new()
        segs_u, segs_v = 48, 8
        t_rings = []
        for iu in range(segs_u):
            au = 2.0 * math.pi * iu / segs_u
            cx, cy = r_c * math.cos(au), r_c * math.sin(au)
            v_ring = []
            for iv in range(segs_v):
                av = 2.0 * math.pi * iv / segs_v
                px = (r_c + tube_r * math.cos(av)) * math.cos(au)
                py = (r_c + tube_r * math.cos(av)) * math.sin(au)
                pz = z_c + tube_r * math.sin(av)
                v_ring.append(t_bm.verts.new((px, py, pz)))
            t_rings.append(v_ring)
        for iu in range(segs_u):
            niu = (iu + 1) % segs_u
            for iv in range(segs_v):
                niv = (iv + 1) % segs_v
                t_bm.faces.new(
                    (t_rings[iu][iv], t_rings[niu][iv], t_rings[niu][niv], t_rings[iu][niv])
                )
        bmesh.ops.recalc_face_normals(t_bm, faces=t_bm.faces)
        t_bm.to_mesh(t_mesh)
        t_bm.free()
        t_obj = bpy.data.objects.new(label, t_mesh)
        t_obj.data.materials.append(mats["trim"])
        link_obj(t_obj, col)
        apply_smooth_and_weighted_normals(t_obj)

    return obj


def build_pull_chain(mats, col):
    """Build a beaded brass pull-chain with a honey-oak acorn fob."""
    # Small eyelet on socket side (+X)
    mesh = bpy.data.meshes.new("PullChain_Brass_Mesh")
    bm = bmesh.new()

    # Eyelet pin
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=10,
        radius1=0.0022,
        radius2=0.0022,
        depth=0.007,
        matrix=Matrix.Translation((0.019, 0.0, 0.193))
        @ Matrix.Rotation(math.pi * 0.5, 4, "Y"),
    )

    # 13 brass beads draping from (0.022, 0.0, 0.191) down to (0.028, 0.0, 0.125)
    num_beads = 13
    for i in range(num_beads):
        t = i / (num_beads - 1)
        x = 0.022 + 0.006 * math.sin(t * math.pi * 0.5)
        z = 0.191 - t * 0.064
        bmesh.ops.create_uvsphere(
            bm,
            u_segments=8,
            v_segments=6,
            radius=0.0017,
            matrix=Matrix.Translation((x, 0.0, z)),
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    chain_obj = bpy.data.objects.new("PullChain_Brass", mesh)
    chain_obj.data.materials.append(mats["brass"])
    link_obj(chain_obj, col)
    apply_smooth_and_weighted_normals(chain_obj)

    # Turned honey-oak acorn pull fob at bottom of chain (0.028, 0.0, 0.125 down to 0.106)
    fob_profile = [
        (0.0015, 0.106),
        (0.0045, 0.110),
        (0.0055, 0.115),
        (0.0048, 0.120),
        (0.0022, 0.124),
    ]
    fob_obj = build_lathe_mesh("PullFob_HoneyOak", fob_profile, 16, mats["oak"], col)
    fob_obj.location = (0.028, 0.0, 0.0)
    return chain_obj, fob_obj


def build_braided_cord(mats, col):
    """Build a short neat braided cord exiting the back (-Y) of the oak base."""
    curve_data = bpy.data.curves.new("BraidedCord_Curve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.0032
    curve_data.bevel_resolution = 2
    curve_data.resolution_u = 10

    spline = curve_data.splines.new("BEZIER")
    pts = [
        Vector((0.000, -0.058, 0.011)),
        Vector((0.004, -0.075, 0.0045)),
        Vector((0.032, -0.088, 0.0045)),
        Vector((0.058, -0.075, 0.0045)),
    ]
    spline.bezier_points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        bp = spline.bezier_points[i]
        bp.co = p
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"

    curve_obj = bpy.data.objects.new("BraidedCord_Temp", curve_data)
    link_obj(curve_obj, col)

    # Convert to mesh so modifiers & glTF export are 100% deterministic
    bpy.context.view_layer.objects.active = curve_obj
    curve_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    cord_obj = bpy.context.active_object
    cord_obj.name = "BraidedCord"
    cord_obj.data.materials.append(mats["cord"])
    apply_smooth_and_weighted_normals(cord_obj)
    cord_obj.select_set(False)

    # Brass grommet at cord exit
    grommet_mesh = bpy.data.meshes.new("CordGrommet_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=14,
        radius1=0.0055,
        radius2=0.0045,
        depth=0.005,
        matrix=Matrix.Translation((0.0, -0.060, 0.011))
        @ Matrix.Rotation(math.pi * 0.5, 4, "X"),
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(grommet_mesh)
    bm.free()
    grommet_obj = bpy.data.objects.new("CordGrommet_Brass", grommet_mesh)
    grommet_obj.data.materials.append(mats["brass"])
    link_obj(grommet_obj, col)
    apply_smooth_and_weighted_normals(grommet_obj)


def setup_preview_scene_and_render(col):
    """Render a warm 2700K turntable preview (512x512) without polluting the exported collection."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PREVIEW_PATH

    # Warm apartment backdrop floor & world
    world = bpy.data.worlds.new("WarmPreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.08, 0.065, 0.055, 1.0)
    bg.inputs["Strength"].default_value = 0.65

    # Floor plane at Z = 0
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "_PreviewFloor"
    floor_mat = bpy.data.materials.new("_PreviewFloorMat")
    floor_mat.use_nodes = True
    f_bsdf = floor_mat.node_tree.nodes["Principled BSDF"]
    f_bsdf.inputs["Base Color"].default_value = (0.18, 0.14, 0.11, 1.0)
    f_bsdf.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(floor_mat)

    # Warm 2700K key light + soft fill + practical inner point light
    bpy.ops.object.light_add(type="AREA", location=(0.45, -0.45, 0.55))
    key = bpy.context.active_object
    key.name = "_PreviewKey"
    key.data.energy = 18.0
    key.data.color = (1.0, 0.84, 0.66)
    key.data.size = 0.45
    key.rotation_euler = (math.radians(52), 0.0, math.radians(45))

    bpy.ops.object.light_add(type="AREA", location=(-0.50, -0.25, 0.35))
    fill = bpy.context.active_object
    fill.name = "_PreviewFill"
    fill.data.energy = 6.0
    fill.data.color = (0.78, 0.85, 1.0)
    fill.data.size = 0.6
    fill.rotation_euler = (math.radians(68), 0.0, math.radians(-65))

    bpy.ops.object.light_add(type="POINT", location=(0.0, 0.0, 0.22))
    lamp_pt = bpy.context.active_object
    lamp_pt.name = "_PreviewLampLight"
    lamp_pt.data.energy = 4.5
    lamp_pt.data.color = (1.0, 0.72, 0.36)
    lamp_pt.data.shadow_soft_size = 0.03

    # Camera framed cleanly at 3/4 bedside angle
    bpy.ops.object.camera_add(location=(0.34, -0.36, 0.28))
    cam = bpy.context.active_object
    cam.name = "_PreviewCam"
    target = Vector((0.0, 0.0, 0.145))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50.0
    scene.camera = cam

    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)
    bpy.ops.render.render(write_still=True)

    # Clean up preview-only objects so they never end up in the GLB
    for obj in list(bpy.data.objects):
        if obj.name.startswith("_Preview"):
            bpy.data.objects.remove(obj, do_unlink=True)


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


def verify_glb():
    with open(GLB_PATH, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    assert magic == b"glTF", f"Invalid glTF magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"

    # Count evaluated triangles across exported collection
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    col = bpy.data.collections["DeskLamp"]
    for obj in col.objects:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        for v in mesh.vertices:
            w = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)
        eval_obj.to_mesh_clear()

    dims = max_co - min_co
    longest = max(dims.x, dims.y, dims.z)
    size_bytes = os.path.getsize(GLB_PATH)
    print(
        f"[VERIFIED] glTF v{version} | {size_bytes} bytes | {total_tris} tris | "
        f"bounds Blender Z=[{min_co.z:.4f}, {max_co.z:.4f}] | "
        f"dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})m | longest={longest:.3f}m"
    )
    assert 1500 <= total_tris <= 12000, f"Triangle count {total_tris} out of budget!"
    assert 0.18 <= longest <= 0.32, f"Longest dim {longest:.3f}m out of budget!"
    assert abs(min_co.z) < 0.002, f"Base Z={min_co.z:.4f} does not rest on 0!"


def main():
    clear_scene()
    col = ensure_collection("DeskLamp")
    mats = create_materials()

    build_base_and_stem(mats, col)
    build_spider_arms(mats, col)
    build_pleated_shade(mats, col)
    build_pull_chain(mats, col)
    build_braided_cord(mats, col)

    export_glb(col)
    verify_glb()
    setup_preview_scene_and_render(col)


if __name__ == "__main__":
    main()
