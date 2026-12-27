"""Build Prop 10: folded_umbrella_3d.glb

Damp slate-navy compact folding umbrella tucked neatly inside a translucent
matte vinyl sleeve with a wooden hook handle and woven wrist loop.

Outputs:
  - /home/dianrobot/pkson/game/assets/models/v10/folded_umbrella_3d.glb
  - /home/dianrobot/pkson/build/v10/glb_previews/folded_umbrella_3d_preview.png

Run with:
  blender --background --python /home/dianrobot/pkson/tools/v10/blender/build_folded_umbrella_3d.py
"""

import json
import math
import os
import struct
import bpy
import bmesh
from mathutils import Matrix, Vector


GLB_PATH = "/home/dianrobot/pkson/game/assets/models/v10/folded_umbrella_3d.glb"
PREVIEW_PATH = "/home/dianrobot/pkson/build/v10/glb_previews/folded_umbrella_3d_preview.png"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_dirs():
    os.makedirs(os.path.dirname(GLB_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)


def set_smooth_shading(obj):
    if obj.type != "MESH":
        return
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_weighted_normal_bevel(obj, width=0.0008, segments=2):
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = width
    bev.segments = segments
    bev.limit_method = "ANGLE"
    bev.angle_limit = math.radians(32.0)
    bev.harden_normals = False


def make_materials():
    mats = {}

    # 1. Damp Slate-Navy Canopy Fabric
    mat_canopy = bpy.data.materials.new("Mat_DampSlateNavy")
    mat_canopy.use_nodes = True
    nt = mat_canopy.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.045, 0.075, 0.130, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.48
    bsdf.inputs["Sheen Weight"].default_value = 0.08
    bsdf.inputs["Sheen Roughness"].default_value = 0.35
    bsdf.inputs["Sheen Tint"].default_value = (0.12, 0.18, 0.28, 1.0)
    bsdf.inputs["Coat Weight"].default_value = 0.22
    bsdf.inputs["Coat Roughness"].default_value = 0.18

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 42.0
    noise.inputs["Detail"].default_value = 5.0
    noise.inputs["Roughness"].default_value = 0.65

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (0.26, 0.26, 0.26, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (0.48, 0.48, 0.48, 1.0)

    col_ramp = nt.nodes.new("ShaderNodeValToRGB")
    col_ramp.color_ramp.elements[0].position = 0.2
    col_ramp.color_ramp.elements[0].color = (0.022, 0.050, 0.130, 1.0)
    col_ramp.color_ramp.elements[1].position = 0.8
    col_ramp.color_ramp.elements[1].color = (0.042, 0.085, 0.195, 1.0)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.05
    bump.inputs["Distance"].default_value = 0.001

    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(noise.outputs["Fac"], col_ramp.inputs["Fac"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(col_ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["canopy"] = mat_canopy

    # 2. Translucent Matte Vinyl Sleeve
    mat_vinyl = bpy.data.materials.new("Mat_TranslucentMatteVinyl")
    mat_vinyl.use_nodes = True
    mat_vinyl.blend_method = "BLEND" if hasattr(mat_vinyl, "blend_method") else "OPAQUE"
    nt = mat_vinyl.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.72, 0.76, 0.82, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.34
    bsdf.inputs["IOR"].default_value = 1.48
    bsdf.inputs["Specular IOR Level"].default_value = 0.65
    bsdf.inputs["Alpha"].default_value = 0.14
    bsdf.inputs["Coat Weight"].default_value = 0.18
    bsdf.inputs["Coat Roughness"].default_value = 0.26

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 85.0
    noise.inputs["Detail"].default_value = 3.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.025
    bump.inputs["Distance"].default_value = 0.0005

    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["vinyl"] = mat_vinyl

    # 3. Frosted Vinyl Cuff / Seam Binding (slightly more opaque edge)
    mat_cuff = bpy.data.materials.new("Mat_VinylBinding")
    mat_cuff.use_nodes = True
    nt = mat_cuff.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.10, 0.13, 0.19, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.65
    bsdf.inputs["Sheen Weight"].default_value = 0.06
    bsdf.inputs["Sheen Tint"].default_value = (0.14, 0.18, 0.26, 1.0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["cuff"] = mat_cuff

    # 4. Warm Honey-Walnut Wooden Hook Handle
    mat_wood = bpy.data.materials.new("Mat_WarmWalnutWood")
    mat_wood.use_nodes = True
    nt = mat_wood.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.36
    bsdf.inputs["Coat Weight"].default_value = 0.24
    bsdf.inputs["Coat Roughness"].default_value = 0.24

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (3.5, 18.0, 18.0)

    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "X"
    wave.inputs["Scale"].default_value = 5.5
    wave.inputs["Distortion"].default_value = 4.5
    wave.inputs["Detail"].default_value = 4.0
    wave.inputs["Detail Scale"].default_value = 1.5

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.22
    ramp.color_ramp.elements[0].color = (0.12, 0.055, 0.024, 1.0)
    ramp.color_ramp.elements[1].position = 0.85
    ramp.color_ramp.elements[1].color = (0.28, 0.145, 0.062, 1.0)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.04
    bump.inputs["Distance"].default_value = 0.0006

    nt.links.new(tex_coord.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["wood"] = mat_wood

    # 5. Brushed Warm Brass / Champagne Metal (collar, ferrule, eyelet, snap)
    mat_brass = bpy.data.materials.new("Mat_BrushedBrass")
    mat_brass.use_nodes = True
    nt = mat_brass.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.68, 0.54, 0.32, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.92
    bsdf.inputs["Roughness"].default_value = 0.30
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["brass"] = mat_brass

    # 6. Matte Charcoal Gunmetal / Rubberized Tip
    mat_rubber = bpy.data.materials.new("Mat_CharcoalRubber")
    mat_rubber.use_nodes = True
    nt = mat_rubber.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.10, 0.11, 0.13, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = 0.72
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["rubber"] = mat_rubber

    # 7. Woven Wrist Loop Cord (deep slate-charcoal braided cord)
    mat_cord = bpy.data.materials.new("Mat_WovenCord")
    mat_cord.use_nodes = True
    nt = mat_cord.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.08, 0.11, 0.16, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Sheen Weight"].default_value = 0.08
    bsdf.inputs["Sheen Tint"].default_value = (0.15, 0.20, 0.28, 1.0)

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.inputs["Scale"].default_value = 45.0
    wave.inputs["Distortion"].default_value = 1.5
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.14
    bump.inputs["Distance"].default_value = 0.0005

    nt.links.new(tex_coord.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["cord"] = mat_cord

    # 8. Rainwater Droplets (clear high-gloss beads)
    mat_drop = bpy.data.materials.new("Mat_RainDrop")
    mat_drop.use_nodes = True
    mat_drop.blend_method = "BLEND" if hasattr(mat_drop, "blend_method") else "OPAQUE"
    nt = mat_drop.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.90, 0.94, 0.98, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["IOR"].default_value = 1.333
    bsdf.inputs["Alpha"].default_value = 0.55
    bsdf.inputs["Specular IOR Level"].default_value = 0.85
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    mats["drop"] = mat_drop

    return mats


def create_pleated_canopy(mat):
    """Create the damp slate-navy folded umbrella canopy with 9 organic pleats."""
    bm = bmesh.new()
    n_x = 18
    n_theta = 36
    x_start = -0.112
    x_end = 0.072
    pleats = 9

    rings = []
    for ix in range(n_x):
        t = ix / (n_x - 1)
        x = x_start + t * (x_end - x_start)

        # Taper at both ends: narrower at tip (t=0), fullest in middle, gathered at collar (t=1)
        if t < 0.12:
            env = 0.34 + 0.66 * math.sin((t / 0.12) * math.pi * 0.5)
        elif t > 0.88:
            u = (1.0 - t) / 0.12
            env = 0.48 + 0.52 * math.sin(u * math.pi * 0.5)
        else:
            # Slight gentle swell in the middle
            env = 1.0 + 0.06 * math.sin(((t - 0.12) / 0.76) * math.pi)

        # Subtle waist where the tie strap cinches around t ~ 0.62
        cinch = 1.0 - 0.10 * math.exp(-((t - 0.62) / 0.055) ** 2)
        base_r = 0.0205 * env * cinch

        # Slight twist along length for realistic rolled cloth
        twist = 0.42 * t

        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            pleat_amp = 0.0028 * env * (0.45 + 0.55 * math.sin(t * math.pi))
            r = base_r + pleat_amp * math.cos(pleats * (theta + twist))
            # Subtle gravity sag on bottom (-Z)
            y = r * math.cos(theta)
            z = r * math.sin(theta)
            if z < 0:
                z *= 0.90
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for ix in range(n_x - 1):
        r0 = rings[ix]
        r1 = rings[ix + 1]
        for it in range(n_theta):
            it_next = (it + 1) % n_theta
            bm.faces.new((r0[it], r0[it_next], r1[it_next], r1[it]))

    # Cap ends
    tip_center = bm.verts.new((x_start - 0.003, 0.0, 0.0))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((tip_center, rings[0][it_next], rings[0][it]))

    base_center = bm.verts.new((x_end + 0.002, 0.0, 0.0))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((rings[-1][it], rings[-1][it_next], base_center))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("FoldedCanopyMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("FoldedCanopy", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_shading(obj)
    return obj


def create_tie_strap(mat_canopy, mat_brass):
    """Create the wrap-around velcro/snap tie strap cinched around the folded canopy."""
    bm = bmesh.new()
    n_theta = 32
    x_center = 0.002
    half_w = 0.0085
    r_strap = 0.0205

    rings = []
    for ix, x in enumerate((x_center - half_w, x_center + half_w)):
        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            y = r_strap * math.cos(theta)
            z = r_strap * math.sin(theta) * (0.92 if math.sin(theta) < 0 else 1.0)
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((rings[0][it], rings[0][it_next], rings[1][it_next], rings[1][it]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("TieStrapMesh")
    bm.to_mesh(mesh)
    bm.free()

    strap_obj = bpy.data.objects.new("TieStrap", mesh)
    bpy.context.collection.objects.link(strap_obj)
    strap_obj.data.materials.append(mat_canopy)
    solid = strap_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0014
    solid.offset = 1.0
    set_smooth_shading(strap_obj)

    # Small brass snap button on top-front of strap
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16,
        radius=0.0032,
        depth=0.0022,
        location=(x_center, -r_strap * 0.65, r_strap * 0.78),
        rotation=(math.radians(40), 0.0, 0.0),
    )
    snap_obj = bpy.context.active_object
    snap_obj.name = "TieStrapSnap"
    snap_obj.data.materials.append(mat_brass)
    add_weighted_normal_bevel(snap_obj, width=0.0004, segments=2)
    set_smooth_shading(snap_obj)

    return [strap_obj, snap_obj]


def create_vinyl_sleeve(mat_vinyl, mat_cuff):
    """Create the translucent matte vinyl sleeve with slight organic creases and bound cuff."""
    bm = bmesh.new()
    n_x = 18
    n_theta = 32
    x_start = -0.118
    x_end = 0.068

    rings = []
    for ix in range(n_x):
        t = ix / (n_x - 1)
        x = x_start + t * (x_end - x_start)

        # Closed rounded pocket at t=0, slightly flared open mouth at t=1
        if t < 0.08:
            env = 0.38 + 0.62 * math.sin((t / 0.08) * math.pi * 0.5)
        else:
            env = 0.98 + 0.14 * ((t - 0.08) / 0.92) ** 0.7

        r_base = 0.0238 * env
        ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            # Gentle vinyl crinkles + slight side heat-seal seam ridge at theta ~ 0
            crinkle = 0.0007 * math.sin(5 * theta + 6.0 * t) + 0.0004 * math.cos(7 * theta - 4.0 * t)
            seam = 0.0014 * math.exp(-((theta - 0.0) / 0.14) ** 2)
            r = r_base + crinkle + seam
            y = r * math.cos(theta)
            z = r * math.sin(theta)
            if z < 0:
                z *= 0.91
            ring.append(bm.verts.new((x, y, z)))
        rings.append(ring)

    for ix in range(n_x - 1):
        r0 = rings[ix]
        r1 = rings[ix + 1]
        for it in range(n_theta):
            it_next = (it + 1) % n_theta
            bm.faces.new((r0[it], r0[it_next], r1[it_next], r1[it]))

    # Closed tip at x_start
    tip_center = bm.verts.new((x_start - 0.002, 0.0, 0.0))
    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm.faces.new((tip_center, rings[0][it_next], rings[0][it]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("VinylSleeveMesh")
    bm.to_mesh(mesh)
    bm.free()

    sleeve_obj = bpy.data.objects.new("VinylSleeve", mesh)
    bpy.context.collection.objects.link(sleeve_obj)
    sleeve_obj.data.materials.append(mat_vinyl)
    solid = sleeve_obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = 0.0009
    solid.offset = 1.0
    set_smooth_shading(sleeve_obj)

    # Bound fabric cuff ring at the open mouth of the vinyl sleeve
    bm_cuff = bmesh.new()
    cuff_rings = []
    for cx in (x_end - 0.0045, x_end + 0.0030):
        c_ring = []
        for it in range(n_theta):
            theta = (2.0 * math.pi * it) / n_theta
            r = 0.0282
            y = r * math.cos(theta)
            z = r * math.sin(theta) * (0.91 if math.sin(theta) < 0 else 1.0)
            c_ring.append(bm_cuff.verts.new((cx, y, z)))
        cuff_rings.append(c_ring)

    for it in range(n_theta):
        it_next = (it + 1) % n_theta
        bm_cuff.faces.new((cuff_rings[0][it], cuff_rings[0][it_next], cuff_rings[1][it_next], cuff_rings[1][it]))

    bmesh.ops.recalc_face_normals(bm_cuff, faces=bm_cuff.faces)
    cuff_mesh = bpy.data.meshes.new("SleeveCuffMesh")
    bm_cuff.to_mesh(cuff_mesh)
    bm_cuff.free()

    cuff_obj = bpy.data.objects.new("SleeveCuff", cuff_mesh)
    bpy.context.collection.objects.link(cuff_obj)
    cuff_obj.data.materials.append(mat_cuff)
    cuff_solid = cuff_obj.modifiers.new("Solidify", "SOLIDIFY")
    cuff_solid.thickness = 0.0016
    cuff_solid.offset = 0.0
    add_weighted_normal_bevel(cuff_obj, width=0.0004, segments=2)
    set_smooth_shading(cuff_obj)

    return [sleeve_obj, cuff_obj]


def create_tip_ferrule(mat_rubber, mat_brass):
    """Create the protruding tip cap & brass accent ring at the -X end."""
    objs = []
    # Brass collar ring at tip
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24,
        radius=0.0085,
        depth=0.006,
        location=(-0.121, 0.0, 0.0),
        rotation=(0.0, math.radians(90), 0.0),
    )
    collar = bpy.context.active_object
    collar.name = "TipBrassCollar"
    collar.data.materials.append(mat_brass)
    add_weighted_normal_bevel(collar, width=0.0005, segments=2)
    set_smooth_shading(collar)
    objs.append(collar)

    # Rubberized tip cap
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24,
        radius=0.0072,
        depth=0.011,
        location=(-0.128, 0.0, 0.0),
        rotation=(0.0, math.radians(90), 0.0),
    )
    tip = bpy.context.active_object
    tip.name = "TipCap"
    tip.data.materials.append(mat_rubber)
    add_weighted_normal_bevel(tip, width=0.0012, segments=3)
    set_smooth_shading(tip)
    objs.append(tip)
    return objs


def sweep_tube(name, points, radii, n_sides, mat, close_caps=True):
    """Sweep a circular/slightly-oval tube along 3D centerline points."""
    bm = bmesh.new()
    rings = []
    n_pts = len(points)
    for i, p in enumerate(points):
        if i == 0:
            tangent = (points[1] - points[0]).normalized()
        elif i == n_pts - 1:
            tangent = (points[-1] - points[-2]).normalized()
        else:
            tangent = (points[i + 1] - points[i - 1]).normalized()

        up = Vector((0.0, 0.0, 1.0))
        if abs(tangent.dot(up)) > 0.95:
            up = Vector((1.0, 0.0, 0.0))
        side = tangent.cross(up).normalized()
        binorm = side.cross(tangent).normalized()

        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        ring = []
        for k in range(n_sides):
            ang = (2.0 * math.pi * k) / n_sides
            offset = side * (r * math.cos(ang)) + binorm * (r * math.sin(ang))
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for k in range(n_sides):
            k_next = (k + 1) % n_sides
            bm.faces.new((r0[k], r0[k_next], r1[k_next], r1[k]))

    if close_caps:
        cap0 = bm.verts.new(points[0] - (points[1] - points[0]).normalized() * (radii[0] * 0.28 if isinstance(radii, (list, tuple)) else radii * 0.28))
        for k in range(n_sides):
            k_next = (k + 1) % n_sides
            bm.faces.new((cap0, rings[0][k_next], rings[0][k]))

        cap1 = bm.verts.new(points[-1] + (points[-1] - points[-2]).normalized() * (radii[-1] * 0.28 if isinstance(radii, (list, tuple)) else radii * 0.28))
        for k in range(n_sides):
            k_next = (k + 1) % n_sides
            bm.faces.new((rings[-1][k], rings[-1][k_next], cap1))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    set_smooth_shading(obj)
    return obj


def create_wooden_hook_handle(mat_wood, mat_brass, mat_rubber):
    """Create the collar ring and J-shaped wooden hook handle resting in the XY plane."""
    objs = []

    # Brass collar at handle base
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=28,
        radius=0.0135,
        depth=0.011,
        location=(0.075, 0.0, 0.0),
        rotation=(0.0, math.radians(90), 0.0),
    )
    collar = bpy.context.active_object
    collar.name = "HandleBrassCollar"
    collar.data.materials.append(mat_brass)
    add_weighted_normal_bevel(collar, width=0.0006, segments=2)
    set_smooth_shading(collar)
    objs.append(collar)

    # Recessed dark release button on collar
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=16,
        radius=0.0032,
        depth=0.003,
        location=(0.088, -0.0115, 0.0),
        rotation=(math.radians(90), 0.0, 0.0),
    )
    btn = bpy.context.active_object
    btn.name = "HandleReleaseButton"
    btn.data.materials.append(mat_rubber)
    add_weighted_normal_bevel(btn, width=0.0004, segments=2)
    set_smooth_shading(btn)
    objs.append(btn)

    # J-shaped hook handle centerline in XY plane (slightly lifted in Z? No, centered at Z=0 so it rests flat!)
    pts = []
    radii = []
    # Straight shank from x=0.078 to x=0.116
    for i in range(6):
        t = i / 5.0
        pts.append(Vector((0.078 + t * 0.038, 0.0, 0.0)))
        radii.append(0.0112 + 0.0006 * t)

    # 180-degree hook arc curving toward +Y
    arc_r = 0.023
    cx = 0.116
    cy = arc_r
    n_arc = 18
    for i in range(1, n_arc + 1):
        ang = -math.pi * 0.5 + (math.pi * i) / n_arc
        x = cx + arc_r * math.cos(ang)
        y = cy + arc_r * math.sin(ang)
        pts.append(Vector((x, y, 0.0)))
        radii.append(0.0118)

    # Short return tip of hook
    for i in range(1, 5):
        t = i / 4.0
        pts.append(Vector((cx - t * 0.016, cy + arc_r, 0.0)))
        # Subtle rounded taper at very tip
        r_tip = 0.0118 * (1.0 - 0.12 * (t ** 2))
        radii.append(r_tip)

    handle_obj = sweep_tube("WoodenHookHandle", pts, radii, n_sides=24, mat=mat_wood, close_caps=True)
    objs.append(handle_obj)

    return objs


def create_wrist_loop(mat_cord, mat_brass):
    """Create brass swivel eyelet on handle shank and soft woven cord wrist loop resting on tabletop."""
    objs = []

    # Small brass eyelet ring on the -Y side of handle shank
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.0042,
        minor_radius=0.0011,
        major_segments=18,
        minor_segments=10,
        location=(0.088, -0.0125, -0.002),
        rotation=(math.radians(70), 0.0, math.radians(15)),
    )
    eyelet = bpy.context.active_object
    eyelet.name = "WristLoopEyelet"
    eyelet.data.materials.append(mat_brass)
    set_smooth_shading(eyelet)
    objs.append(eyelet)

    # Cord loop lying naturally on the tabletop beside the handle (-Y side)
    # Parametric teardrop/loop curve starting and ending at the eyelet
    anchor = Vector((0.088, -0.0155, -0.003))
    pts = []
    n_pts = 32
    for i in range(n_pts):
        s = i / (n_pts - 1)
        theta = s * 2.0 * math.pi
        # Elongated soft loop extending toward -Y and +X
        lx = 0.030 * (1.0 - math.cos(theta)) * 0.5 + 0.012 * math.sin(theta)
        ly = -0.044 * math.sin(theta * 0.5) - 0.006 * math.sin(theta)
        # Settle gently down onto the tabletop surface (around z ~ -0.017)
        lz = -0.013 * math.sin(theta * 0.5)
        pts.append(anchor + Vector((lx, ly, lz)))

    cord_obj = sweep_tube("WristLoopCord", pts, 0.0020, n_sides=12, mat=mat_cord, close_caps=False)
    objs.append(cord_obj)

    return objs


def create_rain_droplets(mat_drop):
    """Add a few subtle water droplets on the exposed tip and vinyl sleeve for damp storytelling."""
    drops = []
    drop_specs = [
        ((-0.072, -0.016, 0.017), (0.0018, 0.0015, 0.0009)),
        ((-0.048, -0.011, 0.021), (0.0014, 0.0013, 0.0008)),
        ((-0.018, -0.019, 0.015), (0.0020, 0.0016, 0.0010)),
        ((0.022, -0.021, 0.014), (0.0016, 0.0014, 0.0008)),
        ((0.045, 0.012, 0.022), (0.0015, 0.0014, 0.0008)),
        ((-0.088, 0.009, 0.020), (0.0013, 0.0012, 0.0007)),
        ((-0.114, -0.005, 0.009), (0.0015, 0.0013, 0.0008)),
    ]
    for idx, (loc, scale) in enumerate(drop_specs):
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=8,
            ring_count=5,
            radius=1.0,
            location=loc,
        )
        d = bpy.context.active_object
        d.name = f"RainDrop_{idx}"
        d.scale = scale
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        d.data.materials.append(mat_drop)
        set_smooth_shading(d)
        drops.append(d)
    return drops


def normalize_prop_objects(prop_objs):
    """Center prop in X/Y and rest minimum Z at Z=0.0 (which maps to Y=0 in glTF)."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    min_x = min_y = min_z = float("inf")
    max_x = max_y = max_z = float("-inf")

    for obj in prop_objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        for v in mesh.vertices:
            co = eval_obj.matrix_world @ v.co
            min_x = min(min_x, co.x)
            min_y = min(min_y, co.y)
            min_z = min(min_z, co.z)
            max_x = max(max_x, co.x)
            max_y = max(max_y, co.y)
            max_z = max(max_z, co.z)
        eval_obj.to_mesh_clear()

    cx = 0.5 * (min_x + max_x)
    cy = 0.5 * (min_y + max_y)
    shift = Vector((-cx, -cy, -min_z))

    for obj in prop_objs:
        obj.location += shift

    bpy.context.view_layer.update()

    dims = Vector((max_x - min_x, max_y - min_y, max_z - min_z))
    return dims


def count_triangles(prop_objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in prop_objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


def export_glb(prop_objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in prop_objs:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_normals=True,
    )


def setup_preview_studio_and_render(dims):
    """Set up a warm 2700K cozy studio backdrop and render 512x512 preview."""
    # Cozy warm matte wooden/linen tabletop studio floor (excluded from GLB)
    bpy.ops.mesh.primitive_plane_add(size=1.8, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor.name = "StudioFloor"
    mat_floor = bpy.data.materials.new("Mat_StudioFloor")
    mat_floor.use_nodes = True
    bsdf = mat_floor.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.21, 0.165, 0.125, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.86
    floor.data.materials.append(mat_floor)

    # Warm 2700K world ambient
    world = bpy.data.worlds.new("StudioWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.11, 0.085, 1.0)
    bg.inputs["Strength"].default_value = 0.35

    # Warm 2700K Key Light
    key_data = bpy.data.lights.new("KeyLight", type="AREA")
    key_data.energy = 2.8
    key_data.color = (1.0, 0.78, 0.56)  # ~2700K warm tungsten
    key_data.size = 0.55
    key_obj = bpy.data.objects.new("KeyLight", key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.28, -0.36, 0.42)
    direction = Vector((0.0, 0.0, dims.z * 0.4)) - key_obj.location
    key_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Soft Fill Light
    fill_data = bpy.data.lights.new("FillLight", type="AREA")
    fill_data.energy = 0.9
    fill_data.color = (0.88, 0.84, 0.78)
    fill_data.size = 0.7
    fill_obj = bpy.data.objects.new("FillLight", fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.38, -0.25, 0.28)
    direction = Vector((0.0, 0.0, dims.z * 0.4)) - fill_obj.location
    fill_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Subtle Rim Light to catch damp sheen and vinyl silhouette
    rim_data = bpy.data.lights.new("RimLight", type="AREA")
    rim_data.energy = 1.6
    rim_data.color = (0.95, 0.86, 0.74)
    rim_data.size = 0.4
    rim_obj = bpy.data.objects.new("RimLight", rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.12, 0.40, 0.26)
    direction = Vector((0.0, 0.0, dims.z * 0.5)) - rim_obj.location
    rim_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Camera framing 3/4 tabletop view with generous margin for full J-hook & wrist loop
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 48.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.09, -0.37, 0.22)
    target = Vector((0.0, 0.0, dims.z * 0.35))
    cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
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
    scene.render.filepath = PREVIEW_PATH

    bpy.ops.render.render(write_still=True)


def verify_glb_header(path):
    with open(path, "rb") as f:
        header = f.read(12)
        magic, version, length = struct.unpack("<4sII", header)
        chunk_len, chunk_type = struct.unpack("<I4s", f.read(8))
        json_bytes = f.read(chunk_len)
        gltf = json.loads(json_bytes.decode("utf-8"))
    assert magic == b"glTF", f"Invalid GLB magic: {magic}"
    assert version == 2, f"Unexpected glTF version: {version}"
    return {
        "file_size": os.path.getsize(path),
        "meshes": len(gltf.get("meshes", [])),
        "materials": len(gltf.get("materials", [])),
        "nodes": len(gltf.get("nodes", [])),
    }


def main():
    clear_scene()
    ensure_dirs()
    mats = make_materials()

    prop_objs = []
    prop_objs.append(create_pleated_canopy(mats["canopy"]))
    prop_objs.extend(create_tie_strap(mats["canopy"], mats["brass"]))
    prop_objs.extend(create_vinyl_sleeve(mats["vinyl"], mats["cuff"]))
    prop_objs.extend(create_tip_ferrule(mats["rubber"], mats["brass"]))
    prop_objs.extend(create_wooden_hook_handle(mats["wood"], mats["brass"], mats["rubber"]))
    prop_objs.extend(create_wrist_loop(mats["cord"], mats["brass"]))
    prop_objs.extend(create_rain_droplets(mats["drop"]))

    dims = normalize_prop_objects(prop_objs)
    tris = count_triangles(prop_objs)

    export_glb(prop_objs)
    glb_info = verify_glb_header(GLB_PATH)
    setup_preview_studio_and_render(dims)

    print(
        f"PROP_REPORT: path={GLB_PATH} size={glb_info['file_size']} "
        f"tris={tris} dims=({dims.x:.4f}, {dims.y:.4f}, {dims.z:.4f}) "
        f"meshes={glb_info['meshes']} materials={glb_info['materials']}"
    )


if __name__ == "__main__":
    main()
