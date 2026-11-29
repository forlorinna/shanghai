# 魔都天际线 · Shanghai Skyline

## V9.2.3 地铁返工预览

陆家嘴 2/14 号线重建了独立站厅及站台。通过安检区和闸机后步行上下实体列车。上海地铁其他改造及本轮范围见 [地铁返工报告](docs/METRO_HARD_RESET.md)。

V9.2 安装验证候选 · Godot 4.7.2 · 离线单机 · 简体中文 / English

从陆家嘴出发，可以徒步或开车游览黄浦江两岸。经过延安东路隧道的地面入口时互动，即可驶入依据 OpenStreetMap 线路重建的地下车道。金陵东路渡口与东昌路渡口之间有轮渡。自由探索模式关闭通缉，任何模式都可以跳过任务。

## 交付文件

- [V9.2 Android ARM64 APK](https://media.githubusercontent.com/media/forlorinna/shanghai/8dab7e0c4c0ad133f3cd7ef5956e48cc530ccb73/Shanghai-OpenWorld/builds/reality-v92/android/Shanghai-Skyline-V9.2-ARM64.apk) · [SHA-256](https://raw.githubusercontent.com/forlorinna/shanghai/8dab7e0c4c0ad133f3cd7ef5956e48cc530ccb73/Shanghai-OpenWorld/builds/reality-v92/android/SHA256SUMS) · [GitHub 发布页](https://github.com/forlorinna/shanghai/releases/tag/skyline-v9.2)
- [V9.2 安装与建模报告](docs/V92_REPORT.md) · [V9.2 与 V9.1 验收记录](docs/V92_CHAPTER_LEDGER.md)

V9.2 修复已确认的主题图标资源缺失并调整原生库封装。环球金融中心更新了实际游戏模型，安卓真机安装待复验。以下 V9 链接保留作回退。

- [Android ARM64 APK](https://media.githubusercontent.com/media/forlorinna/shanghai/a0d8a7424659642255d697c82186d82c76c21980/Shanghai-OpenWorld/builds/reality-v9/android/Shanghai-Skyline-V9.0-ARM64.apk) · [SHA-256](https://raw.githubusercontent.com/forlorinna/shanghai/a0d8a7424659642255d697c82186d82c76c21980/Shanghai-OpenWorld/builds/reality-v9/android/SHA256SUMS) · [GitHub 发布页](https://github.com/forlorinna/shanghai/releases/tag/skyline-v9.0)
- [本轮报告](docs/V9_REPORT.md) · [V9 及两份附录逐章记录](docs/V9_CHAPTER_LEDGER.md)

V9 新增双向可驾驶的外白渡桥与可乘坐的 2、10、14 号线地铁片段。靠近地面 M 标记，按 E 或触屏「互动」。进站后先刷虚拟交通卡，选择线路和候车方向。到站后可以换乘或出站。乘客区、时长和列车为游戏模拟。

恢复工程时，先解压 [V4 完整源码](builds/reality-v4/Shanghai-Reality-V4.0-source.zip)，依次覆盖 [V5 增量](builds/reality-v5/Shanghai-Skyline-V5.0-source-delta.zip)、[V7 增量](builds/reality-v7/Shanghai-Skyline-V7.0-source-delta.zip) 和 [V9 增量](builds/reality-v9/Shanghai-Skyline-V9.0-source-delta.zip)，再覆盖 [V9.2 增量](builds/reality-v92/Shanghai-Skyline-V9.2-source-delta.zip)，使用 Godot 4.7.2 导入。[V7 回退 APK](https://github.com/forlorinna/shanghai/releases/tag/skyline-v7.0)

在「游戏设置 → 画质」启用「实景增强地图」切换到 Reality World，关闭则使用原地图外观。两个世界共享玩法与存档。暂停进入摄影模式，可使用俯视、地标环绕、经纬度及 100–2000 米高度快捷控制。

暂停、手机和飞行 HUD 均提供「环境控制」，可锁定时间及天气、调整两岸灯光、切换雪夜并存档。[控制测试及实际人流计数](ENVIRONMENT_CONTROL_REPORT.md)

V7 更新外滩 17、24 号及花旗、太平金融大厦，加入扫描材质、云天 HDRI、四档画质及电影摄影。同机位结果仍有低精度背景及照片级缺项。

## 开始游玩

通过 Android 的本地安装流程安装 ARM64 APK。应用名称为「魔都天际线」。最低 Android 7.0，目标 Android 16。地图随 APK 提供。存档、设置和照片写入应用沙箱。

开始后，首辆轿车停在玩家附近。触屏左侧移动，右侧拖动镜头，移动和动作键可同时使用。驾驶有独立的转向、油门、刹车和手刹键。减速后可以下车，刹车键在车停后可以继续倒车。右上角打开地图、手机或暂停。

| 键盘 / 鼠标 | 操作 |
| --- | --- |
| WASD / 方向键 | 移动、转向、油门与刹车 |
| 鼠标 / 滚轮 | 旋转镜头 / 调整镜头距离 |
| G / R / T / B / C | 起飞与降落 / 加档 / 减档 / 悬停制动 / 滑翔 |
| 空格 / Ctrl（飞行中） | 上升 / 下降 |
| Shift / Alt / Ctrl | 冲刺 / 慢走 / 下蹲 |
| Space | 跳跃，驾驶时为手刹 |
| F / E | 上下车 / 互动 |
| V / H / Z / X | 切换视角 / 喇叭 / 左转灯 / 右转灯 |
| M / Tab / Esc | 地图 / 手机 / 暂停 |
| F9 / F3 | 保存照片 / 性能遥测 |

在地图点选地标或自定义位置可导航和传送。暂停菜单可手动存档，游戏每 35 秒运行时间自动存档。手机可以接任务、召唤车辆、换色、换装、解锁公寓和拍照。暂停菜单的沙盒页提供时间天气、交通密度、无限资源及摄影选项。

通过 tools/build_web.sh 可生成 Web 压缩包，本次发布以 APK 为主。生成的压缩包可部署到静态 HTTPS 目录。可在项目根目录运行以下命令进行本地预览。首次访问需要加载站点资源。HTTPS 或本机回环地址下，浏览器完成 Service Worker 缓存后可以断网重开。同源存档依赖浏览器存储。

    python3 -m http.server --bind 127.0.0.1 --directory builds/reality-v7/web 8000

Android 默认走 Vulkan Mobile。游戏支持人物飞行，覆盖已建的陆家嘴、黄浦江及外滩地图。设置页提供四档画质和独立选项，暂停页提供 2.39:1 电影摄影模式。摄影截图保存到应用的 user://photos。覆盖安装沿用 V0.1 的签名与包名，应用数据目录和存档格式保持一致。

## 在工程中构建

Linux x86_64 工作站可运行以下脚本。工具装入工程内，已提供生成好的地图与游戏资源。

    tools/setup_toolchain.sh
    tools/godot.sh --editor
    tools/test_game.sh
    tools/build_android.sh
    tools/build_web.sh

设置菜单提供「锁定晴天正午」。暂停页的沙盒与调试可调试雾、泛光、夜景发光和城市材质。

地图重建使用 tools/rebuild_map.sh。默认使用 maps/source/shanghai.osm，加 --fetch 时重新下载同一范围。工具链需要 Godot 4.7.2、Python 3、Pillow 和 Shapely。签名按项目文档管理。

地图数据 © OpenStreetMap contributors，ODbL 1.0。[OpenStreetMap 版权与许可](https://www.openstreetmap.org/copyright)

## 重建 Reality 分块

    tools/setup_cloud.sh --fetch-meshoptimizer
    python3 tools/download_assets.py
    python3 tools/build_tiles.py --generate-models
    python3 tools/render_benchmark.py

图形烘焙和截图需要 X11/Xvfb。主 APK 自带两个世界现有资源，无需在线下载。
