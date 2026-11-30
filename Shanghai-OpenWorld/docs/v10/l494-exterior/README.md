# RRS-L494-EXTERIOR-REBUILD

**P0 · 外观未通过。** 公开 APK 构建 24 仍使用被否决的 R24 车身。本次重建只进入现有 Godot 开发工程验证。APK 与旧发布记录均保留。

## 实际图纸

- 2015 北美原厂图册第 60 页（PDF 第 62 页）用于侧、前、后、顶四向与整车尺寸。轴距 2.92354 米，官方整车长 4.85140 米，展开后视镜宽 2.21996 米。原厂图册分别列带车顶行李架和带天线两种高度。[原厂图册镜像](https://cdn.dealereprocess.org/cdn/brochures/landrover/2015-range-rover-sport.pdf)
- L494 车身维修公开样张 E142496 给出前翼子板的安装孔之间 **1692.60 mm** 和 **1765.80 mm** 横距。数值对应安装孔。原厂早期救援线图用于复核侧围与后车门分缝。2014 混动版内部配置未用于复刻 HSE 车身。[维修样张](https://www.epcatalogs.com/?ACT=32&uq=6185_34_5492&ut=land-rower-range-rover-sport-l494-set-of-manuals-and-diagrams-pdf) · [原厂早期线图](https://www.landrover.be/content/dam/lrdx/pdfs/be/be-nl/LR-RR-Sport-Hybrid.pdf)
- 原厂尾门与 D 柱通报和独立实拍复核尾部关系。另从公开的 Mecum HSE 绕车视频抽取九帧，查看反射、侧窗与轮拱。资料索引附已下载的维修文件哈希。[JLR 通报](https://static.nhtsa.gov/odi/tsbs/2016/MC-10116935-9999.pdf) · [Mecum 实车视频](https://vimeo.com/1036514829) · [参考索引](references.json)

没有取得含外表面坐标与公差的 2015 同款量产 CAD 或校准整车扫描。原厂图册侧投影按轴距和高度注册后，筛查重叠率为 **86.14%**。该值受原图透视、阴影和分割影响，现有结果仍不能确认 1:1。新的高模包含牌照等附件的包围盒为 4.88519 × 2.22000 × 1.80500 米，和原厂的整车尺寸定义不同。[轮廓残差图](side-screening.png) · [复测工具](../../../tools/check_l494_side_projection.py) · [GLB 实测](glb-audit.json)

## 已落地的候选

旧车身、灯具、玻璃与车轮几何全部弃用，保留既有左舵座舱、仪表接口、稳定车型 ID、门铰链与虚拟沪B0F016字模。新外壳重建了翼子板、后车门弧形分缝、A/D 柱、尾翼、侧窗、前部透镜、前后保险杠、尺寸化牌照安装、轮拱及 20 英寸 Style 520 分叉轮圈。实际图册对照后又缩短了尾翼并调整后窗连接。

Godot 正常开局可加载高模，第三人称驾驶切换中模并同步轮胎及姿态，第一人称恢复高模。城市场景 AI 可以使用低模并使用自己的虚拟号牌。过桥物理测试 6 趟无失败。所有画面为桌面 Godot Compatibility，车辆近景 1440×810，视频 960×540。两段录屏记录局部路线。Android 真机画面与性能未验证。

- [Godot 八视图与两块牌照](godot-views.jpg)
- [真实照片与 Godot 近似视角对照](photo-comparison.jpg)
- [Blender 可编辑母版](../../../assets/models/source_blend/vehicles/rrs_l494_exterior.blend) · [线框、正投影与三档 LOD](blender-lods-wire.jpg)
- [陆家嘴环岛录屏](l494-ring.mp4) · [外白渡桥录屏](l494-bridge.mp4) · [实际运行与测试日志](runtime-checks.txt)

对照图中的真实照片分别由 Vauxford 拍摄，公开授权为 CC BY-SA 4.0，本对照图对照片做等比例缩放。原厂图册、维修资料和商业视频仅用于查阅，未分发其图像或模型数据。[前侧照片](https://commons.wikimedia.org/wiki/File:2015_Land_Rover_Range_Rover_Sport_HSE_3.0_Front.jpg) · [后侧照片](https://commons.wikimedia.org/wiki/File:2015_Land_Rover_Range_Rover_Sport_HSE_3.0_Rear.jpg) · [许可](https://creativecommons.org/licenses/by-sa/4.0/)
