---
name: blender-to-godot-cozy3d
description: Blender 5.3.1 无头 bpy → .glb → Godot 4.8 暖色低模管线规范（含 GLB chunk 回读校验与可选 MCP 说明）。
metadata:
  stage: production-3d
  source: ohmygame plugins/blender/entries.mjs + local Blender 5.3.1 probe
---

# Blender 5.3.1 → Godot 4.8 暖色低模管线规范

## 本机实测基线
- Blender：`C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`（`Blender 5.3.1`，内置 Python `3.13.13`，`io_scene_gltf2 5.3.43`）
- 调用方式：**默认零依赖无头模式** `--background --factory-startup --python <script.py> -- <args>`（参考 `ohmygame/plugins/blender/entries.mjs`）。

## Blender 5.3 关键 API 红线
1. **不要写 `mat.use_nodes = True`**（Blender 5.3 已报 DeprecationWarning，6.0 拟移除）；新建材质默认已含 `Principled BSDF` 与 `Material Output`。
2. **不要写 `mesh.use_auto_smooth`**（已移除）；低模圆润边缘用 `bpy.ops.object.shade_smooth_by_angle(angle=0.5236)` 或 `bpy.ops.object.shade_smooth()`。
3. `Principled BSDF` 使用新版插槽名：`Base Color`、`Metallic`、`Roughness`、`Specular IOR Level`、`Subsurface Weight`、`Coat Weight`、`Coat Roughness`、`Emission Color`、`Emission Strength`。
4. `bpy.ops.export_scene.gltf` 参数：`export_format='GLB'`、`use_selection=True`、`export_apply=True`、`export_yup=True`、`export_materials='EXPORT'`、`export_image_format='AUTO'`（注意 5.3 无 `'PNG'` 选项）、`export_animations=False`、`export_cameras=False`、`export_lights=False`。

## GLB 结构自检（仿 `ohmygame`）
每次导出后立即在 Python 中解析 `.glb` 二进制头（magic `glTF`）与 JSON chunk，打印并断言：`meshes > 0`、`materials > 0`、`total_bytes > 2048`；再用 Godot 4.8 `GLTFDocument` 无头加载验真。

## 可选：`mcp-for-blender` 实时交互建模
当前机器未安装 `uv`/`uvx`；如需后续接入 `ahujasid/mcp-for-blender`，可先运行 `winget install astral-sh.uv` 并重开终端，再执行 `uvx mcp-for-blender setup`。无此需求时直接用 `tools/swarm_v2/blender_prop_pipeline.py`。
