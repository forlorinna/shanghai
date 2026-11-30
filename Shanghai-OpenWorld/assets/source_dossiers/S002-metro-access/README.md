# S002 天潼路与浦东南路 14 号线实体接入

天潼路 3 号口采用 OSM 节点 3114871629，经纬度为 121.4784533°E、31.2457782°N。实拍取景位置在该点北侧约 7 米，下降轴向按 2025 年照片约 162°。游戏原地面西界在入口以东约 147 米。新分块接入原街道，保留现有世界边界和米制原点，新增 17 个 OSM 建筑轮廓和道路、小路。地图路宽与部分建筑高度是模型近似。公开地铁图确认 3 号口附近通往 10 号线站厅。[OSM 节点](https://www.openstreetmap.org/node/3114871629) · [天潼路乘客导向图](https://metroman.cc/cities/shanghai/stations/tiantong-road/guide) · [天潼路 3 号口现场照片](https://commons.wikimedia.org/wiki/File:Exit_3_of_Tiantong_Road_Station_in_Shanghai_2025.jpg)

浦东南路 14 号线采用即墨路附近 2 号口。2023、2025 两次同侧实拍记录的相机点仅相差约 1.4 米。当前 OSM 巡检未找到编号对应的出口节点。按 2025 年相机记录和约 7 米估计取景距离反推入口 121.509158°E、31.240602°N，朝向 158°。绝对位置和朝向属于估算。游戏保留 2 号线独立站厅及街口。[浦东南路 14 号线乘客导向图](https://metroman.cc/cities/shanghai/stations/south-pudong-road-line-14/guide) · [浦东南路 2 号口 2023 照片](https://commons.wikimedia.org/wiki/File:Exit_2_of_South_Pudong_Road_Station_in_Shanghai.jpg) · [2025 照片](https://commons.wikimedia.org/wiki/File:Exit_2_of_South_Pudong_Road_Station_in_Shanghai_2025.jpg)

两处站厅使用独立 GLB。天潼路采用浅石材、玻璃天篷及黑色条形吊顶。浦东南路 14 号线按公开照片增加长条灯带、金属墙板、棕色框牌和屏蔽门一侧的连续视线。开放站厅门洞由 Blender 母版导出，进出由同一实体坡面、平层转角及通道完成。在两条街面和站厅的连续步行测试中，玩家由移动输入跨过碰撞体。地下深度、通道长度、内部轴向与坡度均属可玩性模拟。双向独立站台、真实车队全部车型和其他现实出入口未验收。[天潼路 10 号线站台](https://commons.wikimedia.org/wiki/File:The_Line_10_Platform_of_Tiantong_Road_Station_in_Shanghai_2025.jpg) · [天潼路 10 号线站厅](https://commons.wikimedia.org/wiki/File:The_Line_10_Concourse_of_Tiantong_Road_Station_in_Shanghai_2025.jpg) · [浦东南路 14 号线站台](https://commons.wikimedia.org/wiki/File:The_Line_14_Platform_of_South_Pudong_Road_Station_in_Shanghai_2025.jpg)

OSM 原始下载的 SHA-256 为 `dff744bd217b22dae029d5f45b3c830946e7978e5ae2dabed521b49f6ef34cdd`。压缩原始地理数据归档于 `maps/source/tiantong.osm.gz`，适用 ODbL 1.0。摄影来源为 Kmchang28，按参考文件页所列 CC BY-SA 4.0 使用。摄影作为模型参考。[天潼路片区公开 OSM 下载范围](https://api.openstreetmap.org/api/0.6/map?bbox=121.475,31.241,121.4805,31.248) · [OSM 许可说明](https://www.openstreetmap.org/copyright) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)

## 复现

```sh
PYTHONPATH=tools/local PYTHONDONTWRITEBYTECODE=1 python3 tools/build_tiantong_street.py
PYTHONPATH=tools/local PYTHONDONTWRITEBYTECODE=1 python3 tools/build_v9_geography.py
godot --rendering-method gl_compatibility --script res://tools/bake_map.gd -- --tile=-8_-5
blender --background --python tools/build_metro_hard_reset.py -- <isolated-output>
godot --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- return-approach tiantong street-recording street-seam
godot --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- return-approach pudong14 street-recording
```

## 游戏证据

对照图每排左侧是 Kmchang28 现场照片，右侧是 Godot 4.7.2 Compatibility 软件绘制。从上到下为天潼路街口、天潼路站台、浦东南路 14 号线街口及站台。对照图中的参考照片经缩放，沿用 CC BY-SA 4.0。仅以相近取景作定性评估。地板光泽、屏蔽门饰面、字体、路面细节和街口尺度仍与实物有可见差异，目标画质未通过。测试实际走通两条新通道，天潼路还从原世界跨过分块接缝。不剪辑的整段录像仍待交付。[照片与游戏对照](../../../docs/v10/metro-street-and-platform-review.jpg) · [Godot 日志](../../../docs/v10/metro-access-runtime.txt)
