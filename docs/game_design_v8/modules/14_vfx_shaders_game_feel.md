<!-- module_id: M14 | pillar: 美术与镜头 | priority: P0 核心骨架 | status: ISSUES | tags: 着色器特效, 手感Juice, 粒子系统, 触觉反馈, 双档渲染降级 -->

# M14 技术美术（VFX、着色器与游戏手感）完整设计规格书

> **模块编号**：`M14` | **所属支柱**：`美术与镜头` | **基线底座**：`unruly_words/`（Godot 4.8.stable）  
> **审美准则**：**微克制高质感**——所有光影、墨迹、粒子与物理反馈服务于「夜灯下的书桌触感」与「清醒克制的刺痛与回甘」，严禁街机式刺眼闪白、大振幅震屏或喧宾夺主的爆炸粒子。

---

## 1. 模块定位与 v7.4 → v8.0 核心跃升对比

| 维度 | v7.4 原型现状（实测基线） | v8.0 商业级完整规格目标 |
| :--- | :--- | :--- |
| **空间氛围着色器** | `unruly_words/shaders/` 仅接入 `rain_window` 与 `courtyard`；`mirror_fog` 与 `light_shaft` 滞留于根目录 `shaders/`，未接入主工程 | 统一收编 4 个既有空间着色器至 `unruly_words/shaders/`，与 `DeskWorld` 四相灯光（`night/lamp/overcast/dusk/morning`）及 `QUAD_*` 四象限动态联动 |
| **文字与墨迹表现** | 3D 词块仅用 `BoxMesh` `slash_trail` 一闪而过（`main.gd:153-160`）；短笺划删仅 `draw_polyline` 折线（`letter_page.gd:29-30`），无纸纤维渗透与反悔消退反馈 | 新增 **纸纤维手绘墨迹删线** 与 **可逆拖回淡痕** 两大专属着色器，松手前反向拖回呈墨迹干涸/纤维回吐式平滑消退 |
| **物理与生活烟火气** | 热食蒸汽仅 `letter_page.gd:57-61` 静态折线；蜡封仅为位置 Tween + 2D 圆弧；`noodle_bowl`/`mug_warm` 无热气 | 新增 **热食袅袅蒸汽**、**蜡封高光压印**、**磁力红线张力脉冲** 着色器，让 `L1-L6` 静物与物理交互拥有可触碰的材质与温度 |
| **手感与顿帧（Juice）** | `_trigger_hitstop(0.05)` 用 `Engine.time_scale=0.0` 硬冻 50ms（`main.gd:620-625`）；铁钉仅播 `"boing"`；字缝撑开为线性平移；红框为纯色 `BoxMesh` | 建立精确到毫秒与阻尼比的 **微克制 Juice 曲线体系**（35ms 局域轻顿帧、铁钉金属弹颤、橡皮筋阻尼 + 句号微锁定、呼吸虚线框） |
| **全屏质感与触觉** | 无胶片颗粒/柔和晕影；全仓无任何 `vibrate_handheld` / `start_joy_vibration` 调用 | 新增 **像素安全柔和晕影/胶片颗粒** 后处理 + **手机/手柄 Haptics 触觉脉冲矩阵** + Forward+ / Compatibility 双档降级 |

---

## 2. 现有 4 个着色器整合与升级规范

当前仓库中 `unruly_words/shaders/` 已有 `rain_window.gdshader`（52 行）与 `courtyard.gdshader`（37 行），而 `shaders/mirror_fog.gdshader`（46 行）与 `shaders/light_shaft.gdshader`（18 行）仍位于根目录旧原型目录。v8.0 统一迁移至 `unruly_words/shaders/` 并完成参数契约重构：

| 着色器文件 | 所在象限 / 挂载节点 | 现有实现约束与问题 | v8.0 整合与升级改造 |
| :--- | :--- | :--- | :--- |
| `rain_window.gdshader` | `QUAD_WINDOW`（`still_life.gd:22` `pane`） | 双层网格雨滴 + 边缘雾气，无折射；`still_life.gd:144` 仅以 `maxf(0., 0.9 - value * 1.8)` 衰减 `rain_amount` | 保留纯程序化网格零纹理采样底座（保 Compatibility 帧率）；新增 `uniform float wind_tilt`（随天气剧情微偏雨线斜率）；Forward+ 档可选开启基于法线偏折的微弱 `hint_screen_texture` 窗外虚化折射 |
| `courtyard.gdshader` | `QUAD_WINDOW`（`still_life.gd:21` `sky`） | `unshaded`，`day` 控制 3 层楼剪影、万家灯火（`step(0.89, n)`）与黎明/日落光晕 | 保留 `day` 连续过渡曲线（`night=0.0`, `lamp=0.17`, `dusk=0.57`, `morning=1.0`）；新增 `uniform float window_warmth` 响应 `L1-L6` 居家归属感变化与终幕 `Epilogue` 跨月清晨 |
| `mirror_fog.gdshader` | `QUAD_SHELF` / `QUAD_WINDOW` 梳妆镜 | 滞留于根目录 `shaders/`；第 35-38 行硬编码左下角黄色便签 UV 矩形 `[0.68..0.88, 0.72..0.89]` 并绑定 `route1/portrait.jpg` | 迁入 `unruly_words/shaders/`；**移除硬编码便签 UV 块**，改为通用 `uniform sampler2D decal_overlay`（透明通道叠加 `L1-L6` 专属镜边贴纸）与 `uniform float fog_breath_phase`（哈气回雾呼吸感） |
| `light_shaft.gdshader` | `QUAD_WINDOW` 晨光束 & `lamp_spot` 台灯锥光 | 滞留于根目录 `shaders/`；`blend_add, depth_draw_never, unshaded`，Fresnel + 垂直淡出 | 迁入 `unruly_words/shaders/`；接入 `DeskWorld.set_light_phase`，新增 `uniform float dust_modulation` 与台灯 `lamp_dust` 粒子同步呼吸，禁止在 `night` 态强制过曝 |

---

## 3. 新增 6 个核心定制着色器规格

所有新建 `.gdshader` 均落盘于 `unruly_words/shaders/`，严格声明精度安全数学运算与可配置 `uniform`，禁止硬编码颜色常量。

### 3.1 纸纤维手绘墨迹删线 Shader（`ink_strike.gdshader`）
- **绑定对象**：3D 词块顶面覆层（`VERB_STRIKE` 实时划过面片）及 `letter_page` 交互墨迹层。
- **渲染模式**：`shader_type spatial; render_mode blend_mix, depth_draw_never, cull_back, unshaded;`（2D 变体为 `canvas_item`）。
- **Uniform 接口**：
  - `uniform float strike_progress : hint_range(0.0, 1.0)`：划删完成度（0→1 从左向右随笔尖扩展）。
  - `uniform float ink_wetness : hint_range(0.0, 1.0)`：墨水湿润度（刚落笔 1.0 微反光略晕染，0.8s 后干涸至 0.0）。
  - `uniform float fiber_roughness : hint_range(0.0, 1.0) = 0.65`：纸张纤维吃墨毛边强度。
  - `uniform vec4 ink_color : source_color = vec4(0.70, 0.21, 0.15, 1.0)`：朱砂红墨主色（`COL_RED` 系）。
- **核心算法**：沿主笔画中心线计算有符号距离 `d_line`，叠加双频 Simplex/Value Noise 模拟笔锋抖动与纸纤维毛细渗墨（`edge = d_line + noise(uv * 48.0) * 0.035 * fiber_roughness`）；笔尖前端做尖锐收锋（Taper），内部保留 `0.12` 纸纹透底避免死黑纯色块。

### 3.2 可逆拖回淡痕 Shader（`reversible_trace.gdshader`）
- **绑定对象**：`VERB_STRIKE` 未松手反向拖回过程中的词块覆层，以及 `soul_journal` 物理硬删回滚时的 3D 纸面残影。
- **渲染模式**：`shader_type spatial; render_mode blend_mix, depth_draw_never, unshaded;`
- **Uniform 接口**：
  - `uniform float retract_ratio : hint_range(0.0, 1.0)`：反悔拖回比例（0=满删，1=完全撤回）。
  - `uniform float ghost_opacity : hint_range(0.0, 0.45) = 0.18`：撤回后短暂留存 0.35s 的极淡铅笔压痕（随后彻底归零）。
- **核心算法**：与 `ink_strike` 逆向——随 `retract_ratio` 增大，不是均匀降 `ALPHA`，而是优先溶解低饱和外缘渗墨（高阈值 `smoothstep` 先消退边缘毛刺，最后收敛中心笔骨），同时保留极其克制的纸面凹陷灰阶微影，传达“你可以随时反悔，不留污渍”。

### 3.3 热食袅袅蒸汽 Shader（`warm_steam.gdshader`）
- **绑定对象**：`QUAD_KITCHEN_CORNER` 与 `QUAD_DESK` 上的热食静物（`noodle_bowl` 馄饨碗、`mug_warm` 热茶杯、`L1-L6` 关联饮食物件）。
- **渲染模式**：`shader_type spatial; render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;`
- **Uniform 接口**：
  - `uniform float steam_density : hint_range(0.0, 1.0) = 0.45`：热气浓度（随时间推移或情绪转暖由 `DeskWorld` 微调）。
  - `uniform float rise_speed : hint_range(0.1, 2.0) = 0.38`：垂直上升速度。
  - `uniform float curl_amp : hint_range(0.0, 0.3) = 0.11`：卷曲摆动幅度。
  - `uniform vec4 steam_tint : source_color = vec4(0.96, 0.91, 0.84, 1.0)`：暖米白蒸汽色。
- **核心算法**：双层交叉立面 Billboard 圆柱/交叉片（Vertex 端沿 `UV.y` 做受控正弦微摆）；Fragment 端用两层不同流速的 FBM 软噪声相乘，并用 `sin(UV.y * PI)` 做上下两端平滑零透明度衰减与视角 Fresnel 消边（`pow(abs(dot(NORMAL, VIEW)), 1.4)`），杜绝穿帮硬边缘。

### 3.4 磁力红线张力脉冲 Shader（`magnetic_thread.gdshader`）
- **绑定对象**：替换 `main.gd:760-783` 中 12 个静态 `BoxMesh` 短线，用于 `VERB_MARQUEE` 强绑定词块与束缚句法之间的可见磁力牵引线。
- **渲染模式**：`shader_type spatial; render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;`
- **Uniform 接口**：
  - `uniform float tension : hint_range(0.0, 1.5) = 0.4`：实时张力（玩家拖拽被磁力拉住的词块或框选剥离时由 `0.4 → 1.35`）。
  - `uniform float snap_flash : hint_range(0.0, 1.0) = 0.0`：剪断瞬间 120ms 脉冲亮斑。
  - `uniform vec4 thread_color : source_color = vec4(0.84, 0.30, 0.22, 1.0)`：朱红缝线色。
- **核心算法**：Vertex 端根据 `tension` 动态改变悬垂弧度（张力越高，中间下垂 `sag = (1.0 - clamp(tension, 0.0, 1.0)) * 0.06` 越绷直，并在 `tension > 1.0` 时叠加 18Hz 高频微颤）；Fragment 端绘制纤维麻绳斜纹虚线与沿线程流动的张力脉冲波纹（`fract(UV.x * 6.0 - TIME * (1.2 + tension * 2.5))`）。

### 3.5 蜡封高光压印 Shader（`wax_seal_imprint.gdshader`）
- **绑定对象**：`VERB_IMPRINT` 终章/章节封缄印章落印点、`stamp_root` 盖章底座及手账封蜡装饰。
- **渲染模式**：`shader_type spatial; render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;`
- **Uniform 接口**：
  - `uniform float press_depth : hint_range(0.0, 1.0) = 0.0`：压印实时深度（长按蓄意落笔 `0.0 → 1.0`）。
  - `uniform sampler2D seal_height_map : hint_default_white`：浮雕印记高度图（如「我」、日期印或火漆环）。
  - `uniform vec4 wax_color : source_color = vec4(0.68, 0.19, 0.16, 1.0)`：温润暗朱红火漆。
- **核心算法**：基于 `seal_height_map` 采样微偏导数生成程序化切线空间法线扰动（无需外部法线贴图）；随 `press_depth` 增加，外圈挤出微隆起蜡边（Rim 变亮），凹陷内底 `ROUGHNESS` 降低至 `0.24` 形成真实火漆压印高光对比，边缘带极轻的次表面暖红散射假透光（`pow(1.0 - NdotV, 2.5) * 0.18`）。

### 3.6 像素安全柔和晕影/胶片颗粒 Shader（`film_vignette_grain.gdshader`）
- **绑定对象**：全局后处理层（挂载于独立 `CanvasLayer` 全屏 `ColorRect`，层级置于 3D 世界之上、高对比可读性 UI 文本层之下）。
- **渲染模式**：`shader_type canvas_item; render_mode unshaded;`
- **Uniform 接口**：
  - `uniform float vignette_strength : hint_range(0.0, 0.6) = 0.22`：四角柔和暖黑晕影（随灯光阶段微调）。
  - `uniform float grain_amount : hint_range(0.0, 0.06) = 0.018`：胶片细粒幅度（严格限幅 ≤ 0.03，绝不污染字体边缘）。
  - `uniform float center_safe_radius : hint_range(0.3, 0.9) = 0.52`：书桌中心编辑区安全半径。
- **核心算法（像素安全约束）**：**严禁采样邻域像素做模糊或色散（Chromatic Aberration）**，避免中文楷体（`PaperDesk.ttf`）小字出现重影发虚；在中心 `center_safe_radius` 内将颗粒权重衰减至 `0.25x`，晕影严格锁定在屏幕外缘 25% 区域；颗粒使用整数像素对齐哈希（`floor(FRAGCOORD.xy)` + 24fps 步进时间采样）模拟老式纸面/暗房胶片呼吸感，不产生高频闪烁刺眼噪点。

---

## 4. 全套手感曲线（Juice）与游戏感觉参数表

### 4.1 动词触感核心曲线规格

> **顿帧原则**：严禁继续使用 `main.gd:623` 的全局 `Engine.time_scale = 0.0`（50ms）冻结音频与输入轮询；改用 **局域 VFX/物理冻结（Local Hitstop）**——仅暂停被击中词块组与局部粒子步进 `35ms`，`Input` 采样与背景雨声/环境音保持 100% 连续。

| 交互事件 | 对应动词 | 物理/视觉曲线参数 | 粒子与辅助反馈 | 克制上限（防过载） |
| :--- | :--- | :--- | :--- | :--- |
| **快划斩断** | `VERB_STRIKE` | **35ms** 局域轻顿帧；刀光拖尾 90ms 衰减（Cubic Out）；词块劈裂两半初速度 `0.85 m/s`，角速度 `±140°/s`，420ms 淡出 | 纸屑微粒 `12–18` 片（米白/朱红混色，重力 `-2.2 m/s²`，初速 `0.45–0.95 m/s`）+ 相机微震 `0.009m`（`14.0` 阻尼回正） | 单次并发粒子片数 ≤ 24；禁止全屏白闪 |
| **可逆反向拖回** | `VERB_STRIKE` | 松手前光标反向回拉超过划距 45%（统一对齐 R-07 反向拖回消退阈值），`retract_ratio` 按 `lerp(dt * 14.0)` 回退；回退到起点触发 18ms 轻微阻尼回弹 | 极少墨粉飘散（≤ 4 颗微粒，opacity 0.25）；`reversible_trace` 残留压痕 0.35s 归零 | 严禁播放失败/报错音，仅轻柔纸摩擦音 |
| **铁钉碰撞** | `VERB_STRIKE` / `VERB_REORDER` | 阻尼正弦弹颤：`offset_x(t) = 0.014 * exp(-18.0 * t) * sin(58.0 * t)`（持续 `220ms`，约 2 次衰减回弹）；铆钉瞬间 `emission` 闪至 `0.65` 后 150ms 回落 | 2–4 颗冷金属火花微粒（`#FFD89B`, lifetime `0.18s`, 无拖尾）+ 相机微震 `0.006m` | 不强行清空玩家长按惯性，保留可顺滑滑开的手感 |
| **字缝撑开** | `VERB_WEDGE` | 橡皮筋非线性阻尼：`spread = max_gap * (1.0 - exp(-2.4 * pull_norm))`；松手自动回弹带过冲：`TRANS_BACK / EASE_OUT`，周期 `0.38s`（替换旧版 5s 线性关闭前先经历 0.25s 粘滞缓冲） | 字缝两侧纸张边缘随 `spread` 产生 `±3.5°` 微翘起旋转 | 最大撑开距离锁死 `0.16m`，避免挤出桌面边界 |
| **句号卡入** | `VERB_WEDGE` | 距离目标缝隙 `< 0.14m` 进入磁吸导槽；松手瞬发 **微锁定**：**12ms** 轻停顿 + Y 轴压沉 `0.008m` → 弹性回弹 `TRANS_SPRING` (`180ms`) | 槽位金粉尘环（`8` 颗暖金微粒沿水平面径向 `0.18 m/s` 散开，lifetime `0.35s`） | 仅做局部光环微亮，禁用大冲击波环 |
| **框选红框** | `VERB_MARQUEE` | 描边宽度 `2.5px` 虚线沿顺时针匀速流动（`0.18 uv/s`）；呼吸缩放脉冲 `alpha = 0.72 + 0.18 * sin(t * 4.2)`；松手包裹瞬间内缩 `6%` 后弹回（`120ms`） | 捕获磁力词时触发 `magnetic_thread` `snap_flash = 1.0`（120ms 衰减） | 框内蒙版透明度严格 ≤ `0.14`，保证被框文字 100% 清晰可读 |
| **蓄意压印 / 回车** | `VERB_IMPRINT` | 印章/键帽下压 `0.028m`（`60ms` Cubic In）→ 触发 `wax_seal_imprint` 深度达 `1.0` → 弹性回位 `240ms` | 仅终幕回车保留克制三维彩纸片（`60–90` 片，比旧版 140 片更轻盈雅致） | 常规关卡落印零彩带，仅用火漆高光与沉稳落笔感 |

### 4.2 框选与拖拽交互状态机（VFX 同步）

```mermaid
stateDiagram-v2
    [*] --> Idle: 光标悬停(轻微呼吸光)
    Idle --> DraggingTile: 左键/单指命中可拖词块(抬升Y+0.055m, 阴影扩大15%)
    Idle --> Slashing: 速度 >= 0.0（R-07 已废除速度下限，改为覆盖跨度 >=38%） m/s(激活 ink_strike + 刀光拖尾)
    Idle --> MarqueeDrawing: 右键/框选模式(显示呼吸虚线框 + 磁力线tension上升)
    Slashing --> Reversing: 松手前反向回拉(切换 reversible_trace 消退)
    Slashing --> StruckConfirm: 划穿松手(35ms 局域顿帧 + 纸屑微粒)
    Slashing --> BoltedBounce: 命中铁钉词块(220ms 阻尼正弦弹颤 + 冷火花)
    Reversing --> Idle: 墨迹完全消退(零残影)
    DraggingTile --> WedgeSnap: 进入字缝导槽(12ms微锁定 + 金粉微粒)
    MarqueeDrawing --> BoxedReady: 框选有效词块(红框内缩弹回, 呼吸锚定)
    BoxedReady --> Idle: 拖出释放 / 剪断磁力线(snap_flash脉冲)
```

---

## 5. 手机与手柄 Haptics 触觉脉冲矩阵

使用 Godot 原生接口：`Input.vibrate_handheld(duration_ms, amplitude)`（Android/iOS；其中 `amplitude` 兼容降级处理不支持幅度的旧机型）与 `Input.start_joy_vibration(device_id, weak_mag, strong_mag, duration_sec)`。统一由新建 `HapticsService` 管理，**全局设置提供「触觉强度：强 / 轻柔 / 关闭」三档**，同一通道设置 **45ms 冷却防抖窗**。

| 触发事件 | 手机振动时长 (ms) | 手机振幅 (0–1) | 手柄低频马达 (Strong) | 手柄高频马达 (Weak) | 手柄持续 (s) | 触发语义与设计意图 |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **快划斩断确认 (`VERB_STRIKE`)** | `22` | `0.55` | `0.45` | `0.70` | `0.045` | 脆利切纸感：高频为主、极短不拖泥 |
| **反向拖回取消** | `10` | `0.18` | `0.00` | `0.20` | `0.025` | 轻如铅笔轻抬的微弱提示，无惩罚感 |
| **铁钉硬碰撞 (`bolted`)** | `35` | `0.80` | `0.75` | `0.35` | `0.070` | 沉闷金属磕碰感：低频撞击脉冲 |
| **字缝撑开阻尼（持续帧）** | `12`（每 90ms 脉冲一次） | `0.15 + 0.30 * gap` | `0.12 * gap` | `0.25 * gap` | `0.080` | 随张力递增的细微橡皮筋拉扯颤动 |
| **句号卡入微锁定 (`VERB_WEDGE`)** | `26` | `0.62` | `0.55` | `0.50` | `0.055` | 「咔哒」入榫的扎实锁定感 |
| **磁力线剪断 (`VERB_MARQUEE`)** | `28` | `0.65` | `0.40` | `0.80` | `0.060` | 琴弦/丝线绷断的清脆反弹 |
| **蜡封压印 / 回车落槌 (`VERB_IMPRINT`)** | `45` | `0.85` | `0.85` | `0.40` | `0.110` | 厚重、温暖、尘埃落定的实体按下感 |
| **害羞词逃逸接近 (`VERB_CORRAL`)** | `8`（冷却 160ms） | `0.14` | `0.00` | `0.16` | `0.020` | 极轻微的「小动物心跳/受惊」触碰暗示 |

---

## 6. 桌面 Forward+ 与移动端 Compatibility/Mobile 双档 Shader 降级规范

当前 `unruly_words/project.godot:38` 仅配置了 `.mobile="gl_compatibility"`，桌面端缺省实际运行 `Vulkan Forward+`（`capture-real-verbose.log:53` 实测）；按 R-02 裁决，将在 `Gate-P0-01` 显式补齐桌面 `renderer/rendering_method="gl_compatibility"` 以统一全端着色器数学。为同时支撑桌面端高质感与移动端流畅度，建立统一 **`VFXQualityProfile`（`HIGH_FORWARD_PLUS` vs `COMPAT_MOBILE`）** 运行时分档器，并规定着色器必须保证在 `gl_compatibility` 下 100% 编译通过：

| 渲染特性 / 子系统 | 桌面端 `HIGH_FORWARD_PLUS` | 移动端 `COMPAT_MOBILE`（GL Compatibility） | 着色器与代码防护规则 |
| :--- | :--- | :--- | :--- |
| **渲染后端与抗锯齿** | Forward+（或桌面高档）+ MSAA 4x + TAA/FSR 可选 | `gl_compatibility` + MSAA 2x（禁用高开销后处理） | 禁止使用仅 Vulkan/RD 支持的 Compute Shader 或 `DEPTH_TEXTURE` 复杂屏幕重建 |
| **SSAO 与阴影** | 开启 SSAO（`radius=0.34, intensity=1.50`）；灯罩软阴影 `shadow_blur=1.8` | 关闭 SSAO（沿用 `desk_world.gd:69`）；阴影降级为单向柔和偏置 | 每个 3D 词块与静物均保底挂载 `ModelSlots.make_contact_shadow` 平面接触软影 |
| **雨窗着色器 (`rain_window`)** | 双层网格雨滴 + 可选 `hint_screen_texture` 窗外微折射 | 纯程序化双层雨滴 + 雾气高光（**禁用**屏幕纹理抓帧拷贝） | 通过 `#ifdef` 或独立极简子 Pass/Uniform `use_refraction = false` 切换，零拷贝 |
| **粒子系统（纸屑/灰尘/蒸汽）** | 纸屑 `18` 片/次，`GPUParticles3D`（或 3D 物理片）+ 桌面 `26` 颗台灯灰尘 + 3D 热食蒸汽双层交叉片 | 纸屑减半至 `8` 片/次，`CPUParticles3D`；台灯灰尘减至 `12` 颗；热食蒸汽保留单层 `Billboard` 片 | 严禁在移动端动态 `new()` 大量独立 `CPUParticles3D` 节点；采用预热对象池（Pool size = 6） |
| **全屏后处理 (`film_vignette_grain`)** | 柔和晕影 + 24fps 胶片细颗粒（`grain_amount=0.018`） | 仅保留极轻量几何渐变晕影，`grain_amount=0.0`（省去片元哈希开销） | 全局文字层永远置于 `CanvasLayer` 高于后处理层之上，确保 100% 像素锐利 |
| **低刺激 / 减敏无障碍模式** | 关闭相机震动（`shake_scale = 0.0`）、关闭 `snap_flash`、吨帧维持 `35ms` 或减为线性缓动 | 同左，额外降低灯火跳变斜率（过渡时长 `>= 1.2s`） | 与设置面板无障碍模块直连，无需重启场景即时生效 |

---

## 7. 与上游/下游模块的精确接口契约

### 输入契约（`interfaces_in`）
1. **`DeskWorld` / 灯光与象限系统**：提供 `QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF` 的世界坐标锚点与灯光阶段枚举（`night / lamp / overcast / dusk / morning`），驱动 `courtyard`、`rain_window`、`light_shaft`、`film_vignette_grain` 与 `warm_steam` 色彩温度。
2. **核心物理动词状态流（`VERB_STRIKE`, `VERB_REORDER`, `VERB_WEDGE`, `VERB_MARQUEE`, `VERB_CORRAL`, `VERB_IMPRINT`）**：输入实时坐标 `pos2`、速度矢量 `vel2`、状态机阶段与持续压印进度 `0.0..1.0`，触发对应着色器 Uniform 与 Haptics。
3. **生活包与冲突包配置（`L1`–`L6` × `A`–`G`/`M`）**：提供当前章节对应的静物贴花资源（用于 `mirror_fog` 的 `decal_overlay`）与热食/温饮道具标记（激活 `warm_steam`）。
4. **账本与设置模块（`user://soul_state.json`）**：读取 `accessibility.reduced_motion`（低刺激开关）与 `settings.haptics_tier`（`off / soft / strong`），以及 5 步物理硬删指令触发 `reversible_trace` 回滚动画并在结束后彻底销毁临时材质实例。

### 输出契约（`interfaces_out`）
1. **统一 `VfxCoordinator`（或 `VfxDirector`）信号接口**：向 `Sfx` 音频系统发出精确同步事件（`fx_strike_committed`、`fx_bolt_clanked`、`fx_wedge_locked`、`fx_thread_snapped`、`fx_seal_stamped`），保证 35ms 局域顿帧与音效瞬态对齐在 1 帧（`<= 16.6ms`）内。
2. **统一 `ShaderMaterial` 参数控制 API**：向 `DeskWorld` 与 `StillLife` 暴露 `apply_quality_profile(tier)` 与 `set_lighting_mood(phase, dur)`，不直接侵入逻辑脚本的业务状态。

---

## 8. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 交付项 | P0 赛前路演版（2026-12-27 封版前） | V1.0 完整正式版（Full Release） |
| :--- | :--- | :--- |
| **既有 4 着色器整合** | `light_shaft`、`mirror_fog` 迁入 `unruly_words/shaders/` 并接入序幕/六关展示窗景与台灯锥光 | 完整驱动 `QUAD_WINDOW`、`QUAD_SHELF` 全 18 章气象演变与 `L1-L6` 镜面贴纸动态切换 |
| **新增 6 定制着色器** | **P0 必落 4 项**：`ink_strike`、`reversible_trace`、`magnetic_thread`、`film_vignette_grain`（保证三笔短笺与 6 关直观震撼） | **V1.0 补齐 2 项 + 深化**：`warm_steam`（热食/热茶全静物）、`wax_seal_imprint`（浮雕压印法线与次表面高光） |
| **Juice 手感曲线** | 35ms 局域轻顿帧 + 纸屑对象池、铁钉阻尼弹颤、字缝橡皮筋 + 句号卡入微锁定、红框呼吸虚线 | 补全 `VERB_CORRAL` 害羞逃逸微颤与全部 4 象限漫游交互物体物理反馈 |
| **Haptics 触觉矩阵** | 手机 `vibrate_handheld` 核心 4 动作脉冲（划删/铁钉/卡入/回车）+ 设置开关 | 完整手机 + 手柄双马达 8 动作矩阵 + 45ms 防抖服务与强度 3 档调节 |
| **双档渲染降级** | 以 `GL Compatibility` 稳定 60fps 跑通桌面投屏与安卓打包（禁用高危跨端语法） | 实现桌面 `Forward+` 与移动 `GL Compatibility` 完整双档探测与热切换 |

---

## 9. 可验证验收标准

1. **现状核查（已实测基线）**：
   - `unruly_words/project.godot:38` 当前仅移动端设 `gl_compatibility`（桌面实跑 `Forward+`，将在 `Gate-P0-01` 统一锁定 `gl_compatibility`），`unruly_words/shaders/` 仅含 `courtyard.gdshader` 与 `rain_window.gdshader`。
   - `shaders/mirror_fog.gdshader` 与 `shaders/light_shaft.gdshader` 存在于仓库根目录 `shaders/`，尚未迁移；`main.gd:620-625` 为 50ms 全局 `Engine.time_scale = 0.0` 顿帧；全仓暂无 Haptics 调用与 `warm_steam` / `wax_seal_imprint` / `film_vignette_grain` 着色器。
2. **待实现验证门禁（实施后必测）**：
   - **编译门禁**：分别在 `--rendering-method forward_plus`（桌面）与 `--rendering-method gl_compatibility`（移动模拟）下启动 `rehearse.tscn`，控制台 0 条 Shader 编译错误或 Uniform 丢失警告。
   - **可读性门禁**：开启 `film_vignette_grain` 后在 1280×720 分辨率截图比对 `PaperDesk.ttf` 16px–24px 小字区域，中心安全区内字符边缘像素与关闭时差异仅限于受控颗粒抖动（无模糊扩散）。
   - **手感实测门禁**：通过 `rehearse.gd` 自动输入回放测得 `VERB_STRIKE` 反向拖回后 `retract_ratio` 归零无残留帧；`VERB_STRIKE` 斩断后局域顿帧时长实测落于 `30–40ms` 区间且背景 `rain_night_loop.ogg` 播放无断音卡顿。
   - **无障碍门禁**：开启 `reduced_motion = true` 后，所有 `DeskWorld.shake()` 幅度为 `0`，`magnetic_thread.snap_flash` 不产生高于底色 15% 的亮度跃迁。

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。
