"""Build porcelain_windchime_3d.glb and 512x512 warm 2700K preview PNG.

Hand-painted cream ceramic bell windchime with turned peachwood striker bead,
twisted hemp twine, cream rice-paper wind-catcher pennant, and a minimalist
warm honey-oak tabletop display stand (resting cleanly at Y=0).
"""

import math
import os
import struct
import bpy
import bmesh
import numpy as np
from mathutils import Vector

# ---------------------------------------------------------------------------
# Output Paths
# ---------------------------------------------------------------------------
ROOT_DIR = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(ROOT_DIR, "game/assets/models/v10/porcelain_windchime_3d.glb")
PREVIEW_PATH = os.path.join(ROOT_DIR, "build/v10/glb_previews/porcelain_windchime_3d_preview.png")

os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------------------
# Procedural Texture Generation (deterministic numpy -> packed bpy.data.images)
# ---------------------------------------------------------------------------
def make_image_from_rgba(name: str, rgba: np.ndarray, colorspace: str = "sRGB") -> bpy.types.Image:
    h, w, _ = rgba.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=True, float_buffer=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).astype(np.float32).ravel())
    img.pack()
    return img


def generate_porcelain_bell_texture():
    """Cream glazed porcelain with hand-painted sage-indigo & warm terracotta botanical band (zero text)."""
    size = 512
    v_idx, u_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    rng = np.random.default_rng(314)

    # Warm cream ceramic glaze base with subtle kiln speckle
    cream = np.array([0.93, 0.89, 0.82], dtype=np.float32)
    speck = rng.normal(0.0, 0.008, (size, size, 1)).astype(np.float32)
    rgb = np.clip(cream[None, None, :] + speck, 0.0, 1.0)

    # Soft hand-painted horizontal brushwork band near lower belly (v in 0.14 .. 0.42)
    wave1 = 0.24 + 0.032 * np.sin(u_idx * 3.0 * 2.0 * math.pi) + 0.012 * np.cos(u_idx * 6.0 * 2.0 * math.pi)
    wave2 = 0.34 + 0.025 * np.cos(u_idx * 3.0 * 2.0 * math.pi + 1.1)

    sage_ink = np.array([0.36, 0.48, 0.43], dtype=np.float32)
    terracotta = np.array([0.76, 0.40, 0.26], dtype=np.float32)
    rim_ochre = np.array([0.62, 0.43, 0.26], dtype=np.float32)

    # Flowing sage brushwork ribbon
    dist1 = np.abs(v_idx - wave1)
    brush1 = np.clip(1.0 - dist1 / 0.030, 0.0, 1.0) ** 1.4 * 0.72
    rgb = rgb * (1.0 - brush1[:, :, None]) + sage_ink[None, None, :] * brush1[:, :, None]

    # Delicate terracotta blossom dots along the upper wave
    for k in range(6):
        cu = (k + 0.35) / 6.0
        cv = 0.34 + 0.025 * math.cos(cu * 3.0 * 2.0 * math.pi + 1.1)
        du = np.minimum(np.abs(u_idx - cu), 1.0 - np.abs(u_idx - cu))
        dv = v_idx - cv
        d = np.sqrt((du * 1.1) ** 2 + (dv * 1.6) ** 2)
        dot = np.clip(1.0 - d / 0.036, 0.0, 1.0) ** 1.6 * 0.80
        rgb = rgb * (1.0 - dot[:, :, None]) + terracotta[None, None, :] * dot[:, :, None]

    # Thin warm-ochre lip glaze rim at bottom (v < 0.06)
    rim = np.clip(1.0 - v_idx / 0.055, 0.0, 1.0) ** 1.3 * 0.68
    rgb = rgb * (1.0 - rim[:, :, None]) + rim_ochre[None, None, :] * rim[:, :, None]

    alb = make_image_from_rgba(
        "PorcelainBell_albedo", np.concatenate([rgb, np.ones((size, size, 1), dtype=np.float32)], axis=-1), "sRGB"
    )
    return alb


def generate_wood_texture(name_prefix: str = "WarmOak", dark_rgb=(0.44, 0.25, 0.11), light_rgb=(0.70, 0.45, 0.21)):
    size = 512
    v_idx, u_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    warp = 0.02 * np.sin(u_idx * 4.0 * math.pi) + 0.01 * np.sin(v_idx * 8.0 * math.pi)
    rings = 0.5 + 0.5 * np.sin((v_idx * 16.0 + warp * 10.0) * 2.0 * math.pi)
    fibers = 0.5 + 0.5 * np.sin(v_idx * 90.0 * 2.0 * math.pi)
    grain = np.clip(0.65 * rings + 0.35 * fibers, 0.0, 1.0)
    dark = np.array(dark_rgb, dtype=np.float32)
    light = np.array(light_rgb, dtype=np.float32)
    rgb = dark[None, None, :] * (1.0 - grain[:, :, None]) + light[None, None, :] * grain[:, :, None]
    alb = make_image_from_rgba(
        f"{name_prefix}_albedo", np.concatenate([rgb, np.ones((size, size, 1), dtype=np.float32)], axis=-1), "sRGB"
    )
    return alb


def generate_rice_paper_texture():
    """Warm cream mulberry rice paper with a subtle terracotta wash band at the bottom (zero text)."""
    size = 512
    v_idx, u_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    rng = np.random.default_rng(909)
    fiber = rng.normal(0.0, 0.016, (size, size, 1)).astype(np.float32)
    cream = np.array([0.92, 0.87, 0.77], dtype=np.float32)
    wash = np.array([0.80, 0.49, 0.35], dtype=np.float32)

    rgb = np.clip(cream[None, None, :] + fiber, 0.0, 1.0)
    # Soft watercolor sunset wash on lower quarter of the hanging tag
    band = np.clip((0.28 - v_idx) / 0.28, 0.0, 1.0) ** 1.5 * 0.55
    rgb = rgb * (1.0 - band[:, :, None]) + wash[None, None, :] * band[:, :, None]
    alb = make_image_from_rgba(
        "RicePaper_albedo", np.concatenate([rgb, np.ones((size, size, 1), dtype=np.float32)], axis=-1), "sRGB"
    )
    return alb


def create_textured_mat(name: str, alb, roughness: float = 0.4, coat: float = 0.0, sheen: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Coat Weight"].default_value = coat
    bsdf.inputs["Coat Roughness"].default_value = 0.12
    bsdf.inputs["Sheen Weight"].default_value = sheen
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nodes.new("ShaderNodeTexCoord")
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = alb
    links.new(tc.outputs["UV"], tex.inputs["Vector"])
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def create_simple_mat(name: str, rgba, roughness: float = 0.7, metallic: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def set_smooth(obj: bpy.types.Object):
    for p in obj.data.polygons:
        p.use_smooth = True


def assign_box_uvs(obj: bpy.types.Object, scale: float = 6.0):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for l in f.loops:
            c = l.vert.co
            if az >= ax and az >= ay:
                l[uv].uv = (c.x * scale + 0.5, c.y * scale + 0.5)
            elif ax >= ay and ax >= az:
                l[uv].uv = (c.y * scale + 0.5, c.z * scale + 0.5)
            else:
                l[uv].uv = (c.x * scale + 0.5, c.z * scale + 0.5)
    bm.to_mesh(obj.data)
    bm.free()


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------
def build_porcelain_bell(mat_bell) -> bpy.types.Object:
    """Lathe-revolved cream porcelain bell with real thickness and cylindrical UVs."""
    # Profile points (radius, z) from inner crown -> inner wall -> rim -> outer wall -> outer crown
    z_bot = 0.148
    z_top = 0.212
    outer_prof = [
        (0.0040, z_top),
        (0.0110, z_top - 0.002),
        (0.0220, z_top - 0.009),
        (0.0295, z_top - 0.021),
        (0.0325, z_top - 0.036),
        (0.0342, z_top - 0.052),
        (0.0360, z_bot + 0.002),
        (0.0345, z_bot),
    ]
    thick = 0.0030
    inner_prof = [
        (0.0328, z_bot + 0.001),
        (0.0312, z_top - 0.052),
        (0.0295, z_top - 0.036),
        (0.0265, z_top - 0.021),
        (0.0190, z_top - 0.011),
        (0.0090, z_top - 0.005),
        (0.0038, z_top - 0.004),
    ]
    prof = outer_prof + inner_prof
    n_seg = 40
    n_p = len(prof)

    bm = bmesh.new()
    rings = []
    for s in range(n_seg):
        ang = 2.0 * math.pi * s / n_seg
        ca, sa = math.cos(ang), math.sin(ang)
        ring = [bm.verts.new((r * ca, r * sa, z)) for (r, z) in prof]
        rings.append(ring)

    uv_layer = bm.loops.layers.uv.verify()
    for s in range(n_seg):
        s_next = (s + 1) % n_seg
        u0 = s / n_seg
        u1 = (s + 1) / n_seg
        for i in range(n_p):
            i_next = (i + 1) % n_p
            f = bm.faces.new((rings[s][i], rings[s_next][i], rings[s_next][i_next], rings[s][i_next]))
            v0 = max(0.0, min(1.0, (prof[i][1] - z_bot) / (z_top - z_bot)))
            v1 = max(0.0, min(1.0, (prof[i_next][1] - z_bot) / (z_top - z_bot)))
            uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
            for loop, uv_co in zip(f.loops, uvs):
                loop[uv_layer].uv = uv_co

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("PorcelainBell")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("PorcelainBell", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_bell)
    set_smooth(obj)
    return obj


def build_wooden_stand(mat_oak, mat_brass) -> list:
    """Minimalist warm honey-oak tabletop display stand resting cleanly at Z=0."""
    objs = []

    # Circular chamfered oak base resting at Z=0 .. 0.012
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=0.054, depth=0.012, location=(0.0, 0.010, 0.006))
    base = bpy.context.active_object
    base.name = "OakStandBase"
    base.data.materials.append(mat_oak)
    bev = base.modifiers.new("Bevel", "BEVEL")
    bev.width = 0.0022
    bev.segments = 2
    bev.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier=bev.name)
    set_smooth(base)
    assign_box_uvs(base, scale=5.0)
    objs.append(base)

    # Graceful arched oak support arm rising from back of base to overhang center (0, 0, 0.256)
    curve = bpy.data.curves.new("OakStandArmCurve", type="CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.0046
    curve.bevel_resolution = 3
    curve.resolution_u = 18
    curve.use_fill_caps = True

    pts = [
        (0.0, 0.046, 0.009),
        (0.0, 0.052, 0.095),
        (0.0, 0.052, 0.195),
        (0.0, 0.042, 0.244),
        (0.0, 0.018, 0.258),
        (0.0, -0.004, 0.254),
    ]
    sp = curve.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for idx, (x, y, z) in enumerate(pts):
        sp.points[idx].co = (x, y, z, 1.0)
    sp.use_endpoint_u = True
    sp.order_u = 4

    c_obj = bpy.data.objects.new("OakStandArm", curve)
    bpy.context.collection.objects.link(c_obj)
    bpy.context.view_layer.objects.active = c_obj
    c_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    arm = bpy.context.active_object
    arm.data.materials.append(mat_oak)
    set_smooth(arm)
    assign_box_uvs(arm, scale=5.0)
    objs.append(arm)

    # Tiny brass hanging eyelet under arm tip
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.0038,
        minor_radius=0.0010,
        major_segments=16,
        minor_segments=8,
        location=(0.0, 0.0, 0.249),
        rotation=(math.pi * 0.5, 0.0, 0.0),
    )
    hook = bpy.context.active_object
    hook.name = "BrassHangRing"
    hook.data.materials.append(mat_brass)
    set_smooth(hook)
    objs.append(hook)

    return objs


def build_twine_and_striker(mat_twine, mat_wood) -> list:
    """Twisted hemp twine cord, crown knot bead, and turned wooden clapper striker."""
    objs = []

    # Main vertical hemp twine from brass hook (0.249) down through bell to paper tag (0.100)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.0011, depth=0.148, location=(0.0, 0.0, 0.175))
    cord = bpy.context.active_object
    cord.name = "HempTwineCord"
    cord.data.materials.append(mat_twine)
    set_smooth(cord)
    objs.append(cord)

    # Small decorative twine knot bead right above porcelain bell crown
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.0046, location=(0.0, 0.0, 0.215))
    knot = bpy.context.active_object
    knot.name = "TwineCrownKnot"
    knot.scale = (1.0, 1.0, 0.85)
    bpy.ops.object.transform_apply(scale=True)
    knot.data.materials.append(mat_twine)
    set_smooth(knot)
    objs.append(knot)

    # Turned peachwood striker / clapper bead hanging right at the bell's mouth (Z = 0.142)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.0092, location=(0.0, 0.0, 0.141))
    striker = bpy.context.active_object
    striker.name = "WoodenStrikerBead"
    striker.scale = (0.95, 0.95, 1.25)
    bpy.ops.object.transform_apply(scale=True)
    striker.data.materials.append(mat_wood)
    set_smooth(striker)
    assign_box_uvs(striker, scale=10.0)
    objs.append(striker)

    return objs


def build_wind_catcher_tag(mat_paper, mat_brass) -> list:
    """Gently curved cream rice-paper wind-catcher pennant hanging below the striker."""
    objs = []
    w = 0.032
    h = 0.076
    t = 0.0008
    z_top = 0.104
    z_bot = z_top - h  # 0.028 (clear above the oak base at 0.012)

    bm = bmesh.new()
    nz = 10
    nx = 4
    front_grid = []
    back_grid = []

    for iz in range(nz + 1):
        vz = iz / nz
        z = z_bot + h * vz
        # Gentle breeze S-curve along Y
        y_bend = 0.0038 * math.sin((1.0 - vz) * math.pi * 0.9)
        f_row = []
        b_row = []
        for ix in range(nx + 1):
            vx = ix / nx
            x = -w * 0.5 + w * vx
            f_row.append(bm.verts.new((x, y_bend - t * 0.5, z)))
            b_row.append(bm.verts.new((x, y_bend + t * 0.5, z)))
        front_grid.append(f_row)
        back_grid.append(b_row)

    uv_layer = bm.loops.layers.uv.verify()
    for iz in range(nz):
        v0, v1 = iz / nz, (iz + 1) / nz
        for ix in range(nx):
            u0, u1 = ix / nx, (ix + 1) / nx
            ff = bm.faces.new((front_grid[iz][ix], front_grid[iz][ix + 1], front_grid[iz + 1][ix + 1], front_grid[iz + 1][ix]))
            for lp, uv_c in zip(ff.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                lp[uv_layer].uv = uv_c
            fb = bm.faces.new((back_grid[iz][ix + 1], back_grid[iz][ix], back_grid[iz + 1][ix], back_grid[iz + 1][ix + 1]))
            for lp, uv_c in zip(fb.loops, [(u1, v0), (u0, v0), (u0, v1), (u1, v1)]):
                lp[uv_layer].uv = uv_c

    # Perimeter edges
    for ix in range(nx):
        bm.faces.new((front_grid[0][ix + 1], front_grid[0][ix], back_grid[0][ix], back_grid[0][ix + 1]))
        bm.faces.new((front_grid[nz][ix], front_grid[nz][ix + 1], back_grid[nz][ix + 1], back_grid[nz][ix]))
    for iz in range(nz):
        bm.faces.new((front_grid[iz][0], front_grid[iz + 1][0], back_grid[iz + 1][0], back_grid[iz][0]))
        bm.faces.new((front_grid[iz + 1][nx], front_grid[iz][nx], back_grid[iz][nx], back_grid[iz + 1][nx]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("RicePaperWindCatcher")
    bm.to_mesh(mesh)
    bm.free()

    tag = bpy.data.objects.new("RicePaperWindCatcher", mesh)
    bpy.context.collection.objects.link(tag)
    tag.rotation_euler = (0.0, 0.0, 0.22)  # natural gentle angle
    tag.data.materials.append(mat_paper)
    set_smooth(tag)
    objs.append(tag)

    # Tiny brass eyelet at top of paper tag
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.0024,
        minor_radius=0.0006,
        major_segments=14,
        minor_segments=8,
        location=(0.0, 0.0, z_top - 0.004),
        rotation=(math.pi * 0.5, 0.0, 0.22),
    )
    eye = bpy.context.active_object
    eye.name = "PaperTagEyelet"
    eye.data.materials.append(mat_brass)
    set_smooth(eye)
    objs.append(eye)

    return objs


def build_assembly():
    bell_alb = generate_porcelain_bell_texture()
    oak_alb = generate_wood_texture("HoneyOak", (0.44, 0.25, 0.11), (0.72, 0.46, 0.21))
    peach_alb = generate_wood_texture("PeachWood", (0.50, 0.26, 0.12), (0.76, 0.44, 0.22))
    paper_alb = generate_rice_paper_texture()

    mat_bell = create_textured_mat("CreamPorcelainBell", bell_alb, roughness=0.20, coat=0.65)
    mat_oak = create_textured_mat("HoneyOakStand", oak_alb, roughness=0.45, coat=0.10)
    mat_peach = create_textured_mat("PeachwoodStriker", peach_alb, roughness=0.38, coat=0.18)
    mat_paper = create_textured_mat("RicePaperTag", paper_alb, roughness=0.88, sheen=0.25)
    mat_twine = create_simple_mat("HempTwine", (0.64, 0.54, 0.39, 1.0), roughness=0.92)
    mat_brass = create_simple_mat("AntiqueBrass", (0.76, 0.58, 0.28, 1.0), roughness=0.28, metallic=0.90)

    parts = [build_porcelain_bell(mat_bell)]
    parts.extend(build_wooden_stand(mat_oak, mat_brass))
    parts.extend(build_twine_and_striker(mat_twine, mat_peach))
    parts.extend(build_wind_catcher_tag(mat_paper, mat_brass))

    # Normalize center X/Y and floor Z=0
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for p in parts:
        ev = p.evaluated_get(depsgraph)
        me = ev.to_mesh()
        for v in me.vertices:
            wco = p.matrix_world @ v.co
            min_co.x = min(min_co.x, wco.x)
            min_co.y = min(min_co.y, wco.y)
            min_co.z = min(min_co.z, wco.z)
            max_co.x = max(max_co.x, wco.x)
            max_co.y = max(max_co.y, wco.y)
            max_co.z = max(max_co.z, wco.z)
        ev.to_mesh_clear()

    cx = 0.5 * (min_co.x + max_co.x)
    cy = 0.5 * (min_co.y + max_co.y)
    dz = -min_co.z
    for p in parts:
        p.location.x -= cx
        p.location.y -= cy
        p.location.z += dz

    dims = max_co - min_co
    total_tris = 0
    bpy.context.view_layer.update()
    for p in parts:
        ev = p.evaluated_get(depsgraph)
        me = ev.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        ev.to_mesh_clear()

    print(f"[WINDCHIME] Dims: {dims.x:.3f} x {dims.y:.3f} x {dims.z:.3f} m | Tris: {total_tris}")
    return parts, total_tris, dims


def export_glb():
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    with open(GLB_PATH, "rb") as f:
        magic, version, _ = struct.unpack("<4sII", f.read(12))
    assert magic == b"glTF" and version == 2
    print(f"[WINDCHIME] Exported GLB ({os.path.getsize(GLB_PATH)} bytes) -> {GLB_PATH}")


def render_preview():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.filepath = PREVIEW_PATH

    world = bpy.data.worlds.new("WarmStudio")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.36, 0.30, 0.24, 1.0)
    bg.inputs["Strength"].default_value = 0.72

    bpy.ops.mesh.primitive_plane_add(size=2.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.data.materials.append(create_simple_mat("TableMat", (0.28, 0.22, 0.17, 1.0), roughness=0.82))

    def add_area(name, loc, energy, color, size):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.color = color
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        lo.rotation_euler = (Vector((0.0, 0.0, 0.13)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("WarmKey2700K", (0.34, -0.34, 0.36), 14.0, (1.0, 0.78, 0.50), 0.42)
    add_area("SoftFill", (-0.36, -0.22, 0.24), 6.5, (1.0, 0.88, 0.74), 0.55)
    add_area("WarmRim", (-0.18, 0.36, 0.28), 8.0, (1.0, 0.82, 0.58), 0.36)

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 54.0
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = (0.22, -0.34, 0.18)
    cam_o.rotation_euler = (Vector((0.0, 0.0, 0.13)) - cam_o.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o

    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    bpy.ops.render.render(write_still=True)
    print(f"[WINDCHIME] Rendered preview -> {PREVIEW_PATH}")


def main():
    clear_scene()
    build_assembly()
    export_glb()
    render_preview()


if __name__ == "__main__":
    main()
