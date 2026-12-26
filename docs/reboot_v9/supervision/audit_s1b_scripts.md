# Stage 1B 剧本防偷懒审计记录 — Anti-Slacking Script Audit

## 1. Identity

- **Audit ID:** `S1B-SCRIPT-AUDIT-001`
- **Stage:** Stage 1B — Foundation Lock（剧本合同与可拍性门禁）
- **Department:** Narrative / Script
- **Auditor:** Stage 1B Anti-Slacking Script Supervisor
- **Scope:** 5 份在库剧本，共 3,769 行
  - `docs/reboot_v9/scripts/00_prologue_huidao_dengxia.md`（540 行）
  - `docs/reboot_v9/scripts/01_act1_love_self.md`（599 行）
  - `docs/reboot_v9/scripts/02_act2_understand_love.md`（1,000 行）
  - `docs/reboot_v9/scripts/03_act3_being_loved.md`（653 行，已存在，纳入审计）
  - `docs/reboot_v9/scripts/04_act4_love_others_finale.md`（977 行）
- **Authoritative references:**
  - `docs/reboot_v9/supervision/01_anti_slacking_audit_rubric.md`（IR-01–IR-10、N-01–N-05、§3/§4.2）
  - `docs/reboot_v9/00_MASTER_REBOOT_CHARTER.md`（§1.2、§1.3、§1.5、§1.6）
  - `docs/reboot_v9/narrative/03_anti_cringe_writing_guide.md`（§1–§5）
  - `docs/reboot_v9/audio/04_full_voice_production_sheet.md`（§0、§1、§2、§3.1、§4.3）
  - `docs/reboot_v9/audio/00_VOICE_CAST_SUMMARY.md`（直接可用实录清单）
  - `docs/reboot_v9/audio/voice_cast_index.json`
- **Source commit SHA:** `3e2a449f7cb72942b5f827595b4107ae89036b56`
- **Working tree clean:** NO — `docs/reboot_v9/scripts/` is untracked (`?? docs/reboot_v9/scripts/`)
- **Audit timestamp UTC:** `2026-12-26T15:12:58Z`
- **Evidence root:** `docs/reboot_v9/scripts/`

**Artifact SHA-256:**

| File | SHA-256 |
|---|---|
| `00_prologue_huidao_dengxia.md` | `7a476180a622e77503ab6c268d61eb0b05d9d2a21a161a9679836b1b85385394` |
| `01_act1_love_self.md` | `1de4a9d979b55be3e3c1b7e5f44aadc0f8502c0b582b48c0269bd37725e5611b` |
| `02_act2_understand_love.md` | `a8062eb948dea643e6272ac259bd8e9d411e82c3cb768d9257f79bdd15a88c97` |
| `03_act3_being_loved.md` | `ac0f42aa0389d35a92ad53a318d46372717bfe2fd4c21015c27fc4965b4516f2` |
| `04_act4_love_others_finale.md` | `b6e2c00e0d7acc85c6c19acfa1befd185a7d87a739eac832c0bff64f758e83aa` |

---

## 2. Verdict Summary

- **Overall Binary Verdict:** `PASS_WITH_FIXES`
- **Not `PASS` because:** hard gates #1（冗余/重复静态字幕）、#4（`family_boundary_locked` 保护）、#6（多龄声线与总线合同）存在可定位、可达的具体违规；Act IV 缺少声线锚点与机器可读字幕/语音 ID，且存在对白模式自相矛盾。
- **Not `REJECT` because:** 序幕与 Act I–III 的核心结构、生活细节、沉默节拍、平权选择与家庭边界处理是扎实的电影级可拍本；问题集中在可枚举的局部合同修补，不需要推翻故事结构。Act IV 需要一轮结构化补完后才能进入 Stage 2。

### Per-script verdict

| Script | Verdict | Summary |
|---|---|---|
| `00_prologue_huidao_dengxia.md` | `PASS_WITH_FIXES` | 节奏、物件、沉默与家庭预武装设计优秀；但使用被生产单明令废弃的旧音频总线名与不在 14 条锁定声线表中的 voice key。 |
| `01_act1_love_self.md` | `PASS_WITH_FIXES` | 生活细节、动作胶囊、沉默账全部过关；但 2 条字幕与手机屏幕静态字逐字重复（IR-03/N-04），且 `VO_YUE` 家庭锁口径自相矛盾。 |
| `02_act2_understand_love.md` | `PASS_WITH_FIXES` | 六轨镜像人物与生活细节强；但把 35 条环境人声床 WAV 当作带字幕剧情对白使用，画面复述字幕与屏幕字重复字幕需删。 |
| `03_act3_being_loved.md` | `PASS_WITH_FIXES` | 六条语音与粤语意译、0:03 停顿、开麦/轻触/不回三路同权都很成熟；但新增 `chen_apo_yue`/`azhen_yue` 违反 14 条锁定声线单，`yue_female_003` 跨角色复用。 |
| `04_act4_love_others_finale.md` | `REJECT (until fixed)` | 手账出现禁词「回家」、无任何声线/总线/字幕 ID、`内心` 与「玩家开口/轻声说」自相矛盾、`keepsake_items[0..2]` 越界、手账条目含不存在动作与错句。 |

### Requested Hard-Gate Matrix

| # | Hard Gate | Result | Evidence |
|---|---|---|---|
| 1 | 字幕 ≤ 22 字目标 / ≤ 28 硬上限；零多行墙；零复述可见动作的冗余旁白 | **FAIL**（长度全过，冗余/重复未过） | 最大字幕 12 字、0 条超 22、0 多行墙；但 `01:149-150`、`02:205` 复述屏幕静态字；`02:167,175,817` 复述灯灭/灯亮；`04:208-214` 场景状态字幕复述画面。见 F-04、F-12。 |
| 2 | 选择胶囊 ≤ 8 字目标 / ≤ 12 硬上限；自然人类动作；零性格测验标签 | **PASS (minor)** | 全部 ≤ 8 字，无性格标签；Act III `嗯`（1 字）为任务明确指定、合规。Act IV 有 6 个 2 字胶囊低于宪章 3–8 字下限（`04:378-380,615-617`），非阻断。见 F-15。 |
| 3 | 零 AI 鸡汤、零心理咨询术语、零字块/WordBoard/《字不听话》残留 | **PASS** | Python 全库扫描：玩家可见文本 0 命中；所有黑名单词只出现在「禁止/明确不写」元规则中。`我爱你` 属无依据亲密风险（F-08），非黑名单鸡汤。 |
| 4 | 严格 `family_boundary_locked` 保护，零强制父母和解 | **FAIL** | 序幕与 Act I–III 锁规则完整、无劝和；但 `04:780` 玩家手账含「回家」，`04:794` 在锁路径可能提及未处理语音，违反宪章 §1.3 与 Act IV 自身不变量（`04:26-27`）。见 F-01。 |
| 5 | 真实情绪暖意与当代中国生活具体性（不空泛） | **PASS (Act IV needs polish)** | 序幕/Act I–III 的湿座、青菜袋、雾玻璃、饭团、保温桶、挂历纸、蒜、海绵风铃、竹竿、香菜、奶瓶、晚霞照等高度具体；Act IV 细节仍在，但 Qiao 路线空间逻辑与手账错句削弱可信度。见 F-07、F-13。 |
| 6 | 真实多龄声线 cue 落地（引用 `04_full_voice_production_sheet.md` 实际角色） | **FAIL** | 11/11 引用 WAV 文件存在，6 个主角色锚点与生产单一致；但序幕用了废弃总线名 + 4 个不在 14 条锁定表中的 voice key（F-02）；Act II 用环境床 WAV 承载字幕对白（F-03）；Act III 私增粤语声线并跨角色复用 `yue_female_003`（F-09）；Act IV 完全无声线表/总线/字幕 ID（F-05）。 |

---

## 3. Measured Verification

### 3.1 Commands executed

```text
python3  # 逐文件提取字幕表/字幕：行/选项列表/胶囊表，按 UI 字符计数
python3  # 对 IR-02 黑名单、字块残留、IR-01 占位符做全库扫描
python3  # 校验 scripts 内所有 assets/audio/voices/*.wav 路径是否存在
grep -n  # 对 VoiceStreet/VoiceRoom/VoiceClose、家庭禁词、手账、内心 等做定点复核
```

### 3.2 Subtitle and choice budget

| Script | Max subtitle | >22 / >28 | Multi-line walls | Max pill | Pills <3 chars | WAV paths referenced |
|---|---:|---:|---:|---:|---:|---:|
| `00_prologue` | 10 | 0 / 0 | 0 | 5 | 0 | 0 |
| `01_act1` | 12 | 0 / 0 | 0 | 5 | 0 | 3 |
| `02_act2` | 11 | 0 / 0 | 0 | 5 | 0 | 4 |
| `03_act3` | 12 | 0 / 0 | 0 | 8 | 1（`嗯`，任务指定） | 5（含重复引用） |
| `04_act4` | 10 | 0 / 0 | 0 | 5 | 6（2 字） | 0 |

- **全部字幕**：0 条超过 22 字目标，0 条超过 28 字硬上限，0 条多行墙。
- **全部胶囊**：0 条超过 8 字目标，0 条超过 12 字硬上限；无「接纳自己/勇敢表达/建立边界/获得疗愈」等性格测验标签。
- **WAV 路径**：11 个唯一路径全部存在（0 缺失）。
- **IR-01 占位符**：0 命中（`TODO/TBD/FIXME/WIP/HACK/Lorem/placeholder/dummy/待补/待定/占位` 等）。
- **玩家可见黑名单词**：0 命中；`和解/你值得/原生家庭/被需要也是体面/不打扰就是温柔` 等只出现在「禁止/明确不写/家庭安全自检」章节。
- **字块/WordBoard/《字不听话》玩家可见残留**：0 命中；只有「零字块、不拼字」类元规则声明。

### 3.3 Voice-cast anchor verification

- 生产单 §1.2 锁定的 6 个主角色锚点在 Act II/III 中逐字一致：
  `chen_apo → elderly_female_002.wav`、`azhen → middle_female_020.wav`、`zhoushu → middle_male_038.wav`、`qiaoqiao → adult_female_008.wav`、`xiaogu → adult_male_027.wav`、`pengge → adult_male_011.wav`。
- 直接可用实录引用与 `00_VOICE_CAST_SUMMARY.md` 一致：
  `teen_female_014`（雨夜气象）、`elderly_female_004`（居家椅子句）、`yue_female_003`（粤语街坊帮手句）、`yue_female_008`（粤语热饭句）。
- **未通过项**：见 F-02、F-03、F-05、F-09。

---

## 4. Findings — Must Fix Before Lock

### F-01 [BLOCKER — family_boundary_locked 硬不变量]

- **Files:** `04_act4_love_others_finale.md:780`、`04_act4_love_others_finale.md:794`、`04_act4_love_others_finale.md:26-27`
- **Observed:**
  - `04:780` 手账条目：`- 你把语音留到了回家。` —— 句子不通，且含明令禁词「回家」。
  - `04:794` 手账条目：`- 你没有回那条语音。` —— 在 `family_boundary_locked=true` 且玩家未处理家庭语音时，会直接提及未处理的家庭语音；违反 `04:27`「手账不得提及玩家未处理的家庭语音」。
- **Trigger:** 任意 `family_boundary_locked=true` 走到终幕手账（手账条目按实际行为选取，但 780 是同池通用条目，794 在未回语音的锁路径可达）。
- **Player/system damage:** 玩家在家庭边界保护局里仍会在终幕看到「回家」字样，直接击穿伦理硬锁与角色安全承诺。
- **Minimal fix:** 删除「回家」并将 780 改为真实、非家庭动作（如「你把语音留到了现在。」或「你把语音听完了。」）；794 在家庭锁且语音属于家庭时不得进入手账候选池，或改为中性的「有一条语音留着没听。」并在锁路径隐藏。

### F-02 [BLOCKER — 序幕使用废弃总线名与未锁定 voice key]

- **Files:** `00_prologue_huidao_dengxia.md:41,128,193,232-235,271,288`；对照 `04_full_voice_production_sheet.md` §3.1（明令「不要恢复旧版的 `BGM`、`Foley`、`VoiceRoom`、`VoiceStreet`」）与 §1.1（14 条锁定 `speaker_branch_id`）。
- **Observed:**
  - `00:41`：`报站/店员 VoiceStreet 或 VoiceRoom；微信条 VoiceClose`。
  - `00:128`：报站 bus=`VoiceStreet`。
  - `00:193`：店员 `role_pool = radio_street_ambient`、`character_voice_key = clerk_night`、`bus = VoiceRoom`。生产单锁定店员分支为 `convenience_clerk`（`03_young_adult/young_male_008.wav`），且近场店员应走 `Voice_Close`。
  - `00:232-235`：`peer_guning`、`neighbor_laozhou`、`home_thread` 均不在 14 条锁定分支表中（应为 `xiaogu`、`zhoushu`、`home_voice_f`/`home_voice_m`，或明确声明为不同角色并补锚点）；`00:271,288` 写 `VoiceClose`（正确名为 `Voice_Close`）。
- **Trigger:** Stage 2 按脚本建 `foreground_lines.json` / 总线路由时，必须为这些不存在的分支和总线名发明映射；按生产单 §3.1 执行则会直接拒绝这些总线。
- **Player/system damage:** 序幕的报站、店员、陌生人/家庭语音条会在 Stage 2 无法绑定到已核验声线，或静音/走错总线，导致玩家听不到或听错声音。
- **Minimal fix:** 统一替换为 `Voice_Close` / `Voice_Diegetic`；店员改绑 `convenience_clerk`；顾宁、老周、家里改绑生产单已有分支或新增并登记唯一分支与参考 WAV，禁止使用未登记别名。

### F-03 [BLOCKER — 环境人声床 WAV 被用于带字幕剧情对白]

- **Files:** `02_act2_understand_love.md:118,185-189`；对照 `04_full_voice_production_sheet.md` §0.4 / §2.1 / §2.2。
- **Observed:**
  - `02:118` 明确把 `child_female_002`、`teen_female_015`、`middle_male_004`、`elderly_female_006`、`yue_male_005` 列为楼道环境床。
  - 紧接着 `02:185-189` 又把其中三条用于字幕对白：`middle_male_004`→`A2_S04`、`elderly_female_006`→`A2_S05`、`yue_male_005`→`A2_S06`；`02:185` 还给 `child_female_002` 指定了「只听见喊妈、找蜡烛」。
- **Trigger:** 楼道停电远声拍（`02:179-192`）按该表调度。
- **Player/system damage:** 生产单规定 35 条床声只作不可依赖字幕的低可懂度底噪，不能承载被听见/被字幕解释的剧情信息；实际录音内容也与「喊妈、找蜡烛」「慢点，扶着墙」不符，玩家会听到与字幕/画面无关的新闻句，破坏沉浸与无障碍一致性。
- **Minimal fix:** 把 `A2_S04–S06` 改为基于生产单锁定/新增前景或定制台词的独立 cue（例如 `teen_corridor`/`child_corridor`/`cantonese_uncle` 定制句），或删去字幕与剧情句；楼道五条床 WAV 只做无字幕底噪，不再指定具体台词内容。

### F-04 [BLOCKER — IR-03 / N-04：字幕逐字复述屏幕静态 UI 字]

- **Files:** `01_act1_love_self.md:149-150,533-534`、`02_act2_understand_love.md:205,899`；对照 `01:147`（T3 明确「屏幕字不进字幕」）与 rubric IR-03 / N-04。
- **Observed:**
  - `01:149`：画面「群聊预览停在『出来吃饭？』」+ 震动（无语音），同时出 `A1_S02：出来吃饭？`。
  - `01:150`：锁屏预览「周末回来吗。」+「震完即静，不自动播放」，同时出 `A1_S03：周末回来吗。`。
  - `02:205`：锁屏预览「周末回来吗。」+「震完即静」，同时出 `A2_S07：周末回来吗。`。
- **Trigger:** 玩家在手机朝上/铃响时看到预览；这三拍都没有任何 spoken-audio event。
- **Player/system damage:** 字幕与屏幕静态字逐字重复，违反 IR-03「caption repeating static in-frame text verbatim without carrying a different spoken-audio event」和 N-04「zero captions that merely duplicate static in-frame UI」；无障碍层变成双重转录，直接触发 Stage FAIL。
- **Minimal fix:** 删除 `A1_S02`、`A1_S03`、`A2_S07` 的字幕出口（手机屏幕本身已可读），与 T3 的「屏幕字不进字幕」保持一致；若需要无障碍，只在无障碍设置中由读屏器朗读，不叠加字幕层。

### F-05 [BLOCKER — Act IV 完全缺声线/总线/字幕 ID 合同]

- **File:** `04_act4_love_others_finale.md`（全文；对照 `01`/`02`/`03` 的 §2 声音总表与 §9/§10 字幕 ID 总表；production sheet §4.3；rubric N-05）。
- **Observed:**
  - Act IV 有实际说话角色：陈阿婆（`04:258-300`）、阿珍（`04:357-367`）、乔乔（`04:453-488`），以及玩家「内心/开口/麦克风」；但全文 0 个 `speaker_branch_id`、0 个参考 WAV 路径、0 个 `Voice_Close`/`Voice_Diegetic` 总线声明、0 个 `A4_S*` 字幕 ID。
  - 文件头无 `上位依据` 与声音生产单引用（`04:1-6`），且标为 `Production draft v1.0`。
- **Trigger:** Stage 2 制作 Act IV 对白/语音/字幕时，无法从剧本解析任何声线锚点或字幕 ID。
- **Player/system damage:** 终幕对白要么静音、要么被临时配成与前三幕不一致的声音；字幕无法进入 `foreground_lines.json` / 字幕预算表，导致 Stage 2 无法通过 N-05 与 Q-03。
- **Minimal fix:** 照 Act III 的格式为 Act IV 增加「声音与字幕总表」：陈阿婆→`chen_apo`（`elderly_female_002.wav`）、阿珍→`azhen`（`middle_female_020.wav`）、乔乔→`qiaoqiao`（`adult_female_008.wav`），按路线补周叔/小顾/彭哥或明确只走物件/字幕；为每条字幕分配 `A4_S*` ID，并明确 `Voice_Close` / `Voice_Diegetic` 总线。

### F-06 [BLOCKER — Act IV 说话模式自相矛盾（内心 vs 开口 vs 麦克风）]

- **Files:** `04_act4_love_others_finale.md:264-283,468-474,660-678`
- **Observed:**
  - `04:268-271`：`**内心** “我来借两瓣蒜。”`；但 `04:279-283` 陈阿婆随即回答「就两瓣？」「够不够？」。如果只是内心，阿婆不可能听见；如果是开口，标签错误。
  - `04:468-474`：明确写「玩家开口」，下一行却标 `**内心** “我今天只能陪到这里。”`。
  - `04:660-678`：写「玩家轻声说」（按住麦克风），后面五句（「……嗯。」「我还在。」「谢谢你。」「明天见。」「我爱你。」）全部标 `**内心**`。
- **Trigger:** 陈阿婆路线、乔乔路线、以及 `A4_VOICE_OR_FOLD` 麦克风路径。
- **Player/system damage:** Stage 2 无法判断这些句走玩家开口/近场语音、内心字幕还是麦克风捕获；阿婆的「就两瓣？」缺少可听见的请求前因，麦克风路径的台词也会被错误地当内心字幕静默显示。
- **Minimal fix:** 建立明确说话者类型：`玩家（开口）`、`玩家（内心）`、`玩家（麦克风）`、`路人/角色`，并逐句改标签；把「我来借两瓣蒜。」改为开口台词（或让阿婆先问「要啥？」），把麦克风路径的五个候选句改为 `麦克风` / `可朗读字幕`，不标 `内心`。

### F-07 [BLOCKER — Act IV 手账条目含不存在动作与错句]

- **File:** `04_act4_love_others_finale.md:776,780-781,788`；对照 `04:23` 强制不变量与 Act I–III 实际动作表。
- **Observed:**
  - `04:776` 声称「手账只回放 3–5 件真实动作」。
  - `04:780`「你把语音留到了回家。」（错句 + 禁词）。
  - `04:781`「你把冷水推开了。」——Act I 只有冷掉的半杯水、「推开纸」，没有「推开冷水」动作。
  - `04:788`「你把碗叠好了。」——五份剧本中没有任何「叠碗」动作。
- **Trigger:** 终幕手账按实际行为过滤/渲染时。
- **Player/system damage:** 若按动作过滤，这些是永远不可达的死条目；若不过滤，玩家会看到自己从未做过的动作，直接破坏「实事手账」的真实性与信任。
- **Minimal fix:** 把条目池逐条对齐真实 `flag`/动作表（或按实际 flag 生成），删除 781、788，改写 780；每条手账记录附对应 flag 名，确保可从实际交互推导。

### F-08 [RISK — Act IV `我爱你` 作为路线无关选项，亲密无依据]

- **File:** `04_act4_love_others_finale.md:674-678,723-729,911,944-950`
- **Observed:** 麦克风与点击路径均提供 `我爱你。` 作为可选短句，未按 `route` 收窄。路线目标包括陈阿婆（只借两瓣蒜）、周叔（Act II 甚至没见面，只伸过竹竿）、阿珍、乔乔。
- **Trigger:** 在任一邻里路线选麦克风或点击「我爱你」。
- **Player/system damage:** 对仅有一面/隔门之交的邻居说「我爱你」属于无来由亲密，违反反尴尬指南 §8「亲密不必报出感情名称」与 N-02「each claim anchored to a concrete ... relationship fact」；会把终幕推向尴尬告白。
- **Minimal fix:** 从路线无关候选里删掉「我爱你」；按路线给具体、可落地的话（陈阿婆："蒜我收下了"；阿珍："凳子摆好了"；周叔："纸条压好了"；self："先睡"），或仅在 `self` 路线提供更克制的「明早见」。

### F-09 [RISK — Act III 私增粤语声线分支并跨角色复用 `yue_female_003`]

- **Files:** `03_act3_being_loved.md:132,144-145,291-304,575-585`；对照 `04_full_voice_production_sheet.md` §0.2/§1.2/§1.3/§2.1。
- **Observed:**
  - `03:144-145` 新增 `chen_apo_yue → yue_female_005.wav`、`azhen_yue → yue_female_003.wav`，二者不在生产单 14 条锁定分支中。
  - `yue_female_003` 同时是本套 Act I/II/III 的粤语街坊远声（`01:101`、`02:107`、`03:132`），又被当成 45 岁阿珍的粤语声线锚点；`yue_female_003` 声学身份为 30–39 岁粤语街坊，与阿珍锁定 `azhen`（40–49 岁）不一致。
- **Trigger:** `voice_locale = yue` 的 `chen` / `zhen` 路线。
- **Player/system damage:** 生产单 §1.3 要求「同一具体人物只用一个参考音色；绝不在一条人物线上混用两个不同口音或性别的参考」；当前会导致阿珍/陈阿婆在粤语局换人，且街坊远声与阿珍共用同一 WAV（跨角色复用），Stage 2 无法通过声线唯一性校验。
- **Minimal fix:** 由主控二选一（见下方 Needs Decision）：(a) 在 `04_full_voice_production_sheet.md` 增补并锁定每个角色的粤语分支与唯一参考 WAV，且不得与 `VO_YUE_HELP`/`VO_YUE_HALL` 混用；或 (b) `voice_locale=yue` 只对生产单已有的 `cantonese_auntie`/`cantonese_uncle` 生效，`chen`/`zhen` 维持锁定普通话声线并仅提供粤语字幕意译（需同步修改 `03:291-304` 的播放说明）。

### F-10 [RISK — Act IV `keepsake_items` 索引越界]

- **File:** `04_act4_love_others_finale.md:23,51-52,62-90`
- **Observed:** `04:52` 入口只要求 `len(keepsake_items) > 0`，`04:23` 明确允许不足三件时只显示实际存在物件；但 `04:62-90` 硬编码 `ITEM_A/B/C` 分别取 `keepsake_items[0]/[1]/[2]`，没有对 `[1]`/`[2]` 做存在性分支。
- **Trigger:** 玩家在前三幕只留下 1–2 件物证（剧本显式允许的正常路径）。
- **Player/system damage:** Stage 2 按此实现会在 `ITEM_B`/`ITEM_C` 读取越界或空物，终幕回声缺失/报错。
- **Minimal fix:** 把三个 `ITEM_*` 改为按 `keepsake_items` 实际长度生成的循环/条件块，或入口同时要求 `len == 3` 并在不足时走「空桌/单物」分支。

### F-11 [RISK — Act I `VO_YUE` 家庭锁条件自相矛盾]

- **File:** `01_act1_love_self.md:101` 对照 `01_act1_love_self.md:344`
- **Observed:** `01:101` 同格写「仅非家庭锁、且玩家把窗推开一条缝时……」与「`T6` 可保留，因是街坊，不是家人」；`01:344` 也明确 `T6` 可保留 `VO_YUE`。
- **Trigger:** `T6_FAMILY_LOCK` 下玩家推窗。
- **Player/system damage:** Stage 2 按前半句会禁用街坊声，按后半句会保留，导致同一状态两种实现；不是家庭劝和，但违反单一条件源。
- **Minimal fix:** 删掉「仅非家庭锁」，统一写明「除 `T6` 保持街坊声（非家人）外，其余按推窗条件触发」，与 `01:344` 对齐。

### F-12 [RISK — Act II 复述可见事件的字幕]

- **File:** `02_act2_understand_love.md:167,175,817,894-895,923`
- **Observed:**
  - `02:165-167`：画面「顶灯闪两下。第三下没亮回来。冰箱声停……」，随后 `A2_S02：停电了。`
  - `02:173-175`：画面「楼道方向渗进一圈琥珀……」，随后 `A2_S03：应急灯亮了。`
  - `02:811-817`：画面继电器响、对面窗亮，随后 `A2_S31：来电了。`
- **Trigger:** Act II 停电/来电拍。
- **Player/system damage:** 字幕只是复述镜头已交代的可见事件，违反反尴尬指南 §4（旁白复述玩家刚看见的事）与硬门 #1「zero redundant narration describing visible actions」；读起来像把画面写成字幕。
- **Minimal fix:** 删去这三条（画面与 SFX 已足够），或改成画面没有的新事实（如「冰箱停了。」只在声音不可辨时；来电时只保留 SFX 与「20:02」时间事实）。

### F-13 [RISK — Act IV 乔乔路线空间/赠食逻辑不清，且 `客厅` 与出租屋设定冲突]

- **File:** `04_act4_love_others_finale.md:241,453-495`
- **Observed:**
  - `04:453-488`：乔乔抱孩子进电梯上楼，手里提着「一盒留好的热饭」，说「明早我放门口。」；随后 `04:492` 又写「玩家回屋，把留给乔乔的热饭放在门口……便签：热饭在门口。」——两方都把热饭放「门口」，未说明是玩家门口还是乔乔门口；乔乔已经上楼，玩家放自己门口她拿不到。
  - `04:241` 写「客厅与楼宇之间形成连续空间」，但 Act I/II/III 明确是「老小区出租屋」（`01:6`、`02:6`），无独立客厅。
- **Trigger:** `qiao` 路线与终幕空间切换。
- **Player/system damage:** 美术/Stage 2 需要自行编造谁给谁送饭、放哪扇门，极易出现「玩家门口出现乔乔的饭」或「乔乔收不到玩家饭」的逻辑矛盾；客厅设定也与前三幕平面图不一致。
- **Minimal fix:** 明确地点（如玩家把饭送到乔乔门口/电梯口，或改为「乔乔留的饭在门口，玩家回一张便签压在盒下」）；把「客厅」改为「房间/门口」以匹配出租屋。

### F-14 [RISK — Act IV 6 个胶囊低于宪章 3–8 字下限]

- **File:** `04_act4_love_others_finale.md:378-380,615-617`
- **Observed:** `甜的 / 咸的 / 都行` 与 `留着 / 喝掉 / 关灯` 均为 2 字。
- **Trigger:** 阿珍路线与 self 路线选项。
- **Player/system damage:** 轻微违反宪章 §6「每项 3–8 字」与反尴尬指南 §3.3 的按钮预算；视觉上胶囊过短、节奏参差，但不构成玩家功能损坏。
- **Minimal fix:** 改为 3 字自然口语：`要甜的 / 要咸的 / 都行吧`、`先留着 / 先喝掉 / 关灯吧`。

---

## 5. Instant-Reject Scan (IR-01–IR-10)

| IR ID | Scope scanned | Method | Hits | Result |
|---|---|---|---|---|
| IR-01 Placeholder/Fake | 5 份剧本全文 | 正则扫 `TODO/TBD/FIXME/WIP/HACK/Lorem/placeholder/dummy/待补/待定/占位` 等 | 0 | PASS |
| IR-02 Chicken Soup / Therapy | 5 份剧本；区分元规则与玩家可见文本 | 黑名单词 + 人工上下文复核 | 0 玩家可见命中；`我爱你` 记为 F-08 风险 | PASS (with RISK F-08) |
| IR-03 Redundant/Multi-line Subtitles | 全部字幕表/`字幕：` 行 | 字符计数 + 屏幕字/语音事件比对 | 3 处复述屏幕字（F-04）+ 3 处复述可见事件（F-12） | **FAIL** |
| IR-04 Tutorial Text Walls | 5 份剧本 | 人工复核 | 0（无教程横幅、无操作说明卡） | PASS |
| IR-05 Missing/Silent/Fake Audio | 全库 WAV 路径引用 | 路径存在性校验 + 生产单分支比对 | 11/11 路径存在；但 F-02/F-03/F-05/F-09 为映射/复用缺陷 | **FAIL** |
| IR-06 Stubbed Functions | 不适用（剧本阶段无代码） | N/A | — | N/A |
| IR-07 Unverified Godot Scenes | 不适用（剧本阶段无 `.tscn`） | N/A | — | N/A |
| IR-08 Dark Dead Frames | 不适用（无运行帧；剧本含亮度约束） | 复核亮度硬指标声明 | 0（各幕均声明 `lum_mean` / `dark_pixel_ratio`） | PASS (script-level) |
| IR-09 Word-Tile Throwbacks | 5 份剧本 | 扫字块/WordBoard/字不听话/拼字格 | 0 玩家可见；仅元规则出现 | PASS |
| IR-10 Test Fabrication | 不适用（尚无测试执行） | N/A | — | N/A |

---

## 6. What Passed (Strengths)

- **序幕的物证链完整：** 湿座位→雾玻璃饭团→12 秒语音→坏了一半的声控灯→门把保温袋/挂历纸；5.0 秒纯蒸汽持留与「不拿、不读、不听也能进 Act I」的平权路径写得很实。
- **Act I–III 的生活细节高密度：** 蒜瓣发软、海绵勒风铃、竹竿钩衣架、香菜另放、半价青菜两把、奶瓶滚凳脚、晚霞照、干橘皮、杯底便签等，均为可拍可听的中国日常物件，不靠抽象抒情。
- **选择胶囊整体自然：** 全部 ≤ 8 字，以手边动作和口语短句为主（`先扣下手机`、`剥两瓣蒜`、`把碗盖上`、`先不跟`、`先不回`），没有「接纳自己」「勇敢表达」等测验标签，也没有奖励/最佳选项提示。
- **沉默与语音语法成熟：** Act II/III 的 0:03 停顿、松开暂停、可重播、听一半离开、反扣手机、关门不听，全部是合法推进；Act III 开麦/轻触/不回三路同权，且明确零上传零落盘。
- **家庭边界在 Act 0–III 处理正确：** 家里仅作锁屏/通讯录预览、不播放父母声、不出现回电话/回家/和解提示；Act II 楼梯口保护轨只谈停电和晚饭；Act III 小顾保护句「今天不用解释 / 想坐会儿，我在一楼 / 想一个人待着，也行」克制且不强迫。
- **字幕预算干净：** 全库 0 条超 22 字、0 条超 28 字、0 条多行墙；最大 12 字，符合电影单行字幕目标。

---

## 7. Needs Decision

1. **粤语声线分支（F-09）：** 选择 (a) 在生产单新增并锁定 `chen_apo_yue`/`azhen_yue` 的独立参考 WAV（不得与街坊远声复用）；或 (b) `voice_locale=yue` 仅覆盖已有 `cantonese_auntie`/`cantonese_uncle`，`chen`/`zhen` 保留锁定普通话声线 + 粤语字幕意译。
2. **Act IV 定位（F-05）：** 是否接受先补齐声线/字幕/总线表再进入 Stage 2，还是把 Act IV 退回重写为与 Act I–III 同构的交付稿（当前标 `Production draft v1.0`）。

---

## 8. Declaration

- 已逐份直接检查 5 个剧本文件与 4 份上位规范/生产单。
- 已执行字符计数、黑名单扫描、占位符扫描与 WAV 路径存在性校验。
- 已核对 11 个 WAV 路径全部存在；已核对 6 个主角色锚点与生产单一致。
- 未运行 Godot 运行时/字幕渲染/语音播放（本审计范围为 Stage 1B 剧本文件，运行时证据应在 Stage 2/3 补齐）。
- **Final verdict:** `PASS_WITH_FIXES` — 必须完成 F-01 至 F-07（BLOCKER）后再锁定 Stage 1B 剧本合同；F-08 至 F-14 为必须闭环的 RISK / 拍板项；Act IV 在修复前不得进入 Stage 2 语音/字幕生产。

**Audit file:** `/home/dianrobot/pkson/docs/reboot_v9/supervision/audit_s1b_scripts.md`
**Binary Verdict:** `PASS_WITH_FIXES`
