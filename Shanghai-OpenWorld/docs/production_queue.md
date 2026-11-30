# V10 连续生产队列

从 `ce4218e` 续作，在 `forlorinna/shanghai:v10/blueprint-rework` 逐批提交。图中的四项为现实参考目标。工程文件、执行记录和验收状态分别保存在资产档案和 [台账](../asset_status.json)。[续作正文及嵌套附录](Shanghai_V10_Continue.txt) · [上一批基线](V10_CONTINUATION.md) · [历史执行矩阵](V92_CHAPTER_LEDGER.md)

| 队列 | 资产与执行顺序 | 当前验收门槛 |
| --- | --- | --- |
| A | A001 金茂西裙楼和入口 → A002 环球金融中心 → A003 上海中心 → A004 东方明珠 → A005 震旦 | 公开尺寸、关键截面、可配准实拍、近景构造、独立母版及 Godot 绑定 |
| B | B001 和平饭店周边逐门牌、B002 外滩逐栋、B003 两岸常规街区和明珠环 | 连续真实街段、朝向和路网、立面与屋顶近景 |
| C | S005 天潼路、S006 浦东南路 14 号线，同时保留原五处 | 实地入口控制点、无位置跳变、步行往返、站台设施、乘降录像 |
| D | C001 IONIQ 5 城市配置 → C002 Model 3 → C003–C012 | 独立车身，真实尺寸，底盘、座舱、夜雨驾驶和移动端逐车验收 |
| E | E001 真实上海摄影测量与 3DGS | 目标地理覆盖、同一场景重叠视角、可重发许可、实际训练和配准 |
| F | F001 Android 预览、F002 高清分区、F003 运行录像、F004 正式发行 | 发布包实测、覆盖升级、两卷以上实际跨区验证和用户视觉验收 |

## 可复现命令

- 运行 `godot --headless --fixed-fps 60 --script res://tests/ioniq5_v10.gd`，检测常规开局、购买、驾驶、仪表、恢复和车流低模。可在实际桌面渲染时设 `SHANGHAI_EVIDENCE_DIR` 保存游戏视角。
- 运行 `godot --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- return-approach tiantong` 或 `pudong14`，回归地面至站厅往返。原路线参数 `2`、`14`、`10` 用于回归进站、换乘和出站。
- 运行 `bash tools/test_offline_regions.sh`，测试签名、损坏拒绝、命名空间隔离和回滚。测试封包使用测试密钥。
- 运行 `bash tools/build_v10_preview.sh <Godot工程目录> <已核对的V7兼容APK> <预览APK输出路径>`，使用同一原签名构建。准备原工程的 Godot 4.7.2 导出模板、JDK 17、Android build-tools 36 与本地原签名目录。可以设置 `APKANALYZER` 生成独立 Manifest 报告。

## 已排除的上海实景来源

Horizon-GS 项目公开展示五套合成场景和两套真采集场景。公开项目页未提供可将这两个场景认定为陆家嘴、外滩的地理控制。BONAI 标注中有上海斜视航片，数据卡许可标为 unknown，且用途和现有元数据不足以确认合法的可配准多视角采集。SpaceNet 上海页提供遥感道路样本与影像采集时间，缺少用于街面实景重建的对应重叠视角。三者均未导入，真实上海 3DGS 覆盖仍为 0 km²。[Horizon-GS](https://city-super.github.io/horizon-gs/) · [BONAI 数据卡](https://huggingface.co/datasets/jwwangchn/BONAI) · [SpaceNet 上海](https://www.spacenet.ai/shanghai/)

## 当前一批验收

- 金茂独立重建西裙楼和南入口。旧西裙楼从两套地图分块及天际线移除。实测引擎碰撞、前后同机位及步行通过。环球金融中心按 58 米底部截面及公开立面深化，三档 GLB 均绑定，贯通洞口通过 48 条 Blender 网格验证以及 16 条双向 Godot 物理验证。建筑 A 级候选仍为 0，实测横向尺寸、真实照片相机位姿及地面细节仍需校准。[金茂入口](v10/jinmao-podium-portal-runtime-comparison.jpg) · [金茂步行](v10/jinmao-south-porch-walk.mp4) · [环球金融中心塔冠](v10/swfc-crown-runtime.jpg)
- 游戏已开放的七处入口都完成地面至站厅的连续步行往返。新入口站台照片对照仍能看到地面光泽、文字、屏蔽门和街口比例差异。两端街面之间的新版乘车长片、双向独立站台、列车细节和 Android 回归未完成。[站点实拍对照](v10/metro-street-and-platform-review.jpg) · [步行往返日志](v10/metro-access-runtime.txt)
- IONIQ 5 已作为普通开局、非沙盒车库和车流车型上线，在 Godot 桌面通过转向、制动、倒挡、仪表与存档回归。新城市接入 1 辆，照片级车型正式验收 0/12。Model 3 母版已转换并确认前后轴需校准，暂未投入游戏。[车内外截图](v10/ioniq-city-runtime.jpg) · [运行日志](v10/ioniq-city-runtime.txt)
- Android 单 APK 预览使用相同应用 ID 及原签名，系统版本名称仍为 9.2.4，必要的安装构建编号为 21。出包时检查了运行资产、Manifest、签名、ARM64 和 16 KiB 分段。当前 ADB 清单为空，真机安装、安卓离线玩法及覆盖保存未验证。新版高清资源分卷尚未发布。[安装包校验](v10/android-preview-21/verification.txt) · [签名](v10/android-preview-21/signing.txt)

[GitHub Android 开发预览](https://github.com/forlorinna/shanghai/releases/tag/v10-blueprint-preview-build21) · [构建发布 GitHub Actions](https://github.com/forlorinna/shanghai/actions/runs/46321239055)

后续回归需要让飞行边界覆盖天潼路新增地面分块。当前可步行跨越该分块接缝，飞行仍使用原飞行边界。
