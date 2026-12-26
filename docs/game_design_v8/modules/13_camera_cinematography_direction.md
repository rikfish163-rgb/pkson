<!-- module_id: M13 | pillar: 美术与镜头 | priority: P0 核心骨架 | status: ISSUES | tags: 镜头运镜, 电影转场, 终幕分镜, 防眩晕无障碍, 匹配剪辑 -->

# M13 · 镜头调度、匹配剪辑与电影化终幕分镜设计规格书（Camera & Cinematography Director）

> **模块编号**：`M13` ｜ **所属支柱**：美术与镜头 ｜ **适配工程**：`unruly_words`（Godot 4.8 `GL Compatibility`）
> **基线依据**：`docs/game_design_v8/00_CHARTER_AND_CONTEXT.md`、`unruly_words/scripts/desk_world.gd`、`unruly_words/scripts/still_life.gd`、`unruly_words/scripts/letter.gd`、`docs/research/blueprints/06_out_of_drafts_v61_unified_script.md`

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升

当前 `unruly_words/scripts/desk_world.gd` 仅有 4 个静态预设机位（`TITLE`、`LETTER`、`EDITOR`、`END`），相机控制存在四项原型级局限：
1. **空间视角单一**：无法覆盖房间四象限（`QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF`），缺乏“抬头看雨窗、转身看冰箱角、展开手账抽屉”的呼吸感与空间探索动线。
2. **手感帧率耦合且缺少护栏**：`_process(delta)`（`desk_world.gd:266-278`）使用 `delta * 4.8` 线性插值，`_parallax` 未经低通滤波直接叠加，`_shake_power` 使用每帧白噪声 `randf_range`；无移动端陀螺仪分支（`main.gd:967` 对 `touch_input` 直接跳过视差），无景深（DOF），也无防眩晕开关。
3. **转场依赖硬切或瞬态淡变**：跨关卡/跨天切换仅重设灯光与镜头，缺少电影级“零黑屏匹配剪辑（Match-Cut）”。
4. **终幕无镜头叙事**：`Phase.END`（`main.gd:684-688`）仅切到 `END` 机位并弹出静态回执 UI，未实现基于真实账本的 22 秒 5 拍《同一张桌子，三个晚上》终幕演出。

**v8.0 M13 核心跃升对比**：

| 维度 | v7.4 原型现状（已读代码实证） | v8.0 M13 商业级目标规格 |
| :--- | :--- | :--- |
| **机位状态机** | 4 套预设（`TITLE/LETTER/EDITOR/END`），无状态锁 | **8 套机位状态机**覆盖房间 `QUAD_*` 四象限，含交互锁、优先级仲裁与自适应纵横比补偿 |
| **微视差与阻尼** | `lerpf(delta * 4.8)`，无输入平滑，触屏跳过 | **帧率无关临界阻尼/指数衰减** + PC 鼠标 / 移动陀螺仪双模 + `reduce_motion` 独立开关 |
| **微震屏反馈** | `randf_range` 均匀抖动，单一标量 `_shake_power` | **Trauma² + 定向脉冲 + 微滚转**，映射 6 大 `VERB_*` 与实体盖章/砸键 |
| **景深与 FOV** | 固定 `fov = 38~40`，无 DOF | `CameraAttributesPractical` 虚实焦点切换（PC 启用 / 移动降级）+ 独立位置/LookAt/FOV 曲线 |
| **跨周转场** | 灯光渐变 + 直接重摆物件 | **零黑屏 Match-Cut**（碗沿 / 纸边 / 灯影三类实体切割，单快照 2D 叠切规避双 Viewport） |
| **终幕演出** | `END` 机位直接弹回执单 | **22.0s 5 拍动态分镜**，逐拍读取 `user://soul_state.json`，绝不回放未发生操作，双轨时长完全平权 |

---

## 2. 屏幕比例兼容策略与基准冲突裁决（必读工程口径）

经比对仓库现状与 `06` 蓝图，存在一处显式口径冲突（见风险栏）：
- `unruly_words/project.godot:26-30` 为 `1280×720` 横屏、`window/handheld/orientation=0`；`desk_world.gd:9-14` 的书桌（宽 `4.10m`）与窗景（宽 `4.20m`）亦按 `16:9` 标定。
- `06_out_of_drafts_v61_unified_script.md:88,156,165` 历史草案曾假设 `720×1280` 竖屏（`orientation=1`），已由 R-01 正式废除并全端统一为 `1280×720` 横屏主视角（实际仅存在于根目录 `project.godot:26`）。

**M13 统一镜头裁决（一套 3D CameraRig 兼容横竖双屏）**：
1. **桌面主底座保持 `16:9` 构图基准（`KEEP_HEIGHT`）**，所有机位的核心交互安全区锁定在桌面中心 `[-0.86, +0.86] × [-0.52, +0.52]` 内。
2. **动态纵横比 FOV 补偿公式**（用于 16:9 / 21:9 超宽屏及移动端横屏 `aspect="expand"` 自适应缩放）：
   ```text
aspect = W / H
fov_eff = 2 * atan(tan(fov_base / 2) * clamp(1.7778 / aspect, 0.88, 1.18))
```
   当窗口宽高比偏窄（如分屏小窗）时，自动启用 `Camera3D.KEEP_WIDTH` 并叠加 Z/Y 轨道外推偏移（`offset_back = +0.42m, offset_up = +0.36m`），保证桌面字块、红光标与物理回车键在竖屏下不被左右裁切；在 PC 横屏（`aspect >= 1.33`）时回归 `fov_base` 精准微距构图。

---

## 3. 覆盖房间四象限的 8 套机位状态机

### 3.1 机位参数总表（对齐 `desk_world.gd` 世界坐标系：桌面 `Y = 0`，窗面 `Z = -0.924`）

| 机位枚举 ID | 绑定象限 (`QUAD_*`) | 相机位置 `pos (m)` | 注视目标 `target (m)` | 基准 `fov` | 景深焦点 `dof_dist / blur` | 视差倍率 | 核心叙事与交互用途 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `CAM_TITLE_WIDE` | `GLOBAL` | `(0.15, 0.95, 1.93)` | `(0.00, 0.21, 0.00)` | `40.0°` | `2.10m / 0.06` | `1.0×` | 标题远景位：收全屋雨夜灯影、书桌「字不听话」木牌与回车键轮廓 |
| `CAM_DESK_EDIT` | `QUAD_DESK` | `(0.00, 1.78, 1.48)` | `(0.00, 0.02, 0.04)` | `40.0°` | `2.28m / 0.02` | `0.65×` | 书桌俯拍编辑位：6 大 `VERB_*` 物理字块解谜与手机/信纸主操作区 |
| `CAM_NOTE_FOLD_CLOSEUP` | `QUAD_DESK` | `(0.00, 1.18, 0.96)` | `(0.00, 0.02, 0.02)` | `34.0°` | `1.48m / 0.14` | `0.35×` | 便签折叠特写位：三笔短笺、划删笔迹回放、反扣手机与纸边折痕特写 |
| `CAM_WINDOW_GAZE` | `QUAD_WINDOW` | `(-0.42, 0.64, 0.68)` | `(-0.35, 0.56, -0.92)` | `42.0°` | `1.62m / 0.10` | `1.15×` | 雨窗凝望位：查看 `rain_window` 雨滴/雾气、天色四相变化与桌边长出新芽的盆栽 |
| `CAM_KITCHEN_CORNER` | `QUAD_KITCHEN_CORNER` | `(-0.72, 0.78, 1.10)` | `(-1.28, 0.14, 0.16)` | `35.0°` | `1.26m / 0.11` | `0.75×` | 冰箱/餐食角位：对应左翼热面碗、保温袋、马克杯与冰箱磁贴便签（`N0/N3/N4_PRE` 核心取证） |
| `CAM_SHELF_DISPLAY` | `QUAD_SHELF` | `(0.76, 0.72, 0.74)` | `(0.58, 0.18, -0.66)` | `36.0°` | `1.44m / 0.12` | `0.85×` | 纪念物陈列架位：右后书堆、拍立得相框、打印机与 6 槽 `SOUVENIR_SLOTS` 实物回望 |
| `CAM_JOURNAL_SPREAD` | `QUAD_SHELF` | `(0.28, 1.08, 0.88)` | `(0.16, 0.03, 0.12)` | `33.0°` | `1.34m / 0.15` | `0.25×` | 手账摊开位：左/上拨开 `user://soul.md` 实体手账本，支持单条物理硬删与回执查阅 |
| `CAM_FINALE_PULLBACK` | `GLOBAL` | `(0.00, 0.92, 2.38)` | `(0.00, 0.34, -0.18)` | `38.0°` | `2.65m / 0.08` | `0.30×` | 终幕拉远背影位：全场唯一大拉远，显露坐定背影、清晨窗光与安稳桌面，衔接 `N5_LINGER` |

### 3.2 状态机流转与交互锁仲裁

```mermaid
stateDiagram-v2
    [*] --> CAM_TITLE_WIDE
    CAM_TITLE_WIDE --> CAM_NOTE_FOLD_CLOSEUP: 进入序幕三笔短笺 / N0
    CAM_TITLE_WIDE --> CAM_DESK_EDIT: 直接进入关卡试玩 (P0)

    CAM_NOTE_FOLD_CLOSEUP --> CAM_DESK_EDIT: 完成短笺 / 切入字块编辑
    CAM_DESK_EDIT --> CAM_NOTE_FOLD_CLOSEUP: 触发 N0 折叠 / 蓄意长按 VERB_IMPRINT

    state "四象限自由巡检 (需解锁无手势占用)" as Explore {
        CAM_DESK_EDIT --> CAM_WINDOW_GAZE: 点击左后窗台 / 长按喘息
        CAM_DESK_EDIT --> CAM_KITCHEN_CORNER: 点击左前碗沿 / 冰箱磁贴
        CAM_DESK_EDIT --> CAM_SHELF_DISPLAY: 点击右后纪念物 / 书堆
        CAM_WINDOW_GAZE --> CAM_DESK_EDIT: ESC / 点击桌面返回
        CAM_KITCHEN_CORNER --> CAM_DESK_EDIT: ESC / 点击桌面返回
        CAM_SHELF_DISPLAY --> CAM_DESK_EDIT: ESC / 点击桌面返回
    }

    CAM_DESK_EDIT --> CAM_JOURNAL_SPREAD: 左下角拉签上/左拨 (打开 soul.md)
    CAM_SHELF_DISPLAY --> CAM_JOURNAL_SPREAD: 点击手账抽屉
    CAM_JOURNAL_SPREAD --> CAM_DESK_EDIT: 合上手账返回当前关卡

    CAM_NOTE_FOLD_CLOSEUP --> CAM_FINALE_PULLBACK: ACT3 末次反扣直入 Beat 5
    CAM_DESK_EDIT --> CAM_FINALE_PULLBACK: P0 六关通关进入回执
    CAM_FINALE_PULLBACK --> CAM_SHELF_DISPLAY: N5_LINGER 自由驻足点选旧物
    CAM_FINALE_PULLBACK --> CAM_KITCHEN_CORNER: N5_LINGER 自由驻足点选餐具/便签
```

**优先级与锁定仲裁规则（防止镜头与手势抢权）**：
- `LOCK_GESTURE`（最高阻塞）：玩家正在执行 `VERB_*` 拖拽（`dragging == true`）或 `letter.busy == true` 时，禁止任何象限切换；鼠标射线投影（`_ray_to_desk`）锁死使用触发拖拽当帧的基准 `Camera3D` 矩阵，防止相机微移造成字块漂移脱手。
- `LOCK_CUTSCENE`（Match-Cut 跨周剪辑 / Beat 1–5 终幕期间）：屏蔽视差与手动切换，仅保留 `CAM_FINALE_PULLBACK` 呼吸微动。
- `IDLE_BREATH`（静默喘息 3s 长按）：玩家长按温热物件（杯壁/碗沿/方向盘）3 秒时，相机从当前机位平滑推近 `fov - 3.5°` 至 `CAM_KITCHEN_CORNER` 或 `CAM_WINDOW_GAZE`，释放后 `1.2s` 缓回 `CAM_DESK_EDIT`。

---

## 4. 物理手感反馈：微视差、微震屏、DOF/FOV 曲线与防眩晕

### 4.1 帧率无关微视差阻尼（鼠标准直 + 移动端重力感应）

废除 `desk_world.gd:267-268` 的直接乘积与 `delta * 4.8` 线性插值，改为两级指数平滑滤波：
1. **输入层采样**：
   - **桌面端（PC）**：归一化指针坐标 `raw = (mouse_pos / viewport_size) * 2.0 - Vector2.ONE`，应用边缘死区平滑（`smoothstep` 抑制贴边突跳）。
   - **移动端（Android / 触屏）**：读取 `Input.get_gravity()`（若硬件不支持则回退 `get_accelerometer()`），在进入关卡或点选校准时记录基准重力向量 `g_ref`；计算相对倾角偏差 `delta_tilt = Vector2(g.x - g_ref.x, g.y - g_ref.y) / 3.5`，施加 `0.06` 死区防止手持微颤。
2. **双阶段阻尼计算**：`alpha_in = 1 - exp(-9.5 * dt)`，`parallax_cur = lerp(parallax_cur, raw_clamped, alpha_in)`；相机位置叠加局部右/上向量偏移：`pos_off = right * (parallax_cur.x * 0.022 * mult) + up * (-parallax_cur.y * 0.015 * mult)`，配合 `0.004 rad` 极轻微欧拉角偏向注视点，制造“俯身看桌面”的立体空气感而非镜头晃动。

### 4.2 关键动作微震屏矩阵（Trauma² 模型）

以 `trauma ∈ [0.0, 1.0]` 替代线性 `_shake_power`，实际偏移振幅按 `amp = trauma^2` 缩放，衰减率 `trauma = max(0.0, trauma - decay_rate * dt)`，支持定向矢量踢动（Directional Kick）与 0.5° 内极微 Z 轴滚转：

| 触发事件 / 物理动词 | `trauma` 增量 | 定向矢量 / 特性 | 频率 / 衰减 | 听觉与光影联动 |
| :--- | :--- | :--- | :--- | :--- |
| `VERB_STRIKE`（划删斩断 / 重建边界） | `+0.18` | 沿划动方向横向切踢 `(dx, 0, 0)` | `decay = 3.2/s` | `scratch.ogg` + 纸面微弹 |
| `VERB_REORDER`（越过铁钉碰撞） | `+0.24` | 碰撞法线反向短脉冲 | `decay = 4.0/s` | `crack.ogg` / `click.ogg` |
| `VERB_WEDGE`（句号撑开字缝卡入） | `+0.22` | 垂直向下轻落 `(0, -1, 0)` | `decay = 3.5/s` | `unlock.ogg` |
| `VERB_MARQUEE`（框选切断磁力连接） | `+0.28` | 高频短促双脉冲 | `decay = 4.2/s` | `foley_bolt_clang.ogg` + 断开闪光 |
| `VERB_CORRAL`（围捕「爱」锚定入槽） | `+0.20` | 柔和汇聚收束震动 | `decay = 3.0/s` | `page_flip.ogg` |
| `VERB_IMPRINT` + `enter_key` 砸键 / `stamp` 盖章 | `+0.52` | 强垂直下沉 `(0, -1.0, 0.2)` + `roll 0.45°` | `decay = 2.6/s` | `key_slam.ogg` + 台灯短暂 `+0.35` 过曝回落 |
| 反扣手机熄屏（`phone_flipped`） | `+0.26` | 钝重低频闷震 `(0, -0.8, 0)` | `decay = 4.5/s` | `thud.ogg` + 冷蓝屏光瞬间归零 |

### 4.3 景深（DOF）与 FOV 过渡曲线

- **位置 / 注视点 / FOV 曲线分离**：机位切换不使用统一线性 `k`，改为 `TRANS_QUINT`（`Ease Out`）推进位置（`0.65s–1.10s`）、`TRANS_CUBIC`（`Ease In-Out`）平滑 `look_at` 目标防止“先转头再移动”的机械感、FOV 滞后 `0.08s` 收尾制造呼吸余韵。
- **景深分层与端侧适配**：
  - **桌面端（Desktop）**：通过 `CameraAttributesPractical` 启用远景虚化（`dof_blur_far_enabled = true`, `dof_blur_amount` 依上表 `0.02~0.15` 插值；`dof_blur_near_enabled = false` 避免前景红光标边缘糊化）。
  - **移动端（`OS.has_feature("mobile")` / `gl_compatibility` 低配档）**：默认关闭全屏后处理 DOF（避免中低端手机带宽瓶颈），仅保留 FOV 推拉与台灯聚光边缘软阴影聚焦视觉重心。

### 4.4 防眩晕与无障碍开关规范（对接无障碍与设置系统 `M18 / M20`）

| 设置项键名 | 默认值 | 开启防眩晕 (`reduce_motion = true`) 后行为 |
| :--- | :--- | :--- |
| `camera_reduce_motion` | `false`（系统检测到 OS 减弱动态时自动建议开启） | 视差幅度置 `0.0`；震屏振幅上限硬锁至 `15%` 纯垂直脉冲（禁用滚转）；机位切换改为 `0.28s` 极短平缓淡切 + 直接到位 |
| `camera_parallax_scale` | `1.0`（范围 `0.0–1.0`） | 独立调节 PC 鼠标 / 移动陀螺仪视差强弱 |
| `camera_shake_scale` | `1.0`（范围 `0.0–1.0`） | 独立缩放震屏强度，设为 `0.0` 时保留音效与桌面物件微弹替代视觉震动 |
| `camera_dof_enabled` | 桌面 `true` / 移动 `false` | 手动关闭可清除背景虚化，提升长辈模式（1.35 倍字号）阅读锐度 |

---

## 5. 零黑屏匹配剪辑（Match-Cut）跨周转场规范

**核心美学铁律**：全游戏跨周/跨节点（`N0 → N1/N2 → N3 → N4_PRE → ACT1 → ACT2 → ACT3`）**严禁使用淡入淡出黑屏（`fade_to_black = PROHIBITED`）**。时间流逝通过**实体几何边缘扫掠 + 运动峰值 1 帧硬切 + 光影五相（`night / lamp / overcast / dusk / morning`）无缝衔接**完成。

### 5.1 三类标准物理切割锚点（Match-Cut Anchors）

| 锚点类型 | 触发场景示例 | 运动驱动源与几何对齐 | 切割时序与音效配合 |
| :--- | :--- | :--- | :--- |
| **`ANCHOR_BOWL_RIM`（碗沿弧线切）** | `N0` 热面后切入 `N1`；`C` 线吃面切至次日 | 相机或前景碗沿沿屏幕 Y 轴上推至占满视口下 1/3 弧线，与下一天同一屏幕坐标的冷杯沿/保温袋拉链弧线重合 | 总长 `0.68s`：前 `0.32s` 推近，运动速度峰值处 **1 帧硬切**，后 `0.36s` 降落定格；配 `ceramic_tap.ogg` |
| **`ANCHOR_PAPER_EDGE`（纸边 / 手机边扫掠切）** | 翻折便签、反扣手机熄屏进入下一晚（`N3 → N4_PRE`、`ACT1 → ACT2`） | 手指掀动便签页边或反扣手机边缘，利用 `wipe_matchcut_2d` 着色器沿纸边倾斜角（`-6° ~ +8°`）线性扫过全屏 | 总长 `0.55s`：纸边横扫覆盖率 `50%` 瞬间切换底层实景与 `set_light_phase()`；配 `paper_rustle.ogg` 或 `thud.ogg` |
| **`ANCHOR_LAMP_SHADOW_SWEEP`（灯影扫掠切）** | 昼夜跨度大（如 `N4_PRE` 周四夜 → `ACT 1` 周五夜，或 `ACT 2` → `ACT 3`） | 台灯（`lamp_spot`）角度旋转使灯罩黑影斜掠过桌面，遮蔽旧字块后亮起新一天光温（如 `night → lamp → overcast → dusk → morning`） | 总长 `0.85s`：暗影遮蔽纸面瞬间完成场景物件热替换，零全屏纯黑（保留窗外微光与边缘轮廓） |

### 5.2 性能优化红线（严格落实 `06` 蓝图约束）

- **单静态快照 `wipe_matchcut_2d` 管线（严禁双实时 `SubViewport`）**：
  1. 转场发起帧（`t = 0`）：调用 `get_viewport().get_texture().get_image()` 生成唯一一张静态 `ImageTexture`（分辨率随视口，移动端可降采样至 `0.75×`）挂载至全屏顶层 `ColorRect`（`wipe_matchcut_2d.gdshader`）。
  2. `t = 0.02s`（快照抓取完成下一帧）：后台静默销毁旧关卡节点、装配下一天物件与灯相，此时玩家看到的是冻结并开始沿纸边/碗沿滑动的旧画面快照，底部的真实 3D 世界已就绪。
  3. 剪辑遮罩扫出新画面后，`t = 0.60s` 立即 `queue_free()` 临时快照纹理释放显存，全程仅占用**单张静态纹理内存**，零双相机并发渲染开销。

---

## 6. 终幕 22 秒 5 拍《同一张桌子，三个晚上》完整逐秒分镜表

### 6.1 触发与绝对真实铁律

1. **零二次表态直入**：`ACT 3` 完成最后一次划删与反扣/落笔后，下屏输入层（草稿框/阻尼滑轨/按钮）在 `0.35s` 内向下平滑退场，进入全屏锁定演出。
2. **绝不回放未发生的操作**：分镜装配器 `FinaleDirector` 只读 `user://soul_state.json`（`schema_version: 3`）。任何未写入 `n0_snapshot`、`actions_done`、`withdrawn_drafts`、`observed_kindness` 的笔迹、道具或对话**严禁补拍或伪造**。
3. **双轨时长绝对平权**：无论玩家在 `ACT 3` 选择“发送消息”、“贴上便签”还是“留作折痕未发草稿”（`withdrawn_drafts`），Beat 1–5 均拥有完全一致的 **22.0 秒** 总时长、同等柔和光影与同等镜头礼遇，零道德暗示。

### 6.2 逐秒分镜执行表（`00.0s – 22.0s`）

| 拍次 | 时间轴 | 机位与运动 | 画面主体与账本绑定逻辑（严格读取 `user://soul_state.json`） | 剪辑锚点与声景设计 |
| :--- | :--- | :--- | :--- | :--- |
| **Beat 1**<br>第一晚的真实切入 | `00.0s – 04.2s`<br>(`4.2s`) | `CAM_NOTE_FOLD_CLOSEUP`<br>微距推近 `fov 34°→31°`<br>灯光：`night` | **三态互斥分支（只读 `n0_snapshot`，绝不在木桌浮现文字）**：<br>• 若 `n0_snapshot.strike_spans.size() > 0`：特写回放第 1 晚手机屏/便签上的真实划删笔迹折痕；<br>• 若未划删且 `heated_noodle == true` 或 `opened_chopsticks == true`：镜头贴近热面碗旁被拆开的筷套纸边与暖气微光；<br>• 若直接反扣（`phone_flipped == true` 且无划删热面）：特写反扣在暗木桌上的手机背面微刮边与冷蓝灭屏余晕。 | `00.0s` 由 `ACT 3` 末次反扣经 `ANCHOR_PAPER_EDGE` 切入；声景仅保留冰箱压缩机停机后的室内寂静底噪 + `rain_night_loop` 低通微响。 |
| **Beat 2**<br>第一晚到第二周的物理承接 | `04.2s – 08.4s`<br>(`4.2s`) | `CAM_KITCHEN_CORNER` 侧移滑轨（向右轻移 `0.18m`）<br>灯光：`night → lamp` | **严格检查 `actions_done` 中的 `n3_meal_received` 与 `temporary_spaces`**：<br>• 若 `n3_meal_received == true`：碗沿后方出现洗净晾干的保温袋与一张真实小票角；<br>• 若未收饭（`withdrawn_drafts` 含 `N3` 或仅写 `temporary_spaces`）：餐食角仅摆放一只干净空碗与温水杯，桌面整洁留白，绝不凭空生成保温袋。 | `04.2s` 沿 **碗沿弧线（`ANCHOR_BOWL_RIM`）** 运动峰值 **1 帧硬切** 至 `CAM_KITCHEN_CORNER`；配 1 声极轻 `sfx_ceramic_tap.ogg`（`-10dB`）。 |
| **Beat 3**<br>生活切片与中段变化 | `08.4s – 13.0s`<br>(`4.6s`) | `CAM_SHELF_DISPLAY` 缓摇聚焦陈列槽位<br>灯光：`lamp → dusk` | **按 `life_pack (L1–L6)` × `route_resolution (A–G/M)` 动态取槽（仅放已发生 `actions_done`）**：<br>• 如 `L4_1` 且稳住未代劳：晾架倒扣奶瓶 + 翻开的分担便签；<br>• 如 `A` 线留出边界：手机侧边真实显示的橘猫糊图/公式截图实体小卡；<br>• 如 `F` 线执行 `mute_and_fold`（`closed_boundaries` 非空）：折起的深色旧本压在书堆底层，旁侧亮着窗帘新光与小陈便签角；<br>• 若无对应动作发生：仅展示该 `life_pack` 基础静物与桌角长出新叶的盆栽 `sprout`。 | `08.4s` 沿 **书堆/纸边（`ANCHOR_PAPER_EDGE`）** 1 帧硬切至右后陈列区；环境音平滑过渡至 `room_warm_loop`。 |
| **Beat 4**<br>第三层行动或安静折痕 | `13.0s – 17.2s`<br>(`4.2s`) | `CAM_NOTE_FOLD_CLOSEUP` 俯拍定格<br>灯光：`dusk → morning` 渐暖 | **读取 `ACT 3` 真实状态（发送 vs 折痕平权呈现）**：<br>• 若已发送/贴出（`actions_done` 含 `act3_sent`）：呈现冰箱/桌沿贴好的真实短句便签（如“二四六七点换我”或“水位线标图里了”）；<br>• 若未发送留存（`withdrawn_drafts` 含 `ACT3`）：呈现一张安静对折、露出红光标压印边的暖米纸折痕便签，晨光斜照其上；<br>• 同步展示 `observed_kindness` 中一条真实客观物件（如水杯/盆栽标签）。 | `13.0s` 由 **台灯与晨光交错影（`ANCHOR_LAMP_SHADOW_SWEEP`）** 切回桌面中央；无任何音乐高潮强煽，仅 `morning_breeze_loop` 渐入。 |
| **Beat 5**<br>全场唯一大拉远与余韵停顿 | `17.2s – 22.0s`<br>(`4.8s`) | `CAM_FINALE_PULLBACK`<br>平滑匀速拉远并略降机位至 `(0, 0.92, 2.38)`<br>灯光：`morning` 晨光洒满桌面 | **17.2s–19.8s**：镜头全场唯一一次大幅拉远，在视野近端下方留出**坐定主角的肩背剪影**（始终保持“隔一层”距离，不露正脸，不标年龄/性别特征），肩部伴随缓慢的 `0.28Hz` 呼吸微动，右手安稳放回温杯或筷子轻落桌垫。<br>**19.8s–20.8s**：隔壁隐约或窗外传来 **0.5 秒真实生活声响**（远处关门/楼梯脚步或雨后鸟鸣）。<br>**20.8s–22.0s**：全画面静止停顿半秒至一秒，主角安稳继续坐在桌边。**零旁白、零总结字幕、零评分弹窗**。 | `17.2s` 无硬切，直接连续推拉完成空间释放；`22.0s` 平滑解开输入锁进入 `N5_LINGER` 自由驻足，桌角浮现“发给某人 / 留给明早自己 / 合上手账”平权便签。 |

---

## 7. 上下游模块精确接口契约

### 7.1 上游输入契约（M13 消费谁）
- **状态账本（`M04` / `M05` / `user://soul_state.json` v3）**：
  - `current_node`（`N0..N5_LINGER`）决定默认机位与是否允许象限漫游。
  - `n0_snapshot`（`heated_noodle`, `opened_chopsticks`, `strike_spans`, `phone_flipped`）决定终幕 Beat 1 真实切入锚点。
  - `life_pack`（`L1..L6`）、`route_resolution`（`SINGLE|MIXED`, `A..G/M`）、`actions_done[]`、`withdrawn_drafts[]`、`closed_boundaries[]`、`temporary_spaces[]`、`observed_kindness[]` 决定 Beat 2–4 场景装配与 `QUAD_SHELF`/`QUAD_KITCHEN_CORNER` 实物可见性。
- **核心玩法输入（`M06`–`M08` 6 大 `VERB_*`）**：
  - 发出信号 `verb_gesture_started(verb_id)` / `verb_gesture_committed(verb_id, dir_vec)`，用于锁定镜头切换并触发对应 `trauma` 定向微震。
- **设置与无障碍（`M18 / M20`）**：
  - 实时监听 `SettingsChanged(camera_reduce_motion, camera_parallax_scale, camera_shake_scale, camera_dof_enabled)`。

### 7.2 下游输出契约（谁消费 M13）
- **音频与声景（`M15` / `M16`）**：
  - 镜头切换触发信号 `camera_transition_started(from_cam, to_cam, anchor_type)` 与 `quadrant_focused(quad_id)`，供声景系统切换空间混响与拟音偏移（如靠近 `QUAD_WINDOW` 时雨声高频增益 `+3dB`）。
- **灯光与美术槽位（`M11` / `M12` / `desk_world.gd`）**：
  - `MatchCutDirector` 在快照遮蔽 `50%` 帧调用 `desk_world.set_light_phase(phase, 0.0)` 与 `ModelSlots` 跨天物件刷新。
- **UI 与手账层（`M16` / `M09`）**：
  - 广播 `camera_safe_rect_updated(rect_2d)`，确保 `1280×720` 及 `21:9`/移动端横屏安全区下，底部编辑区及 `soul.md` 拉签不遮挡上屏焦点的关键 3D 物件。
  - 提供 `play_finale_22s(soul_state_dict)` 异步协程，播完 `22.0s` 后发出 `finale_completed`，将控制权移交 `N5_LINGER` 自由漫游与平权便签 UI。

---

## 8. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 能力项 | P0 赛前路演版（2026-12-27 12:00 封版） | V1.0 完整正式版（Full Indie Release） |
| :--- | :--- | :--- |
| **机位集合** | 启用 5 个核心机位：`CAM_TITLE_WIDE`、`CAM_DESK_EDIT`、`CAM_NOTE_FOLD_CLOSEUP`、`CAM_JOURNAL_SPREAD`、`CAM_FINALE_PULLBACK`（定格回执位） | **全量启用 8 机位**，解锁 `QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 完整四象限交互探索 |
| **阻尼 / 视差 / 震屏** | 全部迁移至帧率无关指数阻尼 + PC 鼠标视差 + 6 动词 `Trauma²` 微震 + `camera_reduce_motion` 开关（无障碍达标） | 补齐移动端重力感应/陀螺仪校准、长按 3 秒 `IDLE_BREATH` 推近呼吸镜头与桌面端 DOF 景深 |
| **转场剪辑** | 使用 `ANCHOR_PAPER_EDGE` 简洁版与平滑光影推拉衔接三笔短笺与 6 关代表关卡 | 完整实装 `ANCHOR_BOWL_RIM` / `ANCHOR_PAPER_EDGE` / `ANCHOR_LAMP_SHADOW_SWEEP` 零黑屏 Match-Cut 管线 |
| **终幕演出** | `CAM_FINALE_PULLBACK` 3 秒平缓拉远展示完整桌面纪念物 + 真实编辑《爱意回执单》+ 合上手账硬退出 | 完整实装 **22.0s 5 拍《同一张桌子，三个晚上》** 逐秒动态账本分镜 + `N5_LINGER` 自由驻足回望 |

---

## 9. 可验证的验收标准（区分实测现状与待实现目标）

1. **已实测现状（仓库基线核验）**：
   - `unruly_words/scripts/desk_world.gd:9-14` 确认当前仅存在 4 套相机预设；`266-282` 确认存在帧率依赖 `lerpf` 与白噪声 `randf_range` 震屏；`unruly_words/project.godot:26-30` 确认为 `1280×720`、`handheld/orientation=0`。
2. **P0 工程实测验收目标**：
   - 将 `CameraRig` 独立挂载并通过 `tests/rehearse.gd` 自动化脚本在 `30fps`（`Engine.max_fps=30`）与 `60fps` 分别录制同一机位切换轨迹，终态到达时间偏差 `< 5%`，且 `raycast` 拖拽期间相机坐标抖动 `= 0.000m`。
   - 开启 `camera_reduce_motion = true` 后，执行 6 大 `VERB_*` 与 `enter_key` 砸键，测得相机滚转角 `== 0.0°`、视差偏移 `== Vector3.ZERO`。
3. **V1.0 终幕与转场实测验收目标**：
   - 运行「同一路由，四种现实」（`L2 × M(D,F)`）4 组自动化回放用例，逐拍校验 Beat 1–4 实例化的 3D 节点列表与 `user://soul_state.json` 一致率 `100%`（未收饭用例中 `bag` 节点数严格为 `0`；未划删用例中 `phone_screen_real_strikethrough` 节点数严格为 `0`），且 `sent` 与 `withdrawn` 两种分支终幕回调耗时均为 `22.0s ± 0.1s`。
   - 在 Godot Profiler 中监控 `wipe_matchcut_2d` 跨周转场峰值：`SubViewport` 数量无新增、单次转场前后无 `ObjectDB` 纹理泄漏（退出时 `0 WARNING / 0 ERROR`）。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
