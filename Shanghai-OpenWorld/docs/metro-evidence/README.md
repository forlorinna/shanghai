# 地铁实拍与 Godot 对照

## 陆家嘴并排对照

左为现场照片，右为 V9.2.3 Godot 运行画面。

![陆家嘴 2 号线站台，左实拍，右游戏](comparison-line2.jpg)

![陆家嘴 14 号线站厅，左实拍，右游戏](comparison-line14.jpg)

两张现场照片由 Kmchang28 拍摄。并排图对照片进行了等比缩放及拼接，按 CC BY-SA 4.0 提供。原始来源与许可见相关文件页。 [2 号线照片](https://commons.wikimedia.org/wiki/File:The_Line_2_Platform_of_Lujiazui_Station_in_Shanghai_2025.jpg) · [14 号线照片](https://commons.wikimedia.org/wiki/File:The_Line_14_Concourse_of_Lujiazui_Station_in_Shanghai_2025.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)

## 其他机位

左列摄影参考来自 Wikimedia Commons，照片作者和完整许可记录在对应文件页。右列均为 V9.2.3 在运行中的 Godot Compatibility 捕获，主体机位以便于比较为准。地面材料、道具比例、设施密度、线路导向、装饰与室内照明还有明显差距。

| 现场参考 | Godot 游戏画面 | 核对结果 |
| --- | --- | --- |
| [陆家嘴 2 号线站台照片](https://commons.wikimedia.org/wiki/File:The_Line_2_Platform_of_Lujiazui_Station_in_Shanghai_2025.jpg) | ![游戏内 2 号线站台](lujiazui-line2-platform.jpg) | 已有深色屏蔽门、黄色边线、浅色方柱及线性吊顶。实际岛式双边布局、导向和地面细节未完整重建。 |
| [陆家嘴 14 号线站厅照片](https://commons.wikimedia.org/wiki/File:The_Line_14_Concourse_of_Lujiazui_Station_in_Shanghai_2025.jpg) | ![游戏内 14 号线站厅](lujiazui-line14-hall.jpg) | 已有香槟色饰墙、木色弧形鳍片、石材和服务设施。缺少实拍的曲面墙细节、广告陈列与完整电梯区。 |
| [陆家嘴 14 号线站台照片](https://commons.wikimedia.org/wiki/File:The_Line_14_Platform_of_Lujiazui_Station_in_Shanghai_2024.jpg) | ![游戏内 14 号线站台](lujiazui-line14-platform.jpg) | 已有车站专属色系、金属梁和线性灯，真实墙面图案与门区安全提示仍需单独重制。 |
| [豫园 14 号线站厅照片](https://commons.wikimedia.org/wiki/File:Station_hall_of_Yuyuan_Garden,_Shanghai_Metro_Line_14.jpg) | ![游戏内豫园站厅](yuyuan-line14-hall.jpg) | 保留起伏吊顶主题，实物流线、吊顶分布和照明还原未通过。 |
| [14A01 内装与外观档案](https://commons.wikimedia.org/wiki/Category:Shanghai_Metro_14A01) | ![游戏内实体列车车厢](line2-carriage.jpg) | 游戏截图为 2 号线。两条游戏线路的车厢共享基础结构，实车所用车厢批次、联挂内装与标识均未测绘还原。 |

## 连续运行录像

两段由 Godot Movie Maker 从实际游戏连续输出，编码为 480×270、10 FPS。测试脚本通过正常移动输入走路、互动和上下车。地面和站厅沿当前游戏逻辑切换，其余乘车过程保留完整时序。录制帧率用于桌面证据，不作手机性能指标。

- [2 号线 · 陆家嘴至南京东路](https://github.com/forlorinna/shanghai/releases/download/skyline-v9.2.3/Shanghai-Metro-Line-2.mp4)
- [2 号线付费区步行换乘 14 号线 · 陆家嘴至豫园](https://github.com/forlorinna/shanghai/releases/download/skyline-v9.2.3/Shanghai-Metro-Line-14.mp4)
