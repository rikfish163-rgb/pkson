"""Deterministic Blender 4.5.18 LTS builder for Wave 2B Prop: ginger_tea_cup_3d.

Clear warm-tinted glass mug holding amber ginger infusion with 3 floating
translucent ginger slices.
"""

import math
import os
import struct

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


OUTPUT_GLB = "/home/dianrobot/pkson/game/assets/models/v10/ginger_tea_cup_3d.glb"
OUTPUT_PREVIEW = "/home/dianrobot/pkson/build/v10/glb_previews/ginger_tea_cup_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def make_material(
    name,
    base_color,
    roughness=0.45,
    metallic=0.0,
    specular=0.5,
    alpha=1.0,
    coat_weight=0.0,
    double_sided=False,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = (*base_color[:3], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    bsdf.inputs["Alpha"].default_value = alpha

    if alpha < 1.0:
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        if hasattr(mat, "surface_render_method"):
            mat.surface_render_method = "BLENDED"

    mat.use_backface_culling = not double_sided
    return mat


def create_mesh_object(name, bm, material=None, materials=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if materials:
        for m in materials:
            obj.data.materials.append(m)
    elif material is not None:
        obj.data.materials.append(material)
    set_smooth(obj)
    return obj


def lathe_profile(bm, profile_rz, n_seg=48, mat_idx=0):
    """Revolve a closed or open (r, z) profile around the Z axis."""
    rings = []
    for r, z in profile_rz:
        if r <= 1e-6:
            v = bm.verts.new((0.0, 0.0, z))
            rings.append([v])
        else:
            ring = []
            for i in range(n_seg):
                ang = (i / n_seg) * 2.0 * math.pi
                ring.append(bm.verts.new((math.cos(ang) * r, math.sin(ang) * r, z)))
            rings.append(ring)

    for idx in range(len(rings) - 1):
        r0 = rings[idx]
        r1 = rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for i in range(n_seg):
                ni = (i + 1) % n_seg
                f = bm.faces.new((c, r1[i], r1[ni]))
                f.material_index = mat_idx
        elif len(r0) > 1 and len(r1) == 1:
            c = r1[0]
            for i in range(n_seg):
                ni = (i + 1) % n_seg
                f = bm.faces.new((r0[i], c, r0[ni]))
                f.material_index = mat_idx
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(n_seg):
                ni = (i + 1) % n_seg
                f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
                f.material_index = mat_idx


def build_glass_mug(mat_glass):
    """Build a thick-bottomed, softly flared glass mug with a rounded D-handle."""
    bm = bmesh.new()

    # Closed outer-to-inner cross-section profile (r, z)
    profile = [
        (0.0, 0.0),
        (0.046, 0.0),
        (0.053, 0.004),
        (0.057, 0.014),
        (0.058, 0.045),
        (0.060, 0.085),
        (0.062, 0.125),
        (0.063, 0.142),
        # Rounded lip
        (0.0625, 0.1465),
        (0.0605, 0.1485),
        (0.0585, 0.1465),
        # Inner wall
        (0.0575, 0.125),
        (0.0555, 0.085),
        (0.0535, 0.045),
        (0.0510, 0.020),
        (0.0450, 0.014),
        (0.0, 0.013),
    ]
    lathe_profile(bm, profile, n_seg=48, mat_idx=0)
    mug_obj = create_mesh_object("GingerTea_GlassMug", bm, material=mat_glass)

    # Rounded D-handle on +X side
    hbm = bmesh.new()
    n_arc = 22
    n_tube = 14
    arc_pts = []
    for i in range(n_arc):
        u = i / (n_arc - 1)  # 0 (bottom attachment) -> 1 (top attachment)
        ang = -0.45 * math.pi + u * 0.90 * math.pi
        # Smooth D-curve
        x = 0.056 + 0.044 * (math.cos(ang) ** 0.85)
        z = 0.078 + 0.044 * math.sin(ang)
        arc_pts.append(Vector((x, 0.0, z)))

    rings = []
    for i, p in enumerate(arc_pts):
        if i == 0:
            tangent = (arc_pts[1] - arc_pts[0]).normalized()
        elif i == n_arc - 1:
            tangent = (arc_pts[-1] - arc_pts[-2]).normalized()
        else:
            tangent = (arc_pts[i + 1] - arc_pts[i - 1]).normalized()

        side = Vector((0.0, 1.0, 0.0))
        binorm = tangent.cross(side).normalized()

        # Slightly wider at attachment ends, comfortable oval grip in middle
        u = i / (n_arc - 1)
        flare = 1.0 + 0.18 * ((2.0 * u - 1.0) ** 4)
        ry = 0.0082 * flare
        rz = 0.0062 * flare

        ring = []
        for k in range(n_tube):
            ka = (k / n_tube) * 2.0 * math.pi
            pt = p + side * (math.cos(ka) * ry) + binorm * (math.sin(ka) * rz)
            ring.append(hbm.verts.new(pt))
        rings.append(ring)

    for i in range(n_arc - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(n_tube):
            nk = (k + 1) % n_tube
            hbm.faces.new((r0[k], r0[nk], r1[nk], r1[k]))

    # Cap ends inside glass wall
    c0 = hbm.verts.new(arc_pts[0])
    for k in range(n_tube):
        nk = (k + 1) % n_tube
        hbm.faces.new((c0, rings[0][nk], rings[0][k]))

    c1 = hbm.verts.new(arc_pts[-1])
    for k in range(n_tube):
        nk = (k + 1) % n_tube
        hbm.faces.new((c1, rings[-1][k], rings[-1][nk]))

    handle_obj = create_mesh_object("GingerTea_Handle", hbm, material=mat_glass)
    return [mug_obj, handle_obj]


def build_amber_tea(mat_tea):
    """Build the warm amber ginger infusion liquid with a subtle meniscus."""
    bm = bmesh.new()
    profile = [
        (0.0, 0.014),
        (0.0445, 0.0148),
        (0.0502, 0.0205),
        (0.0527, 0.045),
        (0.0547, 0.085),
        (0.0562, 0.112),
        # Meniscus curve up slightly at glass edge, then flat center
        (0.0545, 0.1108),
        (0.0480, 0.1102),
        (0.0, 0.1100),
    ]
    lathe_profile(bm, profile, n_seg=48, mat_idx=0)
    return create_mesh_object("GingerTea_Liquid", bm, material=mat_tea)


def build_ginger_slice(name, location, rotation_euler, scale, phase, mat_flesh, mat_peel):
    """Build an organic knobby translucent ginger slice with thin peel rim."""
    bm = bmesh.new()
    n_seg = 28
    half_t = 0.0020

    def slice_radius(theta):
        # Asymmetric 2-3 lobe ginger root silhouette
        return (
            0.019
            + 0.0045 * math.sin(theta * 2.0 + phase)
            + 0.0028 * math.cos(theta * 3.0 - phase * 1.3)
            + 0.0012 * math.sin(theta * 5.0 + 0.7)
        )

    # Rings: top center, top inner, top outer, bottom outer, bottom inner, bottom center
    top_center = bm.verts.new((0.0, 0.0, half_t))
    bot_center = bm.verts.new((0.0, 0.0, -half_t))

    top_mid = []
    top_edge = []
    bot_edge = []
    bot_mid = []

    for i in range(n_seg):
        theta = (i / n_seg) * 2.0 * math.pi
        r = slice_radius(theta)
        ca, sa = math.cos(theta), math.sin(theta)
        top_mid.append(bm.verts.new((ca * r * 0.58, sa * r * 0.58, half_t * 1.05)))
        top_edge.append(bm.verts.new((ca * r, sa * r, half_t * 0.72)))
        bot_edge.append(bm.verts.new((ca * r, sa * r, -half_t * 0.72)))
        bot_mid.append(bm.verts.new((ca * r * 0.58, sa * r * 0.58, -half_t * 1.05)))

    for i in range(n_seg):
        ni = (i + 1) % n_seg
        # Top flesh (mat_idx = 0)
        f1 = bm.faces.new((top_center, top_mid[i], top_mid[ni]))
        f1.material_index = 0
        f2 = bm.faces.new((top_mid[i], top_edge[i], top_edge[ni], top_mid[ni]))
        f2.material_index = 0

        # Peel rim (mat_idx = 1)
        fr = bm.faces.new((top_edge[i], bot_edge[i], bot_edge[ni], top_edge[ni]))
        fr.material_index = 1

        # Bottom flesh (mat_idx = 0)
        fb1 = bm.faces.new((bot_edge[i], bot_mid[i], bot_mid[ni], bot_edge[ni]))
        fb1.material_index = 0
        fb2 = bm.faces.new((bot_center, bot_mid[ni], bot_mid[i]))
        fb2.material_index = 0

    obj = create_mesh_object(name, bm, materials=[mat_flesh, mat_peel])
    obj.location = location
    obj.rotation_euler = rotation_euler
    obj.scale = (scale, scale, scale)
    return obj


def get_world_bbox(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            co = eval_obj.matrix_world @ v.co
            min_co.x = min(min_co.x, co.x)
            min_co.y = min(min_co.y, co.y)
            min_co.z = min(min_co.z, co.z)
            max_co.x = max(max_co.x, co.x)
            max_co.y = max(max_co.y, co.y)
            max_co.z = max(max_co.z, co.z)
        eval_obj.to_mesh_clear()
    return min_co, max_co


def count_evaluated_tris(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total = 0
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total


def normalize_prop_objects(objs):
    min_co, max_co = get_world_bbox(objs)
    cx = 0.5 * (min_co.x + max_co.x)
    cy = 0.5 * (min_co.y + max_co.y)
    shift = Vector((-cx, -cy, -min_co.z))
    for obj in objs:
        obj.location += shift
    bpy.context.view_layer.update()


def export_glb(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )


def render_preview(prop_objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    min_co, max_co = get_world_bbox(prop_objs)
    center_z = 0.5 * (min_co.z + max_co.z)

    floor_bm = bmesh.new()
    bmesh.ops.create_grid(floor_bm, x_segments=1, y_segments=1, size=1.2)
    mat_floor = make_material("PreviewFloor", (0.76, 0.70, 0.62), roughness=0.82, specular=0.25)
    create_mesh_object("Preview_Floor", floor_bm, material=mat_floor)

    def add_area_light(name, loc, target, color, energy, size):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.color = color
        ldata.energy = energy
        ldata.size = size
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = loc
        direction = Vector(target) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    target = (0.0, 0.0, center_z)
    add_area_light("KeyLight_2700K", (0.48, -0.45, 0.56), target, (1.0, 0.84, 0.64), 18.0, 0.45)
    add_area_light("FillLight_Warm", (-0.50, -0.35, 0.36), target, (0.96, 0.89, 0.78), 7.5, 0.55)
    add_area_light("RimLight_Warm", (-0.25, 0.55, 0.45), target, (1.0, 0.86, 0.66), 14.0, 0.40)

    world = bpy.data.worlds.new("WarmStudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.28, 0.24, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 0.7

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 54.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_pos = Vector((0.23, -0.29, 0.25))
    cam_obj.location = cam_pos
    cam_dir = Vector((0.0, 0.0, center_z + 0.008)) - cam_pos
    cam_obj.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath):
    with open(filepath, "rb") as f:
        header = f.read(12)
    magic, version, total_len = struct.unpack("<4sII", header)
    assert magic == b"glTF", f"Invalid glTF magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return os.path.getsize(filepath), total_len


def main():
    clear_scene()

    mat_glass = make_material(
        "WarmGlassMug",
        base_color=(0.94, 0.90, 0.80),
        roughness=0.05,
        specular=0.72,
        alpha=0.16,
        coat_weight=0.55,
        double_sided=False,
    )
    mat_tea = make_material(
        "AmberGingerTea",
        base_color=(0.56, 0.27, 0.02),
        roughness=0.05,
        specular=0.38,
        alpha=0.88,
        coat_weight=0.25,
        double_sided=False,
    )
    mat_ginger_flesh = make_material(
        "GingerSliceFlesh",
        base_color=(0.92, 0.76, 0.26),
        roughness=0.28,
        specular=0.45,
        alpha=0.88,
    )
    mat_ginger_peel = make_material(
        "GingerSlicePeel",
        base_color=(0.40, 0.24, 0.08),
        roughness=0.65,
        specular=0.30,
    )

    prop_objs = []
    prop_objs.extend(build_glass_mug(mat_glass))
    prop_objs.append(build_amber_tea(mat_tea))

    # 3 floating translucent ginger slices near the meniscus
    prop_objs.append(
        build_ginger_slice(
            "GingerTea_Slice_1",
            location=(-0.015, 0.012, 0.1108),
            rotation_euler=Euler((0.10, -0.07, 0.45), "XYZ"),
            scale=1.08,
            phase=0.3,
            mat_flesh=mat_ginger_flesh,
            mat_peel=mat_ginger_peel,
        )
    )
    prop_objs.append(
        build_ginger_slice(
            "GingerTea_Slice_2",
            location=(0.017, -0.008, 0.1098),
            rotation_euler=Euler((-0.12, 0.12, 2.10), "XYZ"),
            scale=0.95,
            phase=1.7,
            mat_flesh=mat_ginger_flesh,
            mat_peel=mat_ginger_peel,
        )
    )
    prop_objs.append(
        build_ginger_slice(
            "GingerTea_Slice_3",
            location=(-0.005, -0.021, 0.1082),
            rotation_euler=Euler((0.16, 0.14, -1.05), "XYZ"),
            scale=0.88,
            phase=3.1,
            mat_flesh=mat_ginger_flesh,
            mat_peel=mat_ginger_peel,
        )
    )

    normalize_prop_objects(prop_objs)
    min_co, max_co = get_world_bbox(prop_objs)
    dims = max_co - min_co
    tri_count = count_evaluated_tris(prop_objs)

    export_glb(prop_objs, OUTPUT_GLB)
    file_bytes, gltf_len = verify_glb(OUTPUT_GLB)
    render_preview(prop_objs, OUTPUT_PREVIEW)

    print(
        f"[ginger_tea_cup_3d] dims=({dims.x:.3f}, {dims.y:.3f}, {dims.z:.3f})m "
        f"tris={tri_count} glb_bytes={file_bytes} gltf_len={gltf_len}"
    )


if __name__ == "__main__":
    main()
