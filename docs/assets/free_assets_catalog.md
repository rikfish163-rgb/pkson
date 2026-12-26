# 2026 Weipai Pi-Hackathon 免费开源与合规商用素材目录

> **主题**：我爱你（2026 Weipai Pi-Hackathon）
> **视觉调性**：温暖、沉静、克制、自省——围绕「情感镜子 / 微光 / 手账日记 / 心流 / `soul.md` 透视感」构建，规避廉价霓虹赛博风与甜腻恋爱模板。
> **工程红线（离线优先 & 合规）**：
> 1. **零外部 CDN 依赖（Offline-First）**：所有生产与路演 Demo 构建均通过本地 `npm` 打包或 `public/fonts/`、`public/audio/` 本地静态资产加载，**严禁在运行时依赖 Google Fonts / jsDelivr / unpkg 等外部 CDN**，确保黑客松现场断网/弱网环境 100% 稳定渲染。
> 2. **零 AI 生图配额消耗**：本阶段不调用 `image-generator`，纯靠开源素材 + 程序化手绘 + Web Audio 合成跑通高质感原型；第 6 节仅保留需求定稿后的定制主视觉草案。
> 3. **全量协议核验**：所有 npm 包均已通过 `npm view` 核验最新版本号与精确许可证，所有字体/插画/音频均标明官方 URL、精确许可证及署名（Attribution）要求。

---

## 0. 推荐首发极简组合（Starter Combo）

如果要在黑客松 48 小时内以最低接入成本、零版权纠纷、零外链依赖拉起统一的高级质感，直接采用以下组合：

| 维度 | 推荐组合 | 协议 | 署名要求 | 选型理由 |
| :--- | :--- | :--- | :--- | :--- |
| **字体体系** | **霞鹜文楷（`@fontsource/lxgw-wenkai`）** + **Inter（`@fontsource/inter`）** + **JetBrains Mono（`@fontsource/jetbrains-mono`）** | SIL OFL 1.1 | 无需页面署名（保留字体内版权头即可） | 全本地 npm 打包零外链；霞鹜文楷自带温润手账书卷气；Inter 负责数字与英文 UI 秩序；JetBrains Mono 呈现 `soul.md` 透视代码的理性美感。 |
| **图标系统** | **Phosphor Icons**（`light` / `duotone`）或 **Lucide Icons**（`strokeWidth={1.5}`） | MIT / ISC | 无需页面署名 | 极细线条 + 双色调微光层次，天然适配暖米白/深炭灰双主题，克制不抢戏。 |
| **插画与手绘** | **Open Doodles** + **Rough.js** + **DiceBear（`notionists` / `open-peeps`）** | CC0 1.0 / MIT | **完全免署名** | 静态手绘插画 + 程序化手绘边框/分割线 + 无限生成关系图谱手绘头像，零冗余、可自由染成炭墨/暖陶土色。 |
| **微音频** | **自研 Web Audio 零素材合成器** + **Kenney UI Audio / Interface Sounds** | 自研 / CC0 1.0 | **完全免署名** | 零 MP3 体积即可生成温柔细雨与风铃心流音景，叠加 Kenney CC0 本地轻音，100% 离线可用。 |

---

## 1. 图标库（Icons）—— 5 套高克制线框库横向对比

筛选标准：支持细线（1.25px–1.5px stroke）、圆角柔和、全本地 npm 按需 tree-shaking、明确开源协议。

| 图标库 | npm 包名（已核验版本） | 许可证 | 官方 URL | 风格特征与适配建议 |
| :--- | :--- | :--- | :--- | :--- |
| **Lucide Icons**（首选通用 UI） | `lucide-react@1.96.0` | `ISC` | https://lucide.dev | 线条最干净均衡；统一设 `strokeWidth={1.5}` 或 `1.25`，配合暖灰 `#5C554F` 消除生硬工具感。 |
| **Phosphor Icons**（首选情绪与微光） | `@phosphor-icons/react@2.1.10` | `MIT` | https://phosphoricons.com | 独有 6 种字重（`thin`/`light`/`regular`/`bold`/`fill`/`duotone`）；导航用 `light`，情绪标记用 `duotone` 自带柔光底色。 |
| **Tabler Icons**（大词库补充） | `@tabler/icons-react@3.62.0` | `MIT` | https://tabler.io/icons | 5,000+ 极细线性图标；茶杯、烛光、信封、心情气象、书签等生活意象最全。 |
| **Iconoir**（文艺极简备选） | `iconoir-react@7.12.2` | `MIT` | https://iconoir.com | 1,600+ 极简几何圆润线条，视觉重心比 Lucide 更轻盈，适合「雾白镜面 / 静雨青灰」极简风。 |
| **Remix Icon**（双态实心/线框对照） | `remixicon@4.9.1` | `Apache-2.0` | https://remixicon.com | 每个图标均成对提供 `-line` 与 `-fill` 版本，视觉网格极工整，适合高亮切换态清晰的中密度界面。 |

---

## 2. 插画、程序化手绘与关系头像库（Illustrations, Procedural Sketch & Avatars）

筛选标准：避免廉价扁平企业风（Corporate Memphis），优先选择手绘墨线、程序化无限生成、可自由改色的 SVG。

### 2.1 程序化手绘引擎与无限头像（Zero-Bloat / Infinite Variety）

#### Rough.js（首选：手账边框、下划线、手绘分割线）
- **官方 URL**：https://roughjs.com
- **源码仓库**：https://github.com/rough-stuff/rough
- **npm 包与版本**：`roughjs@4.6.6`（`npm view` 核验）
- **许可证**：`MIT License`（商业可用，无需 UI 署名）
- **调性适配建议**：
  - 体积不到 10KB，可在 Canvas 或 SVG 上把任何直线、矩形、圆圈渲染成带有微弱抖动与铅笔排线（hachure）的手绘形态。
  - 极适合用作「手账日记卡片的手绘外框」「情绪金句的暖色荧光笔/铅笔下划线」「时间轴手绘分割线」，推荐参数：`roughness: 0.9`、`bowing: 1.2`、`strokeWidth: 1.2`，克制不杂乱。

#### DiceBear（首选：关系图谱人物手绘头像本地离线生成）
- **官方 URL**：https://www.dicebear.com
- **源码仓库**：https://github.com/dicebear/dicebear
- **npm 包与版本**：`@dicebear/core@11.2.1` + `@dicebear/collection@9.4.3`（均为 `MIT License`，`npm view` 核验）
- **离线接入方式**：直接通过 `createAvatar(style, { seed })` 在前端本地纯 JS 生成 SVG，**完全无需调用 DiceBear 线上 HTTP API**。
- **精选 4 套温和手绘风格协议对照（注意各风格独立协议）**：

| DiceBear Style | 视觉气质 | 风格素材许可证 | 署名要求（Attribution） | 推荐用途 |
| :--- | :--- | :--- | :--- | :--- |
| **`notionists`**（最推荐） | 极简黑白墨线手账人物，类 Notion 手绘风 | `CC0 1.0 Universal` | **无需署名** | 「爱自己」与关系图谱默认头像，可自由改底色为暖杏/鼠尾草。 |
| **`open-peeps`**（最推荐） | Pablo Stanley 经典手绘线稿人物，亲切自然 | `CC0 1.0 Universal` | **无需署名** | 手账好友卡片、自我对话镜像角色，与 Open Doodles 画风天衣无缝。 |
| **`lorelei`** | 线条细腻流畅的文艺插画人物头像 | `CC BY 4.0` | **必须署名**（注明 Lorelei by Lisa Wischofsky / DiceBear） | 若偏好更细腻偏绘本风的头像时选用，需在致谢栏保留署名。 |
| **`micah`** | 柔和低饱和色彩块 + 清晰轮廓的表现力头像 | `CC BY 4.0` | **必须署名**（注明 Avatar Illustration System by Micah Lanier / DiceBear） | 若希望关系图谱带轻微色块区分度时选用，需在致谢栏保留署名。 |

### 2.2 静态手绘插画与微 UI 素材库

- **Open Doodles**：https://www.opendoodles.com ｜ `CC0 1.0 Universal`（**免署名**）——手绘墨线阅读/冥想/拥抱场景，SVG 染成炭墨 `#2E2A26` + 暖陶土 `#B87B4B`。
- **Open Peeps**：https://www.openpeeps.com ｜ `CC0 1.0 Universal`（**免署名**）——模块化手绘人物全身/半身组件库。
- **unDraw**：https://undraw.co ｜ `unDraw Custom License`（免费商用，非强制署名，禁止打包转售）——适合次要空白态占位。
- **DrawKit Free Packs**：https://www.drawkit.com ｜ `DrawKit Free License / MIT`（免费包免署名，禁止转售原素材）——仅选用明确标注 Free 的柔和手绘包。
- **Storyset by Freepik**：https://storyset.com ｜ `Storyset Free License`（**必须署名**：`Illustrations by Storyset`）——仅在 CC0 覆盖不足时作为备选。
- **Kenney.nl Particle Pack**：https://kenney.nl ｜ `CC0 1.0 Universal`（**免署名**）——柔和光晕/微尘 Alpha 贴图。

---

## 3. 字体体系（Typography：中文字体横向选型 + 英文 + `soul.md` 等宽）

> **离线打包铁律**：Demo 构建阶段优先使用 `@fontsource/*` npm 包（Vite/Webpack 自动内联本地 `.woff2`），或将 GitHub Releases 下载的 `.woff2` 字体子集放入 `public/fonts/` 通过 `@font-face` 加载，彻底切断外链 CDN 依赖。

### 3.1 基础核心 4 件套（已通过 `npm view` 核验）

| 字体名称 | 角色定位 | 本地离线 npm 包（已核验） | 许可证 | 官方仓库 / 来源 |
| :--- | :--- | :--- | :--- | :--- |
| **霞鹜文楷（LXGW WenKai）** | 手账日记正文 / 情感镜子文案首选 | `@fontsource/lxgw-wenkai@5.3.1`（或本地引入 `lxgw-wenkai-screen-web@1.530.0`） | `SIL OFL 1.1`（`lxgw-wenkai-screen-web` 包装脚本为 MIT，字体本体 OFL 1.1） | https://github.com/lxgw/LxgwWenKai |
| **思源宋体（Noto Serif SC）** | 沉静文学感大标题 / 章节名 | `@fontsource/noto-serif-sc@5.3.2` | `SIL OFL 1.1` | https://github.com/notofonts/noto-cjk |
| **思源黑体（Noto Sans SC）** | 极小字号（12px）高清晰度 UI 辅助 | `@fontsource/noto-sans-sc@5.3.2` | `SIL OFL 1.1` | https://github.com/notofonts/noto-cjk |
| **Inter** | 英文标签、时间轴、等宽数字（`tabular-nums`） | `@fontsource/inter@5.3.2` | `SIL OFL 1.1` | https://github.com/rsms/inter |
| **JetBrains Mono** | `soul.md` 透视视图 / Frontmatter / 日志 | `@fontsource/jetbrains-mono@5.3.1` | `SIL OFL 1.1` | https://github.com/JetBrains/JetBrainsMono |

### 3.2 进阶特色中文开源字体（4 款差异化气质横向比较）

供选型画板直观对比，均可免费商用，从 GitHub Releases 下载 `.woff2` / `.ttf`（建议用 `fonttools` / `cn-font-split` 做本地静态切片放进 `public/fonts/`）：

| 字体名称 | 官方 GitHub 仓库 | 许可证 | 气质与视觉特点 | 最佳适配场景 |
| :--- | :--- | :--- | :--- | :--- |
| **朱雀仿宋（Zhuque Fangsong）** | https://github.com/TrionesType/zhuque | `SIL OFL 1.1` | 民国书局铅字感与现代精致仿宋结合，笔锋清雅克制、自带纸香与旧书信笺韵味。 | 极配「旧书信笺 / 暖纸手账」主题的金句卡片、书信体对话与章节大标题。 |
| **得意黑（Smiley Sans）** | https://github.com/atelier-anchor/smiley-sans | `SIL OFL 1.1` | 窄体微斜、人文手写气息浓厚的现代展示字体，既有温度又有设计海报辨识度。 | 仅用于 **Hero 展示主标题、活动 Slogan、情绪卡片数字编号**（切忌用于长段落正文）。 |
| **霞鹜新晰黑（LXGW Neo XiHei）** | https://github.com/lxgw/LxgwNeoXiHei | `SIL OFL 1.1` | 落霞孤鹜基于 IPAex Gothic 改造的人文黑体，比思源黑体更轻盈柔和、自带清澈书卷气。 | 若觉得楷体太柔、思源黑体太硬，它是「雾白镜面 / 静雨青灰」主题的绝佳现代正文替代。 |
| **寒蝉全圆体 / 寒蝉圆黑体（ChillRoundF / ChillRoundGothic）** | https://github.com/Warren2060/ChillRound<br>https://github.com/Warren2060/ChillRoundGothic | `SIL OFL 1.1` | 端点圆润温和、亲和力极高，无尖锐棱角，阅读心理压迫感极低。 | 适合「早春鼠尾草」主题的温暖提示语、情绪安抚弹窗与温柔标签胶囊。 |

---

## 4. 微动效与心流视觉（Micro-animations & Flow Visuals）

筛选标准：平滑阻尼（Spring Physics）、呼吸感（4–10 秒慢节奏周期）、极低 CPU/GPU 占用、全本地打包。

- **Motion（原 Framer Motion）**：`motion@15.0.3` ｜ `MIT License` ｜ https://motion.dev
  - React 声明式转场、手账展开、`soul.md` 透视层滑入。推荐缓动：`transition={{ duration: 0.7, ease: [0.22, 1, 0.36, 1] }}`。
- **dotLottie React**：`@lottiefiles/dotlottie-react@0.22.5` ｜ `MIT License` ｜ https://github.com/LottieFiles/dotlottie-web
  - 本地打包 `.lottie` / `.json` 矢量微动效（若引入 LottieFiles 平台免费素材，遵循 `LottieFiles Simple License`，免费商用免署名，禁止单独转售）。
- **OGL（轻量 WebGL 呼吸光球引擎）**：`ogl@1.0.11` ｜ `Unlicense`（公共领域等效，`npm view` 核验）｜ https://github.com/oframe/ogl
  - 约 20KB 极轻量 WebGL 库，用单全屏三角形 + Simplex Noise Shader 渲染「情感镜子」背后的缓慢呼吸光球（Ambient Breathing Orb），呼吸周期 `sin(uTime * 0.6)`。
- **纯 SVG 纸张肌理层（零依赖）**：原生 `<feTurbulence type="fractalNoise" baseFrequency="0.8" numOctaves="3" />` 叠加 `opacity: 0.03–0.05`，赋予棉纸日记触感。

---

## 5. 零素材 Web Audio 环境音合成器与 CC0 音频包（Ambient & UI Micro-Audio）

### 5.1 零素材离线 Web Audio API 合成方案（Zero-Asset Ambient Synthesizer）

无需下载任何 MP3/WAV 文件、零网络请求、零版权风险、包体增量不到 2KB，即可在心流（Flow）模式中实时合成温暖的「窗边细雨 + 柔和风铃」音景：

1. **细雨 / 暖风白噪音（Pink / Brown Noise + Low-Pass Filter）**：
   - 使用 `AudioContext.createBuffer(1, sampleRate * 3, sampleRate)` 预生成 3 秒无缝循环的**布朗噪声（Brownian Noise）**或**粉红噪声（Paul Kellet 滤波算法）**；
   - 串联 `BiquadFilterNode`（`type: 'lowpass'`, `frequency: 420Hz–650Hz`, `Q: 0.7`）切掉刺耳高频；
   - 接入 `GainNode`，在用户点击开启心流模式时用 `gain.linearRampToValueAtTime(0.08, now + 1.8)` 柔和淡入，营造「隔窗听雨」的包裹感。
2. **柔和情绪风铃 / 觉察回响（Sine + Triangle Harmonic Chime）**：
   - 选用五声音阶暖音频率（如 `C5: 523.25Hz`, `D5: 587.33Hz`, `E5: 659.25Hz`, `G5: 783.99Hz`, `A5: 880.00Hz`）；
   - 每次完成一条日记或翻转情感镜子时，触发一个 `sine` 主音 + 一个低 12dB 的 `triangle` 泛音，包络采用 **慢起音（Attack 30ms）+ 长余韵指数衰减（Exponential Release 1.6s）**，声音像极轻的木琴或玻璃风铃。

### 5.2 扩充 CC0 免费离线音频包（本地存至 `public/audio/`）

- **Kenney UI Audio**：https://kenney.nl/assets/ui-audio ｜ `CC0 1.0 Universal`（**免署名**）——极简轻击、开关、翻页微音。
- **Kenney Interface Sounds**：https://kenney.nl/assets/interface-sounds ｜ `CC0 1.0 Universal`（**免署名**）——100 枚更现代细腻的界面提示音（`confirmation`、`glass`、`drop`、`minimize`），非常适合卡片展开与情绪归档。
- **OpenGameArt CC0 环境音**：https://opengameart.org/content/ambient-rain （及站内筛选 `License: CC0`）｜ `CC0 1.0 Universal`（**免署名**）——纯雨声与自然环境循环音频。
- **Freesound CC0 精选检索预设**：https://freesound.org （务必勾选左侧筛选 **License -> Creative Commons 0**）｜ `CC0 1.0 Universal`（**免署名**）
  - 推荐关键词：`soft rain window loop`、`paper page turn gentle`、`warm ambient pad calm`、`tibetan singing bowl soft chime`。
- **Pixabay Sound Effects**：https://pixabay.com/sound-effects/ ｜ `Pixabay Content License`（免费商用免署名，禁止单独转售原文件）——成品无缝循环氛围音备选。
- **Mixkit Free Sound Effects**：https://mixkit.co/free-sound-effects/ ｜ `Mixkit Sound Effects Free License`（免费商用免署名，禁止二次分发素材包）——纸张翻动、钢笔沙沙声、极轻风铃拟音备选。

---

## 6. Future Nano Banana 定制主视觉规划（草案，暂不生成）

> **状态说明**：本节仅为需求锁定后的 **AI 生图高 ROI 预算规划**，当前阶段**未调用** `image-generator`，不消耗任何生图额度。

| 优先级 | 视觉槽位（Hero Slot） | 画面概念与调性要求 | 为何必须定制（ROI 说明） | 预计规格 |
| :--- | :--- | :--- | :--- | :--- |
| **P0** | **1. 「情感镜子」主视觉（Mirror Hero Visual）** | 柔和晨光穿透半透明磨砂玻璃或水面，映出克制的暖金与雾霭光晕，有「向内看清自己」的静谧纵深感；无人物正脸、无廉价爱心符号。 | 首屏 3 秒决定评委对作品质感的第一印象，通用插画库无法承载「镜子 + 微光 + 灵魂自省」的核心隐喻。 | `16:9` 高清主图（本地 WebP） |
| **P0** | **2. 「爱自己卡片」底纹（Self-Love Card Backdrop）** | 温暖棉纸肌理上浮现极淡的水彩晕染（燕麦米白 + 暖琥珀 + 淡鼠尾草绿），四周留白充裕，中央适合叠放霞鹜文楷金句与 `soul.md` 摘要。 | 分享/导出卡片是黑客松 Demo 现场最具记忆点的交付物，定制纸纹底图可让每张卡片像艺术明信片。 | `3:4` 竖版卡片底图（晨光 / 暮色 / 静雨） |
| **P1** | **3. 「关系微光卡」质感层（Relationship Glimmer Card Texture）** | 两束极柔和的暖色散景光斑（Bokeh）在深炭暖灰或暖白纸面上交汇、重叠但不刺眼，传达「彼此照亮而保持边界」的克制爱意。 | 区分「自我觉察」与「关系连接」两个产品模块，避免两类卡片视觉同质化。 | `3:4` 或 `4:3` 低饱和纹理底图 |
| **P1** | **4. App Icon / 极简微光图腾（App Icon & Mascot Emblem）** | 一枚克制的几何化/手绘感「镜中微光」或「半合日记本里的萤火」符号，线条简洁、在 32x32 Favicon 与 512x512 封面下都清晰可辨。 | 统一浏览器标签页、演示 PPT 封面、项目 README 与产品内品牌标识。 | `1:1` 透明背景 SVG/PNG |

---

## 7. 赛事提交合规标注模板表（可直接复制至 README / 提交 PDF）

> 使用说明：提交前仅保留实际引入的行；所有版本与许可证均已通过 `npm view` 或官方仓库核验。

```markdown
## Third-Party Assets & Licenses (第三方素材与开源许可声明)

本项目所使用的全部外部字体、图标、插画、程序化手绘引擎、动效库及音频素材均本地离线打包，严格遵循其开源或免费商用许可协议，明细如下：

| Asset Name | Category | Source URL | License | Usage |
| :--- | :--- | :--- | :--- | :--- |
| Lucide Icons (`lucide-react`) | Icons | https://lucide.dev | ISC License | 全局界面通用线性图标（导航、按钮、状态提示） |
| Phosphor Icons (`@phosphor-icons/react`) | Icons | https://phosphoricons.com | MIT License | 情绪标记与双色调（duotone）微光交互图标 |
| Tabler Icons (`@tabler/icons-react`) | Icons | https://tabler.io/icons | MIT License | 补充生活意象线性图标（茶杯、书签、气象等） |
| Iconoir (`iconoir-react`) | Icons | https://iconoir.com | MIT License | 极简轻盈线性图标备选 |
| Remix Icon (`remixicon`) | Icons | https://remixicon.com | Apache-2.0 | 线框/实心成对切换态图标备选 |
| Rough.js (`roughjs`) | Procedural Sketch | https://roughjs.com | MIT License | 手账卡片手绘外框、金句下划线与时间轴分割线 |
| DiceBear (`@dicebear/core`, `@dicebear/collection`) | Procedural Avatars | https://www.dicebear.com | MIT License (引擎) / CC0 1.0 (`notionists`, `open-peeps`) / CC BY 4.0 (`lorelei`, `micah`) | 本地离线程序化生成关系图谱手绘人物头像 |
| Open Doodles | Illustrations | https://www.opendoodles.com | CC0 1.0 Universal | 手账引导页、空白状态手绘线稿插画 |
| Open Peeps | Illustrations | https://www.openpeeps.com | CC0 1.0 Universal | 默认人物形象与关系卡片手绘头像组件 |
| LXGW WenKai (`@fontsource/lxgw-wenkai`) | Typography | https://github.com/lxgw/LxgwWenKai | SIL OFL 1.1 | 中文日记正文、情感镜子反馈与卡片文案 |
| Noto Serif SC (`@fontsource/noto-serif-sc`) | Typography | https://github.com/notofonts/noto-cjk | SIL OFL 1.1 | 中文页面主标题与章节标题 |
| Noto Sans SC (`@fontsource/noto-sans-sc`) | Typography | https://github.com/notofonts/noto-cjk | SIL OFL 1.1 | 中文极小字号辅助信息与表单标签 |
| Zhuque Fangsong (朱雀仿宋) | Typography | https://github.com/TrionesType/zhuque | SIL OFL 1.1 | 书信体卡片与民国纸感标题选型 |
| Smiley Sans (得意黑) | Typography | https://github.com/atelier-anchor/smiley-sans | SIL OFL 1.1 | 大字号展示标题与卡片编号选型 |
| LXGW Neo XiHei (霞鹜新晰黑) | Typography | https://github.com/lxgw/LxgwNeoXiHei | SIL OFL 1.1 | 现代人文无衬线正文选型 |
| ChillRound / ChillRoundGothic (寒蝉圆体) | Typography | https://github.com/Warren2060/ChillRound | SIL OFL 1.1 | 温柔提示语与情绪胶囊标签选型 |
| Inter (`@fontsource/inter`) | Typography | https://github.com/rsms/inter | SIL OFL 1.1 | 英文标签、日期与等宽数字展示 |
| JetBrains Mono (`@fontsource/jetbrains-mono`) | Typography | https://github.com/JetBrains/JetBrainsMono | SIL OFL 1.1 | `soul.md` 源码透视抽屉与系统觉察日志 |
| Motion (`motion`) | Micro-animations | https://motion.dev | MIT License | 页面转场、卡片阻尼动效与微交互动画 |
| dotLottie React (`@lottiefiles/dotlottie-react`) | Micro-animations | https://github.com/LottieFiles/dotlottie-web | MIT License | 轻量矢量呼吸/加载动效播放器 |
| OGL (`ogl`) | Flow Visuals | https://github.com/oframe/ogl | Unlicense | WebGL 情感镜子呼吸微光流体背景 |
| Kenney UI Audio & Interface Sounds | UI Micro-Audio | https://kenney.nl/assets/interface-sounds | CC0 1.0 Universal | 按钮轻击、翻页与完成觉察时的柔和交互音效 |
| OpenGameArt / Freesound (CC0 Tracks) | Ambient Audio | https://opengameart.org/content/ambient-rain | CC0 1.0 Universal | 心流写作模式下的可选本地环境白噪音 |
```

> **强制署名条件提醒（按实际使用情况勾选粘贴）**：
> - 若启用 DiceBear `lorelei` 风格：`Lorelei avatars by Lisa Wischofsky via DiceBear (CC BY 4.0)`
> - 若启用 DiceBear `micah` 风格：`Micah avatars by Micah Lanier via DiceBear (CC BY 4.0)`
> - 若启用 Storyset 插画：`Illustrations by Storyset (https://storyset.com)`

---

## 8. 六套精选日/夜配色方案（可直接导入选型画板）

所有配色均已通过 **WCAG 2.1 对比度实测**：
- 主正文（`text` on `bg` / `card`）全部达到 **AAA 级（>= 11.5:1）**；
- 次要文字（`muted` on `bg`）与主按钮（`ctaText` on `ctaBg`）全部稳定通过 **AA 级（>= 5.2:1）**，其中多套达到 **AAA 级（>= 7.0:1）**。

### 8.1 配色速查表

| 编号与名称 | 模式 | 页面底色 `bg` | 卡片底色 `card` | 主文字 `text` | 次文字 `muted` | 主强调 `accent` | 辅助色 `secondary` | CTA 底色 `ctaBg` | CTA 文字 `ctaText` | WCAG 实测（正文 / 次文 / CTA） |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **1. 暖纸手账 (Warm Paper)** | Day | `#F7F3EC` | `#FFFDF9` | `#2E2A26` | `#665E57` | `#B87B4B` | `#8E9B84` | `#8C5835` | `#FFFDF9` | `12.87` / `5.75` / `5.80` |
| **2. 深暮夜灯 (Twilight Hearth)** | Night | `#181512` | `#221E1A` | `#EFE7DC` | `#B0A597` | `#D8A26A` | `#8FA38A` | `#D8A26A` | `#181512` | `14.84` / `7.51` / `8.05` |
| **3. 雾白镜面 (Frosted Mirror)** | Day | `#F3F5F7` | `#FFFFFF` | `#24292F` | `#57606A` | `#6E859B` | `#B6A89E` | `#3D5163` | `#FFFFFF` | `13.41` / `5.85` / `8.22` |
| **4. 静雨青灰 (Quiet Rain Slate)** | Night | `#161B20` | `#1F262D` | `#E7EDF2` | `#9EABB8` | `#8FB2C9` | `#C4A88B` | `#8FB2C9` | `#161B20` | `14.68` / `7.40` / `7.74` |
| **5. 旧书信笺 (Vintage Letter)** | Day | `#F2EAE0` | `#FAF6F0` | `#352B24` | `#6E5E53` | `#9E5A4B` | `#7D8471` | `#824437` | `#FAF6F0` | `11.57` / `5.20` / `6.89` |
| **6. 早春鼠尾草 (Spring Sage)** | Day | `#F2F5F1` | `#FCFDFB` | `#252E28` | `#59665D` | `#5D7A67` | `#C49A6C` | `#435F4D` | `#FCFDFB` | `12.74` / `5.49` / `6.90` |

### 8.2 可直接导入选型画板的 JSON Token 片段

```json
[
  {
    "id": "warm-paper-day",
    "name": "暖纸手账 (Warm Paper)",
    "mode": "day",
    "recommendedFont": "LXGW WenKai + Inter + JetBrains Mono",
    "tokens": {
      "bg": "#F7F3EC",
      "card": "#FFFDF9",
      "text": "#2E2A26",
      "muted": "#665E57",
      "accent": "#B87B4B",
      "secondary": "#8E9B84",
      "ctaBg": "#8C5835",
      "ctaText": "#FFFDF9"
    }
  },
  {
    "id": "twilight-hearth-night",
    "name": "深暮夜灯 (Twilight Hearth)",
    "mode": "night",
    "recommendedFont": "LXGW WenKai + Noto Serif SC + JetBrains Mono",
    "tokens": {
      "bg": "#181512",
      "card": "#221E1A",
      "text": "#EFE7DC",
      "muted": "#B0A597",
      "accent": "#D8A26A",
      "secondary": "#8FA38A",
      "ctaBg": "#D8A26A",
      "ctaText": "#181512"
    }
  },
  {
    "id": "frosted-mirror-day",
    "name": "雾白镜面 (Frosted Mirror)",
    "mode": "day",
    "recommendedFont": "LXGW Neo XiHei + Inter + JetBrains Mono",
    "tokens": {
      "bg": "#F3F5F7",
      "card": "#FFFFFF",
      "text": "#24292F",
      "muted": "#57606A",
      "accent": "#6E859B",
      "secondary": "#B6A89E",
      "ctaBg": "#3D5163",
      "ctaText": "#FFFFFF"
    }
  },
  {
    "id": "quiet-rain-slate-night",
    "name": "静雨青灰 (Quiet Rain Slate)",
    "mode": "night",
    "recommendedFont": "LXGW Neo XiHei + Inter + JetBrains Mono",
    "tokens": {
      "bg": "#161B20",
      "card": "#1F262D",
      "text": "#E7EDF2",
      "muted": "#9EABB8",
      "accent": "#8FB2C9",
      "secondary": "#C4A88B",
      "ctaBg": "#8FB2C9",
      "ctaText": "#161B20"
    }
  },
  {
    "id": "vintage-letter-day",
    "name": "旧书信笺 (Vintage Letter)",
    "mode": "day",
    "recommendedFont": "Zhuque Fangsong + LXGW WenKai + JetBrains Mono",
    "tokens": {
      "bg": "#F2EAE0",
      "card": "#FAF6F0",
      "text": "#352B24",
      "muted": "#6E5E53",
      "accent": "#9E5A4B",
      "secondary": "#7D8471",
      "ctaBg": "#824437",
      "ctaText": "#FAF6F0"
    }
  },
  {
    "id": "spring-sage-day",
    "name": "早春鼠尾草 (Spring Sage)",
    "mode": "day",
    "recommendedFont": "ChillRound + LXGW WenKai + JetBrains Mono",
    "tokens": {
      "bg": "#F2F5F1",
      "card": "#FCFDFB",
      "text": "#252E28",
      "muted": "#59665D",
      "accent": "#5D7A67",
      "secondary": "#C49A6C",
      "ctaBg": "#435F4D",
      "ctaText": "#FCFDFB"
    }
  }
]
```
