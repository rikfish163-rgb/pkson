<!-- module_id: M17 | pillar: 音频与交互 | priority: P0 核心骨架 | status: ISSUES | tags: 跨端操控, 手势状态机, 人体工学, 无障碍交互, Android适配 -->

# M17 · 跨端零冲突输入系统与手势人体工学规范（v8.0）

> **模块定位**：音频与交互支柱 / 核心输入与人体工学层（`M17`）  
> **对标标准**：*Unpacking* 的桌面拖拽阻尼与容错 × *Florence* 的单指微交互直觉 × 商业独立游戏全端无障碍可达性  
> **核心原则**：桌面端坚守**「纯鼠标零 WASD 原则」**；在此之上构建**统一事件路由 + 确定性手势仲裁状态机（GestureArbiterFSM）+ 全端物理人体工学增强 + 可选无障碍键盘/手柄完整映射**，彻底消除多动词共存冲突与 Android 系统边缘手势误触。

---

## 1. 现状诊断与 v7.4 → v8.0 核心跃升

通过对当前仓库基线（`unruly_words/scripts/main.gd`、`letter.gd`、`project.godot`、`export_presets.cfg`）的逐行审计，v7.4 原型存在 7 类阻断商业化升级的输入架构缺陷：

| 维度 | v7.4 原型实测现状（含代码证据） | v8.0 M17 商业级跃升目标 |
| :--- | :--- | :--- |
| **架构组织** | 输入逻辑散落于 `main.gd:865-1360` 与 `letter.gd:62-132` 两套孤立管线，靠 9+ 个重叠布尔/索引变量互斥。 | 拆分为独立 `InputRouter` + `GestureArbiterFSM` + `PointerPhysicsDriver` 三层，短笺与主场景共享同一套手势语义与触感曲线。 |
| **多动词共存** | `main.gd:1018-1021` 在 `pointer_down` 立即锁死 `dragging_tile_idx`，导致同一词块无法同时支持 `VERB_STRIKE` 与 `VERB_REORDER`。 | 引入 **位移死区 + 矢量走廊 + 停留时间（Dwell）** 三维仲裁器：同一词块可安全区分轻点取证、横划删改、自由拖拽与长按落笔。 |
| **可逆性手感** | `main.gd:1104` 触及词块即调用 `_split_and_remove_tile` 立即 `queue_free()`，且要求 `mouse_speed > 0.55`（`main.gd:1256`）。 | **按住仅预览红线墨迹，松手前反向拖回 >= 45% 实时消退取消，松手达标才提交**；取消生硬速度下限，改为方向+位移量判定。 |
| **框选与多端** | `main.gd:328,1237-1244` 将框选硬编码在 `level_idx in [3,4]`，触控靠极脆弱的 `0.045m` 静置半径；无触控板/键盘/手柄映射。 | 全场景通用 `VERB_MARQUEE`：桌面右键/`Shift+左键`、触控板双指拖/无右击降级、Android 长按 `280ms`（容差 `14px`）或双指拖、单手切换钮、手柄 `X` 键。 |
| **热区与扫掠** | `main.gd:874` 用世界尺度乘数 `pad_mult`（导致「。」仅 +12px 而长词 +45px）；`main.gd:1080` 扫掠阈值与抬起时（`1027`）不一致。 | **屏幕空间统一 `+16px` 外扩（触控最小 `48dp×48dp`）**；帧内原始事件队列驱动 **3–16 自适应子步连续线段扫掠**，消除快划漏判。 |
| **断触与惯性** | `main.gd:925`、`letter.gd:94` 发生 `canceled` 或轻微偏移即瞬间清零；`vel` 字段（`main.gd:533`）闲置未用。 | **180ms 断触重连宽容窗口** + 早放手温柔接住（对齐 M08）+ 激活 `vel` 指数阻尼滑行与四象限边界柔性回弹。 |
| **空间与边缘** | `main.gd:869` 硬编码 `Plane(Vector3.UP, 0.085)`；`enter_key_root`（`desk_world.gd:241`）及 `l4_trash` 贴近 Android 侧滑边缘。 | 基于 `QUAD_*` 切换动态投影面并调用 M13 `lock_gesture_raycast(true)`；全交互区强制避让 Android 系统手势安全边距（`>= 36dp`）。 |

---

## 2. 四端零冲突输入映射矩阵

> **铁律**：桌面端默认保持**「纯鼠标单手即可通关、零 WASD 移动绑定」**。键盘与手柄仅作为**可选无障碍完整操作层（Accessibility Input Layer）**及便捷辅助，绝不强迫任何玩家使用键盘。

| 游戏动作 / 物理动词 | 桌面鼠标（主力，零 WASD） | 笔记本触控板（Win / macOS / Linux） | Android 单指 / 双指触控 | 可选无障碍键盘 / 手柄（零 WASD） |
| :--- | :--- | :--- | :--- | :--- |
| **光标移动 / 视差微倾** | 鼠标自由悬停移动（无按键） | 单指平滑滑行（启用掌托/微抖死区过滤） | 仅按压/拖拽期间追踪指尖，不悬停；视差由陀螺仪（M13）接管 | 方向键 / `Tab` / `Shift+Tab` 步进吸附焦点；手柄左摇杆虚拟光标 |
| **轻点取证** (`INTENT_INSPECT_EVIDENCE`) | 左键短按 `< 220ms` 且位移 `< 8px` 抬起 | 单指轻点（Tap-to-click） | 单指短触 `< 240ms` 且位移 `< 12px` 抬起 | 焦点停留后按 `Space` 预览/轻点取证，或手柄 `A(South)` 短按 |
| **横划删改** (`VERB_STRIKE`) | 左键按住横向穿过词块（±28°走廊）并松手提交 | 单指按压拖拽（支持物理点按或轻点锁定） | 单指横向划过词块预览红线，松手提交 | `Space` 或手柄 `Y(North)` 对准焦点词块执行可逆预览划删；`Enter` 显式提交（遵循 R-07 无冲突键位，废除 `E` 键） |
| **松手前反向拖回反悔** | 处于划删预览态未松手，向反方向拖回 `>= 45%` 划程 | 同桌面鼠标 | 同单指触控，墨迹实时消退并触发轻微退回触感 | 划删预览动画窗口内按 `Backspace` / 手柄 `B(East)` 实时反向消退（`Esc` 保留给暂停菜单） |
| **拖拽搬运** (`VERB_REORDER` / `CORRAL`) | 左键按住可移词块拖出死区移动，松手放置 | 单指点按并拖移（开启三指拖拽亦兼容） | 单指按住可移词块拖离 `12px` 死区搬运（自动上抬 `0.055m` 防遮挡） | `Space` / 手柄 `A` 抓起词块 + 方向键/左摇杆移动 + 再按放下 |
| **长按撑缝 / 蓄意落笔** (`VERB_WEDGE` / `IMPRINT`) | 左键在字缝/空格/蜡印原位按住不动（容差 `10px`） | 单指点按原地保持 | 单指在目标区按住不动（容差 `18px`，带 180ms 断触保护） | 焦点对准字缝/空格后长按 `Space` / 手柄 `A` |
| **框选剥离 / 围捕** (`VERB_MARQUEE`) | **右键**拖拽拉框；或 `Shift+左键`；或点击 HUD 框选钮 | 双指点按拖拽 / `Ctrl(Cmd)+单指拖` / `M` 键切换框选模式 | **单指原位长按 `280ms`**（出现呼吸红环后拖动）/**双指对角拉框**/ 单手模式切换胶囊 | 按 `M` / 手柄 `X(West)` 切换框选光标后拉框，或按 `C` 自动圈选近邻可框词 |
| **向下展开折纸** (`INTENT_UNFOLD_ORIGAMI`) | 左键按住折纸翻页区向下拖拽（`dy > 0`） | 单指点按向下滑 | 单指按住纸条向下拉（方向角 ±40° 容差，避免误触发系统下拉栏） | 焦点选中折纸后按 `Down` / `Space` 展开 |
| **左下拨开手账** (`INTENT_PEEL_JOURNAL`) | 左键在左下角手账拨片点击或向右上斜划 | 单指轻点或右上斜拨 | 在左下安全区内（距物理边缘 `>= 36dp`）向右上斜拨 `>= 36px` 或轻点角标 | 按 `J` / `Tab` 至手账角标 / 手柄 `View(Select)` |
| **四象限镜头切换** (`QUAD_*`) | 点击边缘导轨箭头 / 桌面可交互象限物件（M02/M13） | 双指水平轻扫空白桌面边栏（仅 `INT_01~04` / `N5_LINGER`）或点击导轨 | 点击安全区内象限浮标或双指轻扫漫游边界 | `Q` / `R`（切换上/下一房间象限 `QUAD_*`）或手柄 `LB` / `RB`、`LT` / `RT` |

### 2.1 输入源硬去重协议（解决 `emulate_mouse_from_touch` 冲突）
仓库当前 `unruly_words/project.godot:34` 开启了 `pointing/emulate_mouse_from_touch=true`，并在 `main.gd:927,942` 依赖 `DEVICE_ID_EMULATION` 过滤，导致：
1. Godot `Control` UI 仍会接收合成鼠标悬停事件，与移动端无悬停语义冲突；
2. 某些 Android 定制 ROM / 触控笔 / 模拟器会分配非 `-1` 的设备 ID 导致双倍触发 `_pointer_down`。

**v8.0 硬性规范**：
- 在 `InputRouter` 层采用**主设备通道排他锁（Active Pointer Source Lock）**：收到 `InputEventScreenTouch` 即锁定 `source_mode = TOUCH` 并锁定主触点 `primary_touch_id` 与副触点 `secondary_touch_id`；收到真实硬件鼠标事件（且 `event.device != InputEvent.DEVICE_ID_EMULATION`）才切回 `MOUSE` 模式并释放触控锁。
- 强烈建议在 `project.godot` 关闭 `pointing/emulate_mouse_from_touch=false`（或在 `InputRouter` 中显式阻断所有 `DEVICE_ID_EMULATION` 向 3D 场景传播），UI 按钮统一响应 Godot 原生触控/点击信号，确保 3D 桌面与 HUD 零重复派发。

---

## 3. 确定性手势仲裁状态机（GestureArbiterFSM）

为解决同词块兼有多种交互属性（例如同时为 `inspectable` + `slashable` + `draggable`）时的抢占问题，所有指针输入统一经由 `GestureArbiterFSM` 进行确定性仲裁：

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> PRESSED_DWELL : "pointer_down (命中词块/字缝/折纸/手账拨片/空白)"
    IDLE --> MARQUEE_DRAWING : "右键/Shift+左键/box_mode按下"

    PRESSED_DWELL --> INTENT_INSPECT_EVIDENCE : "pointer_up 且 elapsed < 220ms 且 travel < deadzone"
    PRESSED_DWELL --> INTENT_PEEL_JOURNAL : "命中左下拨片 且 右上斜移 >= 28px"
    PRESSED_DWELL --> INTENT_UNFOLD_ORIGAMI : "命中折纸Fold区 且 向下位移 dy > 14px"
    PRESSED_DWELL --> INTENT_HOLD_PRY_OR_IMPRINT : "原地停留 >= dwell_ms (280ms框选 / 240ms撑缝 / 落笔)"
    PRESSED_DWELL --> INTENT_STRIKE_PREVIEW : "出死区 且 目标可划删 且 (非可拖 OR 横向走廊|angle|<=28°)"
    PRESSED_DWELL --> INTENT_DRAG_TILE : "出死区 且 目标可拖/已框选集群 且 非横划走廊"
    PRESSED_DWELL --> MARQUEE_DRAWING : "触控在空白/可框选区静置 >= 280ms"

    INTENT_STRIKE_PREVIEW --> INTENT_STRIKE_RETREAT : "沿划删轴反向拖回 >= 45% 最大划程"
    INTENT_STRIKE_RETREAT --> INTENT_STRIKE_PREVIEW : "再次向前推进 > 15% 划程"
    INTENT_STRIKE_RETREAT --> IDLE : "pointer_up (无残留结算)"
    INTENT_STRIKE_PREVIEW --> IDLE : "pointer_up (覆盖率 >= 65% 提交 VERB_STRIKE；否则轻消退)"

    INTENT_HOLD_PRY_OR_IMPRINT --> GRACE_HOLD : "意外断触/移出微扰 (180ms 宽容窗)"
    GRACE_HOLD --> INTENT_HOLD_PRY_OR_IMPRINT : "180ms 内同指针重连回安全半径"
    GRACE_HOLD --> IDLE : "超时：温柔接住当前缝隙/进度，不瞬间归零"
    INTENT_HOLD_PRY_OR_IMPRINT --> IDLE : "pointer_up 或 落笔蓄满提交 VERB_WEDGE/IMPRINT"

    INTENT_DRAG_TILE --> IDLE : "pointer_up (释放并施加 vel 惯性阻尼 + 槽位吸附/边界钳位)"
    MARQUEE_DRAWING --> BOX_CAPTURED : "pointer_up 且 框内命中 >= 1 个 boxable 词块"
    MARQUEE_DRAWING --> IDLE : "pointer_up 且 框内为空"
    BOX_CAPTURED --> INTENT_DRAG_TILE : "在红框集群热区内按下并拖动"
    BOX_CAPTURED --> IDLE : "点击集群外部取消持握"
```

### 3.1 冲突消歧核心判据（Disambiguation Rules）

当同一目标同时支持 `inspectable` + `slashable` + `draggable` 时，按下后在 `PRESSED_DWELL` 状态执行三层优先裁决：
1. **阶段 1（死区内 `< deadzone`，鼠标 `8px` / 触控 `12px`）**：不锁定任何位移动词！若在 `220ms`（触控 `240ms`）内抬起，直接触发 **`INTENT_INSPECT_EVIDENCE`**（轻点取证，打开 M05 `evidence_cards` 或触发轻触反馈）。
2. **阶段 2（出死区首帧矢量仲裁）**：
   - 计算瞬时矢量 `v = pointer_px - press_start_px` 的角度 `θ = atan2(|v.y|, |v.x|)`。
   - 若命中区域为特殊物理结构：
     - 命中左下角手账拨片且方向指向右上（`v.x > 0 && v.y < 0`）→ 锁定 **`INTENT_PEEL_JOURNAL`**。
     - 命中折纸翻页区且向下分量主导（`v.y > 0 && |v.y| > |v.x| * 1.15`）→ 锁定 **`INTENT_UNFOLD_ORIGAMI`**。
   - 若目标为通用词块：
     - 目标 `slashable == true` 且 `draggable == false` → 无论角度如何，直接进入 **`INTENT_STRIKE_PREVIEW`**。
     - 目标 `draggable == true` 且 `slashable == false` → 直接进入 **`INTENT_DRAG_TILE`**。
     - **双属性共存词块**（`slashable && draggable`）：若横划走廊命中（`θ <= 28°` 且瞬时屏幕速度 `>= 260 px/s`）或起手位置位于词块外部空白区扫入（Sweep-in Entry），锁定 **`INTENT_STRIKE_PREVIEW`**；否则（起手在词块中心慢速拖出或纵向/斜向拖动 `θ > 28°`）锁定 **`INTENT_DRAG_TILE`**。
3. **阶段 3（原地停留 Dwell 仲裁）**：
   - 指针未出死区（触控宽容半径 `14px`）持续停留：
     - 命中字缝或落笔槽位（`BLANK` / 蜡印）`>= 180ms` → 锁定 **`INTENT_HOLD_PRY_OR_IMPRINT`**（激活撑缝/红圈蓄力）。
     - 触控模式下命中空白桌面或可框选目标 `>= 280ms` → 自动弹出呼吸红环并切入 **`MARQUEE_DRAWING`**（彻底取代 `main.gd:1237` 的窄半径+关卡硬编码判断）。

### 3.2 `VERB_STRIKE` 可逆删除线精确数学定义（对齐 M06）
- **实时预览**：进入 `INTENT_STRIKE_PREVIEW` 后，记录划程沿词块局部 X 轴的覆盖区间 `[min_u, max_u]`（归一化 `0.0 ~ 1.0`）以及最远推进进度 `peak_progress = clampf(max_span / tile_width_px, 0.0, 1.0)`。红线实时渲染到 `current_progress`。
- **反向拖回判定**：若指针当前投影回退量满足 `retreat_ratio = (peak_progress - current_progress) / max(peak_progress, 0.001) >= 0.45`，状态立即切入 `INTENT_STRIKE_RETREAT`，红线透明度与线宽随回退比例线性消退至 `0`，并触发轻柔纸面回退音效（M15）与轻微单脉冲触感（M14）；**期间词块实体绝对不被销毁**。
- **抬起结算**：松手时仅当状态为 `INTENT_STRIKE_PREVIEW` 且 `current_progress >= 0.65`（且至少覆盖词块有效字面 `>= 50%`）才向 M06 派发 `VerbIntent(VERB_STRIKE)` 提交删除；未达标则平滑淡出红线并允许随时重划，**严禁向 `user://soul_state.json` 写入任何退回/犹豫记录**（遵循 M09 隐私硬红线）。

---

## 4. 物理人体工学机制与 Android 边缘防误触

### 4.1 屏幕空间 `+16px` 触控热区外扩（Screen-Space Hit Expansion）
放弃 `main.gd:874` 中对世界坐标盲目乘以 `1.30x` 的做法，改为基于 `Camera3D.unproject_position()` 的**屏幕空间AABB/OBB统一外扩**：
- 将词块 3D 包围盒 8 个顶点投影至当前视口逻辑坐标（`1280×720` 基准或当前安全视口），求取 2D 包围盒 `screen_rect`。
- **外扩规则**：
  - 触控模式（`TOUCH`）：四周统一扩展 `pad = +16px`（逻辑像素），并对窄小标点（如「。」、字缝）强制施加最小可触控尺寸 **`min_size = 64px × 64px`**（约合主流手机 `>= 48dp × 48dp` 人体工学标准）。
  - 鼠标/触控板模式（`MOUSE`）：四周扩展 `pad = +8px`，确保指尖精准但不累手。
- **重叠仲裁**：当两个外扩热区产生重叠时，取**指针到各自原始未外扩核心矩形边界的欧氏距离更小者**获胜，保证相邻紧凑字块（「没｜事」「顺｜路」）绝不串台。

### 4.2 自适应 3 子步+ 扫掠防快划漏判（Adaptive Substep Sweep）
解决 `main.gd:1080` 与 `main.gd:1027` 逻辑分裂问题：
- 在 `_input()` 阶段将所有高刷新率（120Hz/240Hz 触控采样或高回报率游戏鼠标）的原始坐标点存入帧内环形缓冲 `_frame_pointer_samples: PackedVector2Array`。
- 在 `_physics_process()` 或手势结算帧，按相邻采样点屏幕距离 `seg_px` 动态切分：`substeps = clampi(ceili(seg_px / 18.0), 3, 16)`。
- 沿每个子步在当前活跃 `QUAD_*` 平面上执行连续线段-词块相交求交（2D 屏幕投影线段 vs 词块外扩命中盒），确保 30fps 低功耗模式或极速甩腕扫掠 **0 漏判**。

### 4.3 断触宽容窗口（180ms Grace Window）与温柔接住
针对贴膜边缘信号跳变、湿手短时断触或系统临时弹窗抢焦：
- **断触保护**：当 `InputEventScreenTouch(pressed=false, canceled=true)` 或 `NOTIFICATION_APPLICATION_FOCUS_OUT` 发生时，若处于 `INTENT_HOLD_PRY_OR_IMPRINT`（如长按落笔「我」、撑开「没｜事」、蜡印按压）或 `INTENT_STRIKE_PREVIEW`：
  - 不再像 `main.gd:925` 那样直接 `_cancel_pointer()` 清零；
  - 而是切入 `GRACE_HOLD` 状态冻结当前 `hold_progress / seam_gap / strike_preview`，开启 **`180ms` 重连定时器**。
  - 若 `180ms` 内在原位置 `40px` 半径内重新按下，无缝续接进度条！
- **早放手温柔接住（对齐 M08）**：超过 `180ms` 未重连或主动早放手时，`seam_gap` 按 6s/8s 缓合衰减，折纸回弹采用阻尼弹簧而非 `fold = 0` 硬跳回；长按落笔进度在 `250ms` 内缓退而非瞬间归零。

### 4.4 惯性阻尼与零死锁边界物理（Inertial Damping）
激活 `main.gd:533` 闲置的 `vel: Vector2` 字段：
- 拖拽期间采样最近 4 帧指针世界速度做指数移动平均（EMA, `alpha = 0.35`）写入 `tile.vel`。
- 松手后若未触发槽位吸附或桌外丢弃：
  - 词块按 `vel *= exp(-12.5 * dt)` 进行指数桌面摩擦滑行（桌面感阻尼，约 `0.22s` 停稳）；
  - 触及当前 `QUAD_*` 有效编辑区边界（如 `QUAD_DESK` 安全区内 `[-0.78..0.78] × [-0.42..0.42]`）时，若非可丢弃目标（如 `l4_mag`），执行弹性阻尼回弹至可操作区内（遵循 M07 零死锁不变量）。

### 4.5 Android 系统边缘手势防误触规范
针对 Android 10–15 全面屏手势导航冲突，定义严格的**系统手势排除区（System Gesture Exclusion Zone）**：
- **四边安全留白**：所有 3D 可交互投影区与 HUD 交互控件外框，必须距离物理屏幕边缘满足：
  - 左 / 右侧边：`>= 36dp`（逻辑 `48px @ 1280×720`），避开系统侧滑返回手势（`24–32dp`）。
  - 底部边缘：`>= 40dp`（逻辑 `54px @ 1280×720`），避开系统上滑回桌面/多任务条。
  - 顶部边缘：`>= 28dp`（逻辑 `38px @ 1280×720`），避开下拉通知栏。
- **高危位置重构**：
  - 将当前 `main.gd:758` 贴近右缘的「扔出桌边」废纸区与 `desk_world.gd:241` 的实体回车键（`x = 1.22`）配合 M13 CameraRig 安全区回调（`camera_safe_rect_updated`），确保在 Android 端自动向内收缩至安全区以内，或在屏幕内侧提供替代释放区。
  - 「左下拨开手账」拨片锚定在安全区内角 `(safe_left + 12px, safe_bottom - 12px)`，并强制斜向右上拨动（`angle ∈ [-75°, -15°]`），彻底与系统左侧边缘向右水平返回手势正交隔离。
- **Android 导出配置补充**：在 Android 原生层（若启用自定义 Gradle 模板）申报 `View.setSystemGestureExclusionRects` 覆盖左下角手账拨片与右侧回车键区域（`<= 200dp` Android 系统限额内），并保留 `config/quit_on_go_back=false`，使系统返回键在手势进行中仅取消当前预览而不退出场景。

### 4.6 单手模式（One-Handed Ergonomics Mode）
在设置中提供 **`标准双手` / `右手单手` / `左手单手`** 三档人体工学布局（PC 鼠标同样可开启以缩小光标移动幅度）：
- **拇指舒适弧映射**：开启左/右手单手模式后，HUD 将「框选切换胶囊」、「手账拨片」、「提示」、「象限快捷切换」收拢至屏幕下半部左/右侧拇指弧区（半径约 `380px @ 1280×720`）。
- **低物理行程手势替代**：单手模式下，双指操作自动降级为单指替代（长按 `280ms` 或单按拇指胶囊切入框选），实心拖拽词块提供 `1.15x` 轻微磁吸偏置，减少远距离跨屏拖动。

---

## 5. 数据结构与跨模块接口契约

### 5.1 核心数据结构（GDScript 类型契约）

```gdscript
# 统一输入意图书（由 InputRouter + GestureArbiterFSM 产出，严禁包含任何心理侧写字段）
class_name GesturePacket

enum InputDeviceMode { MOUSE, TRACKPAD, TOUCH, KEYBOARD_GAMEPAD }
enum OneHandMode { STANDARD, LEFT_HAND, RIGHT_HAND }
enum GestureIntent {
	NONE,
	INSPECT_EVIDENCE,     # 轻点取证 -> M05/M08
	STRIKE_PREVIEW,       # 横划预览 -> M06/M14
	STRIKE_RETREAT,       # 反向拖回 >=45% 取消 -> M06/M14
	STRIKE_COMMIT,        # 抬起确认划删 -> M06
	DRAG_TILE,            # 搬运/排序/围捕放置 -> M06/M07
	HOLD_PRY_OR_IMPRINT,  # 长按撑缝/蓄意落笔/蜡印 -> M06/M08
	MARQUEE_SELECT,       # 框选拉框/集群抓取 -> M06
	UNFOLD_ORIGAMI,       # 向下展开折纸 -> M08/letter.gd
	PEEL_JOURNAL          # 左下拨开手账 -> M08/M09
}

var device_mode: InputDeviceMode
var intent: GestureIntent
var quadrant_id: String           # "QUAD_DESK" | "QUAD_WINDOW" | "QUAD_KITCHEN_CORNER" | "QUAD_SHELF"
var target_id: String             # 命中的词块/静物/缝隙/道具 ID
var world_pos: Vector3            # 当前象限投影面上的 3D 坐标
var plane_pos_2d: Vector2         # 归一化局部平面 2D 坐标
var screen_pos: Vector2           # 逻辑视口坐标 (0..1280, 0..720)
var progress: float               # 0.0..1.0（划删覆盖率 / 折纸展开角 / 撑缝比例 / 落笔蓄力）
var retreat_ratio: float          # 仅 STRIKE_PREVIEW/RETREAT 有效，触发 >= 0.45 消退
var box_rect_2d: Rect2            # MARQUEE_SELECT 屏幕/平面框选区
var frame_samples_2d: PackedVector2Array # 帧内高采样轨迹，供 3+ 子步扫掠
```

### 5.2 上下游模块精确接口契约

| 方向 | 对接模块 | 接口 / 信号 / 数据契约 | 约束说明 |
| :--- | :--- | :--- | :--- |
| **上游输入** | **M04 角色与光标** | `get_cursor_profile(love_level: 1..5)` | 仅决定视觉/音效层级与动词授权状态，不限制物理输入可用性。 |
| **上游输入** | **M06 核心动词** | `VerbConfig`（目标支持矩阵：`slashable / draggable / boxable / inspectable / wedge_seam / imprint_slot`） | M17 不硬编码 `level_idx`，完全由 `VerbConfig` 决定合法手势分支。 |
| **上游输入** | **M07 关卡拓扑** | `LevelSpec.quadrant_id`、`OBS_*` 障碍状态、`safe_bounds_2d` | 决定当前射线投影平面与惯性滑行钳位边界（zero-deadlock）。 |
| **上游输入** | **M13 镜头调度** | 消费 `camera_safe_rect_updated(rect_2d: Rect2)`；调用 `CameraRig.lock_gesture_raycast(locked: bool)` | 按下进入有效拖拽/划删即锁死视差投影矩阵，抬起或退出宽容窗解锁，防止词块漂移。 |
| **下游输出** | **M06 / M07** | `signal verb_intent_emitted(packet: GesturePacket)` | 向动词状态机派发 `STRIKE_PREVIEW` / `RETREAT` / `COMMIT`、`REORDER`、`WEDGE`、`MARQUEE`、`CORRAL`、`IMPRINT`。 |
| **下游输出** | **M05 / M08 / M10** | `signal inspect_requested(target_id, quadrant_id)`、`signal ritual_gesture_updated(ritual_id, progress)`、`signal journal_peel_triggered()` | 驱动 `evidence_cards[]` 取证浮层、8 大空间触感仪式（擦窗/折纸/回车/蜡印）与左下拨开手账。 |
| **下游输出** | **M14 / M15** | `signal gesture_feedback(event_name, world_pos, intensity)` | 实时驱动划删红线、35ms 局域轻顿帧（禁止 `Engine.time_scale=0` 阻塞输入轮询）、8 动作 Haptics 与拟音。 |
| **安全隔离** | **M09 灵魂账本** | **只读设置项** `user://settings.json`（`one_hand_mode`, `a11y_input_enabled`, `hold_duration_scale`） | **严禁**向 `user://soul_state.json` 或 `soul.md` 写入任何撤回次数、犹豫时长、手抖幅度或误触日志。 |

---

## 6. 双轨同源范围切分（P0 路演版 vs V1.0 完整正式版）

| 能力项 | P0 赛前路演版（3 分钟现场切片，共享同一底座） | V1.0 完整正式版（5 幕 18 章 + 4 幕间 + 后日谈） |
| :--- | :--- | :--- |
| **核心控制器底座** | 完整落地 `InputRouter` + `GestureArbiterFSM` 核心状态机（取代 `main.gd` 与 `letter.gd` 冲突分支）。 | 100% 复用同一底座，扩展支持 `QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 多投影面自动切换。 |
| **8 大手势覆盖** | 完整覆盖：轻点取证、横划预览+45%反向拖回、长按撑缝/落笔、拖拽搬运、右键/长按框选、向下展开折纸、左下拨开手账。 | 补全四象限漫游双击/滑屏切镜、拍立得拾取与旋转端详、雨窗连续擦雾（`RITUAL_WIPE_FOG`（属 M08 空间触感仪式，非 6 大核心文字动词） 轨迹缓存）与冰箱贴自由摆放。 |
| **物理人体工学** | `+16px` 屏幕空间热区外扩、3–16 自适应子步扫掠、`180ms` 断触宽容窗、`vel` 阻尼滑行与 Android 边缘安全留白。 | 增加高刷新率触控预测插值、桌面多窗口缩放动态 DPI 重算、自定义物理按压时长无障碍倍率（`0.6x / 1.0x / 1.4x`）。 |
| **单手与无障碍** | 支持「单手框选切换胶囊」与基础键盘焦点/确认无障碍兜底（`Tab`/`Space`/`Esc`）。 | 完整「左手/右手单手模式」动态 HUD 重排、完整手柄全流程映射与长按替代拖拽无障碍开关。 |
| **自动化验证** | 扩展 `tests/rehearse.gd`（桌面 + `--touch`）回归验证：反向拖回取消、快划不漏、断触恢复与旧 6 关全通。 | 增加四象限切换、Android 小屏/全面屏边缘安全区越界审计与键盘/手柄全通自动化回放脚本。 |

---

## 7. 可验证的验收标准（Verification Matrix）

1. **零冲突实测（PC + `--touch` 回放）**：在同一词块同时配置 `inspectable + slashable + draggable` 的测试关中，`rehearse.gd` 连续执行 20 次短点、横向快划、反向拖回 `50%`、斜向拖拽，意图准确率达到 **100%**，无误删、无漂移。
2. **可逆删除与零侧写审计**：触发 `STRIKE_PREVIEW` 后反向拖回 `>= 45%` 并松手，词块节点完整保留且内存浅痕在切关后销毁；执行全流程后检查 `user://soul_state.json`，确认**0 个**犹豫时长、撤回次数或输入遥测字段。
3. **快划与小热区实测**：在强制限帧 `30fps` 下跨屏幕高速划过宽度 `0.17m` 的小标点词块，3–16 子步自适应扫掠命中率 **100%**；`+16px` 外扩后所有标点词块触控最小投影包围盒 `>= 64×64px`（@1280×720）。
4. **断触与早放手容错**：在长按落笔或撑缝达到 `60%` 时注入 `InputEventScreenTouch(canceled=true)`，并在 `120ms` 后重连，进度无损恢复；若不重连，进度温柔回落而非瞬间归零，且 `Engine.time_scale` 永不置 `0.0`（确保输入不断流）。
5. **Android 边缘安全与纯鼠标零 WASD 检查**：全仓检索确认无任何 `KEY_W/A/S/D` 移动映射；所有可交互 HUD 与 3D 锚点屏幕投影边界严格落在 Android 四边安全内缩区（左/右 `>= 48px`、底 `>= 54px`、顶 `>= 38px` @1280×720）以内。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
