# `soul.md` 灵魂与透明记忆机制架构规格书

> 项目：2026 Weipai Pi-Hackathon（主题：「我爱你」）  
> 定位：情感镜子（非赛博代餐）——帮用户看见“我值得被爱”，并把爱流向现实中在乎的人  
> 核心参考：Muse / OpenClaw `SOUL.md` + `USER.md` + `MEMORY.md` Markdown-as-Soul 范式  
> 文档目标：提供即插即用的架构设计、标准文件规范、防幻觉增量蒸馏管线、Prompt 与 JSON Schema 工程包及 48 小时极简落地指南。

---

## 1. 机制调研：Muse 与 `soul.md` 范式拆解

### 1.1 什么是 Markdown-as-Soul（Muse / OpenClaw 范式）

在传统 Agent 与 AI 伴侣产品中，长期记忆通常被埋在不可见的向量数据库（Vector DB）或隐式微调权重里。以 **Muse**、**OpenClaw** 为代表的新一代个人智能体采用了 **Markdown-as-Soul（文件即灵魂）** 范式：将智能体的人格契约、用户画像、长期记忆与演化历史全部沉淀为一份或多份人类可读、可直接编辑的纯文本 `.md` 文件（典型分层为 `SOUL.md` 人格与边界、`USER.md` 用户偏好、`MEMORY.md` 长期情景与语义记忆）。

其核心设计模式可以归纳为四点：

1. **单一事实源（Single Source of Truth）**：模型每次对话前实时读取 `.md` 文件注入 System Context，不再依赖散落在多轮对话里的隐式状态。
2. **白盒透明与所有权回归（Radical Transparency & User Ownership）**：AI 记住了你什么、用什么态度和你说话，全部摊开在文本里。用户删掉一行，AI 就彻底忘掉；用户改掉一条规则，AI 下一秒就生效。
3. **语义锚点与区块化更新（Sectioned Incremental Patching）**：文件按 `##` 二级标题和注释锚点分区，系统不每次重写全文，而是通过结构化提取对特定区块执行增量 Append / Merge / Prune，兼顾可读性与确定性。
4. **可追溯的记忆演进（Diffable & Auditable Memory）**：每一次记忆写入都伴随时间戳、来源索引和变更日志（Changelog），让“AI 懂你”变成可审计的事实链，而不是玄学猜心。

### 1.2 为什么 `soul.md` 能根治传统 AI 伴侣的四大顽疾

| 传统 AI 伴侣痛点 | 根源 | `soul.md` 范式的解法 |
| :--- | :--- | :--- |
| **健忘与上下文割裂（Amnesia）** | 对话窗口截断，向量检索召回碎片、缺少人物与情绪主线 | 高密度蒸馏后的 `soul.md` 常驻 Context 头部（控制在 1.5k–2.5k tokens），保证核心关系与情绪节律永不掉线 |
| **人格漂移（Persona Drift）** | 长对话后被用户情绪带偏，逐渐退化为默认客服腔或过度迎合 | 顶部锁定不可随意改写的 `## 镜像定位与交互边界`，每轮强约束语气与反讨好原则 |
| **黑盒惊悚感（Black-box Creepiness）** | 后台悄悄建画像，某天突然冒出一句“你上周好像很焦虑”，让用户感到被监控 | 所有记忆明文可见、可点击溯源到原始日记/账单/备忘 `#ID`，用户可一键删除或锁定 |
| **油腻鸡汤与空洞讨好（Sycophantic Cliches）** | 缺少真实生活锚点，模型只能靠“你很棒/你值得被爱/抱抱你”这类泛化模板敷衍 | 强制模型引用 `soul.md` 中的真实证据条目生成反馈；没有证据时宁可安静陪伴，绝不编造安慰 |

### 1.3 为什么它天然契合 48h Hackathon 与「情感镜子」定位

- **产品哲学完全同频**：我们不做把用户锁在屏幕里的“赛博恋人代餐”，而是做一面照见真实生活的“情感镜子”。镜子本身必须是透明的——`soul.md` 让用户直观看到：“原来不是 AI 在演戏爱我，而是我自己的生活碎片里，本来就藏着这么多被爱与爱人的证据。”
- **零基础设施负担**：不需要在 48 小时内折腾向量库、Embedding 管线、图数据库或复杂的微调服务。一份本地/SQLite 存储的 Markdown 字符串 + 前端渲染与 Diff 高亮组件，2 小时就能跑通完整闭环。
- **极强的评委演示爆发力**：普通 AI 应用的“记忆”只能靠嘴说“我记住了”；而我们在 Demo 里直接侧滑打开 `soul.md`，现场展示一条随口记下的奶茶账单或深夜叹气如何实时“长”进灵魂文件并带出高亮 Diff，技术辨识度与产品完成度瞬间拉开差距。

---

## 2. 本项目 `soul.md` 标准结构规范 + 完整示例文件

为了在 48 小时内保持极致清晰，本项目将 OpenClaw 的三文件模式收敛为**单文件五分区（Single-File, Five-Section）**的 `soul.md`，同时保留机器可解析的 HTML 注释锚点（`<!-- SECTION:... -->`）和行级来源索引。

### 2.1 五大标准分区规范

1. **`## 1. 镜像定位与交互边界`（只读为主，用户可手动微调）**
   - 声明 AI 作为“情感镜子”的身份、克制温柔的语调、反讨好/去鸡汤禁令，以及绝对不替代现实亲密关系的边界。
   - 蒸馏管线**禁止自动修改**此区块。
2. **`## 2. 我值得被爱的真实证据`（高频增量，向内看见）**
   - 记录用户照顾自己、克服困难、微小坚持、被生活善待的客观事实。
   - **强制溯源格式**：`- [YYYY-MM-DD | 来源: <日记|账单|备忘> #<ID>] <客观事实描述>（<短标签>）`（例如 `（自我照顾）`）
   - 若用户手动编辑某行，系统自动附加 `[user-locked]` 标记，后续自动蒸馏禁止覆盖。
3. **`## 3. 我在乎的人与关系微光`（按人物聚合，向外连接）**
   - 以 `### <人物称呼>（<关系标签>）` 作为子区块，聚合三类低噪信息：
     - **牵挂细节**：对方的习惯、身体状况、喜好、近期动态；
     - **对方善意**：对方曾做过的小事（带 `[日期 | 来源 #ID]`）；
     - **未说出口的话**：用户想说却不好意思开口的感谢、愧疚或想念（供「关系微光卡」生成低羞耻草稿）。
4. **`## 4. 情绪节律与低电量守护协议`（模式提炼，保护体验）**
   - 记录用户高耗能时段、特定压力触发点（如周日晚间、发薪前、加班后）、以及明确偏好的回应策略（例如“低电量时只给一句确认+静音陪伴，不追问原因、不列建议清单”）。
5. **`## 5. 灵魂演化日志 (Soul Changelog)`（滚动窗口，保留最近 20 条）**
   - 仅保留简要变更记录，供用户随时回看 AI 是在哪一刻读懂了自己的某个侧面。

### 2.2 完整示例文件（可直接用于 Demo Seed 数据）

```markdown
---
soul_version: "1.4"
user_alias: "阿澈"
last_updated: "2026-04-17T22:40:00+08:00"
token_estimate: 680
---

# soul.md —— 阿澈的情感镜子

<!-- SECTION:BOUNDARIES_START -->
## 1. 镜像定位与交互边界
- **角色定位**：我是你生活的澄澈镜面，不是你的赛博恋人，也不替代你现实中的任何一段关系。
- **表达原则**：克制、具体、留白。只引用你真实发生过的生活细节，绝不凭空编造情绪价值。
- **反鸡汤禁令**：禁止使用“你已经很棒了”“宇宙会偏爱你”“一切都会好起来的”“抱抱你”等无锚点套话。
- **连接导向**：当你流露出对现实中某人的牵挂或亏欠时，温和地帮你把这份心意整理成一句低负担、发得出去的话。
<!-- SECTION:BOUNDARIES_END -->

<!-- SECTION:SELF_LOVE_EVIDENCE_START -->
## 2. 我值得被爱的真实证据
- [2026-04-12 | 来源: 账单 #B081] 加班到 21:30 没吃晚饭，没有硬扛，给自己点了一碗热番茄牛腩面并加了煎蛋。（自我照顾）
- [2026-04-14 | 来源: 日记 #D103] 方案被驳回后情绪跌谷底，但没有整夜内耗，而是下楼走了 25 分钟，还拍了路灯下的梧桐叶。（情绪自救）
- [2026-04-16 | 来源: 备忘 #M042] 提前两天买好了妈妈降压药的替换装，并贴了大字服用标签。[user-locked]（细心与担当）
- [2026-04-17 | 来源: 账单 #B094] 即使预算紧张，依然保留了每周五给自己买一束 19.9 元小雏菊的习惯。（生活仪式感）
<!-- SECTION:SELF_LOVE_EVIDENCE_END -->

<!-- SECTION:RELATIONSHIPS_START -->
## 3. 我在乎的人与关系微光

### 妈妈（家人）
- **牵挂细节**：最近换季膝盖容易酸；习惯晚上九点半睡觉，不喜欢太晚接电话但会看微信留言。
- **对方善意**：
  - [2026-04-10 | 来源: 日记 #D098] 快递寄来两罐自己腌的糖蒜，箱子缝隙里塞满了折好的超市塑料袋，说怕我买菜没袋子用。
  - [2026-04-15 | 来源: 备忘 #M039] 语音里反复问最近降温有没有把薄羽绒服找出来，其实她那边比我还冷两度。
- **未说出口的话**：
  - [2026-04-16 | 来源: 日记 #D109] 上次电话里因为加班语气有点冲，一直没好意思道歉，也没说过那两罐糖蒜配面条特别好吃。

### 林屿（大学室友 / 挚友）
- **牵挂细节**：下周二有重要答辩，最近在熬夜改 PPT；爱喝三分糖去冰桂花乌龙。
- **对方善意**：
  - [2026-04-13 | 来源: 账单 #B085] 一起吃宵夜时偷偷把单买了，转账死活不收，只说“等你升职请我吃顿大的”。
- **未说出口的话**：
  - [2026-04-17 | 来源: 备忘 #M045] 想在她答辩前点一杯奶茶送过去，又怕显得太刻意。
<!-- SECTION:RELATIONSHIPS_END -->

<!-- SECTION:EMOTION_PROTOCOL_START -->
## 4. 情绪节律与低电量守护协议
- **高耗能时段**：周日 21:00–23:30（周一前焦虑高发）、工作日连续加班后的深夜。
- **低电量信号词**：“好累”“不想说话”“算了”“随便吧”“今天好长”。
- **守护策略**：
  - 检测到低电量信号时，自动切换为「静音陪伴模式」：回复不超过 2 句话，不提任何改进建议，不追问“发生什么了”。
  - 若用户连续两天凌晨记录疲惫，次日上午温和递出一张「自爱镜面卡」，而非在深夜打扰。
  - [user-locked] 讨厌被说教，不需要复盘工作失误，只需要被确认“今天已经够辛苦了”。
<!-- SECTION:EMOTION_PROTOCOL_END -->

<!-- SECTION:CHANGELOG_START -->
## 5. 灵魂演化日志 (Soul Changelog)
- `2026-04-17 22:40` | +自爱证据 `#B094`（周五买小雏菊） | +关系备忘 `林屿 #M045`
- `2026-04-16 23:12` | +关系未出口的话 `妈妈 #D109`（电话语气冲的内疚与糖蒜）
- `2026-04-16 18:05` | 用户手动锁定条目 `#M042` 与低电量守护偏好
- `2026-04-14 22:50` | +自爱证据 `#D103`（情绪低谷时出门散步 25 分钟）
<!-- SECTION:CHANGELOG_END -->
```

---

## 3. 增量蒸馏与防幻觉更新机制（Soul Distillation Pipeline）

用户日常输入往往极度随意（例如随手打一句：“又加班到十点，点了个 38 块的烤冷面加肠，妈刚才发微信问我吃没吃我直接回了个嗯，好烦”）。我们需要在不增加用户填表负担的前提下，通过**单次输入 -> 结构化分流 -> 确定性合并 -> 可回滚 Diff**的管线完成 `soul.md` 的安全演化。

### 3.1 端到端数据流架构

```mermaid
flowchart LR
    A["用户随口输入<br/>(日记/吐槽/记账/备忘)"] --> B["Prompt 1: 统一解析器<br/>(JSON Strict Mode)"]
    B --> C["1. 原始记录落库<br/>分配唯一 #ID (如 #B095)"]
    B --> D["2. 灵魂增量 Patch<br/>(evidence / person / protocol)"]
    C --> E["溯源绑定器<br/>注入 [日期 | 来源 #ID]"]
    D --> E
    E --> F["确定性合并引擎<br/>(代码层 Merge + 防覆盖校验)"]
    F --> G["写入 soul.md<br/>+ 追加 Changelog"]
    G --> H["前端实时 Diff 高亮<br/>支持一键撤销 / 编辑 / 锁定"]
```

### 3.2 四重防幻觉与安全护栏（Guardrails）

1. **禁止 LLM 直接重写 `soul.md` 全文（Anti-Rewrite & Append-Only Guard）**
   - LLM 绝对不输出整份 Markdown，只输出极小的**结构化追加补丁（Append-Only JSON Patch）**（包含 `target_section`、`source_record_type`、`person_name`、`fact_text`、`confidence`）。自动管线**只做增量追加，绝不让 LLM 执行修改或删除**，删改权限完全交给用户手动操作。
   - 真正的 Markdown 拼接、区块锚点定位、幂等去重、格式化与版本号自增全部由**确定性后端代码**完成。彻底杜绝模型改丢历史记忆或破坏文件格式。
2. **强制溯源绑定与事实截断（Provenance & Grounding Guard）**
   - 每一条待写入 `## 2` 或 `## 3` 的内容，必须经过代码校验：
     - 必须携带当次原始记录落库生成的真实 `#ID`（如 `#D110`、`#B095`），模型无权捏造历史 ID；
     - `fact_text` 必须严格忠实于用户原话，禁止脑补心理动机（例如用户只说“点了个烤冷面”，允许提炼“加班到十点给自己点了热的夜宵”，禁止脑补“你深爱着这座城市”）；
     - 置信度 `confidence < 0.75` 的碎片直接跳过灵魂写入，仅存原始日记/账单表，宁缺毋滥。
3. **用户主权与防覆盖锁（User-Edit Override Guard）**
   - 当用户在界面手动编辑或点击“锁定”某一行时，前端/后端在该行末尾写入标记 `[user-locked]`（UI 渲染为小锁图标，对用户无干扰）。
   - 合并引擎在执行 `PRUNE`（超限淘汰旧记忆）时，凡命中 `[user-locked]` 的行一律设为不可变（Immutable），直接跳过不淘汰。
   - 每次写入都会在 `soul_snapshots` 表新增一条版本快照，任何自动写入均支持前端 1 秒内点击「撤销本次写入」（直接回滚至上一版本快照）。
4. **Token 预算控制与防膨胀机制（Token Budget & FIFO Prune）**
   - `soul.md` 全文硬上限设为 **2,000 tokens（约 3,000 汉字）**，防止 Prompt 无限膨胀导致推理变慢或注意力分散（48h 阶段直接用 `ceil(len(text) * 0.7)` 估算，无需引入分词器依赖）。
   - **分区配额与极简 FIFO 裁剪**（48h 不引入额外的 LLM 摘要压缩管线，纯代码裁剪即可）：
     - `## 2 我值得被爱的真实证据`：活跃区最多保留 **15 条**；超出时，按“跳过 `[user-locked]` + 淘汰最早日期”移除最旧条目（原始记录仍完整保留在 `life_records` 表中，随时可查）。
     - `## 3 我在乎的人与关系微光`：最多保留最近活跃的 **8 位人物**，每人每类最多 5 条。
     - `## 5 灵魂演化日志`：严格 FIFO 队列，仅保留最近 **20 条**。

---

## 4. 即插即用 Prompt 与 JSON Schema 工程包

以下 3 套 Prompt 与 Schema 已按主流 LLM 结构化输出规范做了跨厂商兼容处理（移除 OpenAI `strict: true` 不支持的 `minItems`/`maxItems`，并用 `anyOf` 替代 `type: ["...", "null"]` 以同时兼容 Gemini / OpenAI / Qwen）：

> **主流 API 适配速查（1 分钟接入）**：
> - **OpenAI / Qwen（兼容 OpenAI SDK）**：直接传 `response_format={"type": "json_schema", "json_schema": <下列整块 JSON>}`。
> - **Gemini（`responseJsonSchema`）**：取内部 `schema` 字段传入即可（去掉外层 `name` / `strict`）。
> - **DeepSeek（仅支持 `json_object`）**：传 `response_format={"type": "json_object"}`，并将内部 `schema` 文本附在 System Prompt 末尾；后端用 Pydantic / Zod 校验即可。

---

### Prompt 1：生活碎片统一解析器（自动分流 + `soul.md` 增量提取）

**调用时机**：用户在首页主输入框提交任意一句话/语音转写文本后立即触发。

#### System Prompt
```text
你是「情感镜子」系统的底层结构化解析器。你的任务是将用户随口输入的日常碎片：
1. 自动分流为对应的生活记录类型（日记 / 账单 / 备忘，一条输入可同时触发多个类型，例如“加班点了38元面条”同时是一条账单和一条日记）；
2. 判断其中是否包含值得沉淀进 `soul.md` 的高价值增量信息；
3. 判断用户当前是否处于“低电量”状态。

严格遵守以下防幻觉规则：
- 只陈述用户原话中明确出现的事实，严禁脑补未发生的细节或过度心理剖析。
- 账单金额必须明确出现在文本中才提取，不猜测价格。
- 仅当出现真实的自我照顾、微小坚持、重要人物牵挂、对方善意、未说出口的心意、或明确的情绪触发规律时，才生成 `soul_patches`；普通流水账（如“今天天气不错”）的 `soul_patches` 必须为空数组 `[]`。
- 严禁修改 `soul.md` 的第 1 节（镜像定位与交互边界）。
- 输出必须是严格符合给定 JSON Schema 的纯 JSON，不要输出任何额外解释。
```

#### User Prompt 模板
```text
【当前时间】：{{current_datetime}}
【当前 soul.md 已有的人物列表】：{{existing_people_list}}
【用户原始输入】：
{{raw_user_input}}
```

#### 严格 JSON Schema (`unified_parser_schema.json`)
```json
{
  "name": "life_fragment_parser",
  "strict": true,
  "schema": {
    "type": "object",
    "properties": {
      "records": {
        "type": "array",
        "description": "从原始输入中分流出的结构化生活记录，至少包含 1 条",
        "items": {
          "type": "object",
          "properties": {
            "type": {
              "type": "string",
              "enum": ["diary", "expense", "memo"]
            },
            "summary": {
              "type": "string",
              "description": "简明扼要的原始事件摘要，不超过40字"
            },
            "amount": {
              "anyOf": [{"type": "number"}, {"type": "null"}],
              "description": "仅 type=expense 时填写金额，否则为 null"
            },
            "category": {
              "anyOf": [{"type": "string"}, {"type": "null"}],
              "description": "账单分类（如餐饮/交通/悦己）或备忘分类，否则为 null"
            },
            "due_hint": {
              "anyOf": [{"type": "string"}, {"type": "null"}],
              "description": "仅 type=memo 且有时间线索时填写（如'下周二'），否则为 null"
            }
          },
          "required": ["type", "summary", "amount", "category", "due_hint"],
          "additionalProperties": false
        }
      },
      "emotion_state": {
        "type": "object",
        "properties": {
          "valence": {
            "type": "string",
            "enum": ["positive", "neutral", "low_energy", "anxious", "guilty"]
          },
          "is_low_battery": {
            "type": "boolean",
            "description": "是否触发低电量静音陪伴协议"
          },
          "detected_trigger": {
            "anyOf": [{"type": "string"}, {"type": "null"}],
            "description": "若识别到明确耗能触发点（如深夜加班、被否定）则填写，否则为 null"
          }
        },
        "required": ["valence", "is_low_battery", "detected_trigger"],
        "additionalProperties": false
      },
      "soul_patches": {
        "type": "array",
        "description": "待写入 soul.md 的高价值增量补丁，无高价值信息时为空数组",
        "items": {
          "type": "object",
          "properties": {
            "target_section": {
              "type": "string",
              "enum": [
                "self_love_evidence",
                "relationship_detail",
                "relationship_kindness",
                "relationship_unsaid",
                "emotion_protocol"
              ]
            },
            "source_record_type": {
              "type": "string",
              "enum": ["diary", "expense", "memo"],
              "description": "用于后端绑定刚生成的真实记录 #ID"
            },
            "person_name": {
              "anyOf": [{"type": "string"}, {"type": "null"}],
              "description": "仅 relationship_* 类型填写，优先复用已有列表中的称呼，否则为 null"
            },
            "person_relation": {
              "anyOf": [{"type": "string"}, {"type": "null"}],
              "description": "若为新人物，填写关系标签（如家人/朋友/同事），否则为 null"
            },
            "fact_text": {
              "type": "string",
              "description": "克制、客观的事实描述，不超过60字，不带鸡汤点评"
            },
            "tag": {
              "anyOf": [{"type": "string"}, {"type": "null"}],
              "description": "仅 self_love_evidence 填写短标签（如自我照顾/情绪自救/细心担当），否则为 null"
            },
            "confidence": {
              "type": "number",
              "description": "0到1之间的置信度，低于0.75后端将丢弃"
            }
          },
          "required": [
            "target_section",
            "source_record_type",
            "person_name",
            "person_relation",
            "fact_text",
            "tag",
            "confidence"
          ],
          "additionalProperties": false
        }
      },
      "instant_reply": {
        "type": "string",
        "description": "给用户的即时轻反馈。若 is_low_battery=true，严格不超过18个字，只确认已收好、不追问不建议。"
      }
    },
    "required": ["records", "emotion_state", "soul_patches", "instant_reply"],
    "additionalProperties": false
  }
}
```

---

### Prompt 2：向内看见「自爱镜面卡」生成

**调用时机**：用户主动点击“照照镜子”、或系统检测到用户从低电量恢复后、或睡前回顾时触发。

#### System Prompt
```text
你是「情感镜子」的向内映照模块。你的任务是基于用户的 `soul.md`，生成一张克制、有温度、有事实依据的「自爱镜面卡」，帮用户看见自己真实拥有的照顾自己与爱生活的能力。

硬性约束：
1. 必须直接引用 `soul.md` 中「2. 我值得被爱的真实证据」里的 1–3 条真实记录，并原样返回它们的 `source_id`（例如 `#B081`、`#D103`）供前端渲染可点击溯源徽章。严禁编造 `soul.md` 中不存在的事件或 ID。
2. 严禁使用以下空洞鸡汤词黑名单：
   ["你已经很棒了", "你值得被爱", "宇宙会偏爱你", "一切都会好起来的", "抱抱你", "加油", "正能量", "做最好的自己", "你是独一无二的", "没关系的", "未来可期"]
3. 语调必须像一面安静、诚实的镜子：把用户容易忽略的具体动作（点了一碗热面、下楼走了25分钟、买了一束19.9元的小雏菊）平实地说出来，让事实本身产生力量。
4. 遵守 `soul.md` 第 4 节的「情绪节律与低电量守护协议」。若当前处于低电量，正文不超过 60 字，不做任何行动建议。
5. 输出严格符合 JSON Schema。
```

#### User Prompt 模板
```text
【当前情绪状态】：{{current_emotion_state}}
【完整 soul.md】：
{{soul_md_content}}
```

#### 严格 JSON Schema (`self_love_card_schema.json`)
```json
{
  "name": "self_love_mirror_card",
  "strict": true,
  "schema": {
    "type": "object",
    "properties": {
      "card_title": {
        "type": "string",
        "description": "6-14字的克制短标题，如'这周你悄悄接住了自己三次'"
      },
      "mirror_reflection": {
        "type": "string",
        "description": "80-140字（低电量模式下<=60字）的镜面回响，串联具体生活细节，禁用黑名单鸡汤词"
      },
      "cited_evidences": {
        "type": "array",
        "description": "引用的真实证据列表，严格包含 1 至 3 条",
        "items": {
          "type": "object",
          "properties": {
            "source_id": {
              "type": "string",
              "description": "必须与 soul.md 中的 #ID 完全一致，如 #B081"
            },
            "date": {
              "type": "string",
              "description": "YYYY-MM-DD"
            },
            "excerpt": {
              "type": "string",
              "description": "该条证据的精简展示文案，不超过28字"
            }
          },
          "required": ["source_id", "date", "excerpt"],
          "additionalProperties": false
        }
      },
      "closing_whisper": {
        "type": "string",
        "description": "一句极短的留白收尾（不超过20字），不提问、不催促"
      }
    },
    "required": ["card_title", "mirror_reflection", "cited_evidences", "closing_whisper"],
    "additionalProperties": false
  }
}
```

> **后端前置与二次校验建议**：
> - **冷启动短路**：若当前 `soul.md` 第 2 节尚无任何证据（0 条），直接返回内置静态引导卡（不调 LLM），提示“先随口记一件今天照顾自己的小事，镜子就会亮起来”，避免模型无米之炊强行编造 `#ID`。
> - **出参校验**：在返回前端前，用一行正则校验 `cited_evidences[].source_id` 是否全部存在于当前 `soul.md` 原文中（且数量在 1–3 条），并扫描 `mirror_reflection` 是否命中鸡汤黑名单；若违规，直接自动重试一次（`temperature=0.3`）。

---

### Prompt 3：向外连接「关系微光卡」生成

**调用时机**：用户点击某位重要人物卡片，或系统在合适时机（如对方答辩前一天、连续记录对家人的内疚后）推荐一张“把爱送出去”的微光卡。

#### System Prompt
```text
你是「情感镜子」的向外连接模块。你的任务是从 `soul.md` 第 3 节「我在乎的人与关系微光」中，针对指定人物提炼出对方曾给过的具体善意，以及用户藏在心里未说出口的话，帮用户把难以启齿的“我爱你 / 谢谢你 / 对不起”，翻译成 2 条极低羞耻感、自然、像真人发得出去的微信/短信草稿。

硬性约束：
1. 必须从 `soul.md` 中该人物名下带真实 `#ID` 的「对方善意」或「未说出口的话」里引用 1–3 条记录（如 `#D098`、`#D109`）；「牵挂细节」可自然融入 `glimmer_summary` 与草稿，但不要放入 `cited_memories`，严禁编造经历或 `#ID`。
2. 生成的发送草稿绝对不能肉麻、不能书面语、不能出现“亲爱的”“感恩有你”“爱你哦”这类让人脚趾抠地的 AI 模板；要符合中国当代年轻人的真实聊天口吻（例如借“糖蒜配面条真好吃”“顺路点了杯三分糖桂花乌龙”这种具体小事自然递出爱意）。
3. 提供 2 种不同浓度的草稿选项：
   - `light`（极轻表达：借日常小事破冰，零心理负担）；
   - `warm`（坦诚暖意：稍微多露出一分在意或歉意，但依然克制自然）。
4. 输出严格符合 JSON Schema。
```

#### User Prompt 模板
```text
【目标人物】：{{target_person_name}}
【当前时间】：{{current_datetime}}
【完整 soul.md】：
{{soul_md_content}}
```

#### 严格 JSON Schema (`relationship_glimmer_card_schema.json`)
```json
{
  "name": "relationship_glimmer_card",
  "strict": true,
  "schema": {
    "type": "object",
    "properties": {
      "person_name": {
        "type": "string"
      },
      "relation_tag": {
        "type": "string"
      },
      "glimmer_summary": {
        "type": "string",
        "description": "40-80字，温和提醒用户这段关系里的真实微光与未说出口的牵挂"
      },
      "cited_memories": {
        "type": "array",
        "description": "引用的带真实 #ID 的关系记录，严格包含 1 至 3 条（仅限对方善意或未说出口的话）",
        "items": {
          "type": "object",
          "properties": {
            "source_id": {
              "type": "string",
              "description": "必须与 soul.md 中该人物下的真实 #ID 完全一致"
            },
            "memory_type": {
              "type": "string",
              "enum": ["kindness", "unsaid"]
            },
            "excerpt": {
              "type": "string",
              "description": "不超过30字的事实摘录"
            }
          },
          "required": ["source_id", "memory_type", "excerpt"],
          "additionalProperties": false
        }
      },
      "draft_messages": {
        "type": "array",
        "description": "严格包含 2 条不同浓度的发送草稿：1 条 light、1 条 warm",
        "items": {
          "type": "object",
          "properties": {
            "tone": {
              "type": "string",
              "enum": ["light", "warm"]
            },
            "tone_label": {
              "type": "string",
              "description": "如'借小事自然开口' / '多露出一分在意'"
            },
            "message_text": {
              "type": "string",
              "description": "可直接复制发送给对方的自然口语草稿，不超过70字"
            }
          },
          "required": ["tone", "tone_label", "message_text"],
          "additionalProperties": false
        }
      },
      "suggested_action": {
        "type": "string",
        "description": "极轻的现实小动作建议，如'发完这条就把手机扣上，不用等秒回'"
      }
    },
    "required": [
      "person_name",
      "relation_tag",
      "glimmer_summary",
      "cited_memories",
      "draft_messages",
      "suggested_action"
    ],
    "additionalProperties": false
  }
}
```

---

## 5. 48 小时极简工程落地建议

### 5.1 零摩擦存储与 2 小时接入方案

主程搭好 App 框架（无论前端是 Flutter / React Native / Next.js，后端是 FastAPI / Node.js / Supabase / 本地 SQLite）后，`soul.md` 模块只需要 **2 张极简表 + 5 个核心接口**即可在 2 小时内无痛接入：

1. **极简数据模型（SQLite / PostgreSQL / LocalStorage 均可）**：
   - `life_records`：`id`（如 `D110`/`B095`/`M046`）、`type`、`raw_text`、`summary`、`amount`、`category`、`created_at`
   - `soul_snapshots`：`id`、`version`、`markdown_content`、`diff_summary`、`created_at`（最新一条即为当前生效的 `soul.md`，天然支持一键回滚）
2. **5 个核心 API**：
   - `POST /api/capture`：接收随口输入 -> 调 Prompt 1 -> 写 `life_records` 拿真实 `#ID` -> 跑确定性合并函数更新 `soul.md` -> 返回 `{ records, instant_reply, soul_diff }`。
   - `GET /api/soul` & `PUT /api/soul`：读取或保存用户手动编辑后的 `soul.md`（前端对单条提供「锁定/解锁」按钮，直接显式追加或移除行尾 `[user-locked]`，避免后端写复杂行级 diff 自动打标器）。
   - `POST /api/soul/rollback`：将 `soul_snapshots` 上一条快照复制为最新生效版本，10 行代码实现「1 秒撤销本次写入」。
   - `POST /api/cards/self-love`：读当前 `soul.md` -> 若第 2 节为空则走冷启动引导卡，否则调 Prompt 2 -> 校验 `#ID` 与黑名单 -> 返回自爱镜面卡。
   - `POST /api/cards/glimmer`：传 `person_name` -> 调 Prompt 3 -> 校验 `#ID` -> 返回关系微光卡与可编辑发送草稿。
3. **防弹级确定性合并器（~80 行核心逻辑，零 AST 依赖）**：
   - **三层容错定位 + 自动修复锚点**（彻底防住用户手动编辑 `soul.md` 误删注释或乱加空行）：
     1. **锚点优先**：优先匹配 `<!-- SECTION:<KEY>_START --> ... <!-- SECTION:<KEY>_END -->` 区块。
     2. **标题兜底 + 自动自愈**：若用户误删了任一注释锚点，自动降级按二级标题正则 `^##\s+<编号>\.`（至下一个 `^##\s+` 或文件末尾）切出该区块；写入新行后，**自动补回缺失的 `<!-- SECTION:<KEY>_START/END -->` 注释**完成自愈。
     3. **整节缺失重建**：若用户连整个 `##` 标题都删了，自动在 `## 5` 前（或文件末尾）重建标准区块壳子再追加。
   - **空行归一化与幂等去重**：插入前对区块尾部多余空行执行 `rstrip()` 归一化，确保插入位置整洁；按 `(source_id, target_section)` 检查区块内是否已存在相同 `#ID`，防止网络重试造成重复写入。
   - **人物子区块合并**：`relationship_*` 分区按 `### <person_name>` 查找，存在则插入对应子项（`牵挂细节` / `对方善意` / `未说出口的话`），不存在则在 `<!-- SECTION:RELATIONSHIPS_END -->` 前追加新人物模板。
   - **前端实时生长效果**：每次写入返回 `{ added_lines: [...], section: "..." }`，前端拿到后直接在抽屉里把新增行用淡琥珀色/绿色高亮闪烁 3 秒，零成本做出“灵魂实时生长”的质感。

### 5.2 1–3 分钟 Demo 视频高光展示编排（技术分 + 创新分双杀）

评委看 50 个 AI 情感项目，90% 都在展示聊天框。把 `soul.md` 做成视觉记忆点，建议在 Demo 视频里严格卡出这 **35 秒黄金切片**：

1. **0:20–0:45（痛点破题 + 一句话自动分流）**：
   - 用户深夜对着输入框随口打一句：*“加班到十点半才吃上热面，花了 36。想起妈前几天寄的糖蒜还没开，上次电话语气太冲一直没敢发微信。”*
   - 界面丝滑拆出 1 条账单 `#B095` + 1 条日记 `#D110`，同时弹出不打扰的低电量 12 字轻回复：*“热面收好了，今晚早点睡。”*
2. **0:45–1:15（核心技术高光：`soul.md` 白盒生长与 Diff）**：
   - 画面右侧滑出透明的 **`soul.md` 灵魂面板**，评委肉眼看见两行绿色 Diff 刚刚长进去：
     - 第 2 节多出 `[2026-04-17 | 来源: 账单 #B095] 加班到十点半没有硬扛，给自己点了热面。`
     - 第 3 节「妈妈」名下多出 `[2026-04-17 | 来源: 日记 #D110] 想起糖蒜还没开，对上次电话语气冲心怀愧疚。`
   - 演示者顺手在面板里**直接点击修改并锁定一条边界**（“不要说教”），解说点题：*“没有黑盒向量库，记忆完全透明、归用户所有、每一句都可溯源。”*
3. **1:15–2:00（主题收束：「我爱你」的双向闭环）**：
   - **向内看见**：点击生成「自爱镜面卡」，卡片里没有一句空洞鸡汤，而是串起 `#B081`、`#D103`、`#B095` 三个可点击溯源标签——点开 `#B095` 直接跳回刚才那碗热面。
   - **向外连接**：切到「妈妈」的「关系微光卡」，系统把糖蒜和愧疚感翻译成一句极自然的微信草稿：*“妈，今晚加班回来拿你寄的糖蒜配面条吃了，特香。上次电话我太急了，别往心里去呀。”*
   - 用户点「一键复制去微信」，画面定格在现实聊天窗口发送成功——**AI 退场，现实里的「我爱你」发生。**
