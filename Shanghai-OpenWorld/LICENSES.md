## V9.2.3 地铁

地铁网格、换乘通道几何及报站文字为工程原创。Poly Haven 的 Marble Tiles 与 Granite Tile 03（Charlotte Baglioni，CC0-1.0）已用于地下铺装。车站参考照仅用于对照，参考页标注作者及 CC BY-SA 4.0，APK 未嵌入照片。离线报站用 GPL-3.0-or-later eSpeak NG 构建工具生成，包内仅分发输出音频。 [Poly Haven](https://polyhaven.com/license) · [eSpeak NG](https://github.com/espeak-ng/espeak-ng) · [摄影参考](docs/METRO_HARD_RESET.md)

## Reality V2.0 新增资产

Poly Haven 的 Jacaranda Tree（Rob Tuytel、Rico Cilliers）、Bark Platanus（Dimitrios Savva）、White Sandstone Blocks 02（Rob Tuytel）、Concrete Tiles 02（Charlotte Baglioni）为 CC0-1.0。树木做了减面与树皮替换，三组扫描保留独立 Albedo、OpenGL Normal、ARM。建筑模型为本项目依据公开资料及 OSM 构建的近似建筑，轮廓数据保留 ODbL 署名。文件、修改、用途及哈希见 [ASSET_MANIFEST.csv](ASSET_MANIFEST.csv)。[Poly Haven CC0](https://polyhaven.com/license)

## V0.8 新资产

Cloud Layers、Shanghai Bund（Greg Zaal），marble_tiles 和 grass_ground（Charlotte Baglioni），aerial_mud_1（Rob Tuytel）采用 CC0-1.0。聚合库元数据与下载文件经上游提供的摘要检查。Blender 几何、窗光图集和新代码为本项目原创。第三方建筑照片和历史资料用于参考，项目资源没有嵌入参考照片。新增项目路径与实际用途见 [ASSET_MANIFEST.csv](ASSET_MANIFEST.csv)。[Poly Haven CC0](https://polyhaven.com/license)

# 数据与素材来源

| 使用内容 | 来源和许可 |
| --- | --- |
| 上海地理快照和由它处理出的可重用地图数据 | © OpenStreetMap contributors，Open Database License 1.0。源快照在 maps/source/shanghai.osm，生成的可重用地图在 maps/city.json 与 maps/source/chunks/，保留数据许可和署名。菜单、地图和关于页显示署名。[OSM 版权](https://www.openstreetmap.org/copyright) |
| 简体中文字体 | Noto Sans CJK SC Regular，SIL Open Font License 1.1。使用系统字体集合中的简中字体生成字形子集，上游版权和完整许可随附于 assets/textures/Noto-LICENSE.txt。[Noto CJK](https://github.com/notofonts/noto-cjk) |
| Godot 4.7.2 | Godot Engine MIT 源代码许可，采用官方引擎构建和导出模板。[Godot 许可](https://godotengine.org/license/) · [官方构建](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) |
| 地图工具 | Shapely 2.1.2，BSD-3-Clause，通过 Shapely 使用 GEOS；Pillow 用于离线图像生成。二者为构建期依赖。[Shapely](https://github.com/shapely/shapely) · [Pillow](https://github.com/python-pillow/Pillow) |
| Android 工具 | Google Android SDK Build Tools 36.0.0、Platform 36、platform-tools 官方分发，仅用于本地构建及检查。[Android SDK](https://developer.android.com/tools/releases/build-tools) |
| Java | Eclipse Temurin JDK 17.0.17+10，官方 OpenJDK 发行版，仅用于本地打包。[Eclipse Temurin](https://adoptium.net/) |

地图通过 OpenStreetMap API 0.6 的 /map 接口下载，边界为 121.480,31.225,121.515,31.247。采集日期为 2026-11-24。快照 SHA256 为 e33d40c56e526bda7febdc4155fc2588cd49751ee62e2ae1331598f4e2680232。

角色、车辆、地标网格、界面、图标、启动画面、材质与合成音频由此工程生成。游戏未引入 GTA 代码、美术、音乐或其它 GTA 专有素材。地图、音画资源随游戏打包，原始地图和字体许可证随源码包交付。

## V0.2 纹理和建模参考

以下实际使用的 ambientCG 纹理采用 CC0 1.0。工程仅从发行 ZIP 提取图像，未载入其中的 Blender、USD 或 Godot 材质文件。各表面原图经缩放和通道打包，布料提高了基底亮度以供服装配色。相关脚本为 tools/prepare_pbr.py。[ambientCG 许可](https://docs.ambientcg.com/license/)

| 材质用途 | 上游资产 |
| --- | --- |
| 沥青、混凝土和人行铺砖 | [Asphalt012](https://ambientcg.com/view?id=Asphalt012)、[Concrete034](https://ambientcg.com/view?id=Concrete034)、[PavingStones036](https://ambientcg.com/view?id=PavingStones036) |
| 金属、木材、草地和布料 | [Metal032](https://ambientcg.com/view?id=Metal032)、[Wood051](https://ambientcg.com/view?id=Wood051)、[Grass001](https://ambientcg.com/view?id=Grass001)、[Fabric030](https://ambientcg.com/view?id=Fabric030) |
| 1K HDR 辐射环境 | [Poly Haven Industrial Sunset 02](https://polyhaven.com/a/industrial_sunset_02)，CC0 1.0。[Poly Haven 资产许可](https://polyhaven.com/license) |

V0.2 的 Blender 地标、车辆车身、角色几何、叶片图集和 Shader 源码为项目原创。公开建筑资料用于核对比例和辨识特征，资料中的图片未打包。[上海市政府东方明珠资料](https://english.shanghai.gov.cn/en-ScenicSpots/20231205/19a5f5184eca45728fd57a4d4c8efc61.html) · [Gensler 上海中心大厦立面资料](https://www.gensler.com/uploads/document/242/file/Shanghai_Tower_Facade_Design_Process_11_10_2011.pdf)

金茂大厦的高度和退台节奏参考设计团队的项目资料。[SOM Jinmao Tower](https://www.som.com/projects/jin-mao-tower/)

## V0.4 写实资产

V0.4 角色、车辆及一部分街景采用独立授权资产。各资源作者、上游链接、修改内容和许可证随 APK 的 [V04-ASSET-CREDITS.txt](assets/licenses/V04-ASSET-CREDITS.txt) 发布。完整签名私钥不属于源码交付物。

| 内容 | 来源 |
| --- | --- |
| 跑车 | 𝙎𝙍𝙏 𝙋𝙚𝙧𝙛𝙤𝙢𝙖𝙣𝙘𝙚™，CC BY 4.0，经授权标注的镜像取得 GLB，源文件 SHA256 与镜像记录一致。[作品](https://sketchfab.com/3d-models/bmw-m4-competition-m-package-5c0a2dafb1ad408d9fc9eeef9aee531b) · [镜像署名和哈希](https://github.com/lukaizj/car-mod-saas/blob/main/public/models/ATTRIBUTION.md) |
| 轿车、出租车 | RBLXSupercars，存档发布者 brandonleong28，CC BY 4.0，采用原 GLB 内嵌的许可及镜像署名。出租车使用相同车身与换色及顶灯。[源文件说明](https://github.com/aditano/tesla-studio/blob/main/public/models/highland/CREDITS.md) |
| SUV | BloxBloger，CC BY-NC 4.0。保留此限制，适用于本项目的个人非商业用途。[模型](https://sketchfab.com/3d-models/2025-tesla-model-y-619601e7800d418da5922c4fa7833f74) · [镜像署名](https://github.com/aditano/tesla-studio/blob/main/public/models/juniper/CREDITS.md) |
| 公交车 | tevy，CC0 1.0。解压网格并转换贴图后接入。[模型与许可](https://tevy.dev/models/city-bus) |
| 主角和示范区行人 | MakeHuman CC0 骨骼、人体、服装及贴图。Ara 3D Gen 导出器附带关键帧动画。[MakeHuman 素材授权](https://github.com/TuriaArt/3d-gen-TU/blob/main/scripts/ASSETS_LICENSE.txt) · [导出器许可](assets/licenses/ARA-3D-GEN-MIT.txt) |
| 道路、铺砖、树、路灯、长椅、花槽 | Poly Haven CC0 1.0 资源，具体名称见随包署名。[Poly Haven 许可](https://polyhaven.com/license) |
| 陆家嘴环桥 | OpenStreetMap 闭合中心线及五个出入口线位。钢结构截面、栏杆、铺装及台阶是按公开参考制作的项目近似模型。[OSM 环桥](https://www.openstreetmap.org/way/48876367) · [森大厦公开参考](https://www.mori.co.jp/_mori_assets/files/assets/3f2dbd9a710d4daaaa8451a27e512959/c1dd9429a89e4972a1471e26f019dfec/131029.pdf) |


## V0.7 扫描材质和屋顶设备

V0.7 的扫描材质和矩形风管来源于 Poly Haven，遵循 CC0 1.0。正式应用、作者、源站链接、已导入文件和 LOD 见 [ASSET_MANIFEST.csv](ASSET_MANIFEST.csv)。落地执行结果包含真实摄影扫描的三通道 PBR 贴图及经组合、简化的风管模型。

幕墙、立面和屋顶新增几何、角色飞行骨骼动作与风压音频由本项目生成。地图本体继续使用原 OSM 快照与 ODbL 许可，未映射范围的雾化地面只用于视觉过渡。[Poly Haven 许可](https://polyhaven.com/license)

## Reality V3.0 新增资源

- Rob Tuytel 的 Poly Haven Snow 02，CC0。在道路和屋面使用独立的漫反射、ARM 和 OpenGL 法线 1K 文件。文件下载校验见 docs/v3-snow-downloads.json。[Snow 02](https://polyhaven.com/a/snow_02) · [Poly Haven 许可](https://polyhaven.com/license)
- 和平饭店北楼、震旦国际大楼和楼体屏幕动画为本工程制作，参考照片用于几何与色彩研究。参考照片清单见 REFERENCE_SOURCES.md，模型、近远景与观测状态见两岸建筑登记表。

## Reality V4.0 增量

Jan Burghardt 的 Pavement 05、Dimitrios Savva 的 Granite Wall、Kirill Sannikov 的 Painted Wooden Bench 采用 CC0 1.0。GLB 长椅由上游 glTF 和原始贴图封装，未需要执行第三方脚本。历史建筑照片仅供观察。街道 OSM 数据按 ODbL 1.0 继续提供。[Poly Haven 许可](https://polyhaven.com/license) · [下载和哈希记录](DATASET_DISCOVERY_REPORT.md#v40-复核与实际采购)

## 魔都天际线 V5.0

Stone Brick Wall 001 的摄影为 Dimitrios Savva，处理为 Rico Cilliers，按 CC0 1.0 使用。模型为本项目依据公开建筑资料创作，实际照片没有随 APK 分发。[材质来源](https://polyhaven.com/a/stone_brick_wall_001) · [许可](https://polyhaven.com/license)

## Reality Engine V7

本批 Poly Haven 的 8 套 PBR、5 张 HDRI 与 3 个 GLB 数据依赖来自 CC0 1.0 开放源。原始声明、作者、下载 URL、MD5 和 SHA-256 保存于 docs/v7-asset-downloads.json。四栋建筑参考重建用原 OSM 快照定位，适用原地图 ODbL 署名。参考照片仅用于建筑研究。[Poly Haven 许可](https://polyhaven.com/license)

## V9.2 集成资产

金茂、环球金融中心、上海中心、外滩 1 号及 2 号为本项目原创参考网格，提供 Blender 母版与近远 GLB。设计资料和实拍仅用于参考，未打入游戏。地图控制点基于既有 OSM ODbL 快照，建筑材质复用已记录的兼容许可扫描纹理。详见 [来源及导出哈希](ASSET_MANIFEST.csv) 和 [实际集成记录](docs/V92_INTEGRATED.md)。


### V10 IONIQ 5

2022 Hyundai IONIQ 5 模型来自 OpenX Assets 固定提交 `1a63f13b5cfee3e01207a84b13b40fc172d92a95`，上游元数据署名 Dogan Ulus 和 andikapratamaw。模型同时适用 MPL-2.0 和 CC BY 4.0。随工程保留未改动的 Blender 源文件。项目新增的 GLB 转换和运行脚本调整坐标、车轴和交互绑定。[署名、源文件与修改记录](assets/source_dossiers/C001-ioniq5/README.md) · [MPL-2.0 正文](https://www.mozilla.org/MPL/2.0/) · [CC BY 4.0 正文](https://creativecommons.org/licenses/by/4.0/)

### V10 Model 3 母版与游戏资产

OpenX Tesla Model 3 2017 母版，作者 Dogan Ulus，原作者 wintrez，适用 MPL-2.0 与 CC BY 4.0。经蓝图校准后的近景和交通 LOD 已接入车辆系统，完整母版与检查记录随工程提供。[上游授权文件](https://github.com/vevalabs/openx-assets/blob/1a63f13b5cfee3e01207a84b13b40fc172d92a95/src/vehicles/tesla_model3_2017/tesla_model3_2017.xoma) · [MPL-2.0](https://www.mozilla.org/MPL/2.0/) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)

### V10 HARD LOCK 原创模型

黄浦公园纪念塔、浦东南路站 2 号口及 L494 的 Blender 母版、导出模型和来源索引见 [资产清册](asset_registry.json)。各档案记录照片和设计资料的用途。OSM 定位继续采用 ODbL 1.0。
