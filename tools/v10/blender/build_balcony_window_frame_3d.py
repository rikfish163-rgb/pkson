"""Build diorama prop: balcony_window_frame_3d.

Miniature Chinese residential silver-aluminum casement window corner section
with brushed latch handle and terrazzo sill edge.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/balcony_window_frame_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/balcony_window_frame_3d_preview.png
"""

from __future__ import annotations

import math
import os
import struct
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector
import numpy as np


OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/balcony_window_frame_3d.glb"
OUT_PNG = "/home/dianrobot/pkson/build/v10/glb_previews/balcony_window_frame_3d_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs() -> None:
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)


def make_terrazzo_image(size: int = 512) -> bpy.types.Image:
    """Generate a warm cream terrazzo texture with multi-tone aggregate chips."""
    rng = np.random.default_rng(202612)
    # Warm cream-beige cement matrix
    base = np.zeros((size, size, 4), dtype=np.float32)
    noise = rng.normal(0.0, 0.015, (size, size, 1)).astype(np.float32)
    base[:, :, 0] = np.clip(0.84 + noise[:, :, 0], 0.0, 1.0)
    base[:, :, 1] = np.clip(0.80 + noise[:, :, 0], 0.0, 1.0)
    base[:, :, 2] = np.clip(0.73 + noise[:, :, 0], 0.0, 1.0)
    base[:, :, 3] = 1.0

    # Aggregate chip palette: warm ochre, terracotta, slate grey, charcoal, ivory
    palette = [
        (0.68, 0.56, 0.40),
        (0.62, 0.36, 0.28),
        (0.42, 0.44, 0.46),
        (0.28, 0.29, 0.31),
        (0.93, 0.90, 0.84),
        (0.54, 0.50, 0.44),
    ]

    yy, xx = np.mgrid[0:size, 0:size]
    num_chips = 420
    for _ in range(num_chips):
        cx = rng.uniform(0, size)
        cy = rng.uniform(0, size)
        rx = rng.uniform(2.2, 8.5)
        ry = rng.uniform(1.8, 6.5)
        angle = rng.uniform(0, math.pi)
        col = palette[int(rng.integers(0, len(palette)))]
        jitter = rng.uniform(-0.04, 0.04, 3)

        dx = xx - cx
        dy = yy - cy
        ca, sa = math.cos(angle), math.sin(angle)
        u = dx * ca + dy * sa
        v = -dx * sa + dy * ca
        dist = (u / rx) ** 2 + (v / ry) ** 2
        mask = dist <= 1.0
        for c in range(3):
            base[mask, c] = np.clip(col[c] + jitter[c], 0.0, 1.0)

    img = bpy.data.images.new("Terrazzo_Albedo", width=size, height=size, alpha=True)
    img.pixels.foreach_set(base.ravel())
    img.pack()
    return img


def create_material(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
    alpha: float = 1.0,
    ior: float = 1.45,
    image: bpy.types.Image | None = None,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    bsdf.inputs["IOR"].default_value = ior

    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        nt.links.new(tex_coord.outputs["UV"], tex.inputs["Vector"])
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def apply_box_uv(obj: bpy.types.Object, scale: float = 4.0) -> None:
    """Assign clean box-projected UVs directly in bmesh so glTF exports unstretched."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u + 0.5, v + 0.5)
    bm.to_mesh(mesh)
    bm.free()


def add_bevel(obj: bpy.types.Object, width: float = 0.0015, segments: int = 2) -> None:
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(30.0)


def set_smooth(obj: bpy.types.Object) -> None:
    mesh = obj.data
    for poly in mesh.polygons:
        poly.use_smooth = True


def make_box(
    name: str,
    size: tuple[float, float, float],
    location: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.0012,
    segments: int = 2,
    collection: bpy.types.Collection | None = None,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.data.materials.append(mat)
    if collection is not None:
        collection.objects.link(obj)
    else:
        bpy.context.scene.collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=segments)
    set_smooth(obj)
    return obj


def make_terrazzo_sill(
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
) -> bpy.types.Object:
    """Create a terrazzo sill slab with rounded bullnose front edge and drip groove."""
    mesh = bpy.data.meshes.new("Terrazzo_Sill_Mesh")
    bm = bmesh.new()

    # Cross-section in YZ plane, extruded along X [-0.14, 0.14]
    w_half = 0.14
    y_back = 0.08
    y_front = -0.08
    z_bot = 0.0
    z_top = 0.026
    bull_r = 0.013

    # Build 2D profile points in (y, z) going counter-clockwise
    pts: list[tuple[float, float]] = [
        (y_back, z_bot),
        (y_back, z_top),
        (y_front + bull_r, z_top),
    ]
    # Rounded bullnose arc along front edge (y_front)
    arc_steps = 8
    cy = y_front + bull_r
    cz = z_top - bull_r
    for i in range(1, arc_steps):
        ang = math.radians(90.0 + (180.0 * i / arc_steps))
        pts.append((cy + bull_r * math.cos(ang), cz + bull_r * math.sin(ang)))
    pts.append((y_front + bull_r, z_bot))
    # Subtle drip groove near front underside
    pts.append((y_front + 0.024, z_bot))
    pts.append((y_front + 0.026, z_bot + 0.003))
    pts.append((y_front + 0.030, z_bot + 0.003))
    pts.append((y_front + 0.032, z_bot))

    verts_left = [bm.verts.new((-w_half, y, z)) for (y, z) in pts]
    verts_right = [bm.verts.new((w_half, y, z)) for (y, z) in pts]

    n = len(pts)
    bm.faces.new(list(reversed(verts_left)))
    bm.faces.new(verts_right)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([verts_left[i], verts_left[j], verts_right[j], verts_right[i]])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("Terrazzo_Sill", mesh)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    apply_box_uv(obj, scale=4.2)
    add_bevel(obj, width=0.0012, segments=2)
    set_smooth(obj)
    return obj


def make_extruded_profile(
    name: str,
    profile_yz: list[tuple[float, float]],
    x_start: float,
    x_end: float,
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    bevel: float = 0.0008,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    v0 = [bm.verts.new((x_start, y, z)) for (y, z) in profile_yz]
    v1 = [bm.verts.new((x_end, y, z)) for (y, z) in profile_yz]
    n = len(profile_yz)
    bm.faces.new(list(reversed(v0)))
    bm.faces.new(v1)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v0[i], v0[j], v1[j], v1[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=2)
    set_smooth(obj)
    return obj


def make_vertical_profile(
    name: str,
    profile_xy: list[tuple[float, float]],
    z_start: float,
    z_end: float,
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    bevel: float = 0.0008,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    v0 = [bm.verts.new((x, y, z_start)) for (x, y) in profile_xy]
    v1 = [bm.verts.new((x, y, z_end)) for (x, y) in profile_xy]
    n = len(profile_xy)
    bm.faces.new(list(reversed(v0)))
    bm.faces.new(v1)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v0[i], v1[i], v1[j], v0[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=2)
    set_smooth(obj)
    return obj


def make_cylinder(
    name: str,
    radius: float,
    depth: float,
    location: tuple[float, float, float],
    rotation_euler: tuple[float, float, float],
    mat: bpy.types.Material,
    collection: bpy.types.Collection,
    segments: int = 16,
    bevel: float = 0.0005,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation_euler, "XYZ")
    obj.data.materials.append(mat)
    collection.objects.link(obj)
    if bevel > 0.0:
        add_bevel(obj, width=bevel, segments=2)
    set_smooth(obj)
    return obj


def build_latch_handle(
    parent_empty: bpy.types.Object,
    mat_handle: bpy.types.Material,
    mat_dark: bpy.types.Material,
    collection: bpy.types.Collection,
) -> None:
    """Build a Chinese residential brushed-metal casement latch handle (七字执手) on the sash."""
    # Mounted on the inner (-Y) face of the vertical sash stile (local X = -0.187)
    hx = -0.187
    hy = -0.020
    hz = 0.098

    # Escutcheon backplate (pill/rounded rectangle)
    plate = make_box(
        "Latch_Escutcheon",
        (0.020, 0.006, 0.052),
        (hx, hy, hz),
        mat_handle,
        bevel=0.0022,
        segments=3,
        collection=collection,
    )
    plate.parent = parent_empty

    # Two mounting screws (top and bottom of escutcheon)
    for sz in (hz + 0.019, hz - 0.019):
        screw = make_cylinder(
            "Latch_Screw",
            radius=0.0022,
            depth=0.003,
            location=(hx, hy - 0.0025, sz),
            rotation_euler=(math.radians(90.0), 0.0, 0.0),
            mat=mat_dark,
            collection=collection,
            segments=12,
            bevel=0.0004,
        )
        screw.parent = parent_empty

    # Spindle collar / neck
    collar = make_cylinder(
        "Latch_Collar",
        radius=0.0065,
        depth=0.012,
        location=(hx, hy - 0.007, hz + 0.003),
        rotation_euler=(math.radians(90.0), 0.0, 0.0),
        mat=mat_handle,
        collection=collection,
        segments=16,
        bevel=0.0008,
    )
    collar.parent = parent_empty

    # Curved ergonomic L-lever (swept downward from collar)
    mesh = bpy.data.meshes.new("Latch_Lever_Mesh")
    bm = bmesh.new()

    # Sweep an oval cross-section along a 3D spine for the classic 7-shaped handle
    spine = [
        (Vector((hx, hy - 0.012, hz + 0.003)), 0.0060, 0.0055),
        (Vector((hx, hy - 0.022, hz + 0.003)), 0.0058, 0.0055),
        (Vector((hx, hy - 0.027, hz - 0.004)), 0.0062, 0.0052),
        (Vector((hx, hy - 0.028, hz - 0.024)), 0.0068, 0.0048),
        (Vector((hx, hy - 0.027, hz - 0.048)), 0.0062, 0.0045),
        (Vector((hx, hy - 0.025, hz - 0.066)), 0.0048, 0.0038),
    ]
    ring_segs = 12
    rings: list[list[bmesh.types.BMVert]] = []
    for idx, (pt, rx, ry) in enumerate(spine):
        if idx < len(spine) - 1:
            tangent = (spine[idx + 1][0] - pt).normalized()
        else:
            tangent = (pt - spine[idx - 1][0]).normalized()
        up = Vector((1.0, 0.0, 0.0))
        side = tangent.cross(up).normalized()
        normal = side.cross(tangent).normalized()

        ring = []
        for s in range(ring_segs):
            ang = 2.0 * math.pi * s / ring_segs
            v_pos = pt + normal * (rx * math.cos(ang)) + side * (ry * math.sin(ang))
            ring.append(bm.verts.new(v_pos))
        rings.append(ring)

    for r_i in range(len(rings) - 1):
        r0 = rings[r_i]
        r1 = rings[r_i + 1]
        for s in range(ring_segs):
            sn = (s + 1) % ring_segs
            bm.faces.new([r0[s], r1[s], r1[sn], r0[sn]])

    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    lever = bpy.data.objects.new("Latch_Lever", mesh)
    lever.data.materials.append(mat_handle)
    collection.objects.link(lever)
    add_bevel(lever, width=0.0006, segments=2)
    set_smooth(lever)
    lever.parent = parent_empty


def build_prop() -> tuple[list[bpy.types.Object], int]:
    ensure_dirs()
    clear_scene()

    col = bpy.data.collections.new("BalconyWindowFrame")
    bpy.context.scene.collection.children.link(col)

    # Materials
    terrazzo_img = make_terrazzo_image(512)
    mat_terrazzo = create_material(
        "Mat_Terrazzo_Sill",
        (0.84, 0.80, 0.73, 1.0),
        metallic=0.0,
        roughness=0.40,
        image=terrazzo_img,
    )
    mat_plaster = create_material(
        "Mat_Plaster_Wall",
        (0.91, 0.88, 0.81, 1.0),
        metallic=0.0,
        roughness=0.86,
    )
    mat_alu = create_material(
        "Mat_Aluminum_Silver",
        (0.76, 0.79, 0.81, 1.0),
        metallic=0.88,
        roughness=0.28,
    )
    mat_handle = create_material(
        "Mat_Brushed_Handle",
        (0.83, 0.85, 0.87, 1.0),
        metallic=0.92,
        roughness=0.21,
    )
    mat_dark = create_material(
        "Mat_Hardware_Dark",
        (0.24, 0.26, 0.29, 1.0),
        metallic=0.75,
        roughness=0.38,
    )
    mat_rubber = create_material(
        "Mat_Rubber_Gasket",
        (0.14, 0.15, 0.17, 1.0),
        metallic=0.0,
        roughness=0.78,
    )
    mat_silicone = create_material(
        "Mat_Silicone_Seal",
        (0.80, 0.77, 0.71, 1.0),
        metallic=0.0,
        roughness=0.52,
    )
    mat_glass = create_material(
        "Mat_Window_Glass",
        (0.78, 0.88, 0.87, 1.0),
        metallic=0.0,
        roughness=0.05,
        alpha=0.26,
        ior=1.52,
    )

    # 1. Terrazzo Sill Base (Z = 0.0 .. 0.026)
    make_terrazzo_sill(mat_terrazzo, col)

    # 2. Cutaway Plaster Wall Reveal on left side (X = -0.14 .. -0.105)
    make_box(
        "Plaster_Wall_Jamb",
        (0.036, 0.116, 0.214),
        (-0.122, 0.018, 0.133),
        mat_plaster,
        bevel=0.0018,
        segments=2,
        collection=col,
    )

    # 3. Silicone Caulk Bead along sill-to-frame joint
    make_box(
        "Silicone_Caulk_Bottom",
        (0.240, 0.006, 0.005),
        (0.018, -0.021, 0.028),
        mat_silicone,
        bevel=0.0020,
        segments=2,
        collection=col,
    )

    # 4. Outer Silver-Aluminum Frame (bottom sill track + left vertical jamb)
    # Stepped cross-section for bottom track (extruded X from -0.104 to +0.138)
    sill_profile_yz = [
        (-0.020, 0.026),
        (0.032, 0.026),
        (0.032, 0.044),
        (0.020, 0.044),
        (0.020, 0.056),
        (0.006, 0.056),
        (0.006, 0.042),
        (-0.008, 0.042),
        (-0.008, 0.052),
        (-0.020, 0.052),
    ]
    make_extruded_profile(
        "Outer_Frame_Bottom",
        sill_profile_yz,
        -0.104,
        0.138,
        mat_alu,
        col,
        bevel=0.0009,
    )

    # Vertical jamb profile (extruded Z from 0.0522 to 0.238 to avoid coplanar overlap with sill track)
    jamb_profile_xy = [
        (-0.104, -0.020),
        (-0.074, -0.020),
        (-0.074, -0.008),
        (-0.084, -0.008),
        (-0.084, 0.008),
        (-0.074, 0.008),
        (-0.074, 0.022),
        (-0.088, 0.022),
        (-0.088, 0.032),
        (-0.104, 0.032),
    ]
    make_vertical_profile(
        "Outer_Frame_Jamb",
        jamb_profile_xy,
        0.0522,
        0.238,
        mat_alu,
        col,
        bevel=0.0009,
    )

    # Drainage weep-hole cap on the outer-front (+Y) face of the sill track
    make_box(
        "Drainage_Weep_Cap",
        (0.022, 0.004, 0.008),
        (0.055, 0.033, 0.035),
        mat_dark,
        bevel=0.0008,
        segments=2,
        collection=col,
    )

    # EPDM Rubber Gasket Strips in outer frame
    make_box(
        "Outer_Gasket_Bottom",
        (0.212, 0.005, 0.004),
        (0.032, -0.005, 0.044),
        mat_rubber,
        bevel=0.0006,
        segments=1,
        collection=col,
    )
    make_box(
        "Outer_Gasket_Jamb",
        (0.005, 0.006, 0.194),
        (-0.076, -0.005, 0.141),
        mat_rubber,
        bevel=0.0006,
        segments=1,
        collection=col,
    )

    # Striker keeper plate on the vertical jamb aligned with the latch
    make_box(
        "Frame_Striker_Plate",
        (0.008, 0.014, 0.036),
        (-0.073, -0.014, 0.151),
        mat_dark,
        bevel=0.0008,
        segments=2,
        collection=col,
    )

    # 5. Casement Window Sash (hinged on right cutaway side, latch corner on left cracked open +10 deg)
    sash_pivot = bpy.data.objects.new("Casement_Sash_Pivot", None)
    sash_pivot.location = Vector((0.129, -0.004, 0.046))
    sash_pivot.rotation_euler = Euler((0.0, 0.0, math.radians(10.0)), "XYZ")
    col.objects.link(sash_pivot)

    # Sash bottom rail (local X: -0.205 .. 0.0, Y: -0.016 .. 0.016, Z: 0.0 .. 0.036)
    sash_bottom_yz = [
        (-0.016, 0.0),
        (0.016, 0.0),
        (0.016, 0.026),
        (0.006, 0.026),
        (0.006, 0.036),
        (-0.006, 0.036),
        (-0.006, 0.028),
        (-0.016, 0.028),
    ]
    sb = make_extruded_profile(
        "Sash_Bottom_Rail",
        sash_bottom_yz,
        -0.205,
        0.0,
        mat_alu,
        col,
        bevel=0.0008,
    )
    sb.parent = sash_pivot

    # Sash vertical stile at the free-swinging latch side (local X: -0.205 .. -0.169)
    # Start Z at 0.0362 to avoid coplanar overlap with Sash_Bottom_Rail
    sash_stile_xy = [
        (-0.205, -0.016),
        (-0.169, -0.016),
        (-0.169, -0.006),
        (-0.177, -0.006),
        (-0.177, 0.006),
        (-0.169, 0.006),
        (-0.169, 0.016),
        (-0.205, 0.016),
    ]
    ss = make_vertical_profile(
        "Sash_Vertical_Stile",
        sash_stile_xy,
        0.0362,
        0.190,
        mat_alu,
        col,
        bevel=0.0008,
    )
    ss.parent = sash_pivot

    # Locking mushroom cam pin protruding from latch stile edge
    cam_pin = make_cylinder(
        "Sash_Lock_Cam_Pin",
        radius=0.0032,
        depth=0.007,
        location=(-0.207, -0.002, 0.102),
        rotation_euler=(0.0, math.radians(90.0), 0.0),
        mat=mat_dark,
        collection=col,
        segments=12,
        bevel=0.0004,
    )
    cam_pin.parent = sash_pivot

    # Inner glazing rubber gasket around glass
    gasket_b = make_box(
        "Sash_Glass_Gasket_Bottom",
        (0.172, 0.012, 0.005),
        (-0.087, 0.0, 0.037),
        mat_rubber,
        bevel=0.0006,
        segments=1,
        collection=col,
    )
    gasket_b.parent = sash_pivot

    gasket_v = make_box(
        "Sash_Glass_Gasket_Vert",
        (0.005, 0.012, 0.155),
        (-0.169, 0.0, 0.113),
        mat_rubber,
        bevel=0.0006,
        segments=1,
        collection=col,
    )
    gasket_v.parent = sash_pivot

    # Architectural glass pane
    glass = make_box(
        "Sash_Glass_Pane",
        (0.166, 0.006, 0.152),
        (-0.084, 0.0, 0.114),
        mat_glass,
        bevel=0.0004,
        segments=1,
        collection=col,
    )
    glass.parent = sash_pivot

    # Stainless friction stay / sill guide arm at bottom
    hinge_arm = make_box(
        "Friction_Stay_Arm",
        (0.085, 0.008, 0.003),
        (0.075, -0.001, 0.044),
        mat_dark,
        bevel=0.0005,
        segments=1,
        collection=col,
    )
    hinge_arm.rotation_euler = Euler((0.0, 0.0, math.radians(5.0)), "XYZ")

    # 6. Brushed Latch Handle on the sash vertical stile
    build_latch_handle(sash_pivot, mat_handle, mat_dark, col)

    # Apply modifiers & compute world bounding box to normalize X/Y center and Z=0 base
    bpy.context.view_layer.update()
    mesh_objs = [o for o in col.objects if o.type == "MESH"]
    for o in mesh_objs:
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

    bpy.context.view_layer.update()
    min_co = Vector((1e9, 1e9, 1e9))
    max_co = Vector((-1e9, -1e9, -1e9))
    for o in mesh_objs:
        mw = o.matrix_world
        for v in o.data.vertices:
            wc = mw @ v.co
            min_co.x = min(min_co.x, wc.x)
            min_co.y = min(min_co.y, wc.y)
            min_co.z = min(min_co.z, wc.z)
            max_co.x = max(max_co.x, wc.x)
            max_co.y = max(max_co.y, wc.y)
            max_co.z = max(max_co.z, wc.z)

    center_x = 0.5 * (min_co.x + max_co.x)
    center_y = 0.5 * (min_co.y + max_co.y)
    shift = Vector((-center_x, -center_y, -min_co.z))

    # Shift top-level objects in col
    for o in col.objects:
        if o.parent is None:
            o.location += shift

    bpy.context.view_layer.update()

    # Count total triangles
    total_tris = 0
    for o in mesh_objs:
        o.data.calc_loop_triangles()
        total_tris += len(o.data.loop_triangles)

    dims = max_co - min_co
    print(f"Normalized dims (m): X={dims.x:.4f}, Y={dims.y:.4f}, Z={dims.z:.4f}")
    print(f"Total triangles: {total_tris}")

    return mesh_objs, total_tris


def export_glb() -> None:
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview() -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = OUT_PNG

    # Warm 2700K world background
    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.28, 0.24, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 0.75

    # Warm studio floor disc (excluded from GLB export since we export before rendering)
    bpy.ops.mesh.primitive_plane_add(size=2.5, location=(0.0, 0.0, -0.001))
    floor = bpy.context.active_object
    floor_mat = create_material("Preview_Floor", (0.34, 0.29, 0.25, 1.0), roughness=0.82)
    floor.data.materials.append(floor_mat)

    # Warm 2700K Key, Fill, Rim lights
    def add_area_light(name: str, loc: tuple[float, float, float], rot_deg: tuple[float, float, float], energy: float, color: tuple[float, float, float], size: float) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = Vector(loc)
        lobj.rotation_euler = Euler([math.radians(a) for a in rot_deg], "XYZ")
        scene.collection.objects.link(lobj)

    # 2700K warm key light
    add_area_light("Key_2700K", (0.45, -0.55, 0.55), (50.0, 0.0, 38.0), 18.0, (1.0, 0.76, 0.52), 0.45)
    # Soft warm fill
    add_area_light("Fill_Warm", (-0.55, -0.45, 0.35), (60.0, 0.0, -50.0), 7.5, (1.0, 0.86, 0.72), 0.65)
    # Gentle rim light
    add_area_light("Rim_Light", (0.15, 0.60, 0.50), (-55.0, 0.0, 165.0), 10.0, (1.0, 0.82, 0.62), 0.40)

    # Camera framed at 3/4 cozy tabletop angle
    cam_data = bpy.data.cameras.new("Preview_Cam")
    cam_data.lens = 52.0
    cam = bpy.data.objects.new("Preview_Cam", cam_data)
    cam.location = Vector((0.32, -0.40, 0.28))
    direction = Vector((0.0, 0.0, 0.115)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam

    bpy.ops.render.render(write_still=True)


def verify_glb(path: str) -> None:
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        header = f.read(12)
    magic, version, length = struct.unpack("<4sII", header)
    assert magic == b"glTF", f"Invalid glTF magic: {magic!r}"
    assert version == 2, f"Unexpected glTF version: {version}"
    assert length == size, f"Length mismatch: header={length}, file={size}"
    print(f"Verified GLB: {path} ({size} bytes, glTF v{version})")


def main() -> None:
    _, total_tris = build_prop()
    assert 1500 <= total_tris <= 14000, f"Triangle count {total_tris} out of budget [1500, 14000]"
    export_glb()
    verify_glb(OUT_GLB)
    render_preview()
    print(f"Rendered preview: {OUT_PNG}")


if __name__ == "__main__":
    main()
