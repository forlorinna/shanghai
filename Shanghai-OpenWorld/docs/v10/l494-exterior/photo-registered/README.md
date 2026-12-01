# 2015 Range Rover Sport L494 HSE 外观重建

P0 外观仍未验收。预览 28 的整车外观已由玩家撤销验收。本轮重新生成外壳、玻璃、前后灯组、轮拱和轮毂，模型入口只共享现有的基础座舱、虚拟沪B0F016号牌字模、车辆控制接口和网格工具。重建使用 Blender MCP，三档 GLB 均接入正常游戏加载路径。

## 字标与整车资料

原厂图册第 62 页的前后图分别以该轴轮距标定，推算两端完整字标在正视投影中约为 **854 毫米（前）**、**880 毫米（后）**。独立前后安装模板的十个孔位用于恢复各字宽度、中心位置和词间距。字高约 34 毫米，为照片估值。使用有厚度的独立字粒，各字以所在车身的安装面定位，前盖与尾门分别布置。字形参考原厂照片重画。模板有安装余量且照片有透视误差，未取得原厂字粒工程图。两种读数均保留来源和像素标记。 [测量数据](../../../../references/range_rover_l494_2015/blueprint/badge-guides.json) · [原厂第 62 页](https://s3.amazonaws.com/cdn.autoipacket.com/brochures/land%20rover/2015/2015-range-rover-sport.pdf#page=62) · [前安装模板](https://www.powerfuluk.com/products/front-lettering-template-for-range-rover-sport-l494) · [后安装模板](https://www.powerfuluk.com/products/rear-lettering-template-for-range-rover-sport-l494)

以轴距和参考尺寸约束五向包络，重新制作发动机盖、翼子板、低位进气口、灯组壳体和透镜、侧窗和四柱、尾门、扰流板、牌照框及 20 英寸 Style 520 轮毂。车身各连续截面、分件和细分修改器可在母版编辑。车漆、玻璃、外饰塑料与灯罩有独立材质。 [整车参考目录](../../../../references/range_rover_l494_2015/) · [BLEND 母版](../../../../assets/models/source_blend/vehicles/rrs_l494_exterior.blend) · [生成工具](../../../../tools/build_l494_photo_registered.py)

## 视觉证据

- [Blender 母版六视角](blender-views.jpg) · [三档 GLB 与线框](blender-lods.jpg)
- [Godot 街景多视角](godot-views.jpg) · [Godot 前后字标放大](godot-wordmark-close.jpg) · [完整号牌和灯组](godot-emblems.jpg)
- [实车、Blender 与 Godot 六组对照](vehicle-reference-comparison.jpg)。照片经等比裁切缩放，机位、配置及光照有差异。实拍署名及原始链接见 [来源表](../../../../references/range_rover_l494_2015/sources.csv)。该对照图采用 CC BY-SA 4.0。

## 验收边界

桌面游戏加载及运行结果见 [日志](runtime.txt)。GLB 回读的车体包围盒包含反光镜、牌照等外饰，不能直接和排除后视镜的车身宽度比较。实车前后保险杠、灯腔曲面、翼子板反光和与原厂照片的视觉一致性仍待复核。原厂 CAD 或标定整车扫描尚未取得，未达到可证明的 1:1。未连接 Android 真机。

Blender 母版评估为 1,287,098 个网格三角面，近景、驾驶、车流分别为 241416 / 182534 / 82676 面。 [母版统计](master-audit.json) · [运行资产统计及校验](glb-audit.json)

## Android 开发预览 29

发布单独的 ARM64 APK。版本代码为 29，包名为 `com.shanghai.openworld`，使用原发布签名。APK 已通过 ZIP 完整性、签名、对齐和 Android 清单检查。三档编译场景均与本地 Godot 导入文件逐字节核对。未连接澎湃 OS 设备，安装与启动待真机验证。 [GitHub 发布页](https://github.com/forlorinna/shanghai/releases/tag/v10-l494-reference-rebuild-build29) · [包内资产与 SHA-256](android-build29-audit.json)
