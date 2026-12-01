# P0 · 2015 Range Rover Sport L494 HSE 独立外观重建

**历史档案。** 玩家已撤销预览 28 的外观验收。现行母版及运行证据见 [本轮返工](../photo-registered/README.md)。

预览 26 的整车外观已撤销验收。预览 28 使用新车体，并保留蓝底白字沪B0F016、驾驶、上下车、车内外视角及存档接口。除内饰接口、现有号牌字模和项目材质／网格工具外，建模入口未读取或导入此前的车辆外观网格。

[实车、Blender 母版与 Godot 三方对照](vehicle-three-way.jpg) · [HDRI 摄影棚八个视角](studio-inspection.jpg) · [Godot 正前、正后、侧面、前后侧、顶部及灯组和车牌](godot-inspection.jpg)

## 参考与资产来源

美规 HSE 的造型、格栅材质、雾灯和轮圈选型以原厂图册印刷第 24 页为准，整车注册尺寸以第 60 页为准。用早期 L494 救援图校对车顶、轮拱和窗框的投影。图册、救援资料、设计专利和零件图只作参考，资料里的图片未入游戏包。[原厂 HSE 图册](https://s3.amazonaws.com/cdn.autoipacket.com/brochures/land%20rover/2015/2015-range-rover-sport.pdf#page=26) · [原厂车型尺寸](https://s3.amazonaws.com/cdn.autoipacket.com/brochures/land%20rover/2015/2015-range-rover-sport.pdf#page=62) · [早期 L494 救援图](https://www.landrover.be/content/dam/lrdx/pdfs/be/be-nl/LR-RR-Sport-Hybrid.pdf) · [前保险杠设计图](https://patents.google.com/patent/USD726083S1/en) · [格栅设计图](https://patents.google.com/patent/USD711293S1/en) · [L494 灯具目录](https://www.magnetimarelli-parts-and-services.de/content/dam/mmamps/italy/products/ricambi/bodyparts/Parts_Lighting_EN.pdf#page=272)

候选模型检索排除了采用 SVR 车身的模型、仅允许编辑用途的改装车和收费模型。未用这些模型或其网格。摄影棚使用 Poly Haven 的 CC0 Studio Small 09 HDRI 和 Blender 长条软光源观察曲面高光。[候选改装车和许可](https://www.turbosquid.com/3d-models/free-sport-3d-model/1495883) · [候选 SVR](https://sketchfab.com/ddiaz-design/collections/land-rover-base-models-961fa84760834190a8e2bf6888177c9e) · [摄影棚 HDRI](https://polyhaven.com/a/studio_small_09)

三方对照板中的真实车照片由 Vauxford 拍摄，进行了等比缩放。对照板按 CC BY-SA 4.0 发布。实车照片与引擎机位为近似配对，照片的车身颜色和轮圈配置存在不同。[实车前侧照片](https://commons.wikimedia.org/wiki/File:2015_Land_Rover_Range_Rover_Sport_HSE_3.0_Front.jpg) · [实车后侧照片](https://commons.wikimedia.org/wiki/File:2015_Land_Rover_Range_Rover_Sport_HSE_3.0_Rear.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)

## 曲面与材质

通过 Blender MCP 实际建模并导出。纵向多截面与三次 Bézier 插值控制车肩、腰线和四角过渡，钣金件保留独立分件和 Subdivision Surface。标志、窗框、导光件与饰件为独立实体。新前后灯组设有灯孔、壳体纵深、独立镜壳、透镜和导光件。车漆有独立清漆参数，玻璃、镀铬、雾面塑料、灯罩和橡胶按实际材质类型分开。Weighted Normal 用于成型的硬质饰件。在 Cycles 中将机盖高模细节真正烘焙为 1024×1024 切线空间法线，近景与驾驶档均在 Godot 中验证该贴图和清漆未被车辆涂装替换。两档法线贴图均在 Android 包内采用 ETC2 压缩。其余处的主要形状由几何承担。[母版 BLEND](../../../../assets/models/source_blend/vehicles/rrs_l494_exterior.blend) · [生成脚本](../../../../tools/build_l494_body_reset.py) · [已使用的机盖烘焙](l494-clamshell-normal.png)

摄影棚放大对照发现驾驶员内门板穿过新门皮。预览 28 将内门板和随门的内部饰件向内移，并保留原铰链和外门皮位置。在此前出现异常的七个采样点，重测射线均先命中外门皮。[门板复查](door-occlusion-check.txt)

母版评估为 951,682 三角面，近景、驾驶和 AI 档分别为 219,058 / 160,894 / 64,360 面。手机帧率和内存未真机验证。[母版与运行 LOD 统计](master-stats.txt) · [GLB 回读和资产哈希](glb-audit.json)

## 游戏与安装包

Godot 常规开局绑定三档新车型，并检查实体沪B0F016牌照、上下车、驾驶仪表、灯光、车内外镜头和存档恢复。APK 采用原应用 ID 和签名证书并复用可安装的 V7 清单策略，实际包内的三档场景已与本地导入场景逐字节比对。未连接 ADB 设备，澎湃 OS 实际安装和启动待验证。[GitHub 预览 28 发布页](https://github.com/forlorinna/shanghai/releases/tag/v10-l494-body-reset-build28) · [运行结果](runtime.txt) · [包内模型和烘焙文件校验](content-audit.json)

**整车外观仍待验收。** 对照图能看出机盖、后保险杠和轮拱仍有局部比例与高光差异，前后灯组的光学材质和饰件细分仍可精修。此次参考资料重建无量产 CAD 校准，也无玩家验收通过记录。
