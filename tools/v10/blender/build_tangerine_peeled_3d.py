"""Build `tangerine_peeled_3d.glb` — Chinese sugar tangerine half-peeled with 4 curled petals.

Self-contained Blender 4.5.18 LTS headless builder script:
- Builds 4 organic curled tangerine peel petals (outer orange zest + inner warm cream pith)
  with a cradling base cup and dried calyx star.
- Builds 10 plump, pillowy tangerine segments nestled inside the peel cradle, with one
  segment gently loosened and delicate cream pith strands draped across the crown.
- Normalizes scale (longest dimension ~0.20 m), centers X/Z, rests base cleanly on Z=0
  (glTF +Y up).
- Exports binary glTF 2.0 to `game/assets/models/v10/tangerine_peeled_3d.glb`.
- Renders a 512x512 warm 2700K preview to `build/v10/glb_previews/tangerine_peeled_3d_preview.png`.
"""

import math
import os
import struct
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector


REPO_ROOT = "/home/dianrobot/pkson"
GLB_PATH = os.path.join(REPO_ROOT, "game/assets/models/v10/tangerine_peeled_3d.glb")
PREVIEW_PATH = os.path.join(REPO_ROOT, "build/v10/glb_previews/tangerine_peeled_3d_preview.png")


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_smooth_shading(obj):
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def make_material_zest():
    """Vibrant warm Chinese sugar-tangerine outer peel with subtle citrus pore texture."""
    mat = bpy.data.materials.new(name="Tangerine_Zest")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    # Warm saturated mandarin orange in linear space
    bsdf.inputs["Base Color"].default_value = (0.76, 0.13, 0.008, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.40
    bsdf.inputs["IOR"].default_value = 1.46
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.45
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.12
        bsdf.inputs["Coat Roughness"].default_value = 0.35

    # Subtle citrus oil-gland dimples for Blender render preview
    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-520, -140)
    voronoi = nodes.new("ShaderNodeTexVoronoi")
    voronoi.location = (-300, -140)
    voronoi.inputs["Scale"].default_value = 180.0
    voronoi.inputs["Randomness"].default_value = 0.85

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-40, -140)
    bump.inputs["Strength"].default_value = 0.10
    bump.inputs["Distance"].default_value = 0.0012

    links.new(tex_coord.outputs["Object"], voronoi.inputs["Vector"])
    links.new(voronoi.outputs["Distance"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_material_pith():
    """Warm cream fibrous inner pith."""
    mat = bpy.data.materials.new(name="Tangerine_Pith")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (140, 0)
    bsdf.inputs["Base Color"].default_value = (0.88, 0.74, 0.48, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.86
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.22

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-460, -120)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-250, -120)
    noise.inputs["Scale"].default_value = 95.0
    noise.inputs["Detail"].default_value = 6.0

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-40, -120)
    bump.inputs["Strength"].default_value = 0.14
    bump.inputs["Distance"].default_value = 0.0015

    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_material_flesh():
    """Juicy translucent amber-orange tangerine segments."""
    mat = bpy.data.materials.new(name="Tangerine_Flesh")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (420, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (140, 0)
    bsdf.inputs["Base Color"].default_value = (0.85, 0.20, 0.012, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.26
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.55
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.18
        bsdf.inputs["Subsurface Radius"].default_value = (1.0, 0.32, 0.05)
        bsdf.inputs["Subsurface Scale"].default_value = 0.006

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-460, -120)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-250, -120)
    noise.inputs["Scale"].default_value = 60.0
    noise.inputs["Detail"].default_value = 4.0

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-40, -120)
    bump.inputs["Strength"].default_value = 0.06
    bump.inputs["Distance"].default_value = 0.001

    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_material_calyx():
    """Muted dried olive-brown calyx star at the base."""
    mat = bpy.data.materials.new(name="Tangerine_Calyx")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.16, 0.14, 0.045, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78
    return mat


def build_peel_cup_and_petals(mat_zest, mat_pith):
    """Build the continuous base peel cup + 4 curled organic peel petals as a solid mesh.

    Outer surface gets material index 0 (zest); inner surface and cut edges get index 1 (pith).
    """
    mesh = bpy.data.meshes.new("Tangerine_Peel_Mesh")
    obj = bpy.data.objects.new("Tangerine_Peel", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_zest)
    obj.data.materials.append(mat_pith)

    bm = bmesh.new()

    # Fruit core radius ~ 0.042m, oblate factor ~ 0.78
    R_cup = 0.0445
    squish_z = 0.78
    thickness = 0.0038
    center_z = 0.036  # lifts cup so bottom rests cleanly near Z=0

    # --- 1. Base cup (from bottom pole to split latitude) ---
    # Latitude angle phi: 0 at bottom pole, pi/2 at equator.
    n_cup_rings = 7
    n_seg = 36
    phi_max_cup = math.radians(74.0)

    def cup_point(phi, theta, offset=0.0):
        # Flatten bottom slightly so it sits naturally on a table
        r = (R_cup + offset) * math.sin(phi)
        z_local = -(R_cup + offset) * squish_z * math.cos(phi)
        if phi < math.radians(22.0):
            # gentle flattening near bottom pole
            t = phi / math.radians(22.0)
            z_flat = -(R_cup + offset) * squish_z * 0.94
            z_local = z_flat * (1.0 - t * t) + z_local * (t * t)
        return Vector((r * math.cos(theta), r * math.sin(theta), center_z + z_local))

    # Create bottom pole vertices (outer and inner)
    v_bot_out = bm.verts.new(cup_point(0.0, 0.0, 0.0))
    v_bot_in = bm.verts.new(cup_point(0.0, 0.0, -thickness))

    cup_out_rings = []
    cup_in_rings = []
    for i in range(1, n_cup_rings + 1):
        phi = phi_max_cup * (i / n_cup_rings)
        ring_out = []
        ring_in = []
        for j in range(n_seg):
            theta = 2.0 * math.pi * (j / n_seg)
            # Subtle organic wobble
            wobble = 0.0007 * math.sin(4.0 * theta + 0.4) * math.sin(phi)
            ring_out.append(bm.verts.new(cup_point(phi, theta, wobble)))
            ring_in.append(bm.verts.new(cup_point(phi, theta, -thickness + wobble * 0.5)))
        cup_out_rings.append(ring_out)
        cup_in_rings.append(ring_in)

    # Cap bottom pole (outer faces point down/out, inner faces point up/in)
    for j in range(n_seg):
        jn = (j + 1) % n_seg
        f_out = bm.faces.new((v_bot_out, cup_out_rings[0][jn], cup_out_rings[0][j]))
        f_out.material_index = 0
        f_in = bm.faces.new((v_bot_in, cup_in_rings[0][j], cup_in_rings[0][jn]))
        f_in.material_index = 1

    # Connect cup rings
    for i in range(n_cup_rings - 1):
        for j in range(n_seg):
            jn = (j + 1) % n_seg
            f_out = bm.faces.new((
                cup_out_rings[i][j],
                cup_out_rings[i][jn],
                cup_out_rings[i + 1][jn],
                cup_out_rings[i + 1][j],
            ))
            f_out.material_index = 0

            f_in = bm.faces.new((
                cup_in_rings[i][j],
                cup_in_rings[i + 1][j],
                cup_in_rings[i + 1][jn],
                cup_in_rings[i][jn],
            ))
            f_in.material_index = 1

    # Stitch top rim of cup only where petals don't attach? Actually, let's build
    # 4 petals that seamlessly overlap/emerge from the cup rim with a smooth transition,
    # and stitch the small notches between petals cleanly with pith faces!
    # Cup has 36 segments -> 9 segments per quadrant.
    # Let each petal span 8 segments (width ~80 deg) with 1 segment gap (10 deg) notch,
    # or stitch the top rim of the cup all around and start petals slightly inside the cup rim
    # OR better: attach petals directly to the top cup ring, and cap the 1-segment notches!
    # Wait: building each petal as a standalone smooth ribbon that starts inside the cup wall
    # at phi = 62 deg and flares outward makes organic overlapping/curling super clean and
    # avoids topological pinch artifacts at the V-notches! Let's cap the cup top rim cleanly
    # with pith material, and start each petal smoothly embedded in the cup wall.
    last_out = cup_out_rings[-1]
    last_in = cup_in_rings[-1]
    for j in range(n_seg):
        jn = (j + 1) % n_seg
        f_rim = bm.faces.new((last_out[j], last_out[jn], last_in[jn], last_in[j]))
        f_rim.material_index = 1

    # --- 2. Four Curled Organic Peel Petals ---
    # Each petal has slight asymmetry in azimuth, length, curl, and twist.
    # Parameterize centerline cleanly in 2D (rad(u), z(u)) so normal_u NEVER flips.
    petal_configs = [
        {"angle": math.radians(15.0), "len": 0.064, "width": 0.032, "arch": 0.018, "tip_curl": 0.024, "twist": 0.06},
        {"angle": math.radians(104.0), "len": 0.068, "width": 0.034, "arch": 0.020, "tip_curl": 0.028, "twist": -0.07},
        {"angle": math.radians(196.0), "len": 0.062, "width": 0.031, "arch": 0.016, "tip_curl": 0.021, "twist": 0.05},
        {"angle": math.radians(283.0), "len": 0.066, "width": 0.033, "arch": 0.019, "tip_curl": 0.026, "twist": -0.05},
    ]

    n_u = 16  # along petal length
    n_v = 7   # across petal width

    for cfg in petal_configs:
        ang = cfg["angle"]
        p_len = cfg["len"]
        p_wid = cfg["width"]
        arch = cfg["arch"]
        tip_curl = cfg["tip_curl"]
        twist = cfg["twist"]

        dir_rad = Vector((math.cos(ang), math.sin(ang), 0.0))
        dir_tan = Vector((-math.sin(ang), math.cos(ang), 0.0))

        # Base of petal sits seamlessly inside the cup rim at phi = 64 deg
        phi_base = math.radians(64.0)
        base_pos = cup_point(phi_base, ang, -0.0008)

        def petal_center(u_val):
            s = u_val * p_len
            # Smooth outward flare from cup rim, resting gently and curling up at the tip
            rad_out = s * (0.80 + 0.20 * math.sin(u_val * math.pi * 0.5))
            if u_val > 0.78:
                tc = (u_val - 0.78) / 0.22
                rad_out -= 0.003 * (tc ** 2)
            z_off = (
                arch * math.sin(u_val * math.pi * 0.45)
                - (u_val ** 1.40) * 0.032
                + tip_curl * (max(0.0, u_val - 0.45) / 0.55) ** 2.0
            )
            pt = base_pos + dir_rad * rad_out + Vector((0.0, 0.0, z_off))
            return pt

        out_grid = []
        in_grid = []

        for iu in range(n_u):
            u = iu / (n_u - 1)  # 0 at base, 1 at tip

            # Width profile: wide at base/mid, rounded taper to tip
            w_scale = math.sin(math.pi * (0.18 + 0.78 * u)) ** 0.65
            half_w = 0.5 * p_wid * max(0.14, w_scale)

            center_pt = petal_center(u)
            # Finite-difference tangent along u
            du = 0.01
            p_prev = petal_center(max(0.0, u - du))
            p_next = petal_center(min(1.0, u + du))
            tang_u = (p_next - p_prev).normalized()

            # tang_u x dir_tan points smoothly UPWARD/INWARD (toward pith side) for the entire petal!
            normal_u = tang_u.cross(dir_tan).normalized()

            # Thickness tapers slightly near tip
            t_local = thickness * (1.0 - 0.28 * (u ** 1.5))

            row_out = []
            row_in = []
            for iv in range(n_v):
                v = (iv / (n_v - 1)) * 2.0 - 1.0  # -1 to +1
                # Cupping across width: edges curl slightly upward toward pith
                cup_curve = 0.0038 * (v ** 2) * (1.0 - 0.45 * u)
                twist_z = twist * v * half_w * u
                offset_v = dir_tan * (v * half_w) + normal_u * cup_curve + Vector((0.0, 0.0, twist_z))

                p_out = center_pt + offset_v
                p_in = p_out + normal_u * t_local

                # Keep gently above table Z=0
                min_z = min(p_out.z, p_in.z)
                if min_z < 0.0015:
                    lift = 0.0015 - min_z
                    p_out.z += lift
                    p_in.z += lift

                row_out.append(bm.verts.new(p_out))
                row_in.append(bm.verts.new(p_in))

            out_grid.append(row_out)
            in_grid.append(row_in)

        # Faces: outer (zest, index 0), inner (pith, index 1)
        for iu in range(n_u - 1):
            for iv in range(n_v - 1):
                # Outer zest face (normal pointing -normal_u, i.e. outward/downward)
                f_out = bm.faces.new((
                    out_grid[iu][iv],
                    out_grid[iu][iv + 1],
                    out_grid[iu + 1][iv + 1],
                    out_grid[iu + 1][iv],
                ))
                f_out.material_index = 0

                # Inner pith face (normal pointing +normal_u, i.e. upward/inward)
                f_in = bm.faces.new((
                    in_grid[iu][iv],
                    in_grid[iu + 1][iv],
                    in_grid[iu + 1][iv + 1],
                    in_grid[iu][iv + 1],
                ))
                f_in.material_index = 1

        # Stitch side edges (pith, index 1)
        for iu in range(n_u - 1):
            # Left edge (iv = 0)
            f_l = bm.faces.new((
                out_grid[iu][0],
                out_grid[iu + 1][0],
                in_grid[iu + 1][0],
                in_grid[iu][0],
            ))
            f_l.material_index = 1
            # Right edge (iv = n_v - 1)
            f_r = bm.faces.new((
                out_grid[iu][-1],
                in_grid[iu][-1],
                in_grid[iu + 1][-1],
                out_grid[iu + 1][-1],
            ))
            f_r.material_index = 1

        # Stitch base & tip caps (pith, index 1)
        for iv in range(n_v - 1):
            f_b = bm.faces.new((
                out_grid[0][iv],
                in_grid[0][iv],
                in_grid[0][iv + 1],
                out_grid[0][iv + 1],
            ))
            f_b.material_index = 1
            f_t = bm.faces.new((
                out_grid[-1][iv],
                out_grid[-1][iv + 1],
                in_grid[-1][iv + 1],
                in_grid[-1][iv],
            ))
            f_t.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth_shading(obj)
    return obj


def build_tangerine_segments(mat_flesh):
    """Build 10 plump, pillowy tangerine segments nestled in the peel cup."""
    mesh = bpy.data.meshes.new("Tangerine_Segments_Mesh")
    obj = bpy.data.objects.new("Tangerine_Segments", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_flesh)

    bm = bmesh.new()

    n_segments = 10
    R_fruit = 0.0395
    squish_z = 0.77
    center_z = 0.037

    # Slight natural variation in segment angles
    raw_weights = [1.0, 0.94, 1.06, 0.98, 1.03, 0.95, 1.05, 0.97, 1.02, 1.0]
    total_w = sum(raw_weights)
    angles = [2.0 * math.pi * (w / total_w) for w in raw_weights]

    # Segment #2 slightly loosened / lifted for organic cozy appeal
    cur_theta = 0.0
    for seg_idx, d_theta in enumerate(angles):
        theta_mid = cur_theta + 0.5 * d_theta
        cur_theta += d_theta

        # Leave a tiny crease gap between segments
        half_ang = 0.5 * d_theta * 0.91

        # Build a single plump wedge using a (u, v) grid over a rounded D-shaped cross-section
        # u: latitude from bottom pole (0) to top pole (pi)
        # v: cross-section perimeter around the wedge
        n_u = 11
        n_v = 10

        # Slight tilt/lift for one loosened segment
        tilt_out = 0.13 if seg_idx == 2 else 0.015 * math.sin(seg_idx * 2.1)
        lift_z = 0.004 if seg_idx == 2 else 0.0

        seg_verts = []
        for iu in range(n_u):
            # Avoid exact 0 and pi to keep clean cap
            u = 0.06 + (math.pi - 0.12) * (iu / (n_u - 1))
            sin_u = math.sin(u)
            cos_u = math.cos(u)

            # Outer radius at this latitude, plus slight dimple at top/bottom poles
            r_outer = R_fruit * sin_u
            z_pos = center_z - R_fruit * squish_z * cos_u + lift_z
            r_inner = 0.0038 * sin_u  # small central pith hollow

            # Cross section at this latitude: rounded wedge from r_inner to r_outer
            ring = []
            for iv in range(n_v):
                t = (iv / n_v) * 2.0 * math.pi
                # Map circle t -> rounded triangle/wedge in polar (r, alpha)
                # cos(t) in [-1, 1] -> radial position; sin(t) -> angular offset
                rad_frac = 0.5 * (1.0 + math.cos(t))
                # Plump outer belly: bulge angular width near outer half
                ang_frac = math.sin(t) * (0.68 + 0.32 * math.sqrt(max(0.0, rad_frac)))
                r_pt = r_inner + (r_outer - r_inner) * (rad_frac ** 0.78)
                a_pt = theta_mid + ang_frac * half_ang

                p = Vector((r_pt * math.cos(a_pt), r_pt * math.sin(a_pt), z_pos))
                if tilt_out > 0.0:
                    # Pivot slightly around bottom-inner base
                    pivot = Vector((0.0, 0.0, center_z - R_fruit * squish_z * 0.6))
                    dir_r = Vector((math.cos(theta_mid), math.sin(theta_mid), 0.0))
                    axis = Vector((-math.sin(theta_mid), math.cos(theta_mid), 0.0))
                    rot = Matrix.Rotation(tilt_out, 3, axis)
                    p = pivot + rot @ (p - pivot)
                ring.append(bm.verts.new(p))
            seg_verts.append(ring)

        # Connect rings
        for iu in range(n_u - 1):
            for iv in range(n_v):
                ivn = (iv + 1) % n_v
                f = bm.faces.new((
                    seg_verts[iu][iv],
                    seg_verts[iu][ivn],
                    seg_verts[iu + 1][ivn],
                    seg_verts[iu + 1][iv],
                ))
                f.material_index = 0

        # Cap bottom and top ends
        f_bot = bm.faces.new(list(reversed(seg_verts[0])))
        f_bot.material_index = 0
        f_top = bm.faces.new(seg_verts[-1])
        f_top.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth_shading(obj)
    return obj


def build_pith_strands(mat_pith):
    """Build delicate creamy-white pith strands (橘络) draped over the fruit crown."""
    mesh = bpy.data.meshes.new("Tangerine_Pith_Strands_Mesh")
    obj = bpy.data.objects.new("Tangerine_Pith_Strands", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_pith)

    bm = bmesh.new()

    R_fruit = 0.0402
    squish_z = 0.77
    center_z = 0.037

    strand_specs = [
        {"theta": 0.45, "u_start": 0.12, "u_end": 1.35, "wiggle": 0.08, "rad": 0.0010},
        {"theta": 1.85, "u_start": 0.10, "u_end": 1.25, "wiggle": -0.06, "rad": 0.0009},
        {"theta": 3.15, "u_start": 0.15, "u_end": 1.42, "wiggle": 0.07, "rad": 0.0011},
        {"theta": 4.65, "u_start": 0.12, "u_end": 1.18, "wiggle": -0.05, "rad": 0.00085},
        {"theta": 5.55, "u_start": 0.18, "u_end": 1.10, "wiggle": 0.05, "rad": 0.0008},
    ]

    n_steps = 10
    n_sides = 5

    for spec in strand_specs:
        rings = []
        for i in range(n_steps):
            t = i / (n_steps - 1)
            # u from top pole (pi - u_start) downward
            u = math.pi - (spec["u_start"] + t * (spec["u_end"] - spec["u_start"]))
            th = spec["theta"] + spec["wiggle"] * math.sin(t * math.pi * 1.5)
            r = R_fruit * math.sin(u)
            z = center_z - R_fruit * squish_z * math.cos(u)
            pt = Vector((r * math.cos(th), r * math.sin(th), z))

            # Radial direction for tube frame
            radial = Vector((math.cos(th) * math.sin(u), math.sin(th) * math.sin(u), -math.cos(u))).normalized()
            tan1 = Vector((-math.sin(th), math.cos(th), 0.0)).normalized()
            tan2 = radial.cross(tan1).normalized()

            rad_t = spec["rad"] * (1.0 - 0.55 * (t ** 1.4))
            ring = []
            for k in range(n_sides):
                ang = 2.0 * math.pi * (k / n_sides)
                p = pt + (tan1 * math.cos(ang) + radial * math.sin(ang)) * rad_t
                ring.append(bm.verts.new(p))
            rings.append(ring)

        for i in range(n_steps - 1):
            for k in range(n_sides):
                kn = (k + 1) % n_sides
                bm.faces.new((rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth_shading(obj)
    return obj


def build_calyx(mat_calyx):
    """Build a small 5-pointed dried calyx star & stem nub tucked at the bottom base."""
    mesh = bpy.data.meshes.new("Tangerine_Calyx_Mesh")
    obj = bpy.data.objects.new("Tangerine_Calyx", mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat_calyx)

    bm = bmesh.new()
    # Small 5-pointed star disk at Z ~ 0.0025 (flush with bottom of peel)
    n_pts = 10
    z_top = 0.0032
    z_bot = 0.0012
    top_ring = []
    bot_ring = []
    for i in range(n_pts):
        ang = 2.0 * math.pi * (i / n_pts)
        r = 0.0075 if (i % 2 == 0) else 0.0036
        top_ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z_top)))
        bot_ring.append(bm.verts.new((r * 0.9 * math.cos(ang), r * 0.9 * math.sin(ang), z_bot)))

    for i in range(n_pts):
        inext = (i + 1) % n_pts
        bm.faces.new((bot_ring[i], bot_ring[inext], top_ring[inext], top_ring[i]))
    bm.faces.new(top_ring)
    bm.faces.new(list(reversed(bot_ring)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    set_smooth_shading(obj)
    return obj


def normalize_prop_transform(objs, target_max_dim=0.20):
    """Scale uniformly so longest dimension == target_max_dim, center X/Y, base at Z=0."""
    bpy.context.view_layer.update()
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))

    for obj in objs:
        for v in obj.data.vertices:
            w = obj.matrix_world @ v.co
            min_co.x = min(min_co.x, w.x)
            min_co.y = min(min_co.y, w.y)
            min_co.z = min(min_co.z, w.z)
            max_co.x = max(max_co.x, w.x)
            max_co.y = max(max_co.y, w.y)
            max_co.z = max(max_co.z, w.z)

    dims = max_co - min_co
    longest = max(dims.x, dims.y, dims.z)
    scale = target_max_dim / longest

    center_x = 0.5 * (min_co.x + max_co.x)
    center_y = 0.5 * (min_co.y + max_co.y)

    # Create parent empty or apply transforms directly to mesh data so glTF has clean identity transforms
    for obj in objs:
        for v in obj.data.vertices:
            v.co.x = (v.co.x - center_x) * scale
            v.co.y = (v.co.y - center_y) * scale
            v.co.z = (v.co.z - min_co.z) * scale
        obj.data.update()

    bpy.context.view_layer.update()


def count_triangles(objs):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_tris = 0
    for obj in objs:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.calc_loop_triangles()
        total_tris += len(me.loop_triangles)
        eval_obj.to_mesh_clear()
    return total_tris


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
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )


def render_preview(objs, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)

    # Compute bounding box for framing
    min_co = Vector((float("inf"), float("inf"), float("inf")))
    max_co = Vector((float("-inf"), float("-inf"), float("-inf")))
    for obj in objs:
        for v in obj.data.vertices:
            min_co.x = min(min_co.x, v.co.x)
            min_co.y = min(min_co.y, v.co.y)
            min_co.z = min(min_co.z, v.co.z)
            max_co.x = max(max_co.x, v.co.x)
            max_co.y = max(max_co.y, v.co.y)
            max_co.z = max(max_co.z, v.co.z)

    center = 0.5 * (min_co + max_co)

    # Cozy warm tabletop backdrop plane
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    floor = bpy.context.active_object
    floor_mat = bpy.data.materials.new("Preview_Table")
    floor_mat.use_nodes = True
    bsdf = floor_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.085, 0.048, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.72
    floor.data.materials.append(floor_mat)

    # Warm 2700K key light
    key_data = bpy.data.lights.new(name="KeyLight", type="AREA")
    key_data.energy = 4.2
    key_data.size = 0.35
    key_data.color = (1.0, 0.79, 0.56)  # ~2700K warm tungsten
    key_obj = bpy.data.objects.new(name="KeyLight", object_data=key_data)
    bpy.context.collection.objects.link(key_obj)
    key_obj.location = (0.28, -0.26, 0.34)
    key_obj.rotation_euler = (center - key_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Soft warm-neutral fill light
    fill_data = bpy.data.lights.new(name="FillLight", type="AREA")
    fill_data.energy = 1.4
    fill_data.size = 0.50
    fill_data.color = (1.0, 0.90, 0.78)
    fill_obj = bpy.data.objects.new(name="FillLight", object_data=fill_data)
    bpy.context.collection.objects.link(fill_obj)
    fill_obj.location = (-0.30, -0.20, 0.22)
    fill_obj.rotation_euler = (center - fill_obj.location).to_track_quat("-Z", "Y").to_euler()

    # Rim light for crisp petal & segment separation
    rim_data = bpy.data.lights.new(name="RimLight", type="AREA")
    rim_data.energy = 2.2
    rim_data.size = 0.28
    rim_data.color = (1.0, 0.84, 0.64)
    rim_obj = bpy.data.objects.new(name="RimLight", object_data=rim_data)
    bpy.context.collection.objects.link(rim_obj)
    rim_obj.location = (-0.08, 0.32, 0.26)
    rim_obj.rotation_euler = (center - rim_obj.location).to_track_quat("-Z", "Y").to_euler()

    # World ambient
    world = bpy.data.worlds.new("PreviewWorld")
    bpy.context.scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.10, 0.07, 1.0)
    bg.inputs["Strength"].default_value = 0.85

    # Camera at 3/4 cozy tabletop angle
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 52.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.21, -0.23, 0.19)
    cam_obj.rotation_euler = ((center + Vector((0.0, 0.0, -0.005))) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = filepath
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"

    bpy.ops.render.render(write_still=True)


def verify_glb(filepath):
    if not os.path.exists(filepath):
        raise RuntimeError(f"GLB file missing: {filepath}")
    size = os.path.getsize(filepath)
    if size < 1024:
        raise RuntimeError(f"GLB file unexpectedly small ({size} bytes): {filepath}")
    with open(filepath, "rb") as f:
        header = f.read(12)
    magic, version, total_len = struct.unpack("<4sII", header)
    if magic != b"glTF" or version != 2 or total_len != size:
        raise RuntimeError(f"Invalid GLB header: magic={magic}, version={version}, len={total_len} vs size={size}")
    return size


def main():
    clear_scene()
    mat_zest = make_material_zest()
    mat_pith = make_material_pith()
    mat_flesh = make_material_flesh()
    mat_calyx = make_material_calyx()

    peel = build_peel_cup_and_petals(mat_zest, mat_pith)
    segments = build_tangerine_segments(mat_flesh)
    strands = build_pith_strands(mat_pith)
    calyx = build_calyx(mat_calyx)

    prop_objs = [peel, segments, strands, calyx]
    normalize_prop_transform(prop_objs, target_max_dim=0.20)

    tri_count = count_triangles(prop_objs)
    print(f"[tangerine_peeled_3d] Triangle count: {tri_count}")
    if not (1500 <= tri_count <= 12000):
        raise RuntimeError(f"Triangle count {tri_count} outside budget [1500, 12000]")

    export_glb(prop_objs, GLB_PATH)
    glb_size = verify_glb(GLB_PATH)
    print(f"[tangerine_peeled_3d] Exported GLB: {GLB_PATH} ({glb_size} bytes)")

    render_preview(prop_objs, PREVIEW_PATH)
    print(f"[tangerine_peeled_3d] Rendered preview: {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
