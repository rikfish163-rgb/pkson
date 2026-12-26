<!-- module_id: M23 | pillar: 验证与发行 | priority: P0 核心骨架 | status: ISSUES | tags: 自动化QA, 不变量校验, 质量门禁, 回归测试, 发版验收 -->

# M23 · 商业级五层自动化测试与质量门禁架构规格书（v8.0）

## 1. 模块目标与 v7.4 → v8.0 核心跃升

### 1.1 现状诊断（基于仓库实测基线）
对既有工程 QA 体系的实测审视表明，当前原型具备可用的最小冒烟骨架，但存在 **5 处商业化阻断缺口**：
1. **L1 静态契约与项目横屏裁决冲突**：[validate_v61_contract.py](file:///home/dianrobot/pkson/docs/research/scripts/validate_v61_contract.py#L21-L23) 与 [script_v61_verified_core.json](file:///home/dianrobot/pkson/docs/research/scripts/script_v61_verified_core.json#L18-L23) 强校验 `1280x720 横屏` 与 `handheld_orientation == 1`（竖屏），与 [project.godot](file:///home/dianrobot/pkson/unruly_words/project.godot#L26-L30) 既有 `1280x720`、`window/handheld/orientation=0`（横屏）及 M01/M13 冻结的横屏 3D 主视角直接冲突。
2. **字形子集覆盖盲区**：[subset_wordshop_font.py](file:///home/dianrobot/pkson/tools/subset_wordshop_font.py#L8) 仅扫描 `unruly_words/scripts/*.gd`。当 v8.0 将 18 幕剧本、`L1`–`L6` × `A`–`G`/`M` 语境包及 UI 文案数据化至 JSON/TSCN 后，字库漏字将无法被自动拦截。
3. **Headless 烟测跳过真实物理与泄漏审计**：[main.gd](file:///home/dianrobot/pkson/unruly_words/scripts/main.gd#L1495-L1568) 的 `_run_smoke_test()` 仅覆盖 6 关单解且直接篡改内部变量（如 `seam_gap = 0.9`、`boxed_tile_idxs = [2]`），未验证 `VERB_*` 真实输入转换、18 关多解与 `ObjectDB`/`Resource` 零泄漏。
4. **回放脚本强耦合硬编码坐标**：[rehearse.gd](file:///home/dianrobot/pkson/unruly_words/tests/rehearse.gd#L98-L266) 大量硬编码 1280×720 像素坐标（如 `Vector2(509, 642)`）及固定桌面投影 `_desk(x, z)`，在 v8.0 四象限导轨运镜、动态 FOV 与大字/移动端安全区适配下必然大面积失效。
5. **账本持久化校验缺口**：[soul_journal.gd](file:///home/dianrobot/pkson/unruly_words/scripts/soul_journal.gd#L3-L43) 仅写入扁平 `user://soul.md`（且 `--smoke-test`/`--capture-shots`/`--rehearse` 通过 `preview` 标志跳过写盘），缺少对 `user://soul_state.json`（`schema_version: 3`）、三域物理隔离及 5 步物理零残留硬删的原子校验。

### 1.2 v7.4 vs v8.0 质量门禁能力跃升矩阵

| 维度 | v7.4 现状基线 | v8.0 商业级目标架构 |
| :--- | :--- | :--- |
| **验证分层** | 单脚本 Python 校验 + 单体 `V7_SMOKE_JSON` + 6 关回放 | **L1 静态契约 → L2 Headless 全关/泄漏 → L3 确定性多端回放 → L4 视觉/对比度回归 → L5 打包实机烟测**五层硬门禁 |
| **剧本与路由覆盖** | 仅校验 11 个 `phrase_snap_scenes` 与单一模拟用例 | 覆盖 **5 幕 18 主线关 + 4 幕间 + 64 格路由 + `L1`–`L6` × `A`–`G`/`M` + 70 行绑定 + 安全开关硬过滤 + 反说教词库** |
| **多解与退缩验证** | 每关仅测 1 条标准路径 | 每关强制遍历 **全删 / 半删 / 保留 / 沉默 / 退缩余波** 全合法分支，验证无死锁与零坏结局评分 |
| **物理与内存审计** | 无 `ObjectDB` 与孤儿节点统计 | L2 强制校验 **0 `OrphanNode` / 0 `Resource Leak` / 0 `push_error` / 0 Shader 编译告警** |
| **回放定位与无障碍** | 硬编码像素坐标，仅 PC/Touch 两轨 | **语义测试钩子 `TestAnchor` + 世界坐标锚点**，覆盖鼠键 / 触屏 / 静音 / 大字 / 低压安全轨 / 故障注入 |
| **视觉与产物验收** | 仅导出 8 张静态图无自动比对 | 5 幕光影相 + 四象限 + 安全区 + WCAG 对比度（≥ 4.5:1）+ 离线/剪贴板纯净度自动化断言 |

---

## 2. 五层自动化测试金字塔与全局架构

```mermaid
flowchart TD
    L1["L1 静态契约与资产门禁 (Python CLI, <5s)"] --> L2["L2 Godot Headless 单元测试与 18 关烟测 (<25s)"]
    L2 --> L3["L3 确定性输入回放与异常注入 (rehearse.tscn, <90s)"]
    L3 --> L4["L4 视觉回归与安全区/对比度审计 (GPU/Mesa, <60s)"]
    L4 --> L5["L5 导出产物离线实机烟测 (Linux/Win/Android)"]
    L1 -.阻断合入.-> CI["PR / 封版 Gate"]
    L2 -.阻断合入.-> CI
    L3 -.阻断合入.-> CI
    L4 -.阻断发版.-> REL["P0 路演 / V1.0 发版包"]
    L5 -.阻断发版.-> REL
```

### 2.1 门禁分级执行策略（双轨同源）
- **P0 赛前路演提交门禁（Fast Gate，≤ 90s）**：每次合并必跑 `L1（含 P0 切片子集） + L2（--track=p0 + 泄漏审计） + L3（三笔短笺 + 6 关快速线鼠/触双轨） + L4（关键帧对比度与字体检查）`。
- **V1.0 完整每日/发版门禁（Full Gate，≤ 5min）**：全量运行 `L1（18 关全矩阵） + L2（--track=v1_full + 64 格随机因果模拟） + L3（含静音/大字/低压安全轨/断电半途故障注入） + L4（5 幕 × 四象限 × 16:9 / 21:9 横屏安全区视觉基线比对） + L5（实机打包产物烟测）`。

---

## 3. 分层详细数据契约与校验规格

### 3.1 L1：静态数据、剧本契约与资产完备性门禁（`tools/qa/validate_v80_contract.py`）
在继承并重构 [validate_v61_contract.py](file:///home/dianrobot/pkson/docs/research/scripts/validate_v61_contract.py) 的基础上，执行 **9 项确定性静态不变量校验**：

| 规则 ID | 校验对象 | 确定性不变量与报错码 |
| :--- | :--- | :--- |
| `L1-01` | 绝对日历单调性 | 22 节点（`LVL_01..18` + `INT_01..04`）`day` 严格单调非减匹配 `[1,2,2,3,4,5,6,8,10,11,12,14,15,17,18,19,21,23,24,24,25,25]`，P0 切片严格映射 `LVL_01→INT_02→LVL_17/18` 与 `LVL_02/03/07/08/13/17`；错序报错 `CALENDAR_NON_MONOTONIC`。 |
| `L1-02` | 显示与横屏契约对齐 | 校验 `unruly_words/project.godot`：`viewport_width=1280`、`viewport_height=720`、`handheld/orientation=0`（覆盖旧版 v6.1 竖屏冲突），并校验移动端安全区配置键存在。 |
| `L1-03` | TokenScene 代数零漂移 | 全量遍历 18 关（`LVL_01`–`LVL_18`）× `L1`–`L6` 变体 `Build(T, kept_indices, insert_pos, insert_text)`，验证与 `expected` 逐字一致，且每关至少包含 2 条平等合法结果（`valid_outcomes.length >= 2`）；漂移报错 `TOKEN_ALGEBRA_DRIFT`。 |
| `L1-04` | 64 格路由与正交性 | 校验 `resolve_route(t1, t2)` 覆盖 `8×8=64` 全组合；校验 `L1`–`L6` 生活侧面与 `A`–`G`/`M` 冲突包严格正交，严禁出现跨包幻觉属性（如非 `L4_1/L5_3` 出现 `has_children=true`）。 |
| `L1-05` | 70 行与 40 篇语料绑定 | 校验 `Row 1..70` 在 v8.0 绑定矩阵中 100% 映射至有效 `scene_id` 与 `quadrant`，无孤立行或越界编号。 |
| `L1-06` | 反说教黑名单与口语边界 | 正则扫描全部中文文案（含 18 关 Token、提示、NPC 回复与手账模板），严禁命中禁用词库（如“原谅父母”“心理咨询”“先爱自己才配”“小红芽”等说教/昵称词汇）与未授权称谓。 |
| `L1-07` | 安全开关与四档护栏覆盖 | 验证 `do_not_prompt_reconcile=true` 时，原生家庭和解提示树与追问节点 100% 裁剪；验证 Tier A/B/C/D 响应表无空槽位，且禁止输出任何数值分数/好坏结局标签。 |
| `L1-08` | 字体字形 100% 完备性 | 聚合扫描 `unruly_words/scripts/**/*.gd`、`unruly_words/scenes/**/*.tscn` 及所有 runtime JSON 文案，与 `PaperDesk.ttf` cmap 求差集；存在任一缺字立即阻断并提示重跑 [subset_wordshop_font.py](file:///home/dianrobot/pkson/tools/subset_wordshop_font.py)。 |
| `L1-09` | 24 槽位 `.glb` 与 Shader 语法校验 | 校验 `unruly_words/assets/` 下 24 个四象限模型槽位声明与 `SOURCES.md` CC0 许可一致性；静态检查新增 `.gdshader` 仅使用 GL Compatibility 合法语法（禁止桌面独占关键字泄露到基础渲染通道）。 |

### 3.2 L2：Godot Headless 单元测试与全 18 关状态机烟测（`V8_SMOKE_JSON`）
重构 [main.gd](file:///home/dianrobot/pkson/unruly_words/scripts/main.gd#L1495-L1568) 的内联测试，拆分为独立测试运行器 `res://tests/smoke_runner.gd`，通过 `--headless --quit-after 15 -- --smoke-test [--track=p0|v1_full]` 触发，**严格禁止直接修改业务内部字段绕过物理判定**。

#### 3.2.1 `V8_SMOKE_JSON` 标准输出契约
```json
{
  "schema": "V8_SMOKE_JSON",
  "track": "v1_full",
  "ok": true,
  "scenes_verified": 18,
  "routes_verified": 48,
  "verbs_verified": ["VERB_STRIKE", "VERB_REORDER", "VERB_WEDGE", "VERB_MARQUEE", "VERB_CORRAL", "VERB_IMPRINT"],
  "quadrants_verified": ["QUAD_DESK", "QUAD_WINDOW", "QUAD_KITCHEN_CORNER", "QUAD_SHELF"],
  "ledger_checks": {
    "schema_version": 3,
    "three_domain_isolation": true,
    "no_model_inference_persisted": true,
    "five_step_hard_delete_zero_residue": true,
    "compiled_soul_md_matches_json": true
  },
  "leak_audit": {
    "orphan_nodes": 0,
    "objectdb_delta": 0,
    "resource_leak_delta": 0,
    "push_errors": 0
  }
}
```

#### 3.2.2 L2 核心测试矩阵
1. **6 大动词与 8 类障碍真实物理调度**：
   - `VERB_STRIKE`：验证按住仅显示墨迹预览、反向拖回 `>= 45%` 实时消退不结算、松手达标后才触发提交（消除 v7.4 立即销毁词块的割裂）。
   - `VERB_REORDER` / `VERB_WEDGE` / `VERB_MARQUEE` / `VERB_CORRAL` / `VERB_IMPRINT`：在孤立物理帧循环中驱动真实 `VerbIntent` 输入，验证 8 种 `OBS_*` 障碍与 5 条零死锁防卡死边界（桌边钳位、误拖回弹、静音等价 6s/8s 推进）。
2. **多合法结局与因果隔离验证**：
   - 对 18 关每关至少执行 2 条路径（含 `retreat_aftermath` 退缩/沉默/保留路径），验证全部顺利进入下一幕且不产生打分/失败弹窗。
   - 验证 `observed_kindness` 来源绝不出现在 `closed_boundaries`，`counterpart_knows` 绝不读取未发送的 `withdrawn_drafts`（消除“读心穿帮”）。
3. **白盒账本 `user://soul_state.json` 与 5 步硬删零残留**：
   - 在临时 `WORDSHOP_TEST_DIR` 中验证 `schema_version == 3` 原子写盘、单向编译 `user://soul.md`、`model_inference` 持久化字段数量恒为 0。
   - 执行 5 步硬删后断言：① `soul_state.json` 对应条目移除、② `soul.md` 重编译剔除、③ 对应 `QUAD_SHELF` / 桌面 3D 物件节点安全销毁、④ `.tmp`/`.bak` 残留文件数为 0、⑤ 内存撤回浅痕缓冲区已清空。
4. **零泄漏与零报错审计**：
   - 测试前后采集 `Performance.get_monitor(Performance.OBJECT_NODE_COUNT)`、`Performance.OBJECT_RESOURCE_COUNT` 与 `Node.print_orphan_nodes()`，任何未释放节点/Tween/Timer/纹理导致差值非零或产生 `push_error` 即刻判定失败。

### 3.3 L3：确定性输入回放与异常故障注入（扩展 `rehearse.tscn`）
彻底改造 [rehearse.gd](file:///home/dianrobot/pkson/unruly_words/tests/rehearse.gd)，消除硬编码像素坐标，升级为**语义化全模式回归驱动器**。

#### 3.3.1 语义锚点查询协议（取代硬编码坐标）
- **UI 控件锚点**：所有关键按钮/面板通过 `TestAnchor` 组或 `test_id` 元数据暴露中心屏幕坐标（`get_anchor_screen_pos(test_id: String) -> Vector2`），适配 16:9 桌面、移动端安全区及大字模式动态缩放。
- **3D 词块与仪式锚点**：通过 `get_world_target_screen_pos(quadrant_id: String, target_id: String) -> Vector2` 实时调用当前活跃 `CameraRig` 进行 `unproject_position`，彻底兼容 M13 跨四象限运镜与纵横比 FOV 补偿。

#### 3.3.2 L3 回放运行模式与覆盖矩阵

| CLI 参数组合 | 测试焦点 | 关键验收断言 |
| :--- | :--- | :--- |
| `--rehearse --track=p0` | P0 三笔短笺 + 6 关快速线（鼠键） | 3 分钟内跑通无卡顿，剪贴板与临时手账纯净 |
| `--rehearse --track=v1_full --touch` | 18 关全主线 + 4 象限幕间（单指触屏） | 全程单指触控（含长按框选、雨窗擦雾、折纸回声）无无法触达区域 |
| `--rehearse --mute` | 静音无障碍全通验证 | 所有依赖声音提示的机制均在 6s/8s 静置或纯视觉反馈下等价推进 |
| `--rehearse --large-text` | 大字模式布局与防遮挡 | 纸面/HUD 文本无截断、无重叠、按钮仍在可视安全区内 |
| `--rehearse --safe-mode` | `do_not_prompt_reconcile=true` 安全轨 | 跳过全部触发点文案，终幕体面“合上手账”硬退出正常可达 |
| `--rehearse --fault-inject` | 异常中断与边界抗压测试 | ① 拖拽半途松手温柔接住不报废；② 反向拖回 `>=45%` 不误提交；③ 连续高频连点（50ms 连击回车/翻页/删除）状态机零重入错乱；④ 切幕时丢弃未提交缓冲 |

### 3.4 L4：视觉回归、光影相与安全区/对比度门禁（`--capture-shots` 升级）
针对 M11 诊断出的 [main.gd](file:///home/dianrobot/pkson/unruly_words/scripts/main.gd) 对比度与画质缺陷，扩展 `--capture-shots` 与离线 Python 图像审计脚本 `tools/qa/audit_visual_shots.py`：
1. **标准采样网格（共 24 帧，输出至 `user://shots_v8/`）**：
   - 5 幕色彩光照相全覆盖（雨夜冷蓝 → 深夜台灯琥珀 → 阴晴过渡米灰 → 黄昏蜜橘余晖 → 晴朗晨光），验证绝无 v7.4 偏紫暗房底色回流。
   - 房间四象限标准机位（`QUAD_DESK` / `QUAD_WINDOW` / `QUAD_KITCHEN_CORNER` / `QUAD_SHELF`）及 22 秒终幕五拍匹配剪辑关键帧。
   - 双分辨率采样：`1280x720`（16:9 桌面基准）与 `1600x720` / `1280x720 横屏` 安全区适配态（验证 Safe-Rect 裁切不遮挡核心词块与红光标）。
2. **自动化像素与可访问性审计**：
   - **SSIM / 像素差分阈值**：与已批准黄金基线（Golden Baseline）对比，结构相似度低于 `0.97` 或关键中心编辑区偏移超标即告警。
   - **WCAG 2.1 对比度检查**：对标题页副标题、HUD 按钮、纸面文字与背景采样计算相对亮度比，强制满足 **正文/副标题 ≥ 4.5:1、大标题 ≥ 3.0:1**（彻底杜绝 v7.4 副标题 `1.10:1` 不可读缺陷）。
   - **桌面渲染管线一致性**：同时在 GL Compatibility 与桌面 Forward+ 下校验纸面 Shader 无黑块、无邻域模糊导致楷体小字发虚。

### 3.5 L5：打包产物离线实机烟测（Linux / Windows / Android）
针对 [export_presets.cfg](file:///home/dianrobot/pkson/unruly_words/export_presets.cfg) 定义的导出包（`Wordshop.x86_64`、`Wordshop.exe`、`Wordshop.apk`）执行最终封版验收：
1. **零网络 / 飞行模式合规测试**：在断网沙箱（Linux `unshare -n` 或 Android 飞行模式）运行导出二进制，监测零外网 DNS/HTTP 请求，验证游戏 100% 离线可通。
2. **隔离数据目录与导出纯净度**：使用独立 `XDG_DATA_HOME` / Android 私有目录运行 `--storage-test`，验证 `user://soul_state.json`、`user://soul.md` 及无水印回执单 PNG 正常落盘且可正常打开导出目录。
3. **双轨外带剪贴板纯净度**：测试终幕“发给某人 / 留给明早自己”复制功能，断言系统剪贴板仅含纯净文本（无多余推广水印、URL 或隐私路径泄露），且短笺演示模式退出后 `soul_state.json` 保持零污染。

---

## 4. 上下游跨模块精确接口契约

| 方向 | 对接模块 | 精确数据/函数契约 | 说明 |
| :--- | :--- | :--- | :--- |
| **Upstream** | M01 / M03 / M05 | `TokenScene JSON`（`scene_id`, `day`, `quadrant`, `verb_id`, `tokens[]`, `valid_outcomes[]`） & 64 格路由表 | L1 静态校验器消费全部静态剧本与 70 行绑定矩阵 |
| **Upstream** | M06 / M07 / M08 | `VerbIntent`, `LevelSpec`, `OBS_*` 障碍表, `ritual_id`（8 项微交互）, `do_not_prompt_reconcile` | L2 驱动真实物理输入并校验零死锁与安全开关裁剪 |
| **Upstream** | M09 / M10 | `SoulLedger` API（`user://soul_state.json` `schema_version: 3`, `remove_entry_atomic()`, `resolve_finale_variant()`） | L2/L3 校验三域隔离、5 步硬删与 6 种平权终幕解析 |
| **Upstream** | M11 / M12 / M13 / M14 | `ArtPaletteTokens`, 24 槽位 `.glb`, `CameraRig.get_quad_focus_anchor()`, `VfxCoordinator` 信号 | L4 驱动机位切换、渲染截图采样与对比度审计 |
| **Upstream** | M17–M22（UI/无障碍/音频/架构） | `TestAnchor` 语义接口（`get_anchor_screen_pos(test_id)`）、`--mute`/`--large-text`/`--safe-mode` 启动参数 | L3 无硬编码像素回放与多无障碍开关联合回归 |
| **Downstream** | 工程构建与发行管线 | `qa_gate.sh` / CI Exit Code (`0` PASS, `1` FAIL) + `V8_SMOKE_JSON` + `qa_report.json` | 阻断不合规 PR，作为 P0 赛前封版与 V1.0 发版唯一准出凭据 |

---

## 5. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 测试层级 | P0 赛前路演版（2026-12-27 封版必达） | V1.0 完整正式版（商业级全量补齐） |
| :--- | :--- | :--- |
| **L1 静态门禁** | 修复横屏 `1280x720` 契约冲突；扩展字形扫描至 JSON/TSCN；校验 P0 三笔短笺 + 6 关代数与反说教黑名单 | 全量覆盖 18 关 × `L1`–`L6` × `A`–`G`/`M` 变体、64 格路由、24 槽位 `.glb` 与 GL Compatibility Shader 静态扫描 |
| **L2 Headless 烟测** | 升级至 `V8_SMOKE_JSON` 骨架，校验 P0 关卡真实 `VerbIntent`、零 `OrphanNode` 与 `soul_state.json` v3 基础读写 | 18 关全多解遍历、64 格随机因果模拟、5 步物理零残留硬删全链路与零 `Resource` 泄漏压测 |
| **L3 确定性回放** | `rehearse.gd` 引入 `TestAnchor` 语义锚点，覆盖 P0 短笺 + 6 关快速线（鼠键 + 触屏 + 防半途松手） | 补齐 18 关 + 4 象限幕间、静音/大字/低压安全轨及高频连点防重入故障注入 |
| **L4 视觉回归** | 5 幕基准色板与关键字幕 WCAG ≥ 4.5:1 自动对比度检查（修复 v7.4 `1.10:1` 缺陷） | 24 帧全矩阵 Golden SSIM 差分、16:9 与移动端安全区双分辨率比对、双渲染后端一致性校验 |
| **L5 实机烟测** | Linux/Windows/Android P0 导出包离线启动、剪贴板纯净度与投屏 `--letter` 全屏直达校验 | 全平台冷启动、多周目存档槽位迁移、导出目录读写与真实触屏设备手感复测 |

---

## 6. 实测风险与缓解对策

1. **旧契约与工程配置冲突风险**：[validate_v61_contract.py](file:///home/dianrobot/pkson/docs/research/scripts/validate_v61_contract.py#L21-L23) 仍强锁竖屏 `1280x720 横屏`，直接运行会误报失败。**缓解**：重构为 `validate_v80_contract.py`，以 M01 裁决的 `1280x720` 横屏 + 移动端 Safe-Rect 为准，保留历史 v6.1 仅作归档参考。
2. **伪测试（Mock 状态篡改）风险**：[main.gd](file:///home/dianrobot/pkson/unruly_words/scripts/main.gd#L1523-L1545) 直接赋值内部变量导致真实输入链断裂仍能报绿。**缓解**：L2 与 L3 严禁直接修改玩法内部状态字段，所有通关必须由标准输入事件或 `VerbIntent` 经物理状态机推进。
3. **跨平台图形环境无头截图差异**：Headless 模式下无法抓取真实渲染帧（如 [rehearse.gd](file:///home/dianrobot/pkson/unruly_words/tests/rehearse.gd#L8,L39) 所述）。**缓解**：CI 采用 `xvfb-run` + Mesa/Vulkan 渲染执行 L4，并与本地开发机渲染基准分离阈值容差（`SSIM >= 0.97`）。
4. **字库遗漏导致运行时方框字**：[subset_wordshop_font.py](file:///home/dianrobot/pkson/tools/subset_wordshop_font.py#L8) 仅读取 `.gd`。**缓解**：将字形采集源扩展至 `scripts/`、`scenes/` 与 `data/*.json`，并纳入 L1 阻断项。
