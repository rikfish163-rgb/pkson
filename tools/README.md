# PKSON 3D 资产与美术管线工具集（Godot 4.8 + Android）

本目录提供与 [04_feishu_aligned_master_blueprint.md](../docs/research/blueprints/04_feishu_aligned_master_blueprint.md) 配套的 3D 资产获取、AI 2D 贴图转 PBR、Blender 批量规范化与移动端 GLB 压缩脚本。

## 一、本机已落实环境总览

| 组件 | 路径 / 命令 | 用途 |
| :--- | :--- | :--- |
| **Godot 4.8** | `godot` (`~/.local/bin/godot`) | 引擎与 Android 导出（已关联 Blender 路径与 Android SDK / JDK 17） |
| **Blender 4.5.18 LTS** | `blender` (`~/.local/bin/blender`) | 建模、UV、材质、烘焙、无头脚本自动化与 Godot 原生 `.blend` 导入 |
| **gltf-transform 4.5.1** | `gltf-transform` | glTF/GLB 检查、去重、裁剪、贴图降采样 |
| **gltfpack 1.3** | `gltfpack` (`~/.local/bin/gltfpack`) | 移动端网格量化与减面 |
| **gflow CLI** | `gflow` (`~/.local/bin/gflow`) | Google Flow（Banana 3）生成高质感 2D 美术贴图/手账插画/概念图 |
| **3D/PBR Python 环境** | `pkson-3d-python` (`~/.local/share/pkson-3d-tools`) | 预装 `trimesh`, `pygltflib`, `opencv-python-headless`, `Pillow`, `numpy`, `scipy`, `requests` |
| **FFmpeg** | `ffmpeg` (`~/.local/bin/ffmpeg`) | 环境音效转码（OGG/WAV）与实机演示视频压制 |

## 二、常用命令速查

### 1. 一键下载 Poly Haven CC0 素材（自动记录到 `assets/LICENSES.md`）

```bash
# 下载天空 HDRI（1k 适合 Android）
python3 tools/fetch_polyhaven.py hdri --res 1k <asset_id>

# 下载 PBR 贴图（Diffuse + OpenGL Normal + Roughness + AO）
python3 tools/fetch_polyhaven.py texture --res 1k <asset_id>

# 下载 3D 模型（glTF + 贴图）
python3 tools/fetch_polyhaven.py model --res 1k <asset_id>
```

### 2. Banana 3 / GPT-Image 生成的 2D 图一键转 Godot 4 PBR 四件套

```bash
# 生成 Albedo + OpenGL Normal + Roughness + AO（可选 --seamless 无缝平铺）
./tools/img2pbr.py input_texture.png -o assets/textures/custom --size 1024 --seamless
```

### 3. Blender 无头规范化任意 3D 模型为 Godot 桌面道具 `.glb`

```bash
# 底部居中到原点 + 指定真实高度（例如 0.12 米高的水杯）+ 可选减面
blender --background --python tools/blender_normalize_glb.py -- raw.glb assets/models/cup_clean.glb --height 0.12 --decimate 0.5
```

### 4. Android `gl_compatibility` 移动端 `.glb` 压缩与检查

```bash
./tools/optimize_glb.sh assets/models/raw.gltf assets/models/optimized.glb 1024
```
