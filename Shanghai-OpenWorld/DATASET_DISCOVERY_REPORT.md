# 上海实景数据调查

调查目标为 121.480°E–121.515°E、31.225°N–31.247°N。需同时确认覆盖核心区域、可离线使用、可把派生资产随公开 APK 分发，以及有足够空间定位信息。真实城市摄影测量入包面积为 **0 km²**。

| 候选 | 核查结果与处理 |
| --- | --- |
| UrbanScene3D | 发布页提供上海模拟场景。条款限制传播数据及修改版，研究用途和下载权限不足以支撑公开游戏包。未下载大型模型。[发布页及条款](https://vcc.tech/UrbanScene3D) |
| Dayu D1 / D2 | Figshare API 元数据及 D1 说明已实际获取。D1 是五向倾斜摄影、约 0.2 km²、20 个 OBJ 和 5,170 张 JPEG，ZIP 约 1.17 GB，CC BY 4.0。发布元数据未给出能将其定位到陆家嘴或外滩的坐标或地理范围。未下载 1.17 GB 归档或把任意城市场景当作上海。[D1](https://doi.org/10.6084/m9.figshare.34523802) · [D2](https://doi.org/10.6084/m9.figshare.34522161) |
| Shanghai-3D 开源地图 | 实际下载上游数据来源说明，网站数据是 OSM、Overture 轮廓挤压和估测建筑高度，输出为 3D Tiles。未引入与本工程已有资产重复的 1.6 GB 量级城市场景。[数据来源](https://github.com/BubbleBrainBB/shanghai-3d/blob/main/docs/DATA_SOURCES.md) |
| OpenAerialMap | 目标矩形返回三条区域级记录，名义地采样约 1,000–1,181 米/像素。不能产出建筑纹理、立面或匹配影像。未发现覆盖核心区且足够重叠的高分辨率多视角序列。[实际查询](https://api.openaerialmap.org/meta?bbox=121.48,31.225,121.515,31.247&limit=20) |
| Geospatial Data Integration / S3M | GitHub 仓库目录成功请求。文档记录包含上海在内多个城市的样本，未核实核心场景文件的可下载性、纹理转授权和离线再分发许可。未使用。[项目说明](https://github.com/R0ngk41/Geospatial-Data-Integration) |
| CityJSON 和通用 3D 城市目录 | 有可用格式与非上海样本。尚未找到含核心区经纬坐标和可再分发纹理的明确上海条目。[数据目录](https://www.cityjson.org/datasets/) |
| Sketchfab、Commons、Fab 及 3D Warehouse | 上海中心、环球金融中心及东方明珠有候选。已见有归属许可的上海中心 STL 属打印模型，无照片纹理和地理配准。上游网页候选中也有低模或商业资源，未确认兼顾目标精度、合法离线和直接下载的地标模型。[上海中心 STL](https://commons.wikimedia.org/wiki/File:Shanghai_Tower.stl) · [上海中心 Sketchfab](https://sketchfab.com/3d-models/shanghai-tower-e24fd5a66bbb4faaa7a8e26d3e7478fa) · [东方明珠 Fab](https://www.fab.com/listings/61e24a4a-db26-475b-9357-ef451804fac3) |
| Zenodo、Hugging Face、BlenderKit、CGTrader、开放地理研究索引 | 按上海、陆家嘴、外滩、LiDAR、倾斜摄影、CityJSON 等组合检索，尚未确认适用的可再分发核心区扫描文件。 |
| OpenStreetMap | 现有 ODbL 快照已使用。在原地图上以明确的 OSM 要素编号重建四个建筑资产，保持原道路与碰撞表面。[上海国金中心南塔](https://www.openstreetmap.org/way/164968674) · [北塔](https://www.openstreetmap.org/way/423304682) · [商场](https://www.openstreetmap.org/way/526005642) · [正大广场](https://www.openstreetmap.org/way/40779113) |
| Poly Haven | 已实际下载、核验并应用三组扫描材质和一棵树模型。三组材质各有 1K 游戏版和 2K 源版，依赖与源文件哈希可追溯。[CC0](https://polyhaven.com/license) · [哈希和下载源](docs/reality-asset-downloads.json) |

未运行 COLMAP 重建。保留了只有在输入合法、有坐标配准且有重叠多视角影像时才适用的工具。受限地图服务只作为视觉标准。

## V3.0 定向复核

新增震旦与和平饭店北楼的公开参考照片及建筑资料，分别组织、建模和验证。搜索到的 [陆家嘴打印模型](https://terraprinter.com/maps/lujiazui/) 采用地图楼高与轮廓挤压，纹理、摄影测量精度及可再分发许可不满足本轮需求。未发现可确认覆盖两栋地标且明确允许离线再分发的实景网格。本轮无实测上海核心区摄影测量覆盖。两栋替换采用独立人工参考建模；新下载并用于游戏的是 CC0 雪材质。[参考源](REFERENCE_SOURCES.md) · [校验记录](docs/v3-snow-downloads.json)

## V4.0 复核与实际采购

- S3M 候选仓库包含上海演示动图和资料。核心网格、纹理授权及可离线复发尚未得到验证。另一上海 3D Tiles 项目公开说明是 OSM/Overture 挤出，无真实摄影材质。两岸具备合法离线权限的摄影测量仍为 **0 km²**。[S3M 调研](https://github.com/R0ngk41/Geospatial-Data-Integration) · [Shanghai 3D](https://github.com/BubbleBrainBB/shanghai-3d)
- 环球金融中心与海关的 3D Warehouse 展示条目可以查到，未确认可自由再分发的原始模型与足够精度。采用 KPF 的官方结构和照片制作环球金融中心，采用 Swatch 现场照片与 OSM 177998982 配准制作汇中饭店。[KPF](https://www.kpf.com/project/shanghai-world-financial-center) · [Swatch 现场视角](https://www.swatch-art-peace-hotel.com/building) · [OSM 轮廓](https://www.openstreetmap.org/way/177998982)
- 实际下载、验证并导入 CC0 的 2K Pavement 05、2K Granite Wall，以及 1K 带 PBR 材质的 Painted Wooden Bench。源文件和各依赖与 API 的大小、MD5 比对，再计算 SHA-256。水岸铺装与位置基于 OSM 水线作游戏近似。[官方许可](https://polyhaven.com/license) · [扫描文件校验](docs/v4-surface-downloads.json) · [长椅依赖校验](docs/v4-bench-download.json)

## V5 本批

复核上海 S3M 演示及上海 3D Tiles 研究项目。尚未确认目标街区原模型、可再分发许可、纹理授权与坐标同时满足的实景下载。使用实拍及公开资料独立重建四栋。贴图经官方 API 下载及校验，实际导入 2K Stone Brick Wall 001。[模型候选](https://github.com/R0ngk41/Geospatial-Data-Integration) · [扫描源](https://polyhaven.com/a/stone_brick_wall_001) · [哈希](docs/v5-surface-downloads.json)

## V10 资产攻坚补查

- UrbanScene3D 的站点确实列出 Shanghai，但站点公开条件面向非商业研究和教育，当前未取得适用于公开离线游戏的上海原图、扫描及其再分发授权。继续保留候选，不将研究样件写入游戏包。[项目入口与条款](https://vcc.tech/UrbanScene3D)
- Zenodo 上 3D-GloBFP 提供建筑足迹及高度，CNBH-10 m 提供遥感估算高度。可用于轮廓或高度核对，两者缺少用于复原外滩立面的重叠多视角照片。[3D-GloBFP](https://zenodo.org/records/15487006) · [CNBH-10 m](https://zenodo.org/records/7923866)
- 城市街景融合 S3M 项目列有上海，现有仓库介绍未确认上海实际可下载场景覆盖、离线授权或原始相机影像。历史照片档案用于逐栋校准，地点、年代、权利和同场景覆盖需逐项筛选。[S3M 项目](https://github.com/R0ngk41/Geospatial-Data-Integration) · [Virtual Shanghai](https://www.virtualshanghai.net/)

合法、可核实位置的真实上海训练与发行数据仍未取得，真实覆盖维持 0 km²。上海中心与外滩以经来源校准的独立 Blender 网格继续生产。
