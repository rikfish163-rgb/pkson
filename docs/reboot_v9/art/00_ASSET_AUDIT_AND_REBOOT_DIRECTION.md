# PKSON Reboot v9 · 美术资产审计与当代中国温暖现实主义视觉总纲
> **Document Role**: Visual Source of Truth & Asset Keep/Retire/Create Audit (Art Bible v9.0)  
> **Owner**: `art-lead` (Art Direction · UX Lens · Technical Art Lens)  
> **Engine & Stack**: Godot 4.8 (`gl_compatibility`, Linux/Windows/Android) + Blender 4.5.18 LTS + `gflow` (Banana 3 Painterly-Realist Layer Pipeline) + Custom Godot 4.8 Shaders  
> **Visual Mandate**: 彻底废除 `unruly_words` 的“漆黑虚空木桌 + 白色活字木块 + 塑料玩具房”外观，全面转向**温暖、克制、富有当代中国烟火气的现实主义电影画境**。

---

## 0. 执行摘要（Decisive Visual Strategy）

1. **核心诊断（实测证据）**：`unruly_words` v8 的视觉割裂源于“封面水彩插画承诺温暖现实，实机瞬间坠入 72.7% 死黑像素的暗红木桌虚空”。在 Godot `gl_compatibility` 无全局光照（GI）环境下，深色胡桃木 PBR 材质遇光只产生油腻高饱和红斑（`oversat_px` 飙升至 `28.1%`），叠加纯白词块、欧美巴洛克雕花镜与塑料小冰箱，彻底摧毁了中国日常的亲密感与人味。
2. **决断性视觉转向**：采用 **「2.5D 当代中国电影感手绘现实主义多层舞台 + 精选哑光触感 3D/2.5D 特写物件 + Godot 4.8 实时光气着色器」** 架构。以仓库现有 [portrait.jpg](file:///home/dianrobot/pkson/assets/textures/route1/portrait.jpg) 与 [polaroid_01_noodles.png](file:///home/dianrobot/pkson/unruly_words/assets/textures/editorial_2d/polaroid_01_noodles.png) 的水彩/水粉电影现实主义质感为 **唯一风格北极星**。
3. **五处真实当代中国生活空间**：走出封闭黑暗书桌，以 **雨后老小区阳台 → 末班车地铁口/雨夜公交站 → 深夜便利店窗边 → 烟火气旧厨房 → 暖灯家常餐桌** 承载「爱自己 / 理解爱 / 被人爱 / 爱别人」四重情绪推进。
4. **资产处置结论**：保留全部 **532 条真人多龄中文/粤语原声**、现有高质感水彩插画/纸纹/印章、5 支核心光气着色器与写实拟音 Foley；彻底退役全部词块/句轨/红光标/漆黑书桌/巴洛克镜/塑料冰箱/Kenney 塑料按钮。

---

## 1. 旧版 `unruly_words` v8 视觉尸检报告（Empirical Forensic Audit）

以下诊断均基于直接目视检查实机截图（[live_01_title.png](file:///home/dianrobot/pkson/build/v8_live_playtest/live_01_title.png)、[live_03_lvl01_board.png](file:///home/dianrobot/pkson/build/v8_live_playtest/live_03_lvl01_board.png)、[live_06_int01_window_ritual.png](file:///home/dianrobot/pkson/build/v8_live_playtest/live_06_int01_window_ritual.png)、[live_08_journal_live_commit.png](file:///home/dianrobot/pkson/build/v8_live_playtest/live_08_journal_live_commit.png)、[live_09_finale_receipt.png](file:///home/dianrobot/pkson/build/v8_live_playtest/live_09_finale_receipt.png)、[06_phase_morning.png](file:///home/dianrobot/pkson/build/v8_gallery/06_phase_morning.png)、[09_quad_kitchen.png](file:///home/dianrobot/pkson/build/v8_gallery/09_quad_kitchen.png)、[10_quad_shelf.png](file:///home/dianrobot/pkson/build/v8_gallery/10_quad_shelf.png)、[contact_sheet.png](file:///home/dianrobot/pkson/build/v8_gallery/contact_sheet.png)）及量化审计报告 [audit_report.json](file:///home/dianrobot/pkson/build/v8_gallery/audit_report.json)。

### 1.1 七大结构性视觉病灶

| # | 视觉病灶 | 实测截图与量化证据 | 破坏的体验本质 |
| :-: | :--- | :--- | :--- |
| **F1** | **货不对板的风格断裂（封面手绘 → 实机黑洞）** | `live_01_title.png` 是柔和温暖的水彩窗景与热汤面；进入 `live_03_lvl01_board.png` / `02_phase_night.png` 后骤变为 `lum_mean = 0.0491`、`lum_p50 = 0.0023`（中位像素仅 0.2% 亮度）、`dark_pixel_ratio = 72.7%` 的死黑深渊。 | 第一秒即打破“温暖陪伴”的心理预期，让玩家产生冰冷、压抑的疏离感。 |
| **F2** | **暗红木 + 无 GI = 油腻焦肉高饱和过曝** | `gl_compatibility` 无漫反射弹射光。随着光照阶段推进，深胡桃木桌面（`wood_table_001`）与暗红皮垫（`brown_leather`）并未变亮变暖，反而被点光源烤成刺眼血红反光：`audit_report.json` 连续 5 张相位图触发 `saturation_overexposure`（`03_lamp 6.6%` → `04_overcast 20.1%` → `05_dusk 25.9%` → `06_morning 28.1%`，`lit_sat_mean = 0.71–0.78`），同时中位亮度仍被死死压在 `0.0037–0.0187`。 | 即使到了“第 25 天晨光”（`06_phase_morning.png`），桌面依旧像涂了清漆的黑焦煤炭，感受不到丝毫清晨的轻盈。 |
| **F3** | **白词块拼字棋盘隐喻（冷硬玩具感）** | `live_03_lvl01_board.png` 俯拍视角下，纯白矩形木块（`lum_p95 = 0.92–1.0`）与 `0.003` 黑桌形成 `21.0:1` 极硬对比，正中戳着一根乐高式发光红柱（`cursor_red.glb`）。 | 视觉第一读感是“汉字拼词益智桌游 / 考题板”，而非“走近一个真实普通人的生活”。 |
| **F4** | **跨文化素材混搭与塑料微缩模型感** | `09_quad_kitchen.png` 中无纹理薄荷绿倒角方盒（`mini_fridge.glb`）像 Playmobil 塑料玩具，立在纯色棕色平板上；`live_06_int01_window_ritual.png` 与 `10_quad_shelf.png` 出现**维多利亚欧式金边雕花镜**（`ornate_mirror_01`）、圆柱管状白窗帘（`window_frame.glb`）、纯黑方块配黄灯格的简笔画夜空（`courtyard.gdshader`），地面无踢脚线、道具无接触阴影（AO）。 | 空间缺乏生活物理说服力，像未烘焙的早期 3D 样板盒，完全没有中国当代居住痕迹。 |
| **F5** | **全剧“无人化”导致情感失温** | 仓库里其实已有极具生命力的当代中国女性半身水彩肖像 [portrait.jpg](file:///home/dianrobot/pkson/assets/textures/route1/portrait.jpg)，但旧版实机全程把“人”抹去，只留空荡黑桌与漂浮红光标。 | 玩家缺乏眼神、姿态与衣褶带来的同理心锚点，难以代入多龄段普通人的真实处境。 |
| **F6** | **UI 堆叠轰炸与软件弹窗打断沉浸** | `live_03_lvl01_board.png` 顶部堆叠 4 层文字 + 左上日期条 + 右上声景气泡 + 底部 6 个操作按钮 + 最底 4 象限 Tab；`live_06_int01_window_ritual.png` 直接在雨窗正中弹出巨大米白进度条对话框（`81% [按住感受这一刻]`）；`live_09_finale_receipt.png` 像后台配置表单（复选框、输入框、`DESK-0K73` 编号）。 | 把细腻的“擦开窗雾”变成填进度条、把终幕余韵变成 SaaS 导出面板。 |
| **F7** | **五幕光影趋同（无情绪温度递进）** | 对比 [contact_sheet.png](file:///home/dianrobot/pkson/build/v8_gallery/contact_sheet.png) 的 02–06 号图：雨夜、台灯、阴天、黄昏、晨光五帧构图和主色调几乎雷同，只有窗缝一小条变色，完全没有“从孤单发冷到烟火暖心”的视觉呼吸。 | 玩家无法仅凭画面色温与空间变化，感受到“爱自己 → 理解爱 → 被人爱 → 爱别人”的成长。 |

### 1.2 反向对照：仓库里已验证“有效且动人”的视觉基因

直接目视检查 [portrait.jpg](file:///home/dianrobot/pkson/assets/textures/route1/portrait.jpg)、[polaroid_01_noodles.png](file:///home/dianrobot/pkson/unruly_words/assets/textures/editorial_2d/polaroid_01_noodles.png)、[polaroid_03_sunset_tea.png](file:///home/dianrobot/pkson/unruly_words/assets/textures/editorial_2d/polaroid_03_sunset_tea.png)、[polaroid_04_morning_sprout.png](file:///home/dianrobot/pkson/unruly_words/assets/textures/editorial_2d/polaroid_04_morning_sprout.png) 证明：
- **水彩/水粉肌理 + 电影级暖冷补色**（雨夜青蓝冷窗 × 2700K 台灯/热汤暖琥珀）能瞬间击中情绪；
- **温润中灰暗部**（暗部为青灰/暖棕灰，而非纯黑）让画面松弛透气；
- **具象中国日常小物**（粗瓷面碗配木筷溏心蛋葱花、牛皮纸盒草莓配热茶、晨光窗台嫩芽与钢笔、毛衣质感与微湿碎发）自带天然的真实感与温度。

---

## 2. 现有全量资产审计矩阵（KEEP / RETIRE / CREATE）

审计范围覆盖 `/home/dianrobot/pkson/assets/`、`/home/dianrobot/pkson/unruly_words/assets/`、`/home/dianrobot/pkson/shaders/`、`/home/dianrobot/pkson/unruly_words/shaders/` 与 `/home/dianrobot/pkson/tools/`。

### 2.1 KEEP（直接复用或轻度调参复用）

| 资产类别 | 具体路径 | 实测规格 / 许可 | v9 复用方式与改造要求 |
| :--- | :--- | :--- | :--- |
| **真人语音库（核心宝藏）** | `assets/audio/voices/{01_child..07_cantonese}/` + `manifest.json` | 532 条真人中文/粤语 24kHz WAV（Apache-2.0 / CC0） | 全量保留，交由 `@voice-audio-lead` 建立多龄段角色声库与空间声场映射。 |
| **风格北极星 2D 插画** | `assets/textures/route1/portrait.jpg`<br>`assets/textures/route1/journal_{spread,left,right}.jpg` | 高质感水粉写实人物肖像 & 水彩手账内页 | `portrait.jpg` 定为全项目人物绘本电影风 Style Anchor；`journal_*` 用于回忆册/信笺留白页。 |
| **水彩纪念卡片与纸品肌理** | `unruly_words/assets/textures/editorial_2d/polaroid_0{1..4}_*.png`<br>`paper_cotton_tile.png`、`journal_endpaper_art.png`<br>`note_doodle_{noodles,plant,soup,umbrella}_alpha.png`<br>`postmark_stamp_alpha.png`、`wax_seal_emblem{_alpha,_height}.png` | 768×768 / 1024×1024 / 1200×900 PNG（已过和谐度校验） | 保留作为**手账/信物回忆贴片**与纸面触感底纹；注意剔除旧版 `title_hero_art.png`（含旧词块）与旧色板图。 |
| **中文字体资产** | `unruly_words/assets/fonts/PaperDesk.ttf` + `OFL.txt` | 1.89 MB 衬线中文字体（OFL 商用合规） | 保留用于**标题、信笺、章节名与回忆手账正文**；需新增一款人文黑体用于电影底字幕与老年高可读 UI。 |
| **光气动态着色器（5 支）** | `unruly_words/shaders/warm_steam.gdshader`<br>`rain_window.gdshader`<br>`light_shaft.gdshader`<br>`mirror_fog.gdshader`<br>`film_vignette_grain.gdshader` | Godot 4.8 GL Compatibility 验证通过 | **保留并调参升级**：① `warm_steam` 适配 2D/3D 热面/砂锅/关东煮蒸汽；② `mirror_fog` 去除拱形欧式镜裁切，改为通用矩形窗雾/镜雾擦拭；③ `film_vignette_grain` 降低暗角强度 `0.22 → 0.08` 且改为暖灰褐底色，严禁压黑四角。 |
| **动态配乐与生活拟音** | `unruly_words/assets/audio/music/L0..L3.ogg`<br>`audio/ambient/{rain_night,room_warm,morning_breeze,overcast,dusk}_loop.ogg`<br>`audio/sfx_ogg/` 中非词块生活 Foley（约 26 条：煮汤、倒茶、雨滴、擦雾、翻页、掰筷子、放手机、微波炉、钥匙串、冰箱贴、纸张展开等） | 24kHz OGG，自研 CC0 无版权风险 | 保留 4 层动态原声与全部真实生活 Foley，与新 5 大场景一一挂载。 |
| **浅色/暖色 PBR 与天空盒（限 3D 道具特写）** | `assets/hdris/{belfast_sunset,kloofendal_misty_morning,cayley_interior}_1k.hdr`<br>`assets/textures/{beige_wall_001,rough_linen}/` | Poly Haven 1k CC0 | 仅用于局部 3D 交互道具特写（如手持热碗、翻开信纸）的柔和环境补光与哑光材质。 |
| **精选可救活 3D 静物（有条件复用）** | `unruly_words/assets/models/{noodle_bowl,mug_warm,potted_plant,paper_note,phone_facedown,strawberry_box,book_stack,cardboard_box}.glb` | glTF 2.0 `.glb`（CC0 / 自建） | **严禁直接裸放于暗黑 PBR 场景**。仅可在“特写手部/物件交互微镜头”中复用，且必须替换材质为 **哑光水粉感 Roughness >= 0.72 + 暖色 Rim Light / 烘焙 AO 贴图**，消除塑料油光。 |
| **本地美术工具链** | `tools/{img2pbr.py,blender_normalize_glb.py,optimize_glb.sh,fetch_polyhaven.py}`<br>本机已安装 `godot 4.8`、`blender 4.5.18 LTS`、`gflow`、`gltfpack`、`gltf-transform` | 实测全部可执行 | 全量保留，作为 v9 2.5D 分层渲染 + Blender 轻体块透视打底 + `gflow` 风格化重绘管线底座。 |

### 2.2 RETIRE（永久废除，严禁带入 Reboot v9）

| 退役类别 | 具体资产清单 | 退役理由（直接对应尸检病灶） |
| :--- | :--- | :--- |
| **全部词块与桌游机构** | `models/{desk,type_block,sentence_rail,cursor_red,enter_key,printer,stamp}.glb` | 绑定已废除的“字不听话”拼字棋盘玩法与黑洞大木桌（F1/F3）。 |
| **旧版封面与黑桌色板** | `editorial_2d/title_hero_art.png`、`art_bible_moodboard_5acts.png`、`art_bible_ui_icons.png` | 封面含旧词块与粉色键帽；色板固化暗黑桌游框架；图标为简笔画双色贴纸风，与电影写实冲突。 |
| **词块与简笔画夜空着色器** | `shaders/{ink_strike,magnetic_thread,reversible_trace,courtyard}.gdshader` | 前三者属旧文字删除线机制；`courtyard.gdshader` 渲染出黑色矩形楼房+黄色方块像素格，破坏现实主义（F4）。 |
| **文化违和与玩具塑料 3D 模型** | `models/{ornate_mirror,mini_fridge,window_frame,keepsake_shelf,lamp,alarm_clock,cat_figurine,takeout_bag}.glb`<br>`assets/models/{ornate_mirror_01,desk_lamp_arm_01,alarm_clock_01,wooden_table_02,decorative_book_set_01}` | 维多利亚金框镜、Playmobil 薄荷塑料冰箱、僵硬管状窗帘、黑棺材书架、欧美老式双铃闹钟（F4）。 |
| **吞光深色 PBR 贴图与暗黑夜空** | `textures/{wood_table_001,brown_leather}`、`external/polyhaven/dark_wood_diff_1k.jpg`、`hdris/dikhololo_night_1k.hdr` | 造成 `72.7%` 死黑像素与 `28.1%` 暗红油腻过曝的罪魁祸首（F1/F2）。 |
| **通用低幼 UI 贴图包** | `external/ui_selected/{button_grey,button_red,button_yellow,panel_grey}.png` | Kenney 通用塑料游戏按钮，与电影字幕质感格格不入（F6）。 |
| **卡通/桌游音效与单条旧语音** | `unruly_words/assets/sfx/{boing,crack,key_slam,screech,slam_confetti,thud,unlock}.wav`<br>`sfx_ogg/foley_{wood_tile_*,bolt_*,corral_net_latch,enter_key_slam,tile_flee_scuttle,thread_*,wedge_*,cursor_pulse_lv}.ogg`<br>`audio/curated_voices/rain_forecast.ogg` | 弹跳/敲木牌/机械键撞击音效属玩具拼字残留；旧天气单条语音由 532 真人声库全面取代。 |

### 2.3 CREATE（v9 新增美术资产核心清单与优先级）

| 优先级 | 资产组 | 数量与规格 | 制作管线 |
| :---: | :--- | :--- | :--- |
| **P0** | **主视觉封面 Key Art（无文字干净底图）** | 1 套（3 层景深分离：窗外雨夜老小区 / 室内暖灯与一碗热面 / 前景桌沿与温润光斑，1920×1080 PNG） | Blender 透视白模构图 → `gflow` 写实水粉渲染 → 分层抠像与手修边缘 |
| **P0** | **5 大当代中国生活场景 2.5D 多层舞台** | 5 组场景 × 每组 4 景深层（`sky` / `bg` / `mid` / `fg`）+ 每场景 2 档光影变体（冷暖过渡），1920×1080 / 2200×1080（留视差安全边） | Blender 1:1 透视灰盒出 Depth/Clay 图 → `gflow` 统一风格提示词与色板锚定生成 → Python 色彩一致性批校 + Godot Shader 叠装 |
| **P0** | **当代中国多龄段人物半身/情境层（首批核心 6 位）** | 6 位基础原型（疲惫年轻上班族、中学/大学生、温和同辈朋友、母亲/父亲、小区暖心阿姨/阿叔、粤语长辈）× 每位 3–4 种克制微表情（疲倦低眉 / 微怔听见 / 释然浅笑 / 温柔递物），1024×1280 透明底 PNG | 以 `portrait.jpg` 为 Style Ref 通过 `gflow` 统一笔触生成 + 统一人脸光温校准 + 呼吸/眨眼轻动画 |
| **P1** | **场景内可交互触感道具（18–24 件）** | 每处空间 3–5 件高辨识中国日常交互物（如老式保温壶、陶瓷馄饨碗、透明雨伞、便利店关东煮杯、电饭煲/砂锅盖、阳台酸奶杯小葱盆栽、折叠纸条、旧手机屏幕微光、钥匙串、公交卡），512×512 透明 PNG + 高亮暖边遮罩（部分关键件附 Blender 哑光 `.glb` 特写） | Blender 基础轮廓 + `gflow` 同源水粉质感绘制，严格对齐场景透视与光向 |
| **P1** | **电影感极简 UI 与手绘线性图标集** | 12 枚极简单色微笔触图标（声音、麦/静音切换、回忆手账、返回、灯光、触碰提示、保存明信片等，64×64 SVG/PNG）+ 暖纸/墨青半透渐变字幕底栏 NinePatch + 1 款开源人文无衬线 CJK 字体（思源黑体 / 霞鹜文楷） | 矢量/程序化绘制 + 纸纤维微噪点叠层 |
| **P2** | **人口画像分支局部空间变体 & 终幕手写纪念卡** | 3–4 处轻量化场景陈设替换层（学生宿舍书桌角 / 职场租房小桌 / 居家养老阳台椅）+ 4 套对应四重爱意支柱的终幕水彩明信片模板 | 同源景深层局部替换（复用 80% 主场景结构，零美术爆炸） |

---

## 3. Reboot v9 美术圣经（Art Bible · Sections 1–9）

遵循工作室 `art-bible` 规范与三视角审查（Art Director · UX Lens · Technical Art Lens），所有章节均为**可排除错误方案的硬约束**。

### Section 1 · Visual Identity Statement（视觉核心宣言）

> **一语定调（One-Line Visual Rule）**：  
> **“温暖、克制、有呼吸感的当代中国现实主义电影画境——用真实烟火气空间与柔和实用暖光包裹普通人的疲惫，每一帧都像中国温暖现实主义电影的定格，绝不是黑洞里的拼字玩具桌。”**

#### 三大视觉支柱原则（含可执行设计测试 Design Test）

1. **真实烟火气优先于泛化装饰（Grounded Contemporary China First）**
   - **服务叙事支柱**：*爱自己 / 理解爱*（只有先认出“这就是我生活过的中国城市与家”，玩家才不会感到说教或架空）。
   - **Design Test**：当某个背景或道具的造型存在争议时，问“遮掉所有汉字后，中国观众能否在 2 秒内认出这是当代中国日常空间？”——若不能（如欧式雕花镜、美式木屋桌），直接否决，改用铝合金推拉窗、防盗网、白瓷砖灶台、便利店灯箱、保温壶等真实生活肌理。
2. **温润中灰托底，严禁死黑与焦红（Luminous Midtones, Zero Black Voids）**
   - **服务叙事支柱**：*被人爱 / 爱别人*（哪怕在最孤单的雨夜，生活依然留有一盏不刺眼的暖灯和透气空间）。
   - **Design Test**：当夜景氛围与可读性冲突时，严禁通过压黑大面积画面营造“忧郁”；暗部必须保持青灰/暖棕灰中低明度（`RGB >= (32, 42, 54)`），并始终布置至少一处真实的**实用暖光源（Practical Light）**（台灯、便利店窗、油烟机暖灯、公交站灯箱）作为情绪视觉重心。
3. **镜头留白与触感叙事，拒绝棋盘与表单（Cinematic Breath Over Boardgame UI）**
   - **服务叙事支柱**：*零说教、隐式共情、轻盈陪伴*。
   - **Design Test**：当需要呈现玩家选择或互动时，问“这件事能否通过触碰画面里的一件真实物件（端起热碗、撑开伞、擦开窗雾、递过纸巾）配 1–2 行电影底字幕完成？”——只要可以，就绝不弹出模态进度条对话框、绝不堆叠顶部多行说明、绝不把文字做成木块。

---

### Section 2 · Mood & Atmosphere（五阶情绪光影剧本）

每个阶段必须在 **25% 缩略图尺寸下肉眼立辨差异**，彻底根治 v8 五幕雷同的问题。

| 阶段 / 对应状态 | 核心情绪目标 | 光照特征（色温 / 对比 / 时刻） | 氛围关键词（4 词） | 画面能量 | 承载情绪的核心视觉锚点 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Stage 0 · 雨夜微凉**<br>（开场 / 隐式感知） | 疲惫、克制、不被打扰的片刻停顿 | 5600K 雨夜青灰天光 + 局部 2700K 暖灯点光源；中等柔和对比；23:30 深夜 | 潮湿、安静、透气、微凉 | 低·沉静 | 挂满雨珠的铝合金窗外远处万家灯火与反光湿街 |
| **Stage 1 · 灯下安顿**<br>（支柱一：爱自己） | 松开紧绷、允许自己先喘口气 | 2900K 琥珀台灯/便利店暖光扩充至画面 45% 面积，软阴影包裹；低-中对比；深夜至凌晨前 | 温吞、包裹、松弛、踏实 | 低-中·缓舒 | 一碗刚热好冒着实时白气的面条/热豆浆与温暖灯晕 |
| **Stage 2 · 阴天热气**<br>（支柱二：理解爱） | 清醒微痛后的回甘、看见笨拙的善意 | 5200K 柔和阴天漫射白光穿透玻璃与蒸汽 + 3400K 室内暖木/瓷面反光；低对比高通透；雨后阴天/傍晚 | 清澈、柔和、克制、微暖 | 中·流动 | 便利店玻璃或公交站亭内外冷暖光带交界处飘散的热气 |
| **Stage 3 · 烟火黄昏**<br>（支柱三：被人爱） | 被日常稳稳接住、不煽情的踏实归属 | 3100K 斜射蜜橘夕阳 + 2800K 抽油烟机/灶台暖黄灯双暖源；温暖饱满而不艳俗；17:45 傍晚 | 烟火、馥郁、松暖、鲜活 | 中·丰盈 | 灶台砂锅升腾的金边水汽与老厨房白瓷砖上的斜阳 |
| **Stage 4 · 晴朗晨光**<br>（支柱四：爱别人 & 终幕回望） | 轻盈敞亮、自然生出走向他人的余力 | 4600K 通透淡金晨光斜铺桌面 + 淡天青散射阴影；明快清透低饱和；08:15 晴晨 | 敞亮、清朗、温柔、绵长 | 中-轻·舒展 | 餐桌暖光里的两只碗、窗边透光绿叶与空气里缓缓浮动的微尘光束 |

> **给音频组（`@voice-audio-lead`）的视觉情绪对齐注释**：本节仅定义画面情绪（不做音频架构决策）——画面从“隔窗听雨的松弛孤寂”逐步过渡到“热汤蒸汽与人声烟火”再到“清透晨风”，每一阶画面都留有大片静谧留白，以承托真人原声的温度与呼吸感。

---

### Section 3 · Shape Language（造型语言体系）

1. **人物剪影哲学（Grounded Everyday Silhouettes）**：
   - 遵循当代中国普通人的真实头身比（约 6.8–7.2 头身，非二次元大眼锥子脸，非美式夸张卡通）。
   - **缩略图辨识特征**：依靠真实生活穿搭与肩颈姿态区分年龄与角色——例如年轻上班族微垂的针织开衫/通勤包肩带、学生的宽松校服/卫衣连帽、母亲围裙/挽起的袖口、社区长辈的旧棉马甲/提菜帆布袋。轮廓线条柔和略带水粉松弛笔触，严禁锐利锯齿黑描边。
2. **环境建筑几何（Softened Rectilinear Domesticity）**：
   - 以当代中国住宅与街区的**规整功能几何**为骨架（方正老瓷砖、铝合金窗格、防盗网竖条、便利店灯箱长矩形、地铁扶手直线），再以**生活软物**打破冰冷（晾晒的衣物垂褶、塑料袋与陶瓷碗的圆润弧线、阳台绿植枝叶、柔和上升的曲线蒸汽）。
   - **英雄形 vs. 退让形**：所有可交互物件与人物面部采用**柔和有机圆角 + 暖光边缘提亮（Hero）**；背景墙体、窗外楼宇剪影、货架线条采用**低对比柔和边缘与水彩晕染退让（Receding）**。
3. **UI 造型语法（Deliberate Cinema Restraint）**：
   - UI 主动**退居画框边缘**，采用无厚重边框的电影字幕暗墨微渐变条与纸质信笺式圆角卡片（圆角 `6–8px`，极细 `1px` 暖金灰描边），绝不模仿实体木块、金属按钮或拟物进度条。

---

### Section 4 · Color System（色彩系统、情绪色板与色盲安全规范）

#### 4.1 七大核心世界主色（Core Palette & Meaning）

| 色彩角色 | 命名 | Hex | 世界内语义与情感含义 | 占比约束 |
| :--- | :--- | :---: | :--- | :---: |
| **暗部底色（非死黑）** | 雨夜青石 Slate Night | `#263445` | 夜晚、未说出口的疲惫与冷静观察；永远替代纯黑 `#000000` | ≤ 30%（仅夜景） |
| **建筑中性基调** | 老墙米灰 Warm Plaster | `#D8CFC2` | 真实中国居家的墙面、瓷砖、窗纱与生活透气感 | 25%–40% |
| **自然木质中调** | 原木浅橡 Honey Oak | `#B98D62` | 餐桌、筷子、门框、菜板——**彻底取代**旧版暗红胡桃木 | 15%–25% |
| **核心暖光源** | 灶台琥珀 Practical Amber | `#F2B66D` | 台灯、油烟机灯、便利店暖光、热汤温度——代表“安顿与被接住” | 10%–20% |
| **烟火暖accent** | 晚霞陶红 Persimmon Clay | `#C96B4B` | 夕阳余晖、印泥、旧砖、温柔克制的心动（高饱和红仅作极小点缀） | ≤ 6% |
| **生命与晨光辅色** | 窗台嫩青 Sprout Sage | `#7A9E74` | 阳台绿植、葱花、晨间希望——代表“自我恢复与向外生长” | 4%–10% |
| **纸面与高光** | 暖棉宣白 Warm Cotton | `#F6EFE2` | 热气高光、手写便签、晨光窗纸——**严禁使用 `#FFFFFF` 刺眼纯白** | 8%–15% |

#### 4.2 五阶光照色彩脚本与量化硬指标（供 `@qa-director` 写入自动门禁）

| 阶段 | 主环境阴影色 | 实用暖光色 | 辅色/高光 | `lum_mean` 目标 | `dark_pixel_ratio` 上限 | `oversat_px` 上限 | `lit_sat_mean` 上限 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Stage 0 雨夜微凉** | `#263445` | `#ECA961` | `#8FA6BC` | `0.20 – 0.30` | `≤ 15%` | `≤ 2%` | `≤ 0.45` |
| **Stage 1 灯下安顿** | `#343A42` | `#F4BC76` | `#DFD3C1` | `0.28 – 0.38` | `≤ 10%` | `≤ 2%` | `≤ 0.45` |
| **Stage 2 阴天热气** | `#4A5560` | `#E6B882` | `#CDD6DC` | `0.36 – 0.48` | `≤ 6%` | `≤ 2%` | `≤ 0.38` |
| **Stage 3 烟火黄昏** | `#4E3E39` | `#F5B26B` | `#E49764` | `0.38 – 0.50` | `≤ 6%` | `≤ 3%` | `≤ 0.48` |
| **Stage 4 晴朗晨光** | `#6B7A82` | `#FCE8C5` | `#B8D0D6` | `0.48 – 0.65` | `≤ 3%` | `≤ 2%` | `≤ 0.35` |

> **关键对比**：旧版 v8 `02_phase_night` 实测 `dark_pixel_ratio = 72.7%`、`06_phase_morning` `oversat_px = 28.1%`。上述色脚本从源头消灭这两类灾难。

#### 4.3 UI 色彩系统（刻意与画面拉开层级）

- **电影底字幕底条**：`rgba(24, 30, 38, 0.72)` 柔和纵向渐变（上缘透明羽化），字幕正文 `#F8F3E8`（实测对比度 ≥ `11.5:1`，远超 WCAG AA `4.5:1`）。
- **选项轻胶囊（最多 2–3 项）**：常态 `rgba(32, 39, 49, 0.78)` + `1px` `#D8C7AE` 边；悬停/选中态切换为暖棉纸底 `#F5ECE0` + 深墨字 `#24211E` + 左侧 `3px` 琥珀指示条 `#E59A4B`。
- **回忆手账 / 终幕卡片**：沿用暖棉宣纸 `#F7F1E5` + 焦茶墨字 `#2E2722` + 淡褐分割线 `#D8CBB8` + 朱陶重点印记 `#B8543A`。

#### 4.4 色盲安全与冗余提示矩阵（Colorblind Safety — 强制规范）

| 易混淆语义色对 | 风险人群 | 本作语义用途 | 强制非色彩冗余备份（Backup Cue） |
| :--- | :--- | :--- | :--- |
| **陶红 `#C96B4B` / 嫩青 `#7A9E74`** | 红绿色盲（Deuteranopia / Protanopia） | 情绪回暖印记 vs. 新芽/自然状态；取消/退出 vs. 确认动作 | 绝不单靠红绿区分状态。确认/柔和动作配**实心圆角填色 + 明确中文动词**；退出/暂留配**细描边透明底 + 返回箭头图标**；场景可交互物件叠加**呼吸微光双环脉动 + 轻柔拟音反馈**。 |
| **琥珀 `#F2B66D` / 陶红 `#C96B4B`** | 红绿色盲 / 低视力 | 当前焦点物件 vs. 已留痕的纪念物 | 焦点物件呈现**外扩柔和发光轮廓 + 悬停手型/光点图标**；已记录纪念物附加**角标小印章/手账折角图标**。 |
| **青石 `#263445` / 暖紫灰** | 蓝黄色盲（Tritanopia） | 夜景冷静氛围 vs. 室内暖区 | 依靠**显著明度差（ΔL ≥ 0.35）**与**物理光形（窗框斜光束、灯罩光锥、蒸汽粒子）**区分冷暖区域，不依赖纯色相变化。 |

---

### Section 5 · Character Design Direction（人物美术方向）

1. **视觉原型与风格基准**：直接以 [assets/textures/route1/portrait.jpg](file:///home/dianrobot/pkson/assets/textures/route1/portrait.jpg) 为品质下限与笔触锚点——**水粉厚涂与水彩柔边结合的当代中国写实肖像**，皮肤带真实暖环境光透感、眼神清澈有微弱高光、发丝自然松散不僵硬。
2. **多龄段普通人群像（与 532 真人声库一一对应）**：
   - **无模板主角（视点自然映射）**：玩家通过第一/半贴近观察视角感受，屏幕内更多呈现**擦肩而过、同桌对坐、窗边回眸、灶台背影**的真实他人，以及玻璃/水面倒影中克制的自己。
   - **6 类核心年龄/关系辨识规则（一眼区分）**：
     - **童年/少年**：宽大浅色校服/棉质T恤、微圆脸颊、明亮好奇视线；
     - **疲惫年轻上班族**：素色粗针织毛衣/通勤风衣、微微下垂的肩线、眼下淡淡倦意与手边热饮；
     - **温和同辈/朋友**：柔和大地色卫衣或衬衫、微侧身倾听姿态、递物时舒展的手部轮廓；
     - **母亲/父亲**：居家棉质长袖/素色围裙/微卷袖口、眼角细纹与被厨房暖光照亮的侧脸；
     - **老小区长辈 / 粤语阿姨阿叔**：浅灰/藏青针织开衫、微霜鬓角、自然平和的皱纹与端着热碗/拎菜篮的笃定体态。
3. **表情与动态规范（克制微动，拒绝油腻 Live2D）**：
   - 严禁夸张动漫汗滴/大笑/Q版变形。每位角色仅需 **3–4 张高精微表情切换**（平静疲倦 / 轻怔听见 / 眼角带笑 / 低头专注），配合 Godot `2D Sprite/Shader` 驱动的 **极轻微呼吸起伏（振幅 2–3px，周期 4.5s）+ 偶尔自然眨眼 + 环境暖光叠加染色**，避免 3D 恐怖谷人形模型。
4. **景深与背景可读性协同**：
   - 人物位于 2.5D 舞台的 `Mid-Front` 层，边缘自带柔和暖色背光（Rim Glow）且背景层施加轻微景深柔化（Gaussian/Painted Soft Focus），确保人物剪影在复杂厨房/便利店背景前 **1 秒读清**。

---

### Section 6 · Environment Design Language（五大当代中国真实生活空间）

以“**一扇窗与几张日常的桌子/台面**”串联五处当代中国普通人最熟悉的真实空间，每处空间都有明确的建筑细节、陈设密度与**无文字环境叙事**。

#### 6.1 五大核心空间视觉设计表

| 空间名称 | 对应情感支柱 & 时刻 | 标志性当代中国建筑与器物细节（必须出现） | 陈设密度 | 无文字环境叙事（不靠旁白讲故事） |
| :--- | :--- | :--- | :---: | :--- |
| **01 · 雨后老小区阳台**<br>`env_balcony_rain` | **爱自己**<br>（Stage 0 雨夜 → Stage 1 灯下 / Stage 4 晨光） | 银灰色铝合金推拉窗与半旧防盗网剪影、水磨石/旧瓷砖地面、晾衣杆上微湿的衬衫、酸奶盒/陶盆里种着的小葱与绿萝、室内透出的暖黄客厅光与对面居民楼亮着暖灯的窗户。 | 中 | 阳台栏杆搭着未收的湿毛巾、窗台放着一只还剩半杯温水的玻璃杯——无声说明主人的匆忙与终于停下来的瞬间。 |
| **02 · 末班车地铁口 / 雨夜公交站**<br>`env_busstop_night` | **爱自己 → 理解爱**<br>（Stage 0–1 深夜雨幕） | 玻璃雨棚、暖白背光公交站路线灯箱、倒映着琥珀车灯与红绿灯的湿沥青路面、路边隐约飘出热气的豆浆/烤红薯小车暖晕、几把低垂的透明与深蓝雨伞。 | 中-低（重空间透视与雨幕留白） | 雨棚边缘往里收了半步的伞、递给陌生人/同行者的一张纸巾或一杯捂手热豆浆，冷雨夜里的一小块干爽暖光。 |
| **03 · 深夜便利店窗边**<br>`env_convstore_window` | **理解爱**<br>（Stage 1–2 深夜暖窗 / 阴天傍晚） | 蒙着细微水汽的落地橱窗、窄长原木窗边吧台与两把高脚凳、暖柜里整齐的热饮瓶与冒白气的关东煮纸杯、贴着手写特价签的货架背景虚化、窗外雨夜虚化车灯 Bokeh。 | 中-高（背景柔化、前景窗台干净） | 两张高脚凳之间留出的恰好距离、窗玻璃内侧被手指无意擦开的一小片清澈圆窗，看见街景也看见微弱的自己倒影。 |
| **04 · 烟火气旧厨房**<br>`env_kitchen_steam` | **被人爱**<br>（Stage 2–3 阴天热气 → 烟火黄昏） | 带浅灰勾缝的米白正方形墙面瓷砖、不锈钢灶台与抽油烟机下方暖黄小灯、咕嘟冒着实时水汽的小砂锅/煮馄饨汤锅、木质旧菜板与切好的翠绿葱花、酱油瓶与白瓷汤勺。 | 中-高（聚焦灶台与案板核心三角） | 锅边已经摆好的两只碗与一双搭在碗沿的木筷、灶台边贴着褪色的小便签，不用一句“我关心你”，热气和准备好的碗筷就是证据。 |
| **05 · 暖灯家常餐桌**<br>`env_dining_table` | **爱别人 & 终幕回望**<br>（Stage 3 黄昏 → Stage 4 晴朗晨光） | 垂落低矮的暖黄布艺/玻璃小吊灯、浅橡木纹家用木餐桌（非暗黑大书桌）、粗瓷热汤面/馄饨碗、红色或米色老式暖水壶/保温杯、一小盒草莓或桔子、背景阳台的淡青纱帘随晨风微晃。 | 中（桌面留出 40% 干净呼吸面承载手写便签/明信片） | 从开局的一只单人冷面碗，自然演进到终幕晨光里并排的两只温热茶杯、一张压在碗边的小纸条与窗台冒出新叶的盆栽。 |

#### 6.2 纹理哲学（Texture Philosophy）
- **全面弃用高反光写实 PBR 照片贴图作为场景主墙/大桌面**（这是 `gl_compatibility` 下产生塑料油光的根源）。
- 采用 **“水粉肌理 + 纸感细颗粒 + 烘焙柔和环境光遮蔽（Soft Painted AO）”**：画面中木材、瓷砖、织物、皮肤都带有统一的手工笔触呼吸感，远景低笔触细节、近景交互物保留精细材质层次（陶釉颗粒、汤面油花、玻璃水痕、纸张毛边）。

---

### Section 7 · UI/HUD Visual Direction（双视角独立审查）

#### 7.1 Art View（美术视角：电影化无打扰设计）
- **形态定位**：**电影字幕为主、极轻半 diegetic 场景交互为辅**。彻底消除旧版顶部 4 层堆叠文字、右上角持续驻留的声音播报药丸、以及大块白底模态对话框。
- **屏幕空间占位硬红线**：常规探索/对话帧中，HUD 总占比 **`<= 12%`**（仅保留底部极简字幕区与角落 2 个低存在感图标：`回忆手账`、`设置/音量`）。
- **字体层级体系**：
  - **章节 / 标题 / 信笺正文**：`PaperDesk.ttf`（衬线体，传递文学温度与书信质感），字号 `28–40px`（1280×720 基准）。
  - **电影底字幕 & 轻选项**：开源人文无衬线体（推荐 `Source Han Sans SC Regular/Medium` 或 `LXGW WenKai` 评估后二选一，需实测 720p 笔画清晰度），字号 `20–24px`，行距 `1.45×`，**单拍字幕严控 `<= 26` 汉字、最多 2 行**（与 `@qa-director` 字幕防臃肿门禁对齐）。
- **图标与动效手感**：
  - 图标采用 `1.5px` 暖白/墨茶极细单色手绘线框，无硬阴影。
  - UI 动效遵循 **“呼吸与落纸”** 物理节奏：淡入 `0.28s Ease-Out`，淡出 `0.22s Ease-In`，绝无弹跳（Bounce）、闪光或游戏弹窗缩放震动。
- **场景触碰提示（Diegetic Hover）**：当指针/触控接近可交互物件（如热碗、雾窗、纸条），物件轮廓缓缓浮现暖琥珀微光呼吸，并在旁侧轻浮 2–4 字动作微签（如`端起`、`擦开`、`听一听`），不遮挡主体。

#### 7.2 UX Lens View（交互可用性独立审查 — 含冲突显式呈现）
- **交互匹配度检查**：
  - 本作核心体验包含长对话聆听（配合 532 真人语音）、场景物件轻触交互、情绪分支选项与终幕轻载体保存。极简电影字幕完美匹配沉浸叙事，但在 **“多物件同时可交互场景”** 与 **“纯键盘/手柄/无麦克风模式”** 下存在隐蔽性风险。
- **可访问性底线检查（Accessibility Floor）**：
  - **最小字号与缩放**：1280×720 基准下正文不小于 `20px`（长辈大字模式支持一键 `1.25×` 缩放至 `25px`，确保 Android 手机横屏 6 寸屏亦清晰可读）。
  - **对比度红线**：任何文字（含浮动微签、字幕、选项）必须满足 **WCAG AA ≥ 4.5:1**；严禁把细体字直接叠在明亮晨光/热气画面上而无柔和暗墨羽化底衬。
  - **零颜色依赖**：选项选中态与交互物件焦点必须同时具备明度反转 + 左侧竖条/外框图标。
  - **无麦平权 & 键盘可达**：所有可能涉及轻声/呼气/回应的时刻，视觉上均平等呈现纯点击/键盘焦点态，不把麦克风做成红色报错警示；全流程 `Tab / 方向键 + Enter/Space` 可顺序遍历每个交互物件与选项。
  - **防眩晕**：提供“减弱动态（Reduced Motion）”开关，开启后关闭 2.5D 视差摆动与镜头缓慢呼吸、保留静态清晰景深与柔和淡入淡出。
- **【显式冲突声明：Art vs. UX 权衡（供制作人/Coordinator 确认）】**
  - **冲突 1（场景隐性交互 vs. 发现性）**：Art View 希望常态隐藏所有交互提示以保电影纯净；UX View 警告老年人或首次玩家可能在静谧画面中不知该点哪里。  
    → **建议折中（推荐默认）**：进入新场景 `2.5s` 后，关键可交互物件自动轻闪一次极柔和的琥珀微晕（或随蒸汽/灯光自然吸引视线），若玩家 `8s` 无操作再浮现极简微光点提示，同时保留“常显温和提示点”无障碍开关。
  - **冲突 2（电影底字幕无框透明美感 vs. 晴朗晨光阶段对比度）**：Art View 倾向极淡渐变底条；UX View 指出 Stage 4 晴朗晨光桌面亮度高达 `0.65`，极淡阴影会令浅色字幕跌破 `4.5:1`。  
    → **建议折中（推荐默认）**：底条采用**自适应场景亮度墨青羽化衬底**（暗景 `alpha = 0.62`，晨光亮景自动平滑提升至 `alpha = 0.80`），兼顾电影美感与全阶段 WCAG AA 硬达标。

---

### Section 8 · Asset Standards & Production Pipeline（双视角：美术规范 × 技术美术约束）

#### 8.1 Art View（美术资产规格与命名规范）
1. **严格命名规范（全仓库统一）**：`[category]_[name]_[variant]_[size].[ext]`
   - 环境景深层：`env_balcony_rain_bg_1080p.png`、`env_kitchen_steam_mid_1080p.png`、`env_dining_morning_fg_1080p.png`
   - 人物肖像层：`char_worker_f_tired_1024.png`、`char_elder_yue_smile_1024.png`
   - 交互物件层：`prop_noodle_bowl_warm_512.png`、`prop_noodle_bowl_closeup_1k.glb`
   - UI 与手账：`ui_icon_journal_64.png`、`ui_postcard_morning_1080p.png`
   - 特效贴图：`vfx_steam_noise_512.png`、`vfx_rain_streak_256.png`
2. **核心 2.5D + Blender + `gflow` 电影水粉制作管线（四步闭环）**：
   - **Step 1 · Blender 4.5 透视与光影白模打底**：在 Blender 中按真实米制尺度搭出中国空间体块（窗框、灶台、桌椅、镜头焦段 `35mm–50mm` 人眼电影透视），输出构图线稿/深度参考图，锁定各景深层空间透视，彻底杜绝 AI 生图透视歪斜与比例失调。
   - **Step 2 · `gflow` (Banana 3) 统一样式生成**：以 `portrait.jpg` + 本圣经 4.1 节色板作为统一 Style Lock，分景深层生成高精水粉现实主义图层（严禁一次生成含文字的杂乱单图；严格禁止暗黑滤镜与过度饱和红）。
   - **Step 3 · 自动化色彩一致性校准与分层裁切**：使用 Python (`pkson-3d-python` / Pillow / OpenCV) 统一检查输出图层的 `lum_mean`、`dark_pixel_ratio`、`lit_sat_mean` 并执行柔和羽化抠像与色温微调，使 5 大场景共享同一支画笔与同一套胶片感。
   - **Step 4 · Godot 4.8 实时光气“活起来”**：在 Godot 4.8 舞台节点中按 Z 轴摆放 4 层 2.5D 平面（`Parallax2D` 或 3D 正交/长焦卡片舞台，支持 `±1.5%` 极轻鼠标/呼吸视差），叠加 `warm_steam`、`rain_window`、`light_shaft`、`mirror_fog` 与暖光呼吸 `CanvasModulate`/光照遮罩，让静画变成会呼吸的中国电影镜头。

#### 8.2 Technical Artist Lens View（Godot 4.8 `gl_compatibility` 硬约束）
> **数据口径说明**：当前仓库根目录与 `unruly_words/project.godot` 均锁定 **Godot 4.8 + `gl_compatibility` 渲染后端 + `1280×720` 基准分辨率 + `ETC2/ASTC` 移动端压缩**，未单独配置 `project.yaml` 性能字段；以下硬约束基于实测 `project.godot` 配置、旧版 `MODEL_SLOTS.md` 既有预算与 Android 中端机 `gl_compatibility` 安全线制定，标记 `(verified from repo)` 或 `(engineering target)`。

| 资产类别 | 格式与导入约束 | 分辨率 / 面数预算 | 显存与渲染硬约束 | 架构取舍说明 |
| :--- | :--- | :--- | :--- | :--- |
| **2.5D 场景景深层** | 无损源 PNG → Godot 导入 `VRAM Compressed (VRAM/ETC2/ASTC)`，`Mipmaps: On`，`Filter: Linear` | 主景层 `1920×1080`（含视差安全边最大 `2048×1152`）；天空/远景层可降采样至 `1280×720` | 单场景 4 层 2.5D 贴图总 VRAM **`<= 24 MB`**（压缩后实际约 `8–12 MB`）；同屏 Overdraw 控制在 `<= 3.5×` | 用压缩 2.5D 多层替代全 3D 房间，Draw Call 从旧版 ~85 骤降至 **`<= 25`**，且在 `gl_compatibility` 下 100% 锁定电影手绘质感、彻底规避无 GI 塑料反光。 |
| **人物半身层** | 带洁净预乘 Alpha 边缘 PNG → `VRAM Compressed` | `1024×1280`（单张压缩 VRAM `<= 1.5 MB`） | 单场景最多同屏 2 位人物；微表情以**面部局部 Patch 贴图**或精简表情帧切换，避免重复加载整张身体纹理 | 局部表情 Patch 可节省 ~70% 人物贴图体积，保持 Android 安装包轻量。 |
| **交互物件（2.5D 切片 & 精选 3D 特写）** | 2.5D：`512×512` PNG；精选 3D 特写：glTF 2.0 `.glb`（`gltfpack` 压缩，内嵌贴图） | 3D 特写物件单件 **`<= 3,000 Tris`**（LOD0），材质槽 `<= 2`，贴图 `<= 1024px`（参考旧版 `MODEL_SLOTS.md` 并进一步收紧） | 特写 3D 物件使用 **Unshaded + Painted AO 或半兰伯特哑光着色器**（`roughness >= 0.72`），严禁裸用高光金属/木漆 PBR | 放弃实时复杂阴影贴图开销，换取移动端稳 60fps 与零油腻反光。 |
| **实时光气着色器与粒子** | Godot 4.8 `.gdshader`（严格兼容 OpenGL ES 3.0 / WebGL2 语法，禁止使用 Forward+ 专属 `SDFGI`/`FogVolume`/`Screen-Space Indirect`） | 噪声纹理 `256×256`–`512×512` R8/RG8 单通道；同屏粒子总数 **`<= 120`**（蒸汽、雨丝、浮尘） | 严禁在全屏 Shader 中做多采样高斯模糊或高代价屏幕折射循环；`film_vignette_grain` 保持零邻域采样（verified from repo shader） | 保证 Linux RTX 3070 与中端 Android 设备视觉 100% 一致、无渲染降级断层。 |
| **整包体积与帧率基线** | Android APK / Linux 导出 | 目标帧率 **60 fps**（Desktop & Android），首屏加载 **`<= 2.5s`**，美术总资产（不含语音）压缩后 **`<= 120 MB`** | 场景切换执行按需异步加载 + 卸载上一场景大纹理，防止移动端内存峰值超标 | 以极简清晰内存边界换取零卡顿叙事流转。 |

- **【显式冲突声明：Art vs. Technical Art 权衡】**
  - **冲突（4K 超清画幅 vs. Android 显存与包体）**：纯桌面端展示时，4K 景深图可呈现更细纸纹；但 Android `gl_compatibility` 下单场景 4 张 4K 图将迅速突破 64MB 显存并拖慢切换。  
  - **推荐折中**：所有 2.5D 景深层锁定 **`1920×1080`（2K 档）**，纸张细纤维质感交由可无缝平铺的 `512×512` 高频叠纹（`paper_cotton_tile.png` 裁剪降采样）在屏幕空间叠加——既保桌面高清细腻笔触，又锁死移动端显存预算。

---

### Section 9 · Reference Direction（精选非重叠参考方向）

每项参考指向**完全不同的视觉维度**，并明确界定“取其精华”与“坚决规避”。

| 参考作品 | 精确汲取的视觉元素（What to Take） | 坚决规避的元素（What to Avoid） |
| :--- | :--- | :--- |
| **1. 是枝裕和 / 杨德昌现实主义家庭电影光影**（如《海街日记》《一一》） | 真实居住空间的低机位/平视呼吸感、从门框与窗格透入的自然斜光、饭桌与厨房里的热气烟火和日常构图留白。 | 避免过度写实摄影的杂乱噪点与冰冷纪录片灰调；保持本作温暖水粉绘本的包裹感。 |
| **2. 《Florence》（纸境奇缘）** | 极简近乎零文字的日常触感互动构图、用色彩冷暖面积的渐变无声表达心境从疲惫走向舒展。 | 避免其偏扁平矢量的儿童绘本简化造型；本作必须保持更深沉、更具中国当代生活质感的厚涂写实分量。 |
| **3. 《A Space for the Unbound》（无垠之心） / 《Coffee Talk》** | 东亚/东南亚街巷雨夜暖窗的市井烟火气、室内实用暖灯与窗外雨幕的强情感反差、人物在生活空间里的静谧陪伴感。 | 避免像素风颗粒感与夜店赛博霓虹紫红调；严禁高饱和赛博灯光污染真实社区夜色。 |
| **4. 中国当代城市水彩/水粉写生插画**（以本仓 `portrait.jpg` & `polaroid_01/03/04` 为标尺） | 湿润透明的水彩边缘、温暖柔和的皮肤与陶瓷反光、旧小区砖墙/瓷砖/绿植/热面里的生活肌理与人情味。 | 避免AI味过重的塑料磨皮油画感、悬浮光斑滥用、以及缺乏建筑透视逻辑的堆砌感。 |
| **5. 《Kentucky Route Zero》/ 艺术电影字幕排版** | 克制到极致的字幕位置与留白节律，让台词成为画面构图的一部分而非遮挡画面的对话框。 | 避免其超现实黑幕舞台戏剧腔与大面积纯黑负空间——本作是接地气的温暖人间，而非黑暗剧场。 |

---

## 4. 跨部门接口契约（Handoff to Tech, Narrative & QA）

1. **致 `@godot-lead`（场景舞台节点契约）**：
   - 统一采用 **`SceneStage25D`** 场景模板：固定 5 个渲染层级槽位（`0_ExteriorSky` → `1_ArchBG` → `2_MidSpaceAndChars` → `3_InteractivePropsFG` → `4_AtmosphereFX`）+ `5_CinemaHUD`。
   - 暴露统一材质/光照参数接口：`stage_phase (0..4)`、`warmth_blend (0.0..1.0)`、`rain_intensity`、`steam_intensity`、`reduced_motion (bool)`，使叙事状态改变时画面色温与光气平滑呼吸过渡（`1.2s–2.0s` Tween），彻底废弃旧版 4 象限 3D 书桌摄像头切镜。
2. **致 `@narrative-lead`（空间与节奏对齐）**：
   - 每个叙事节点只需声明：`space_id`（5 大中国空间之一）、`light_phase (0..4)`、`cast_visual_id` + `expression`、`tactile_prop_id`、`subtitle_lines (<= 2 行，<= 26 字)`。零问卷开局自然发生在 `env_balcony_rain` 或 `env_convstore_window` 的日常物件轻触中。
3. **致 `@qa-director`（视觉自动化反敷衍门禁指标）**：
   - 建议将 4.2 节五阶色脚本指标升级为硬 Fail 门禁：
     - **零黑洞红线**：任何实机帧 `dark_pixel_ratio > 0.18` 或 `lum_mean < 0.16` 直接 **FAIL**（彻底杜绝 v8 的 `72.7%` 死黑回归）；
     - **零焦红过曝红线**：任何实机帧 `oversat_pixel_ratio > 0.04` 直接 **FAIL**（彻底杜绝 v8 的 `28.1%` 暗红油光回归）；
     - **字幕与 UI 清爽红线**：常规帧 HUD 占比 `<= 15%`，单拍屏幕文字不超过 2 行，WCAG 对比度 `>= 4.5:1`；
     - **色温递进校验**：Stage 0 → Stage 4 平均色温暖度与中位亮度（`lum_p50`）必须单调正向抬升，且相邻阶段视觉直方图可区分。
4. **首轮视觉垂直切片验收清单（Milestone 1 Vertical Slice）**：
   - 优先落地 **1 个完整 2.5D 活场景**（推荐 `01_雨后老小区阳台` 或 `03_深夜便利店窗边` + `04_烟火气旧厨房` 的冷暖切换对比）、**2 位水粉写实人物**（配 532 真人原声实测）、**3 件可触碰光气交互物件**（热汤蒸汽 + 擦开雾窗 + 暖灯切换）与 **全新电影字幕 HUD**，经 RTX 3070 实机截屏人工+自动双检通过后，再批量铺开其余场景。
