#!/usr/bin/env python3
"""Generate a complete, rigged, anatomically clean East Asian human via Blender 4.5 + MPFB2.

Produces:
  - <out_dir>/human_character.glb     (Godot 4 ready GLB with MakeSkin PBR textures + rig)
  - <out_dir>/human_character.blend   (Editable Blender source file)
  - <out_dir>/preview_front.png       (Blender Cycles RTX 3070 front face close-up)
  - <out_dir>/preview_threequarter.png(Blender Cycles RTX 3070 3/4 warm portrait)
  - <out_dir>/preview_wireframe.png   (Clean quad-loop topology proof — zero Frankenstein stitching)

Usage:
  blender --background --python tools/blender_generate_human.py -- --out-dir /tmp/pkson_human_demo
"""

import argparse
import os
import sys
from pathlib import Path
import bpy
from mathutils import Vector


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", type=Path, required=True)
    p.add_argument("--gender", type=float, default=0.0, help="0.0=female, 1.0=male")
    p.add_argument("--age", type=float, default=0.50, help="0.50=young adult (~24)")
    p.add_argument("--samples", type=int, default=48, help="Cycles render samples")
    return p.parse_args(argv)


def pick_asset(items, preferred_keywords: list[str]) -> str | None:
    if not items:
        return None
    seq = list(items.values()) if isinstance(items, dict) else list(items)
    for kw in preferred_keywords:
        for path in seq:
            if kw.lower() in str(path).lower():
                return str(path)
    return str(seq[0])


def configure_cycles_gpu(scene: bpy.types.Scene, samples: int) -> None:
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for backend in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = backend
            prefs.get_devices()
            gpu_devices = [d for d in prefs.devices if d.type == backend]
            if gpu_devices:
                for d in prefs.devices:
                    d.use = d.type == backend
                scene.cycles.device = "GPU"
                print(f"[CYCLES] Using {backend} GPU: {[d.name for d in gpu_devices]}")
                return
        except Exception:
            pass
    scene.cycles.device = "CPU"
    print("[CYCLES] Fallback to CPU")


def setup_studio_lighting(scene: bpy.types.Scene) -> None:
    # Subtle warm-neutral studio backdrop world
    world = bpy.data.worlds.new("PortraitWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.045, 0.048, 0.056, 1.0)
        bg.inputs[1].default_value = 0.7

    # Key softbox light (warm 4200K, gentle portrait 3/4 side)
    def add_area(name: str, loc, rot_deg, energy: float, size: float, color):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        lobj.location = loc
        lobj.rotation_euler = tuple(a * 3.14159265 / 180.0 for a in rot_deg)
        scene.collection.objects.link(lobj)
        return lobj

    add_area("KeyLight", (1.35, -1.35, 1.95), (60, 0, 44), 72.0, 1.0, (1.0, 0.87, 0.72))
    add_area("FillLight", (-1.55, -1.15, 1.55), (72, 0, -48), 24.0, 1.5, (0.72, 0.82, 1.0))
    add_area("RimLight", (-0.80, 1.25, 2.05), (118, 0, -28), 65.0, 0.65, (1.0, 0.84, 0.64))

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    scene.view_settings.exposure = -0.10


def aim_camera(cam: bpy.types.Object, location: Vector, target: Vector, lens: float = 85.0) -> None:
    cam.location = location
    direction = target - location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens


def main() -> None:
    args = parse_args()
    args.out_dir.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")

    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.assetservice import AssetService
    from bl_ext.user_default.mpfb.services.materialservice import MaterialService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService

    AssetService.update_all_asset_lists()

    macro = TargetService.get_default_macro_info_dict()
    macro["gender"] = args.gender
    macro["age"] = args.age
    macro["height"] = 0.52
    macro["weight"] = 0.44
    macro["muscle"] = 0.40
    macro["proportions"] = 0.56
    macro["race"] = {"asian": 1.0, "caucasian": 0.0, "african": 0.0}

    print("[1/5] Creating MPFB2 East Asian human basemesh...")
    basemesh = HumanService.create_human(
        mask_helpers=True,
        detailed_helpers=True,
        extra_vertex_groups=True,
        feet_on_ground=True,
        scale=0.1,
        macro_detail_dict=macro,
    )

    print("[2/5] Adding Game Engine rig...")
    HumanService.add_builtin_rig(basemesh, "game_engine", import_weights=True)

    # Apply CC0 East Asian skin
    skins = AssetService.list_mhmat_assets("skins")
    skin_path = pick_asset(
        skins,
        ["young_asian_female" if args.gender < 0.5 else "young_asian_male", "asian_female", "asian", "young"],
    )
    print("Selected skin:", skin_path)
    if skin_path:
        HumanService.set_character_skin(skin_path, basemesh, skin_type="MAKESKIN", material_instances=False)
    else:
        MaterialService.create_v2_skin_material("FallbackSkin", basemesh)

    # Equip eyes, eyebrows, eyelashes, teeth, hair, casual clothes from installed CC0 pack
    equip_plan = [
        ("eyes", "Eyes", ["high-poly", "low-poly", "eye"]),
        ("eyebrows", "Eyebrows", ["eyebrow001", "eyebrow002", "eyebrow"]),
        ("eyelashes", "Eyelashes", ["eyelashes01", "eyelashes02", "eyelash"]),
        ("teeth", "Teeth", ["teeth_base", "teeth"]),
        ("hair", "Hair", ["ponytail01", "long01", "bob01", "short04"] if args.gender < 0.5 else ["short04", "short02", "short01", "hair"]),
        ("clothes", "Clothes", ["female_casualsuit02", "female_casualsuit01", "casualsuit"] if args.gender < 0.5 else ["male_casualsuit01", "male_casualsuit02", "casualsuit"]),
    ]

    equipped = []
    for folder, asset_type, prefs in equip_plan:
        assets = AssetService.list_mhclo_assets(folder)
        chosen = pick_asset(assets, prefs)
        print(f"Equip {folder} ({len(assets)} avail) -> {chosen}")
        if chosen:
            try:
                obj = HumanService.add_mhclo_asset(
                    chosen,
                    basemesh,
                    asset_type=asset_type,
                    subdiv_levels=1 if folder in ("eyes", "clothes") else 0,
                    material_type="MAKESKIN",
                    set_up_rigging=True,
                    interpolate_weights=True,
                )
                equipped.append((folder, obj))
            except Exception as exc:
                print(f"[WARN] Failed to equip {folder} ({chosen}): {exc}")

    # Gently tint hair/eyebrows to natural dark espresso and clothes to warm minimalist knit
    def multiply_base_color(mat, tint_rgba):
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not bsdf:
            return
        bc_in = bsdf.inputs["Base Color"]
        if bc_in.is_linked:
            src_sock = bc_in.links[0].from_socket
            nt.links.remove(bc_in.links[0])
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = tint_rgba
            nt.links.new(src_sock, mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bc_in)
        else:
            bc_in.default_value = tint_rgba

    for folder, obj in equipped:
        if obj is None or not obj.data or not getattr(obj.data, "materials", None):
            continue
        for mat in obj.data.materials:
            if not mat or not mat.use_nodes:
                continue
            bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if not bsdf:
                continue
            if folder in ("hair", "eyebrows", "eyelashes"):
                multiply_base_color(mat, (0.08, 0.06, 0.05, 1.0))
                bsdf.inputs["Roughness"].default_value = 0.52
            elif folder == "clothes":
                # Replace loud default sport logo color with cozy warm oatmeal/taupe knit
                bc_in = bsdf.inputs["Base Color"]
                for lnk in list(bc_in.links):
                    mat.node_tree.links.remove(lnk)
                bc_in.default_value = (0.48, 0.42, 0.36, 1.0)
                bsdf.inputs["Roughness"].default_value = 0.88
            elif folder == "eyes":
                multiply_base_color(mat, (0.55, 0.48, 0.42, 1.0))
                bsdf.inputs["Roughness"].default_value = 0.04
                if "Coat Weight" in bsdf.inputs:
                    bsdf.inputs["Coat Weight"].default_value = 0.85

    # Tune skin warmth, roughness & subtle SSS so Cycles looks lifelike while GLB still exports cleanly
    for mat in basemesh.data.materials:
        if mat and mat.use_nodes:
            multiply_base_color(mat, (0.94, 0.86, 0.80, 1.0))
            bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf:
                bsdf.inputs["Roughness"].default_value = 0.50
                if "Subsurface Weight" in bsdf.inputs:
                    bsdf.inputs["Subsurface Weight"].default_value = 0.22
                if "Subsurface Scale" in bsdf.inputs:
                    bsdf.inputs["Subsurface Scale"].default_value = 0.008

    # Smooth shade all meshes & compute head center
    deps = bpy.context.evaluated_depsgraph_get()
    eval_base = basemesh.evaluated_get(deps)
    max_z = max((eval_base.matrix_world @ Vector(c)).z for c in eval_base.bound_box)
    head_z = max_z - 0.125
    print(f"Character height: {max_z:.3f}m, head focus Z: {head_z:.3f}m")

    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                poly.use_smooth = True

    # 3. Export .blend and Godot-ready .glb (before adding lights/camera)
    print("[3/5] Exporting .blend and Godot-ready .glb...")
    blend_out = args.out_dir / "human_character.blend"
    glb_out = args.out_dir / "human_character.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_out))
    bpy.ops.export_scene.gltf(
        filepath=str(glb_out),
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_skins=True,
    )
    print(f"Exported GLB: {glb_out} ({glb_out.stat().st_size // 1024} KB)")

    # 4. Studio portrait renders with Cycles GPU (RTX 3070)
    print("[4/5] Rendering Cycles RTX 3070 portraits...")
    scene = bpy.context.scene
    configure_cycles_gpu(scene, args.samples)
    setup_studio_lighting(scene)

    cam_data = bpy.data.cameras.new("PortraitCam")
    cam = bpy.data.objects.new("PortraitCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.resolution_x = 768
    scene.render.resolution_y = 960
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # Front face close-up
    aim_camera(cam, Vector((0.0, -0.78, head_z + 0.01)), Vector((0.0, 0.0, head_z - 0.01)), lens=85.0)
    scene.render.filepath = str(args.out_dir / "preview_front.png")
    bpy.ops.render.render(write_still=True)

    # 3/4 upper-body warm portrait
    aim_camera(cam, Vector((0.46, -0.92, head_z - 0.02)), Vector((0.0, 0.0, head_z - 0.06)), lens=75.0)
    scene.render.filepath = str(args.out_dir / "preview_threequarter.png")
    bpy.ops.render.render(write_still=True)

    # 5. Clean clay + quad-wireframe topology proof render (EEVEE/Cycles with Wireframe overlay material)
    print("[5/5] Rendering anatomical quad-topology wireframe proof...")
    clay_mat = bpy.data.materials.new("ClayTopoMat")
    clay_mat.use_nodes = True
    nt = clay_mat.node_tree
    nt.nodes.clear()
    out_n = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.72, 0.68, 0.64, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.62
    wire = nt.nodes.new("ShaderNodeWireframe")
    wire.inputs["Size"].default_value = 0.0009
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (0.74, 0.70, 0.66, 1.0)
    mix.inputs["B"].default_value = (0.10, 0.14, 0.22, 1.0)
    nt.links.new(wire.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])

    # Hide hair/clothes briefly or keep base head visible to inspect face topology clearly
    basemesh.data.materials.clear()
    basemesh.data.materials.append(clay_mat)
    for folder, obj in equipped:
        if obj and folder in ("hair", "eyebrows", "eyelashes"):
            obj.hide_render = True

    aim_camera(cam, Vector((0.28, -0.72, head_z + 0.01)), Vector((0.0, 0.0, head_z - 0.01)), lens=85.0)
    scene.cycles.samples = 24
    scene.render.filepath = str(args.out_dir / "preview_wireframe.png")
    bpy.ops.render.render(write_still=True)
    print("ALL HUMAN CHARACTER PREVIEWS DONE!")


if __name__ == "__main__":
    main()
