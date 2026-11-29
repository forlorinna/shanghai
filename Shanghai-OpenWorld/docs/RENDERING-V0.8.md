# V0.8 渲染与资产

## Android 与光照

Android 预设使用 Vulkan Mobile，Web 使用 Compatibility，桌面默认 Forward+。安卓导出允许 Vulkan 不可用时回退。Reflection Probe 和岸边低分辨率镜像保留。前者在 Compatibility 和低档关闭，后者仅在高档且接近水面时刷新。SSAO、SSR 仍由 Forward+ 与画质分支控制。安卓发行包使用原签名及同一应用 ID。

在 V0.7 和 V0.8 先后运行独立光照场景。相同镜头分别开关太阳、环境光和修改摄像机曝光，记录中性表面、幕墙、石材和不受光参考卡的平均 PNG 亮度。旧版始终有可测的太阳和环境光，但阴影中幕墙和石材明显低于参考卡。Mobile 和 Compatibility 的反射响应不同。单独增加曝光会让参考卡和中性材质一起变亮。旧版正午采样未复现太阳意外断开或摄像机环境覆盖。Android 真机现象目前只有用户报告与截图，成因核查以独立场景和 APK 静态配置为范围。

上海市区以 31.2304°N、121.4737°E、UTC+8 为基准。太阳模型计算时差、赤纬和方位，地图北方朝 −Z。新游戏从 2026-09-23 开始，游戏午夜后递增日期，旧存档无日期时使用起始日。在设置开启「锁定晴天正午」可固定为 12:00 和晴天，解除后恢复之前的时间和天气。独立光照场景可比较 06:00、09:00、12:00、15:00、17:00、18:00、20:00 和 00:00。诊断工具位于「暂停 → 沙盒与调试」，F3 可显示渲染方式、太阳高度角、直接光、环境光、两级曝光、LOD 阈值、材质质量、天气、帧率、GPU/CPU 帧时间、三角形、内存和 Draw Calls。四个开关分别隔离雾、Bloom、夜间发光和建筑与江面自定义材质输出。

Poly Haven 的 Cloud Layers 提供天空云层与辐照输入，Shanghai Bund 提供夜间反射样本。日夜天光和直射光分开计算。石材和混凝土不参与金属反射，幕墙改为低金属度玻璃加独立金属框。窗户发光使用稀疏色温图集和 mip 采样，近处结合房间亮度，远处降低离散窗点。江面支持近景多方向波、雨滴、岸边反射、已有船尾迹和远景低频扰动。

[Poly Haven 许可](https://polyhaven.com/license) · [Cloud Layers](https://polyhaven.com/a/cloud_layers) · [Shanghai Bund](https://polyhaven.com/a/shanghai_bund) · [太阳方程参考](https://gml.noaa.gov/grad/solcalc/solareqns.PDF)

## 建模与落地

Blender 4.3.2 生成 15 个可编辑源文件和 30 个 GLB。东方明珠的球面玻璃分格、子午线肋、观景带、支撑分段与天线是近景几何。上海中心有扭转楼体、幕墙节点与加强带。金茂和环球金融中心新增立体竖框、退台分区及机电结构，环球金融中心保留顶部开孔和经回归验证的可降落屋顶。海关增加钟塔石材构件，外滩汇丰按外滩 12 号节点新增古典门廊及肋状穹顶。和平饭店、国际会议中心和外白渡桥沿用早先轮廓，进入统一的可编辑源文件和 GLB 流程。城市普通建筑的近景、远景组件和 HLOD 屋顶截面按原 OSM 建筑位置装配。屋顶设备、排水井和立面构件经地图烘焙进入实际分块。

没有取得可直接再分发且能正常下载的上海地标模型。已评估 Sketchfab 上的上海中心、环球金融中心，公开页面有候选，官方文件下载依赖登录授权。3D Warehouse、Fab 和其他候选未达到可再分发授权、质量和可下载性要求。已从 Poly Haven 实际下载并导入云天空、外滩 HDRI、大理石、裸土与草地。用于移植的 1K 贴图是供应商发布的对应规格，2K 版本在源资源目录。原 V0.7 的 2K 花岗岩、砂岩、混凝土、砖、金属和屋瓦材质继续使用。拉丝金属、铝、不锈钢和铜件部分仍使用物理参数与通用金属扫描。四组独立的全量摄影扫描和统一 4K 移动材质库尚未完成。

可见屋顶中的具体设备形式、尺寸及安装位置多数属于外立面照片未公开部分的近似。现有 8.158 km² 仍采用真实道路、水域和建筑位置，普通房屋内外结构多为近似，边界外是连续的视觉衔接。真实 IFC、正大广场、环桥和外滩全建筑群的逐栋高精度重建仍有缺口。缺少建筑竣工图和实地摄影测量，所以当前资产交付标准是可辨识、可编辑、可运行。

[东方明珠上海市资料](https://english.shanghai.gov.cn/en-ScenicSpots/20231205/19a5f5184eca45728fd57a4d4c8efc61.html) · [观光层位置资料](https://edu.sh.gov.cn/study_en_sights/20240808/082e726fe3094ec2a4b59d1800a1bee9.html) · [外滩建筑照片](https://commons.wikimedia.org/wiki/File:Bund_Shanghai_2014.jpg) · [外滩 12 号研究](https://link.springer.com/article/10.1186/s43238-022-00067-9) · [环球金融中心下载候选](https://sketchfab.com/3d-models/shanghai-wfc-ce4389da68b54732b216fc04f765d4db)

### 重建命令

```sh
blender -b -t 4 --python-exit-code 1 --python tools/build_landmarks.py
blender -b -t 4 --python-exit-code 1 --python tools/build_facades.py
blender -b -t 4 --python-exit-code 1 --python tools/build_rooftops.py
blender -b -t 4 --python-exit-code 1 --python tools/build_street_assets.py
python3 tools/validate_assets.py --report builds/v0.8/model-stats.json
tools/rebuild_map.sh
```

外部 GLB、FBX、OBJ 的导入、GLB 输出、材质烘焙和通用缩面分别由 `import_external_models.py`、`export_glb.py`、`bake_materials.py`、`generate_lod.py` 支持。正式地标低精度版由按建筑设计的简化参数导出。Godot 环境按轴投影使用实物尺寸采样，GLB 含 UV、法线和尺寸。普通组件复制用 MultiMesh，资源随地图分块加载。几何碰撞与可视模型分开，原驱动、飞行扫掠和屋顶高度保留。
