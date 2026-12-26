# 05 · 16 件触感日常物件 + 6 支 Godot 4.8 CanvasItem 着色器规格

> **Document role**: Stage 2 生产合同。美术出图、Godot 绑定、着色器一次写完均以本文为准。  
> **Owner**: Technical Artist & Shader Specifier  
> **Engine**: Godot `4.8.stable` · 2.5D `SceneStage25D` / CanvasItem 舞台  
> **Renderer lock**: 同一套 `.gdshader` 必须在 **Vulkan Mobile** 与 **`gl_compatibility`** 上编译通过、零洋红。当前仓库 `project.godot` 锁定 `gl_compatibility`；Mobile 作为同合同第二后端，禁止写两套着色器。  
> **Hard type rule (SUP-5)**: 本舞台全部着色器第一行必须是 `shader_type canvas_item;`。禁止 `spatial`、禁止 `NORMAL` / `VIEW` / `ALBEDO` / `EMISSION` / `ROUGHNESS`。旧版 `rain_window` / `warm_steam` / `light_shaft` / `mirror_fog` 只提供算法参考，不得原样挂到 2.5D 层。  
> **上位依据**: `00_MASTER_REBOOT_CHARTER.md` · `art/00_ASSET_AUDIT_AND_REBOOT_DIRECTION.md` · `art/03_godot_visual_pipeline.md` · `art/04_scene_plates_asset_spec.md` · `supervision/audit_s1_art.md` §8.2 · 序幕/四幕拍摄脚本。

---

## 0. 一次做对的总锁

1. **玩法物件是中国日常实物**，不是字块、不是按钮、不是进度条。交互语法只有：看见 → 触碰 → 停留 → 安放。沉默、扣下、不剥、不听完，全部合法。
2. **零教程文字**。物件用 1 秒内的材质变化教会玩家：雾自己裂开一条细缝、蒸汽先到、手机震一次、灯慢半拍。禁止「按住拖动」「点击这里」横幅。
3. **状态图同锚点**。同一物件的全部状态 PNG 画布尺寸、pivot、footprint 完全一致；接触阴影独立一层，随物件移动。
4. **2.5D 舞台只吃 CanvasItem 着色器**。玻璃、蒸汽、光束、边缘光、成片调色全部走 `Sprite2D` / `TextureRect` / `ColorRect`。
5. **屏幕读取纪律**：全场景最多 **1** 次 `BackBufferCopy`（`copy_mode = RECT`，紧贴玻璃，树序在玻璃之前）。`condensation_wipe.gdshader` 是唯一允许 `hint_screen_texture` 的文件。`rain_window_25d.gdshader` 禁止读屏。
6. **亮度门禁**：物件与着色器叠加后的实机帧仍须 `lum_mean ∈ [0.22, 0.65]`、`dark_pixel_ratio <= 15%`、`oversat_px <= 3%`。暗部保持青灰/暖棕灰，禁止纯黑 `#000000` 与纯白 `#FFFFFF`。
7. **减弱动态**：`reduced_motion = true` 时，视差、蒸汽卷曲、雨滴下落、颗粒时间步进、边缘光呼吸全部停；物件状态切换与擦雾结果保留。

### 0.1 命名与落盘

| 类别 | 规则 | 示例 |
| --- | --- | --- |
| 物件 ID | `prop_<name>`，与 `TactilePropAction.prop_node_id` 一致 | `prop_fog_glass` |
| 状态图 | `prop_<name>_<state>_<size>.png` | `prop_tangerine_half_512.png` |
| 阴影 | `prop_<name>_shadow_<size>.png` | `prop_hot_cup_shadow_512.png` |
| 响应遮罩 | `prop_<name>_rim_mask_<size>.png`（R8） | `prop_phone_rim_mask_512.png` |
| 着色器 | 本文第 3 节六个文件名，落盘 `res://shaders/v9/` | `rain_window_25d.gdshader` |

设计坐标一律 `1280×720`。运行时物件长边：普通 `256–512`，特写 `512–1024`。源图按最终逻辑尺寸的 **2×** 绘制，导入 `VRAM Compressed`，`Mipmaps On`，`Filter Linear`。Alpha 为 **straight alpha**，边缘去污染；在 `#D8CFC2` 暖灰墙与 `#263445` 青石底上各检查一次，禁止白边/黑边。

### 0.2 手势族（全作只用这些）

| gesture_id | 玩家动作 | 完成阈值（720p） | 无障碍等价 |
| --- | --- | --- | --- |
| `TAP_TOUCH` | 轻点 | 按下并在物件多边形内抬起，位移 `< 12 px` | Enter / 点击胶囊 |
| `HOLD_WARMTH` | 按住 | 持续 `>= 0.45 s`；松开即停 | 长按 Space |
| `DRAG_WIPE` | 拖擦 | 累计路径 `>= 96 px` 或擦出可见透明弧 | 胶囊「擦开」一次完成同等结果 |
| `DRAG_MOVE` | 拖移 | 位移 `>= 48 px`，有最大行程 | 胶囊把物件放到目标槽 |
| `SLIDE_OPEN` | 掀/推开 | 沿指定轴 `>= 36 px` | 胶囊「掀开」 |
| `ROTATE_DIAL` | 旋转旋钮 | 角位移 `>= 18°` | 左右键步进 |
| `PEEL_DRAG` | 剥/掰 | 沿皮缘拖 `>= 64 px` | 胶囊「慢慢剥 / 随手掰开」 |
| `FLIP_FACE` | 反扣 | 点按后 0.18 s 翻面完成 | 胶囊「先扣下」 |
| `STAMP_PRESS` | 盖印 | 按下 `>= 0.25 s` 后抬起 | 胶囊「盖下」 |

手势采样必须与 `ArtRoot` 同一变换空间。拖拽期间冻结视差。碰撞多边形贴合剪影，禁止用整张透明矩形。

### 0.3 重量与微动画通规（game-feel）

日常触碰走 **small** 档：无 hit-stop、无镜头震动、粒子 `0–4`。只有加热完成、盖印落下可用 **medium** 的局部闪一下，禁止全屏闪白。

| 参数 | 值 |
| --- | --- |
| 按下下沉 | 视觉子节点 `scale = (1.03, 0.97)`，`0.08 s`，碰撞体不动 |
| 回弹 | `TRANS_BACK` / `EASE_OUT`，`0.18 s`，结束必须回到 rest scale |
| 拖移惯性 | 松手后 `0.12–0.20 s` 指数衰减，行程不超过物件宽度的 `8%` |
| 热物件 | 接触后 `0.20 s` 内杯/碗缘暖度上升，蒸汽滞后 `0.15 s` |
| 纸/袋 | 掀起过冲 `<= 4 px`，落下 `0.22 s` Ease-Out |
| 结束 | 任何 tween 结束必须 snap 回 rest；切场景时杀掉 tween |

减弱闪烁开启时，medium 闪白改为暖色 tint，亮度变化 `<= 8%`。

### 0.4 一秒自教提示（无文字）

进入新场景后，**当前可交互物件里最多 1 件**播放自教：

| 时刻 | 画面 | 禁止 |
| --- | --- | --- |
| `0.0–1.0 s` | 物件自身材质动一下（雾缝、蒸汽、震、灯颤、皮缘翘起） | 字幕、箭头、手型图标、描边框 |
| 闲置 `2.5 s` | 该物件走 `diegetic_warm_rim` 一次 `0.9 s` 暖呼吸，然后回到静息 | 全物件同时呼吸 |
| 闲置 `8.0 s` | 可再呼吸一次；之后停止，等玩家 | 循环闪到玩家烦 |

自教提示的存在理由是让玩家在 1 秒内看出「这件东西会回应手」，不是告诉他该选哪条情绪路。

---

## 1. 十六件物件总表

16 件覆盖宪章点名的生活动作，并补齐序幕到终幕必须上手的实物。场景板里的红凳、绿萝、雨棚滴水属于环境微动，不占这 16 个名额。

| # | prop_id | 中文名 | 主场景 | 主手势 | 绑定着色器 |
| --- | --- | --- | --- | --- | --- |
| 01 | `prop_tissue_pack` | 纸巾包 | 末班车 | `DRAG_WIPE` → `TAP_TOUCH` | `diegetic_warm_rim` |
| 02 | `prop_veg_bag` | 青菜塑料袋 | 末班车 | `DRAG_MOVE` | `diegetic_warm_rim` |
| 03 | `prop_fog_glass` | 便利店起雾热柜玻璃 | 便利店 | `DRAG_WIPE` | `condensation_wipe` + `rain_window_25d` |
| 04 | `prop_riceball` | 热柜饭团 | 便利店 | `TAP_TOUCH` | `warm_steam_rise` + `diegetic_warm_rim` |
| 05 | `prop_phone` | 旧手机 | 雨棚 / 书桌 | `HOLD_WARMTH` / `FLIP_FACE` | `diegetic_warm_rim` |
| 06 | `prop_rain_window` | 铝合金雨窗 | 书桌 / 阳台 | `DRAG_WIPE` / `SLIDE_OPEN` | `rain_window_25d` + `condensation_wipe` |
| 07 | `prop_voice_lamp` | 楼道声控灯 | 楼道 | `TAP_TOUCH` | `diegetic_warm_rim` |
| 08 | `prop_warm_bag` | 门把姜粥保温袋 | 楼道 / 门 | `HOLD_WARMTH` / `DRAG_MOVE` | `warm_steam_rise` + `diegetic_warm_rim` |
| 09 | `prop_calendar_note` | 碗底旧挂历纸条 | 门 / 书桌 | `SLIDE_OPEN` | `diegetic_warm_rim` |
| 10 | `prop_hot_cup` | 热水瓷杯 | 书桌 / 厨房 | `HOLD_WARMTH` | `warm_steam_rise` + `diegetic_warm_rim` |
| 11 | `prop_noodle_bowl` | 热汤面/粥碗 | 书桌 / 餐桌 | `HOLD_WARMTH` | `warm_steam_rise` + `diegetic_warm_rim` |
| 12 | `prop_tangerine` | 未剥橘子 | 书桌 / 门边 | `PEEL_DRAG` | `diegetic_warm_rim` |
| 13 | `prop_radio` | 窗边旧收音机 | 书桌 | `ROTATE_DIAL` | `diegetic_warm_rim` |
| 14 | `prop_desk_lamp` | 暖黄台灯 | 书桌 | `TAP_TOUCH` | `diegetic_warm_rim` |
| 15 | `prop_thermos` | 花纹保温壶 | 厨房 | `TAP_TOUCH` | `warm_steam_rise` + `diegetic_warm_rim` |
| 16 | `prop_fold_seal` | 折纸与生活印章 | 终幕桌面 | `SLIDE_OPEN` + `STAMP_PRESS` | `diegetic_warm_rim` |

---

## 2. 逐件规格

每件都给出：视觉状态、PNG 规格、手势、重量反馈、1 秒自教。状态名写入 `stage_prop_states`。

### 2.1 `prop_tissue_pack` · 纸巾包

**生活事实**：末班车湿座旁边有一小包皱了的纸巾，抽出一张就能垫坐。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `closed` | 软包纸巾，开口撕开一角，塑料微皱，无品牌字 | `prop_tissue_pack_closed_512.png` |
| `pulled` | 抽出一张，纸边毛、半透明纤维 | `prop_tissue_pack_pulled_512.png` |
| `placed` | 纸巾铺在湿座上，吸水后局部变深，包留在座侧 | `prop_tissue_pack_placed_512.png` |

- **画布**：`512×512` 透明 PNG；pivot 在包底中心 `(0.50, 0.82)`。
- **手势**：从开口拖出 `>= 72 px` 抽出；再点湿座完成垫放。拖距不足则纸缩回，不惩罚。
- **重量**：抽出时纸有 `0.10 s` 滞后；垫上后座面反光下降，镜头降 `6 cm` 等效（舞台下移 `8 px`）。
- **1 秒自教**：开口那一角自己掀起 `2 px`，露出更白的纸芯，随即落下。玩家看见「可以抽」。
- **阴影**：`prop_tissue_pack_shadow_512.png`，软椭圆，随包移动。

### 2.2 `prop_veg_bag` · 青菜塑料袋

**生活事实**：印着菜市场色块的半透明塑料袋，袋口露出半把青菜，占了半个湿座。袋面零汉字。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `seat` | 袋坐在邻座，菜叶轻垂，袋底积一点水 | `prop_veg_bag_seat_512.png` |
| `held` | 袋被提起 `6 px`，塑料高光拉长 | `prop_veg_bag_held_512.png` |
| `inboard` | 袋移到座内侧，空出半座 | `prop_veg_bag_inboard_512.png` |

- **画布**：`512×640`；pivot 在袋底 `(0.50, 0.90)`。菜叶单独 `prop_veg_leaf_overlay_512.png`，允许 `1–2 px` 摆动。
- **手势**：`DRAG_MOVE` 向座内侧 `>= 80 px`。行程上限 `120 px`。
- **重量**：塑料袋质量轻，提起过冲 `3 px`；放下有一次软塌。菜叶比袋身晚 `80 ms` 停。
- **1 秒自教**：袋口菜叶被车厢气流抬一下再落回，水珠从袋角滑 `6 px`。
- **禁止**：把菜画成装饰静物；必须能读出「一人份、还没放下」。

### 2.3 `prop_fog_glass` · 便利店起雾热柜玻璃

**生活事实**：热柜玻璃内侧蒙着细雾，已有一道旧擦痕。擦开后看见饭团，`20–30 s` 后可再轻雾。

| 状态 | 画面 | 文件 / 运行时 |
| --- | --- | --- |
| `fogged` | 乳白雾，热柜暖光从雾后渗出，旧擦痕偏右 | 雾由 `condensation_wipe` 画；玻璃框 `prop_fog_glass_frame_1024.png` |
| `wiping` | 指腹经过处雾变薄，边缘有湿亮 | 运行时 R8 遮罩，不另出序列帧 |
| `cleared` | 透明弧露出饭团与暖柜 | 遮罩局部为 0 |
| `refog` | 透明弧边缘重新起雾，中心仍较清 | 玩法驱动回雾，禁止每帧全图重传 |

- **画布**：玻璃矩形在 `1280×720` 中约占 `(0.38, 0.28)–(0.72, 0.62)`；框体贴图 `1024×768`。
- **遮罩**：R8 `512×288`，`1 = 雾`，`0 = 擦净`。笔刷 `24–32 px`（720p），软边。
- **手势**：`DRAG_WIPE`，拖出 `>= 96 px` 透明弧即完成感官动作；擦雾不单独计主选择。
- **重量**：手指按下后雾立刻响应，无滞后；松手后湿亮 `0.35 s` 消退。
- **1 秒自教**：玻璃上自己化开一条 `18 px` 宽的竖向细缝，露出一点饭团暖色，`0.8 s` 后缝重新合上。玩家看见「雾可以擦开」。
- **着色器**：玻璃节点只挂 `condensation_wipe.gdshader`。雨丝若需要，由同一材质的 `rain_amount` 驱动，或由后方 `rain_window_25d` 画在玻璃后层且不读屏。

### 2.4 `prop_riceball` · 热柜饭团

**生活事实**：热柜里两只饭团，海苔与米粒可读，无包装文字。可加热再吃，也可拿冷的走。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `cold` | 冷柜饭团，表面无汽，色偏青 | `prop_riceball_cold_512.png` |
| `case_warm` | 热柜内，底部暖光，薄雾 | `prop_riceball_case_512.png` |
| `heating` | 微波炉内转盘暗示，外形不变 | `prop_riceball_heating_512.png` |
| `hot` | 拆开一角，米粒热气，蒸汽绕手 | `prop_riceball_hot_512.png` |
| `bagged` | 入袋，只露一角 | `prop_riceball_bagged_512.png` |

- **画布**：`512×512`；pivot 在饭团底 `(0.50, 0.78)`。
- **手势**：点热柜饭团再点加热；加热动画 `2.4 s`，可跳过动画，不可跳过 `hot` 状态。
- **重量**：拆角时海苔脆响对应一次 `1.02` 横向微伸；蒸汽插座 `SteamSocket` 在拆口上方 `12 px`。
- **1 秒自教**：热柜玻璃后，饭团顶部先冒出一缕 `warm_steam_rise`，`0.7 s` 后散掉。冷柜那只不冒汽。
- **蒸汽**：加热完成后启用 1 个蒸汽精灵，逻辑尺寸 `<= 96×160`。

### 2.5 `prop_phone` · 旧手机

**生活事实**：一部用旧的直板/全面屏手机。可按住听 12 秒语音，可只看预览，可反扣闷住震动。听一半、不回，全部合法。屏上汉字全部运行时绘制，禁止烘焙进 PNG。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `pocket_dark` | 熄屏，边框旧，镜头圈微磨损 | `prop_phone_dark_512.png` |
| `face_up_unread` | 亮屏，未读点，语音条底板（波形运行时画） | `prop_phone_faceup_512.png` |
| `listening` | 屏更暖，持握手阴影 | `prop_phone_listen_512.png` |
| `paused` | 波形停在缺口，屏仍亮 | 复用 `faceup`，运行时波形停 |
| `face_down` | 反扣，只见背板与摄像头，屏光从桌面缝漏一线 | `prop_phone_facedown_512.png` |

- **画布**：`512×768` 竖构图；pivot 在机身中心 `(0.50, 0.50)`。反扣与正面必须同一 footprint。
- **手势**：语音条 `HOLD_WARMTH` 按住播放、松开暂停；点机身外预览区只看预览；`FLIP_FACE` 反扣。
- **重量**：亮屏前先震一次，机身位移 `1.5 px`、`90 ms`；反扣 `0.18 s` 翻面，落桌一声闷响，震动变闷。
- **1 秒自教**：手机在口袋位置轻震一次，屏从暗到亮，未读点亮起。不出现「点开听听」字样。
- **边缘光**：仅当前焦点手机走 `diegetic_warm_rim`，色偏电青 `#8FA6BC` 混一点琥珀，禁止红光标。

### 2.6 `prop_rain_window` · 铝合金雨窗

**生活事实**：银灰铝合金推拉窗，窗外雨把楼灯拉长。可擦开内侧薄雾，也可推开一条缝。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `closed_rain` | 窗关闭，外层雨珠，内层薄雾 | 窗框 `prop_rain_window_frame_1024.png`；雨/雾走着色器 |
| `wiped` | 内侧擦开一小片，看见自己极淡的倒影与街灯 | 运行时遮罩 |
| `ajar` | 推开 `3–4 cm`，缝里雨声更亮，窗帘下摆动 | `prop_rain_window_ajar_1024.png` |

- **画布**：窗扇 `1024×1024`；pivot 在推拉侧中点。玻璃区域单独矩形，供着色器使用。
- **手势**：玻璃上 `DRAG_WIPE`；窗扣 `SLIDE_OPEN` 或点按开缝。
- **重量**：开缝时窗扇 `0.28 s` 到位，过冲 `<= 2 px`；雨声与窗帘晚 `120 ms` 跟上。
- **1 秒自教**：一颗雨珠从窗中上部滑下 `40 px`，经过处内侧雾被带出一条更清的线。
- **着色器**：外层雨 `rain_window_25d`；若本窗可擦雾，最终玻璃消费者改为 `condensation_wipe`，并把 `rain_amount` 传入，禁止两层同时读屏。

### 2.7 `prop_voice_lamp` · 楼道声控灯

**生活事实**：老楼声控白炽灯，坏了一半。走近慢半拍亮，一次 `80–120 ms` 微颤，随后稳定。禁止恐怖频闪。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `dark` | 灯罩灰黄，灯丝不可见，墙裙仍可读 | `prop_voice_lamp_dark_512.png` |
| `waking` | 灯丝暗红转黄，光斑未铺满踏步 | `prop_voice_lamp_waking_512.png` |
| `on` | 2800 K 暖黄铺到墙裙，亮度仍克制 | `prop_voice_lamp_on_512.png` |
| `left_on` | Act II：玩家留下的那盏，光从门缝漏出 | `prop_voice_lamp_left_512.png` |

- **画布**：灯具 `512×512`；光斑用独立 `prop_voice_lamp_pool_1024.png`（加法混合，alpha `<= 0.45`）。
- **手势**：`TAP_TOUCH` 或走近自动。跺脚不是必须。
- **重量**：点按后延迟 `0.35–0.55 s` 才亮，模拟坏灯；微颤只一次，振幅 `<= 6%` 亮度。
- **1 秒自教**：玩家踏上平台后，灯自己慢半拍亮起，颤一下，稳住。玩家学会「这里的灯要等一等」。
- **禁止**：频闪、全黑楼道、把灯做成恐怖片道具。暗部 RGB 仍 `>= (32, 42, 54)`。

### 2.8 `prop_warm_bag` · 门把姜粥保温袋

**生活事实**：门把上挂着还温的保温袋，袋侧露出保温桶提手。白气细、不浓。有人放下就走了，不在旁边等你表态。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `hanging` | 袋挂门把，提手露出，袋底轻碰门 | `prop_warm_bag_hanging_512.png` |
| `held` | 袋入手，掌心接触处更暖 | `prop_warm_bag_held_512.png` |
| `opened` | 袋口打开，粥面可见，蒸汽略增 | `prop_warm_bag_opened_512.png` |
| `floor` | 放回门边地垫 | `prop_warm_bag_floor_512.png` |
| `indoors` | 已拿进屋，门把空着 | 门把空态画在门层；袋改挂室内钩 |

- **画布**：`512×640`；pivot 在提手孔 `(0.50, 0.12)`。
- **手势**：`HOLD_WARMTH` 或 `TAP_TOUCH` 取下；`DRAG_MOVE` 放到地垫或灶台。
- **重量**：取下时门把回弹 `2 px`；袋有质量，提起 `0.16 s`，放下有一次软顿。热传到掌心用边缘暖度，不用字幕。
- **1 秒自教**：袋口先冒出两股细白气，持续 `1.0 s`，比蒸汽更早被看见。
- **蒸汽**：`warm_steam_rise` 1 个发射器，逻辑 `<= 80×140`。序幕动作后强制 `5.0 s` 纯蒸汽持留，字幕全隐。

### 2.9 `prop_calendar_note` · 碗底旧挂历纸条

**生活事实**：半张旧挂历纸压在碗底或袋口。字由运行时 `PaperDesk.ttf` 绘制，PNG 只提供纸、折痕、旧日历底纹，禁止烘焙汉字。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `tucked` | 只露一角，压在碗底 | `prop_calendar_note_tucked_512.png` |
| `lifted` | 掀起一半，折痕可见 | `prop_calendar_note_lifted_512.png` |
| `open` | 展平，留白给运行时字 | `prop_calendar_note_open_512.png` |
| `pressed_back` | 压回，纸角仍露出一点 | `prop_calendar_note_back_512.png` |

- **画布**：`512×512`；pivot 在被压住的那条边中点。四态同一画布。
- **手势**：`SLIDE_OPEN` 沿掀起方向 `>= 36 px`；可读四拍，停在任一拍合法，合上不惩罚。
- **重量**：纸轻，掀起过冲 `3 px`；放下有纸面摩擦的 `0.18 s` 落定。
- **1 秒自教**：露出的纸角被门缝风掀起又落下，露出一线旧挂历红格（无字）。
- **禁止**：把纸条做成可拖拽字块；禁止进度条「已读 81%」。

### 2.10 `prop_hot_cup` · 热水瓷杯

**生活事实**：家常白瓷杯。倒热水后杯壁迅速起雾，捧在手里热传到掌心。可满可半，可先不碰。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `empty` | 干杯，内壁无水光 | `prop_hot_cup_empty_512.png` |
| `half` | 半杯，水面椭圆，杯壁开始起雾 | `prop_hot_cup_half_512.png` |
| `full` | 满杯，雾更明显 | `prop_hot_cup_full_512.png` |
| `held` | 双手/单手捧杯，杯壁雾被掌温烘开 | `prop_hot_cup_held_512.png` |
| `cooled` | 雾退，水面平静 | `prop_hot_cup_cooled_512.png` |

- **画布**：`512×512`；pivot 在杯底 `(0.50, 0.86)`。
- **手势**：倒水是前置生活动作；捧杯 `HOLD_WARMTH` `>= 0.45 s`。无麦时用长按杯壁等价「吹一口气」。
- **重量**：捧起 `0.14 s`，杯身下沉 `2 px` 表示有水；松手放下有瓷底轻磕。
- **1 秒自教**：空杯旁的壶嘴先滴一滴，或已倒好的杯口先升起一缕汽。玩家看见热从这里来。
- **蒸汽**：捧杯期间 1 个 `warm_steam_rise`；吹气时蒸汽裂开一条缝，`0.6 s` 合上。捧杯 `5.0 s` 无字幕。

### 2.11 `prop_noodle_bowl` · 热汤面/粥碗

**生活事实**：粗瓷碗，可能是面、姜粥或馄饨。热气是「先吃一口热的」的视觉锚点。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `covered` | 碗上扣碟或盖，只漏一点边 | `prop_noodle_bowl_covered_512.png` |
| `hot` | 汤面油花、葱花、热气 | `prop_noodle_bowl_hot_512.png` |
| `held` | 碗沿被托起，接触阴影离开桌面 | `prop_noodle_bowl_held_512.png` |
| `eaten` | 剩一半，筷可搭沿 | `prop_noodle_bowl_eaten_512.png` |
| `cold` | 油花凝住，无汽 | `prop_noodle_bowl_cold_512.png` |
| `saved` | 余量已装盒，碗空但有汤痕 | `prop_noodle_bowl_saved_512.png` |

- **画布**：`512×512`；pivot 在碗底 `(0.50, 0.80)`。面/粥/馄饨用同一碗型换内容层 `prop_noodle_bowl_fill_<kind>_512.png`。
- **手势**：`HOLD_WARMTH` 端起；吃一口是可选，不吃也合法。
- **重量**：端起时碗比杯更沉，启动 `0.18 s`；放下接触阴影重新贴桌。
- **1 秒自教**：碗沿先亮一圈暖边，随后蒸汽升起。这是全作最主要的「可以靠近」信号。
- **蒸汽**：逻辑 `<= 160×256`，同场景最多与杯/袋合计 2 个蒸汽精灵。

### 2.12 `prop_tangerine` · 未剥橘子

**生活事实**：一颗未剥橘子，皮上有细孔。慢慢剥、随手掰开、先拿着，同等合法。剥到一半停手，状态保持。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `whole` | 完整橘子，蒂部一点绿 | `prop_tangerine_whole_512.png` |
| `held` | 在掌心，可转不可剥 | `prop_tangerine_held_512.png` |
| `half_peel` | 皮剥开一半，橘络可留 | `prop_tangerine_half_512.png` |
| `peeled` | 整圈皮摊开，果肉完整 | `prop_tangerine_peeled_512.png` |
| `torn` | 掰成两半，汁一点 | `prop_tangerine_torn_512.png` |
| `wedge_saved` | 一瓣靠在杯边或碗边 | `prop_tangerine_wedge_512.png` |

- **画布**：`512×512`；pivot 在果心 `(0.50, 0.52)`。皮与果肉分层，便于剥到一半停住。
- **手势**：`PEEL_DRAG` 沿皮缘 `>= 64 px` 推进；短促点掐进入 `torn`。
- **重量**：剥皮有阻力，拖动速度映射到皮的进度，松手进度保留；汁溅只一滴，`0.25 s` 消失。
- **1 秒自教**：蒂部旁边的皮自己裂开 `3 px` 的小口，露出一点橘白。玩家看见「可以从这里剥」。
- **禁止**：把完整橘皮写成奖励；禁止橘皮上出现字。

### 2.13 `prop_radio` · 窗边旧收音机

**生活事实**：窗台旧收音机，指示灯一点暗橙。旋钮可调出气象或夜谈，也可拧走、关掉。家庭锁开启时只保留气象与街坊，不走家庭频道。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `off` | 指示灯灭，旋钮停在空频 | `prop_radio_off_512.png` |
| `static` | 灯亮，指针在杂波区 | `prop_radio_static_512.png` |
| `tuned` | 指针停在某一格，灯稳定 | `prop_radio_tuned_512.png` |
| `low` | 低电量轨：灯更暗、音量视觉更收 | `prop_radio_low_512.png` |

- **画布**：`512×384`；pivot 在机身底 `(0.50, 0.88)`。旋钮单独 `prop_radio_knob_128.png`，可旋转。
- **手势**：`ROTATE_DIAL` `>= 18°` 换台；点指示灯或旋钮按下为关。
- **重量**：旋钮有阻尼，松手后回弹 `<= 2°`；找到台时无成功提示，只有杂波退去。
- **1 秒自教**：指示灯自己亮一下暗橙，指针轻轻抖 `3°` 又停住。玩家看见「可以转」。
- **禁止**：收音机屏幕出现可拖拽字幕；禁止成功学节目包装。

### 2.14 `prop_desk_lamp` · 暖黄台灯

**生活事实**：出租屋暖黄台灯，2700–2900 K。可调亮一档或调暗一档，禁止一键关成黑洞。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `low` | 灯罩内暗琥珀，桌面光池小 | `prop_desk_lamp_low_512.png` |
| `mid` | 默认夜读亮度 | `prop_desk_lamp_mid_512.png` |
| `high` | 光池扩大，仍保留窗的冷边 | `prop_desk_lamp_high_512.png` |

- **画布**：灯具 `512×768`；pivot 在底座 `(0.50, 0.92)`。光池独立 `prop_desk_lamp_pool_<state>_1024.png`。
- **手势**：`TAP_TOUCH` 开关/旋钮，三档循环 `low → mid → high → low`。任何一档都不得让画面 `lum_mean < 0.22`。
- **重量**：按下开关有 `1 px` 下沉；光池 `0.35 s` 跟上，禁止瞬间切黑。
- **1 秒自教**：灯罩边缘先暖一下，光池向外扩 `8 px` 再回到当前档。
- **禁止**：银行家灯、欧式灯臂、把台灯做成唯一光源后把四周压黑。

### 2.15 `prop_thermos` · 花纹保温壶

**生活事实**：老厨房常见的花纹铁壳/塑料壳保温壶，红或米白，饱和红面积必须小。可倒热水，盖可弹开。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `closed` | 盖紧，壳上花纹磨损 | `prop_thermos_closed_512.png` |
| `lid_open` | 盖弹开，壶口一缕汽 | `prop_thermos_open_512.png` |
| `pouring` | 倾斜，水柱短、不夸张 | `prop_thermos_pour_512.png` |
| `empty_light` | 倒过后壶身更轻的视觉：倾斜回正更快 | 复用 `open`，动画参数变 |

- **画布**：`512×768`；pivot 在壶底 `(0.50, 0.90)`。
- **手势**：`TAP_TOUCH` 开盖；倒水用 `DRAG_MOVE` 或点按完成倾倒。
- **重量**：满壶倾倒启动慢 `0.20 s`；水柱出现后杯中水面上升。空壶回正更快，作为重量线索。
- **1 秒自教**：壶盖缝自己漏出一丝汽，盖轻轻顶起 `1 px` 又落下。
- **色彩**：壳面红必须压到陶土红附近，单件高饱和红面积计入全帧 `<= 6%`。

### 2.16 `prop_fold_seal` · 折纸与生活印章

**生活事实**：终幕桌上可折叠的纸、一盒生活印章、一枚可夹进纸里的小物。可以轻说、可以点一句、可以不说话只折纸盖印。印痕允许不完美。

| 状态 | 画面 | 文件 |
| --- | --- | --- |
| `flat` | 纸平放，印章盒在旁，盒面无字 | `prop_fold_seal_flat_512.png` |
| `folding` | 纸角对齐，未压实 | `prop_fold_seal_folding_512.png` |
| `folded` | 折好，可夹小物 | `prop_fold_seal_folded_512.png` |
| `keepsake_in` | 纸包里有一处微小重量 | `prop_fold_seal_keepsake_512.png` |
| `stamped` | 不完美印痕，印泥边缘略毛 | `prop_fold_seal_stamped_512.png` |

- **画布**：`512×512`；pivot 在纸心 `(0.50, 0.50)`。印章单独 `prop_seal_stamp_256.png`。
- **手势**：`SLIDE_OPEN` 反向为折；`STAMP_PRESS` 盖印。不写字、不录音也是完整结束。
- **重量**：折纸对齐后压实有 `0.12 s` 停顿；印章落下一次，纸面下沉 `1 px`，印痕旋转误差允许 `±4°`。
- **1 秒自教**：纸角自己翘起又落下，印章盒盖缝露出一点印泥红。玩家看见「可以折、可以盖」。
- **禁止**：把纸做成填空表单；禁止印出游戏标题或分数。

---

## 3. 六支 CanvasItem 着色器

落盘目录：`res://shaders/v9/`。每个文件第一行：

```glsl
shader_type canvas_item;
```

输出只写 `COLOR`。颜色 uniform 必须带 `source_color`。时间用 `TIME`，并假设 `rendering/limits/time/time_rollover_secs = 3600`；周期取能整除 3600 的值（如 `1.0`、`0.5`、`24 fps` 步进）。

### 3.1 双后端编译红线（Vulkan Mobile + gl_compatibility）

Stage 2 工程师按下列清单写，目标是一次编译零洋红。

| 允许 | 禁止（会在 Compatibility 或 Mobile 上炸/洋红） |
| --- | --- |
| `shader_type canvas_item` | `shader_type spatial` / `particles` / `fog` / `sky` |
| `COLOR`、`UV`、`TIME`、`TEXTURE`、`SCREEN_UV`、`SCREEN_PIXEL_SIZE`、`FRAGCOORD` | `NORMAL`、`VIEW`、`TANGENT`、`ALBEDO`、`EMISSION`、`ROUGHNESS`、`METALLIC` |
| `hint_screen_texture`（仅 condensation） | `hint_depth_texture`、`hint_normal_roughness_texture` |
| `texture` / `textureLod` | compute、`imageLoad`、SSBO |
| `render_mode unshaded, blend_mix` 或 `blend_add` | `depth_draw_*`、`cull_*`、`specular_*`（这些是 spatial 模式） |
| `smoothstep(edge0, edge1, x)` 且 `edge0 < edge1` | 反向 `smoothstep(1.0, 0.5, d)`（未定义，跨 GPU 不一致） |
| 预计算噪声贴图或 `<= 3` 次 value noise | 全屏多 octave 程序噪声、多 tap 高斯 |
| `mediump` 足够的颜色；UV/TIME 用默认 highp | 用 `int` 位运算模拟哈希时依赖未定义溢出以外的平台特性——本项目哈希只用 `fract/sin/dot` |

**洋红定义**：材质变成引擎默认错误色，或日志出现 `SHADER ERROR` / `Shader compilation failed`。验收命令：

```bash
godot --headless --path . --script res://tests/compile_shaders.gd > shaders.log 2>&1
grep -nE "SHADER ERROR|Shader compilation failed" shaders.log
```

无输出为通过。随后必须在 **Compatibility** 与 **Mobile** 各跑一次同一场景；headless 只证明编译，不证明画面。

**共用片元工具（可复制进各文件，禁止 `#include`，Godot 着色器无此指令）**：

```glsl
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
```

---

### 3.2 `rain_window_25d.gdshader`

**用途**：铝合金窗/车窗外侧雨珠与雨痕。局部矩形，不读屏。  
**节点**：`TextureRect` 或 `Sprite2D`，尺寸等于玻璃，`mouse_filter` 若需擦窗则由上层玻璃接收。  
**Render mode**：`unshaded, blend_mix`。

#### Uniform 表

| 名称 | 类型 / hint | 默认 | 范围 | 含义 |
| --- | --- | --- | --- | --- |
| `rain_amount` | `float` `hint_range(0,1)` | `0.72` | `0–1` | 雨密度 |
| `fog_amount` | `float` `hint_range(0,1)` | `0.18` | `0–1` | 玻璃内侧薄雾，不承担擦雾 |
| `time_scale` | `float` `hint_range(0,2)` | `0.55` | `0–2` | 下落速度 |
| `wind_tilt` | `float` `hint_range(-0.4,0.4)` | `0.08` | | 雨痕倾斜 |
| `drop_scale` | `float` `hint_range(0.6,1.6)` | `1.0` | | 珠大小 |
| `highlight_gain` | `float` `hint_range(0,1)` | `0.35` | | 珠面高光 |
| `tint_color` | `vec4` `source_color` | `(0.62, 0.74, 0.88, 0.16)` | | 雨夜青冷罩 |
| `glass_mask` | `sampler2D` `filter_linear, repeat_disable` | 白 | | 玻璃形状，窗外为 0 |
| `reduced_motion` | `bool` | `false` | | 停下落，保留静态珠 |

#### 复杂度上限

| 项 | 上限 |
| --- | --- |
| 纹理采样 | `TEXTURE` 1 + `glass_mask` 1，合计 `<= 2` |
| 屏幕采样 | **0** |
| 雨层 | `<= 2`（大珠一层 + 细痕一层） |
| 每层 hash | `<= 4` |
| 邻域模糊 | **0** |
| 折射位移 | **0**（折射只允许出现在 condensation 的单次读屏里） |
| 逻辑覆盖 | 仅玻璃矩形，禁止全屏 |

#### 实现要点（一次写完）

1. 用 `UV` 做网格雨胞，算法可移植旧 `rain_window.gdshader` 的 `rain_layer`，删掉全部 3D 输出。
2. `reduced_motion` 为真时把 `t` 锁成常数 `0.0`。
3. 最终 `COLOR.a` 乘 `texture(glass_mask, UV).r`，窗外完全透明。
4. `fog_amount` 只加一层静态乳白，不接受擦除；擦除属于 condensation。
5. 输出 alpha 上限 `0.55`，避免把夜窗涂成实心灰板。

参考片元骨架：

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float rain_amount : hint_range(0.0, 1.0) = 0.72;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.18;
uniform float time_scale : hint_range(0.0, 2.0) = 0.55;
uniform float wind_tilt : hint_range(-0.4, 0.4) = 0.08;
uniform float drop_scale : hint_range(0.6, 1.6) = 1.0;
uniform float highlight_gain : hint_range(0.0, 1.0) = 0.35;
uniform vec4 tint_color : source_color = vec4(0.62, 0.74, 0.88, 0.16);
uniform sampler2D glass_mask : filter_linear, repeat_disable;
uniform bool reduced_motion = false;

void fragment() {
	float t = reduced_motion ? 0.0 : TIME * time_scale;
	vec2 uv = UV + vec2(wind_tilt * UV.y, 0.0);
	// rain_layer_a / rain_layer_b: 移植旧雨胞，grid 约 (7,11) 与 (13,18)
	float drops = 0.0; // = max(layer_a, layer_b) * rain_amount
	float fog = fog_amount * 0.35;
	float mask = texture(glass_mask, UV).r;
	vec3 col = mix(tint_color.rgb, vec3(0.92, 0.95, 0.97), drops * highlight_gain);
	float alpha = clamp((tint_color.a + drops * 0.45 + fog) * mask, 0.0, 0.55);
	COLOR = vec4(col, alpha);
}
```

---

### 3.3 `condensation_wipe.gdshader`

**用途**：可擦雾玻璃的最终消费者。读一次屏幕，按 R8 遮罩决定雾与透明。  
**节点**：`GlassAndWeather/Glass`（`TextureRect`）。其前必须有且仅有一个 `BackBufferCopy`，`copy_mode = RECT`，矩形等于玻璃。  
**Render mode**：`unshaded, blend_mix`。

#### Uniform 表

| 名称 | 类型 / hint | 默认 | 范围 | 含义 |
| --- | --- | --- | --- | --- |
| `screen_tex` | `sampler2D` `hint_screen_texture, filter_linear_mipmap, repeat_disable` | | | 玻璃后的已绘画面 |
| `wipe_mask` | `sampler2D` `filter_linear, repeat_disable` | 白 | | R8，`1=雾`，`0=擦净` |
| `glass_mask` | `sampler2D` `filter_linear, repeat_disable` | 白 | | 玻璃形状 |
| `fog_amount` | `float` `hint_range(0,1)` | `0.82` | | 总雾量 |
| `fog_color` | `vec4` `source_color` | `(0.86, 0.84, 0.80, 1.0)` | | 暖灰雾，禁止死白 |
| `clear_lod` | `float` `hint_range(0,2)` | `1.0` | `0–2` | 擦净区背景 LOD |
| `refraction_px` | `float` `hint_range(0,4)` | `2.0` | `0–4` | 720p 像素折射 |
| `rain_amount` | `float` `hint_range(0,1)` | `0.0` | | 若本玻璃同时要雨，在此合成 |
| `edge_gain` | `float` `hint_range(0,1)` | `0.28` | | 擦痕边缘湿亮 |
| `breath` | `float` `hint_range(0,0.08)` | `0.03` | | 雾的极慢呼吸 |
| `reduced_motion` | `bool` | `false` | | 停呼吸与雨动 |

#### 复杂度上限

| 项 | 上限 |
| --- | --- |
| `screen_tex` 采样 | **1**（可用 `textureLod`，仍算 1 次） |
| 其它纹理 | `wipe_mask` 1 + `glass_mask` 1 |
| 总采样 | `<= 3` |
| 折射 | 单次偏移，`refraction_px <= 4`（720p）；1080p 按 `px * viewport_height/720` 换算，仍 `<= 6` |
| 高斯 / 多 tap | **0** |
| 第二雾节点读屏 | **禁止** |
| 遮罩分辨率 | `512×288` R8 |
| 遮罩上传 | 仅擦拭或回雾时更新，禁止空闲每帧 `ImageTexture.update` |

#### 实现要点

1. `wipe = texture(wipe_mask, UV).r`。`fog = wipe * fog_amount`。
2. 用遮罩梯度做折射方向：对 `wipe_mask` **不要**再采 4 邻域；用 `UV` 的解析雨痕或单次偏移 `vec2(refraction_px) * SCREEN_PIXEL_SIZE * fog`。
3. `textureLod(screen_tex, SCREEN_UV + offset, clear_lod)` 取背景。擦净处 `fog≈0`，几乎原样显示背景。
4. 若 `rain_amount > 0`，在本 shader 内叠加雨珠高光，不再另开读屏雨层。
5. `breath` 在 `reduced_motion` 时乘 0。
6. 玻璃外 `COLOR.a = 0`。

参考片元骨架：

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D wipe_mask : filter_linear, repeat_disable;
uniform sampler2D glass_mask : filter_linear, repeat_disable;
uniform float fog_amount : hint_range(0.0, 1.0) = 0.82;
uniform vec4 fog_color : source_color = vec4(0.86, 0.84, 0.80, 1.0);
uniform float clear_lod : hint_range(0.0, 2.0) = 1.0;
uniform float refraction_px : hint_range(0.0, 4.0) = 2.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float edge_gain : hint_range(0.0, 1.0) = 0.28;
uniform float breath : hint_range(0.0, 0.08) = 0.03;
uniform bool reduced_motion = false;

void fragment() {
	float mask = texture(glass_mask, UV).r;
	float wipe = texture(wipe_mask, UV).r;
	float t = reduced_motion ? 0.0 : TIME;
	float fog = clamp(wipe * fog_amount * (1.0 + breath * sin(t * 0.7)), 0.0, 1.0);
	vec2 offset = vec2(fog * refraction_px) * SCREEN_PIXEL_SIZE;
	vec3 bg = textureLod(screen_tex, SCREEN_UV + offset, clear_lod).rgb;
	float edge = fog * (1.0 - fog) * 4.0 * edge_gain;
	vec3 col = mix(bg, fog_color.rgb, fog * 0.72);
	col += vec3(edge);
	COLOR = vec4(col, mask);
}
```

`rain_amount` 的雨胞叠加按 3.2 的 `rain_layer` 接入 `col` 与 alpha，仍不得增加 `screen_tex` 采样次数。

---

### 3.4 `warm_steam_rise.gdshader`

**用途**：碗、杯、饭团、保温袋、砂锅上方的局部热气。  
**节点**：每个发射器一个 `Sprite2D`，逻辑尺寸 `<= 160×256`，同场景 `<= 2`。  
**Render mode**：`unshaded, blend_mix`。  
**禁止**：`NORMAL`、`VIEW`、顶点里的 3D 摇摆。上升只靠 UV 滚动与软包络。

#### Uniform 表

| 名称 | 类型 / hint | 默认 | 范围 | 含义 |
| --- | --- | --- | --- | --- |
| `steam_amount` | `float` `hint_range(0,1)` | `0.45` | | 密度 |
| `rise_speed` | `float` `hint_range(0.05,1.2)` | `0.32` | | 上升 |
| `curl_amp` | `float` `hint_range(0,0.25)` | `0.10` | | 左右卷曲 |
| `steam_tint` | `vec4` `source_color` | `(0.96, 0.91, 0.84, 1.0)` | | 暖棉宣白，禁止 `#FFFFFF` |
| `noise_tex` | `sampler2D` `filter_linear, repeat_enable` | | | `256×256` R8 噪声 |
| `octaves` | `int` `hint_range(2,3)` | `3` | 桌面 3 / Android 2 | 噪声层数 |
| `soft_edge` | `float` `hint_range(0.05,0.4)` | `0.22` | | UV 包络软边 |
| `reduced_motion` | `bool` | `false` | | 停上升，保留静态淡汽 |

#### 复杂度上限

| 项 | 上限 |
| --- | --- |
| 噪声采样 | 桌面 `<= 3`，Android `<= 2`（两次滚动场） |
| 程序 octave | 若不用贴图，value noise `<= 3` 桌面 / `<= 2` Android |
| 精灵数 | 同场景 `<= 2` |
| 单精灵尺寸 | `<= 160×256` 逻辑像素 |
| 粒子替代 | 若改用 `GPUParticles2D`，计入全场景粒子预算，且不得再叠高成本蒸汽 shader |
| 全屏蒸汽 | **禁止** |

#### 实现要点

1. `UV.y = 0` 为底部（碗口），`1` 为顶部。底部 alpha 高，顶部淡出。
2. 两层噪声：`uv1 = UV * vec2(1.6, 2.4) + vec2(curl, -TIME * rise_speed)`；`uv2` 反向慢速。
3. 包络：`env = smoothstep(0.0, soft_edge, UV.x) * (1.0 - smoothstep(1.0 - soft_edge, 1.0, UV.x))`，再乘纵向 `smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y))`。
4. `reduced_motion` 时 `TIME` 项为 0，`steam_amount` 乘 `0.65` 留一缕静汽。
5. Android 把 `octaves` 钳到 2。

参考片元骨架：

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float steam_amount : hint_range(0.0, 1.0) = 0.45;
uniform float rise_speed : hint_range(0.05, 1.2) = 0.32;
uniform float curl_amp : hint_range(0.0, 0.25) = 0.10;
uniform vec4 steam_tint : source_color = vec4(0.96, 0.91, 0.84, 1.0);
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform int octaves : hint_range(2, 3) = 3;
uniform float soft_edge : hint_range(0.05, 0.4) = 0.22;
uniform bool reduced_motion = false;

void fragment() {
	float t = reduced_motion ? 0.0 : TIME;
	float curl = sin(UV.y * 6.0 + t * 0.8) * curl_amp;
	vec2 uv1 = UV * vec2(1.6, 2.4) + vec2(curl, -t * rise_speed);
	vec2 uv2 = UV * vec2(2.3, 3.1) + vec2(-curl * 0.6, -t * rise_speed * 0.62);
	float n = texture(noise_tex, uv1).r * 0.65 + texture(noise_tex, uv2).r * 0.35;
	if (octaves >= 3) {
		n = mix(n, texture(noise_tex, uv1 * 2.03).r, 0.25);
	}
	float env_x = smoothstep(0.0, soft_edge, UV.x) * (1.0 - smoothstep(1.0 - soft_edge, 1.0, UV.x));
	float env_y = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float a = clamp(n * env_x * env_y * steam_amount, 0.0, 0.55);
	COLOR = vec4(steam_tint.rgb, a);
}
```

`if (octaves >= 3)` 是 uniform 分支，允许。Android 材质把 `octaves` 设为 2 即可。

---

### 3.5 `sunbeam_dust_25d.gdshader`

**用途**：黄昏/晨光斜射光束与光束里的微尘。形状来自作者遮罩，不是体积光模拟。  
**节点**：`LightRig/Sunbeam`（`TextureRect`），全场景最多 **1** 道。无可见形体时关闭节点。  
**Render mode**：`unshaded, blend_add`。  
**禁止**：Fresnel、`NORMAL`、`VIEW`、深度重建。

#### Uniform 表

| 名称 | 类型 / hint | 默认 | 范围 | 含义 |
| --- | --- | --- | --- | --- |
| `beam_mask` | `sampler2D` `filter_linear, repeat_disable` | | | 作者光束形状 R8 |
| `beam_tint` | `vec4` `source_color` | `(1.0, 0.89, 0.72, 1.0)` | | 晨光淡金 / 黄昏蜜橘由 `SceneLook` 改 |
| `beam_strength` | `float` `hint_range(0,0.35)` | `0.16` | `0–0.35` | 夜景更低 |
| `dust_amount` | `float` `hint_range(0,1)` | `0.35` | | 微尘 |
| `dust_speed` | `float` `hint_range(0,0.4)` | `0.08` | | 尘漂移 |
| `modulate_amp` | `float` `hint_range(0,0.05)` | `0.04` | `0.03–0.05` | 慢呼吸，对应审计 3–5% |
| `night_cap` | `float` `hint_range(0,0.28)` | `0.18` | | 夜景 alpha 上限 |
| `light_phase` | `int` `hint_range(0,4)` | `4` | | 0 夜 … 4 晨 |
| `reduced_motion` | `bool` | `false` | | 停尘与呼吸 |

#### 复杂度上限

| 项 | 上限 |
| --- | --- |
| 纹理采样 | `beam_mask` 1 + 可选尘噪声 1，合计 `<= 2` |
| 屏幕/深度采样 | **0** |
| 光束数量 | `<= 1` |
| 调制幅度 | `<= 5%` |
| alpha | 夜 `<= night_cap`，其它相位 `<= 0.35` |
| 全屏光束 | **禁止**；必须被 mask 裁在窗/门斜光内 |

#### 实现要点

1. `shape = texture(beam_mask, UV).r`。
2. 纵向软边用 UV，不用 3D Fresnel：`fade = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y))`。
3. 尘：`hash21(floor(UV * 80.0) + floor(TIME * 8.0))` 阈值出稀疏亮点，再乘 `shape`。
4. `light_phase == 0` 时 `beam_strength` 再乘 `0.45`，避免雨夜出现假晨光。
5. `reduced_motion` 时尘与呼吸停止，保留静态光束。

参考片元骨架：

```glsl
shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D beam_mask : filter_linear, repeat_disable;
uniform vec4 beam_tint : source_color = vec4(1.0, 0.89, 0.72, 1.0);
uniform float beam_strength : hint_range(0.0, 0.35) = 0.16;
uniform float dust_amount : hint_range(0.0, 1.0) = 0.35;
uniform float dust_speed : hint_range(0.0, 0.4) = 0.08;
uniform float modulate_amp : hint_range(0.0, 0.05) = 0.04;
uniform float night_cap : hint_range(0.0, 0.28) = 0.18;
uniform int light_phase : hint_range(0, 4) = 4;
uniform bool reduced_motion = false;

void fragment() {
	float t = reduced_motion ? 0.0 : TIME;
	float shape = texture(beam_mask, UV).r;
	float fade = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	float breath = 1.0 + modulate_amp * sin(t * 0.7);
	float dust = step(0.965, hash21(floor((UV + vec2(0.0, -t * dust_speed)) * 80.0)));
	float a = shape * fade * beam_strength * breath;
	a += dust * dust_amount * shape * 0.12;
	float cap = (light_phase == 0) ? night_cap : 0.35;
	COLOR = vec4(beam_tint.rgb, clamp(a, 0.0, cap));
}
```

`hash21` 需在本文件内定义。

---

### 3.6 `diegetic_warm_rim.gdshader`

**用途**：当前焦点物件的局部暖边。只挂在被悬停/按下/键盘焦点的那一件上。  
**节点**：物件 `Sprite2D` 的材质；或物件上方一张同尺寸 rim 精灵。  
**Render mode**：`unshaded, blend_mix`。  
**禁止**：全物件同时脉冲；禁止红光标；禁止教程描边框。

#### Uniform 表

| 名称 | 类型 / hint | 默认 | 范围 | 含义 |
| --- | --- | --- | --- | --- |
| `response_mask` | `sampler2D` `filter_linear, repeat_disable` | | | 作者边缘遮罩 R8，物件内 0、轮廓 1 |
| `response_amount` | `float` `hint_range(0,1)` | `0.0` | | 0 静息，悬停 `0.45`，按下 `0.70`，自教峰值 `0.55` |
| `response_tint` | `vec4` `source_color` | `(0.95, 0.71, 0.43, 1.0)` | | 灶台琥珀 |
| `rim_power` | `float` `hint_range(0.6,3.0)` | `1.4` | | 边缘收束 |
| `warm_fill` | `float` `hint_range(0,0.25)` | `0.08` | | 物件内部极轻暖，不洗白 |
| `breath` | `float` `hint_range(0,1)` | `0.0` | | 自教时由脚本从 0→1→0 |
| `reduced_motion` | `bool` | `false` | | 自教改为静态暖边，不呼吸 |

#### 复杂度上限

| 项 | 上限 |
| --- | --- |
| 纹理采样 | `TEXTURE` 1 + `response_mask` 1 |
| 屏幕采样 | **0** |
| 同时激活物件 | **1** |
| 脉冲频率 | 自教一次 `0.9 s`，闲置 8 s 后再一次，之后停 |
| 亮度增益 | 轮廓加法 `<= 0.22`，避免 `oversat_px` 破线 |

#### 实现要点

1. 先采样原图 `vec4 base = texture(TEXTURE, UV)`，`base.a < 0.02` 则输出透明。
2. `rim = pow(texture(response_mask, UV).r, rim_power) * response_amount`。
3. `COLOR.rgb = mix(base.rgb, base.rgb + response_tint.rgb * rim, 1.0)`，再 `clamp`。
4. 脚本负责：焦点进入时 tween `response_amount`；离开归零。着色器不读输入。
5. 手机可用偏冷 tint，其余物件统一琥珀。同一时刻仍只亮一件。

参考片元骨架：

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D response_mask : filter_linear, repeat_disable;
uniform float response_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 response_tint : source_color = vec4(0.95, 0.71, 0.43, 1.0);
uniform float rim_power : hint_range(0.6, 3.0) = 1.4;
uniform float warm_fill : hint_range(0.0, 0.25) = 0.08;
uniform float breath : hint_range(0.0, 1.0) = 0.0;
uniform bool reduced_motion = false;

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float mask = texture(response_mask, UV).r;
	float pulse = reduced_motion ? 1.0 : (0.85 + 0.15 * breath);
	float rim = pow(clamp(mask, 0.0, 1.0), rim_power) * response_amount * pulse;
	vec3 col = base.rgb + response_tint.rgb * rim * 0.22;
	col = mix(col, col * vec3(1.04, 1.02, 0.98), warm_fill * response_amount);
	COLOR = vec4(col, base.a);
}
```

---

### 3.7 `cinema_warm_grade.gdshader`

**用途**：全画幅暖感成片。轻暗角 + 细颗粒 + 极轻暖抬。位于艺术层之上、字幕/UI 之下。  
**节点**：`CinemaGrade/GradeRect`（`ColorRect`），`mouse_filter = IGNORE`。  
**Render mode**：`unshaded, blend_mix`。  
**本文件是旧 `film_vignette_grain.gdshader` 的 v9 升级**：默认暗角从 `0.22` 降到 `0.08`，染色改为暖灰褐，禁止把四角压黑。

#### Uniform 表

| 名称 | 类型 / hint | 默认 | 范围 | 含义 |
| --- | --- | --- | --- | --- |
| `vignette_strength` | `float` `hint_range(0,0.16)` | `0.08` | 硬上限 `0.16` | 暗角 |
| `grain_amount` | `float` `hint_range(0,0.012)` | `0.008` | 硬上限 `0.012` | 颗粒 |
| `warm_lift` | `float` `hint_range(0,0.08)` | `0.03` | | 中间调暖抬 |
| `warm_tint` | `vec4` `source_color` | `(0.42, 0.34, 0.28, 1.0)` | | 暖灰褐，禁止深棕黑 |
| `center_safe_radius` | `float` `hint_range(0.3,0.9)` | `0.55` | | 字幕安全区颗粒减弱 |
| `exposure` | `float` `hint_range(0.92,1.08)` | `1.0` | | 相位曝光补偿 |
| `reduced_motion` | `bool` | `false` | | 颗粒时间锁定 |
| `grade_enabled` | `bool` | `true` | | 低端机关闭时输出透明 |

#### 复杂度上限

| 项 | 上限 |
| --- | --- |
| 纹理采样 | **0**（含屏幕） |
| 邻域采样 | **0** |
| 全屏 pass | 全场景 `<= 1` |
| 颗粒步进 | `24 fps`：`floor(TIME * 24.0)` |
| 暗角 | 默认 `0.08`，任何相位 `<= 0.16` |
| UI | 本层 `CanvasLayer = 10`，字幕在 `30`，颗粒不得盖字 |

#### 实现要点

1. 用 `UV` 算径向暗角，暗角只落在画面外圈 `25%`。
2. 颗粒用像素 hash，中心安全半径内振幅 `× 0.25`。
3. `reduced_motion` 时 hash 时间参数为 0。
4. 输出是半透明罩，不是把背景乘死。alpha 上限 `0.22`。
5. 禁止在本 shader 做色相分离、模糊、CRT、bloom。

参考片元骨架：

```glsl
shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform float vignette_strength : hint_range(0.0, 0.16) = 0.08;
uniform float grain_amount : hint_range(0.0, 0.012) = 0.008;
uniform float warm_lift : hint_range(0.0, 0.08) = 0.03;
uniform vec4 warm_tint : source_color = vec4(0.42, 0.34, 0.28, 1.0);
uniform float center_safe_radius : hint_range(0.3, 0.9) = 0.55;
uniform float exposure : hint_range(0.92, 1.08) = 1.0;
uniform bool reduced_motion = false;
uniform bool grade_enabled = true;

float hash_u(vec2 p, float t) {
	return hash21(p + vec2(t * 17.0, t * 9.0));
}

void fragment() {
	if (!grade_enabled) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p) / 1.41421356;
		float v = smoothstep(0.75, 1.0, r);
		v *= v * (3.0 - 2.0 * v);
		float vig_a = v * vignette_strength;
		float step_t = reduced_motion ? 0.0 : floor(TIME * 24.0);
		float g = hash_u(floor(FRAGCOORD.xy), step_t) - 0.5;
		float w = mix(0.25, 1.0, smoothstep(center_safe_radius, center_safe_radius + 0.3, length(p)));
		float grain = g * grain_amount * w;
		float ga = abs(grain);
		vec3 gcol = grain >= 0.0 ? vec3(0.98, 0.95, 0.90) : warm_tint.rgb;
		float a = clamp(vig_a + ga + warm_lift * 0.15, 0.0, 0.22);
		vec3 col = (warm_tint.rgb * vig_a + gcol * ga + vec3(warm_lift) * 0.35) / max(a, 0.0001);
		col *= exposure;
		COLOR = vec4(col, a);
	}
}
```

`hash21` 需在本文件内定义。`if (!grade_enabled)` 是 uniform 分支，允许。

---

## 4. 场景挂载与互斥

| 场景 | 玻璃 | 蒸汽（最多 2） | 光束 | 成片 |
| --- | --- | --- | --- | --- |
| 末班车 | `rain_window_25d`（车窗，不擦） | 无 | 无 | `cinema_warm_grade` |
| 便利店 | `condensation_wipe`（`rain_amount` 可 `>0`） | 饭团加热后 1 | 无 | 同上 |
| 楼道门 | 无 | 保温袋 1 | 无 | 同上 |
| 雨夜书桌 | 可擦则 `condensation_wipe`，否则 `rain_window_25d` | 碗或杯 1 | 无 | 同上 |
| 停电楼道/粥摊 | 无 | 粥锅 1 | 无 | 同上 |
| 黄昏厨房 | 无 | 锅 + 壶，合计 `<=2` | 可选 1 道黄昏斜光 | 同上 |
| 晨光开窗 | 无 | 杯 1 | 1 道晨光束 | 同上 |

`diegetic_warm_rim` 不占上表名额，但同时只激活 1 件。

`SceneLook` 写入：`rain_amount`、`fog_amount`、`steam_amount`、`beam_strength`、`light_phase`、`reduced_motion`。物件脚本只写自己的状态与 `response_amount`。

---

## 5. Stage 2 验收清单

### 5.1 物件

- [ ] 16 个 `prop_id` 全部有独立透明 PNG，状态图同画布同 pivot。
- [ ] 每件至少 3 个视觉状态；接触阴影独立。
- [ ] 剪影碰撞，拖拽时视差冻结。
- [ ] 1 秒自教无文字；闲置提示最多一件。
- [ ] 减弱动态下状态切换仍可读。
- [ ] 无烘焙汉字、无假中文、无字块。

### 5.2 着色器

- [ ] 六个文件第一行均为 `shader_type canvas_item;`。
- [ ] 源码中无 `NORMAL`、`VIEW`、`ALBEDO`、`EMISSION`。
- [ ] 仅 `condensation_wipe.gdshader` 含 `hint_screen_texture`。
- [ ] Compatibility 与 Mobile 编译日志零 `SHADER ERROR`，画面零洋红。
- [ ] 玻璃后只有一次 RECT `BackBufferCopy`。
- [ ] 蒸汽 `<= 2` 精灵，光束 `<= 1`，成片 pass `<= 1`。
- [ ] 暗角默认 `0.08`，颗粒 `<= 0.012`，UI 在成片之上。
- [ ] 实机帧仍过亮度三门禁。

### 5.3 建议文件清单

```text
res://shaders/v9/rain_window_25d.gdshader
res://shaders/v9/condensation_wipe.gdshader
res://shaders/v9/warm_steam_rise.gdshader
res://shaders/v9/sunbeam_dust_25d.gdshader
res://shaders/v9/diegetic_warm_rim.gdshader
res://shaders/v9/cinema_warm_grade.gdshader
res://assets/cinema/props/prop_<name>_<state>_512.png
res://assets/cinema/vfx/vfx_steam_noise_256.png
res://assets/cinema/vfx/vfx_glass_mask_<scene>.png
```

---

## 6. 与旧文档的文件名对照

Stage 2 以**本文文件名**落盘。其它文档里的旧称只作别名，禁止再生成第三套。

| 本文（规范名） | `03_godot_visual_pipeline.md` | `tech/01_stage2_godot_module_map.md` | 审计 §8.2 |
| --- | --- | --- | --- |
| `rain_window_25d.gdshader` | `rain_glass_2d` | （并入玻璃） | `rain_glass_2d` |
| `condensation_wipe.gdshader` | `condensation_2d` | `canvas_glass_rain_condensation` | `condensation_2d` |
| `warm_steam_rise.gdshader` | `warm_steam_2d` | `canvas_atmos_warm_steam` | `warm_steam_2d` |
| `sunbeam_dust_25d.gdshader` | `light_shaft_2d` | `canvas_light_shaft` | `light_shaft_2d` |
| `diegetic_warm_rim.gdshader` | `prop_response_2d` | `canvas_prop_response` | `prop_response_2d` |
| `cinema_warm_grade.gdshader` | `film_vignette_grain_2d` | `canvas_atmos_film_vignette_grain` | `film_vignette_grain_2d` |

算法可从 `unruly_words/shaders/` 的 spatial 版本移植，输出与内建变量必须按本文改写。

---

**Deliverable:** `/home/dianrobot/pkson/docs/reboot_v9/art/05_props_and_shaders_spec.md`

**Summary:** 锁定 16 件当代中国日常触感物件（状态图、透明 PNG、手势、重量反馈、无文字 1 秒自教）以及 6 支 Godot 4.8 `shader_type canvas_item` 着色器（精确 uniform 表、采样/尺寸上限、双后端零洋红红线）。玻璃只允许 condensation 读一次屏；蒸汽、光束、暖边、成片均按 2.5D 舞台预算封顶，供 Stage 2 一次实现。
