# A003 上海中心大厦

上海中心进入第三批逐栋生产。保留地图锚点，独立重建近、中、远三个模型。当前等级为 ENGINE_VERIFIED，照片级 A 级尚未通过。

## 设计资料与地理控制

- Gensler 原文纸面第 2 页图 2、3 的九分区与带凹折的平面，以及第 3 页图 4 的外轮廓收分进入控制依据。文中约 120° 旋转。第 11、15 页提供典型 144 片外幕墙分格及标准单元。第 6、7 页给出双层墙、径向支杆与环形结构原理。论文是设计阶段资料。原始曲线参数与历次变化均无竣工 CAD 可核对。[Gensler 幕墙设计 PDF](https://www.gensler.com/uploads/document/242/file/Shanghai_Tower_Facade_Design_Process_11_10_2011.pdf)
- 实际查看了黄昏、白天塔冠、幕墙近景与竣工裙楼航拍。援引图片中的银色横缝、较暗的机械层、琥珀色西翼、绿化露台、透明低层及南侧连续雨棚。入口门位、塔冠内部和西翼顶棚均为重新绘制的估计。照片仅作参考。[Gensler 项目及照片](https://www.gensler.com/projects/shanghai-tower) · [裙楼航拍](https://static2.gensler.com/uploads/image/95597/project-shanghai-tower-01-2000x_1734564801.jpg) · [零售裙楼项目](https://www.gensler.com/projects/shanghai-tower-retail-podium)
- 结构顾问确认 632 米及 120° 的总体控制。教育用途的 GitHub 参数构件模型不属于竣工资料。CTBUH 的下载链接返回 HTTP 404，未将索引摘要当成图纸。[Thornton Tomasetti 建成项目](https://www.thorntontomasetti.com/project/shanghai-tower) · [GitHub 对照项目](https://github.com/Yuriloll/shanghai-tower-anatomy-studio) · [CTBUH 索引链接](https://global.ctbuh.org/resources/papers/download/1006-the-parametric-design-of-shanghai-towers-form-and-facade.pdf)
- 以现有地图 WGS84 米制转换提取 OpenStreetMap 的主轮廓、八个挂牌截面、三处塔冠折面及两处裙楼轮廓。塔基平面约 102.7 × 95.7 米，带凹折。叠合拟合用于收分与西侧冠缘高度变化，大部分截面参数及配准并无独立测量验证。西翼替换对象为 967281057。保留其他现场独立构筑物。[基座 OSM](https://www.openstreetmap.org/way/165792123) · [西裙楼 OSM](https://www.openstreetmap.org/way/967281057) · [截面与轮廓控制](controls.json) · [控制示意图](calibration.svg)

## 生产、绑定与验收

- 使用官方 Blender 自带 glTF 导出器和本地 Blender MCP，两次执行同一工作流。第一版四向模型检查发现外幕墙色块使大面积面法线分离、峰顶轮廓尖跳及绿化露台被覆盖。第二次导出使玻璃外皮连续，将区域材质差异收回至机械带，平缓峰顶并移开西翼露台罩。[Blender 工具](../../../tools/build_v10_shanghai_tower.py)
- 幕墙外皮保留凹折、分区拼缝与 144 单元几何；地面玻璃透出独立圆形内壁。高层内墙保留近景几何，但高层的手机玻璃用 PBR 不透明近似。顶冠实现凹入设备层与斜檐，西裙楼实现独立露台及曲面饰面。裙楼室内及真实商业标识尚未还原。
- 三个 LOD 通过 Godot 实际加载检查，70、160、251 米各自唯一显示；替换旧裙楼涉及两种模式的 0_0 地块与天际线。原有地面碰撞留在 OSM 轮廓内；新增玻璃壳体碰撞接近模型轮廓。[导出完整性](export_verification.json) · [引擎验收](../../../docs/v10/shanghai-tower-engine.txt) · [桌面实际运行画面](../../../docs/v10/shanghai-tower-runtime.jpg)
- 缺少独立的竣工 BIM、精准地面摄影机位与幕墙逐位校核；场景灯光及 B 皮在高处视角的层次仍待调试。尚无 Android 真机视觉或设备帧率结果。

```bash
python3 tools/v10_shanghai_tower_controls.py
bash tools/run_v92_mcp.sh /path/to/isolated-work /path/to/asset-output v10-shanghai
godot --headless --script res://tests/render_v10_shanghai_tower.gd -- /tmp/shanghai-tower-evidence
```
