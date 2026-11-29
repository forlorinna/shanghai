# V10 图纸返工续作

本记录接续 `b063aa3`。[V10 正文及全部附录](Shanghai_V10.txt) · [上一轮验收与参考资料](V10_REWORK.md)

## A001 金茂大厦

将已核对的四个 OpenStreetMap 基座轮廓加入 Blender 母版，按记录提供的 8–10 米高程制作近景围护、分缝、框架及远景轮廓。保留平面坐标与控制数据。设计方资料写明裙房共六层，OSM 将西翼附近单独轮廓记为五层，西翼本轮暂保留原地图模型。四个基座的檐口、材质和构件细节属于推算。重新导入导出后的两个 GLB，测得顶标高均为 420.5 米，分别有 21,524 和 4,524 个三角面。检查了八个方向的 Blender 模型以及三个 Godot 游戏机位。真实入口、裙房全体、幕墙断面、周边关系和同机位实拍对照仍待核实，A级未通过。[SOM 项目资料](https://www.som.com/projects/jin-mao-tower/) · [地理控制](../assets/source_dossiers/A001-jinmao/lower-site-controls.json) · [Blender 八向](v10/jinmao-lower-site-blender.jpg) · [Godot 游戏画面](v10/jinmao-lower-site-runtime.jpg)

## 地铁地面步行

陆家嘴 3 号口、陆家嘴 14 号线 7 号口、南京东路 2 号口、豫园 4 号口和浦东南路 2 号线 4 号口使用可步行的地面入口、下行段、连接通道及站厅门洞。删除普通地面交互的旧地铁传送入口。Godot 对五处执行触发、步行进站、沿通道来回和地面重接测试。入口编号与地图坐标来源单独保留。2 号线至南京东路、陆家嘴换乘 14 号线至豫园，以及南京东路换乘 10 号线至豫园均完成实体列车全程乘坐和对端出站回归。站内路径、地下深度、坡度和开场列车时序包含模拟近似。南京东路与陆家嘴 14 号线 7 号口的通道低于运行轨道，在接入站厅前抬升，以保留通行净空。天潼路和浦东南路 14 号线独立街口仍缺完整地面连接。双向独立实体站台、地面实体扶梯和电梯、完整连续录像及真机体验仍待验收。[陆家嘴站内图](https://metroman.cc/cities/shanghai/stations/lujiazui/guide) · [南京东路站内图](https://metroman.cc/cities/shanghai/stations/east-nanjing-road/guide) · [豫园站内图](https://metroman.cc/cities/shanghai/stations/yuyuan-garden/guide) · [陆家嘴 7 号口地图节点](https://www.openstreetmap.org/node/13463724558)

[Godot 测试输出摘录](v10/continuation-run-checks.txt)

## C001 Hyundai IONIQ 5

Blender 4.3.2 保留。官方 Blender 5.0.1 `bpy` 已独立安装在 CPython 3.11 环境，实际打开、检查、导出 OpenX 的 Blender 5 母版。Blender 5 的 MCP 插件注册与场景处理接口测试通过。Blender 4.3.2 的 MCP 套接字实际用于重建金茂和修改地铁 GLB 输出。Blender 5 桌面安装包的官方下载端点返回 HTTP 403，桌面版 MCP 尚未测试。

车辆 GLB 含独立车身、左前门、转向轮组、内饰方向盘和车灯。可在沙盒车库选择测试车型，走通常的上车、驾驶和下车流程。既有存档车辆索引保持原顺序。正式车型验收仍为 0/12，C001 接受下一轮模型、交互与性能复验。[Blender 官方 Python 包](https://pypi.org/project/bpy/5.0.1/) · [Godot 外观及车内截图](v10/ioniq-godot.jpg) · [许可证、源模型和修改记录](../assets/source_dossiers/C001-ioniq5/README.md)

## 发行与实机门槛

此次保留应用 ID、原签名资料、存档格式与版本号。当前 ADB 没有列出设备，澎湃 OS 的覆盖安装、启动和运行尚未验证。本次没有生成或发布 APK。大容量全部内容需可容纳资源生成、签名和离线校验的工作环境。上海真实 3DGS 可授权重发的覆盖仍为 0 平方公里。后续须取得带可核实上海地理位置、拍摄重叠及离线再发行许可的数据，并在 GPU 环境进行重建和配准。
