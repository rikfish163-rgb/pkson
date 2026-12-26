"""Headless Blender 5.3.1 -> GLB stylized cozy prop generator.

Usage (from PowerShell):
  & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" `
    --background --factory-startup `
    --python tools/swarm_v2/blender_prop_pipeline.py -- `
    --prop warm_mug --out build/v9_swarm/blender_smoke/warm_mug_test.glb

Includes GLB JSON chunk inspection inspired by WhiteTowerAI/ohmygame plugins/blender/entries.mjs.
Compatible with Blender 5.3.1 (no deprecated mat.use_nodes, no removed mesh.use_auto_smooth).
"""
from __future__ import annotations

import argparse
import json
import math
import struct
import sys
from pathlib import Path

import bmesh
import bpy


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Generate cozy stylized 3D prop GLB via Blender 5.3.1")
    parser.add_argument(
        "--prop",
        choices=("warm_mug", "tangerine", "thermos"),
        default="warm_mug",
        help="Procedural prop preset",
    )
    parser.add_argument("--out", required=True, help="Output .glb file path")
    return parser.parse_args(argv)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_cozy_material(
    name: str,
    base_color: tuple[float, float, float, float],
    roughness: float = 0.42,
    metallic: float = 0.0,
    coat_weight: float = 0.15,
    subsurface_weight: float = 0.0,
    emission_color: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    # Blender 5.3+: newly created materials already contain a node_tree (avoid deprecated use_nodes).
    nt = mat.node_tree
    bsdf = None
    for node in nt.nodes:
        if node.type == "BSDF_PRINCIPLED":
            bsdf = node
            break
    if bsdf is None:
        nt.nodes.clear()
        bsdf = nt.nodes.new(type="ShaderNodeBsdfPrincipled")
        out = nt.nodes.new(type="ShaderNodeOutputMaterial")
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.45
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
    if "Coat Roughness" in bsdf.inputs:
        bsdf.inputs["Coat Roughness"].default_value = 0.25
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = subsurface_weight
    if emission_color is not None and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def shade_smooth(obj: bpy.types.Object) -> None:
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.shade_smooth()
    obj.select_set(False)


def build_warm_mug() -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    ceramic_mat = make_cozy_material(
        "Mat_CreamCeramic",
        base_color=(0.90, 0.84, 0.72, 1.0),
        roughness=0.34,
        coat_weight=0.35,
    )
    tea_mat = make_cozy_material(
        "Mat_WarmTea",
        base_color=(0.68, 0.34, 0.14, 1.0),
        roughness=0.14,
        coat_weight=0.55,
        emission_color=(0.92, 0.56, 0.24, 1.0),
        emission_strength=0.18,
    )

    # Outer hollow mug shell via spin/lathe profile
    profile = [
        (0.0, 0.0),
        (0.19, 0.0),
        (0.22, 0.03),
        (0.23, 0.16),
        (0.225, 0.34),
        (0.235, 0.37),
        (0.21, 0.38),
        (0.19, 0.365),
        (0.185, 0.06),
        (0.0, 0.045),
    ]
    mesh = bpy.data.meshes.new("WarmMug_Body")
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0.0, z)) for r, z in profile]
    edges = [bm.edges.new((verts[i], verts[i + 1])) for i in range(len(verts) - 1)]
    bmesh.ops.spin(
        bm,
        geom=verts + edges,
        cent=(0.0, 0.0, 0.0),
        axis=(0.0, 0.0, 1.0),
        angle=2.0 * math.pi,
        steps=28,
        use_merge=True,
    )
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    body = bpy.data.objects.new("WarmMug_Body", mesh)
    bpy.context.collection.objects.link(body)
    body.data.materials.append(ceramic_mat)
    shade_smooth(body)
    objs.append(body)

    # Cozy curved handle (partial torus arc scaled & rotated)
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.11,
        minor_radius=0.028,
        major_segments=20,
        minor_segments=12,
        location=(0.22, 0.0, 0.20),
        rotation=(math.pi / 2.0, 0.0, 0.0),
    )
    handle = bpy.context.active_object
    handle.name = "WarmMug_Handle"
    handle.scale = (0.95, 1.0, 1.15)
    handle.data.materials.append(ceramic_mat)
    shade_smooth(handle)
    objs.append(handle)

    # Warm tea liquid disk inside mug
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=24,
        radius=0.186,
        depth=0.015,
        location=(0.0, 0.0, 0.305),
    )
    tea = bpy.context.active_object
    tea.name = "WarmMug_TeaSurface"
    tea.data.materials.append(tea_mat)
    shade_smooth(tea)
    objs.append(tea)

    return objs


def build_tangerine() -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    peel_mat = make_cozy_material(
        "Mat_TangerinePeel",
        base_color=(0.94, 0.42, 0.08, 1.0),
        roughness=0.52,
        subsurface_weight=0.25,
    )
    leaf_mat = make_cozy_material(
        "Mat_TangerineLeaf",
        base_color=(0.20, 0.46, 0.16, 1.0),
        roughness=0.45,
    )
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.16, location=(0.0, 0.0, 0.135))
    fruit = bpy.context.active_object
    fruit.name = "Tangerine_Body"
    fruit.scale = (1.08, 1.08, 0.84)
    fruit.data.materials.append(peel_mat)
    shade_smooth(fruit)
    objs.append(fruit)

    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.055, radius2=0.008, depth=0.12, location=(0.05, 0.0, 0.275))
    leaf = bpy.context.active_object
    leaf.name = "Tangerine_Leaf"
    leaf.scale = (1.0, 0.45, 0.18)
    leaf.rotation_euler = (0.18, 1.22, 0.35)
    leaf.data.materials.append(leaf_mat)
    shade_smooth(leaf)
    objs.append(leaf)
    return objs


def build_thermos() -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    enamel_mat = make_cozy_material(
        "Mat_ThermosCream",
        base_color=(0.88, 0.78, 0.62, 1.0),
        roughness=0.30,
        coat_weight=0.42,
    )
    cap_mat = make_cozy_material(
        "Mat_ThermosTerracotta",
        base_color=(0.72, 0.30, 0.20, 1.0),
        roughness=0.38,
    )
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.15, depth=0.52, location=(0.0, 0.0, 0.26))
    body = bpy.context.active_object
    body.name = "Thermos_Body"
    body.data.materials.append(enamel_mat)
    shade_smooth(body)
    objs.append(body)

    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.132, depth=0.12, location=(0.0, 0.0, 0.56))
    cap = bpy.context.active_object
    cap.name = "Thermos_Cap"
    cap.data.materials.append(cap_mat)
    shade_smooth(cap)
    objs.append(cap)
    return objs


def inspect_glb_chunk(glb_path: Path) -> dict:
    raw = glb_path.read_bytes()
    if len(raw) < 20:
        raise RuntimeError(f"GLB too small: {len(raw)} bytes")
    magic, version, total_len = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF":
        raise RuntimeError(f"Invalid GLB magic: {magic!r}")
    chunk_len, chunk_type = struct.unpack_from("<I4s", raw, 12)
    if chunk_type != b"JSON":
        raise RuntimeError(f"First GLB chunk is not JSON: {chunk_type!r}")
    gltf = json.loads(raw[20 : 20 + chunk_len].decode("utf-8").strip())
    return {
        "glb_path": str(glb_path),
        "bytes": total_len,
        "gltf_version": version,
        "nodes": len(gltf.get("nodes", [])),
        "meshes": len(gltf.get("meshes", [])),
        "materials": len(gltf.get("materials", [])),
    }


def main() -> None:
    args = parse_args()
    out_path = Path(args.out).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    clear_scene()
    if args.prop == "warm_mug":
        objs = build_warm_mug()
    elif args.prop == "tangerine":
        objs = build_tangerine()
    else:
        objs = build_thermos()

    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )

    stats = inspect_glb_chunk(out_path)
    if stats["meshes"] <= 0 or stats["materials"] <= 0 or stats["bytes"] <= 2048:
        raise RuntimeError(f"GLB validation failed: {stats}")
    print("BLENDER_GLB_OK " + json.dumps(stats, ensure_ascii=False))


if __name__ == "__main__":
    main()
