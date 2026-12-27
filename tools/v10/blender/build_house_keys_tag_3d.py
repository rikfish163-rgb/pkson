"""Build house_keys_tag_3d.glb: brass apartment key ring with 2 keys and a stitched cream-linen cloth key tag."""

import json
import math
import os
import struct
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

PROP_NAME = "house_keys_tag_3d"
REPO_ROOT = "/home/dianrobot/pkson"
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", f"{PROP_NAME}.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", f"{PROP_NAME}_preview.png")

TARGET_LONGEST_DIM = 0.21


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_linen_textures():
    """Generate deterministic packed albedo and roughness textures for stitched cream-linen cloth."""
    w, h = 512, 512
    rng = np.random.default_rng(7709)

    u = np.linspace(0.0, 1.0, w, endpoint=False)[None, :]
    v = np.linspace(0.0, 1.0, h, endpoint=False)[:, None]

    # Fine woven linen warp & weft threads
    warp = 0.5 + 0.5 * np.sin(u * 2.0 * math.pi * 110.0)
    weft = 0.5 + 0.5 * np.sin(v * 2.0 * math.pi * 110.0)
    weave = 0.5 * warp + 0.5 * weft
    slub = rng.normal(0.0, 0.018, (h, w)).astype(np.float32)

    # Warm cream-linen base (#E6DEC8-ish in sRGB)
    r = 0.84 + 0.045 * (weave - 0.5) + slub
    g = 0.78 + 0.042 * (weave - 0.5) + slub * 0.9
    b = 0.67 + 0.036 * (weave - 0.5) + slub * 0.8

    # Subtle stitched border around UV perimeter (for the top/bottom faces mapped to [0.05..0.95])
    margin = 0.10
    band = 0.014
    on_horiz = ((np.abs(v - margin) < band) | (np.abs(v - (1.0 - margin)) < band)) & (u > margin - band) & (u < 1.0 - margin + band)
    on_vert = ((np.abs(u - margin) < band) | (np.abs(u - (1.0 - margin)) < band)) & (v > margin - band) & (v < 1.0 - margin + band)

    # Dashed stitch pattern along perimeter
    dash_u = np.sin(u * 2.0 * math.pi * 24.0) > 0.15
    dash_v = np.sin(v * 2.0 * math.pi * 14.0) > 0.15
    stitch = (on_horiz & dash_u) | (on_vert & dash_v)

    # Warm terracotta-ochre thread color for cozy hand-stitched look
    r = np.where(stitch, 0.62, r)
    g = np.where(stitch, 0.36, g)
    b = np.where(stitch, 0.24, b)

    # Roughness: soft matte cloth (0.86), slightly smoother thread (0.70)
    rough = 0.86 + 0.04 * (0.5 - weave) + slub * 0.4
    rough = np.where(stitch, 0.72, rough)
    rough = np.clip(rough, 0.55, 0.95)

    albedo_rgba = np.stack([
        np.clip(r, 0.0, 1.0),
        np.clip(g, 0.0, 1.0),
        np.clip(b, 0.0, 1.0),
        np.ones((h, w), dtype=np.float32),
    ], axis=-1).astype(np.float32)

    rough_rgba = np.stack([rough, rough, rough, np.ones((h, w), dtype=np.float32)], axis=-1).astype(np.float32)

    img_albedo = bpy.data.images.new(f"{PROP_NAME}_linen_albedo", width=w, height=h, alpha=False)
    img_albedo.colorspace_settings.name = "sRGB"
    img_albedo.pixels.foreach_set(albedo_rgba.ravel())
    img_albedo.pack()

    img_rough = bpy.data.images.new(f"{PROP_NAME}_linen_roughness", width=w, height=h, alpha=False)
    img_rough.colorspace_settings.name = "Non-Color"
    img_rough.pixels.foreach_set(rough_rgba.ravel())
    img_rough.pack()

    return img_albedo, img_rough


def create_materials(img_albedo, img_rough):
    # 1. Warm satin brass (ring, house key, grommet)
    mat_brass = bpy.data.materials.new("Warm_Satin_Brass")
    mat_brass.use_nodes = True
    bsdf_b = mat_brass.node_tree.nodes.get("Principled BSDF")
    bsdf_b.inputs["Base Color"].default_value = (0.74, 0.54, 0.22, 1.0)
    bsdf_b.inputs["Metallic"].default_value = 0.92
    bsdf_b.inputs["Roughness"].default_value = 0.28

    # 2. Warm brushed nickel-silver (second key)
    mat_nickel = bpy.data.materials.new("Brushed_Nickel_Silver")
    mat_nickel.use_nodes = True
    bsdf_n = mat_nickel.node_tree.nodes.get("Principled BSDF")
    bsdf_n.inputs["Base Color"].default_value = (0.68, 0.66, 0.61, 1.0)
    bsdf_n.inputs["Metallic"].default_value = 0.92
    bsdf_n.inputs["Roughness"].default_value = 0.31

    # 3. Stitched cream-linen cloth
    mat_linen = bpy.data.materials.new("Stitched_Cream_Linen")
    mat_linen.use_nodes = True
    nt = mat_linen.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.35
        bsdf.inputs["Sheen Roughness"].default_value = 0.55

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_alb = nt.nodes.new("ShaderNodeTexImage")
    tex_alb.image = img_albedo
    tex_rgh = nt.nodes.new("ShaderNodeTexImage")
    tex_rgh.image = img_rough

    nt.links.new(tex_coord.outputs["UV"], tex_alb.inputs["Vector"])
    nt.links.new(tex_coord.outputs["UV"], tex_rgh.inputs["Vector"])
    nt.links.new(tex_alb.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex_rgh.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # 4. Small terracotta fabric accent loop
    mat_accent = bpy.data.materials.new("Terracotta_Cloth_Loop")
    mat_accent.use_nodes = True
    bsdf_a = mat_accent.node_tree.nodes.get("Principled BSDF")
    bsdf_a.inputs["Base Color"].default_value = (0.48, 0.20, 0.12, 1.0)
    bsdf_a.inputs["Roughness"].default_value = 0.85

    return mat_brass, mat_nickel, mat_linen, mat_accent


def build_split_ring(mat_brass):
    """Build a realistic double-coil split brass key ring resting flat at Z ~ 0.0028."""
    bm = bmesh.new()
    major_r = 0.0155
    wire_r = 0.00145
    turns = 1.85
    steps = 72
    ring_segs = 12

    rings = []
    for i in range(steps + 1):
        t = i / steps
        ang = t * turns * 2.0 * math.pi
        # Helical offset in Z so the two coils stack cleanly
        z_off = (t - 0.5) * wire_r * 1.95
        center = Vector((major_r * math.cos(ang), major_r * math.sin(ang), z_off))
        radial = Vector((math.cos(ang), math.sin(ang), 0.0))
        up = Vector((0.0, 0.0, 1.0))

        # Slight chamfer taper at the very tips of the split wire
        tip_scale = 1.0
        if i == 0 or i == steps:
            tip_scale = 0.65

        ring_v = []
        for s in range(ring_segs):
            sa = (2.0 * math.pi * s) / ring_segs
            pt = center + (radial * math.cos(sa) + up * math.sin(sa)) * (wire_r * tip_scale)
            ring_v.append(bm.verts.new(pt))
        rings.append(ring_v)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(ring_segs):
            sn = (s + 1) % ring_segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    bm.faces.new(reversed(rings[0]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(f"{PROP_NAME}_RingMesh")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True

    obj = bpy.data.objects.new(f"{PROP_NAME}_Ring", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_brass)
    obj.location = (0.0, 0.0, 0.0029)
    return obj


def build_key_mesh(name, mat, bow_rx, bow_ry, blade_len, blade_w, thickness, teeth_profile):
    """Build a detailed beveled key with punched keyring hole, grooved blade, and bitting teeth."""
    bm = bmesh.new()

    # Bow (head) centered at (-bow_rx * 0.85, 0) with hole near (-bow_rx * 1.45, 0)
    # Build bow as a 2D ring around the keyring hole
    hole_cx = -bow_rx * 1.35
    hole_r = 0.0032
    bow_cx = -bow_rx * 0.85

    segs = 28
    outer_pts = []
    inner_pts = []
    for s in range(segs):
        ang = (2.0 * math.pi * s) / segs
        ox = bow_cx + bow_rx * math.cos(ang)
        oy = bow_ry * math.sin(ang)
        outer_pts.append((ox, oy))
        ix = hole_cx + hole_r * math.cos(ang)
        iy = hole_r * math.sin(ang)
        inner_pts.append((ix, iy))

    half_t = thickness * 0.5
    top_outer = [bm.verts.new((x, y, half_t)) for (x, y) in outer_pts]
    bot_outer = [bm.verts.new((x, y, -half_t)) for (x, y) in outer_pts]
    top_inner = [bm.verts.new((x, y, half_t)) for (x, y) in inner_pts]
    bot_inner = [bm.verts.new((x, y, -half_t)) for (x, y) in inner_pts]

    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((top_inner[s], top_outer[s], top_outer[sn], top_inner[sn]))
        bm.faces.new((bot_outer[s], bot_inner[s], bot_inner[sn], bot_outer[sn]))
        bm.faces.new((bot_outer[s], bot_outer[sn], top_outer[sn], top_outer[s]))
        bm.faces.new((top_inner[s], top_inner[sn], bot_inner[sn], bot_inner[s]))

    # Blade extending from x = 0.0 to x = blade_len along +X
    # Top edge at y = +blade_w/2, bottom edge has bitting teeth_profile [(x_frac, y_val), ...]
    n_pts = len(teeth_profile)
    blade_top_t = []
    blade_top_b = []
    blade_bot_t = []
    blade_bot_b = []
    for xf, y_bot in teeth_profile:
        x = xf * blade_len
        y_top = blade_w * 0.5
        blade_top_t.append(bm.verts.new((x, y_top, half_t * 0.85)))
        blade_top_b.append(bm.verts.new((x, y_top, -half_t * 0.85)))
        blade_bot_t.append(bm.verts.new((x, y_bot, half_t * 0.85)))
        blade_bot_b.append(bm.verts.new((x, y_bot, -half_t * 0.85)))

    for i in range(n_pts - 1):
        bm.faces.new((blade_bot_t[i], blade_bot_t[i + 1], blade_top_t[i + 1], blade_top_t[i]))
        bm.faces.new((blade_top_b[i], blade_top_b[i + 1], blade_bot_b[i + 1], blade_bot_b[i]))
        bm.faces.new((blade_top_b[i], blade_top_t[i], blade_top_t[i + 1], blade_top_b[i + 1]))
        bm.faces.new((blade_bot_t[i], blade_bot_b[i], blade_bot_b[i + 1], blade_bot_t[i + 1]))

    # Cap blade root and tip
    bm.faces.new((blade_bot_b[0], blade_bot_t[0], blade_top_t[0], blade_top_b[0]))
    bm.faces.new((blade_top_b[-1], blade_top_t[-1], blade_bot_t[-1], blade_bot_b[-1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Bevel edges subtly for crisp metallic specular catchlights
    bmesh.ops.bevel(
        bm,
        geom=bm.edges[:],
        offset=0.00022,
        segments=2,
        affect="EDGES",
        clamp_overlap=True,
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(f"{PROP_NAME}_{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True

    obj = bpy.data.objects.new(f"{PROP_NAME}_{name}", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def build_linen_tag(mat_linen, mat_brass, mat_accent):
    """Build a softly pillowed stitched cream-linen cloth key tag with brass grommet & loop."""
    # Tag dimensions: ~0.056 m long x 0.030 m wide x 0.0065 m thick
    L = 0.056
    W = 0.030
    T = 0.0062

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # Build a 10x6 grid for top and bottom faces so we can give it a cozy plump pillow bulge
    nx, ny = 12, 8
    top_grid = []
    bot_grid = []
    for iy in range(ny + 1):
        row_t = []
        row_b = []
        v_norm = iy / ny
        y = (v_norm - 0.5) * W
        for ix in range(nx + 1):
            u_norm = ix / nx
            x = u_norm * L
            # Rounded corner inset
            dx_edge = min(u_norm, 1.0 - u_norm)
            dy_edge = min(v_norm, 1.0 - v_norm)
            pillow = math.sin(math.pi * u_norm) ** 0.55 * math.sin(math.pi * v_norm) ** 0.55
            z_half = 0.0014 + (T * 0.5 - 0.0014) * pillow
            row_t.append(bm.verts.new((x, y, z_half)))
            row_b.append(bm.verts.new((x, y, -z_half)))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for iy in range(ny):
        for ix in range(nx):
            u0, u1 = ix / nx, (ix + 1) / nx
            v0, v1 = iy / ny, (iy + 1) / ny
            ft = bm.faces.new((top_grid[iy][ix], top_grid[iy][ix + 1], top_grid[iy + 1][ix + 1], top_grid[iy + 1][ix]))
            ft.loops[0][uv_layer].uv = (u0, v0)
            ft.loops[1][uv_layer].uv = (u1, v0)
            ft.loops[2][uv_layer].uv = (u1, v1)
            ft.loops[3][uv_layer].uv = (u0, v1)

            fb = bm.faces.new((bot_grid[iy][ix + 1], bot_grid[iy][ix], bot_grid[iy + 1][ix], bot_grid[iy + 1][ix + 1]))
            fb.loops[0][uv_layer].uv = (u1, v0)
            fb.loops[1][uv_layer].uv = (u0, v0)
            fb.loops[2][uv_layer].uv = (u0, v1)
            fb.loops[3][uv_layer].uv = (u1, v1)

    # Stitch perimeter side walls
    for ix in range(nx):
        f1 = bm.faces.new((bot_grid[0][ix], bot_grid[0][ix + 1], top_grid[0][ix + 1], top_grid[0][ix]))
        f2 = bm.faces.new((top_grid[ny][ix], top_grid[ny][ix + 1], bot_grid[ny][ix + 1], bot_grid[ny][ix]))
        for f in (f1, f2):
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)
    for iy in range(ny):
        f1 = bm.faces.new((top_grid[iy][0], top_grid[iy + 1][0], bot_grid[iy + 1][0], bot_grid[iy][0]))
        f2 = bm.faces.new((bot_grid[iy][nx], bot_grid[iy + 1][nx], top_grid[iy + 1][nx], top_grid[iy][nx]))
        for f in (f1, f2):
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{PROP_NAME}_TagMesh")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True

    tag_obj = bpy.data.objects.new(f"{PROP_NAME}_Tag", mesh)
    bpy.context.collection.objects.link(tag_obj)
    tag_obj.data.materials.append(mat_linen)

    # Brass grommet at x = 0.0065, y = 0.0
    bm_g = bmesh.new()
    bmesh.ops.create_uvsphere(bm_g, u_segments=20, v_segments=10, radius=0.0036)
    for v in bm_g.verts:
        v.co.z *= 0.45
    # Punch inner look via torus-like ring: replace with torus
    bm_g.free()

    bm_g = bmesh.new()
    g_major = 0.0034
    g_minor = 0.0012
    g_segs = 24
    g_rsegs = 10
    g_rings = []
    for i in range(g_segs):
        ang = (2.0 * math.pi * i) / g_segs
        c = Vector((g_major * math.cos(ang), g_major * math.sin(ang), 0.0))
        rad = Vector((math.cos(ang), math.sin(ang), 0.0))
        up = Vector((0.0, 0.0, 1.0))
        rv = []
        for s in range(g_rsegs):
            sa = (2.0 * math.pi * s) / g_rsegs
            rv.append(bm_g.verts.new(c + (rad * math.cos(sa) + up * math.sin(sa)) * g_minor))
        g_rings.append(rv)
    for i in range(g_segs):
        r0 = g_rings[i]
        r1 = g_rings[(i + 1) % g_segs]
        for s in range(g_rsegs):
            sn = (s + 1) % g_rsegs
            bm_g.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bmesh.ops.recalc_face_normals(bm_g, faces=bm_g.faces)
    mesh_g = bpy.data.meshes.new(f"{PROP_NAME}_GrommetMesh")
    bm_g.to_mesh(mesh_g)
    bm_g.free()
    for p in mesh_g.polygons:
        p.use_smooth = True

    grommet_obj = bpy.data.objects.new(f"{PROP_NAME}_Grommet", mesh_g)
    bpy.context.collection.objects.link(grommet_obj)
    grommet_obj.data.materials.append(mat_brass)
    grommet_obj.location = (0.0068, 0.0, 0.0018)
    grommet_obj.scale = (1.0, 1.0, 1.9)

    # Small folded terracotta cloth accent tab tucked into the far right seam
    bm_a = bmesh.new()
    bmesh.ops.create_cube(bm_a, size=1.0)
    bmesh.ops.scale(bm_a, vec=(0.008, 0.011, 0.0026), verts=bm_a.verts)
    bmesh.ops.bevel(bm_a, geom=bm_a.edges[:], offset=0.0008, segments=2, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm_a, faces=bm_a.faces)
    mesh_a = bpy.data.meshes.new(f"{PROP_NAME}_AccentTabMesh")
    bm_a.to_mesh(mesh_a)
    bm_a.free()
    for p in mesh_a.polygons:
        p.use_smooth = True

    accent_obj = bpy.data.objects.new(f"{PROP_NAME}_AccentTab", mesh_a)
    bpy.context.collection.objects.link(accent_obj)
    accent_obj.data.materials.append(mat_accent)
    accent_obj.location = (L + 0.002, 0.007, 0.0)

    # Small brass connector link from grommet to key ring
    bm_l = bmesh.new()
    l_major = 0.0060
    l_minor = 0.0011
    l_rings = []
    for i in range(20):
        ang = (2.0 * math.pi * i) / 20
        c = Vector((l_major * math.cos(ang), 0.0, l_major * math.sin(ang)))
        rad = Vector((math.cos(ang), 0.0, math.sin(ang)))
        side = Vector((0.0, 1.0, 0.0))
        rv = []
        for s in range(10):
            sa = (2.0 * math.pi * s) / 10
            rv.append(bm_l.verts.new(c + (rad * math.cos(sa) + side * math.sin(sa)) * l_minor))
        l_rings.append(rv)
    for i in range(20):
        r0, r1 = l_rings[i], l_rings[(i + 1) % 20]
        for s in range(10):
            sn = (s + 1) % 10
            bm_l.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bmesh.ops.recalc_face_normals(bm_l, faces=bm_l.faces)
    mesh_l = bpy.data.meshes.new(f"{PROP_NAME}_LinkMesh")
    bm_l.to_mesh(mesh_l)
    bm_l.free()
    for p in mesh_l.polygons:
        p.use_smooth = True

    link_obj = bpy.data.objects.new(f"{PROP_NAME}_Link", mesh_l)
    bpy.context.collection.objects.link(link_obj)
    link_obj.data.materials.append(mat_brass)
    link_obj.location = (0.001, 0.0, 0.0018)

    return [tag_obj, grommet_obj, accent_obj, link_obj]


def apply_object_transforms(objs):
    """Bake each object's location/rotation/scale into its mesh vertices."""
    bpy.context.view_layer.update()
    for obj in objs:
        obj.data.transform(obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
        obj.data.update()


def normalize_and_center(objs):
    """Scale uniformly to TARGET_LONGEST_DIM, center on X/Y, and rest base on Z=0."""
    min_v = Vector((float("inf"), float("inf"), float("inf")))
    max_v = Vector((float("-inf"), float("-inf"), float("-inf")))

    for obj in objs:
        for v in obj.data.vertices:
            min_v.x = min(min_v.x, v.co.x)
            min_v.y = min(min_v.y, v.co.y)
            min_v.z = min(min_v.z, v.co.z)
            max_v.x = max(max_v.x, v.co.x)
            max_v.y = max(max_v.y, v.co.y)
            max_v.z = max(max_v.z, v.co.z)

    dims = max_v - min_v
    longest = max(dims.x, dims.y, dims.z)
    scale_factor = TARGET_LONGEST_DIM / longest

    cx = 0.5 * (min_v.x + max_v.x)
    cy = 0.5 * (min_v.y + max_v.y)
    base_z = min_v.z

    mat = Matrix.Scale(scale_factor, 4) @ Matrix.Translation(Vector((-cx, -cy, -base_z)))
    for obj in objs:
        obj.data.transform(mat)
        obj.data.update()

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

    return final_min, final_max, final_max - final_min, total_tris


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


def render_preview(preview_path):
    os.makedirs(os.path.dirname(preview_path), exist_ok=True)

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    mat_floor = bpy.data.materials.new("Preview_Tabletop")
    mat_floor.use_nodes = True
    bsdf_f = mat_floor.node_tree.nodes.get("Principled BSDF")
    bsdf_f.inputs["Base Color"].default_value = (0.31, 0.24, 0.18, 1.0)
    bsdf_f.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(mat_floor)

    world = bpy.data.worlds.new("WarmStudio")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.9

    bpy.ops.object.light_add(type="AREA", location=(0.30, -0.30, 0.40))
    key = bpy.context.active_object
    key.data.energy = 14.0
    key.data.size = 0.35
    key.data.color = (1.0, 0.78, 0.56)
    key.rotation_euler = (Vector((0.0, 0.0, 0.0)) - key.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(-0.34, -0.18, 0.28))
    fill = bpy.context.active_object
    fill.data.energy = 5.0
    fill.data.size = 0.45
    fill.data.color = (0.95, 0.88, 0.80)
    fill.rotation_euler = (Vector((0.0, 0.0, 0.0)) - fill.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(0.0, 0.35, 0.32))
    rim = bpy.context.active_object
    rim.data.energy = 7.0
    rim.data.size = 0.28
    rim.data.color = (1.0, 0.85, 0.68)
    rim.rotation_euler = (Vector((0.0, 0.0, 0.0)) - rim.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.camera_add(location=(0.06, -0.22, 0.24))
    cam = bpy.context.active_object
    cam.data.lens = 50.0
    cam.rotation_euler = (Vector((0.0, 0.0, 0.005)) - cam.location).to_track_quat("-Z", "Y").to_euler()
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

    print(
        f"[GLB VERIFY] path={glb_path} size={size}B "
        f"meshes={len(gltf_json.get('meshes', []))} "
        f"materials={len(gltf_json.get('materials', []))} "
        f"images={len(gltf_json.get('images', []))}"
    )


def main():
    clear_scene()
    img_alb, img_rgh = make_linen_textures()
    mat_brass, mat_nickel, mat_linen, mat_accent = create_materials(img_alb, img_rgh)

    ring = build_split_ring(mat_brass)

    # Key 1: Brass apartment cylinder key
    teeth_brass = [
        (0.00, -0.0038),
        (0.18, -0.0038),
        (0.24, -0.0018),
        (0.32, -0.0036),
        (0.42, -0.0014),
        (0.54, -0.0039),
        (0.66, -0.0020),
        (0.76, -0.0037),
        (0.88, -0.0022),
        (0.96, -0.0010),
        (1.00, 0.0005),
    ]
    key1 = build_key_mesh("BrassKey", mat_brass, 0.0115, 0.0105, 0.036, 0.0076, 0.0022, teeth_brass)
    # Position Key 1 so its hole loops onto the brass ring and fans out to -X / -Y
    key1.rotation_euler = Euler((0.0, -0.06, math.radians(-148.0)), "XYZ")
    key1.location = (-0.025, -0.016, 0.0038)

    # Key 2: Brushed nickel-silver mailbox / security key
    teeth_nickel = [
        (0.00, -0.0034),
        (0.22, -0.0034),
        (0.30, -0.0020),
        (0.45, -0.0033),
        (0.60, -0.0016),
        (0.75, -0.0034),
        (0.92, -0.0022),
        (1.00, 0.0004),
    ]
    key2 = build_key_mesh("NickelKey", mat_nickel, 0.0098, 0.0092, 0.031, 0.0068, 0.0020, teeth_nickel)
    key2.rotation_euler = Euler((0.02, -0.08, math.radians(-105.0)), "XYZ")
    key2.location = (-0.008, -0.028, 0.0046)

    # Linen cloth key tag + grommet + accent tab + brass link fanning toward +X / +Y
    tag_parts = build_linen_tag(mat_linen, mat_brass, mat_accent)
    tag_rot = Euler((0.0, 0.0, math.radians(18.0)), "XYZ")
    tag_offset = Vector((0.016, 0.004, 0.0032))
    for tp in tag_parts:
        tp.location = tag_rot.to_matrix() @ tp.location + tag_offset
        tp.rotation_euler = tag_rot

    prop_objs = [ring, key1, key2] + tag_parts
    apply_object_transforms(prop_objs)
    f_min, f_max, f_dims, total_tris = normalize_and_center(prop_objs)
    print(
        f"[BUILD] {PROP_NAME}: tris={total_tris} "
        f"dims=({f_dims.x:.4f}, {f_dims.y:.4f}, {f_dims.z:.4f})m "
        f"base_z={f_min.z:.5f}"
    )

    export_glb(prop_objs, GLB_OUT)
    verify_glb(GLB_OUT)
    render_preview(PREVIEW_OUT)
    print(f"[PREVIEW] rendered={PREVIEW_OUT}")


if __name__ == "__main__":
    main()
