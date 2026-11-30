# A002 上海环球金融中心

## 几何依据

运营方 2008 年竣工发布资料记录建筑总高 492 米、地上 101 层、100 层观景层 474 米与约 55 米长的观景步道。新闻稿曾将 487 米另列为当时的屋面高度判定。2005 年版观景层的 472 米数值属于工程阶段，当前采用 2008 年资料。58 米方底采用《摩天楼博物馆》建筑档案及发布方展图。发布方英文新闻稿中的 “58 meters in radius” 与正方形底部信息冲突，模型取明确的方底边长。

KPF 正式成品照片与图示显示相对两侧弧切、深度随高度变化、穿透倒梯形开口与有厚度的天桥。钢材供应方案例附有一页完整立面剖面、三种楼层平面、三种观景层平面及幕墙节点图。本项目在窄向剖面取 14 个高度样点，对称设置，使用单调插值；宽向维持 58 米正方形的对角线、矩形切削逐渐形成六边形。倒梯形边界、过洞厚度、坡率均由以上图纸像素校准，测量置信度见控制表。朝向由地图屋脊长轴取得，经游戏座标复核正负方向。顶部翼缘、屋顶设施及铺装细节仍为重建估算。[控制点与证据](section-controls.json) · [自绘校准图](calibration.svg)

## 资源与验证

通过 Blender MCP 实际调用放样与精确布尔，生成可编辑母版和近、中、远三档 GLB。GLB 运行材质分别连接石材、玻璃与金属纹理。裙楼根据 OSM 165591946 多边形重建台阶、石材分段、幕墙和顶棚。公开剖面与实照支持裙楼总体层次，入口立面及檐篷细节待独立核对。原区块同 ID 的两种画质视觉几何已从近景和天际线移除，22 米地图裙楼碰撞继续保留。

Blender 重新导入三档，回测记录 39,135、3,261、717 三角面和双向 48 条射线；Godot 实际切换并着色三档，使用真实运行碰撞壳对开口、两侧和低层执行 16 条射线。未取得带可配准相机的同机位照片，暂不报告轮廓重合度或横向实测误差。地面摄影、日夜临场感及手机性能仍待验收。[Blender 验证](../../../docs/v10/swfc-geometry-verification.json) · [Godot 测试](../../../docs/v10/swfc-engine-checks.txt)

- [KPF 建筑师项目资料和竣工实拍](https://www.kpf.com/project/shanghai-world-financial-center)
- [运营方 2008 年竣工资料](https://www.swfc-shanghai.com/up_pdf/1321340644_23490.pdf)
- [摩天楼博物馆展项及示意渲染](https://old.skyscraper.org/EXHIBITIONS/SUPERTALL/wfc.php)
- [ArcelorMittal 建筑剖面](https://constructalia.arcelormittal.com/files/6_elevation_sections--81c85413e06420cb94940f084fe766b5.pdf) · [平面](https://constructalia.arcelormittal.com/files/6_typical%20plan--eabbc9342a749bb0bf07918402611849.pdf) · [观景层](https://constructalia.arcelormittal.com/files/6_tower%20plan--81136c3333c479e8b6ae286f98f3f6fb.pdf) · [幕墙节点](https://constructalia.arcelormittal.com/files/6_detail--4ffbb5e47af1e24afda230220d8aa5a3.pdf)
- [结构工程师 LERA](https://www.lera.com/shanghai-world-financial-center) · [OSM 塔体](https://www.openstreetmap.org/way/10691100) · [OSM 屋脊](https://www.openstreetmap.org/way/279942892) · [OSM 裙楼](https://www.openstreetmap.org/way/165591946)

[来源、文档页码与参考文件校验值](sources.json) 随母版保留。原始剖面、节点及 KPF 照片只作参考。CTBUH 专文直下载返回 404，期刊预览返回 503，改用供应方可读取的原图。审阅的 SketchUp 候选模型为 521 面，授权和细节未满足本轮采用要求。[CAD 候选页](https://3dwarehouse.sketchup.com/model/4096102d-96d0-4097-8838-b23c58114d4c/Shanghai-World-Financial-Center)

[Godot 桌面 Compatibility 实际冠部两面与屋面截图](../../../docs/v10/swfc-crown-runtime.jpg)。本机为 llvmpipe 软件绘制，截图不能用于手机帧率验收。

[Godot 桌面城际、裙楼、黄昏与夜间对照](../../../docs/v10/swfc-city-runtime.jpg) · [实际相机参数](../../../docs/v10/swfc-cameras.json)。附近街景原资产仍有灰白块状体，裙楼近景还有单调幕墙段。照片级对照、专用夜景灯光和入口结构均待后续校验。

[实际 Godot 同机位旧新对照](../../../docs/v10/swfc-godot-before-after.jpg) · [两帧的摄影参数](../../../docs/v10/swfc-comparison-camera.json)。在同一场景内替换成 `ce4218e` 的 SWFC GLB 和旧朝向，其他资产沿用当前开发构建。场景保持相同世界坐标、朝向目标、FOV、光照时间和渲染方式；对照仅针对单栋新旧模型。
