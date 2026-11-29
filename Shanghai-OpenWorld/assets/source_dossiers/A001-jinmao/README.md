# A001 金茂大厦

先查阅 SOM 公布的剖面、楼层平面与实拍，再建立独立的米制控制数据。剖面稿显示较长的平直塔身和集中的冠部退台。V9.2 的指数收分会让塔身太早变窄，V10 按连续主体、冠部短退台、分段尖塔重作。剖面与实拍均为参考，未在项目里再分发。

[来源表](sources.csv) · [测量和临摹控制](measurements.json) · [原创校准图](section-calibration.svg)

模型母版位于 `assets/models/source_blend/jinmao.blend`，近远景分别为 `assets/models/landmarks/jinmao_near.glb`、`jinmao_far.glb`。仍沿用已登记的 OSM 主体锚点。复现命令为 `bash tools/run_v92_mcp.sh <隔离运行目录> <输出目录> v10-jinmao`。Bpy 代码为 `tools/build_v10_jinmao.py`。

已验证基础高度、八个方向模型渲染和 Godot 实际调用。公开图纸未提供可核实的多向外轮廓实测、入口和屋面尺寸。幕墙断面、入口、裙楼与背侧细节待继续核对。A级不通过。

续作增加四个 OSM 附属轮廓，采用各轮廓存有的 8–10 米高度。幕墙构件和饰面是推算。西侧裙房只登记目前可核实的轮廓，游戏暂保留原地图资产。[底层控制数据](lower-site-controls.json) · [运行记录](../../../docs/V10_CONTINUATION.md)
