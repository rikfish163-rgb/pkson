"""Build ceramic_mug_3d.glb: warm hand-thrown sage-celadon & speckled stoneware morning tea mug."""

import math
import os
import struct
import json
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix

PROP_NAME = "ceramic_mug_3d"
REPO_ROOT = "/home/dianrobot/pkson"
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", f"{PROP_NAME}.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", f"{PROP_NAME}_preview.png")

# Target longest dimension in meters (within 0.18 - 0.32 m tabletop budget)
TARGET_LONGEST_DIM = 0.21


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_ceramic_textures():
    """Generate deterministic packed albedo and roughness textures for celadon + speckled stoneware."""
    w, h = 512, 512
    rng = np.random.default_rng(4207)

    u = np.linspace(0.0, 1.0, w, endpoint=False)[None, :]
    v = np.linspace(0.0, 1.0, h, endpoint=False)[:, None]

    # Gentle organic glaze-dip wave at v ~ 0.19 (bottom 19% is raw speckled stoneware)
    dip_line = (
        0.19
        + 0.014 * np.sin(2.0 * math.pi * u * 3.0 + 0.4)
        + 0.008 * np.sin(2.0 * math.pi * u * 7.0 + 1.9)
        + 0.004 * np.cos(2.0 * math.pi * u * 11.0)
    )
    # Soft feathered transition over ~1.5% height
    glaze_mask = np.clip((v - dip_line) / 0.018, 0.0, 1.0)
    glaze_mask = glaze_mask * glaze_mask * (3.0 - 2.0 * glaze_mask)

    # Subtle hand-thrown horizontal wheel-throwing bands
    wheel_var = (
        0.015 * np.sin(v * 85.0)
        + 0.008 * np.sin(v * 190.0 + 0.7)
        + 0.006 * np.cos(u * 2.0 * math.pi * 2.0 + v * 12.0)
    )

    # Warm sage-celadon glaze color (linear-ish sRGB values)
    # Soft sage-celadon: muted warm grey-green (#8FA38E-ish in sRGB -> ~0.27, 0.37, 0.27 linear)
    celadon_r = 0.30 + wheel_var * 0.6
    celadon_g = 0.41 + wheel_var * 0.7
    celadon_b = 0.32 + wheel_var * 0.5

    # Slight warm rim-pooling / toasted edge near top rim (v > 0.90) and glaze dip edge
    rim_pool = np.clip((v - 0.88) / 0.12, 0.0, 1.0)
    dip_edge = np.exp(-((v - (dip_line + 0.012)) / 0.018) ** 2)
    celadon_r += 0.05 * rim_pool + 0.04 * dip_edge
    celadon_g += 0.03 * rim_pool + 0.02 * dip_edge
    celadon_b += 0.01 * rim_pool

    # Warm speckled stoneware clay (#C7B59B-ish sRGB -> ~0.56, 0.46, 0.33 linear)
    clay_r = 0.55 + wheel_var * 0.5
    clay_g = 0.45 + wheel_var * 0.45
    clay_b = 0.33 + wheel_var * 0.35

    # Blend glaze and raw stoneware
    r = clay_r * (1.0 - glaze_mask) + celadon_r * glaze_mask
    g = clay_g * (1.0 - glaze_mask) + celadon_g * glaze_mask
    b = clay_b * (1.0 - glaze_mask) + celadon_b * glaze_mask

    # Fine + medium mineral speckles (iron-spot flecks in both clay and celadon glaze)
    noise_fine = rng.random((h, w))
    speck_dark = (noise_fine > 0.986).astype(np.float32)
    # Add a few slightly larger 2x2 iron-oxide flecks for crisp tabletop readability
    noise_coarse = rng.random((h // 2, w // 2))
    speck_coarse = np.repeat(np.repeat((noise_coarse > 0.982).astype(np.float32), 2, axis=0), 2, axis=1)
    speck_dark = np.clip(speck_dark + speck_coarse * 0.85, 0.0, 1.0)
    speck_warm = ((noise_fine > 0.965) & (noise_fine <= 0.986)).astype(np.float32)

    # Stronger speckles on raw clay, delicate iron-flecks through celadon glaze
    speck_strength = 0.72 * (1.0 - glaze_mask) + 0.36 * glaze_mask
    r = r * (1.0 - speck_dark * speck_strength * 0.72) + 0.14 * speck_dark * speck_strength * 0.28
    g = g * (1.0 - speck_dark * speck_strength * 0.74) + 0.10 * speck_dark * speck_strength * 0.28
    b = b * (1.0 - speck_dark * speck_strength * 0.78) + 0.07 * speck_dark * speck_strength * 0.28

    r = r * (1.0 - speck_warm * 0.18) + 0.42 * speck_warm * 0.18
    g = g * (1.0 - speck_warm * 0.20) + 0.33 * speck_warm * 0.20
    b = b * (1.0 - speck_warm * 0.22) + 0.23 * speck_warm * 0.22

    # Roughness: satin-glossy glaze (0.24) vs matte raw stoneware (0.82)
    rough = 0.82 * (1.0 - glaze_mask) + 0.24 * glaze_mask + wheel_var * 0.3 + speck_dark * 0.08
    rough = np.clip(rough, 0.16, 0.92)

    albedo_rgba = np.stack([
        np.clip(r, 0.0, 1.0),
        np.clip(g, 0.0, 1.0),
        np.clip(b, 0.0, 1.0),
        np.ones((h, w), dtype=np.float32),
    ], axis=-1).astype(np.float32)

    rough_rgba = np.stack([rough, rough, rough, np.ones((h, w), dtype=np.float32)], axis=-1).astype(np.float32)

    img_albedo = bpy.data.images.new(f"{PROP_NAME}_albedo", width=w, height=h, alpha=False)
    img_albedo.colorspace_settings.name = "sRGB"
    img_albedo.pixels.foreach_set(albedo_rgba.ravel())
    img_albedo.pack()

    img_rough = bpy.data.images.new(f"{PROP_NAME}_roughness", width=w, height=h, alpha=False)
    img_rough.colorspace_settings.name = "Non-Color"
    img_rough.pixels.foreach_set(rough_rgba.ravel())
    img_rough.pack()

    return img_albedo, img_rough


def create_materials(img_albedo, img_rough):
    """Create PBR Principled BSDF materials for ceramic body, handle, and amber tea."""
    # 1. Mug body material (glaze + raw stoneware via UV-mapped packed textures)
    mat_body = bpy.data.materials.new(name="Celadon_Stoneware_Body")
    mat_body.use_nodes = True
    nt = mat_body.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["IOR"].default_value = 1.52
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.25
        bsdf.inputs["Coat Roughness"].default_value = 0.14

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")

    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.image = img_albedo
    tex_alb.extension = "REPEAT"

    tex_rgh = nt.nodes.new("ShaderNodeTexImage")
    tex_rgh.image = img_rough
    tex_rgh.extension = "REPEAT"

    nt.links.new(tex_coord.outputs["UV"], tex_alb.inputs["Vector"])
    nt.links.new(tex_coord.outputs["UV"], tex_rgh.inputs["Vector"])
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # 2. Handle material (pure sage-celadon glaze matching upper mug body)
    mat_handle = bpy.data.materials.new(name="Celadon_Glaze_Handle")
    mat_handle.use_nodes = True
    nt_h = mat_handle.node_tree
    bsdf_h = nt_h.nodes.get("Principled BSDF")
    bsdf_h.inputs["Base Color"].default_value = (0.31, 0.42, 0.33, 1.0)
    bsdf_h.inputs["Roughness"].default_value = 0.24
    bsdf_h.inputs["IOR"].default_value = 1.52
    if "Coat Weight" in bsdf_h.inputs:
        bsdf_h.inputs["Coat Weight"].default_value = 0.30
        bsdf_h.inputs["Coat Roughness"].default_value = 0.12

    # 3. Amber tea liquid material (warm oolong/black tea with glossy meniscus)
    mat_tea = bpy.data.materials.new(name="Amber_Tea_Liquid")
    mat_tea.use_nodes = True
    nt_t = mat_tea.node_tree
    bsdf_t = nt_t.nodes.get("Principled BSDF")
    bsdf_t.inputs["Base Color"].default_value = (0.36, 0.13, 0.025, 1.0)
    bsdf_t.inputs["Roughness"].default_value = 0.05
    bsdf_t.inputs["IOR"].default_value = 1.333
    if "Specular IOR Level" in bsdf_t.inputs:
        bsdf_t.inputs["Specular IOR Level"].default_value = 0.65
    if "Coat Weight" in bsdf_t.inputs:
        bsdf_t.inputs["Coat Weight"].default_value = 0.45
        bsdf_t.inputs["Coat Roughness"].default_value = 0.03

    return mat_body, mat_handle, mat_tea


def build_mug_body(mat_body):
    """Build hand-thrown mug body via lathe profile with cylindrical UVs."""
    # Profile in (radius, z, v_coord) from center-bottom-outside around to center-bottom-inside.
    # Normalized mug height ~ 0.105 m before final uniform scaling.
    # v_coord maps 0.0 at foot base -> 1.0 at top rim -> 0.55 down inside.
    profile = [
        # Recessed foot base (underneath)
        (0.000, 0.0025, 0.02),
        (0.028, 0.0025, 0.02),
        (0.032, 0.0000, 0.01),  # foot ring contact outer
        (0.036, 0.0000, 0.01),
        (0.038, 0.0025, 0.04),  # foot notch
        # Lower raw stoneware shoulder & cozy hand-thrown belly
        (0.039, 0.0090, 0.09),
        (0.043, 0.0180, 0.17),
        (0.047, 0.0300, 0.28),
        (0.049, 0.0450, 0.42),
        (0.0495, 0.0600, 0.57),
        (0.0485, 0.0750, 0.72),
        (0.0472, 0.0890, 0.85),
        (0.0468, 0.0980, 0.94),
        # Softly rolled hand-thrown rim
        (0.0472, 0.1025, 0.98),
        (0.0465, 0.1048, 1.00),
        (0.0445, 0.1052, 1.00),
        (0.0428, 0.1038, 0.98),
        (0.0422, 0.0990, 0.94),
        # Inner glazed wall
        (0.0425, 0.0860, 0.86),
        (0.0435, 0.0680, 0.74),
        (0.0438, 0.0480, 0.62),
        (0.0420, 0.0280, 0.52),
        (0.0375, 0.0150, 0.45),
        (0.0280, 0.0105, 0.40),
        (0.0140, 0.0095, 0.38),
        (0.0000, 0.0095, 0.38),
    ]

    segs = 48
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings = []
    for idx, (r, z, v_val) in enumerate(profile):
        if r == 0.0:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append(([v], v_val, True))
        else:
            ring_verts = []
            for s in range(segs):
                ang = (2.0 * math.pi * s) / segs
                x = r * math.cos(ang)
                y = r * math.sin(ang)
                ring_verts.append(bm.verts.new((x, y, z)))
            rings.append((ring_verts, v_val, False))

    for i in range(len(rings) - 1):
        r0, v0, pole0 = rings[i]
        r1, v1, pole1 = rings[i + 1]
        if pole0 and not pole1:
            center_v = r0[0]
            for s in range(segs):
                s_next = (s + 1) % segs
                f = bm.faces.new((center_v, r1[s_next], r1[s]))
                u0 = s / segs
                u1 = (s + 1) / segs
                f.loops[0][uv_layer].uv = (0.5 * (u0 + u1), v0)
                f.loops[1][uv_layer].uv = (u1, v1)
                f.loops[2][uv_layer].uv = (u0, v1)
        elif not pole0 and pole1:
            center_v = r1[0]
            for s in range(segs):
                s_next = (s + 1) % segs
                f = bm.faces.new((r0[s], r0[s_next], center_v))
                u0 = s / segs
                u1 = (s + 1) / segs
                f.loops[0][uv_layer].uv = (u0, v0)
                f.loops[1][uv_layer].uv = (u1, v0)
                f.loops[2][uv_layer].uv = (0.5 * (u0 + u1), v1)
        elif not pole0 and not pole1:
            for s in range(segs):
                s_next = (s + 1) % segs
                f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
                u0 = s / segs
                u1 = (s + 1) / segs
                f.loops[0][uv_layer].uv = (u0, v0)
                f.loops[1][uv_layer].uv = (u1, v0)
                f.loops[2][uv_layer].uv = (u1, v1)
                f.loops[3][uv_layer].uv = (u0, v1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{PROP_NAME}_BodyMesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(f"{PROP_NAME}_Body", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_body)
    return obj


def cubic_bezier(p0, p1, p2, p3, t):
    u = 1.0 - t
    return (u ** 3) * p0 + 3.0 * (u ** 2) * t * p1 + 3.0 * u * (t ** 2) * p2 + (t ** 3) * p3


def build_cozy_handle(mat_body):
    """Build an ergonomic, cozy curved ceramic handle with flared attachment collars and celadon UVs."""
    # Attach on +X side of the mug body (wall radius ~0.0475 - 0.049)
    # Path from upper attachment -> comfortable ear curve -> lower attachment
    p0 = Vector((0.0445, 0.0, 0.084))
    p1 = Vector((0.0760, 0.0, 0.091))
    p2 = Vector((0.0805, 0.0, 0.027))
    p3 = Vector((0.0430, 0.0, 0.026))

    path_steps = 26
    ring_segs = 16

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rings = []

    for i in range(path_steps + 1):
        t = i / path_steps
        pt = cubic_bezier(p0, p1, p2, p3, t)

        # Numerical tangent
        dt = 0.002
        t_a = max(0.0, t - dt)
        t_b = min(1.0, t + dt)
        tan = (cubic_bezier(p0, p1, p2, p3, t_b) - cubic_bezier(p0, p1, p2, p3, t_a)).normalized()

        # Side axis is +Y; normal in XZ plane is tan x Y
        side = Vector((0.0, 1.0, 0.0))
        norm = tan.cross(side).normalized()

        # Subtle flare at both attachment ends (t near 0 or 1) for authentic hand-pulled join
        flare = 1.0 + 0.24 * (math.exp(-((t / 0.12) ** 2)) + math.exp(-(((1.0 - t) / 0.12) ** 2)))
        # Cozy flattened oval cross-section (wider in Y, slightly thinner in XZ)
        rx = 0.0046 * flare
        ry = 0.0072 * flare

        ring_verts = []
        for s in range(ring_segs):
            ang = (2.0 * math.pi * s) / ring_segs
            offset = norm * (rx * math.cos(ang)) + side * (ry * math.sin(ang))
            ring_verts.append(bm.verts.new(pt + offset))
        rings.append((ring_verts, t))

    for i in range(len(rings) - 1):
        r0, t0 = rings[i]
        r1, t1 = rings[i + 1]
        # Map handle V into glazed celadon band (0.42..0.78) so it matches mug body glaze & speckles
        v0 = 0.42 + 0.36 * t0
        v1 = 0.42 + 0.36 * t1
        for s in range(ring_segs):
            s_next = (s + 1) % ring_segs
            f = bm.faces.new((r0[s], r0[s_next], r1[s_next], r1[s]))
            u0 = s / ring_segs
            u1 = (s + 1) / ring_segs
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    # Cap ends cleanly inside the mug wall
    f_cap0 = bm.faces.new(reversed(rings[0][0]))
    for lp in f_cap0.loops:
        lp[uv_layer].uv = (0.5, 0.5)
    f_cap1 = bm.faces.new(rings[-1][0])
    for lp in f_cap1.loops:
        lp[uv_layer].uv = (0.5, 0.5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{PROP_NAME}_HandleMesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(f"{PROP_NAME}_Handle", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_body)
    return obj


def build_tea_liquid(mat_tea):
    """Build amber tea liquid volume inside the mug with a subtle capillary meniscus at the wall."""
    # Tea surface sits at z ~ 0.088 (inner wall radius at z=0.088 is ~0.0425)
    segs = 48
    # Radial rings from center (0.0) out to inner wall (0.0427) with meniscus lift
    radial_profile = [
        (0.0000, 0.0880),
        (0.0120, 0.0880),
        (0.0250, 0.0881),
        (0.0350, 0.0884),
        (0.0398, 0.0890),
        (0.0420, 0.0901),  # capillary meniscus curve up the ceramic wall
        (0.0427, 0.0909),
        (0.0418, 0.0800),  # skirt tucked cleanly against inner wall
    ]

    bm = bmesh.new()
    rings = []
    for r, z in radial_profile:
        if r == 0.0:
            rings.append(([bm.verts.new((0.0, 0.0, z))], True))
        else:
            ring_verts = []
            for s in range(segs):
                ang = (2.0 * math.pi * s) / segs
                ring_verts.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append((ring_verts, False))

    for i in range(len(rings) - 1):
        r0, pole0 = rings[i]
        r1, pole1 = rings[i + 1]
        if pole0 and not pole1:
            c = r0[0]
            for s in range(segs):
                s_next = (s + 1) % segs
                bm.faces.new((c, r1[s], r1[s_next]))
        elif not pole0 and not pole1:
            for s in range(segs):
                s_next = (s + 1) % segs
                bm.faces.new((r0[s], r1[s], r1[s_next], r0[s_next]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{PROP_NAME}_TeaMesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = True

    obj = bpy.data.objects.new(f"{PROP_NAME}_Tea", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_tea)
    return obj


def normalize_and_center(objs):
    """Scale uniformly to TARGET_LONGEST_DIM, center on X/Y, and rest base on Z=0."""
    # Compute combined world bounding box
    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))

    bpy.context.view_layer.update()
    for obj in objs:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)

    dims = max_v - min_v
    longest = max(dims.x, dims.y, dims.z)
    scale_factor = TARGET_LONGEST_DIM / longest

    cx = 0.5 * (min_v.x + max_v.x)
    cy = 0.5 * (min_v.y + max_v.y)
    base_z = min_v.z

    for obj in objs:
        # Bake centering + scaling directly into mesh vertices so object transforms stay identity
        mat = Matrix.Scale(scale_factor, 4) @ Matrix.Translation(Vector((-cx, -cy, -base_z)))
        obj.data.transform(mat)
        obj.data.update()

    # Recompute final bounds & tri count
    bpy.context.view_layer.update()
    final_min = Vector((float("inf"), float("inf"), float("inf")))
    final_max = Vector((float("-inf"), float("-inf"), float("-inf")))
    total_tris = 0
    for obj in objs:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)
        for v in obj.data.vertices:
            final_min.x = min(final_min.x, v.co.x)
            final_min.y = min(final_min.y, v.co.y)
            final_min.z = min(final_min.z, v.co.z)
            final_max.x = max(final_max.x, v.co.x)
            final_max.y = max(final_max.y, v.co.y)
            final_max.z = max(final_max.z, v.co.z)

    final_dims = final_max - final_min
    return final_min, final_max, final_dims, total_tris


def export_glb(objs, out_path):
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )


def render_preview(objs, preview_path):
    """Render a warm 2700K turntable preview (512x512) using Cycles CPU 32 samples."""
    os.makedirs(os.path.dirname(preview_path), exist_ok=True)

    # Cozy warm tabletop backdrop plane
    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    mat_floor = bpy.data.materials.new("Preview_Tabletop")
    mat_floor.use_nodes = True
    bsdf_f = mat_floor.node_tree.nodes.get("Principled BSDF")
    bsdf_f.inputs["Base Color"].default_value = (0.34, 0.27, 0.21, 1.0)
    bsdf_f.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(mat_floor)

    # World warm ambient
    world = bpy.data.worlds.new("WarmStudio")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.9

    # Warm 2700K key light
    bpy.ops.object.light_add(type="AREA", location=(0.35, -0.35, 0.42))
    key = bpy.context.active_object
    key.data.energy = 14.0
    key.data.size = 0.35
    key.data.color = (1.0, 0.78, 0.56)  # ~2700K warm morning/lamp light
    direction = Vector((0.0, 0.0, 0.08)) - key.location
    key.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft cool-warm fill light
    bpy.ops.object.light_add(type="AREA", location=(-0.38, -0.22, 0.28))
    fill = bpy.context.active_object
    fill.data.energy = 4.5
    fill.data.size = 0.45
    fill.data.color = (0.95, 0.88, 0.80)
    direction_f = Vector((0.0, 0.0, 0.08)) - fill.location
    fill.rotation_euler = direction_f.to_track_quat("-Z", "Y").to_euler()

    # Rim light to highlight celadon glaze & tea meniscus
    bpy.ops.object.light_add(type="AREA", location=(-0.10, 0.40, 0.36))
    rim = bpy.context.active_object
    rim.data.energy = 7.5
    rim.data.size = 0.25
    rim.data.color = (1.0, 0.85, 0.68)
    direction_r = Vector((0.0, 0.0, 0.09)) - rim.location
    rim.rotation_euler = direction_r.to_track_quat("-Z", "Y").to_euler()

    # Camera angled at 3/4 view showing handle, stoneware base, and amber tea meniscus inside
    bpy.ops.object.camera_add(location=(0.24, -0.30, 0.31))
    cam = bpy.context.active_object
    cam.data.lens = 50.0
    cam_dir = Vector((0.01, 0.0, 0.082)) - cam.location
    cam.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = preview_path
    scene.view_settings.view_transform = "AgX"

    bpy.ops.render.render(write_still=True)


def verify_glb(glb_path):
    """Parse GLB header and JSON chunk to confirm validity and report stats."""
    size = os.path.getsize(glb_path)
    with open(glb_path, "rb") as f:
        header = f.read(12)
        magic, version, total_len = struct.unpack("<4sII", header)
        assert magic == b"glTF", f"Invalid GLB magic: {magic}"
        assert version == 2, f"Unexpected glTF version: {version}"
        assert total_len == size, f"Length mismatch: {total_len} != {size}"

        chunk_len, chunk_type = struct.unpack("<II", f.read(8))
        assert chunk_type == 0x4E4F534A, "First chunk is not JSON"
        gltf_json = json.loads(f.read(chunk_len).decode("utf-8"))

    meshes = gltf_json.get("meshes", [])
    materials = gltf_json.get("materials", [])
    images = gltf_json.get("images", [])
    print(f"[GLB VERIFY] path={glb_path} size={size}B meshes={len(meshes)} materials={len(materials)} images={len(images)}")


def main():
    clear_scene()
    img_alb, img_rgh = make_ceramic_textures()
    mat_body, mat_handle, mat_tea = create_materials(img_alb, img_rgh)

    body = build_mug_body(mat_body)
    handle = build_cozy_handle(mat_body)
    tea = build_tea_liquid(mat_tea)
    prop_objs = [body, handle, tea]

    f_min, f_max, f_dims, total_tris = normalize_and_center(prop_objs)
    print(
        f"[BUILD] {PROP_NAME}: tris={total_tris} "
        f"dims=({f_dims.x:.4f}, {f_dims.y:.4f}, {f_dims.z:.4f})m "
        f"base_z={f_min.z:.5f}"
    )

    export_glb(prop_objs, GLB_OUT)
    verify_glb(GLB_OUT)
    render_preview(prop_objs, PREVIEW_OUT)
    print(f"[PREVIEW] rendered={PREVIEW_OUT}")


if __name__ == "__main__":
    main()
