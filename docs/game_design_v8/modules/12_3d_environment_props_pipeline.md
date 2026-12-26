<!-- module_id: M12 | pillar: 美术与镜头 | priority: P0 核心骨架 | status: ISSUES | tags: 3D资产, GLB槽位, 场景管线, 多态变体, 跨象限环境 -->

# M12 · 3D 房间环境与标准化 `.glb` 资产管线设计规格书（v8.0）

> **模块编号**：`M12` ｜ **所属支柱**：美术与镜头 ｜ **优先级**：P0 核心骨架（底座与 P0 槽位）+ P1 完整体验（四象限与全量变体）  
> **基准工程**：`/home/dianrobot/pkson/unruly_words/`（Godot **4.8.stable**，`GL Compatibility`）

---

## 1. 模块目标与 v7.4 → v8.0 核心跃升

当前 `unruly_words` 原型仅在 `model_slots.gd` 与 `MODEL_SLOTS.md` 中声明了 13 个基础槽位，且实际仅有 1 个模型文件 `lamp.glb`（Kenney CC0，456 渲染顶点），其余场景物体仍由 `still_life.gd` 硬编码几何原语搭建。与此同时，仓库根目录 `assets/` 下沉睡着 8 个 Poly Haven CC0 模型、4 张 1K HDRI、5 套 PBR 贴图及 `mirror_fog.gdshader`、`light_shaft.gdshader`，尚未合入主工程。

| 维度 | v7.4 原型现状（实测基线） | v8.0 商业级完整标准 |
| :--- | :--- | :--- |
| **空间尺度** | 单一深色桌板（`desk_world.gd` 拉伸至 `4.10×2.08m`）+ 平面背景墙，无探索空间 | **四象限完整室内书房**（`QUAD_DESK` / `QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`），支持镜头切换与空间漫游 |
| **资产槽位** | 13 个未归一化槽位，1 个 `.glb` 实装（且未被 `still_life.gd` 调用），无碰撞/LOD | **24 个标准化 `.glb` 槽位**，整合全部 8 个 Poly Haven 模型 + 4 张 HDRI + PBR 贴图，含 LOD0/LOD1、碰撞壳与接触阴影 |
| **物件叙事** | 6 个静态单态纪念物（`SOUVENIR_SLOTS` 仅 6 位），无法反映跨周时间流逝 | **跨周物件 3–4 态几何+材质变体**（如 `noodle_bowl` 4 态、`paper_note` 3 态、`potted_plant` 3 态），与 `user://soul_state.json` 双向联动 |
| **生产管线** | `optimize_glb.sh` 调用 `gltf-transform` 且关闭全部压缩（`--compress false`） | **Blender 4.5.18 LTS + `gltfpack` 1.3 + `gltf-transform` 4.5.1** 自动化流水线，输出压缩 `.glb` 与 `asset_manifest.json` 门禁 |
| **隐私与回滚** | `clear_souvenirs()` 粗暴清空，无局部周目状态回滚 | 接入 `SoulJournal` **5 步物理零残留硬删**，支持按周目/槽位精确退回默认态并释放缓存材质 |

---

## 2. 四象限 3D 房间布局与环境迁移规范

### 2.1 世界坐标系与尺度契约
- **桌面基准**：主编辑桌顶面严格对齐 **`Y = 0.000 m`**（延续 `desk_world.gd` 与 `model_slots.gd` 已有交互平面），室内地板位于 `Y = -0.800 m`，天花板 `Y = +2.240 m`，后墙位于 `Z = -0.960 m`。
- **局部原点与朝向**：除 `desk` 将顶面中心锚定在 `Y = 0`（`aabb.end.y = 0`）外，其余 23 个槽位统一将 **包围盒脚底中心置于 `(0, 0, 0)`**，正面朝玩家 **`+Z`**、上方 **`+Y`**，根节点旋转 `(0,0,0)`、缩放 `(1,1,1)`。
- **修复桌板缩放错位**：当前 `desk_world.gd:121` 对 `desk` 传入 `Vector3(4.10, 0.07, 2.08)`，若直接导入带桌腿的 `wooden_table_02_1k.gltf`（实测高 `0.799 m`），`ModelSlots.make()` 的等比最小轴缩放 `0.07 / 0.799 = 0.0876` 会把整张桌子缩成 10 厘米玩具。v8.0 规范明确区分两档：P0 阶段将 `wooden_table_02` 拆分后的桌板主体严格归一化为 **`4.10 × 2.08 × 0.07 m`**（顶面 `Y=0`，与 `desk_world.gd:121` 100% 逐字节对齐，零拉伸失真）；V1.0（`WBS-V1-12`）切换为含桌腿整桌（`4.10 × 2.08 × 0.80 m`，桌腿与围板向 `-Y` 延伸至 `-0.800 m`）时，同步将 `desk_world.gd:121` 的 `target_size.y` 由 `0.07` 更新为 `0.80`，彻底解决尺寸割裂。

### 2.2 四象限空间拓扑与资产分布

```mermaid
flowchart LR
    subgraph ROOM["3D 书房四象限空间 (Y=0 为桌面基准)"]
        W["QUAD_WINDOW (Z: -0.96 ~ -0.68)<br/>rain_window + light_shaft<br/>window_frame / potted_plant / alarm_clock / ornate_mirror"]
        K["QUAD_KITCHEN_CORNER (X: -2.10 ~ -1.25)<br/>mini_fridge / noodle_bowl / mug_warm(tea_set) / strawberry_box / takeout_bag"]
        D["QUAD_DESK (X: -1.15 ~ +1.15, Z: -0.65 ~ +0.65)<br/>desk / sentence_rail / type_block / cursor_red / enter_key / stamp / printer / lamp / phone_facedown"]
        S["QUAD_SHELF (X: +1.25 ~ +2.05)<br/>keepsake_shelf / book_stack / soul_journal / cardboard_box / cat_figurine / paper_note"]
    end
    K --> D
    W --> D
    S --> D
```

### 2.3 根目录 CC0 环境资源整合清单
将 `/home/dianrobot/pkson/assets/` 与 `/home/dianrobot/pkson/shaders/` 下已验证 CC0 资源迁移并规范命名至 `unruly_words/assets/`：
1. **4 张 1K HDRI 驱动全五相光影（`night / lamp / overcast / dusk / morning`）**：
   - `night` → `dikhololo_night_1k.hdr`
   - `lamp` → `cayley_interior_1k.hdr`
   - `overcast`（幕 2 阴晴过渡米灰）→ `cayley_interior_1k.hdr` 低饱和去暖过滤（与 `WorldEnvironment` 5 相无缝插值）
   - `dusk` → `belfast_sunset_puresky_1k.hdr`
   - `morning` → `kloofendal_misty_morning_puresky_1k.hdr`
   - *移动端适配*：在 `GL Compatibility` + Android 端使用烘焙低分辨率环境辐照图（`256×128`），保留 `WorldEnvironment` 五相色彩插值兜底。
2. **5 套 PBR 贴图与 2 个待迁着色器**：
   - `wood_table_001`（桌面/木架）、`beige_wall_001`（房间墙体）、`rough_linen`（窗帘与桌布）、`brown_leather`（书写垫与手账封面）、`route1`（`journal_left/right/spread.jpg` 与 `portrait.jpg`）。
   - 迁移 `shaders/mirror_fog.gdshader`（驱动 `ornate_mirror` 雾面擦拭）与 `shaders/light_shaft.gdshader`（驱动 `lamp` 与窗台丁达尔光束），与现有 `unruly_words/shaders/rain_window.gdshader`、`courtyard.gdshader` 协同。

---

## 3. 24 个标准化 `.glb` 资产槽位清单

保留原有 13 个槽位名称以保证 `model_slots.gd` 向后兼容，新增 11 个商业级交互与空间槽位。全场景在最密视角下总渲染三角面预算控制在 **≤ 65,000 Tris**，Draw Call **≤ 95**。

### 3.1 A 组：英雄交互与文字解谜内核（7 槽位）

| # | 槽位 ID (`slot_name`) | 象限 | 推荐尺寸 W×D×H (m) | 来源/制作方式 | 面数预算 (LOD0 / LOD1) | 纹理上限 | 碰撞体 & 接触阴影 |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 1 | `desk` | `QUAD_DESK` | `4.10 × 2.08 × 0.07`（P0 桌板对齐 `desk_world.gd:121`；V1.0 含腿 `0.80` 同步改 `target_size.y`） | Poly Haven `wooden_table_02` 拆分扩面 | `2,400 / 900` | `1024px` | `BoxShape3D`（桌面）+ 无阴影 |
| 2 | `cursor_red` | `QUAD_DESK` | `0.048 × 0.036 × 0.16` | 自研精修工字形 + 2 级成长光环节点 | `1,200 / 450` | `256px` | `CapsuleShape3D` + 软光晕 |
| 3 | `enter_key` | `QUAD_DESK` | `0.24 × 0.22 × 0.105` | 自研双子节点（`Base` + `Cap` 键帽） | `1,800 / 700` | `512px` | `BoxShape3D` + 接触阴影 `0.30×0.28` |
| 4 | `sentence_rail` | `QUAD_DESK` | `1.36 × 0.16 × 0.05` | 自研胡桃木滑轨 + 黄铜边 + 进度槽 | `1,600 / 600` | `512px` | `BoxShape3D` + 接触阴影 `1.40×0.20` |
| 5 | `type_block` | `QUAD_DESK` | `0.20 × 0.05 × 0.095` | 自研倒角木牌 + 正面平展 `Mesh_TextPlate` | `900 / 350` | `512px`（文字动态叠层） | `BoxShape3D` + 动态底座影 |
| 6 | `printer` | `QUAD_DESK` | `0.26 × 0.19 × 0.15` | 自研复古热敏小票机（含出纸槽 `Socket_Paper`） | `2,200 / 850` | `512px` | `BoxShape3D` + 接触阴影 `0.32×0.25` |
| 7 | `stamp` | `QUAD_DESK` | `0.11 × 0.11 × 0.16` | 自研车削木柄 + 黄铜环 + 红胶印底 | `1,400 / 500` | `512px` | `CylinderShape3D` + 接触阴影 `0.14×0.14` |

### 3.2 B 组：跨周叙事与生活静物（9 槽位）

| # | 槽位 ID (`slot_name`) | 象限 | 推荐尺寸 W×D×H (m) | 来源/制作方式 | 面数预算 (LOD0 / LOD1) | 纹理上限 | 碰撞体 & 接触阴影 |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 8 | `noodle_bowl` | `QUAD_KITCHEN_CORNER` / `DESK` | `0.18 × 0.18 × 0.10` | 自研陶瓷碗 + 4 态子节点（见第 4 节） | `3,200 / 1,200` | `512px` | `CylinderShape3D` + 阴影 `0.22×0.22` |
| 9 | `cat_figurine` | `QUAD_SHELF` / `DESK` | `0.15 × 0.15 × 0.15` | 自研三花猫摆件 + 可注水瓷碟 | `2,400 / 900` | `512px` | `ConvexPolygonShape3D` + 阴影 `0.20×0.20` |
| 10 | `strawberry_box` | `QUAD_KITCHEN_CORNER` / `DESK` | `0.18 × 0.14 × 0.08` | 自研牛皮纸盒 + 6 颗分层草莓 | `2,800 / 1,000` | `512px` | `BoxShape3D` + 阴影 `0.22×0.18` |
| 11 | `paper_note` | 全象限复用 | `0.17 × 0.12 × 0.012` | 自研 3 态纸片网格 + `Mesh_NoteText` UV | `600 / 200` | `512px` | `BoxShape3D` + 极薄投影 |
| 12 | `mug_warm` | `QUAD_KITCHEN_CORNER` / `DESK` | `0.24 × 0.18 × 0.12` | Poly Haven `tea_set_01` 裁剪茶壶/暖杯组 | `3,400 / 1,300` | `512px` | `CylinderShape3D` + 阴影 `0.26×0.20` |
| 13 | `soul_journal` | `QUAD_SHELF` / `DESK` | `0.28 × 0.22 × 0.04` | 自研皮面手账 + `route1/journal_*.jpg` | `2,000 / 750` | `1024px` | `BoxShape3D` + 阴影 `0.32×0.26` |
| 14 | `phone_facedown` | `QUAD_DESK` | `0.08 × 0.16 × 0.012` | 自研倒扣手机（屏幕朝下、边缘微光导光条） | `800 / 300` | `256px` | `BoxShape3D` + 阴影 `0.11×0.19` |
| 15 | `alarm_clock` | `QUAD_WINDOW` | `0.13 × 0.08 × 0.14` | Poly Haven `alarm_clock_01` 归一化 | `2,600 / 1,000` | `512px` | `CylinderShape3D` + 阴影 `0.16×0.12` |
| 16 | `takeout_bag` | `QUAD_KITCHEN_CORNER` | `0.22 × 0.16 × 0.24` | 自研牛皮纸外卖袋 + 热敏小票贴条 | `1,500 / 600` | `512px` | `BoxShape3D` + 阴影 `0.26×0.20` |

### 3.3 C 组：室内建筑与四象限环境道具（8 槽位）

| # | 槽位 ID (`slot_name`) | 象限 | 推荐尺寸 W×D×H (m) | 来源/制作方式 | 面数预算 (LOD0 / LOD1) | 纹理上限 | 碰撞体 & 接触阴影 |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| 17 | `lamp` | `QUAD_DESK` | `0.24 × 0.36 × 0.56` | Poly Haven `desk_lamp_arm_01`（替代旧 Kenney 地灯） | `3,800 / 1,400` | `1024px` | `ConvexPolygonShape3D` + `Socket_Bulb` |
| 18 | `potted_plant` | `QUAD_WINDOW` | `0.26 × 0.26 × 0.34` | Poly Haven `potted_plant_02` + 3 态花叶组 | `4,200 / 1,600` | `512px` | `CylinderShape3D` + 阴影 `0.30×0.30` |
| 19 | `book_stack` | `QUAD_SHELF` / `DESK` | `0.42 × 0.26 × 0.22` | Poly Haven `decorative_book_set_01_1k.blend` 导出 | `2,800 / 1,000` | `1024px` | `BoxShape3D` + 阴影 `0.46×0.30` |
| 20 | `ornate_mirror` | `QUAD_WINDOW` | `0.34 × 0.14 × 0.48` | Poly Haven `ornate_mirror_01` + `mirror_fog` 镜片 | `3,200 / 1,200` | `1024px` | `BoxShape3D` + 阴影 `0.38×0.18` |
| 21 | `cardboard_box` | `QUAD_SHELF` | `0.46 × 0.36 × 0.32` | Poly Haven `cardboard_box_01`（打包/搬家隐喻） | `1,400 / 550` | `512px` | `BoxShape3D` + 阴影 `0.50×0.40` |
| 22 | `mini_fridge` | `QUAD_KITCHEN_CORNER` | `0.54 × 0.52 × 0.88` | 自研低面数圆角小冰箱 + 磁贴锚点组 `Socket_Magnet_*` | `2,600 / 1,000` | `1024px` | `BoxShape3D` + 接地投影 |
| 23 | `keepsake_shelf` | `QUAD_SHELF` | `0.78 × 0.28 × 1.12` | 自研四层实木书架（兼容 `L1-L6` 静物陈列） | `2,200 / 850` | `1024px` | `BoxShape3D` 复合 + 接地投影 |
| 24 | `window_frame` | `QUAD_WINDOW` | `1.80 × 0.22 × 1.38` | 自研窗框窗台组（适配 `rain_window` 与 `rough_linen` 窗帘） | `1,800 / 700` | `1024px` | `BoxShape3D` + 遮光框 |

---

## 4. 跨周物件多态变体与材质状态机

### 4.1 统一热切换协议（`ModelSlots` 扩展）
为避免跨幕/跨周目切换时重复实例化 `.glb` 引起卡顿，所有跨周物件采用 **“单 `.glb` 多分支节点 + 运行时材质参数覆写”** 策略：
- **节点命名约定**：`.glb` 内部放置共用主体 `Mesh_Base` 与互斥状态分支 `State_<variant_id>`；`ModelSlots.make(slot_name, target_size, variant_id = "default")` 加载后自动隐藏非当前 `variant_id` 分支，后续可通过 `ModelSlots.set_variant(node, variant_id, animate = true)` 原地平滑切换。

```json
{
  "slot": "noodle_bowl",
  "active_variant": "hot_eggs",
  "available_variants": ["cold_takeout", "hot_eggs", "washed_wet", "double_bowls"],
  "material_overrides": {
    "roughness_scale": 0.85,
    "steam_particles": true,
    "wetness": 0.15
  },
  "soul_binding": "world_props.noodle_bowl"
}
```

### 4.2 核心跨周物件多态状态矩阵

| 槽位 ID | 状态 ID (`variant_id`) | 触发剧情/日历阶段 | 几何节点变化 (`State_*`) | 材质/着色器/特效覆写 |
| :--- | :--- | :--- | :--- | :--- |
| **`noodle_bowl`** | `cold_takeout` | 序幕 Day 1 / 未接纳状态 | 半掀塑料盖 + 凝固面团 | 汤面 `roughness = 0.68`，关闭热气粒子 |
| `noodle_bowl` | `hot_eggs` | Act I Day 2（煮面加俩蛋） | 敞口瓷碗 + 双荷包蛋 + 搁置竹筷 | 汤面 `roughness = 0.18`，开启 `CPUParticles3D` 缓升热气 |
| `noodle_bowl` | `washed_wet` | Act I 幕间整理 / Act II 清晨 | 空碗 + 碗边倒扣筷子 | 内壁启用水痕高光覆写（`roughness = 0.08, specular = 0.72`） |
| `noodle_bowl` | `double_bowls` | Act II/III（有人来访/共食） | 双瓷碗并置（一大一小差异色釉边缘） | 双碗各自独立热气，触碰触发清脆瓷器碰撞音 |
| **`paper_note`** | `folded` | 刚收到/未拆阅状态 | 对折纸片 + 折痕法线贴图 | 高漫反射粗糙度 `0.85`，隐藏文字表面 |
| `paper_note` | `unfolded` | 阅读/编辑聚焦态 | 展平微弧纸片 + `Mesh_NoteText` | 挂载动态 `ViewportTexture`（来自 M15 `PaperDesk.ttf`） |
| `paper_note` | `curled_corner` | 跨周陈旧/贴附态（冰箱/镜角） | 角落翘起 12° 网格 + 胶带条 `Mesh_Tape` | 纸缘微泛黄偏色 `Color("E6D5B8")` |
| **`potted_plant`** | `withered_bud` | 序幕 / Act I 初期 | 仅 3 瓣低垂枯黄嫩芽 | 叶片 `albedo` 降饱和、关闭 `emission` |
| `potted_plant` | `fresh_leaves` | Act II（`calendar_day >= 10` 且存在照料事实，已按 R-04 彻底解耦 `daylight`） | 舒展 10 片翠绿叶片（复用 `potted_plant_02`） | `roughness = 0.52`，微弱次表面暖透射 `emission = 0.12` |
| `potted_plant` | `blooming` | Act III / 终幕 Day 25 | 叶片饱满 + 顶枝 `State_Blossom` 2 朵小白花 | 花瓣奶油暖白自发光 `0.18`，随微风轻摆 |
| **`ornate_mirror`** | `fogged` | 初次探索 `QUAD_WINDOW` | 完整镜框 + 镜面平板 | `mirror_fog.gdshader` 参数 `fog_density = 0.88` |
| `ornate_mirror` | `wiped_clear` | 玩家擦拭镜面后 | 同左 | 实时更新 `wipe_mask` 纹理揭示 `portrait.jpg` |
| `ornate_mirror` | `sticky_note_attached` | Act II/III 留痕 | 镜角显现便签网格 | 联动 `note_tint` 与可点击聚焦触发 `VERB_IMPRINT` |
| **`soul_journal`** | `closed` / `open_spread` / `sealed_ribbon` | 序幕 / 幕间回顾 / 终幕"合上手账" | 合拢厚本 / 摊开双页 / 丝带系扣 | 切换 `journal_spread.jpg` 与动态章节印章贴图 |
| **`phone_facedown`** | `silent_dark` / `muted_buzz_glow` / `flipped_peace` | 夜间静音 / 收到问候震动 / 终幕和解平静 | 屏幕朝下 / 屏幕朝下+边框微抬 / 微斜置旁 | 边框导光条 `emission` 脉动（拒绝刺眼弹窗） |

---

## 5. Blender 4.5 + `gltfpack` 1.3 自动化入库流水线

针对当前 `tools/optimize_glb.sh` 关闭压缩（`--compress false --texture-compress false`）及 `tools/blender_normalize_glb.py` 缺少朝向/LOD/碰撞体处理的缺口，规范 5 阶段自动化 CLI 流水线（由 `tools/build_asset_pipeline.py` 统一编排批处理）：

```mermaid
flowchart LR
    S1["1. 原始资产<br/>.blend / .gltf / .obj"] --> S2["2. Blender 4.5 无头归一化<br/>blender_normalize_glb.py<br/>+Z朝向 / Y=0脚底 / LOD0+LOD1 / Col_*"]
    S2 --> S3["3. gltfpack 1.3 压缩<br/>-cc -kn -km -tl &lt;MAX_TEX&gt; -tc"]
    S3 --> S4["4. gltf-transform inspect 门禁<br/>面数/纹理/包围盒/无多余灯光相机校验"]
    S4 --> S5["5. 输出入库<br/>unruly_words/assets/models/*.glb<br/>+ asset_manifest.json"]
```

### 5.1 各阶段硬性工程规则
1. **阶段 1 — Blender 4.5 无头归一化（升级 `tools/blender_normalize_glb.py`）**：
   - 新增 `--front-axis`（如将 `-Y` 转正为 `+Z`）、`--anchor bottom|top`（`desk` 用 `top`，其余全用 `bottom`）、`--lod1-ratio 0.40`（自动生成 `*_LOD1` 网格节点）、`--collider box|cylinder|convex`（自动生成简化 `Col_*` 节点标记，禁止直接用高模生成凹面碰撞）。
   - 严禁导出残留 `Camera`、`Light`、`Empty` 垃圾节点；保留约定的 `Base` / `Cap` / `State_*` / `Socket_*` 节点名。
2. **阶段 2 — `gltfpack` 1.3 自动化压缩（重写 `tools/optimize_glb.sh`）**：
   - 标准命令行：`gltfpack -i "$RAW_GLB" -o "$OPT_GLB" -cc -kn -km -tl "$MAX_TEX"`。
   - **关键参数语义**：
     - `-cc`：启用网格量化与 `EXT_meshopt_compression` 高压缩比（Godot 4.8 glTF 导入器原生支持）；
     - `-kn` / `-km`：锁定命名节点与材质合并边界，防止 `Cap` / `State_*` / `Socket_*` 被优化合并销毁；
     - `-tl "$MAX_TEX"`：强制钳制纹理分辨率上限（与第 3 节表一致：`256` / `512` / `1024`）；
     - 纹理格式：桌面与 Android `gl_compatibility`（`project.godot:39` 已启用 `import_etc2_astc=true`）保留内嵌 PNG/JPEG 由 Godot 导入期转码 ETC2/S3TC，或按需启用 `-tc`（KTX2 BasisU UASTC）以降低包体体积。
3. **阶段 3 — 门禁校验与 `asset_manifest.json`**：
   - 调用 `gltf-transform inspect` 校验：`renderVertexCount` / `glPrimitives` 不超对应槽位预算、所有纹理尺寸 `<= MAX_TEX`、`extensionsUsed` 无不受支持扩展；不达标直接返回非零退出码阻止合入 `unruly_words/assets/models/`。
   - 自动生成 `unruly_words/assets/models/asset_manifest.json`，记录 `slot_name`, `quadrant`, `target_size_m`, `tris_lod0`, `tris_lod1`, `max_tex_px`, `collider_type`, `variants`, `license`, `sha256`。

---

## 6. 上游 / 下游模块精确接口契约

| 交互方向 | 关联模块 | 接口 / 数据契约 | 约束与行为 |
| :--- | :--- | :--- | :--- |
| **上游输入** | **M02 / M03**（四象限剧情与绝对日历） | `set_act_and_day(act_id: int, day_idx: int)` | 按统一绝对日历（Day 1 → Day 25）批量更新 `potted_plant`、`soul_journal`、`noodle_bowl` 默认跨周态 |
| **上游输入** | **M03 / M04**（`L1-L6` × `A-G/M` 分流） | `apply_life_pack_props(life_id: String, conflict_id: String)` | 在 `QUAD_SHELF` 与 `QUAD_DESK` 边缘静默置换对应生活静物（如考公教材/工牌/租房钥匙/快递盒），**严禁贴人格标签** |
| **上游输入** | **M06**（6 大物理文字动词） | `VERB_STRIKE`~`VERB_IMPRINT` 交互回调 | 为 `type_block`、`enter_key`、`stamp`、`paper_note` 提供精准 `CollisionShape3D` 与物理高亮材质通道 |
| **上游输入** | **M11 / M14**（五相光照色彩脚本与着色器） | `set_light_phase(phase: String, duration: float)` | 同步切换五相光影（`night / lamp / overcast / dusk / morning`）与 4 张 HDRI 环境贴图、窗外 `rain_window` 降雨强度、`lamp` 灯泡自发光与 `light_shaft` 浓度 |
| **下游输出** | **M13**（镜头与运镜） | `get_quad_focus_anchor(quad_id: String, slot_name: String) -> Dictionary` | 返回世界坐标、推荐相机机位与景深安全距离，供 `QUAD_*` 平滑推拉运镜 |
| **下游输出** | **M14**（动态汉字贴图） | `Mesh_TextPlate` / `Mesh_NoteText` 表面材质槽 | 保证正面 UV `[0,1]×[0,1]` 无拉伸、法线朝 `+Z`，供 `PaperDesk.ttf` 高清纹理直贴 |
| **下游输出** | **M15**（6 总线物理拟音与动态声景） | `meta["surface_sfx"]`（`wood` / `ceramic` / `paper` / `brass` / `glass`） | 碰撞或放下物件时自动路由至对应拟音组（`sfx_ceramic_tap.ogg`、`sfx_paper_rustle.ogg` 等） |
| **双向同步** | **M09 / M20**（`user://soul_state.json` v3） | `world_props` 节点序列化 & `rollback_props_for_hard_delete(scope)` | 5 步物理零残留硬删执行第 3 步时，立刻回滚对应周目/槽位 3D 物件至初始变体并 `queue_free()` 运行时克隆体，清理临时纹理缓存 |

---

## 7. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 交付阶段 | 槽位覆盖与场景范围 | 变体与管线深度 |
| :--- | :--- | :--- |
| **P0 赛前路演版**<br>（2026-12-27 12:00 封版） | 1. 完成 `QUAD_DESK` + `QUAD_WINDOW` 背景精修；<br>2. 实装 **10 个 P0 `.glb` 槽位**：`desk`, `cursor_red`, `enter_key`, `sentence_rail`, `type_block`, `lamp`（替换为 `desk_lamp_arm_01`）, `noodle_bowl`, `cat_figurine`, `paper_note`, `potted_plant`；<br>3. 其余 14 个槽位保留优化版 PBR 多部件兜底，并修复 `SOUVENIR_SLOTS` 越界与 `Keepsake0` 冲突；<br>4. 迁移 4 张 HDRI 与 `wood_table_001` / `brown_leather` / `beige_wall_001` 贴图至 `unruly_words/assets/`。 | `noodle_bowl` 实装 `cold_takeout` & `hot_eggs` 2 态；`potted_plant` 实装 3 态生长；`blender_normalize_glb.py` + `gltfpack` 批处理脚本跑通并生成首版 `asset_manifest.json`。 |
| **V1.0 完整正式版** | 1. 扩建完整 **四象限室内房间**（新增 `QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 可切换焦点漫游）；<br>2. 补齐全部 **24 个 `.glb` 槽位**（含从 `.blend` 导出 `book_stack`、`ornate_mirror`、`alarm_clock`、`cardboard_box`、`mug_warm`、`mini_fridge`、`keepsake_shelf`、`soul_journal`、`phone_facedown`、`takeout_bag`、`window_frame`）；<br>3. 迁入并打通 `mirror_fog.gdshader` 擦镜互动与 `light_shaft.gdshader`。 | 全部跨周物件 3–4 态几何/材质变体上线；接入 `L1-L6` 无感静物替换表；打通 `user://soul_state.json` 5 步硬删 3D 物件回滚与全量 LOD 性能门禁。 |

---

## 8. 可验证验收标准（现状 vs 目标）

### 8.1 当前仓库实测基线（已验证，未达标项见 `risks_and_mitigations`）
- `unruly_words/assets/models/` 仅含 `lamp.glb`（`13,200 B`，`456` 渲染顶点，实测未被 `still_life.gd` 使用）；
- `assets/models/` 存在 8 个 Poly Haven CC0 资产（其中 `wooden_table_02` 为 `196` 三角面、`decorative_book_set_01` 仅有 `.blend`）；
- 本机环境已验证工具链就绪：`Blender 4.5.18 LTS`、`gltfpack 1.3`、`gltf-transform 4.5.1` 均可直接调用。

### 8.2 M12 交付验收红线（待实施与实测）
1. **自动化管线实测**：运行新版 `tools/build_asset_pipeline.py`（Blender 4.5 + `gltfpack 1.3`）处理全部 24 槽位，输出零报错，且 `gltf-transform inspect` 验证每件模型均无多余相机/灯光节点、纹理 `<= 1024px`、脚底原点偏差 `< 0.001 m`。
2. **热替换与变体切换测试**：`ModelSlots.make(slot, size, variant)` 对 24 个槽位逐一实例化，验证各 `State_*` 互斥显隐正确、AABB 自动贴合桌/架表面无穿模悬空。
3. **四象限与硬删回归测试**：在 `tests/rehearse.gd` 中覆盖 `QUAD_DESK` → `QUAD_WINDOW` → `QUAD_KITCHEN_CORNER` → `QUAD_SHELF` 切换及 `SoulJournal` 5 步物理硬删后，桌面与陈列架物件 100% 回到初始态。
4. **移动端渲染门禁**：Godot 4.8 `GL Compatibility` 运行时，全四象限同屏最高视锥面数 `<= 65,000 Tris`，Draw Call `<= 95`，帧率稳定 `60 fps`。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
