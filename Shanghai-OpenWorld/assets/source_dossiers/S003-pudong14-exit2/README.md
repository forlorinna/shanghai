# S003 浦东南路站 14 号线 2 号口

选定浦东大道即墨路一侧的 2 号口，沿用已验证的本地投影锚点与地下游戏近似。照片 EXIF 为取景位置和方位，入口经纬度仍按约 7 米前向距离估算。[站点公开导向图](https://metroman.cc/cities/shanghai/stations/south-pudong-road-line-14/guide) · [2025 年入口照片及相机记录](https://commons.wikimedia.org/wiki/File:Exit_2_of_South_Pudong_Road_Station_in_Shanghai_2025.jpg)

对照 2023、2025 两张公开照片重做灰色分缝板、水平檐口、梯口银色收边、三段式黑色导视底板、侧墙标记、围栏和明暗梯口。观者左侧高金属围栏、右侧矮墙围栏和红色入口标记分别建模。资料未提供测绘级尺寸，正立面宽、高与门洞比例按照片推断。照片仅用于造型参考，没有投射到模型表面。[2023 年入口照片](https://commons.wikimedia.org/wiki/File:Exit_2_of_South_Pudong_Road_Station_in_Shanghai.jpg) · [近似控制尺寸及数据依据](controls.json)

入口近、远景都有独立 GLB，近景保存为可编辑 Blender 母版。原浅色门框和入口尽头的直立封面由明确开放的门洞、向下展露的坡面、线形灯、下行扶手和宽于角色碰撞体的可通行中间流线取代。平台、局部设施及较深地下通道仍含游戏近似，实际扶梯带运行、无障碍电梯、入口侧背面测绘与玩家实机验收仍未完成。

```sh
blender --background --python tools/build_v10_pudong14_exit2.py -- <模型输出目录>
godot --headless --fixed-fps 60 --script res://tests/metro_hard_reset.gd -- return-approach pudong14
SHANGHAI_EVIDENCE_DIR=<绝对存在的图像目录> godot --rendering-method gl_compatibility --resolution 1920x1080 --script res://tests/pudong14_exit2_views.gd
```

[独立母版](../../models/source_blend/metro/pudong14_exit2.blend) · [近景模型](../../models/metro/pudong14_exit2_near.glb) · [远景模型](../../models/metro/pudong14_exit2_far.glb) · [实拍来源及校验](sources.csv) · [实际运行截图及局限](../../../docs/v10/pudong14-exit2/README.md)
