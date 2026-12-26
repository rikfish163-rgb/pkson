# 《给明天留一份》
*Save Some for Tomorrow*

周五夜里 21:47，从雨夜末班车与 24 小时便利店的暖光橱窗出发，穿过老楼停电的二十分钟、周日黄昏门把上的热粥余温，一路走到周一推开窗的清晨。这是一款基于 **Godot 4.8.stable** 打造的当代中国写实互动叙事游戏，用 12–18 分钟的安静片刻，走过四段情感旅程：**爱自己 → 理解爱 → 被人爱 → 爱别人**。

---

## 核心体验

- **四幕情感旅程**：序幕《回到灯下》与四幕主线——**Act I《先吃一口热的》（爱自己）**、**Act II《停电二十分钟》（理解爱）**、**Act III《门把上的余温》（被人爱）**、**Act IV《给明天留一份》（爱别人）**——全部以日常小事承载情绪，无分数条、无好感弹窗、无说教。
- **零问卷隐式侧写**：开局 90 秒通过擦雾、听语音、反扣手机、留灯等生活动作静默感知玩家当下的生活与情绪姿态，动态切换镜像人物与叙事细节；绝不弹出问卷，绝不贴性格诊断标签，沉默与暂缓同样是完整合法的表达。
- **2.5D 当代中国写实触感舞台（`game/`）**：6 个 4 层视差 CanvasItem 舞台（雨夜归途、出租屋书桌、停电楼道与雨棚、黄昏门把与厨房、清晨开窗等）搭配 16 件可交互生活物件与 6 支实时氛围着色器（暖调分级、起雾玻璃擦拭、热碗蒸汽、雨窗折射、晨光微尘、微暖边缘光）。
- **全年龄段真人 + 粤语声音设计**：依托 `assets/audio/voices/` 经过合规核验的 532 条真人中文/粤语源库，工程内共打包 **110 条 OGG 音频**：
  - **66 条真人原声实录**（14 条角色参考锚点 + 35 条覆盖儿童至长辈及粤语全 7 组的环境人声床 + 17 条暖心直出实录，`CC0 1.0` / `Apache-2.0`）；
  - **26 条离线 F5-TTS 零样本克隆剧情台词**（开发期本地离线预烘焙，严格克隆自 14 条已核验 `CC0 1.0` / `Apache-2.0` 开源真人参考声，客户端零运行时 AI 推理）；
  - **4 条暖调原声配乐** + **3 条无缝环境循环** + **11 条触感生活拟音**（Python SciPy/NumPy 离线程序化合成与响度校准）。

---

## 仓库目录结构

```text
.
├── game/                  # Godot 4.8 独立主工程（场景、脚本、着色器、数据、美术与 110 条 OGG）
├── assets/audio/voices/   # 532 条全年龄段 + 粤语真人实录 WAV 源库与清单（不直接打包进客户端）
├── tools/reboot_v9/       # 自动化 QA 门禁、音频打包/离线合成、视频录制与多端发布脚本
├── docs/reboot_v9/        # v9.0 重启宪章、单一真相源锁定表（Canonical Lock）与技能索引
├── .agents/skills/        # 41 项已部署游戏开发技能（物理副本）
├── .claude/agents/        # 19 位工作室角色代理定义
└── unruly_words/          # 历史归档：早期已退役原型（与 game/ 完全隔离，不参与构建）
```

关键设计真相源：[`docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`](docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md)、[`docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md`](docs/reboot_v9/01_CANONICAL_RECONCILIATION_LOCK.md)、[`docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md`](docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md)。

---

## 本地运行、自动化 QA 与多端发布

以下命令均在仓库根目录执行，需安装 **Godot 4.8.stable** 与 **Python 3**：

```bash
# 1. 首次拉取或更新资源后导入并本地运行游戏
godot --headless --path game --import
godot --path game

# 2. 运行全套自动化 QA 门禁（工程结构、脚本编译、9 总线音频、字幕/剧本与资产校验）
bash tools/reboot_v9/qa/run_all_gates.sh

# 3. 一键执行合规审计并构建纯离线多端发布包（Linux / Windows / Android）
bash tools/reboot_v9/build_release.sh
```

`build_release.sh` 亦支持 `--check-only`（仅运行导出预设洁净度审计、QA 门禁与无头导入校验）及 `--targets linux,windows,android` 指定构建目标。

---

## 无障碍与隐私保障

- **零麦克风 100% 平权（Zero-Mic Parity）**：轻声开麦互动默认关闭（`mic_enabled=false`），且仅在玩家显式开启后做本地内存音量包络检测（`MicCapture` 总线永久静音、永不录音落盘、永不上传）；无麦或拒绝权限可通过按键/触控完成 100% 完整体验。
- **长辈友好与动效/操作无障碍**：支持 `1.0x / 1.2x / 1.35x` 三档字号缩放、单行高对比度字幕（默认开启、一键开关）、`reduced_motion` 减弱动效模式，以及 `tap_replace_drag` 单击替代拖拽/擦拭/长按模式。
- **原生家庭边界保护（`family_boundary_locked`）**：不可逆伦理保护开关；触发或开启后，全链路禁止出现替父母解释、催促和解或未处理家庭语音提示，将温暖稳稳落回邻里、朋友与明早的自己。
- **100% 纯离线与零遥测**：零云端调用、零运行时 AI 推理、零埋点上报；Android 导出预设强制锁死 `INTERNET=false`（全部网络权限关闭）并由发布管线通过 `aapt2` 自动验证。

---

## AI 披露、开源许可与技能框架致谢

- **AI 辅助与离线语音披露**：详见 [`game/AI_DISCLOSURE.md`](game/AI_DISCLOSURE.md)（逐项列出纯真人实录 66 条、离线 F5-TTS 预烘焙 26 条、程序化音频 18 条及 AI 辅助美术/文本边界）。
- **资产来源与第三方许可**：详见 [`game/ASSETS_LICENSES.md`](game/ASSETS_LICENSES.md)（含 Godot 4.8 MIT、霞鹜文楷 `SIL OFL 1.1` [`game/assets/fonts/OFL.txt`](game/assets/fonts/OFL.txt)、AISHELL-3 `Apache-2.0` 修改声明及 Common Voice `CC0 1.0` 溯源，配套清单位于 [`game/data/audio/voice_manifest.json`](game/data/audio/voice_manifest.json)、[`game/data/audio/hero_lines_manifest.json`](game/data/audio/hero_lines_manifest.json)、[`game/data/audio/story_voice_bindings.json`](game/data/audio/story_voice_bindings.json) 与 [`game/data/audio/foley_bgm_manifest.json`](game/data/audio/foley_bgm_manifest.json)）。
- **项目代码许可**：独立纯净 MIT License，见 [`game/LICENSE`](game/LICENSE)。
- **游戏开发技能框架致谢**：本作开发管线与质量门禁深度集成并致谢以下三套开源游戏开发代理技能框架（完整映射见 [`docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md`](docs/reboot_v9/skills/00_INSTALLED_SKILLS_INDEX.md)）：
  - **`awesome-gamedev-agent-skills`**（24 项 Godot 4.8 与游戏工艺技能）
  - **`godogen`**（2 项 Godot 引擎与资产管线技能）
  - **`Claude-Code-Game-Studios`**（15 项叙事/美术/音频/QA 技能与 19 位工作室角色代理）
