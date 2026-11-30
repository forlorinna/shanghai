# A001 金茂大厦

先查阅 SOM 公布的剖面、楼层平面与实拍，再建立独立的米制控制数据。剖面稿显示较长的平直塔身和集中的冠部退台。V9.2 的指数收分会让塔身太早变窄，V10 按连续主体、冠部短退台、分段尖塔重作。剖面与实拍均为参考，未在项目里再分发。

[来源表](sources.csv) · [测量和临摹控制](measurements.json) · [原创校准图](section-calibration.svg)

模型母版位于 `assets/models/source_blend/jinmao.blend`，近远景分别为 `assets/models/landmarks/jinmao_near.glb`、`jinmao_far.glb`。仍沿用已登记的 OSM 主体锚点。复现命令为 `bash tools/run_v92_mcp.sh <隔离运行目录> <输出目录> v10-jinmao`。Bpy 代码为 `tools/build_v10_jinmao.py`。

已验证基础高度、八个方向模型渲染和 Godot 实际调用。公开图纸未提供可核实的多向外轮廓实测、入口和屋面尺寸。幕墙断面、入口、裙楼与背侧细节待继续核对。A级不通过。

基线续作增加四个 OSM 附属轮廓，采用各轮廓存有的 8–10 米估计高度。西侧裙房当时保留原地图资产，以下记录后续替换及控制。[底层控制数据](lower-site-controls.json) · [运行记录](../../../docs/V10_CONTINUATION.md)

## 西侧裙楼与入口重建

已打开 SOM 的日间侧面、夜间轴向、低层幕墙特写和裙房内景，以及 AS+GG 的裙房玻璃中庭照片。四处入口雨棚使用地图记录的轮廓和圆顶特征，自行重建为曲面及实体肋条。南口从台面向内依次为开放通行区、石材柱、曲面格栅和设有圆形金属框的入口门。南向判定来自照片中邻接裙楼的位置及已归档平面，未取得拍摄方位原始数据。其余雨棚采用同一组有参照的构造逻辑。入口内侧的商场空间暂未复刻。署名、图像哈希和授权限制已登记，实拍参考图不随仓库分发。[来源表](sources.csv) · [SOM 入口侧视](https://www.som.com/wp-content/uploads/2021/07/jinmao_1400x800_nickmerrick_hedrichblessing_02.jpg) · [SOM 入口正视](https://www.som.com/wp-content/uploads/2021/07/jinmao_700x800_nickmerrick_hedrichblessing_09.jpg) · [AS+GG 项目档案](https://www.smithgill.com/work/jin_mao_tower/)

西裙楼采用 OSM way 167061959 的平面轮廓，平面外接范围约 49.02 × 145.61 米。GLB 使用独立实体窗框、层间金属遮阳、石材基座和拱顶采光带。在 Reality 与 Performance 地图的近景及天际线分别移除旧裙楼的可见面，保留轻量碰撞。五条外部层带及屋顶高程属于估算，SOM 说明裙房综合体共六层。该数字不足以建立西翼竣工标高。[原创平立剖控制图](podium-calibration.svg) · [数字控制数据](lower-site-controls.json) · [OSM 西裙房平面](https://www.openstreetmap.org/way/167061959)

Blender MCP 更新后的近景、远景 GLB 分别为 73,281 和 11,527 个三角面。导出的几何顶点标高均为 420.500 米。可靠的主要横向竣工尺寸、同机位实拍配准和轮廓 IoU 缺失。A级尚未验收。

Godot 桌面 Compatibility 以相同位置、朝向、焦距和环境拍摄了新版与 ce4218e 的南侧入口。另用 Godot 碰撞查询验证雨棚正下方开放通行，以及从下方到拱顶的飞行碰撞。两个地图档位的分块和天际线都通过旧裙楼可见资源检查。照片配准、现场尺寸实测、连续飞行录像及 Android 性能仍待验证。[Godot 同机位图](../../../docs/v10/jinmao-podium-portal-runtime-comparison.jpg) · [运行审计](../../../docs/v10/jinmao-podium-validation.txt)

独立输入回归从南侧前庭步行约 18.5 米至入口，最大单世界物理步位移约 0.080 米。另拍摄了西裙楼旧新同机位。[西裙楼对比](../../../docs/v10/jinmao-west-podium-runtime-comparison.jpg) · [南入口夜景](../../../docs/v10/jinmao-portal-night-runtime.jpg)

本次导出 GLB 重新在 Blender Cycles 生成八个方位、屋顶俯视及入口检查图。[Blender 离线模型检查](../../../docs/v10/jinmao-podium-blender-review.jpg)

本次还保留完整的 4.72 秒 Godot 桌面步行输入录像，从南侧前庭沿雨棚轴线走到门前。飞行录像仍待录制。[连续步行录像](../../../docs/v10/jinmao-south-porch-walk.mp4)
