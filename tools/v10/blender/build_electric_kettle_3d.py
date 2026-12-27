"""Deterministic Blender 4.5.18 LTS builder for `electric_kettle_3d`.

Generates:
  - /home/dianrobot/pkson/game/assets/models/v10/electric_kettle_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/electric_kettle_3d_preview.png

Usage:
  blender --background --python /home/dianrobot/pkson/tools/v10/blender/build_electric_kettle_3d.py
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
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/electric_kettle_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/electric_kettle_3d_preview.png")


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


def create_walnut_texture():
    """Create a warm walnut wood grain texture for handle & lid knob."""
    w, h = 256, 256
    rng = np.random.default_rng(77)
    v = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]

    tex = np.zeros((h, w, 4), dtype=np.float32)
    tex[..., 0] = 0.42
    tex[..., 1] = 0.27
    tex[..., 2] = 0.17
    tex[..., 3] = 1.0

    grain = 0.04 * np.sin(u * 45.0 + np.sin(v * 8.0) * 1.5)
    grain += 0.02 * np.sin(u * 120.0 + rng.uniform(0, 6.28, (1, w)))
    tex[..., 0] += grain
    tex[..., 1] += grain * 0.75
    tex[..., 2] += grain * 0.55

    np.clip(tex, 0.0, 1.0, out=tex)
    return make_image_from_array("WalnutGrainTex", tex)


def make_pbr_material(
    name,
    base_color=None,
    image=None,
    roughness=0.5,
    metallic=0.0,
    specular=0.5,
    emission_color=None,
    emission_strength=0.0,
):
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

    if emission_color is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (*emission_color, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def spin_profile(name, profile, n_seg=36, mat=None):
    """Revolve a (r, z) profile around Z axis into a smooth closed mesh."""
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
        v0 = i / (n_prof - 1)
        v1 = (i + 1) / (n_prof - 1)
        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                f = bm.faces.new((c, r1[sn], r1[s]))
                f.loops[0][uv_layer].uv = ((s + 0.5) / n_seg, v0)
                f.loops[1][uv_layer].uv = ((s + 1) / n_seg, v1)
                f.loops[2][uv_layer].uv = (s / n_seg, v1)
        elif len(r0) > 1 and len(r1) == 1:
            c = r1[0]
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                f = bm.faces.new((r0[s], r0[sn], c))
                f.loops[0][uv_layer].uv = (s / n_seg, v0)
                f.loops[1][uv_layer].uv = ((s + 1) / n_seg, v0)
                f.loops[2][uv_layer].uv = ((s + 0.5) / n_seg, v1)
        elif len(r0) > 1 and len(r1) > 1:
            for s in range(n_seg):
                sn = (s + 1) % n_seg
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.loops[0][uv_layer].uv = (s / n_seg, v0)
                f.loops[1][uv_layer].uv = ((s + 1) / n_seg, v0)
                f.loops[2][uv_layer].uv = ((s + 1) / n_seg, v1)
                f.loops[3][uv_layer].uv = (s / n_seg, v1)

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


def build_power_base(mat_cream, mat_steel, mat_amber):
    """Build round kettle power base resting on Z=0 with warm amber indicator."""
    base_profile = [
        (0.000, 0.000),
        (0.068, 0.000),
        (0.072, 0.002),
        (0.073, 0.015),
        (0.071, 0.020),
        (0.067, 0.022),
        (0.056, 0.022),
        (0.054, 0.017),
        (0.000, 0.017),
    ]
    base = spin_profile("PowerBase", base_profile, n_seg=36, mat=mat_cream)

    # Center stainless contact ring inside base
    contact_profile = [
        (0.000, 0.0175),
        (0.024, 0.0175),
        (0.026, 0.020),
        (0.016, 0.020),
        (0.015, 0.018),
        (0.000, 0.018),
    ]
    spin_profile("PowerContactRing", contact_profile, n_seg=24, mat=mat_steel)

    # Small warm amber power indicator jewel + bezel on front-right of base
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.0042, depth=0.005, location=(0.051, -0.051, 0.012))
    bezel = bpy.context.active_object
    bezel.name = "IndicatorBezel"
    bezel.rotation_euler = (math.radians(90.0), 0.0, math.radians(45.0))
    bezel.data.materials.append(mat_steel)
    set_smooth_with_auto_normals(bezel)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.0028, location=(0.0525, -0.0525, 0.012))
    led = bpy.context.active_object
    led.name = "AmberPowerIndicator"
    led.data.materials.append(mat_amber)
    set_smooth_with_auto_normals(led)

    return base


def build_kettle_body_and_lid(mat_cream, mat_steel, mat_walnut):
    """Build tapered matte-cream kettle body, stainless trim, lid, and walnut knob."""
    # Main matte cream body (resting on base at Z=0.021)
    body_profile = [
        (0.000, 0.022),
        (0.064, 0.022),
        (0.068, 0.026),
        (0.0685, 0.045),
        (0.066, 0.090),
        (0.061, 0.140),
        (0.057, 0.178),
        (0.056, 0.184),
        (0.053, 0.186),
        (0.051, 0.182),
        (0.051, 0.170),
    ]
    body = spin_profile("KettleBody", body_profile, n_seg=36, mat=mat_cream)

    # Bottom stainless skirt ring
    skirt_profile = [
        (0.065, 0.021),
        (0.0688, 0.022),
        (0.0692, 0.027),
        (0.0682, 0.028),
    ]
    spin_profile("KettleSkirtTrim", skirt_profile, n_seg=36, mat=mat_steel)

    # Inset lid (matte cream dome + stainless rim)
    lid_profile = [
        (0.000, 0.180),
        (0.050, 0.180),
        (0.053, 0.184),
        (0.051, 0.188),
        (0.044, 0.191),
        (0.026, 0.194),
        (0.000, 0.195),
    ]
    spin_profile("KettleLid", lid_profile, n_seg=36, mat=mat_cream)

    # Turned walnut lid knob
    knob_profile = [
        (0.000, 0.194),
        (0.009, 0.194),
        (0.009, 0.200),
        (0.015, 0.204),
        (0.016, 0.210),
        (0.013, 0.213),
        (0.000, 0.214),
    ]
    spin_profile("LidWalnutKnob", knob_profile, n_seg=24, mat=mat_walnut)

    return body


def build_gooseneck_spout(mat_cream, mat_steel):
    """Build graceful S-curved tapered gooseneck spout extending along +X."""
    ctrl_pts = [
        (0.062, 0.050, 0.0105),
        (0.082, 0.062, 0.0088),
        (0.100, 0.115, 0.0072),
        (0.112, 0.168, 0.0064),
        (0.130, 0.180, 0.0068),
    ]
    # Smoothly interpolate 20 samples using Catmull-Rom-like cosine/cubic blending
    n_samples = 20
    pts = []
    for k in range(n_samples):
        u = k / (n_samples - 1) * (len(ctrl_pts) - 1)
        idx = min(int(u), len(ctrl_pts) - 2)
        t = u - idx
        # Smoothstep interpolation for tangents
        p0 = ctrl_pts[max(0, idx - 1)]
        p1 = ctrl_pts[idx]
        p2 = ctrl_pts[idx + 1]
        p3 = ctrl_pts[min(len(ctrl_pts) - 1, idx + 2)]
        t2 = t * t
        t3 = t2 * t
        px = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
        pz = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
        rad = p1[2] * (1.0 - t) + p2[2] * t
        pts.append((px, pz, rad))

    bm = bmesh.new()
    n_sides = 18
    rings = []

    for i, (px, pz, rad) in enumerate(pts):
        if i == 0:
            tx, tz = pts[1][0] - px, pts[1][1] - pz
        elif i == len(pts) - 1:
            tx, tz = px - pts[i - 1][0], pz - pts[i - 1][1]
        else:
            tx, tz = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        t_len = math.hypot(tx, tz)
        tx, tz = tx / t_len, tz / t_len
        nx, nz = -tz, tx

        ring = []
        for s in range(n_sides):
            ang = 2.0 * math.pi * s / n_sides
            ca, sa = math.cos(ang), math.sin(ang)
            ring.append(bm.verts.new((px + rad * ca * nx, rad * sa, pz + rad * ca * nz)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    # Hollow spout lip & recessed inner throat
    px, pz, tip_outer = pts[-1]
    tx, tz = px - pts[-2][0], pz - pts[-2][1]
    t_len = math.hypot(tx, tz)
    tx, tz = tx / t_len, tz / t_len
    nx, nz = -tz, tx

    tip_inner = tip_outer * 0.68
    inner_lip = []
    inner_deep = []
    for s in range(n_sides):
        ang = 2.0 * math.pi * s / n_sides
        ca, sa = math.cos(ang), math.sin(ang)
        inner_lip.append(bm.verts.new((px + tip_inner * ca * nx, tip_inner * sa, pz + tip_inner * ca * nz)))
        inner_deep.append(
            bm.verts.new((px - tx * 0.014 + tip_inner * 0.8 * ca * nx, tip_inner * 0.8 * sa, pz - tz * 0.014 + tip_inner * 0.8 * ca * nz))
        )

    for s in range(n_sides):
        sn = (s + 1) % n_sides
        bm.faces.new((rings[-1][s], rings[-1][sn], inner_lip[sn], inner_lip[s]))
        bm.faces.new((inner_lip[s], inner_lip[sn], inner_deep[sn], inner_deep[s]))
    bm.faces.new(list(reversed(inner_deep)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("GooseneckSpoutMesh")
    bm.to_mesh(mesh)
    bm.free()

    spout = bpy.data.objects.new("GooseneckSpout", mesh)
    bpy.context.collection.objects.link(spout)
    spout.data.materials.append(mat_cream)
    set_smooth_with_auto_normals(spout)
    return spout


def build_handle(mat_walnut, mat_steel):
    """Build ergonomic D-shaped walnut handle on -X side with steel mounts."""
    ctrl = [
        (-0.056, 0.164),
        (-0.088, 0.164),
        (-0.107, 0.138),
        (-0.109, 0.098),
        (-0.100, 0.064),
        (-0.064, 0.054),
    ]
    n_samples = 18
    spine = []
    for k in range(n_samples):
        u = k / (n_samples - 1) * (len(ctrl) - 1)
        idx = min(int(u), len(ctrl) - 2)
        t = u - idx
        p0 = ctrl[max(0, idx - 1)]
        p1 = ctrl[idx]
        p2 = ctrl[idx + 1]
        p3 = ctrl[min(len(ctrl) - 1, idx + 2)]
        t2, t3 = t * t, t * t * t
        px = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
        pz = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
        spine.append((px, pz))

    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n_sides = 12
    rings = []

    for i, (px, pz) in enumerate(spine):
        if i == 0:
            tx, tz = spine[1][0] - px, spine[1][1] - pz
        elif i == len(spine) - 1:
            tx, tz = px - spine[i - 1][0], pz - spine[i - 1][1]
        else:
            tx, tz = spine[i + 1][0] - spine[i - 1][0], spine[i + 1][1] - spine[i - 1][1]
        t_len = math.hypot(tx, tz)
        tx, tz = tx / t_len, tz / t_len
        nx, nz = -tz, tx

        # Oval cross section: 5.5 mm thick in XZ, 8.0 mm wide in Y
        rx_rad = 0.0055
        ry_rad = 0.0080
        ring = []
        for s in range(n_sides):
            ang = 2.0 * math.pi * s / n_sides
            ca, sa = math.cos(ang), math.sin(ang)
            vx = px + rx_rad * ca * nx
            vy = ry_rad * sa
            vz = pz + rx_rad * ca * nz
            ring.append(bm.verts.new((vx, vy, vz)))
        rings.append((ring, i / (len(spine) - 1)))

    for i in range(len(rings) - 1):
        r0, v0 = rings[i]
        r1, v1 = rings[i + 1]
        for s in range(n_sides):
            sn = (s + 1) % n_sides
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.loops[0][uv_layer].uv = (s / n_sides, v0)
            f.loops[1][uv_layer].uv = ((s + 1) / n_sides, v0)
            f.loops[2][uv_layer].uv = ((s + 1) / n_sides, v1)
            f.loops[3][uv_layer].uv = (s / n_sides, v1)

    bm.faces.new(list(reversed(rings[0][0])))
    bm.faces.new(rings[-1][0])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("KettleHandleMesh")
    bm.to_mesh(mesh)
    bm.free()

    handle = bpy.data.objects.new("KettleHandle", mesh)
    bpy.context.collection.objects.link(handle)
    handle.data.materials.append(mat_walnut)
    set_smooth_with_auto_normals(handle)

    # Small stainless mounting collars at top & bottom handle attachments
    for idx, (mx, mz) in enumerate([(-0.059, 0.164), (-0.066, 0.054)]):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.009, depth=0.008, location=(mx, 0.0, mz))
        col = bpy.context.active_object
        col.name = f"HandleMount_{idx}"
        col.rotation_euler = (0.0, math.radians(90.0), 0.0)
        col.data.materials.append(mat_steel)
        set_smooth_with_auto_normals(col)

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

    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "_PreviewGround"
    mat_ground = make_pbr_material("PreviewWoodGround", base_color=(0.34, 0.25, 0.18), roughness=0.72)
    ground.data.materials.append(mat_ground)

    key_data = bpy.data.lights.new(name="WarmKeyLight", type="AREA")
    key_data.energy = 20.0
    key_data.color = (1.0, 0.80, 0.56)
    key_data.size = 0.50
    key_obj = bpy.data.objects.new("WarmKeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.42, -0.45, 0.54)

    fill_data = bpy.data.lights.new(name="WarmFillLight", type="AREA")
    fill_data.energy = 7.0
    fill_data.color = (0.95, 0.86, 0.76)
    fill_data.size = 0.65
    fill_obj = bpy.data.objects.new("WarmFillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.48, -0.28, 0.36)

    rim_data = bpy.data.lights.new(name="WarmRimLight", type="AREA")
    rim_data.energy = 10.0
    rim_data.color = (1.0, 0.84, 0.62)
    rim_data.size = 0.38
    rim_obj = bpy.data.objects.new("WarmRimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.15, 0.48, 0.40)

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
    cam_obj.location = (0.28, -0.36, 0.25)
    scene.camera = cam_obj

    target = Vector((0.01, 0.0, 0.105))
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

    walnut_tex = create_walnut_texture()
    mat_cream = make_pbr_material("MatteCreamEnamel", base_color=(0.91, 0.87, 0.79), roughness=0.34, metallic=0.08, specular=0.52)
    mat_steel = make_pbr_material("WarmBrushedSteel", base_color=(0.74, 0.71, 0.67), roughness=0.28, metallic=0.85, specular=0.60)
    mat_walnut = make_pbr_material("WarmWalnutWood", image=walnut_tex, roughness=0.45, specular=0.42)
    mat_amber = make_pbr_material(
        "WarmAmberIndicator",
        base_color=(1.0, 0.48, 0.08),
        roughness=0.16,
        emission_color=(1.0, 0.46, 0.08),
        emission_strength=3.2,
    )

    build_power_base(mat_cream, mat_steel, mat_amber)
    build_kettle_body_and_lid(mat_cream, mat_steel, mat_walnut)
    build_gooseneck_spout(mat_cream, mat_steel)
    build_handle(mat_walnut, mat_steel)

    prop_objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]

    # Center X/Y around 0 while keeping base Z=0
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

    cx = 0.5 * (min_co.x + max_co.x)
    cy = 0.5 * (min_co.y + max_co.y)
    for o in prop_objects:
        o.location.x -= cx
        o.location.y -= cy
        o.location.z -= min_co.z

    bpy.context.view_layer.update()
    dims = max_co - min_co
    print(f"[electric_kettle_3d] Dimensions (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")

    setup_preview_scene_and_render()
    export_glb(prop_objects)

    stats = verify_glb(GLB_PATH)
    print(f"[electric_kettle_3d] GLB verified: {stats}")


if __name__ == "__main__":
    main()
