# B018 外滩 18 号（麦加利银行大楼）

外滩中山东一路 18 号，面黄浦江。公和洋行设计的现楼于 1923 年落成，Kokaistudios 的改造于 2004 年完成。立面辨识依据为实拍、业主公开线描、历史透视图和建筑档案资料。原照、透视图及报告中的照片均留作参考。检索了 GitHub、SketchUp 3D Warehouse、模型售卖页及公开的 CAD/BIM 和建筑考据。找到的 Warehouse 条目未取得适用的再发行授权，公开资料未给出可核对的原施工 CAD 或全套测绘。[Kokaistudios 项目](https://www.kokaistudios.com/portfolio/bund-18.html) · [Building Shanghai](https://www.virtualshanghai.net/Asset/Source/bnBook_ID-1963_No-01.pdf) · [上海城建档案刊文](https://www.thepaper.cn/newsDetail_forward_25836221)

以 OSM 1196704498 前缘两端点和既有米制建筑锚点定位。约 29.96 米面宽来自地理底图，25 米为游戏地图高度控制，尚无实测数据。沿照片识别五处底层开口、两根贯通的爱奥尼柱、三组退入窗、两肩窗山花和阳台、檐下齿饰及退台山花。以独立几何制作柱头涡卷、石基横缝、门板、卷饰、玻璃窗格和入口灯座。近景用面片分段、窗洞退入和实体构造，远景保留关键体块、洞口以及两根柱。外墙夜景材质和两处小型灯罩独立配置。后部和完整屋面缺少可比资料，局部按 OSM 轮廓补全。[控制数据](elevation-controls.json) · [原建立面与平面控制图](elevation-calibration.svg) · [参考资料](sources.csv)

二次执行 Blender MCP，针对第一次截图中的凹廊过蓝、中央饰件前凸和基层过粗三个问题，修正金属色、匾饰位置和花岗岩材质。修改经 Reality -5_-2 分块进入 Godot，包含独立近远景 GLB、可编辑母版及飞行和步行屋面碰撞。性能地图模式沿用原有背景建筑。入口按封闭外观处理。真实照片同位配准、真实横断面、内部大厅、屋顶设备和 Android 运行尚未验证，未达 A 级。[同机位游戏对比](../../../docs/v10/bund18-runtime-comparison.jpg) · [入口与夜间截帧](../../../docs/v10/bund18-entry-night.jpg) · [运行日志](../../../docs/v10/bund18-runtime.txt)

通过 tools/run_v92_mcp.sh 的 v10-bund18 目标构建。将 导出目录/reality 中的两个 GLB 及 source_blend 中的母版放入工程对应位置并重新导入。随后用 res://tools/bake_map.gd 的 --reality --tile=-5_-2 --skyline 参数重烘焙，使用 res://tests/render_v10_bund18.gd 验证。
