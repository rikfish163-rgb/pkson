#!/usr/bin/env python3
"""Headless Blender script: normalize any .blend/.obj/.fbx/.glb to a Godot 4 ready .glb.

Normalizations applied:
  - Joins or preserves hierarchy, applies transforms
  - Places bounding-box bottom-center at world origin (0, 0, 0) so props sit cleanly on the desk
  - Optional target height in meters (--height 0.12 for a 12cm mug)
  - Exports glTF 2.0 binary (.glb) with Y-up (+Y) and embedded textures

Usage:
  blender --background --python tools/blender_normalize_glb.py -- input.glb output.glb --height 0.12
"""

import argparse
import sys
from pathlib import Path
import bpy
from mathutils import Vector


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--height", type=float, default=0.0, help="Target height in meters (0 = keep original)")
    parser.add_argument("--decimate", type=float, default=1.0, help="Decimate ratio 0..1 (1.0 = no decimation)")
    return parser.parse_args(argv)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_any(path: Path) -> None:
    ext = path.suffix.lower()
    if ext == ".blend":
        bpy.ops.wm.open_mainfile(filepath=str(path))
    elif ext in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=str(path))
    elif ext == ".obj":
        bpy.ops.wm.obj_import(filepath=str(path))
    elif ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(path))
    else:
        raise ValueError(f"Unsupported format: {ext}")


def main() -> None:
    args = parse_args()
    clear_scene()
    import_any(args.input)

    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError("No mesh objects found in input file.")

    # Optional decimation for mobile budget
    if 0.0 < args.decimate < 1.0:
        for obj in meshes:
            mod = obj.modifiers.new(name="MobileDecimate", type="DECIMATE")
            mod.ratio = args.decimate
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # Compute combined world-space AABB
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

    size = max_co - min_co
    scale = (args.height / size.z) if (args.height > 0.0 and size.z > 1e-6) else 1.0
    center_xy = Vector(((min_co.x + max_co.x) * 0.5, (min_co.y + max_co.y) * 0.5, min_co.z))

    # Move top-level roots so bottom-center is at origin, then scale
    roots = [obj for obj in bpy.context.scene.objects if obj.parent is None]
    for root in roots:
        root.location = (root.location - center_xy) * scale
        root.scale = root.scale * scale

    args.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(args.output),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"Normalized GLB saved: {args.output} (orig_z={size.z:.3f}m, scale={scale:.3f})")


if __name__ == "__main__":
    main()
