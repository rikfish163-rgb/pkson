"""Deterministic Blender 4.5.18 LTS builder for `bamboo_steamer_3d`.

Generates:
  - /home/dianrobot/pkson/game/assets/models/v10/bamboo_steamer_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/bamboo_steamer_3d_preview.png

Usage:
  blender --background --python /home/dianrobot/pkson/tools/v10/blender/build_bamboo_steamer_3d.py
"""

import json
import math
import os
import struct
import numpy as np
import bpy
import bmesh
from mathutils import Vector

REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/bamboo_steamer_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/bamboo_steamer_3d_preview.png")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs():
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def set_smooth_with_auto_normals(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def make_image_from_array(name, rgba_array):
    h, w, _ = rgba_array.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=False, float_buffer=False)
    img.pixels.foreach_set(rgba_array.ravel())
    img.pack()
    return img


def create_bamboo_wall_texture():
    """Warm honeyed bent-bamboo strip texture with longitudinal fibers."""
    w, h = 512, 512
    rng = np.random.default_rng(19)
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    tex = np.zeros((h, w, 4), dtype=np.float32)
    tex[..., 0] = 0.78
    tex[..., 1] = 0.62
    tex[..., 2] = 0.39
    tex[..., 3] = 1.0

    # Horizontal bent-bamboo fibers along U + subtle vertical join shading
    fibers = 0.032 * np.sin(v * 130.0 + rng.uniform(0, 6.28, (h, 1)))
    fibers = fibers + 0.016 * np.sin(v * 290.0 + u * 6.0)
    # Subtle warm darkened seam lines
    seam = np.exp(-((u - 0.12) / 0.008) ** 2) + np.exp(-((u - 0.62) / 0.008) ** 2)
    tex[..., 0] += fibers - seam * 0.10
    tex[..., 1] += fibers * 0.85 - seam * 0.09
    tex[..., 2] += fibers * 0.65 - seam * 0.07

    np.clip(tex, 0.0, 1.0, out=tex)
    return make_image_from_array("BambooWallTex", tex)


def create_woven_rattan_texture():
    """Warm golden-tan woven bamboo herringbone/cross-weave texture for lid & braided rim."""
    w, h = 512, 512
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    # Interlaced over-under weave pattern
    freq = 28.0
    gu = u * freq
    gv = v * freq
    cell_u = np.floor(gu).astype(np.int32)
    cell_v = np.floor(gv).astype(np.int32)
    fu = gu - cell_u
    fv = gv - cell_v

    is_horiz = ((cell_u + cell_v) % 2) == 0
    # Soft pillow shading across each woven strip
    shade_h = 0.82 + 0.18 * np.sin(fv * math.pi) * (0.85 + 0.15 * np.sin(fu * math.pi))
    shade_v = 0.78 + 0.22 * np.sin(fu * math.pi) * (0.85 + 0.15 * np.sin(fv * math.pi))
    shade = np.where(is_horiz, shade_h, shade_v)

    # Slight warm hue variation between warp & weft strips
    tex = np.zeros((h, w, 4), dtype=np.float32)
    base_h = np.array([0.80, 0.63, 0.39], dtype=np.float32)
    base_v = np.array([0.72, 0.54, 0.32], dtype=np.float32)
    for c in range(3):
        tex[..., c] = np.where(is_horiz, base_h[c], base_v[c]) * shade
    tex[..., 3] = 1.0
    np.clip(tex, 0.0, 1.0, out=tex)
    return make_image_from_array("WovenRattanTex", tex)


def make_pbr_material(name, base_color=None, image=None, roughness=0.55, metallic=0.0, specular=0.42):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular

    if image is not None:
        tex_node = nt.nodes.new("ShaderNodeTexImage")
        tex_node.image = image
        nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    elif base_color is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def spin_profile(name, profile, n_seg=40, mat=None, u_scale=1.0, v_scale=1.0):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n_prof = len(profile)

    rings = []
    for r, z in profile:
        if r == 0.0:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            ring = []
            for s in range(n_seg):
                ang = 2.0 * math.pi * s / n_seg
                ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
            rings.append(ring)

    for i in range(n_prof - 1):
        r0, r1 = rings[i], rings[i + 1]
        v0 = (i / (n_prof - 1)) * v_scale
        v1 = ((i + 1) / (n_prof - 1)) * v_scale
        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                f = bm.faces.new((c, r1[sn], r1[s]))
                f.loops[0][uv_layer].uv = (((s + 0.5) / n_seg) * u_scale, v0)
                f.loops[1][uv_layer].uv = (((s + 1) / n_seg) * u_scale, v1)
                f.loops[2][uv_layer].uv = ((s / n_seg) * u_scale, v1)
        elif len(r0) > 1 and len(r1) == 1:
            c = r1[0]
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                f = bm.faces.new((r0[s], r0[sn], c))
                f.loops[0][uv_layer].uv = ((s / n_seg) * u_scale, v0)
                f.loops[1][uv_layer].uv = (((s + 1) / n_seg) * u_scale, v0)
                f.loops[2][uv_layer].uv = (((s + 0.5) / n_seg) * u_scale, v1)
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.loops[0][uv_layer].uv = ((s / n_seg) * u_scale, v0)
                f.loops[1][uv_layer].uv = (((s + 1) / n_seg) * u_scale, v0)
                f.loops[2][uv_layer].uv = (((s + 1) / n_seg) * u_scale, v1)
                f.loops[3][uv_layer].uv = ((s / n_seg) * u_scale, v1)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)
    set_smooth_with_auto_normals(obj)
    return obj


def build_braided_ring(name, major_r, z_center, minor_r_x, minor_r_z, mat, n_seg=44, n_tube=10):
    """Build a subtly twisted/braided rattan binding band around the steamer."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rings = []
    for s in range(n_seg):
        u = s / n_seg
        ang = 2.0 * math.pi * u
        ca, sa = math.cos(ang), math.sin(ang)
        # Subtle braided undulation
        braid_r = 0.00055 * math.sin(ang * 22.0)
        ring = []
        for t in range(n_tube):
            v = t / n_tube
            tang = 2.0 * math.pi * v
            r_local = major_r + braid_r + minor_r_x * math.cos(tang)
            z_local = z_center + minor_r_z * math.sin(tang)
            ring.append(bm.verts.new((r_local * ca, r_local * sa, z_local)))
        rings.append(ring)

    for s in range(n_seg):
        sn = (s + 1) % n_seg
        r0, r1 = rings[s], rings[sn]
        for t in range(n_tube):
            tn = (t + 1) % n_tube
            f = bm.faces.new((r0[t], r1[t], r1[tn], r0[tn]))
            f.loops[0][uv_layer].uv = (s / n_seg * 4.0, t / n_tube)
            f.loops[1][uv_layer].uv = ((s + 1) / n_seg * 4.0, t / n_tube)
            f.loops[2][uv_layer].uv = ((s + 1) / n_seg * 4.0, (t + 1) / n_tube)
            f.loops[3][uv_layer].uv = (s / n_seg * 4.0, (t + 1) / n_tube)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_with_auto_normals(obj)
    return obj


def build_lid_slats_and_top(mat_woven, mat_bamboo):
    """Build slightly domed woven lid top with decorative bamboo slats across the top."""
    # Planar UV-mapped domed disc so the woven herringbone texture looks authentic on top
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n_seg = 40
    n_rings = 6
    max_r = 0.098
    z_edge = 0.088
    z_peak = 0.0965

    center = bm.verts.new((0.0, 0.0, z_peak))
    rings = []
    for ri in range(1, n_rings + 1):
        frac = ri / n_rings
        r = max_r * frac
        z = z_edge + (z_peak - z_edge) * math.cos(frac * math.pi * 0.5)
        ring = []
        for s in range(n_seg):
            ang = 2.0 * math.pi * s / n_seg
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    def planar_uv(co):
        return (0.5 + co.x / (2.0 * max_r), 0.5 + co.y / (2.0 * max_r))

    for s in range(n_seg):
        sn = (s + 1) % n_seg
        f = bm.faces.new((center, rings[0][s], rings[0][sn]))
        for lp in f.loops:
            lp[uv_layer].uv = planar_uv(lp.vert.co)

    for ri in range(n_rings - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for s in range(n_seg):
            sn = (s + 1) % n_seg
            f = bm.faces.new((r0[s], r1[s], r1[sn], r0[sn]))
            for lp in f.loops:
                lp[uv_layer].uv = planar_uv(lp.vert.co)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SteamerLidTopMesh")
    bm.to_mesh(mesh)
    bm.free()
    top_obj = bpy.data.objects.new("SteamerLidTop", mesh)
    bpy.context.collection.objects.link(top_obj)
    top_obj.data.materials.append(mat_woven)
    set_smooth_with_auto_normals(top_obj)

    # 7 curved recessed/raised bamboo slats resting neatly across the lid surface
    slat_offsets = [-0.072, -0.048, -0.024, 0.0, 0.024, 0.048, 0.072]
    slat_objs = []
    for idx, y_off in enumerate(slat_offsets):
        half_len = math.sqrt(max(0.0, (max_r - 0.005) ** 2 - y_off * y_off))
        if half_len < 0.015:
            continue
        bm_s = bmesh.new()
        uv_s = bm_s.loops.layers.uv.new("UVMap")
        n_x = 9
        w_half = 0.0055
        thick = 0.0022
        top_r, bot_r = [], []
        for i in range(n_x):
            t = i / (n_x - 1)
            x = -half_len + t * 2.0 * half_len
            rad = math.hypot(x, y_off)
            frac = min(1.0, rad / max_r)
            z_surf = z_edge + (z_peak - z_edge) * math.cos(frac * math.pi * 0.5)
            v_tl = bm_s.verts.new((x, y_off - w_half, z_surf + thick))
            v_tr = bm_s.verts.new((x, y_off + w_half, z_surf + thick))
            v_bl = bm_s.verts.new((x, y_off - w_half, z_surf - 0.0005))
            v_br = bm_s.verts.new((x, y_off + w_half, z_surf - 0.0005))
            top_r.append((v_tl, v_tr, t))
            bot_r.append((v_bl, v_br, t))

        for i in range(n_x - 1):
            tl0, tr0, t0 = top_r[i]
            tl1, tr1, t1 = top_r[i + 1]
            bl0, br0, _ = bot_r[i]
            bl1, br1, _ = bot_r[i + 1]
            for verts in [
                (tl0, tr0, tr1, tl1),
                (tl0, tl1, bl1, bl0),
                (tr0, br0, br1, tr1),
            ]:
                f = bm_s.faces.new(verts)
                for lp in f.loops:
                    lp[uv_s].uv = (t0, 0.5)

        bmesh.ops.recalc_face_normals(bm_s, faces=bm_s.faces)
        m_s = bpy.data.meshes.new(f"LidSlat_{idx}Mesh")
        bm_s.to_mesh(m_s)
        bm_s.free()
        o_s = bpy.data.objects.new(f"LidSlat_{idx}", m_s)
        bpy.context.collection.objects.link(o_s)
        slat_objs.append(o_s)

    bpy.ops.object.select_all(action="DESELECT")
    for o in slat_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = slat_objs[0]
    bpy.ops.object.join()
    joined_slats = bpy.context.active_object
    joined_slats.name = "SteamerLidSlats"
    joined_slats.data.materials.append(mat_bamboo)
    set_smooth_with_auto_normals(joined_slats)
    return top_obj, joined_slats


def build_lid_handle(mat_rattan):
    """Build arched braided bamboo handle on top of the steamer lid."""
    n_pts = 17
    span = 0.068
    z_base = 0.094
    z_arch = 0.024

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n_sides = 10
    rings = []

    pts = []
    for i in range(n_pts):
        t = i / (n_pts - 1)
        x = (t - 0.5) * span
        z = z_base + z_arch * math.sin(t * math.pi)
        pts.append((x, z, t))

    for i, (px, pz, t) in enumerate(pts):
        if i == 0:
            tx, tz = pts[1][0] - px, pts[1][1] - pz
        elif i == len(pts) - 1:
            tx, tz = px - pts[i - 1][0], pz - pts[i - 1][1]
        else:
            tx, tz = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        t_len = math.hypot(tx, tz)
        nx, nz = -tz / t_len, tx / t_len

        rx_rad = 0.0042
        ry_rad = 0.0062
        ring = []
        for s in range(n_sides):
            ang = 2.0 * math.pi * s / n_sides
            ca, sa = math.cos(ang), math.sin(ang)
            ring.append(bm.verts.new((px + rx_rad * ca * nx, ry_rad * sa, pz + rx_rad * ca * nz)))
        rings.append((ring, t))

    for i in range(len(rings) - 1):
        r0, t0 = rings[i]
        r1, t1 = rings[i + 1]
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.loops[0][uv_layer].uv = (s / n_sides, t0 * 3.0)
            f.loops[1][uv_layer].uv = ((s + 1) / n_sides, t0 * 3.0)
            f.loops[2][uv_layer].uv = ((s + 1) / n_sides, t1 * 3.0)
            f.loops[3][uv_layer].uv = (s / n_sides, t1 * 3.0)

    bm.faces.new(list(reversed(rings[0][0])))
    bm.faces.new(rings[-1][0])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("SteamerLidHandleMesh")
    bm.to_mesh(mesh)
    bm.free()

    handle = bpy.data.objects.new("SteamerLidHandle", mesh)
    bpy.context.collection.objects.link(handle)
    handle.data.materials.append(mat_rattan)
    set_smooth_with_auto_normals(handle)
    return handle


def setup_preview_scene_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PREVIEW_PATH

    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "_PreviewGround"
    mat_ground = make_pbr_material("PreviewWoodGround", base_color=(0.34, 0.25, 0.18), roughness=0.72)
    ground.data.materials.append(mat_ground)

    key_data = bpy.data.lights.new(name="WarmKeyLight", type="AREA")
    key_data.energy = 19.0
    key_data.color = (1.0, 0.80, 0.56)
    key_data.size = 0.45
    key_obj = bpy.data.objects.new("WarmKeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.38, -0.42, 0.50)

    fill_data = bpy.data.lights.new(name="WarmFillLight", type="AREA")
    fill_data.energy = 6.5
    fill_data.color = (0.95, 0.86, 0.76)
    fill_data.size = 0.65
    fill_obj = bpy.data.objects.new("WarmFillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.45, -0.25, 0.36)

    rim_data = bpy.data.lights.new(name="WarmRimLight", type="AREA")
    rim_data.energy = 9.0
    rim_data.color = (1.0, 0.84, 0.62)
    rim_data.size = 0.35
    rim_obj = bpy.data.objects.new("WarmRimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.15, 0.45, 0.38)

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.16, 0.13, 0.10, 1.0)
        bg.inputs["Strength"].default_value = 0.9

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.25, -0.30, 0.23)
    scene.camera = cam_obj

    target = Vector((0.0, 0.0, 0.058))
    for o in (key_obj, fill_obj, rim_obj, cam_obj):
        direction = target - o.location
        o.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    bpy.ops.render.render(write_still=True)

    for o in (ground, key_obj, fill_obj, rim_obj, cam_obj):
        bpy.data.objects.remove(o, do_unlink=True)


def export_glb(prop_objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in prop_objects:
        o.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
        export_texcoords=True,
    )


def verify_glb(path):
    with open(path, "rb") as f:
        data = f.read()

    magic, version, total_len = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert total_len == len(data), f"Length mismatch: {total_len} vs {len(data)}"

    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    assert chunk_type == 0x4E4F534A, "First chunk is not JSON"
    gltf_json = json.loads(data[20 : 20 + chunk_len].decode("utf-8"))

    accessors = gltf_json.get("accessors", [])
    total_tris = 0
    for mesh in gltf_json.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if "indices" in prim:
                total_tris += accessors[prim["indices"]]["count"] // 3
            else:
                total_tris += accessors[prim["attributes"]["POSITION"]]["count"] // 3

    return {
        "file_size_bytes": len(data),
        "meshes": len(gltf_json.get("meshes", [])),
        "materials": len(gltf_json.get("materials", [])),
        "images": len(gltf_json.get("images", [])),
        "triangles": total_tris,
    }


def main():
    clear_scene()
    ensure_dirs()

    bamboo_tex = create_bamboo_wall_texture()
    woven_tex = create_woven_rattan_texture()

    mat_bamboo = make_pbr_material("NaturalBambooWall", image=bamboo_tex, roughness=0.58, specular=0.38)
    mat_woven = make_pbr_material("WovenBambooRattan", image=woven_tex, roughness=0.64, specular=0.35)
    mat_rattan_trim = make_pbr_material("BraidedRattanTrim", image=woven_tex, roughness=0.60, specular=0.38)

    # Lower bamboo steamer basket resting cleanly on Z=0
    basket_profile = [
        (0.000, 0.008),
        (0.094, 0.008),
        (0.095, 0.000),
        (0.101, 0.000),
        (0.103, 0.002),
        (0.103, 0.062),
        (0.100, 0.064),
        (0.096, 0.064),
        (0.095, 0.056),
        (0.095, 0.012),
        (0.000, 0.012),
    ]
    spin_profile("SteamerBasket", basket_profile, n_seg=44, mat=mat_bamboo, u_scale=2.0, v_scale=1.0)

    # Lid outer bamboo wall seated over the basket
    lid_wall_profile = [
        (0.098, 0.060),
        (0.1045, 0.060),
        (0.1055, 0.062),
        (0.1055, 0.088),
        (0.101, 0.091),
        (0.097, 0.088),
        (0.097, 0.062),
        (0.098, 0.060),
    ]
    spin_profile("SteamerLidWall", lid_wall_profile, n_seg=44, mat=mat_bamboo, u_scale=2.0, v_scale=1.0)

    # Woven lid dome + bamboo slats + arched braided handle
    build_lid_slats_and_top(mat_woven, mat_bamboo)
    build_lid_handle(mat_rattan_trim)

    # 3 braided rattan binding bands (bottom basket, upper basket, lid rim collar)
    build_braided_ring("BasketBottomBand", major_r=0.1032, z_center=0.010, minor_r_x=0.0028, minor_r_z=0.0042, mat=mat_rattan_trim)
    build_braided_ring("BasketUpperBand", major_r=0.1032, z_center=0.051, minor_r_x=0.0028, minor_r_z=0.0042, mat=mat_rattan_trim)
    build_braided_ring("LidBraidedRim", major_r=0.1055, z_center=0.0885, minor_r_x=0.0045, minor_r_z=0.0052, mat=mat_rattan_trim)

    prop_objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]

    # Verify bounds
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for o in prop_objects:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, wc.x)
            min_co.y = min(min_co.y, wc.y)
            min_co.z = min(min_co.z, wc.z)
            max_co.x = max(max_co.x, wc.x)
            max_co.y = max(max_co.y, wc.y)
            max_co.z = max(max_co.z, wc.z)

    # Ensure exact Z=0 grounding
    if abs(min_co.z) > 1e-6:
        for o in prop_objects:
            o.location.z -= min_co.z
        bpy.context.view_layer.update()

    dims = max_co - min_co
    print(f"[bamboo_steamer_3d] Dimensions (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")

    setup_preview_scene_and_render()
    export_glb(prop_objects)

    stats = verify_glb(GLB_PATH)
    print(f"[bamboo_steamer_3d] GLB verified: {stats}")


if __name__ == "__main__":
    main()
