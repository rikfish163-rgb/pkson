"""Build folded_raincoat_3d.glb: neatly folded translucent sage-olive commuter raincoat with snap buttons."""

import json
import math
import os
import struct
import numpy as np
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

PROP_NAME = "folded_raincoat_3d"
REPO_ROOT = "/home/dianrobot/pkson"
GLB_OUT = os.path.join(REPO_ROOT, "game", "assets", "models", "v10", f"{PROP_NAME}.glb")
PREVIEW_OUT = os.path.join(REPO_ROOT, "build", "v10", "glb_previews", f"{PROP_NAME}_preview.png")

TARGET_LONGEST_DIM = 0.24


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_raincoat_textures():
    """Generate packed frosted sage-olive EVA fabric albedo & roughness textures with subtle heat-weld seams."""
    w, h = 512, 512
    rng = np.random.default_rng(5107)

    u = np.linspace(0.0, 1.0, w, endpoint=False)[None, :]
    v = np.linspace(0.0, 1.0, h, endpoint=False)[:, None]

    # Subtle micro-pebble frosted EVA grain + gentle translucent depth gradient toward edges
    grain = rng.normal(0.0, 0.012, (h, w)).astype(np.float32)
    fold_shade = 0.03 * np.sin(u * math.pi) * np.sin(v * math.pi)

    # Warm frosted sage-olive (#7B8F72 in sRGB)
    r = 0.44 + fold_shade + grain
    g = 0.54 + fold_shade * 1.1 + grain
    b = 0.41 + fold_shade * 0.9 + grain

    # Delicate frosted edge translucency glow (slightly lighter & warmer near UV edges)
    edge_dist = np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v))
    edge_glow = np.clip(1.0 - edge_dist / 0.12, 0.0, 1.0) ** 2
    r += 0.08 * edge_glow
    g += 0.09 * edge_glow
    b += 0.07 * edge_glow

    # Subtle waterproof heat-welded seam border inset at 0.07
    seam_m = 0.07
    seam_w = 0.008
    on_seam = (
        ((np.abs(u - seam_m) < seam_w) | (np.abs(u - (1.0 - seam_m)) < seam_w))
        & (v > seam_m)
        & (v < 1.0 - seam_m)
    ) | (
        ((np.abs(v - seam_m) < seam_w) | (np.abs(v - (1.0 - seam_m)) < seam_w))
        & (u > seam_m)
        & (u < 1.0 - seam_m)
    )
    r = np.where(on_seam, r * 0.88, r)
    g = np.where(on_seam, g * 0.89, g)
    b = np.where(on_seam, b * 0.88, b)

    # Frosted satin EVA roughness (~0.36 base, slightly smoother along heat-weld seam)
    rough = 0.37 + grain * 1.8 - 0.05 * edge_glow
    rough = np.where(on_seam, 0.28, rough)
    rough = np.clip(rough, 0.22, 0.55)

    albedo_rgba = np.stack([
        np.clip(r, 0.0, 1.0),
        np.clip(g, 0.0, 1.0),
        np.clip(b, 0.0, 1.0),
        np.ones((h, w), dtype=np.float32),
    ], axis=-1).astype(np.float32)

    rough_rgba = np.stack([rough, rough, rough, np.ones((h, w), dtype=np.float32)], axis=-1).astype(np.float32)

    img_albedo = bpy.data.images.new(f"{PROP_NAME}_eva_albedo", width=w, height=h, alpha=False)
    img_albedo.colorspace_settings.name = "sRGB"
    img_albedo.pixels.foreach_set(albedo_rgba.ravel())
    img_albedo.pack()

    img_rough = bpy.data.images.new(f"{PROP_NAME}_eva_roughness", width=w, height=h, alpha=False)
    img_rough.colorspace_settings.name = "Non-Color"
    img_rough.pixels.foreach_set(rough_rgba.ravel())
    img_rough.pack()

    return img_albedo, img_rough


def create_materials(img_albedo, img_rough):
    # 1. Frosted translucent sage-olive EVA raincoat fabric
    mat_eva = bpy.data.materials.new("Sage_Olive_EVA_Raincoat")
    mat_eva.use_nodes = True
    nt = mat_eva.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["IOR"].default_value = 1.46
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.38
    if "Subsurface Radius" in bsdf.inputs:
        bsdf.inputs["Subsurface Radius"].default_value = (0.45, 0.65, 0.40)
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.35
        bsdf.inputs["Coat Roughness"].default_value = 0.22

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

    # 2. Slightly deeper sage-olive inner fold / placket trim
    mat_trim = bpy.data.materials.new("Sage_Olive_Placket")
    mat_trim.use_nodes = True
    bsdf_t = mat_trim.node_tree.nodes.get("Principled BSDF")
    bsdf_t.inputs["Base Color"].default_value = (0.14, 0.21, 0.13, 1.0)
    bsdf_t.inputs["Roughness"].default_value = 0.38
    if "Coat Weight" in bsdf_t.inputs:
        bsdf_t.inputs["Coat Weight"].default_value = 0.25
        bsdf_t.inputs["Coat Roughness"].default_value = 0.24

    # 3. Matte antique-brass snap buttons & aglets
    mat_snap = bpy.data.materials.new("Matte_Brass_Snap")
    mat_snap.use_nodes = True
    bsdf_s = mat_snap.node_tree.nodes.get("Principled BSDF")
    bsdf_s.inputs["Base Color"].default_value = (0.70, 0.55, 0.28, 1.0)
    bsdf_s.inputs["Metallic"].default_value = 0.88
    bsdf_s.inputs["Roughness"].default_value = 0.30

    # 4. Warm cream cotton hood drawstring
    mat_cord = bpy.data.materials.new("Cream_Cotton_Cord")
    mat_cord.use_nodes = True
    bsdf_c = mat_cord.node_tree.nodes.get("Principled BSDF")
    bsdf_c.inputs["Base Color"].default_value = (0.76, 0.70, 0.58, 1.0)
    bsdf_c.inputs["Roughness"].default_value = 0.84

    # 5. Subtle matte silver-grey reflective commuter piping
    mat_pipe = bpy.data.materials.new("Commuter_Reflective_Piping")
    mat_pipe.use_nodes = True
    bsdf_p = mat_pipe.node_tree.nodes.get("Principled BSDF")
    bsdf_p.inputs["Base Color"].default_value = (0.64, 0.65, 0.62, 1.0)
    bsdf_p.inputs["Metallic"].default_value = 0.35
    bsdf_p.inputs["Roughness"].default_value = 0.42

    return mat_eva, mat_trim, mat_snap, mat_cord, mat_pipe


def build_folded_cloth_slab(name, mat, lx, ly, lz, nx=14, ny=10, ripple_seed=0.0, arch=0.002):
    """Build a softly pillowed, organically rippled folded raincoat layer with smooth rounded edges."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    top_grid = []
    bot_grid = []
    for iy in range(ny + 1):
        v = iy / ny
        y = (v - 0.5) * ly
        row_t = []
        row_b = []
        for ix in range(nx + 1):
            u = ix / nx
            x = (u - 0.5) * lx

            # Rounded pillow profile along both axes
            px = math.sin(math.pi * u) ** 0.42
            py = math.sin(math.pi * v) ** 0.42
            pillow = px * py

            # Gentle organic cloth crease ripples
            ripple = (
                0.0011 * math.sin(u * 9.5 + ripple_seed) * math.sin(v * 6.2 + ripple_seed * 0.7)
                + 0.0007 * math.cos(u * 15.0 - v * 11.0 + ripple_seed)
            ) * pillow

            # Subtle gentle arch across the folded bundle
            z_center = arch * math.sin(math.pi * u) * math.sin(math.pi * v) + ripple
            half_t = 0.0012 + (lz * 0.5 - 0.0012) * pillow

            # Subtle corner rounding in XY
            corner_pull = 1.0 - 0.055 * (1.0 - px) * (1.0 - py)
            row_t.append(bm.verts.new((x * corner_pull, y * corner_pull, z_center + half_t)))
            row_b.append(bm.verts.new((x * corner_pull, y * corner_pull, z_center - half_t)))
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

    for ix in range(nx):
        u0, u1 = ix / nx, (ix + 1) / nx
        f1 = bm.faces.new((bot_grid[0][ix], bot_grid[0][ix + 1], top_grid[0][ix + 1], top_grid[0][ix]))
        f2 = bm.faces.new((top_grid[ny][ix], top_grid[ny][ix + 1], bot_grid[ny][ix + 1], bot_grid[ny][ix]))
        for f, vv in ((f1, 0.02), (f2, 0.98)):
            f.loops[0][uv_layer].uv = (u0, vv)
            f.loops[1][uv_layer].uv = (u1, vv)
            f.loops[2][uv_layer].uv = (u1, vv)
            f.loops[3][uv_layer].uv = (u0, vv)

    for iy in range(ny):
        v0, v1 = iy / ny, (iy + 1) / ny
        f1 = bm.faces.new((top_grid[iy][0], top_grid[iy + 1][0], bot_grid[iy + 1][0], bot_grid[iy][0]))
        f2 = bm.faces.new((bot_grid[iy][nx], bot_grid[iy + 1][nx], top_grid[iy + 1][nx], top_grid[iy][nx]))
        for f, uu in ((f1, 0.02), (f2, 0.98)):
            f.loops[0][uv_layer].uv = (uu, v0)
            f.loops[1][uv_layer].uv = (uu, v1)
            f.loops[2][uv_layer].uv = (uu, v1)
            f.loops[3][uv_layer].uv = (uu, v0)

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


def build_snap_button(name, mat_snap, loc):
    """Build a crisp domed snap fastener button with outer crimped rim."""
    bm = bmesh.new()
    segs = 20
    # Lathe profile for snap button: flat base -> outer bezel -> subtle groove -> domed center
    prof = [
        (0.0000, 0.0000),
        (0.0056, 0.0000),
        (0.0056, 0.0012),
        (0.0050, 0.0018),
        (0.0040, 0.0019),
        (0.0036, 0.0016),
        (0.0028, 0.0023),
        (0.0015, 0.0026),
        (0.0000, 0.0027),
    ]
    rings = []
    for r, z in prof:
        if r == 0.0:
            rings.append(([bm.verts.new((0.0, 0.0, z))], True))
        else:
            rv = [bm.verts.new((r * math.cos(2.0 * math.pi * s / segs), r * math.sin(2.0 * math.pi * s / segs), z)) for s in range(segs)]
            rings.append((rv, False))

    for i in range(len(rings) - 1):
        r0, p0 = rings[i]
        r1, p1 = rings[i + 1]
        if p0 and not p1:
            c = r0[0]
            for s in range(segs):
                bm.faces.new((c, r1[(s + 1) % segs], r1[s]))
        elif not p0 and p1:
            c = r1[0]
            for s in range(segs):
                bm.faces.new((r0[s], r0[(s + 1) % segs], c))
        else:
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(f"{PROP_NAME}_{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True

    obj = bpy.data.objects.new(f"{PROP_NAME}_{name}", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_snap)
    obj.location = loc
    return obj


def cubic_bezier(p0, p1, p2, p3, t):
    u = 1.0 - t
    return (u ** 3) * p0 + 3.0 * (u ** 2) * t * p1 + 3.0 * u * (t ** 2) * p2 + (t ** 3) * p3


def build_drawstring(name, mat_cord, mat_snap, pts, radius=0.0017):
    """Build a curved cotton hood drawstring with a small brass aglet tip."""
    p0, p1, p2, p3 = [Vector(p) for p in pts]
    steps = 18
    rsegs = 10

    bm = bmesh.new()
    rings = []
    for i in range(steps + 1):
        t = i / steps
        pt = cubic_bezier(p0, p1, p2, p3, t)
        t_a = max(0.0, t - 0.005)
        t_b = min(1.0, t + 0.005)
        tan = (cubic_bezier(p0, p1, p2, p3, t_b) - cubic_bezier(p0, p1, p2, p3, t_a)).normalized()
        up = Vector((0.0, 0.0, 1.0))
        if abs(tan.dot(up)) > 0.95:
            up = Vector((1.0, 0.0, 0.0))
        side = tan.cross(up).normalized()
        norm = side.cross(tan).normalized()
        rv = []
        for s in range(rsegs):
            a = 2.0 * math.pi * s / rsegs
            rv.append(bm.verts.new(pt + (side * math.cos(a) + norm * math.sin(a)) * radius))
        rings.append(rv)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(rsegs):
            sn = (s + 1) % rsegs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bm.faces.new(reversed(rings[0]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(f"{PROP_NAME}_{name}Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True

    cord_obj = bpy.data.objects.new(f"{PROP_NAME}_{name}", mesh)
    bpy.context.collection.objects.link(cord_obj)
    cord_obj.data.materials.append(mat_cord)

    # Tiny brass aglet tip at p3
    end_tan = (p3 - cubic_bezier(p0, p1, p2, p3, 0.96)).normalized()
    bm_a = bmesh.new()
    bmesh.ops.create_cone(bm_a, cap_ends=True, cap_tris=False, segments=10, radius1=radius * 1.15, radius2=radius * 0.95, depth=0.009)
    bmesh.ops.recalc_face_normals(bm_a, faces=bm_a.faces)
    mesh_a = bpy.data.meshes.new(f"{PROP_NAME}_{name}_AgletMesh")
    bm_a.to_mesh(mesh_a)
    bm_a.free()
    for p in mesh_a.polygons:
        p.use_smooth = True

    aglet_obj = bpy.data.objects.new(f"{PROP_NAME}_{name}_Aglet", mesh_a)
    bpy.context.collection.objects.link(aglet_obj)
    aglet_obj.data.materials.append(mat_snap)
    aglet_obj.location = p3 + end_tan * 0.003
    aglet_obj.rotation_euler = end_tan.to_track_quat("Z", "Y").to_euler()
    return [cord_obj, aglet_obj]


def apply_object_transforms(objs):
    bpy.context.view_layer.update()
    for obj in objs:
        obj.data.transform(obj.matrix_world)
        obj.matrix_world = Matrix.Identity(4)
        obj.data.update()


def normalize_and_center(objs):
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
    scale_factor = TARGET_LONGEST_DIM / max(dims.x, dims.y, dims.z)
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

    bpy.ops.mesh.primitive_plane_add(size=1.4, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    mat_floor = bpy.data.materials.new("Preview_Tabletop")
    mat_floor.use_nodes = True
    bsdf_f = mat_floor.node_tree.nodes.get("Principled BSDF")
    bsdf_f.inputs["Base Color"].default_value = (0.33, 0.26, 0.20, 1.0)
    bsdf_f.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(mat_floor)

    world = bpy.data.worlds.new("WarmStudio")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.9

    bpy.ops.object.light_add(type="AREA", location=(0.32, -0.32, 0.42))
    key = bpy.context.active_object
    key.data.energy = 15.0
    key.data.size = 0.35
    key.data.color = (1.0, 0.78, 0.56)
    key.rotation_euler = (Vector((0.0, 0.0, 0.02)) - key.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(-0.36, -0.18, 0.28))
    fill = bpy.context.active_object
    fill.data.energy = 5.0
    fill.data.size = 0.45
    fill.data.color = (0.95, 0.88, 0.80)
    fill.rotation_euler = (Vector((0.0, 0.0, 0.02)) - fill.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.light_add(type="AREA", location=(-0.05, 0.38, 0.34))
    rim = bpy.context.active_object
    rim.data.energy = 7.5
    rim.data.size = 0.28
    rim.data.color = (1.0, 0.85, 0.68)
    rim.rotation_euler = (Vector((0.0, 0.0, 0.02)) - rim.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.object.camera_add(location=(0.17, -0.27, 0.25))
    cam = bpy.context.active_object
    cam.data.lens = 50.0
    cam.rotation_euler = (Vector((0.0, 0.0, 0.022)) - cam.location).to_track_quat("-Z", "Y").to_euler()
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
        magic, version, total_len = struct.unpack("<4sII", f.read(12))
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
    img_alb, img_rgh = make_raincoat_textures()
    mat_eva, mat_trim, mat_snap, mat_cord, mat_pipe = create_materials(img_alb, img_rgh)

    # 3 neatly stacked folded layers of the commuter raincoat
    bot_fold = build_folded_cloth_slab("BottomFold", mat_eva, 0.225, 0.168, 0.017, nx=14, ny=10, ripple_seed=0.3, arch=0.001)
    bot_fold.location = (0.0, 0.0, 0.0085)

    mid_fold = build_folded_cloth_slab("MidFold", mat_eva, 0.218, 0.160, 0.016, nx=14, ny=10, ripple_seed=1.7, arch=0.0015)
    mid_fold.location = (0.002, -0.001, 0.0225)
    mid_fold.rotation_euler = Euler((0.0, 0.0, math.radians(-1.2)), "XYZ")

    top_fold = build_folded_cloth_slab("TopFold", mat_eva, 0.212, 0.154, 0.015, nx=14, ny=10, ripple_seed=3.1, arch=0.002)
    top_fold.location = (-0.001, 0.001, 0.0360)
    top_fold.rotation_euler = Euler((0.0, 0.0, math.radians(0.8)), "XYZ")

    # Folded hood/collar tuck on the -X / +Y top corner
    hood_fold = build_folded_cloth_slab("HoodCollar", mat_eva, 0.095, 0.092, 0.011, nx=10, ny=8, ripple_seed=4.5, arch=0.0015)
    hood_fold.location = (-0.052, 0.022, 0.0460)
    hood_fold.rotation_euler = Euler((0.03, -0.02, math.radians(-6.0)), "XYZ")

    # Front storm placket strip across the top fold with 4 brass snap buttons
    placket = build_folded_cloth_slab("PlacketStrip", mat_trim, 0.028, 0.146, 0.0045, nx=6, ny=12, ripple_seed=2.2, arch=0.001)
    placket.location = (0.028, 0.001, 0.0445)
    placket.rotation_euler = Euler((0.0, 0.0, math.radians(0.8)), "XYZ")

    # Subtle reflective commuter piping trim along the placket edge
    piping = build_folded_cloth_slab("ReflectivePiping", mat_pipe, 0.0045, 0.144, 0.0032, nx=4, ny=10, ripple_seed=0.0, arch=0.001)
    piping.location = (0.043, 0.001, 0.0442)
    piping.rotation_euler = Euler((0.0, 0.0, math.radians(0.8)), "XYZ")

    # 4 matte brass snap buttons down the storm placket
    snaps = []
    for idx, sy in enumerate((-0.048, -0.016, 0.016, 0.048)):
        # Match gentle top arch at x=0.028
        arch_z = 0.0468 + 0.0014 * math.cos(sy * 14.0)
        snaps.append(build_snap_button(f"Snap_{idx + 1}", mat_snap, (0.028 - sy * 0.014, sy, arch_z)))

    # 2 cozy cream cotton hood drawstrings draping gently over the top fold
    cord_l = build_drawstring(
        "CordL",
        mat_cord,
        mat_snap,
        [
            (-0.022, 0.032, 0.0495),
            (-0.018, 0.005, 0.0480),
            (-0.036, -0.026, 0.0465),
            (-0.026, -0.050, 0.0450),
        ],
    )
    cord_r = build_drawstring(
        "CordR",
        mat_cord,
        mat_snap,
        [
            (-0.048, 0.036, 0.0500),
            (-0.062, 0.010, 0.0485),
            (-0.058, -0.022, 0.0465),
            (-0.072, -0.042, 0.0452),
        ],
    )

    prop_objs = [bot_fold, mid_fold, top_fold, hood_fold, placket, piping] + snaps + cord_l + cord_r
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
