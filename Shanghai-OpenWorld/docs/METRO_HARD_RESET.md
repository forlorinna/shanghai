# V9.2.3 地铁返工预览

陆家嘴 2 号线及 14 号线采用独立站厅和站台。普通行走贯穿安检设备区、闸机、楼梯、站台、换乘走廊及车厢。地面入口与地下站厅之间仍有一次场景切换。选中地图上的「陆家嘴 · 3号口」，步行靠近入口，按 E 或触屏互动即可进站。闸机收取一次 3 元游戏币。车门和屏蔽门打开后，直接走进车厢。看屏幕上的下一站，确认方向后再上车。抵达后走下车，返回站厅，靠近出口标志互动。

## 参考资料与实际用途

| 参考 | 实施依据与差距 |
| --- | --- |
| [陆家嘴站导向索引](https://ditietong.cn/cities/shanghai/stations/lujiazui/guide) · [申通地铁 2025 年布局报道](https://sghexport.shobserver.com/html/baijiahao/2025/03/26/1536696.html) | 保留明确出口编号及付费换乘，建模安检、闸机、自动售票区、服务窗口。大厅与楼梯尺寸为模拟；出口覆盖仍有限。 |
| [陆家嘴 2 号线站台实拍](https://commons.wikimedia.org/wiki/File:The_Line_2_Platform_of_Lujiazui_Station_in_Shanghai_2025.jpg) | 参考浅色方柱、深色屏蔽门、线性吊顶、窄黄边与绿线标识，制作独立网格。 |
| [陆家嘴 14 号线站厅实拍](https://commons.wikimedia.org/wiki/File:The_Line_14_Concourse_of_Lujiazui_Station_in_Shanghai_2025.jpg) · [站台实拍](https://commons.wikimedia.org/wiki/File:The_Line_14_Platform_of_Lujiazui_Station_in_Shanghai_2024.jpg) | 按实拍调整香槟色饰墙、木色吊顶鳍片、线性灯与石材，玻璃门及导向牌采用独立材质。站厅体量与布置尚待进一步核对。 |
| [《今朝踏浪》公开视频](https://www.bilibili.com/video/BV1DN4y1T7MU/) · [14 号线设计新闻](https://sh.people.com.cn/n2/2021/1227/c176737-35069505.html) | 公共换乘以经过国金中心下方的长通道为依据。游戏通道采用原创波形悬件，未复用 teamLab 影片，具体位置、高程、布置与作品形式仍有差距。 |
| [南京东路 2 号线实拍](https://commons.wikimedia.org/wiki/File:The_Line_2_Platform_of_East_Nanjing_Road_Station_in_Shanghai_2024.jpg) · [豫园 14 号线实拍](https://commons.wikimedia.org/wiki/File:Station_hall_of_Yuyuan_Garden,_Shanghai_Metro_Line_14.jpg) | 南京东路采用冷灰饰面与独立指引。豫园采用起伏吊顶与暖白灯带，艺术吊顶的准确形态和照明仍待细化。天潼路及浦东南路属于模拟还原。 |
| [14A01 车辆外观和内装档案](https://commons.wikimedia.org/wiki/Category:Shanghai_Metro_14A01) · [车辆供应商公开资料](https://www.dellner.com/wp-content/uploads/2022/07/Dellner-in-the-Chinese-market-2024.pdf) | 游戏制作三节可步行车厢，有车头、走行部、座椅、扶手、灯和独立门。各线共享基础建模结构并采用相应配色。14 号线真实列车为八节 A 型编组。车头、内装和编组仍为模拟。 |

## 运行和构建

- 站点和入口采用项目原有 OSM 快照。隧道按站点连续插值，深度、曲线、停站和班次以游戏模拟为准。每条线路一列车往返，同方向显示随时刻变化，NPC 目前仅在站厅和站台巡游。
- Blender 4.3.2 从 Python 建模，多次经本地 Blender MCP 执行并导出。可编辑源模型在 `assets/models/source_blend/metro/metro_public_spaces.blend`，实际运行的 GLB 和各模型三角面统计在 `assets/models/metro`。隐藏的源模型集合可在 Blender Outliner 启用。
- 站厅和站台铺装绑定已入库的 CC0 扫描石材。地下摄像机使用独立环境光，灯具使用局部代价较低的光源。室内烘焙、接触阴影与移动设备性能仍待完成。
- 乘客在列车运行时沿用通常的角色输入。列车运行区与城市建筑使用不同碰撞层。车上存档仍安全恢复到可用地面出口，应用存档格式无迁移。
- 运行证据来自原 Godot 游戏中的脚本输入驱动，角色使用普通移速和互动；地面起始点通过地图定位，站内和轨道过程按游戏物理运行。图形通过 Linux 桌面 Compatibility 捕获。
- 操作台、售票机与服务窗口为可辨认的实物布置。扶梯、无障碍电梯、精确双向站台和 NPC 上下车尚待实现。现阶段未通过照片级视觉或澎湃 OS 4 真机验收。

### 复现

```sh
blender --background --python tools/build_metro_hard_reset.py
tools/godot.sh --headless --editor --import
tools/godot.sh --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- 2
tools/godot.sh --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- 14
tools/godot.sh --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- 10
tools/godot.sh --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- 2 motion
tools/godot.sh --headless --fixed-fps 60 --script res://tests/transport_v9.gd
```

## V9.2.3 验证记录

| 检查 | 结果 |
| --- | --- |
| 陆家嘴到南京东路 | 23 项通过，6,981 个物理步。游戏中刷卡、上下列车、车内行走及出站。 |
| 陆家嘴换乘 14 号线到豫园 | 31 项通过，11,891 个物理步。包含步行通过换乘通道、乘坐开往正确方向的列车及出站。 |
| 列车跨江连续性 | 两条路线逐步采样，列车最大单步位移为 0.400 m，符合测试速度上限和物理步长。 |
| 10 号线补充回归 | 南京东路从 2 号线站厅步行换乘并乘车至豫园，31 项通过。 |
| 飞行回归 | 18 项通过，覆盖一般飞行、跨江、碰撞、屋顶着陆和沙盒档。 |
| 地图及外白渡桥回归 | 19 项通过。包括入口定位、双向驾车和两侧步道。 |
| 既有玩法 | 独立空白存档环境中 39 项通过。初跑与录制任务共用配置时有 7 项失败，独立复跑已通过。 |
| Android 包 | V2/V3 签名、原证书、包名、目标 API 36、ARM64、16 KiB 对齐、压缩完整性及地铁模型和报站资源已核对。AAPT 仍显示此前记录的 themed_icon 资源表警告。ADB 未发现设备。 |
| GitHub | 使用原生 Release 附件发布。完整下载后哈希与签名包一致。APK SHA-256 为 `3b125e2d60f907d5a7d6ccaf92172e58525b3cb723ef627b440f50cbcb142c14`。 |
| 视觉 | [实拍来源与 Godot 截图对照](metro-evidence/README.md)。照片级视觉验收仍不通过。 |

[单 APK](https://github.com/forlorinna/shanghai/releases/download/skyline-v9.2.3/Shanghai-Skyline-V9.2.3-ARM64.apk) · [SHA-256](https://github.com/forlorinna/shanghai/releases/download/skyline-v9.2.3/SHA256SUMS)

## 陆家嘴公开站层图复核

[2 号线站层图](https://ditietong.cn/assets/station-content/shanghai/lujiazui/floor-plan-detail-3a51f05b01bb.webp)明确了 B1 站厅、B2 岛式站台、3 号口位于世纪大道及银城中路，以及靠 6 号口侧的 14 号线换乘通道。站厅与站台之间在图上分布多个垂直通道。

[14 号线站层图](https://ditietong.cn/assets/station-content/shanghai/lujiazui/floor-plan-2-detail-e114b23a5ea1.webp)显示独立站厅、岛式站台、7/8/9A/9B/10 号口、跨层扶梯和电梯。当前预览保留付费区换乘关系，两个大厅的测绘尺寸、双向站台、出口分支及全部垂直交通设施仍未按站层图落实。站层图为外部参考，未嵌入游戏资源。

补充车厢运动测试中，测试员在列车行进时沿过道往返两次，每次移动期间列车前进超过 6 m。桌面运行录像、实拍参考与截图可从[本页附件索引](metro-evidence/README.md)访问。豫园吊顶的创作和技术背景可核对公开的设计解析资料。 [《上海脉搏》设计解析](https://www.ceta.com.cn/182/202201/1058.html)
