# Playbook · Art 3D / 2.5D（水彩融合与 3D 资产美术）

> 核心目标：死守“6 张水彩底板 + 透明 3D SubViewport”的温暖融合质感，绝不退化成廉价 2D 贴纸拼贴或灰盒占位。

## 1. 保留 6 张水彩底板 + 透明 3D SubViewport 融合架构

- 现有 **6 张核心水彩底板（watercolor plates）** 是本作的视觉地基，未经制作人明确签字禁止替换、覆盖或降饱和。
- 3D 场景运行在**透明背景 `SubViewport`** 之上，与水彩底板做分层透视、暖光照与色彩融合。
- **严禁破坏 `transparent_bg = true`、`WorldEnvironment` 色调映射或相机 FOV 对齐**——一旦对位偏移或背景不透明，底板质感将瞬间丢失。
- 新增 3D 灯光与雾效时，必须匹配对应底板时段（晨间通透 / 午后暖金 / 黄昏琥珀 / 夜晚安宁），禁止出现冷蓝过曝或死黑阴影。

## 2. 沙盒化 Blender 5.3.1 管线规范

- 本机默认通过无头 CLI 执行可复现建模导出（零交互依赖）：
  ```powershell
  & "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" `
    --background --factory-startup `
    --python tools/swarm_v2/blender_prop_pipeline.py -- --prop <name> --out <path.glb>
  ```
- 所有新道具导出 `.glb` 前必须满足：
  1. **原点（Origin）合理**：落地物件原点位于底面中心，手持/悬浮物件位于几何重心；
  2. **法线朝外、缩放已应用（Apply Scale = 1,1,1）**，防止 Godot 物理碰撞与光照畸变；
  3. **低面数手作质感**：轮廓圆润倒角（bevel），拒绝尖锐默认方块；材质粗糙度符合暖陶/木头/布料/纸张语义；
  4. **回读校验**：导出的 `.glb` 必须在 Godot 实机画面中截图确认无穿模、无缺材质、无 Z-fighting。

## 3. 零漂浮 2D 剪贴贴纸铁律（Zero Floating 2D Cutout Stickers）

- **严禁将 2D 平面图片硬贴在 3D 空间半空中充当道具**，除非明确是平面 UI/手账元素并带有纸面阴影与固定排版。
- 所有可交互场景物件必须是具备厚度、体积、接触阴影（grounding / contact shadow）与光照响应的实体 3D 模型或与底板透视严格咬合的分层资产。
- 严格审查常见美术缺陷清单（同步供给 `ab_critic_schema.json` 的 `art_defects`）：
  - **clipping（穿模）**：桌面道具嵌入桌板、角色手部穿过物件；
  - **floating props（漂浮）**：物件底部与支撑面之间出现明显悬空缝隙；
  - **z-fighting（重面闪烁）**：贴地毯/纸片与地板共面抖动；
  - **lighting seam（光影割裂）**：3D 物件亮面方向与水彩底板主光源相反；
  - **graybox regression（灰盒倒退）**：出现纯灰无材质几何体。

## 4. 交付物自检

- [ ] 6 张水彩底板完好无损，透明 3D `SubViewport` 对齐与曝光自然？
- [ ] 新 `.glb` 资产均经 `--background --factory-startup` 生成且接触阴影贴地？
- [ ] 实机截图对比基线无穿模、漂浮、Z-fighting、HUD 重叠或色温断裂？
