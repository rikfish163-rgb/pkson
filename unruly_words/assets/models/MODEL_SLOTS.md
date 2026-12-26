# 《字不听话》（Unruly Words）v8.0.6 · 3D 模型槽位与多态工艺规范

将导出的 `.glb` 模型放入项目相对路径 `unruly_words/assets/models/<槽位名>.glb`（引擎内对应 `res://assets/models/<槽位名>.glb`），即可被 `ModelSlots` 自动加载并替换程序化兜底几何体，**无需改动玩法脚本**。

---

## 一、统一导出、尺寸与 `Y = 0.0` 几何契约

1. **文件格式**：glTF 2.0 二进制单文件 `.glb`（纹理内嵌，禁止携带 `Camera`、`Light` 或动态汉字网格；汉字由引擎运行时通过 `PaperDesk.ttf` 烘焙贴图挂载到 `Mesh_TextPlate` / `Mesh_NoteText`）。
2. **世界单位与朝向**：
   - 单位：**米（m）**
   - 朝向：正面朝向玩家 **`+Z`**，上方朝向 **`+Y`**；根节点位移 `(0, 0, 0)`、旋转 `(0, 0, 0)`、缩放 `(1, 1, 1)`。
3. **书桌基准尺寸（v8.0.6 冻结契约）**：
   - 书桌脚印：**宽 `4.10m` × 深 `2.08m`**，桌面交互工作面严格对齐 **`Y = 0.0`**。
   - **P0 路演桌板档**：厚 **`0.07m`**（`Y ∈ [-0.07m, 0.00m]`，与 `desk_world.gd` 零拉伸对齐）。
   - **V1.0 完整带腿整桌档**：总高 **`0.80m`**（`Y ∈ [-0.80m, 0.00m]`，室内地板基准 `Y = -0.80m`）。
4. **`Y = 0.0` 落点规范**：
   - **`desk.glb`**：**顶面中心**严格对齐 `(0, 0.0, 0)`（包围盒 `max_y = 0.0`）。
   - **其余 23 个 `.glb` 槽位**：**包围盒脚底中心**严格贴紧 `(0, 0.0, 0)`（包围盒 `min_y = 0.0`）。

---

## 二、PBR 粗糙度分层、物理倒角与色温规范

所有 24 个 `.glb` 资产由 Blender 4.5 管线构建，必须满足以下独立游戏级视觉工艺红线：

1. **物理倒角与平滑法线**：
   - 硬边结构必须施加真实物理倒角：**`Bevel 2–5mm, segments >= 2`**，配合平滑着色法线（`shade_smooth` / Auto Smooth），消除生硬折边与暗紫脏影。
2. **5 级 PBR 粗糙度分层（Roughness Tiers）**：
   - **纸张（Paper）**：`roughness = 0.90`（暖棉纸、信笺、牛皮纸盒、外卖袋）
   - **木材（Wood）**：`roughness = 0.50`（胡桃木桌面、句轨、活字木牌、书架、窗框）
   - **黄铜（Brass）**：`roughness = 0.28`（句轨包边、邮戳铜环、台灯关节、闹钟金属件，`metallic >= 0.85`）
   - **陶瓷（Ceramic）**：`roughness = 0.25`（粗瓷面碗、温热马克杯、橘白瓷猫、花盆釉面）
   - **玻璃（Glass）**：`roughness = 0.08`（雨夜窗玻璃、雕花镜片、闹钟表蒙）
3. **色温与高饱和红色管控**：
   - 基础环境色采用胡桃木（`#4E3828`）、暖棉纸（`#F7F1E5`）、静雨蓝灰（`#101E2E`）、琥珀台灯（`#FFB978`）、蜜橘黄昏（`#FFBA7A`）与晨光青金（`#9FB4BA`）。
   - 高饱和红色**仅限**红光标（`#DC4233`）、大回车键（`#E8614B`）与朱砂印泥（`#B33727`），其余静物严禁抢夺视觉焦点。

---

## 三、全部 24 个标准化 `.glb` 槽位总表

全场景四象限（`QUAD_DESK` / `QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`）同屏渲染预算控制在 **≤ 65,000 Tris**、Draw Call **≤ 95**。

### 3.1 `A_HERO` 组：核心解谜与桌面交互主件（7 个槽位）

| # | 槽位文件名 | 所属象限 | 标准尺寸 `宽W × 深D × 高H` (m) | `Y=0` 基准 | 必含多态/结构子节点 | LOD0 / LOD1 (Tris) | 贴图上限 & 碰撞体 |
| :-: | :--- | :--- | :--- | :---: | :--- | :---: | :--- |
| 1 | `desk.glb` | `QUAD_DESK` | `4.10 × 2.08 × 0.07`（P0 桌板）<br>`4.10 × 2.08 × 0.80`（V1.0 整桌） | 顶面 `Y=0` | — | `2400 / 900` | `1024px` · `BoxShape3D` |
| 2 | `cursor_red.glb` | `QUAD_DESK` | `0.048 × 0.036 × 0.16` | 底部 `Y=0` | `State_Halo1`, `State_Halo2` | `1200 / 450` | `256px` · `CapsuleShape3D` |
| 3 | `enter_key.glb` | `QUAD_DESK` | `0.24 × 0.22 × 0.105` | 底部 `Y=0` | `Base`, `Cap` | `1800 / 700` | `512px` · `BoxShape3D` |
| 4 | `sentence_rail.glb` | `QUAD_DESK` | `1.36 × 0.16 × 0.05` | 底部 `Y=0` | — | `1600 / 600` | `512px` · `BoxShape3D` |
| 5 | `type_block.glb` | `QUAD_DESK` | `0.20 × 0.05 × 0.095` | 底部 `Y=0` | `Mesh_TextPlate` | `900 / 350` | `512px` · `BoxShape3D` |
| 6 | `printer.glb` | `QUAD_DESK` | `0.26 × 0.19 × 0.15` | 底部 `Y=0` | `Socket_Paper` | `2200 / 850` | `512px` · `BoxShape3D` |
| 7 | `stamp.glb` | `QUAD_DESK` | `0.11 × 0.11 × 0.16` | 底部 `Y=0` | — | `1400 / 500` | `512px` · `CylinderShape3D` |

### 3.2 `B_KEEPSAKE` 组：跨周叙事纪念物与生活静物（9 个槽位）

| # | 槽位文件名 | 主象限（及复用象限） | 标准尺寸 `宽W × 深D × 高H` (m) | `Y=0` 基准 | 必含多态/结构子节点 | LOD0 / LOD1 (Tris) | 贴图上限 & 碰撞体 |
| :-: | :--- | :--- | :--- | :---: | :--- | :---: | :--- |
| 8 | `noodle_bowl.glb` | `QUAD_DESK`<br>(`QUAD_KITCHEN_CORNER`) | `0.18 × 0.18 × 0.10` | 底部 `Y=0` | `State_cold`, `State_hot_eggs`, `State_clean_water`, `State_twin_bowls` | `3200 / 1200` | `512px` · `CylinderShape3D` |
| 9 | `cat_figurine.glb` | `QUAD_SHELF`<br>(`QUAD_DESK`) | `0.15 × 0.15 × 0.15` | 底部 `Y=0` | — | `2400 / 900` | `512px` · `ConvexPolygonShape3D` |
| 10 | `strawberry_box.glb` | `QUAD_KITCHEN_CORNER`<br>(`QUAD_DESK`) | `0.18 × 0.14 × 0.08` | 底部 `Y=0` | — | `2800 / 1000` | `512px` · `BoxShape3D` |
| 11 | `paper_note.glb` | `QUAD_DESK`<br>(全四象限复用) | `0.17 × 0.12 × 0.012` | 底部 `Y=0` | `State_folded`, `State_unfolded`, `Mesh_NoteText` | `600 / 200` | `512px` · `BoxShape3D` |
| 12 | `mug_warm.glb` | `QUAD_DESK`<br>(`QUAD_KITCHEN_CORNER`) | `0.24 × 0.18 × 0.12` | 底部 `Y=0` | — | `3400 / 1300` | `512px` · `CylinderShape3D` |
| 13 | `soul_journal.glb` | `QUAD_DESK`<br>(`QUAD_SHELF`) | `0.28 × 0.22 × 0.04` | 底部 `Y=0` | — | `2000 / 750` | `1024px` · `BoxShape3D` |
| 14 | `phone_facedown.glb` | `QUAD_DESK` | `0.08 × 0.16 × 0.012` | 底部 `Y=0` | `Mesh_EdgeGlow` | `800 / 300` | `256px` · `BoxShape3D` |
| 15 | `alarm_clock.glb` | `QUAD_WINDOW`<br>(`QUAD_SHELF`) | `0.13 × 0.08 × 0.14` | 底部 `Y=0` | — | `2600 / 1000` | `512px` · `CylinderShape3D` |
| 16 | `takeout_bag.glb` | `QUAD_KITCHEN_CORNER` | `0.22 × 0.16 × 0.24` | 底部 `Y=0` | `Mesh_ReceiptTag` | `1500 / 600` | `512px` · `BoxShape3D` |

### 3.3 `C_ENVIRONMENT` 组：四象限室内家具与环境陈设（8 个槽位）

| # | 槽位文件名 | 主象限（及复用象限） | 标准尺寸 `宽W × 深D × 高H` (m) | `Y=0` 基准 | 必含多态/结构子节点 | LOD0 / LOD1 (Tris) | 贴图上限 & 碰撞体 |
| :-: | :--- | :--- | :--- | :---: | :--- | :---: | :--- |
| 17 | `lamp.glb` | `QUAD_DESK` | `0.24 × 0.36 × 0.56` | 底部 `Y=0` | `Socket_Bulb` | `3800 / 1400` | `1024px` · `ConvexPolygonShape3D` |
| 18 | `potted_plant.glb` | `QUAD_WINDOW` | `0.26 × 0.26 × 0.34` | 底部 `Y=0` | `State_Sprout_New` | `4200 / 1600` | `512px` · `CylinderShape3D` |
| 19 | `book_stack.glb` | `QUAD_SHELF`<br>(`QUAD_DESK`) | `0.42 × 0.26 × 0.22` | 底部 `Y=0` | — | `2800 / 1000` | `1024px` · `BoxShape3D` |
| 20 | `ornate_mirror.glb` | `QUAD_WINDOW`<br>(`QUAD_SHELF`) | `0.34 × 0.14 × 0.48` | 底部 `Y=0` | `Mesh_MirrorGlass` | `3200 / 1200` | `1024px` · `BoxShape3D` |
| 21 | `cardboard_box.glb` | `QUAD_SHELF` | `0.46 × 0.36 × 0.32` | 底部 `Y=0` | — | `1400 / 550` | `512px` · `BoxShape3D` |
| 22 | `mini_fridge.glb` | `QUAD_KITCHEN_CORNER` | `0.54 × 0.52 × 0.88` | 底部 `Y=0` | `Socket_Magnet_0`, `Socket_Magnet_1`, `Socket_Magnet_2` | `2600 / 1000` | `1024px` · `BoxShape3D` |
| 23 | `keepsake_shelf.glb` | `QUAD_SHELF` | `0.78 × 0.28 × 1.12` | 底部 `Y=0` | — | `2200 / 850` | `1024px` · `BoxShape3D` |
| 24 | `window_frame.glb` | `QUAD_WINDOW` | `1.80 × 0.22 × 1.38` | 底部 `Y=0` | — | `1800 / 700` | `1024px` · `BoxShape3D` |

---

## 四、`State_*` 多态分支与 `data/props_catalog.json` 映射规范

跨幕与跨周目演化的物件采用**单 `.glb` 内置多态分支节点（`State_*`）+ 运行时显隐/材质覆写**机制，并与 `SoulLedger` 的 **5 步 Commit-Before-Publish 物理零残留硬删**双向联动（删除对应手账记录时立即回滚至 `neutral_idle` 对应的初始节点）：

| 槽位 ID | `State_*` 多态节点名 | 关联 `props_catalog.json` 逻辑道具与状态映射 | 视觉与工艺说明 |
| :--- | :--- | :--- | :--- |
| **`cursor_red`** | 无光环 / `State_Halo1` / `State_Halo2` | 红光标五阶演化：`Lv.1`（`[]`）→ `Lv.2/Lv.3`（`["State_Halo1"]`）→ `Lv.4/Lv.5`（`["State_Halo1", "State_Halo2"]`） | 无名红光标随解锁动词套上双层黄铜微光环，严禁附加数值经验条 |
| **`noodle_bowl`** | `State_cold`<br>`State_hot_eggs`<br>`State_clean_water`<br>`State_twin_bowls` | `prop_noodle_bowl` / `prop_soup_bowl` / `prop_chopsticks`：<br>• `neutral_idle` / `cold_oily` / `sealed_wrapper` → `State_cold`<br>• `warm_double_egg` / `half_soup_warm` / `opened_beside_bowl` → `State_hot_eggs`<br>• `rinsed_clean` / `rinsed_water_mark` → `State_clean_water`<br>• `paired_empty_bowl` → `State_twin_bowls` | 覆盖凉面未动、双荷包蛋热面（程序叠加缓升蒸汽）、洗净水痕碗、双人并置瓷碗 4 种叙事态 |
| **`paper_note`** | `State_folded`<br>`State_unfolded` | `prop_sticky_note` / `prop_wax_letter` / `prop_transit_card` / `prop_medical_slip`：<br>• `neutral_idle` / `unwritten` / `amber_sealed` / `pocketed` / `blank_corner` → `State_folded`<br>• `inked_curled` / `taped_border` / `unfolded` / `resting_on_shelf` / `penciled_friend_name` → `State_unfolded` | 折叠态高粗糙度棉纸（`0.90`）；展开态露出 `Mesh_NoteText` 平面 UV `[0,1]×[0,1]` 供动态笔迹与回声投射 |
| **`potted_plant`** | 基础盆土 / `State_Sprout_New` | `prop_potted_sprout`：<br>• `neutral_idle` / `dormant_soil` → 隐藏 `State_Sprout_New`<br>• `single_leaf` / `morning_dew_twin_leaf` → 激活 `State_Sprout_New` | 严格绑定绝对日历（`calendar_day`）与照料事实，彻底与 `daylight` 光照评分解耦 |

### 功能挂点与动态表面子节点约定
- **`enter_key.glb`**：拆分为 `Base`（键座外壳）与 `Cap`（可按压下沉键帽）两个子节点，供终幕落笔砸键动画驱动。
- **`type_block.glb` / `paper_note.glb`**：分别包含正面朝 `+Z` 的平整 `Mesh_TextPlate` / `Mesh_NoteText`，UV 铺满 `[0,1]×[0,1]` 无拉伸。
- **`printer.glb` / `lamp.glb` / `mini_fridge.glb`**：分别保留 `Socket_Paper`（热敏回执出纸口）、`Socket_Bulb`（暖光光源锚点）、`Socket_Magnet_0..2`（冰箱贴与菜谱便签挂点）。
- **`phone_facedown.glb` / `takeout_bag.glb` / `ornate_mirror.glb`**：分别保留 `Mesh_EdgeGlow`（静音边缘微光导光条）、`Mesh_ReceiptTag`（外卖热敏纸签）、`Mesh_MirrorGlass`（支持 `mirror_fog.gdshader` 雾面擦拭的镜片平面）。

---

## 五、本地自动化验收指令

每次新增或更新 `.glb` 模型后，在仓库根目录执行以下命令校验全部 24 个槽位的 glTF 二进制头、世界空间包围盒、`Y = 0.0` 落点偏差与必需 `State_*` / `Socket_*` / `Mesh_*` 节点：

```sh
python3 unruly_words/tools/blender/verify_24_glbs.py
python3 unruly_words/tools/validate_v8_data.py
```
