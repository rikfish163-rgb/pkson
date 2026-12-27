#!/usr/bin/env python3
"""Deterministic Blender 4.5.18 LTS builder for Wave 3: soy_milk_cup_3d.

Builds a warm Chinese morning breakfast shop soy-milk paper cup with:
  - Tapered cream-kraft paper cup with rolled top rim and recessed foot ring
  - Warm terracotta-ochre & cream minimalist stripe wrap (zero text)
  - Textured natural kraft cardboard heat sleeve with subtle vertical ribs
  - Snug cream-ivory snap-on lid with stepped crown and raised sip lip
  - Short beveled birch/bamboo wooden stirrer angled through the lid

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/soy_milk_cup_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/soy_milk_cup_3d_preview.png

Usage:
  blender --background --python tools/v10/blender/build_soy_milk_cup_3d.py
"""

from __future__ import annotations

import math
import struct
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector


SEED = 205
OUT_GLB = Path("/home/dianrobot/pkson/game/assets/models/v10/soy_milk_cup_3d.glb")
OUT_PREVIEW = Path("/home/dianrobot/pkson/build/v10/glb_previews/soy_milk_cup_3d_preview.png")

CUP_H = 0.118
R_BOT = 0.030
R_TOP = 0.042
SEGMENTS = 48


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_image_from_rgba(name: str, rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel())
    img.pack()
    return img


def fbm_noise_2d(rng: np.random.Generator, h: int, w: int, octaves: int = 4) -> np.ndarray:
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    for i in range(octaves):
        freq = 4 * (2 ** i)
        gh = max(2, min(h, freq))
        gw = max(2, min(w, freq))
        grid = rng.random((gh, gw), dtype=np.float32)
        ys = np.linspace(0, gh - 1, h, dtype=np.float32)
        xs = np.linspace(0, gw - 1, w, dtype=np.float32)
        y0 = np.floor(ys).astype(np.int32)
        x0 = np.floor(xs).astype(np.int32)
        y1 = np.minimum(y0 + 1, gh - 1)
        x1 = np.minimum(x0 + 1, gw - 1)
        fy = (ys - y0)[:, None]
        fx = (xs - x0)[None, :]
        fy = fy * fy * (3.0 - 2.0 * fy)
        fx = fx * fx * (3.0 - 2.0 * fx)
        v00 = grid[y0[:, None], x0[None, :]]
        v10 = grid[y1[:, None], x0[None, :]]
        v01 = grid[y0[:, None], x1[None, :]]
        v11 = grid[y1[:, None], x1[None, :]]
        interp = (v00 * (1 - fy) + v10 * fy) * (1 - fx) + (v01 * (1 - fy) + v11 * fy) * fx
        acc += interp * amp
        norm += amp
        amp *= 0.5
    return acc / max(norm, 1e-6)


def make_cup_paper_texture(rng: np.random.Generator, size: int = 512) -> bpy.types.Image:
    """Warm cream paper cup texture with cozy terracotta-amber bands (zero text)."""
    v = np.linspace(0.0, 1.0, size, dtype=np.float32)[:, None]
    u = np.linspace(0.0, 1.0, size, dtype=np.float32)[None, :]
    paper = fbm_noise_2d(rng, size, size, octaves=4)

    base = np.array([0.94, 0.89, 0.80], dtype=np.float32)       # warm oat-cream paper
    band_terra = np.array([0.78, 0.42, 0.24], dtype=np.float32) # warm breakfast-shop terracotta
    band_ochre = np.array([0.86, 0.65, 0.34], dtype=np.float32) # warm soy-amber accent

    rgb = np.broadcast_to(base, (size, size, 3)).copy()

    # Subtle decorative bands (top & lower)
    m_upper = np.clip(1.0 - np.abs(v - 0.83) / 0.018, 0.0, 1.0)
    m_lower = np.clip(1.0 - np.abs(v - 0.16) / 0.024, 0.0, 1.0)
    m_thin = np.clip(1.0 - np.abs(v - 0.21) / 0.008, 0.0, 1.0)

    rgb = rgb * (1.0 - m_upper[..., None]) + band_ochre * m_upper[..., None]
    rgb = rgb * (1.0 - m_lower[..., None]) + band_terra * m_lower[..., None]
    rgb = rgb * (1.0 - m_thin[..., None]) + band_ochre * m_thin[..., None]

    # Soft paper tooth
    rgb = np.clip(rgb * (0.95 + 0.09 * paper[..., None]), 0.0, 1.0)
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = rgb
    return make_image_from_rgba("SoyMilkCupPaper", rgba, "sRGB")


def make_kraft_sleeve_texture(rng: np.random.Generator, size: int = 512) -> bpy.types.Image:
    """Natural corrugated kraft cardboard sleeve texture."""
    u = np.linspace(0.0, 1.0, size, dtype=np.float32)[None, :]
    paper = fbm_noise_2d(rng, size, size, octaves=4)

    # Fine vertical corrugation shading
    ribs = 0.5 + 0.5 * np.sin(u * 64.0 * 2.0 * math.pi)
    base = np.array([0.69, 0.52, 0.35], dtype=np.float32)
    dark = np.array([0.55, 0.39, 0.24], dtype=np.float32)
    t = np.clip(0.35 * ribs + 0.65 * paper, 0.0, 1.0)[..., None]
    rgb = dark * (1.0 - t) + base * t

    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = np.clip(rgb, 0.0, 1.0)
    return make_image_from_rgba("KraftSleeveAlbedo", rgba, "sRGB")


def make_birch_wood_texture(rng: np.random.Generator, size: int = 256) -> bpy.types.Image:
    """Warm pale birch/bamboo wood grain for the stirrer."""
    n = fbm_noise_2d(rng, size // 8, size, octaves=3)
    n = np.repeat(n, 8, axis=0)[:size, :size]
    light = np.array([0.85, 0.72, 0.52], dtype=np.float32)
    dark = np.array([0.68, 0.53, 0.34], dtype=np.float32)
    t = np.clip(n, 0.0, 1.0)[..., None]
    rgb = dark * (1.0 - t) + light * t
    rgba = np.ones((size, size, 4), dtype=np.float32)
    rgba[..., :3] = rgb
    return make_image_from_rgba("BirchStirrerAlbedo", rgba, "sRGB")


def create_image_material(
    name: str,
    image: bpy.types.Image,
    roughness: float = 0.65,
    specular: float = 0.35,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = specular
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def create_simple_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.4,
    specular: float = 0.5,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = specular
    return mat


def lathe_profile(
    name: str,
    profile_rz: list[tuple[float, float]],
    segments: int,
    mat: bpy.types.Material,
    parent: bpy.types.Object,
    uv_scale_v: float = 1.0,
    rib_amp: float = 0.0,
    rib_freq: int = 48,
) -> bpy.types.Object:
    """Revolve a 2D (radius, z) profile around Z axis with clean cylindrical UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    rings: list[list[bmesh.types.BMVert]] = []
    z_min = min(z for _, z in profile_rz)
    z_max = max(z for _, z in profile_rz)
    z_span = max(z_max - z_min, 1e-5)

    for r, z in profile_rz:
        ring = []
        for s in range(segments):
            ang = (2.0 * math.pi * s) / segments
            r_eff = r + (rib_amp * math.sin(ang * rib_freq) if rib_amp > 0.0 else 0.0)
            x = r_eff * math.cos(ang)
            y = r_eff * math.sin(ang)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        v0 = ((profile_rz[i][1] - z_min) / z_span) * uv_scale_v
        v1 = ((profile_rz[i + 1][1] - z_min) / z_span) * uv_scale_v
        for s in range(segments):
            sn = (s + 1) % segments
            u0 = s / segments
            u1 = (s + 1) / segments
            face = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            face.loops[0][uv_layer].uv = (u0, v0)
            face.loops[1][uv_layer].uv = (u1, v0)
            face.loops[2][uv_layer].uv = (u1, v1)
            face.loops[3][uv_layer].uv = (u0, v1)

    # Cap if bottom/top radius > 0? We'll close profiles explicitly in profile_rz or cap ends if needed
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    bpy.context.collection.objects.link(obj)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build_cup_body(mat: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    """Tapered paper cup with recessed base and rolled top rim."""
    profile = [
        (0.001, 0.006),          # inner bottom center
        (R_BOT - 0.002, 0.006),  # recessed bottom flat
        (R_BOT - 0.001, 0.0),    # outer foot ring inner
        (R_BOT, 0.0),            # outer foot ring outer
        (R_TOP, CUP_H - 0.003),  # outer wall up to rim
        (R_TOP + 0.0022, CUP_H - 0.0015),  # rolled rim outer
        (R_TOP + 0.0020, CUP_H + 0.0015),  # rolled rim top
        (R_TOP - 0.0005, CUP_H + 0.0015),  # rolled rim inner
        (R_TOP - 0.0015, CUP_H - 0.004),   # inner wall top
        (R_BOT - 0.002, 0.0075),           # inner wall bottom
        (0.001, 0.0075),                   # inner floor center
    ]
    return lathe_profile("CupBody", profile, SEGMENTS, mat, parent)


def build_kraft_sleeve(mat: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    """Corrugated kraft heat sleeve wrapping the middle of the cup."""
    z0 = CUP_H * 0.28
    z1 = CUP_H * 0.68
    r0 = R_BOT + (R_TOP - R_BOT) * (z0 / CUP_H) + 0.0004
    r1 = R_BOT + (R_TOP - R_BOT) * (z1 / CUP_H) + 0.0004
    thick = 0.0012

    profile = [
        (r0, z0),
        (r0 + thick, z0 + 0.0006),
        (r1 + thick, z1 - 0.0006),
        (r1, z1),
        (r0, z0),
    ]
    return lathe_profile("KraftSleeve", profile, SEGMENTS, mat, parent, rib_amp=0.00025, rib_freq=48)


def build_snug_lid(mat: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    """Snug cream-ivory plastic lid with snap skirt, stepped crown, and raised sip lip."""
    r_skirt = R_TOP + 0.0028
    z_base = CUP_H - 0.005
    z_top = CUP_H + 0.011

    profile = [
        (R_TOP + 0.0018, z_base),
        (r_skirt, z_base + 0.0005),
        (r_skirt, CUP_H + 0.0025),
        (r_skirt - 0.0020, CUP_H + 0.0038),
        (r_skirt - 0.0022, z_top - 0.0010),
        (r_skirt - 0.0040, z_top),
        (r_skirt - 0.0085, z_top),
        (r_skirt - 0.0105, z_top - 0.0035),
        (0.001, z_top - 0.0035),
    ]
    obj = lathe_profile("CupLid", profile, SEGMENTS, mat, parent)

    # Add small raised sip-spout boss on one side of the crown
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(0.010, 0.007, 0.0045), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0.0, -(r_skirt - 0.0065), z_top + 0.0012), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh_s = bpy.data.meshes.new("SipSpout")
    bm.to_mesh(mesh_s)
    bm.free()
    spout = bpy.data.objects.new("SipSpout", mesh_s)
    spout.data.materials.append(mat)
    spout.parent = obj
    bpy.context.collection.objects.link(spout)
    bev = spout.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.0012
    bev.segments = 2
    bev.use_clamp_overlap = True
    for p in spout.data.polygons:
        p.use_smooth = True

    return obj


def build_wooden_stirrer(mat: bpy.types.Material, parent: bpy.types.Object) -> bpy.types.Object:
    """Short beveled birch/bamboo wooden stirrer angled through the lid."""
    bm = bmesh.new()
    length = 0.132
    width = 0.0062
    thick = 0.0018

    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(width, thick, length), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            loop[uv_layer].uv = (co.z * 8.0 + 0.5, co.x * 40.0 + 0.5)

    mesh = bpy.data.meshes.new("WoodenStirrer")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("WoodenStirrer", mesh)
    obj.data.materials.append(mat)
    obj.parent = parent
    # Positioned sticking out of the lid at a cozy casual angle
    obj.location = (0.008, 0.006, CUP_H - 0.018)
    obj.rotation_euler = Euler((math.radians(-14.0), math.radians(11.0), math.radians(22.0)), "XYZ")
    bpy.context.collection.objects.link(obj)

    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.0005
    bev.segments = 2
    bev.use_clamp_overlap = True
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def normalize_and_apply_all(root: bpy.types.Object) -> tuple[Vector, int]:
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in meshes:
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in meshes:
        eval_obj = obj.evaluated_get(depsgraph)
        for corner in eval_obj.bound_box:
            w = eval_obj.matrix_world @ Vector(corner)
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    center_x = (min_co.x + max_co.x) * 0.5
    center_y = (min_co.y + max_co.y) * 0.5
    root.location -= Vector((center_x, center_y, min_co.z))
    bpy.context.view_layer.update()

    total_tris = 0
    for obj in meshes:
        obj.data.calc_loop_triangles()
        total_tris += len(obj.data.loop_triangles)

    return max_co - min_co, total_tris


def export_glb(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def verify_glb(path: Path) -> int:
    data = path.read_bytes()
    magic, version, _ = struct.unpack("<4sII", data[:12])
    if magic != b"glTF" or version != 2:
        raise RuntimeError(f"Invalid GLB header: magic={magic!r}, version={version}")
    return len(data)


def render_warm_preview(path: Path, size: Vector) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(path)

    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Base Contrast"
    scene.view_settings.exposure = 0.10

    bpy.ops.mesh.primitive_plane_add(size=2.0, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.data.materials.append(create_simple_material("StudioFloor", (0.76, 0.68, 0.58, 1.0), roughness=0.78))

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.38, 0.30, 0.23, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    def add_area_light(name: str, loc: tuple[float, float, float], rot_deg: tuple[float, float, float], energy: float, lsize: float, color: tuple[float, float, float]) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = lsize
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        lobj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
        scene.collection.objects.link(lobj)

    add_area_light("WarmKey", (-0.35, -0.45, 0.48), (52.0, 0.0, -38.0), energy=18.0, lsize=0.40, color=(1.0, 0.80, 0.58))
    add_area_light("WarmFill", (0.42, -0.38, 0.28), (65.0, 0.0, 46.0), energy=6.5, lsize=0.55, color=(1.0, 0.88, 0.76))
    add_area_light("WarmRim", (0.22, 0.40, 0.44), (-55.0, 0.0, 148.0), energy=9.0, lsize=0.30, color=(1.0, 0.85, 0.68))

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    target = Vector((0.0, 0.0, size.z * 0.48))
    cam_pos = Vector((0.16, -0.28, size.z * 0.82))
    cam_obj.location = cam_pos
    cam_obj.rotation_euler = (target - cam_pos).normalized().to_track_quat("-Z", "Y").to_euler()

    bpy.ops.render.render(write_still=True)


def main() -> None:
    clear_scene()
    rng = np.random.default_rng(SEED)

    img_cup = make_cup_paper_texture(rng, size=512)
    img_sleeve = make_kraft_sleeve_texture(rng, size=512)
    img_birch = make_birch_wood_texture(rng, size=256)

    mat_cup = create_image_material("CupPaper", img_cup, roughness=0.72, specular=0.28)
    mat_sleeve = create_image_material("KraftSleeve", img_sleeve, roughness=0.84, specular=0.22)
    mat_birch = create_image_material("BirchStirrer", img_birch, roughness=0.60, specular=0.34)
    mat_lid = create_simple_material("CreamLid", (0.94, 0.90, 0.83, 1.0), roughness=0.36, specular=0.48)

    root = bpy.data.objects.new("soy_milk_cup_3d", None)
    bpy.context.collection.objects.link(root)

    build_cup_body(mat_cup, root)
    build_kraft_sleeve(mat_sleeve, root)
    build_snug_lid(mat_lid, root)
    build_wooden_stirrer(mat_birch, root)

    size, total_tris = normalize_and_apply_all(root)
    export_glb(OUT_GLB)
    glb_bytes = verify_glb(OUT_GLB)

    print(
        f"EXPORTED: {OUT_GLB} | bytes={glb_bytes} | tris={total_tris} | "
        f"size=({size.x:.3f}, {size.y:.3f}, {size.z:.3f}) m"
    )

    render_warm_preview(OUT_PREVIEW, size)
    print(f"PREVIEW: {OUT_PREVIEW}")


if __name__ == "__main__":
    main()
