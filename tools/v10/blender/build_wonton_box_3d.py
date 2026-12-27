"""Deterministic Blender 4.5 LTS builder for wonton_box_3d.

Frosted translucent food container holding 10 neat hand-folded cream
wontons with a small sticky-note strip on the lid.

Exports:
  /home/dianrobot/pkson/game/assets/models/v10/wonton_box_3d.glb
Preview:
  /home/dianrobot/pkson/build/v10/glb_previews/wonton_box_3d_preview.png
"""

from __future__ import annotations

import json
import math
import os
import random
import struct
import sys

import bmesh
import bpy
from mathutils import Euler, Vector

OUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/wonton_box_3d.glb"
OUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/wonton_box_3d_preview.png"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.45,
    metallic: float = 0.0,
    alpha: float = 1.0,
    transmission: float = 0.0,
    subsurface: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    if alpha < 1.0:
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Alpha"].default_value = alpha
    if "Transmission Weight" in bsdf.inputs and transmission > 0.0:
        bsdf.inputs["Transmission Weight"].default_value = transmission
    if "Subsurface Weight" in bsdf.inputs and subsurface > 0.0:
        bsdf.inputs["Subsurface Weight"].default_value = subsurface
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def apply_smooth_and_weighted_normals(obj: bpy.types.Object) -> None:
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True
    mod = obj.modifiers.new(name="WeightedNormal", type="WEIGHTED_NORMAL")
    mod.keep_sharp = True
    mod.weight = 50


def rounded_rect_points(
    hx: float,
    hy: float,
    corner_r: float,
    segs_per_corner: int = 4,
) -> list[tuple[float, float]]:
    """Return 2D CCW loop of a rounded rectangle centered at (0, 0)."""
    r = min(corner_r, hx * 0.9, hy * 0.9)
    cx = hx - r
    cy = hy - r
    pts: list[tuple[float, float]] = []
    corners = [
        (cx, cy, 0.0),
        (-cx, cy, math.pi * 0.5),
        (-cx, -cy, math.pi),
        (cx, -cy, math.pi * 1.5),
    ]
    for ox, oy, start_ang in corners:
        for i in range(segs_per_corner + 1):
            ang = start_ang + (math.pi * 0.5) * (i / segs_per_corner)
            pts.append((ox + r * math.cos(ang), oy + r * math.sin(ang)))
    return pts


def create_extruded_profile_shell(
    name: str,
    rings_spec: list[tuple[float, float, float, float]],
    material: bpy.types.Material,
    corner_segs: int = 4,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> bpy.types.Object:
    """Build a watertight rounded-rect shell from (hx, hy, corner_r, z) rings."""
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []
    for hx, hy, cr, z in rings_spec:
        pts_2d = rounded_rect_points(hx, hy, cr, segs_per_corner=corner_segs)
        ring = [bm.verts.new((x, y, z)) for x, y in pts_2d]
        rings.append(ring)

    n = len(rings[0])
    for ri in range(len(rings) - 1):
        r0 = rings[ri]
        r1 = rings[ri + 1]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))

    if cap_bottom:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top:
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    apply_smooth_and_weighted_normals(obj)
    return obj


def create_wonton_mesh(
    bm: bmesh.types.BMesh,
    center: Vector,
    rot_z: float,
    scale_xy: float,
    seed: int,
) -> None:
    """Append one hand-folded Chinese yuanbao-style cream wonton to bm."""
    rng = random.Random(seed)
    cos_r = math.cos(rot_z)
    sin_r = math.sin(rot_z)

    def xform(lx: float, ly: float, lz: float) -> Vector:
        sx = lx * scale_xy
        sy = ly * scale_xy
        rx = sx * cos_r - sy * sin_r
        ry = sx * sin_r + sy * cos_r
        return Vector((center.x + rx, center.y + ry, center.z + lz))

    # Build a plump pillowy filling dome + folded crescent skirt (UV grid deformed)
    u_steps = 12
    v_steps = 6
    rings: list[list[bmesh.types.BMVert]] = []

    for vi in range(v_steps + 1):
        v = vi / v_steps  # 0 = bottom rim, 1 = top apex
        ring = []
        for ui in range(u_steps):
            ang = 2.0 * math.pi * ui / u_steps
            # Yuanbao wonton silhouette: wider along X, curved crescent bend in Y
            base_rx = 0.0155
            base_ry = 0.0115
            # Ruffle/pleat wave along the folded skirt
            pleat = 0.0014 * math.sin(ang * 5.0 + rng.uniform(-0.2, 0.2)) * (1.0 - v * 0.6)
            r_scale = math.sin(v * math.pi * 0.52) if v < 0.99 else 0.04
            # Pinch waist slightly near v=0.35 for classic wrapped dough look
            skirt_flare = 1.0 + 0.18 * math.exp(-((v - 0.18) ** 2) / 0.03)
            lx = (base_rx * math.cos(ang) * (1.0 - 0.65 * (v ** 1.6)) * skirt_flare) + pleat * 0.5
            ly = (base_ry * math.sin(ang) * (1.0 - 0.60 * (v ** 1.6)) * skirt_flare)
            # Gentle crescent curve
            ly += 0.0032 * (math.cos(ang) ** 2) * (1.0 - v * 0.5)
            lz = 0.001 + 0.0195 * math.sin(v * math.pi * 0.5) + 0.0015 * math.cos(ang * 2.0) * (1.0 - v)
            if v == 0:
                lx *= 0.78
                ly *= 0.78
                lz = 0.0
            elif v == 1.0:
                lx *= 0.12
                ly *= 0.12
            ring.append(bm.verts.new(xform(lx, ly, lz)))
        rings.append(ring)

    for vi in range(v_steps):
        r0 = rings[vi]
        r1 = rings[vi + 1]
        for ui in range(u_steps):
            uj = (ui + 1) % u_steps
            bm.faces.new((r0[ui], r0[uj], r1[uj], r1[ui]))

    # Cap bottom & top
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def create_sticky_note(mat_note: bpy.types.Material, mat_tape: bpy.types.Material) -> list[bpy.types.Object]:
    """Create a small blank pastel sticky-note strip with a masking-tape tab on the lid."""
    objs: list[bpy.types.Object] = []

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.036, -0.018, 0.0569))
    note = bpy.context.active_object
    note.name = "Sticky_Note_Strip"
    note.scale = (0.056, 0.026, 0.0010)
    note.rotation_euler = Euler((0.0, 0.0, math.radians(-5.5)), "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    note.data.materials.append(mat_note)
    objs.append(note)

    # Small semi-transparent masking tape tab pinning the left edge of the note
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.008, -0.015, 0.0577))
    tape = bpy.context.active_object
    tape.name = "Sticky_Note_Tape"
    tape.scale = (0.012, 0.016, 0.0006)
    tape.rotation_euler = Euler((0.0, 0.0, math.radians(8.0)), "XYZ")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    tape.data.materials.append(mat_tape)
    objs.append(tape)

    return objs


def build_wonton_box() -> list[bpy.types.Object]:
    mat_box = make_pbr_material(
        "Plastic_FrostedBox",
        base_color=(0.88, 0.87, 0.83, 1.0),
        roughness=0.34,
        alpha=0.38,
        transmission=0.50,
    )
    mat_lid = make_pbr_material(
        "Plastic_FrostedLid",
        base_color=(0.92, 0.91, 0.88, 1.0),
        roughness=0.26,
        alpha=0.28,
        transmission=0.65,
    )
    mat_wonton = make_pbr_material(
        "Dough_CreamWonton",
        base_color=(0.86, 0.75, 0.54, 1.0),
        roughness=0.52,
        subsurface=0.22,
    )
    mat_note = make_pbr_material(
        "Paper_StickyNote",
        base_color=(0.92, 0.80, 0.48, 1.0),
        roughness=0.84,
    )
    mat_tape = make_pbr_material(
        "Tape_KraftTab",
        base_color=(0.76, 0.62, 0.44, 1.0),
        roughness=0.68,
        alpha=0.82,
    )

    objs: list[bpy.types.Object] = []

    # 1. Frosted container base (outer + inner wall profile, resting at Z = 0.0)
    objs.append(
        create_extruded_profile_shell(
            "Container_Base",
            [
                (0.096, 0.056, 0.012, 0.000),
                (0.099, 0.059, 0.013, 0.003),
                (0.105, 0.064, 0.014, 0.047),
                (0.109, 0.068, 0.015, 0.049),
                (0.109, 0.068, 0.015, 0.052),
                (0.103, 0.062, 0.013, 0.052),
                (0.102, 0.061, 0.013, 0.046),
                (0.096, 0.056, 0.011, 0.005),
            ],
            mat_box,
            corner_segs=4,
            cap_bottom=True,
            cap_top=True,
        )
    )

    # 2. 10 Neat Hand-Folded Cream Wontons (2 rows x 5 cols) inside the box
    bm_wontons = bmesh.new()
    xs = [-0.072, -0.036, 0.0, 0.036, 0.072]
    ys = [-0.027, 0.027]
    rng = random.Random(2026)
    idx = 0
    for row_i, y in enumerate(ys):
        for col_i, x in enumerate(xs):
            idx += 1
            jx = rng.uniform(-0.0012, 0.0012)
            jy = rng.uniform(-0.0012, 0.0012)
            rot = (math.pi if row_i == 1 else 0.0) + rng.uniform(-0.10, 0.10)
            sc = rng.uniform(0.97, 1.03)
            create_wonton_mesh(
                bm_wontons,
                center=Vector((x + jx, y + jy, 0.0052)),
                rot_z=rot,
                scale_xy=sc,
                seed=100 + idx,
            )

    bmesh.ops.recalc_face_normals(bm_wontons, faces=bm_wontons.faces)
    w_mesh = bpy.data.meshes.new("Wontons_10")
    bm_wontons.to_mesh(w_mesh)
    bm_wontons.free()
    w_obj = bpy.data.objects.new("Wontons_10", w_mesh)
    bpy.context.collection.objects.link(w_obj)
    w_obj.data.materials.append(mat_wonton)
    apply_smooth_and_weighted_normals(w_obj)
    objs.append(w_obj)

    # 3. Frosted translucent lid with recessed center well
    objs.append(
        create_extruded_profile_shell(
            "Container_Lid",
            [
                (0.111, 0.070, 0.016, 0.049),
                (0.112, 0.071, 0.016, 0.056),
                (0.110, 0.069, 0.015, 0.060),
                (0.103, 0.062, 0.013, 0.060),
                (0.099, 0.058, 0.012, 0.056),
            ],
            mat_lid,
            corner_segs=4,
            cap_bottom=False,
            cap_top=True,
        )
    )

    # 4. Small sticky-note strip on lid
    objs.extend(create_sticky_note(mat_note, mat_tape))
    return objs


def export_glb(filepath: str) -> None:
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_normals=True,
        export_texcoords=True,
    )


def render_preview(filepath: str) -> None:
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.filepath = filepath
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    world = bpy.data.worlds.new("WarmStudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.22, depth=0.012, location=(0.0, 0.0, -0.006))
    table = bpy.context.active_object
    table.data.materials.append(make_pbr_material("Table_WarmOak", (0.28, 0.18, 0.11, 1.0), roughness=0.65))

    def add_area_light(name: str, loc: tuple[float, float, float], target: Vector, energy: float, color: tuple[float, float, float], size: float) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.color = color
        ldata.size = size
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = (target - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    target = Vector((0.0, 0.0, 0.03))
    add_area_light("Key_2700K", (0.38, -0.42, 0.48), target, 14.0, (1.0, 0.78, 0.56), 0.40)
    add_area_light("Fill_Warm", (-0.45, -0.30, 0.30), target, 5.5, (1.0, 0.86, 0.72), 0.55)
    add_area_light("Rim_Warm", (-0.20, 0.45, 0.42), target, 10.0, (1.0, 0.80, 0.60), 0.35)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_loc = Vector((0.21, -0.30, 0.23))
    cam_obj.location = cam_loc
    cam_obj.rotation_euler = (Vector((0.0, 0.0, 0.028)) - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath: str) -> tuple[bool, int, int, int]:
    with open(filepath, "rb") as f:
        header = f.read(12)
        if len(header) < 12:
            return False, 0, 0, 0
        magic, ver, length = struct.unpack("<4sII", header)
        clen, _ = struct.unpack("<II", f.read(8))
        j = json.loads(f.read(clen))
        tris = sum(
            j["accessors"][pr["indices"]]["count"] // 3
            for m in j.get("meshes", [])
            for pr in m.get("primitives", [])
        )
        return magic == b"glTF", ver, length, tris


def main() -> None:
    clear_scene()
    build_wonton_box()
    bpy.context.view_layer.update()

    export_glb(OUT_GLB)
    valid, ver, glb_len, tris = verify_glb(OUT_GLB)
    if not valid or ver != 2 or glb_len <= 0:
        print(f"ERROR: Invalid GLB exported at {OUT_GLB}", file=sys.stderr)
        sys.exit(1)

    render_preview(OUT_PREVIEW)
    print(f"GLB_OK path={OUT_GLB} bytes={glb_len} tris={tris} preview={OUT_PREVIEW}")


if __name__ == "__main__":
    main()
