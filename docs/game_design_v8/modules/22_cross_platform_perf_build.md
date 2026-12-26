<!-- module_id: M22 | pillar: 技术与架构 | priority: P0 核心骨架 | status: ISSUES | tags: 性能与构建, 多端适配, 字体包体, 渲染降级, 自动化管线 -->

# M22 · 跨平台性能优化、包体预算与自动化构建管线设计规格书（v8.0）

> **模块定位**：Performance & Cross-Platform Build Engineer（`M22`）  
> **技术底座**：Godot `4.8.stable.official.6b1d9928d` · 工程路径 `unruly_words/` · 统一横屏视口 `1280×720`（`canvas_items` / `expand`，对齐 R-01）  
> **目标平台**：Windows x86_64 · Linux x86_64 · Android arm64-v8a（+ x86_64 模拟器调试）· Web WASM（V1.0 可选扩展）

---

## 1. 模块目标与相对 v7.4 原型的核心跃升

当前 `unruly_words/`（v7.4）仅服务于 6 关静态字块 + 70 秒短笺的赛前原型，在商业化扩展至 **5 幕 18 场景 + 4 房间象限（`QUAD_DESK` / `QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`）+ `L1–L6 × A–G/M` 语境包 + 24 个 `.glb` 槽位** 后，现有配置会触发四类硬性失控：包体超标、移动端渲染过载、字库缺字与构建脚本割裂。

| 维度 | v7.4 现状（实测基线） | v8.0 商业级目标架构 |
| :--- | :--- | :--- |
| **渲染后端与降级** | `unruly_words/project.godot:38` 仅配置了 `.mobile="gl_compatibility"`，桌面缺省实际运行 `Vulkan Forward+`（`capture-real-verbose.log:53` 实证），`msaa_3d=2`（4x）硬编码全端；`desk_world.gd:69` 仅做 `ssao_enabled = not OS.has_feature("mobile")` 单点判断 | 双轨渲染架构：**桌面 Forward+（High）** vs **Mobile/Web GL Compatibility（Balanced/Compat）**，由 `RenderTierManager` 在首帧统一调度 9 项管线参数 |
| **SubViewport 显存** | `main.gd:442-478` 每个字块分配 1 个独立 `SubViewport`（未设 `disable_3d=true`/`msaa_2d=DISABLED`）；`receipt_vp` 常驻 1024×1360 | 词块统一进入 **静态文本图集/Atlas LRU 缓存池** 或共享复用槽位（同屏常驻 SubViewport ≤ 4 个），按需释放并显式关闭 `disable_3d` 与 `use_hdr_2d` |
| **包体与资产预算** | `Wordshop.exe` 已达 **102MB**、`Wordshop.x86_64` **74MB**、`Wordshop.apk` **28MB**；根目录待迁移资产 `decorative_book_set_01` 62MB、`assets/audio` 128MB | 实施资产准入红线（GLB 减面量化、OGG Vorbis 统一转码、1K/512 分级贴图），守住 **桌面 < 120MB / APK < 65MB / Web 首屏 < 25MB** |
| **中文字体子集化** | `tools/subset_wordshop_font.py:8-9` 仅扫 `scripts/*.gd`，需手动传入源字体路径，缺字仅 `print` 不阻断，`PaperDesk.ttf` 仅 168KB | 全仓自动扫描（`scripts` + `scenes` + `data/*.json` + `soul.md` 模板），零硬编码路径，**缺字即 Exit 1 阻断**，体积硬控 `< 3MB` |
| **导出预设与构建** | `unruly_words/export_presets.cfg` 缺失 Web 预设、Android 缺 Release Keystore 与桌面/图标配置；`scripts/build_android.sh` 仍指向根目录旧原型 `pkson-action-proto.apk` | 统一 `tools/build_all.sh` + `tools/verify_build.py` 六阶段 CI 管线，支持 `--track p0\|v1`，一键导出、签名并做体积与回归门禁 |

---

## 2. 四端性能、内存与包体硬指标预算表

### 2.1 性能与内存预算（Runtime Budgets）

| 指标 | Windows / Linux（1080p High） | Android 中端机（720p Compat） | Web WASM（桌面 WebGL2） |
| :--- | :--- | :--- | :--- |
| **渲染后端** | `forward_plus`（Vulkan 1.3/1.4） | `gl_compatibility`（GLES3） | `gl_compatibility`（WebGL2） |
| **目标帧率 / 帧时** | 稳定 **60fps**（均值 ≤ 12ms，P99 ≤ 20ms） | 稳定 **60fps**（均值 ≤ 14ms，P95 ≤ 18ms） | **≥ 60fps**（均值 ≤ 15ms） |
| **渲染分辨率缩放** | 原生 `1.0x`（支持 1280×720 放大至 1080p/1440p） | 基准 `1280×720`，动态缩放 `0.85x–1.0x`（2D UI 保持原生） | `1.0x`（上限 clamp 至 `1920×1080`） |
| **系统内存 RSS** | `< 900 MB` | **`< 400 MB`**（含引擎 + 音频 + 贴图） | WASM 堆 `< 512 MB` |
| **显存 / GPU 内存** | **`< 600 MB`** | **`< 180 MB`**（VRAM/共享内存） | `< 256 MB` |
| **Draw Call 上限** | `≤ 280` / 帧（四象限全载） | `≤ 120` / 帧（未聚焦象限剔除/合批） | `≤ 140` / 帧 |
| **总三角面预算** | `≤ 250k` Tris（全房间 24 槽位） | `≤ 85k` Tris（移动端 `gltfpack` 减面版） | `≤ 85k` Tris |
| **冷启动至标题可交互** | `< 2.5 s` | `< 3.5 s` | `< 5.0 s`（含 WASM 初始化） |

### 2.2 包体预算分解（Distribution Size Budgets）

> **关键工程现实核查**：当前 `unruly_words/export_presets.cfg` 导出的 `build/wordshop/Wordshop.exe` 为 **102MB**（其中 Godot 4.8 官方 `windows_release_x86_64.exe` 模板本身占 ~99.7MB，当前 PCK 仅约 2.3MB）。若不剥离冗余引擎模块或控制 PCK 体积，18 场景全量资产极易突破 Windows 120MB 红线。

| 资产类别 | 桌面PCK预算（Win/Linux） | Android PCK预算（APK） | Web 首屏预算（Brotli） | 硬性加工规范 |
| :--- | :--- | :--- | :--- | :--- |
| **引擎二进制 + 模板** | Win ~99MB（或裁剪模板 ~62MB） / Linux ~72MB | ~26 MB（仅 `arm64-v8a`） | ~4.2 MB（`web_nothreads_release` Brotli） | Win/Linux 启用 `script_export_mode=2`；Android 禁 `x86/armeabi-v7a` |
| **3D 模型（24 `.glb` 槽位）** | `≤ 8.0 MB` | `≤ 5.0 MB` | `≤ 4.5 MB` | 强制 `blender_normalize_glb.py` + `gltfpack -cc`（禁用未支持扩展的 Meshopt 破坏，移动端纹理 ≤ 512/1K） |
| **PBR 贴图与 4 张 HDRI** | `≤ 6.5 MB`（S3TC/BPTC） | `≤ 4.5 MB`（ETC2/ASTC） | `≤ 3.5 MB`（WebP/VRAM） | 1K 贴图封顶；墙面/纸张/桌面平铺用 512px；移动端 HDRI 转 256px 辐照图 |
| **音频与人声（M15/M16）** | `≤ 12.0 MB` | `≤ 9.0 MB` | `≤ 6.0 MB` | 禁止打包 `.wav` 源文件入正式包；全部转为 OGG Vorbis（环境音 96kbps 立体声，SFX 64kbps 单声道） |
| **中文字体 `PaperDesk.ttf`** | `< 3.0 MB`（目标 1.2–2.2MB） | `< 3.0 MB`（目标 1.2–2.2MB） | `< 2.5 MB`（推荐 ≤ 1.8MB） | `subset_wordshop_font.py` 全量 JSON/代码自动子集化 + WOFF2/TTF 校验 |
| **剧本 JSON / 着色器 / UI** | `≤ 1.5 MB` | `≤ 1.5 MB` | `≤ 1.5 MB` | 二进制/紧凑 JSON；剔除 `docs/`、`tests/`、`tools/`、`*.blend` |
| **成品总包体硬上限** | **Win `< 120 MB`** / **Linux `< 95 MB`** | **APK `< 65 MB`** | **首屏传输 `< 25 MB`** | 若 Win 模板不裁剪导致 PCK 空间紧张（>20MB），V1.0 必启用自定义精简 Export Template（关闭 OpenXR/3D Physics 不必要模块/Navigation/Multiplayer），将 `.exe` 压至 `< 65MB` |

---

## 3. Forward+ vs Mobile/GL Compatibility 自动渲染降级矩阵

系统启动时由 `AppRoot` 子服务 `RenderTierManager`（**非 Autoload**，严守 M19 仅 3 个 Autoload 契约）检测 `RenderingServer.get_current_rendering_method()`、`OS.get_name()`、`OS.has_feature("mobile")` 与用户设置 `render_tier`（`auto | high | balanced | compat`），下发统一的渲染配置契约。

### 3.1 分级矩阵（Tier Matrix）

| 渲染特性 | `TIER_HIGH`（桌面 `forward_plus`） | `TIER_BALANCED`（低配桌面 / 高端手机） | `TIER_COMPAT`（中端 Android / Web） | 对应仓库/上游锚点 |
| :--- | :--- | :--- | :--- | :--- |
| **渲染方法** | `forward_plus` | `gl_compatibility`（或 `mobile`） | `gl_compatibility` | `project.godot:17,38` |
| **3D MSAA** | `Viewport.MSAA_4X`（`2`） | `Viewport.MSAA_2X`（`1`） | `Viewport.MSAA_DISABLED`（`0`）+ FXAA/Canvas 边缘抗锯齿 | 修正 `project.godot:40` 全局写死 `2` |
| **主阴影（`sun_light`）** | `enabled=true`，Soft Medium，2048px，6.5m | `enabled=true`，Hard/PCF 1024px | **`enabled=false`**（仅保留 `lamp_spot` 或接触阴影） | `desk_world.gd:87-96` |
| **台灯聚光阴影（`lamp_spot`）** | `enabled=true`，Soft Medium，2048px | `enabled=true`，1024px，`shadow_blur=1.0` | `enabled=true`，512px，`shadow_blur=0.0`（近桌单光源阴影） | `desk_world.gd:98-110` |
| **SSAO 环境光遮蔽** | `ssao_enabled=true`（Medium，radius 0.34） | `false`（由烘焙 AO 贴图 + `make_contact_shadow` 补足） | `false` | `desk_world.gd:69` |
| **Bloom / Glow** | `glow_enabled=true`，HDR 阈值 `1.52`，Bicubic | `glow_enabled=true`，低通 `levels=3`，无 Bicubic | **`glow_enabled=false`**（光标/印章改用叠加光晕片 `Sprite3D`/Shader） | `desk_world.gd:72-75` |
| **ACES Tonemap** | `TONE_MAPPER_ACES`（`exposure=0.88`） | `TONE_MAPPER_ACES` | `TONE_MAPPER_FILMIC` 或线性校准 LUT（兼顾 GLES3 性能） | `desk_world.gd:67-68` |
| **粒子（台灯浮尘 / 纸屑）** | `amount = 100%`（26+ 浮尘） | `amount = 65%` | `amount = 40%`（禁用透明过度重叠） | `desk_world.gd:204-237` |
| **空间着色器 `quality_tier`** | `2`（双层雨滴 + 折射/雾气全采样 + 颗粒） | `1`（双层雨滴简化 + 无折射） | `0`（单层雨滴 + 窗雾简化 + 禁高开销邻域采样） | `rain_window.gdshader` / M14 |
| **象限视锥与距离剔除** | 全四象限常驻 | 仅激活当前 + 相邻 1 象限高模，远端切低模 | 非当前 `QUAD_*` 的高开销粒子/动画节点 `process_mode = DISABLED` | M02 / M12 四象限拓扑 |

### 3.2 SubViewport 内存与更新治理策略（关键优化）

针对当前 `main.gd:442-478` 为每个词块新建一个 `SubViewport`、`letter.gd:32` 创建 1440×780 `SubViewport`、`main.gd:1404` 创建 1024×1360 `receipt_vp` 的问题，v8.0 强制实施以下契约：

1. **同屏活跃 SubViewport 硬上限 ≤ 4 个**：
   - **字块贴图池（`WordTileTexturePool`）**：彻底废除“每词块常驻一个 `SubViewport`”。改为全局 1 个复用型离屏 `SubViewport`（或 2048×1024 图集页），在关卡加载时顺序把每个词块的汉字绘制渲染为静态 `ImageTexture`（或单帧 `get_texture().get_image()` 烘焙至图集纹理），随后立即释放或复用该 `SubViewport`，单关词块 FBO 显存从 ~30MB 降至 **< 4MB**。
   - **强制关闭冗余附件**：所有文本/手账/短笺 `SubViewport` 必须显式设置：
     ```gdscript
     vp.disable_3d = true
     vp.use_hdr_2d = false
     vp.msaa_2d = Viewport.MSAA_DISABLED
     vp.render_target_update_mode = SubViewport.UPDATE_ONCE
     ```
   - **高清回执导出降级（`receipt_vp`）**：仅在进入 `N5_FINALE` / 导出截图瞬间按需创建 `receipt_vp`（桌面 `1024×1360`，Android/Web `768×1020`），保存/显示完成后即刻释放临时 FBO。
2. **启动期程序化纹理缓存（`ModelSlots`）**：
   - 当前 `model_slots.gd:67-121` 在主线程逐像素循环生成 256×256 木纹与 128×128 纸纹。v8.0 改为构建期预烘焙为 `.png`/`.webp` 放入 `assets/textures/generated/`，启动零 CPU 卡顿。

---

## 4. 中文字体子集化全自动流水线（`subset_wordshop_font.py` v2 规范）

必须彻底升级当前仅扫描 `unruly_words/scripts/*.gd` 且无报错门禁的 `tools/subset_wordshop_font.py`。

### 4.1 字符集自动采集源（Zero-Missing Coverage）

脚本必须从以下**全部静态与动态数据源**并集提取 Unicode 码位：

1. **脚本与场景**：`unruly_words/scripts/**/*.gd`、`unruly_words/scenes/**/*.tscn`、`unruly_words/shaders/*.gdshader`（如有 UI 文案）。
2. **叙事与关卡配置 JSON（M03/M04/M05/M07/M10）**：
   - `unruly_words/data/scenes/*.json`（`LVL_01`–`LVL_18` 全量 TokenScene 原文与合法结果 `expected` / `insert_text` / `evidence_cards`）
   - `unruly_words/data/context_packs/*.json`（`L1–L6 × A–G/M` 64 格全部替换语境包）
   - `unruly_words/data/levels/*.json`（18 关 + 4 幕间 + 3 级非剧透提示 + 退缩余波）
   - `unruly_words/data/journal/*.json`（`user://soul.md` 模板标签、6 种平权终幕标题与外带文案）
   - `docs/research/scripts/script_v61_verified_core.json`（历史基准契约回归覆盖）。
3. **动态运行时保底字符集（Runtime Safe-Set）**：
   - ASCII 可打印字符 `0x0020–0x007E`；
   - 中文全角标点与排版符号：`，。？！：；、“”‘’（）【】《》「」『』—…·～、`；
   - 日期/时间/进度动态字：`年月日周时分秒一二三四五六七八九十零〇第幕天关完已留删改写我爱`。

### 4.2 零硬编码路径查找与双门禁机制

```python
# 源字体解析优先级（严禁硬编码个人电脑绝对路径）：
# 1. CLI 参数 --source-font <path>
# 2. 环境变量 UNRULY_SOURCE_FONT
# 3. 仓库本地缓存（gitignored）tools/font_src/LXGWWenKai-Regular.ttf
# 4. Linux/macOS/Windows 标准用户字体目录扫描（仅查文件名 LXGWWenKai*Regular.ttf）
# 若均未找到 -> 打印下载指引并 sys.exit(2)
```

- **门禁 A · 零缺字阻断（Zero-Tofu Gate）**：排除空白与控制字符（`cp < 0x20` 或 `cp in (0xFEFF,)`）后，若 `missing = chars - cmap.keys()` 非空，输出缺失字符、Unicode 码位及首次出现的文件路径，**强制 `sys.exit(1)` 阻断构建**。
- **门禁 B · 体积预算阻断（Size Gate）**：生成 `unruly_words/assets/fonts/PaperDesk.ttf` 后检测文件大小，硬上限 **`< 3,145,728` bytes（3 MB）**；同时支持 `--check-only` 模式供 CI 校验“仓库现有 `PaperDesk.ttf` 是否已覆盖当前全量文本”（无需本地持有源字体即可做 PR 缺字拦截！）。

---

## 5. 一键构建、签名与产物校验管线规格

废除过时的根目录 `scripts/build_android.sh`，新建统一构建入口 `tools/build_all.sh` 与验证器 `tools/verify_build.py`。

### 5.1 构建管线流程图

```mermaid
flowchart LR
    A["Stage 1: 字体子集化与 --check-only 缺字门禁"] --> B["Stage 2: 资产预算与合规模扫描 (GLB/OGG/Tex)"]
    B --> C["Stage 3: Godot --headless --import (unruly_words/)"]
    C --> D["Stage 4: 自动化回归 (--smoke-test & --rehearse & Token校验)"]
    D --> E["Stage 5: 多端导出与签名 (Win / Linux / Android / Web)"]
    E --> F["Stage 6: 包体硬指标门禁 + SHA256 清单输出"]
```

### 5.2 `unruly_words/export_presets.cfg` 必须补齐的预设与加固项

| 预设槽位 | 平台 | 关键修复与参数锁定 |
| :--- | :--- | :--- |
| `preset.0` | **Android (`arm64-v8a`)** | `package/unique_name="com.pkson.unrulywords"`；显式配置 `textures/vram_compression/etc2_astc=true`；`gradle_build/min_sdk="24"`、`target_sdk="34"`；通过环境变量注入 `keystore/release`、`keystore/release_user`、`keystore/release_password`（严禁明文密码入库）；补齐 `launcher_icons/*`；`exclude_filter` 增加 `assets/raw/*,*.blend,*.wav`（保留必要资源） |
| `preset.1` | **Linux (`x86_64`)** | `binary_format/embed_pck=true`；`texture_format/s3tc_bptc=true`；导出后 `chmod +x` |
| `preset.2` | **Windows Desktop (`x86_64`)** | `binary_format/embed_pck=true`；`texture_format/s3tc_bptc=true`；V1.0 启用精简模板或与外部 `.pck` 分离校验确保总交付 `< 120MB` |
| `preset.3` | **Android Emulator (`x86_64`)** | 保持 `runnable=false` 仅用于本地无真机测试，不进入发行产物目录 |
| `preset.4`（新增） | **Web (`Web` WASM)** | `variant/thread_support=false`（无需服务器 COOP/COEP 头即可在 itch.io / 网页端直开）；`vram_texture_compression/for_desktop=true`、`for_mobile=true`；启用 Brotli/Gzip 预压缩校验首屏 `< 25MB` |

### 5.3 一键命令接口与校验规则（`tools/build_all.sh`）

```bash
# 典型调用示例：
./tools/build_all.sh --track p0 --targets linux,windows,android --mode release
./tools/build_all.sh --track v1 --targets all --mode release --verify-only
```

1. **Android 签名与对齐校验**：若使用 Godot 非 Gradle 导出 APK，脚本自动检测 `$ANDROID_HOME/build-tools/*/apksigner` 与 `zipalign`（或 Godot 内置签名），执行 `apksigner verify --verbose` 验证 v2/v3 签名完整性；AAB 发行包则启用 `gradle_build/use_gradle_build=true` + `export_format=1`。
2. **自定义特征标签（`custom_features`）**：
   - `--track p0` 导出时注入 `p0_showcase` 特征标签，默认主入口进入 3 分钟路演精剪模式，但仍共享同一套工程资源与白盒账本内核（无两套代码分叉）。
   - `--track v1` 注入 `v1_full` 特征标签，开放完整 5 幕 18 场景与 4 象限漫游。
3. **Stage 6 产物门禁（`tools/verify_build.py`）**：
   - 检查输出目录 `build/release/<track>/` 下各端产物是否存在且非空；
   - 核对文件体积：`*.exe`（或 Win 发行目录 ZIP）`< 120MB`、`*.x86_64` `< 95MB`、`*.apk` `< 65MB`、Web 目录 Brotli 传输总和 `< 25MB`；
   - 检查 `assets/fonts/PaperDesk.ttf` 覆盖当前所有 JSON/GDScript 字符且 `< 3MB`；
   - 自动生成 `SHA256SUMS.txt` 与 `build_report.json`（记录 commit hash、引擎版本、各端包体大小、smoke test 通过状态）。

---

## 6. 上下游模块接口契约（严格对齐总宪章）

### 6.1 上游输入契约（Consumed by M22）

| 上游模块 | 契约内容 | 约束与格式 |
| :--- | :--- | :--- |
| **M03 / M04 / M05 / M07 / M10** | 全部文案与词块数据源 | 必须集中存放于 `unruly_words/data/**/*.json`（UTF-8）与 `scripts/`，禁止在外部远程拉取未收录子集的生僻汉字 |
| **M11 / M12** | 24 个 `.glb` 槽位、4 张 HDRI 与 PBR 贴图 | 单模型必须经过 `blender_normalize_glb.py` + `optimize_glb.sh`；禁用 `.blend`、`4K` 贴图进入 `unruly_words/assets/` |
| **M13** | `CameraRig` 1280×720 与四象限切换信号 | 切换 `QUAD_DESK / QUAD_WINDOW / QUAD_KITCHEN_CORNER / QUAD_SHELF` 时发送 `quadrant_changed(quad_id)`，供 M22 触发非激活象限粒子休眠与 LOD 切换 |
| **M14** | 着色器与 VFX 管线 | 所有 `.gdshader` 必须声明 `uniform int quality_tier : hint_range(0, 2) = 2;` 并保持 GL Compatibility 语法兼容 |
| **M15 / M16** | 音频资源（环境音 + 人声 + SFX） | 严禁在导出包体中保留未压缩 `.wav`（总音乐+SFX 包体贡献 ≤ 12MB PC / ≤ 9MB Android） |

### 6.2 下游输出契约（Provided by M22）

| 下游模块 | 暴露接口 / 产物 | 契约说明 |
| :--- | :--- | :--- |
| **M20（设置与存档）** | `RenderTierManager.set_tier(tier_id)` & `get_tier_profile()` | 支持设置菜单切换 `auto / high / balanced / compat`，持久化于 `user://settings.json`（与 `user://soul_state.json` 严格分离） |
| **M16 / M19 / M20（UI与字块）** | `WordTileTexturePool.acquire_tile_texture(text, style_key)` | 统一提供复用型 2D→3D 文本纹理，替代直接 `SubViewport.new()` |
| **M23 / M24（QA与CI门禁）** | `tools/verify_build.py --report` & `--smoke-test` | 输出标准 JSON 验证报告，接入提交前自动检查 |
| **M25 / M26（打包与发布）** | `build/release/<track>/{win,linux,android,web}` + `SHA256SUMS.txt` | 满足 Steam / itch.io / TapTap / 路演现场直装规范的成品与合规许可清单（`OFL.txt`、`SOURCES.md`、`GODOT.txt`） |

---

## 7. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 交付项 | P0 赛前路演版（2026-12-27 封版基准） | V1.0 完整正式版（商业发行基准） |
| :--- | :--- | :--- |
| **构建目标** | Windows x86_64 + Linux x86_64 + Android arm64-v8a（Debug/Demo 签名直装） | 四端全覆盖（含 Windows 精简模板 `<120MB`、Android Release 签名 APK/AAB、Web WASM 无线程版） |
| **渲染策略** | 锁定 `RenderTierManager` 双档切换（桌面 Forward+ 开启 1 盏主光+台灯+SSAO；Android GL Compatibility 关 SSAO/降阴影/关 4x MSAA） | 补齐四象限按距离剔除、全 6 个 M14 着色器 `quality_tier` 分级、`WordTileTexturePool` 图集池 |
| **字体子集化** | `subset_wordshop_font.py` 扩展扫描 `scripts/` + 路演 JSON + `--check-only` 零缺字阻断 | 覆盖全 18 场景 × `L1–L6 × A–G/M` 64 格语境包 + 6 结局变体，体积严格 `< 3MB` |
| **自动化流水线** | 启用新版 `tools/build_all.sh` 替代旧 `scripts/build_android.sh`，跑通 `--smoke-test` 与 `--rehearse` | 接入完整 `verify_build.py` 6 阶段门禁、Android `apksigner` 校验、Web Brotli 传输压测与真机性能 Profiling 曲线 |

---

## 8. 实测现状核查与可验证验收标准

### 8.1 仓库基线实测与已发现缺口（Facts Verified）

1. **`unruly_words/project.godot`（L36–41）**：当前仅配置 `.mobile="gl_compatibility"`，缺失桌面显式覆盖导致桌面实际运行 `Vulkan Forward+`（`capture-real-verbose.log:53` 实测），且 `msaa_3d=2`（4x）未区分平台；按 R-02 将在 `Gate-P0-01` 补齐桌面默认 `gl_compatibility` 并由 `AppRoot` 子服务 `RenderTierManager` 管理分级；与 `docs/research/scripts/script_v61_verified_core.json:18-22`（`720x1280` 竖屏）存在历史残留差异（需以 M01 裁定的 `1280x720` 横屏为准）。
2. **`unruly_words/export_presets.cfg`（L1-163）**：缺少 Web preset；Android preset `package/signed=true` 但 `keystore/debug` 与 `keystore/release` 均未配置、`launcher_icons` 为空、`gradle_build/min_sdk` 与 `target_sdk` 为空。
3. **`build/wordshop/` 实测产物体积**：`Wordshop.apk` 28MB、`Wordshop.x86_64` 74MB、`Wordshop.exe` 102MB（Godot 4.8 官方 Windows Release 模板 `~/.local/share/godot/export_templates/4.8.stable/windows_release_x86_64.exe` 本身即达 104,544,768 bytes，留给内嵌 PCK 空间不足 16MB）。
4. **`tools/subset_wordshop_font.py`（L8-17）**：仅扫描 `unruly_words/scripts/*.gd`，漏扫 JSON 剧本与场景文件，且发现缺字仅 `print("Outside font:")` 不退出；当前 `PaperDesk.ttf` 仅 168KB（168,468 bytes）。
5. **`scripts/build_android.sh`（L11-17）**：仍指向根目录旧原型 `build/pkson-action-proto.apk`，未服务于 `unruly_words/`。
6. **`main.gd:442-478` & `1406-1416`**：词块 `SubViewport` 与 `receipt_vp` 未设置 `disable_3d = true` 与 `use_hdr_2d = false`。
7. **根目录待迁移资产体积风险**：`/home/dianrobot/pkson/assets/models/decorative_book_set_01` 占 **62MB**、`/home/dianrobot/pkson/assets/audio` 占 **128MB**，严禁未经减面/转码直接迁入 `unruly_words/assets/`。

### 8.2 可验证验收命令（Definition of Done）

- **字库零缺字与体积门禁**：`python3 tools/subset_wordshop_font.py --check-only` 返回码 `0`，且 `stat -c%s unruly_words/assets/fonts/PaperDesk.ttf < 3145728`。
- **桌面/无头功能回归**：`godot --headless --path unruly_words --quit-after 5 -- --smoke-test` 输出 `V7_SMOKE_JSON:{...,"ok":true}`（v8.0 扩展后对应 `V8_SMOKE_JSON` 全绿）。
- **四端导出与包体门禁**：`./tools/build_all.sh --track v1 --targets all --mode release` 全流程零 error 完成，产物满足 Win `< 120MB`、Linux `< 95MB`、Android APK `< 65MB`、Web Brotli 首屏 `< 25MB`。
- **真机/实机性能基准**：Windows 1080p（Forward+）与 Android 中端机（GL Compatibility，通过 `adb` / Godot Profiler 采集）30 分钟连续游玩无 OOM、无帧率低于 55fps 持续掉帧、无 `□` 缺字方块。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
