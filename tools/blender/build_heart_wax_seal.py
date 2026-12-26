"""Headless Blender 5.3.1 procedural builder for the beveled Heart Wax Seal Medallion.
Follows Blender 5.3 API strictly: no mat.use_nodes, no mesh.use_auto_smooth, export_image_format='AUTO'.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


def get_output_glb() -> Path:
    argv = sys.argv
    if "--" in argv:
        extra = argv[argv.index("--") + 1 :]
        if extra:
            return Path(extra[0]).resolve()
    raise SystemExit("Usage: blender --background --factory-startup --python script.py -- <output.glb>")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_material(name: str, rgba: tuple[float, float, float, float], roughness: float, metallic: float = 0.0):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = mat.node_tree.nodes.new(type="ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def build_scalloped_wax_disc(radius: float = 0.56, height: float = 0.14, segments: int = 64):
    bm = bmesh.new()
    top_ring = []
    bot_ring = []
    inner_ring = []
    inner_r = radius * 0.72

    for i in range(segments):
        ang = (2.0 * math.pi * i) / segments
        wobble = 1.0 + 0.055 * math.sin(ang * 12.0) + 0.025 * math.cos(ang * 7.0)
        ro = radius * wobble
        x, z = math.cos(ang) * ro, math.sin(ang) * ro
        bot_ring.append(bm.verts.new((x, 0.0, z)))
        top_ring.append(bm.verts.new((x * 0.96, height + 0.015 * math.sin(ang * 12.0), z * 0.96)))
        inner_ring.append(bm.verts.new((math.cos(ang) * inner_r, height * 0.62, math.sin(ang) * inner_r)))

    # Bottom center & inner face center
    bot_c = bm.verts.new((0.0, 0.0, 0.0))
    top_c = bm.verts.new((0.0, height * 0.62, 0.0))

    for i in range(segments):
        j = (i + 1) % segments
        bm.faces.new((bot_ring[i], bot_ring[j], top_ring[j], top_ring[i]))
        bm.faces.new((top_ring[i], top_ring[j], inner_ring[j], inner_ring[i]))
        bm.faces.new((bot_c, bot_ring[j], bot_ring[i]))
        bm.faces.new((top_c, inner_ring[i], inner_ring[j]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("WaxSealDiscMesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("WaxSealDisc", mesh)
    bpy.context.collection.objects.link(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_embossed_heart(scale: float = 0.022, y_base: float = 0.088, thickness: float = 0.062, steps: int = 48):
    bm = bmesh.new()
    bot_verts = []
    top_verts = []
    for i in range(steps):
        t = (2.0 * math.pi * i) / steps
        hx = 16.0 * (math.sin(t) ** 3) * scale
        hz = -(13.0 * math.cos(t) - 5.0 * math.cos(2 * t) - 2.0 * math.cos(3 * t) - math.cos(4 * t)) * scale
        bot_verts.append(bm.verts.new((hx, y_base, hz)))
        top_verts.append(bm.verts.new((hx * 0.88, y_base + thickness, hz * 0.88)))

    bot_c = bm.verts.new((0.0, y_base, 0.0))
    top_c = bm.verts.new((0.0, y_base + thickness + 0.014, 0.0))
    for i in range(steps):
        j = (i + 1) % steps
        bm.faces.new((bot_verts[i], bot_verts[j], top_verts[j], top_verts[i]))
        bm.faces.new((top_c, top_verts[i], top_verts[j]))
        bm.faces.new((bot_c, bot_verts[j], bot_verts[i]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("WaxHeartReliefMesh")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("WaxHeartRelief", mesh)
    bpy.context.collection.objects.link(obj)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def main() -> None:
    out_glb = get_output_glb()
    out_glb.parent.mkdir(parents=True, exist_ok=True)
    clear_scene()

    wax_mat = make_material("WarmCinnabarWax", (0.68, 0.17, 0.14, 1.0), roughness=0.38, metallic=0.04)
    gold_mat = make_material("MutedGoldHeart", (0.88, 0.67, 0.42, 1.0), roughness=0.32, metallic=0.35)

    disc = build_scalloped_wax_disc()
    disc.data.materials.append(wax_mat)

    heart = build_embossed_heart()
    heart.data.materials.append(gold_mat)

    # Rotate upright slightly so it presents cleanly in Y-up Godot coordinates
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(out_glb),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED_WAX_SEAL={out_glb}")


if __name__ == "__main__":
    main()
