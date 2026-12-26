# Adult, Middle-Aged, Elderly & Cantonese Voice Casting Sheet

> Scope: `04_adult`, `05_middle_aged`, `06_elderly`, and `07_cantonese` in `assets/audio/voices/manifest.json`.
> Verified on 2026-12-26 against the WAV files on disk.

## Selection Basis

- The four pools contain **203 manifest entries and 203 corresponding WAV files**. Every manifest path is unique, exists, is non-empty, and opens as 24 kHz / mono / 16-bit PCM WAV.
- Disk and manifest sets are identical: **0 missing and 0 unlisted files**. All 203 actual WAV durations match the manifest within 20 ms.
- The shortlist prioritizes manifest timbre labels such as `柔和自然`, `温厚知性`, `稳重醇厚`, `清朗自然`, and `温和苍老感`; clean SNR; conversational pace; and regional coverage.
- SNR, F0, duration, pace, timbre, region, and age labels below are the exact manifest values. WAV existence, format, and duration were independently checked; SNR and F0 were not re-estimated.
- This is a metadata-led casting shortlist, not a substitute for an in-engine listening pass. The archive transcripts are corpus prompts, not authored game dialogue: use them to judge clip structure and content fit, not as the character's intended line.

## Verified Inventory

| Group | Manifest | Disk WAV | Gender | Duration s (min-max; mean) | F0 Hz (min-max) | Pace cps (min-max) | SNR dB (min-max; median) | Sources |
|---|---:|---:|---|---|---|---|---|---|
| `04_adult` | 90 | 90 | 38 M / 52 F | 2.34-8.98; 5.43 | 87.0-263.8 | 2.87-7.28 | 26.2-98.5; 58.8 | AISHELL-3 35; CV21 zh-CN 38; CV25 zh-TW 17 |
| `05_middle_aged` | 79 | 79 | 48 M / 31 F | 2.26-8.74; 4.74 | 103.0-269.7 | 3.12-6.60 | 39.0-111.2; 56.9 | AISHELL-3 6; CV21 zh-CN 32; CV25 zh-TW 41 |
| `06_elderly` | 9 | 9 | 3 M / 6 F | 2.59-7.28; 4.85 | 121.2-260.9 | 3.67-5.16 | 38.4-106.0; 53.1 | AISHELL-3 2; CV21 zh-CN 1; CV25 zh-TW 6 |
| `07_cantonese` | 25 | 25 | 16 M / 9 F | 2.23-7.68; 4.05 | 87.9-233.0 | 3.56-7.23 | 38.3-108.8; 54.8 | CV22 yue 25 |
| **Total** | **203** | **203** | **105 M / 98 F** | - | - | - | - | - |

Notes:

- `CV21` = Mozilla Common Voice 21.0 (zh-CN), `CV22` = Mozilla Common Voice 22.0 (yue Cantonese), `CV25` = Mozilla Common Voice 25.0 (zh-TW).
- License split: 43 AISHELL-3 files are Apache-2.0; 160 Common Voice files are CC0 1.0.
- `07_cantonese` age labels: 13 at about 20-29, 6 at 30-39, 2 at 40-49, 1 at 50-59, 1 at 60-69, and 2 at 13-19.
- More male elderly voices would be a useful expansion target: the current pool has only three men and no age-labeled voice above 79.

## Top 20 Curated Voices

### Adult

| # | Exact WAV path | Age / gender | Region or accent | Timbre | F0 Hz | Duration s | Pace cps | SNR dB | Transcript | Ideal narrative role |
|---:|---|---|---|---|---:|---:|---:|---:|---|---|
| 1 | `assets/audio/voices/04_adult/adult_female_014.wav` | About 26-40 / female | 北方普通话 | 温厚知性、语速适中、棚录高保真 | 190.5 | 6.29 | 3.81 | 95.2 | 麦克莱利在科纳铁人三项世锦赛的工作比较特别。 | Warm mother leaving an unhurried 6-second WeChat voice note; calm and trustworthy. |
| 2 | `assets/audio/voices/04_adult/adult_female_042.wav` | About 26-40 / female | 北方普通话 | 柔和自然、语速适中、棚录高保真 | 233.0 | 5.35 | 4.34 | 93.7 | 所有这些都让人回想起一段并不那么愉快的过去。 | Reflective mother or close relative recording a private, late-night memory. |
| 3 | `assets/audio/voices/04_adult/adult_female_021.wav` | About 29-39 / female | 普通话（北京市） | 柔和自然、语速适中、人声极净 | 198.3 | 4.14 | 3.52 | 61.2 | 由大温哥华区域局管理。 | Calm Beijing coworker or upstairs neighbor sending a short reassurance. |
| 4 | `assets/audio/voices/04_adult/adult_female_023.wav` | About 29-39 / female | 普通话（广东省） | 柔和自然、语速适中、人声极净 | 199.2 | 7.48 | 3.94 | 55.9 | 近年来昆虫也用来做为药品或是其他医疗用物质的潜在来源。 | Southern-China shopkeeper or steady coworker explaining something without haste. |
| 5 | `assets/audio/voices/04_adult/adult_male_011.wav` | About 29-39 / male | 普通话（辽宁省） | 稳重醇厚、语速适中、人声极净 | 112.7 | 6.41 | 4.46 | 77.6 | 远至路易斯安那州东部的部分地区都受到了风害的影响。 | Quiet Northern father giving practical reassurance; never theatrical. |
| 6 | `assets/audio/voices/04_adult/adult_male_017.wav` | About 29-39 / male | 普通话（四川省） | 稳重醇厚、语速适中、人声极净 | 121.8 | 5.51 | 4.83 | 54.1 | 外札萨克蒙古中的喀尔喀四部后来成为外蒙古。 | Grounded Sichuan father or neighborhood diner owner; warm but reserved. |

### Middle-Aged

| # | Exact WAV path | Age / gender | Region or accent | Timbre | F0 Hz | Duration s | Pace cps | SNR dB | Transcript | Ideal narrative role |
|---:|---|---|---|---|---:|---:|---:|---:|---|---|
| 7 | `assets/audio/voices/05_middle_aged/middle_female_016.wav` | About 50-59 / female | 台湾国语 | 柔和自然、语速舒缓、人声极净 | 206.9 | 4.21 | 3.36 | 71.8 | 不要讓任何人阻止你追逐夢想 | Kind mother or auntie encouraging a younger character; built for a bedside voice note. |
| 8 | `assets/audio/voices/05_middle_aged/middle_female_022.wav` | About 45-59 / female | 北方普通话 | 柔和自然、语速舒缓、棚录高保真 | 222.2 | 8.29 | 3.30 | 51.4 | 于是我们就在开普敦附近买下了一个废弃的旅馆。 | Warm mother leaving a longer WeChat message or telling a slow family story. |
| 9 | `assets/audio/voices/05_middle_aged/middle_female_011.wav` | About 50-59 / female | 普通话（北京市） | 柔和自然、语速明快、人声极净 | 201.7 | 6.47 | 5.56 | 62.7 | 灵丘县的名字来源于战国时提出胡服骑射的赵武灵王的墓被安放在这里。 | Late-night diner auntie: brisk, familiar, and comfortable talking while working. |
| 10 | `assets/audio/voices/05_middle_aged/middle_male_036.wav` | About 50-59 / male | 台湾国语 | 清朗自然、语速适中、人声极净 | 145.5 | 2.59 | 4.57 | 63.1 | 再忙，也要陪你一起加班！ | Steady coworker or mentor; ideal for a compact "I am still here" message. |
| 11 | `assets/audio/voices/05_middle_aged/middle_male_024.wav` | About 40-49 / male | 普通话（福建省） | 稳重醇厚、语速舒缓、人声极净 | 132.6 | 7.11 | 3.23 | 98.3 | 中华民国初年该镇为顺义县下辖第四区。 | Quiet Southern father or veteran shopkeeper delivering slow, measured counsel. |
| 12 | `assets/audio/voices/05_middle_aged/middle_male_038.wav` | About 50-59 / male | 普通话（山西省） | 清朗自然、语速适中、人声极净 | 147.2 | 3.72 | 4.14 | 111.2 | 黄光山玄德古寺的历史年代为宋代。 | Steady Northern neighbor, teacher, or mentor giving a short clear reminder. |

### Elderly

| # | Exact WAV path | Age / gender | Region or accent | Timbre | F0 Hz | Duration s | Pace cps | SNR dB | Transcript | Ideal narrative role |
|---:|---|---|---|---|---:|---:|---:|---:|---|---|
| 13 | `assets/audio/voices/06_elderly/elderly_female_002.wav` | About 70-79 / female | 台湾国语 | 温和苍老感、语速适中、人声极净 | 196.7 | 5.45 | 4.30 | 106.0 | 早已知道必有相似之處。早已知道必有相似之處。 | Kind 70-plus neighborhood grandma recalling an old family memory or offering a blessing. |
| 14 | `assets/audio/voices/06_elderly/elderly_female_005.wav` | About 60-75 / female | 北方普通话 | 温和苍老感、语速适中、棚录高保真 | 254.0 | 6.14 | 4.05 | 94.2 | 中学生看风景不慎落水苦抱桥墩儿六小时获救。 | Northern neighborhood grandma or market auntie; warm six-second answer to a family call. |
| 15 | `assets/audio/voices/06_elderly/elderly_male_002.wav` | About 60-69 / male | 台湾国语 | 沧桑厚重、语速适中、人声极净 | 122.4 | 2.87 | 4.11 | 65.8 | 每天二十分鐘克服拖延症 | Kind grandpa giving a brief, slightly amused practical reminder. |
| 16 | `assets/audio/voices/06_elderly/elderly_male_003.wav` | About 60-70 / male | 中国大陆普通话 | 沧桑厚重、语速适中、人声极净 | 123.1 | 6.08 | 3.91 | 46.4 | 此时必须通报警察才能解除闪红灯。 | Mainland grandpa telling a cautious six-second recollection; audition the lower-SNR edge before lock. |

### Cantonese

| # | Exact WAV path | Age / gender | Region or accent | Timbre | F0 Hz | Duration s | Pace cps | SNR dB | Transcript | Ideal narrative role |
|---:|---|---|---|---|---:|---:|---:|---:|---|---|
| 17 | `assets/audio/voices/07_cantonese/yue_female_005.wav` | About 60-69 / female | 粤语（香港/广东） | 柔和自然、语速适中、人声极净 | 203.4 | 3.43 | 4.16 | 107.3 | 好，我講嘅係中國粵語，係中文 | Cantonese-speaking elder or neighborhood auntie giving a gentle, settling reply. |
| 18 | `assets/audio/voices/07_cantonese/yue_female_001.wav` | About 30-39 / female | 粤语（香港/广东） | 温厚知性、语速适中、人声极净 | 155.8 | 6.54 | 4.31 | 56.0 | 佢打嗰下，大家一齊放工走，跟住就會塞晒所有交通幹道 | Cantonese steady coworker or neighbor explaining a shared problem in one natural breath. |
| 19 | `assets/audio/voices/07_cantonese/yue_male_004.wav` | About 50-59 / male | 粤语（香港/广东） | 低沉磁性、语速明快、人声极净 | 110.6 | 4.18 | 5.19 | 57.4 | 以前香港嗰啲電影同埋電視劇都係粵語字幕 | Cantonese older neighbor or uncle adding a nostalgic, streetwise aside. |
| 20 | `assets/audio/voices/07_cantonese/yue_male_010.wav` | About 30-39 / male | 粤语（香港/广东） | 稳重醇厚、语速明快、人声极净 | 115.9 | 5.38 | 5.06 | 67.7 | 夜晚嗰餐要等到夜晚黑先至有得食喎！咁早阿媽唔畀食 | Cantonese late-night diner owner or neighbor; familiar, direct dinner banter. |

## Regional Warmth Pairings

### Sichuan / Southwestern Diners

- Lead with `adult_male_017` (Sichuan Mandarin, F0 121.8 Hz, SNR 54.1 dB) as the quiet father or diner owner.
- Add `middle_male_001` as a slower 40-49 alternate: F0 103.0 Hz, 7.13 s, 3.66 cps, SNR 41.8 dB, labeled `日常自然感`. It is the only Sichuan middle-aged voice, so audition for hiss or room tone before using it as the hero.
- Broader Southwestern Mandarin support can come from `adult_male_016` (Chongqing, SNR 60.6 dB) and `middle_male_013` (Chongqing, SNR 78.9 dB).
- Coverage limit: there is **no female Sichuan or Chongqing voice** among the 203 target clips. Cast the mother with explicitly non-dialect Mandarin and carry Sichuan locality through food, room tone, and writing rather than mislabeling her accent.

### Northeast Apartment Corridor

- Use `adult_male_011` (Liaoning Mandarin, steady, SNR 77.6 dB) as the quiet father and `adult_female_015` (Jilin Mandarin, SNR 52.0 dB) as a brisk adult family member.
- `adult_female_015` runs at 7.28 cps, so use her for an urgent or practical line, not a slow comforting mother beat.
- Coverage limit: the target pools contain no middle-aged or elderly Northeast-labeled voice. Keep this pairing to a young family or import a new recorded elder if the scene needs a Northeast grandmother.

### Jiangsu Neighbor Household

- `adult_female_040` provides the closest warm Jiangsu female texture: 7.18 s, F0 230.8 Hz, 4.16 cps, SNR 52.7 dB, `柔和自然`.
- Pair her with `middle_male_029` as the quiet Jiangsu father or neighbor: 5.12 s, F0 134.8 Hz, 4.23 cps, SNR 69.0 dB, `稳重醇厚`.
- `adult_male_007` adds a faster Jiangsu male voice (6.02 cps, deep F0 109.6 Hz, SNR 45.1 dB) for a shopkeeper, coworker, or cousin rather than the slow father.
- This is the strongest multigenerational regional pairing in the current pool; keep their paces distinct so the scene reads as one street, not one narrator.

### Cantonese Old Building / Night Market

- Build the block across generations: `yue_female_005` (60-69 grandma/auntie) + `yue_male_004` (50-59 older neighbor) + `yue_female_001` (30-39 steady coworker) + `yue_male_010` (30-39 diner owner).
- Use `yue_male_005` (about 20-29, SNR 108.8 dB) if the scene needs a clean younger colleague; keep his faster 5.84 cps delivery for practical dialogue.
- Coverage limit: there is one 60-69 woman and one 50-59 man only. A four-voice "all elders" table needs new recordings; otherwise frame the scene as two elders and two younger neighbors.

### Beijing / Northern Urban Ensemble

- Use exact Beijing-labeled voices `adult_female_021`, `middle_female_011`, `middle_male_011` (F0 119.1 Hz, SNR 69.6 dB), and `adult_male_030` (F0 154.8 Hz, SNR 56.2 dB) for coworkers, neighbors, or an extended urban family.
- Add `adult_female_014` and `adult_female_042` when the scene needs a softer, more intimate mother voice without a province-specific claim.
- Keep Shanxi `middle_male_038` and Liaoning `adult_male_011` as neighboring Northern voices, not as interchangeable Beijing locals.

### Guangdong Mandarin + Cantonese Storefront

- Pair Guangdong Mandarin `adult_female_023` and `adult_male_023` (F0 134.8 Hz, SNR 72.0 dB) with Cantonese `yue_male_010` and `yue_female_001`.
- This gives a natural code-switching neighborhood: Mandarin-facing coworkers at the counter and Cantonese family or longtime customers in back. Keep each character's language choice consistent across scenes.

## Production Notes

- Nineteen of the 20 selections are at or above 50 dB manifest SNR; the only exception below 50 dB in the shortlist is mainland grandpa `elderly_male_003` at 46.4 dB.
- Do not equate "warm" with "slow": several strongest performances are in the 4.1-5.2 cps range. Preserve local conversational rhythm instead of globally slowing every regional voice.
- Lock final casting after listening to each shortlisted clip in context at game playback level. Check sibilance, room tone, and whether the clip leaves enough clean tail for UI or music ducking.
- The manifest reports high SNR values but does not encode microphone distance, room reflections, or emotional acting range. Those remain an audition requirement.

## Verification Footer

- Manifest: `assets/audio/voices/manifest.json`
- Verified counts: `04_adult=90`, `05_middle_aged=79`, `06_elderly=9`, `07_cantonese=25`; total `203`.
- Disk check: `203` manifest files, `203` WAV files on disk, `0` missing, `0` unlisted, `0` invalid WAVs, `0` duration mismatches over 20 ms.
