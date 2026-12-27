# 《给明天留一份》v10 本地试发行交付

## 试玩体验

- 从标题页开始走原有六条生活线。便利店、出租屋、停电楼道、黄昏门边和清晨各有一个可探索的停顿。玩家可停留、触摸物件、打开手机或收音机，也可以立即点「继续」接回主线。
- 地图随剧情开放阳台、楼下巷口、深夜厨房和手账工作台。手机提供对话、语音和安静退出，工作台可以转动查看生活物件，终幕可以盖火漆、回看手势并写纪念信。
- 修正了探索提示文件覆盖热点、聊天气泡竖排和地图遮挡。主线接入 16 条按场景制作的替换对白，包含阿珍的粤语语音及实际音频时长。家庭边界保持不可逆，周叔尾声里三条标记为不适合该边界的内容会被跳过。

## 交付与证据

- Godot 工程 ZIP、三个试玩包、实机演示和验收材料均随 v10.0.0 发布。 [GitHub 发行页](https://github.com/rikfish163-rgb/pkson/releases/tag/v10.0.0) · [Godot 工程运行说明](../../game/README.md)
- 严格验收通过 v9 的 18 项回归门禁和 v10 的 18 个验收记录。24 张实机截图通过视觉门禁且哈希一致，53 件 3D 道具均低于 10,000 面，325 条 OGG 全量解码通过。三个发行包与披露文件共 7 项校验和一致。
- [Linux 独立版](../../build/v10/release/SaveSomeForTomorrow.x86_64) · [Windows 独立版](../../build/v10/release/SaveSomeForTomorrow.exe) · [Android ARM64 试玩 APK](../../build/v10/release/SaveSomeForTomorrow.apk) · [发行文件校验和](../../build/v10/release/SHA256SUMS.txt)
- [实机演示](../../build/v10/showcase/SaveSomeForTomorrow_v10_Demo.mp4) · [RTX 3070 实机图集](../../build/v10/gallery/contact_sheet.png) · [显卡与截图时间](../../build/v10/gallery/gpu_capture_manifest.json) · [逐帧哈希](../../build/v10/gallery/gallery_manifest.json)
- [总验收报告](../../build/v10/qa/v10_all_gates_report.json) · [开局到终幕与自由探索测试](../../build/v10/qa/logs/v10_test_test_v10_main_boot_and_trays.log) · [打包验证日志](../../build/v10/qa/recheck/export.log)

复测命令如下。

```bash
bash tools/v10/run_v10_master_gates.sh --require-v10 --require-captures --require-gpu-manifest --strict
bash tools/reboot_v9/build_release.sh --skip-gates --strict --out-dir "$PWD/build/v10/release"
```

## 当前边界

- 1,054 个新增叙事单元和 2,412 条字幕是内容库的校验计数。扩展路线全文、部分深谈、街坊偶遇和明信片仍待接入游戏入口。当前包可试玩完整主线和已经接入的探索、手机、广播与工作台。
- Linux 已做独立启动验证。Windows 校验了可执行文件，Android 校验了 ARM64 包结构、签名与权限。本轮 Windows 和 Android 未真机走查，APK 使用本机调试签名供试玩。
- v10 发布为 GitHub 预发行试玩版，v9.0.0 保持为稳定发行版。此前的独立审计保留为整改前纪录。 [整改前审计](supervision/audit_v10_final_ship.md)
