"""Build bus_transit_card_3d.glb and 512x512 warm 2700K preview PNG.

Sleek matte sage-cream Chinese city transit card resting in a stitched
caramel-leather lanyard pouch with antique brass hardware and a coiled
woven oatmeal-linen lanyard strap.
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
GLB_PATH = os.path.join(ROOT_DIR, "game/assets/models/v10/bus_transit_card_3d.glb")
PREVIEW_PATH = os.path.join(ROOT_DIR, "build/v10/glb_previews/bus_transit_card_3d_preview.png")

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


def generate_leather_textures(name_prefix: str = "CaramelLeather"):
    """Pebbled warm caramel-cognac leather albedo, roughness, bump."""
    size = 512
    y_idx, x_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    rng = np.random.default_rng(2026)

    # Multi-scale pebbled grain
    p1 = 0.5 + 0.5 * np.sin(x_idx * 72.0 * 2.0 * math.pi) * np.sin(y_idx * 72.0 * 2.0 * math.pi)
    p2 = 0.5 + 0.5 * np.sin((x_idx + y_idx) * 54.0 * 2.0 * math.pi) * np.cos((x_idx - y_idx) * 54.0 * 2.0 * math.pi)
    noise = rng.normal(0.0, 0.06, (size, size)).astype(np.float32)
    pebble = np.clip(0.45 * p1 + 0.35 * p2 + noise + 0.12, 0.0, 1.0)

    dark = np.array([0.44, 0.21, 0.08], dtype=np.float32)
    light = np.array([0.66, 0.36, 0.16], dtype=np.float32)
    rgb = dark[None, None, :] * (1.0 - pebble[:, :, None]) + light[None, None, :] * pebble[:, :, None]
    alpha = np.ones((size, size, 1), dtype=np.float32)
    alb = make_image_from_rgba(f"{name_prefix}_albedo", np.concatenate([rgb, alpha], axis=-1), "sRGB")

    rgh_val = np.clip(0.62 - 0.16 * pebble, 0.38, 0.72)
    rgh = make_image_from_rgba(
        f"{name_prefix}_rough", np.stack([rgh_val, rgh_val, rgh_val, np.ones_like(rgh_val)], axis=-1), "Non-Color"
    )
    bmp_val = np.clip(0.30 + 0.55 * pebble, 0.0, 1.0)
    bmp = make_image_from_rgba(
        f"{name_prefix}_bump", np.stack([bmp_val, bmp_val, bmp_val, np.ones_like(bmp_val)], axis=-1), "Non-Color"
    )
    return alb, rgh, bmp


def generate_lanyard_textures(name_prefix: str = "WovenLanyard"):
    """Woven oatmeal-linen twill strap textures."""
    size = 512
    y_idx, x_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    twill = 0.5 + 0.5 * np.sin((x_idx * 90.0 + y_idx * 45.0) * 2.0 * math.pi)
    cross = 0.5 + 0.5 * np.sin(y_idx * 120.0 * 2.0 * math.pi)
    weave = 0.65 * twill + 0.35 * cross

    base = np.array([0.78, 0.72, 0.61], dtype=np.float32)
    tone = 0.88 + 0.14 * weave
    rgb = np.clip(base[None, None, :] * tone[:, :, None], 0.0, 1.0)
    alb = make_image_from_rgba(
        f"{name_prefix}_albedo", np.concatenate([rgb, np.ones((size, size, 1), dtype=np.float32)], axis=-1), "sRGB"
    )
    rgh_val = 0.90 - 0.06 * weave
    rgh = make_image_from_rgba(
        f"{name_prefix}_rough", np.stack([rgh_val, rgh_val, rgh_val, np.ones_like(rgh_val)], axis=-1), "Non-Color"
    )
    bmp_val = 0.35 + 0.50 * weave
    bmp = make_image_from_rgba(
        f"{name_prefix}_bump", np.stack([bmp_val, bmp_val, bmp_val, np.ones_like(bmp_val)], axis=-1), "Non-Color"
    )
    return alb, rgh, bmp


def generate_card_texture(name_prefix: str = "SageCreamCard"):
    """Sleek matte sage-cream transit card face texture (zero text, clean geometric motif)."""
    size = 512
    y_idx, x_idx = np.mgrid[0:size, 0:size].astype(np.float32) / size

    sage = np.array([0.69, 0.77, 0.66], dtype=np.float32)
    cream = np.array([0.92, 0.88, 0.79], dtype=np.float32)
    accent = np.array([0.52, 0.62, 0.51], dtype=np.float32)

    # Diagonal soft wave divider
    wave = 0.56 + 0.06 * np.sin(x_idx * 4.5)
    mask_cream = (y_idx > wave).astype(np.float32)
    band = ((y_idx > wave - 0.035) & (y_idx <= wave)).astype(np.float32)

    rgb = sage[None, None, :] * (1.0 - mask_cream[:, :, None]) + cream[None, None, :] * mask_cream[:, :, None]
    rgb = rgb * (1.0 - band[:, :, None]) + accent[None, None, :] * band[:, :, None]

    # Subtle matte micro-speckle
    rng = np.random.default_rng(77)
    rgb = np.clip(rgb + rng.normal(0.0, 0.008, (size, size, 3)).astype(np.float32), 0.0, 1.0)
    alb = make_image_from_rgba(
        f"{name_prefix}_albedo", np.concatenate([rgb, np.ones((size, size, 1), dtype=np.float32)], axis=-1), "sRGB"
    )
    return alb


def create_textured_mat(
    name: str, alb, rgh=None, bmp=None, bump_strength: float = 0.12, roughness_val: float = 0.5, sheen: float = 0.0
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (520, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    bsdf.inputs["Roughness"].default_value = roughness_val
    bsdf.inputs["Sheen Weight"].default_value = sheen
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nodes.new("ShaderNodeTexCoord")
    tc.location = (-520, 0)

    t_alb = nodes.new("ShaderNodeTexImage")
    t_alb.image = alb
    t_alb.location = (-160, 220)
    links.new(tc.outputs["UV"], t_alb.inputs["Vector"])
    links.new(t_alb.outputs["Color"], bsdf.inputs["Base Color"])

    if rgh is not None:
        t_rgh = nodes.new("ShaderNodeTexImage")
        t_rgh.image = rgh
        t_rgh.location = (-160, -20)
        links.new(tc.outputs["UV"], t_rgh.inputs["Vector"])
        links.new(t_rgh.outputs["Color"], bsdf.inputs["Roughness"])

    if bmp is not None:
        t_bmp = nodes.new("ShaderNodeTexImage")
        t_bmp.image = bmp
        t_bmp.location = (-160, -260)
        links.new(tc.outputs["UV"], t_bmp.inputs["Vector"])
        bump = nodes.new("ShaderNodeBump")
        bump.location = (40, -220)
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = 0.0015
        links.new(t_bmp.outputs["Color"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def create_simple_mat(name: str, rgba, roughness: float = 0.5, metallic: float = 0.0, sheen: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Sheen Weight"].default_value = sheen
    return mat


def assign_planar_uvs(obj: bpy.types.Object, scale_x: float = 10.0, scale_y: float = 10.0, ox: float = 0.5, oy: float = 0.5):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for l in f.loops:
            co = l.vert.co
            l[uv_layer].uv = (co.x * scale_x + ox, co.y * scale_y + oy)
    bm.to_mesh(mesh)
    bm.free()


def smooth_and_bevel(obj: bpy.types.Object, width: float = 0.0008, segments: int = 2):
    for p in obj.data.polygons:
        p.use_smooth = True
    if width > 0.0:
        bev = obj.modifiers.new("Bevel", "BEVEL")
        bev.width = width
        bev.segments = segments
        bev.limit_method = "ANGLE"
        bev.angle_limit = math.radians(30.0)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=bev.name)


# ---------------------------------------------------------------------------
# Geometry Builders
# ---------------------------------------------------------------------------
def make_rounded_plate(name: str, hx: float, hy: float, z0: float, z1: float, radius: float, mat) -> bpy.types.Object:
    """Create a rounded-rectangle plate resting between z0 and z1."""
    bm = bmesh.new()
    pts = []
    corners = [
        (hx - radius, hy - radius, 0.0, math.pi * 0.5),
        (-(hx - radius), hy - radius, math.pi * 0.5, math.pi),
        (-(hx - radius), -(hy - radius), math.pi, math.pi * 1.5),
        (hx - radius, -(hy - radius), math.pi * 1.5, math.pi * 2.0),
    ]
    for cx, cy, a0, a1 in corners:
        for k in range(6):
            ang = a0 + (a1 - a0) * k / 5.0
            pts.append((cx + radius * math.cos(ang), cy + radius * math.sin(ang)))

    bot_v = [bm.verts.new((x, y, z0)) for (x, y) in pts]
    top_v = [bm.verts.new((x, y, z1)) for (x, y) in pts]
    bm.faces.new(list(reversed(bot_v)))
    bm.faces.new(top_v)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot_v[i], bot_v[j], top_v[j], top_v[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    smooth_and_bevel(obj, width=0.0007, segments=2)
    assign_planar_uvs(obj, scale_x=8.0, scale_y=8.0)
    return obj


def build_pouch_front_with_thumb_notch(mat) -> bpy.types.Object:
    """Front caramel-leather pocket layer with a smooth U-shaped thumb notch on the right edge."""
    hx, hy = 0.054, 0.036
    z0, z1 = 0.0052, 0.0086
    r = 0.006
    bm = bmesh.new()

    pts = []
    # Top-right to top-left
    for k in range(6):
        ang = 0.0 + (math.pi * 0.5) * k / 5.0
        pts.append(((hx - r) + r * math.cos(ang), (hy - r) + r * math.sin(ang)))
    for k in range(6):
        ang = math.pi * 0.5 + (math.pi * 0.5) * k / 5.0
        pts.append((-(hx - r) + r * math.cos(ang), (hy - r) + r * math.sin(ang)))
    # Bottom-left to bottom-right
    for k in range(6):
        ang = math.pi + (math.pi * 0.5) * k / 5.0
        pts.append((-(hx - r) + r * math.cos(ang), -(hy - r) + r * math.sin(ang)))
    for k in range(6):
        ang = math.pi * 1.5 + (math.pi * 0.5) * k / 5.0
        pts.append(((hx - r) + r * math.cos(ang), -(hy - r) + r * math.sin(ang)))

    # Add smooth inward thumb cutout along right edge (+X)
    for k in range(11):
        t = k / 10.0
        ang = -math.pi * 0.5 + math.pi * t
        ny = 0.015 * math.sin(ang)
        nx = hx - 0.012 * math.cos(ang)
        pts.append((nx, ny))

    bot_v = [bm.verts.new((x, y, z0)) for (x, y) in pts]
    top_v = [bm.verts.new((x, y, z1)) for (x, y) in pts]
    bm.faces.new(list(reversed(bot_v)))
    bm.faces.new(top_v)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot_v[i], bot_v[j], top_v[j], top_v[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("LeatherPouch_Front")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("LeatherPouch_Front", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    smooth_and_bevel(obj, width=0.0007, segments=2)
    assign_planar_uvs(obj, scale_x=8.0, scale_y=8.0)
    return obj


def build_saddle_stitches(mat) -> bpy.types.Object:
    """Create crisp cream-linen saddle stitches along the leather pouch perimeter."""
    bm = bmesh.new()
    hx, hy = 0.0495, 0.0315
    z_top = 0.0087

    stitch_positions = []
    # Top and bottom edges
    for i in range(11):
        x = -hx + 0.005 + (2.0 * hx - 0.010) * i / 10.0
        stitch_positions.append((x, hy, 0.0))
        stitch_positions.append((x, -hy, 0.0))
    # Left edge
    for i in range(6):
        y = -hy + 0.006 + (2.0 * hy - 0.012) * i / 5.0
        stitch_positions.append((-hx, y, math.pi * 0.5))

    for sx, sy, rot in stitch_positions:
        res = bmesh.ops.create_cube(bm, size=1.0)
        ca, sa = math.cos(rot), math.sin(rot)
        for v in res["verts"]:
            lx = v.co.x * 0.0038
            ly = v.co.y * 0.0010
            lz = v.co.z * 0.0009
            v.co.x = sx + lx * ca - ly * sa
            v.co.y = sy + lx * sa + ly * ca
            v.co.z = z_top + lz

    mesh = bpy.data.meshes.new("LeatherStitches")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("LeatherStitches", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    smooth_and_bevel(obj, width=0.00025, segments=1)
    return obj


def build_brass_hardware(mat_brass, mat_leather) -> list:
    """Leather grommet tab on left (-X) + brass eyelet + jump ring + swivel clasp."""
    objs = []

    # Small leather tab extending from -X side
    tab = make_rounded_plate("LeatherTab", hx=0.014, hy=0.013, z0=0.0015, z1=0.0070, radius=0.005, mat=mat_leather)
    tab.location = (-0.062, 0.0, 0.0)
    objs.append(tab)

    # Brass eyelet torus
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.0052, minor_radius=0.0016, major_segments=20, minor_segments=10, location=(-0.067, 0.0, 0.0044)
    )
    eyelet = bpy.context.active_object
    eyelet.name = "BrassEyelet"
    eyelet.data.materials.append(mat_brass)
    for p in eyelet.data.polygons:
        p.use_smooth = True
    objs.append(eyelet)

    # Jump ring linking eyelet to clasp
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.0068,
        minor_radius=0.0014,
        major_segments=20,
        minor_segments=10,
        location=(-0.075, 0.0, 0.0046),
        rotation=(0.25, 0.0, 0.0),
    )
    ring = bpy.context.active_object
    ring.name = "BrassJumpRing"
    ring.data.materials.append(mat_brass)
    for p in ring.data.polygons:
        p.use_smooth = True
    objs.append(ring)

    # Clasp barrel
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16,
        radius=0.0036,
        depth=0.014,
        location=(-0.086, 0.0, 0.0044),
        rotation=(0.0, math.pi * 0.5, 0.0),
    )
    clasp = bpy.context.active_object
    clasp.name = "BrassClasp"
    clasp.data.materials.append(mat_brass)
    smooth_and_bevel(clasp, width=0.0005, segments=1)
    objs.append(clasp)

    return objs


def build_woven_lanyard_strap(mat_lanyard) -> bpy.types.Object:
    """Gracefully coiled woven cotton-linen lanyard strap resting on Z=0."""
    curve_data = bpy.data.curves.new("LanyardStrapCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.extrude = 0.0055  # half-width -> 11 mm ribbon
    curve_data.bevel_depth = 0.0008
    curve_data.bevel_resolution = 1
    curve_data.resolution_u = 16

    # Ribbon lies flat on tabletop (Z >= 0.001)
    pts = [
        (-0.092, 0.000, 0.0042),
        (-0.118, 0.012, 0.0022),
        (-0.132, 0.044, 0.0016),
        (-0.105, 0.072, 0.0016),
        (-0.045, 0.078, 0.0016),
        (0.025, 0.068, 0.0016),
        (0.068, 0.048, 0.0018),
    ]
    spline = curve_data.splines.new("NURBS")
    spline.points.add(len(pts) - 1)
    for idx, (x, y, z) in enumerate(pts):
        spline.points[idx].co = (x, y, z, 1.0)
    spline.use_endpoint_u = True
    spline.order_u = 4

    c_obj = bpy.data.objects.new("WovenLanyardStrap", curve_data)
    bpy.context.collection.objects.link(c_obj)
    bpy.context.view_layer.objects.active = c_obj
    c_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    strap = bpy.context.active_object
    strap.data.materials.append(mat_lanyard)
    for p in strap.data.polygons:
        p.use_smooth = True
    assign_planar_uvs(strap, scale_x=6.0, scale_y=6.0)
    return strap


def build_transit_card(mat_card, mat_gold) -> list:
    """Sleek matte sage-cream transit card peeking out from the right (+X) slot."""
    # ISO ID-1 card: 85.6mm x 54mm x 1.5mm
    card = make_rounded_plate("SageCreamTransitCard", hx=0.0428, hy=0.0270, z0=0.0036, z1=0.0051, radius=0.0032, mat=mat_card)
    # Shift slightly +X so ~24 mm peeks out of the pouch
    card.location = (0.024, 0.0, 0.0)
    card.rotation_euler = (0.0, 0.0, 0.045)  # subtle natural angle

    # Tiny gold NFC/IC chip contact pad on exposed corner
    chip = make_rounded_plate("CardChipPad", hx=0.0052, hy=0.0042, z0=0.0051, z1=0.0054, radius=0.001, mat=mat_gold)
    chip.location = (0.052, -0.008, 0.0)
    chip.rotation_euler = (0.0, 0.0, 0.045)
    return [card, chip]


def build_assembly():
    l_alb, l_rgh, l_bmp = generate_leather_textures()
    s_alb, s_rgh, s_bmp = generate_lanyard_textures()
    c_alb = generate_card_texture()

    mat_leather = create_textured_mat("CaramelLeather", l_alb, l_rgh, l_bmp, bump_strength=0.14)
    mat_lanyard = create_textured_mat("WovenLanyard", s_alb, s_rgh, s_bmp, bump_strength=0.10, sheen=0.35)
    mat_card = create_textured_mat("SageCreamCard", c_alb, roughness_val=0.36)
    mat_stitch = create_simple_mat("LinenStitch", (0.90, 0.85, 0.74, 1.0), roughness=0.86, sheen=0.3)
    mat_brass = create_simple_mat("AntiqueBrass", (0.76, 0.58, 0.28, 1.0), roughness=0.28, metallic=0.92)

    parts = []
    # Back leather plate resting at Z=0
    parts.append(make_rounded_plate("LeatherPouch_Back", hx=0.054, hy=0.036, z0=0.000, z1=0.0035, radius=0.006, mat=mat_leather))
    parts.append(build_pouch_front_with_thumb_notch(mat_leather))
    parts.append(build_saddle_stitches(mat_stitch))
    parts.extend(build_brass_hardware(mat_brass, mat_leather))
    parts.append(build_woven_lanyard_strap(mat_lanyard))
    parts.extend(build_transit_card(mat_card, mat_brass))

    # Normalize X/Y center & Z=0 floor across all parts
    bpy.context.view_layer.update()
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    depsgraph = bpy.context.evaluated_depsgraph_get()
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

    print(f"[CARD] Dims: {dims.x:.3f} x {dims.y:.3f} x {dims.z:.3f} m | Tris: {total_tris}")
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
    print(f"[CARD] Exported GLB ({os.path.getsize(GLB_PATH)} bytes) -> {GLB_PATH}")


def render_preview():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.filepath = PREVIEW_PATH

    world = bpy.data.worlds.new("WarmWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.36, 0.30, 0.23, 1.0)
    bg.inputs["Strength"].default_value = 0.75

    bpy.ops.mesh.primitive_plane_add(size=1.5, location=(0.0, 0.0, 0.0))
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
        lo.rotation_euler = (Vector((0.0, 0.0, 0.004)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    add_area("WarmKey2700K", (0.26, -0.25, 0.30), 10.0, (1.0, 0.76, 0.48), 0.35)
    add_area("SoftFill", (-0.28, -0.18, 0.22), 5.0, (1.0, 0.87, 0.72), 0.45)
    add_area("WarmRim", (-0.12, 0.28, 0.22), 6.0, (1.0, 0.80, 0.54), 0.30)

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.lens = 52.0
    cam_o = bpy.data.objects.new("PreviewCam", cam_d)
    bpy.context.collection.objects.link(cam_o)
    cam_o.location = (0.14, -0.21, 0.18)
    cam_o.rotation_euler = (Vector((0.0, 0.0, 0.003)) - cam_o.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o

    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    bpy.ops.render.render(write_still=True)
    print(f"[CARD] Rendered preview -> {PREVIEW_PATH}")


def main():
    clear_scene()
    build_assembly()
    export_glb()
    render_preview()


if __name__ == "__main__":
    main()
