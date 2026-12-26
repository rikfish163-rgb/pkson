<!-- module_id: M21 | pillar: 技术与架构 | priority: P0 核心骨架 | status: ISSUES | tags: 离线与AI, 防幻觉护栏, 降级策略, 技术与架构, 隐私合规 -->

# M21 · AI Systems & Offline-First Architect 设计规格书（《字不听话》v8.0）

> **模块编号**：`M21`（技术与架构支柱）  
> **核心定位**：确立「100% 离线确定性通关 + 可选轻量 AI 增强回响」混合架构，划定游戏主流程零网络依赖红线，为可选联网微光模式建立 Strict JSON Schema、黑名单拦截、`#ID` 溯源真值校验、`state_epoch` 竞态防幽灵、`3.5s` 静默无弹窗降级与全链路隐私安全防线。

---

## 1. 模块目标与相对旧版（v7.4）的核心跃升对比

### 1.1 仓库现状核查（实测基线）
经核查仓库现有代码与文档：
1. `unruly_words/scripts/soul_journal.gd`（L1–43）仅直接拼接写入 `user://soul.md`，无 `user://soul_state.json` 单一真相源、`state_epoch` 竞态版本号、三域隔离或 `.bak` 清理逻辑；`README.md`（L84）明确当前 v7.4 为纯离线游玩、不调用生成式模型。
2. `unruly_words/export_presets.cfg`（L66、L163）中 Android 与 Android emulator 预设当前均设为 `permissions/internet=false`。
3. `docs/specs/soul_md_architecture.md`（L137–520）原为早期独立应用原型设计，其中 Prompt 1（`life_fragment_parser`）允许模型生成 `soul_patches` 直接写入 `soul.md` 并提取 `emotion_state.valence`，**与 v8.0 总宪章“严禁 LLM 改写账本、严禁持久化 `model_inference`”红线存在冲突，必须裁切重构**。
4. `tools/subset_wordshop_font.py`（L8–18）当前仅扫描 `(game / "scripts").glob("*.gd")` 中的字符生成 `PaperDesk.ttf` 子集，无法覆盖未来 JSON 模板、玩家自由输入短笺与可选 AI 回响的动态汉字。

### 1.2 v7.4 → v8.0 核心跃升矩阵

| 维度 | v7.4 原型现状 | v8.0 M21 商业级混合架构 |
| :--- | :--- | :--- |
| **网络与通关模型** | 纯静态 3 笔 / 6 关，无可选动态文本扩展接口 | **100% 离线确定性通关底座 + 默认关闭的可选联网微光增强双通道** |
| **玩家自由输入处理** | 无自由短笺与响应分级 | **零 LLM 四档前置本地护栏（Tier A/B/C/D）+ `do_not_prompt_reconcile` 硬锁** |
| **AI 权限边界** | 无接入（早期 `soul_md_architecture.md` 曾拟由 LLM 提取 patch） | **彻底剥夺 LLM 写账本权**：仅限 `coaster_free_note` 与 `glimmer_draft` 两处只读微光润色 |
| **防幻觉与溯源** | 无 | **四重防线**：<600 token 白名单输入 + Strict JSON Schema + 鸡汤/和解正则黑名单 + `#ID` 真值核验 |
| **异步竞态与降级** | 无 HTTP 异步栈 | **`state_epoch` 迟到包首行丢弃 + `3.5s` 硬超时静默无弹窗降级**至 64+ 条本地模板库 |
| **安全、隐私与合规** | 无密钥隔离与运行期披露规范 | **源码零硬编码密钥**、BYOK 独立凭据区、零原文落盘日志、字体防方框 fallback、显式双层披露 |

---

## 2. 红线划定：100% 离线确定性内核 vs 可选微光增强边界

### 2.1 绝对离线红线（Zero-Network Mandatory Core）
以下系统 **100% 在本地离线确定性执行，绝对禁止引入任何网络请求或 LLM 判断**：
1. **主线叙事与关卡推进**：5 幕 18 主线关（`LVL_01`–`LVL_18`）、4 个空间幕间（`INT_01`–`INT_04`）、Day 1–25 绝对单调日历及多解合法结局判定。
2. **六大物理文字动词与触觉仪式**：`VERB_STRIKE`（含反向拖回 >=45% 实时消退）、`VERB_REORDER`、`VERB_WEDGE`、`VERB_MARQUEE`、`VERB_CORRAL`、`VERB_IMPRINT`，以及四象限（`QUAD_DESK`、`QUAD_WINDOW`、`QUAD_KITCHEN_CORNER`、`QUAD_SHELF`）全部 8 项空间触感仪式。
3. **64 格无感分流路由**：`L1–L6`（6 组生活境遇）× `A–G / M`（8 组心理冲突）的纯函数路由与桌边静物切换。
4. **白盒手账与 5 步零残留硬删**：`user://soul_state.json`（`schema_version: 3`）权威写盘、单向编译 `user://soul.md`、`delete_memory(entry_id)` 原子事务与 `.bak/.tmp` 清除。
5. **终幕演化与现实外带**：`resolve_finale_variant`（6 种平权终幕变体）、22.0s 五拍《同一张桌子，三个晚上》匹配剪辑、`N5_LINGER` 自由回望、双轨平权无水印现实外带（PNG/剪贴板/手账摘要）。

### 2.2 可选「联网微光增强模式」（Opt-in Glimmer Mode）严格作用域
- **出厂默认**：`online_glimmer_enabled = false`，冷启动及完整通关**不发起任何 DNS/HTTP 请求**。
- **启用前提（双重显式门禁）**：
  1. 玩家主动进入设置页打开「可选联网微光增强」开关并确认《外发数据与隐私告知书》；
  2. 仅在 **Post-V1.0 实验插件（`WBS-V1-18`，P2 暂缓，不入 P0 与 V1.0 包）** 中由用户主动安装并配置 BYOK 凭证；**P0 与 V1.0 正式版 100% 纯离线零联网**。
- **唯一允许的 2 个增强场景（非阻断、随时可跳过）**：
  1. **`SLOT_COASTER_ECHO`（`QUAD_DESK` 茶杯垫自由短笺）**：玩家在临界轻推时刻输入可选短句（建议 ≤30 字）后，生成 1–2 句克制具象的桌面微光回响（常规 ≤60 字，低电量/极简模式下 ≤18 字），绝不写入 `soul_state.json` 作为模型人格推断。
  2. **`SLOT_GLIMMER_DRAFT`（`N5_LINGER` / `QUAD_SHELF` 现实连接草稿微调）**：玩家主动点击“改成适合发给现实中某人的口吻”时，基于当前存活 `entries` 中的 `#ID` 真实细节，润色 `light`（极轻破冰）与 `warm`（坦诚暖意）两版低羞耻发送草稿，供玩家手动复制，**永不自动发送**。

---

## 3. 核心架构数据流、状态机与防幻觉护栏设计

### 3.1 端到端混合调度架构（Mermaid）

```mermaid
flowchart TD
    IN["玩家输入 / 触发点<br/>(茶杯垫短笺 或 微光草稿)"] --> G0["Stage 0 · 本地同步最高优 CrisisSafetyGate<br/>(M18 极端危机词短路闸门)"]
    G0 -->|"命中极端危机词"| CRISIS["零落盘 / 零外传<br/>静默弹出 M18 离线公益热线卡"]
    G0 -->|"安全通过"| G1["1. 本地四档护栏前置分类 (仅驻内存，不落盘)<br/>(Tier A/B/C/D + do_not_prompt_reconcile)"]
    G1 -->|"P0 & V1.0 正式版 (100% 纯离线)<br/>或 Tier A / Tier D"| OFFLINE["OfflineFallbackEngine<br/>(64+ 模板库 + 本地安全回引 · 0% 运行时 LLM)"]
    G1 -->|"仅 Post-V1.0 实验插件 (WBS-V1-18)<br/>Tier B/C 且用户主动装插件并开启 BYOK"| PACK["2. 构造最小白名单上下文<br/>(&lt;600 tokens, 记录 bound_epoch)"]
    PACK --> HTTP["3. 异步 HTTPRequest + 3.5s 硬超时 Timer"]
    HTTP -->|"超时 / 断网 / 异常"| OFFLINE
    HTTP -->|"200 OK"| EPOCH{"4. state_epoch 校验<br/>bound_epoch == ledger.state_epoch?"}
    EPOCH -->|"不匹配"| DROP["首行静默丢弃迟到回包"]
    EPOCH -->|"匹配"| VALIDATE["5. Strict Schema + 黑名单正则 + #ID 真值校验"]
    VALIDATE -->|"不通过"| OFFLINE
    VALIDATE -->|"通过"| RENDER["渲染温和气泡 / 双档草稿 (仅驻内存)"]
```

### 3.2 本地前置四档响应护栏（零 LLM 确定性裁决）
复用并深化 `04` / `05` 蓝图规范：四档护栏**永远先于网络请求在本地同步执行**，且只决定“如何接住可选短笺”，**绝不对 `VERB_*` 词块编辑结果打分**。

| 档位 | 纯本地触发规则（正则 + 动作上下文） | 联网网关策略（P0/V1 均纯离线） | 本地确定性输出表现 |
| :--- | :--- | :--- | :--- |
| **Stage 0（危机短路 `CrisisSafetyGate`）** | 命中 M18 极端自伤/危机词表 | **最高优本地同步阻断，严禁落盘、严禁任何外传** | 静默呈现 M18 离线公益援助热线卡，不记入 `soul_state.json` |
| **Tier A（静音/在场）** | 空文本、仅点 `QUAD_*` 物理道具、或整句匹配 `^(嗯\|哦\|好\|行\|在)+[。~～]*$` | **直接短路，不发请求** | 角色安静接住（如灯丝微暖/水杯轻放，≤10 字确认在场），零惩罚、零追问。 |
| **Tier B（具象轻推）** | 提及桌边物件（饭/汤/碗/灯/雨/窗/笔记）或未命中 A/C/D 的普通陈述 | 允许进入联网微光通道（若 Opt-in=ON） | 优先绑定存活 `#ID` 与 `L1–L6` 线索生成具体回甘；离线时精确回引 ≤18 字原话片段。 |
| **Tier C（东亚嘴笨套话）** | 命中词表：`加油\|会好的\|一切都会好\|别想太多\|坚强\|向前看\|振作\|想开点\|别内耗` | 若 Opt-in=ON 可送出，Prompt 强注入 `tier_c_ladder` 规则；否则走本地 | **接住善意 + 诚实体感 + 桌面物件递梯**（如“知道你想让我好受点……这会儿脑子停不下来，先陪我把凉水换掉？”），绝不批判说教。 |
| **Tier D（明确伤害/煤气灯）** | 仅明确否定词：`别矫情\|太脆弱\|抗压\|就这\|为你好\|忍忍\|大家都这样\|你想太多了` | **强制短路，禁止调用 LLM**（防外部模型顺从煤气灯或剧烈说教） | 礼貌偏头局部退半步（Rupture），桌边立刻提供 **1 厘米零羞耻修复台阶**（点选“刚才我说重了”或无字把温水推近 1cm），不扣分、不锁幕。 |

### 3.3 复用与裁切 `docs/specs/soul_md_architecture.md` 的护栏升级

为避免把旧版 48h 应用的“AI 写记忆”漏洞带入 v8.0，M21 对 `soul_md_architecture.md` 执行**明确继承与废除清单**：

1. **废除项**：废除 Prompt 1（`life_fragment_parser`）中 `soul_patches` 写 `.md` 与 `emotion_state.valence` 提取；**LLM 无权写盘 `user://soul_state.json` 或 `user://soul.md`**。
2. **复用并升级项 A — 白名单输入上下文打包器（`<600 tokens`）**：
   - 仅从 `SoulLedger` 提取最近 ≤3 条 `scope in ["story_fact", "player_action"]` 的**只读白名单证据摘要**（含真实 `entry_id` 如 `e_03`、所属 `day`、对应 `prop_id`）。
   - 注入当前 `quadrant`（`QUAD_*`）、`life_pack`（`L1–L6`）环境物理标签、`interaction_load_mode`（`minimal` / `standard`）及硬布尔锁 `do_not_prompt_reconcile`。
   - **绝对不传**：撤回次数、划字犹豫时长、浅痕坐标、心理猜测标签。
3. **复用并升级项 B — 跨厂商 Strict JSON Schema 契约**：
   - 沿用 `soul_md_architecture.md` 第 4 节规范：禁用 `minItems`/`maxItems`，使用 `anyOf: [{"type": "string"}, {"type": "null"}]` 兼容 OpenAI / Qwen（`json_schema` `strict: true`）、Gemini（`responseJsonSchema`）与 DeepSeek（`json_object` + GDScript 校验）。
   - **Tea Coaster Echo Schema（`coaster_echo_v8`）** 核心字段：
     - `echo_text`: `string`（常规 ≤60 汉字；`minimal` 模式 ≤18 汉字）
     - `cited_entry_ids`: `array<string>`（0–2 个，必须全集命中输入白名单 `entry_id`）
     - `anchor_prop_id`: `string | null`（必须属于当前 `QUAD_*` 合法道具 ID）
   - **Glimmer Draft Schema（`glimmer_draft_v8`）** 核心字段：
     - `cited_entry_ids`: `array<string>`（1–3 个，必须全集命中输入白名单 `entry_id`；冷启动 0 证据时直接短路走本地模板，不调 LLM）
     - `drafts`: `array`（固定 2 条：`tone: "light" | "warm"`，`message_text` ≤70 字）
     - `reality_exit_line`: `string`（低压力收尾提示，如“发完把手机扣上，不用等秒回”，≤24 字）
4. **复用并升级项 C — 黑名单鸡汤词 + 说教腔 + 和解禁词三合一正则拦截**：
   - **11 词鸡汤黑名单**（继承自 `soul_md_architecture.md:346`）：`你已经很棒了|你值得被爱|宇宙会偏爱你|一切都会好起来的|抱抱你|加油|正能量|做最好的自己|你是独一无二的|没关系的|未来可期`。
   - **反咨询室腔/AI 肉麻词库（对齐 M05）**：`我理解你的感受|抱持|课题分离|内在小孩|原生家庭创伤|亲爱的|感恩有你|永远陪着你|情绪价值`。
   - **`do_not_prompt_reconcile` 硬锁词库**：当开关开启时，若回包命中 `爸爸|妈妈|父母|爸妈|家里人|原谅|和解|血浓于水|体谅他们` 任一正则，立即判定越权并作废回包。
5. **复用并升级项 D — `#ID` 溯源真值校验**：
   - 解析出 `cited_entry_ids` 后，逐条比对本次快照白名单 `allowed_ids`；**只要出现任何未授权 ID 或已硬删 ID，整包判伪造并丢弃，静默转本地降级**。

### 3.4 `state_epoch` 竞态隔离与 `3.5s` 静默无弹窗降级状态机

| 状态 / 事件 | 状态流转与动作 | 关键不变量 |
| :--- | :--- | :--- |
| `IDLE` → `PRECHECK` | 执行 Tier A/B/C/D 分类与冷启动检测 | 耗时 `<1ms`，同步纯函数 |
| `PRECHECK` → `REQUESTING` | 捕获 `bound_epoch = ledger.state_epoch`；启动 `3.5s` 单次 `SceneTreeTimer` 与异步 `HTTPRequest` | 同一时刻只允许 1 个在途请求；新输入立即取消旧请求 |
| 触发 `scene_changed` / `verb_committed` / `delete_memory` | `SoulLedger` 自增 `state_epoch += 1`，调用 `OptionalLlmGateway.invalidate_inflight()`（执行 `http.cancel_request()` + 清空 `llm_turn_buffer`） | 任何状态变更立即作废一切旧请求 |
| `HTTPRequest.request_completed` | **首行检查**：`if bound_epoch != ledger.state_epoch: return`（静默丢弃迟到回包） | 迟到包绝不渲染、绝不触发音效或状态变更 |
| `Timer(3.5s)` 超时 / HTTP 异常 / 校验失败 | 记录内存中脱敏错误计数（不落盘原文），立刻调用 `OfflineFallbackEngine.resolve(ctx)` 返回同结构 `EchoResult` | **绝对零弹窗、零红色报错、零重试等待转圈** |

### 3.5 `OfflineFallbackEngine` 本地确定性模板库设计
- **覆盖矩阵**：`L1–L6`（6 组生活境遇）× `A–G/M`（8 组冲突倾向）× `4` 个象限焦点（`QUAD_*`）× `Tier A/B/C/D`，核心交叉槽位预置 **≥64 条**克制口语模板（P0 路演版先精雕与 `LVL_02/LVL_03/LVL_07/LVL_08/LVL_13/LVL_17` 对应的 18 条黄金模板，V1.0 补齐全 64+ 条）。
- **本地安全原文回引（Zero-LLM Grounding）**：在 `Tier B` 本地降级时，从玩家当幕或上一幕已提交的 `entries`（`scope == "player_action"` 且未被删除）提取 `raw_text` 安全短片段（截断 `≤18` 汉字，避开停用词与 `do_not_prompt_reconcile` 禁忌词），嵌入手账级具象句式（例：“刚翻到你留下的那句「先吃口热的」——桌边这碗正好还温着。”）。

---

## 4. 模块接口契约（严格对齐 Wave 1 冻结命名）

### 4.1 统一数据形状（`EchoRequestCtx` & `EchoResult`）

```json
{
  "request_ctx": {
    "bound_epoch": 14,
    "node_id": "LVL_08",
    "day": 11,
    "quadrant": "QUAD_KITCHEN_CORNER",
    "life_pack": "L2",
    "conflict_tag": "C",
    "interaction_load_mode": "standard",
    "do_not_prompt_reconcile": true,
    "slot_type": "SLOT_COASTER_ECHO",
    "player_text": "今天不想加班了，想喝热汤",
    "whitelist_entries": [
      { "id": "e_03", "day": 6, "prop_id": "desk_soup_bowl", "fact": "留过半碗热汤" }
    ]
  },
  "echo_result": {
    "source": "offline_fallback",
    "echo_text": "汤还在砂锅里温着。今晚把第七版先合上。",
    "cited_entry_ids": ["e_03"],
    "anchor_prop_id": "desk_soup_bowl",
    "drafts": []
  }
}
```

### 4.2 上下游接口契约表

| 方向 | 对接模块 | 接口 / 信号名 | 契约说明 |
| :--- | :--- | :--- | :--- |
| **上游输入** | **M05 / M07** | `SceneContext` (`scene_id`, `day`, `quadrant`, `L1–L6`, `A–G/M`) | 提供当前场景日历、四象限坐标与无感分流路由标签，供 `OfflineFallbackEngine` 精准选词 |
| **上游输入** | **M06 / M08** | `CoasterNoteSubmitted(raw_text, prop_id)` | 仅在玩家主动于茶杯垫/微光面板提交时触发；普通 `VERB_*` 物理编辑绝不请求 AI |
| **上游查询** | **M09 (`SoulLedger`)** | `get_whitelist_snapshot() -> {state_epoch, do_not_prompt_reconcile, entries}` | 仅返回只读白名单事实快照（含 `schema_version: 3`）；M21 **禁止调用任何写入方法** |
| **上游通知** | **M09 (`SoulLedger`)** | `signal state_invalidated(new_epoch: int)` | 切幕或 `delete_memory` 时立即触发，M21 递增校验证号并调用 `HTTPRequest.cancel_request()` |
| **下游输出** | **M16 / M18 (UI、HUD 与无障碍安全)** | `signal echo_resolved(bound_epoch: int, result: EchoResult)` | 输出统一气泡/草稿结构体（无论来自离线模板还是在线润色，UI 表现完全一致无割裂） |
| **下游输出** | **M10 (`N5_LINGER`)** | `request_glimmer_draft(target_slot, opt_in_online: bool)` | 仅在终幕后患者主动点击“改成适合自己的话/带给某人”时返回 `light/warm` 草稿，无自动发信权限 |

---

## 5. 安全、隐私与合规披露策略

1. **凭据与密钥安全（Zero-Hardcode Policy）**：
   - 严禁在仓库代码、`project.godot`、`.pck` 或 `.apk` 中硬编码任何 API Key 或生产鉴权 Token。
   - 玩家 BYOK 配置的 API Key 仅存储在独立隔离配置 `user://.secrets.cfg`（不随 `user://soul.md` / `user://soul_state.json` / 导出回执 PNG 分享），打印日志时强制掩码为 `sk-****`；执行「清除个人隐私数据」时连同 `user://.secrets.cfg` 一并物理删除。
   - 赛场演示代理端点（如有）仅支持 TLS (`https://`) 或本地回环 (`http://127.0.0.1`)，禁止明文 HTTP 公网传输 Key。
2. **PII 与零留存约束**：
   - 严禁把玩家原文或 API 原始返回体写入磁盘日志文件（`user://logs/`）。
   - 执行 M09 `delete_memory(entry_id)` 时，M21 同步清空内存 `llm_turn_buffer` 与最近一次回响缓存，保证无“幽灵记忆”。
   - 首次开启「联网微光增强模式」前，必须弹窗明示：**“仅当前输入的短句与手账中勾选/存活的少量简短事实会发送至您指定的第三方模型接口；游戏本身不收集、不上传任何行为时长或人格侧写。”**
3. **Android 权限与字体合规（针对实测缺口）**：
   - **Android 权限**：`unruly_words/export_presets.cfg`（L66、L163）保持 `permissions/internet=false`。**P0 与 V1.0 正式版均保持操作系统级零联网权限**，与 M26 商店/评委「0% 运行时 LLM」披露 100% 一致；BYOK 联网能力仅存于独立的 Post-V1.0 实验插件分支（`WBS-V1-18`）。
   - **字体防方框（Tofu）保护**：针对 `tools/subset_wordshop_font.py`（L8）仅抓取 `*.gd` 字符串的问题，必须为 `PaperDesk.ttf` 配置 `FontVariation.fallbacks`（指向系统 CJK `SystemFont`）并将离线模板 JSON 纳入子集扫描输入，确保任何动态回响与玩家短笺不出现 `□` 方框。
4. **多平台与发行透明披露**：
   - 在 `README.md`、`unruly_words/assets/external/SOURCES.md` 与游戏「关于」页明确分层声明：**① 开发期 AI 辅助范围；② 运行时默认 100% 离线确定性引擎（无生成式模型调用）；③ 可选联网微光模式的自愿开启与第三方端点自备属性**，对齐 Steam / TapTap / 独立游戏竞赛审查合规要求。

---

## 6. P0 赛前路演版 vs V1.0 完整正式版范围切分

| 能力项 | P0 赛前路演版（3 分钟精剪切片） | V1.0 完整正式版（5 幕 18 关全量） |
| :--- | :--- | :--- |
| **运行模式** | **100% 纯离线确定性执行**（Android `permissions/internet=false`） | **100% 纯离线确定性执行**（Android `permissions/internet=false`，0% 运行时 LLM；BYOK 明确延期至 Post-V1.0 实验插件） |
| **本地护栏与降级** | 四档护栏（Tier A/B/C/D）+ `do_not_prompt_reconcile` 硬锁 + `state_epoch` 框架 + 18 条路演黄金模板 | 完整 64+ 条（`L1–L6` × `A–G/M` × `QUAD_*`）离线模板库 + 18 字安全原话本地回引引擎 |
| **联网增强管线** | **禁用**（100% 纯离线，0% 运行时 LLM） | **禁用（延期至 Post-V1.0 实验插件 `WBS-V1-18`）**：四厂商 BYOK 适配器不打入 P0 或 V1.0 发布包 |
| **字体与安全披露** | `subset_wordshop_font.py` 纳入 P0 模板文本 + `SOURCES.md` / 标题页离线声明 | 挂载系统 CJK `SystemFont` fallback 链 + 设置页隐私告知弹窗 + `user://.secrets.cfg` 物理清除 |

---

## 7. 可验证的验收标准（区分实测现状与待实现目标）

### 7.1 实测现状（已验证基线）
- `unruly_words/scripts/soul_journal.gd`（L1–43）仅实现 `user://soul.md` 写入与 `.tmp` 替换，尚未包含 `soul_state.json`、`state_epoch` 与 `.bak` 清理。
- `unruly_words/export_presets.cfg`（L66、L163）当前 Android 导出预设 `permissions/internet=false`。
- `tools/subset_wordshop_font.py`（L8）仅读取 `unruly_words/scripts/*.gd` 文本，未包含 JSON 模板与运行时 CJK fallback。

### 7.2 待实现验收门禁（V8.0 交付必测）
1. **离线 100% 通关测试**：在断网 / Android 飞行模式下，走完 18 关、4 幕间、64 格无感路由及 6 种终幕变体，抓包确认出站网络请求数为 `0`，无任何异常弹窗。
2. **四档护栏与硬锁单测**：对“嗯”、“先热碗汤”、“加油会好的”、“别矫情”四组输入执行自动化测试，验证 Tier A/B/C/D 100% 确定性命中；开启 `do_not_prompt_reconcile` 后对全部离线模板与模拟回包执行正则扫描，父母和解词汇命中数为 `0`。
3. **竞态与 3.5s 降级压测**：注入 `5.0s` 延迟 Mock 响应并在 `1.0s` 触发 `delete_memory` 或切幕，验证 `state_epoch` 递增、`HTTPRequest.cancel_request()` 执行、迟到包被首行丢弃（0 幽灵渲染），且 `3.5s` 时无缝输出 `OfflineFallbackEngine` 结果。
4. **防幻觉拦截测试**：向校验器喂入含伪造 `#e_999`、鸡汤黑名单（如“你已经很棒了”）或畸形 JSON 的测试载荷，确认 100% 被拦截并降级本地模板，且 `soul_state.json` 与 `soul.md` 字节级无变化。
5. **隐私与字形安全审计**：全工程搜索明文 API Key 为 `0`；执行硬删后检查 `user://` 无残留玩家原文日志；在茶杯垫输入生僻汉字验证无 `□` 方框渲染。
---

> **P0 范围权威绑定（对齐 M25 `WBS-P0-01..08`）**：P0 赛前 14 净工时窗口严格执行零重写策略，仅交付 M25 冻结的 `Gate-P0-01..06` 必保项；本模块中涉及重型架构重构、多象限 3D 精模替换、6 总线 48 Foley 与全量 22 节点扩展均按 M25 排入 V1.0 M1–M3 里程碑。

## 权威修订附录（Round-1 Codex/Gemini 审计闭环 · 2026-12-26）

1. **P0 与 V1.0 100% 纯离线发布裁决（关闭 Gemini B-04 & Codex MAJOR-06）**：为确保零隐私泄露、零联网权限（`permissions/internet=false`）及与 M26 评委/Steam/TapTap 披露 100% 一致，**P0 与 V1.0 正式版均严格 0% 运行时 LLM 调用**，全部主线与分支由本地确定性状态机驱动。本文件所述 BYOK 联网微光增强明确降级为 **Post-V1.0 可选独立插件规划**。
2. **Stage 0 `CrisisSafetyGate` 最高优本地短路（关闭 Gemini B-02）**：无论本地模式还是 Post-V1.0 实验插件，所有自由文本输入进入系统前必须先同步通过本地 `CrisisSafetyGate`；命中极端危机词立即阻断落盘、阻断联网并静默呈现 M18 离线公益热线卡。Tier A–D 判定仅驻留内存，绝不写入 `user://soul_state.json`。
