# V9.2 安装验证候选与环球金融中心资产验收

V9.2 在原 Godot 工程上继续。安装包沿用 `com.shanghai.openworld`、原发布证书和存档格式，版本 9.2.0，versionCode 16，minSdk 24，targetSdk 36。原 V9 发布及本地回退标签保留。V9.2、V9.1 与其余完整附录保存在 `docs/Shanghai_V92.txt`，旧 47 章原进度保存在 `docs/V9_CHAPTER_LEDGER.md`。

## P0 安装诊断

基准为用户报告失败的实际 V9.0 发布 `skyline-v9.0`，GitHub 发行提交 `a0d8a7424659642255d697c82186d82c76c21980`，没有 GitHub Actions 工作流 ID。公开 Git LFS 文档链接完整返回 HTTP 200，Content-Type 为 application/octet-stream，Content-Length 为 448190885，回读与本地原包逐字节一致，SHA-256 为 `9a9c95a2f30020fcb2a9a2efcf24d9900925ab8e730c3a7c988aab045716c725`。SDK 对原下载包的 ZIP、二进制清单、原签名和 ARM64 ELF 校验可读。V7 原签名包也作为比较，未假定它在用户设备上已经安装成功。

AAPT2 可复现原 APK 资源表引用缺失的 `res/mipmap-anydpi-v26/themed_icon.xml`。Godot 4.7.2 预编译导出会省略这个文件，保留资源表引用。V9.2 配置了由原图标制作的单色自适应图标，并在签名前将已编译的图标资源保留在资源表需要的两个路径。新版验证脚本检查主题图标资源是否存在，并将 AAPT2 的缺文件警告视为构建失败。

V9 原生库为 DEFLATE 压缩，安装需要解压。V9.2 的两个 ARM64 库以 ZIP Store 保存，文件数据与 ELF LOAD 段均验证 16 KiB 对齐，清单设置 `extractNativeLibs=false`。新版移除两项导出器后追加的可选 Vulkan 特性声明，保留 Vulkan Mobile 首选和 Compatibility 回退。新版增加 v1 JAR 签名供校验路径兼容，保留 v2、v3。原证书指纹仍为 `f36fe2af0248aa4de1e7166b801a836632ed31a74eaa68c639565b11e018feea`。APK 含独立主场景和全部基础地图，保留 `resources.arsc`、Godot sparse PCK、DEX、141 个城市分块与 V9 地铁线路文件，无 split 或 OBB 依赖。

以上证据确认旧包存在主题图标资源异常和本轮所做的兼容性调整。手机显示 `packageInfo is null (33)` 的具体触发条件尚未确定。ADB 未发现设备。当前环境是 x86_64，没有 KVM、ARM64 Android 系统镜像或模拟器。新装、覆盖、真正冷启动、断网和手机运行性能均标为 BLOCKED。包内声明只请求振动权限，权限检查无法代替实际离线启动。

安装候选可直接覆盖同签名旧版验证。维持现有游戏与存档，使用系统安装器打开完整下载的 APK。没有必要降低系统安全设置。本地复测脚本仅使用 `adb install -r`，并保存官方失败输出、包路径和启动日志。[Godot Android 导出说明](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html)

## G1 Blender MCP 与几何证据

从上游 MIT 仓库锁定 `61054367896ada03694f71591fdbacedb05a5e76`，插件 2.3.4，Python MCP 1.30.0，httpx 0.29.0，Blender 4.3.2。检查了监听与执行代码路径。Blender 以虚拟显示运行，使用独立配置目录、禁用自动脚本加载、仅监听 `127.0.0.1`。出站依赖只用于获取公开上游包。MCP stdio 的实际调用包含 `initialize`、`get_scene_info` 和 `execute_blender_code`，写出了 `swfc.blend` 及近远两份 GLB。复查首版 Blender 屋顶视图发现上盖面遮住设备凹槽，移除内部封顶，用连续屋缘及设备区重做后再次通过 MCP 导出。运行记录和文件哈希在证据包。[固定 MCP 上游版本](https://github.com/ahujasid/blender-mcp/tree/61054367896ada03694f71591fdbacedb05a5e76)

环球金融中心依据 Mori 与 KPF 的设计说明及项目照片，改为近方形基座、渐缩曲线侧切、矩形塔冠、真实贯通倒梯形开口、独立窗梃与凹入屋顶设备区。以官方 492 米屋顶高为参照。截面曲线、窗距、机电区和底部入口仍是美术近似，缺测绘数据。Blender 重导入两档 GLB，各通过七条穿洞射线和四条实体对照射线，测得两档模型最高点都是 492.0 米，近景 25,170 三角面、远景 978 三角面。另输出八方向、屋顶、入口及冠部 Blender 图。Godot 使用同机位对比新旧游戏画面，记录运行时实际 GLB 路径及材质绑定。现实同机位照片的相机参数未取得，未计算轮廓像素误差，也未通过逐面照片级验收。金茂、上海中心、东方明珠、震旦和外滩建筑保留既有模型，未计为 V9.2 新完成。[森大厦运营方建筑资料](https://www.mori.co.jp/en/projects/swfc/) · [KPF 设计资料](https://www.kpf.com/project/shanghai-world-financial-center) · [SOM 金茂](https://www.som.com/projects/jin-mao-tower/) · [Gensler 上海中心](https://www.gensler.com/projects/shanghai-tower)

## 其余关卡

| 关卡 | 当前证据与缺项 |
| --- | --- |
| G0 | V9 远端回读成功，确定 AAPT2 主题图标异常。V9.2 完成重打包和签名。真机报错根因与覆盖安装均待设备复验。 |
| G1 | MCP 资产闭环与环球金融中心阶段通过运行和几何检查。该楼尚欠实照同机位，金茂与上海中心完整重建待完成。 |
| G2 | V9 外白渡桥、2/10/14 号线流程继续使用。明珠环站口、坡道和柱位未完成现状重测。 |
| G3 | 目前旧楼重复立面、动线和材质仍可见。外滩及陆家嘴逐栋和各时段照片级验收未通过。 |
| G4 | GDGS Raster 实测复现有许可的非上海样件，顺序和遮挡保留为回归目标。上海扫描覆盖 0 km²，未训练或发布上海高斯地图。 |
| G5 | 沿用 V9 已验证的桌面 PCK 分卷工具。Android SAF 导入、签名高清卷、卸载与资源体积性能尚未验证。 |

上海扫描候选通过 GitHub、Hugging Face、Zenodo 和市开放数据入口继续检索。候选的代码许可证与影像许可分别检查。MTGS 代码开源，但使用 nuPlan，不能作为陆家嘴摄影数据；S3M 介绍未证明上海原始区块的合法离线再分发。合法样件 Marcel Padilla Houseplant 的 Raster 渲染继续单独验证。当前环境没有可用训练 GPU，未伪造 COLMAP 或 Splatfacto 训练结果。[MTGS 资料](https://github.com/OpenDriveLab/MTGS) · [S3M 研究](https://github.com/R0ngk41/Geospatial-Data-Integration) · [合法扫描实验样件](https://github.com/marcelpadilla/splats/tree/data-2026-08-11/data/plant)

本轮为完整基础游戏的安装验证候选。正式验收仍待真机与照片级关卡。

远端 V9.2 GitHub Git LFS 文件重新下载并与构建产物逐字节比较，HTTP 200，496397013 字节。SHA-256 为 `4796ffce2153fc1bdda1f7915c2859631f9a0761e11e5c98a47c43ea2d1af707`。GitHub 原生附件上传端点返回 401，改由发行页指向已验证的 Git LFS 文件。桌面回归通过常规玩法、飞行、桥梁与地铁、城市天气和光照。凹入设备区保留可降落功能，运行射线与玩家足底均落在约 491.3 米。
