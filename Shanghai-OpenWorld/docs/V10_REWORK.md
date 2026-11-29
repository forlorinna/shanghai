# V10《魔都天际线》返工记录

原 Godot 4.7.2 工程继续使用。V10 指令全文及 V9.2、V9.1、V9、V8、V7 全部嵌套附录存为 [Shanghai_V10.txt](Shanghai_V10.txt)，SHA-256 为 `4b7f78347735150a88a8e9fccd82c274cfc598c1bc23dac05aa72e58e6e40ca6`。旧项目基线 `108747407fa5cf753dbfa535b59a761e3b4ba6b2`，已核验旧下载与签名。V10 已有可运行开发增量，整体未达到提交正式包的门槛。
后续提交的模型、运行验证与开放项见 [V10 图纸返工续作](V10_CONTINUATION.md)。

| V10 门槛 | 当前证据和开放项 |
| --- | --- |
| G0 安装、备份、调查 | 保留 V9.2.3 和 V9.2.4。完整重新下载 GitHub 的 V9.2.4 兼容 APK，SHA-256 与本地一致。无 ADB 设备、KVM 或 Android 模拟器系统镜像。澎湃 OS 4 安装失败的设备侧错误目前未捕获。 |
| G1 金茂 | 先读 SOM 的公开剖面和平面、SOM 实拍、博物馆结构资料及 Dwell 技术访谈，创建独立控制数据和原创校准图，重建近远景并保留可编辑母版。Bpy 经本地 Blender MCP 实际修改和导出。近远 GLB 分别为 19,628、4,188 三角面，模型尖顶约 420.5 m。8 向渲染和 Godot 实际绑定核验通过；入口、裙楼、背面、玻璃及同机位实景验收未通过。 |
| G2 环球、上海中心 | 已打开 KPF、森大厦 3 页 PDF 的建筑概要，以及 Gensler 18 页 PDF 第 3–4 页的形体和风洞模型。森大厦第 3 页给 492 米、地上 101 层，Gensler 图 4 给 55% 垂直收分示意，另文述 120° 扭转。未将设计阶段图示当成竣工测量。两栋尚未替换本轮模型。CTBUH PDF 直接获取失败。 |
| G3 外滩、道路和明珠环 | 调查 Virtual Shanghai、外滩历史建筑档案资料和 GitHub 的 Shanghai-3D 来源说明；其楼群主要来自轮廓与楼高建模。外滩和明珠环本轮保留旧模型，未按 V10 通过。 |
| G4 地铁 | 使用两线公开站层图与 OSM。陆家嘴 3 号口到 2 号线站厅启用连续路径、楼梯外观、转折平台、实体门洞与连续碰撞。地面入口禁用 E 键传送，来回步行、闸机、走到站台及开门上车经测试。2 号线跨江最大每物理步 0.400 m，NPC 乘降成功。南京东路、豫园与浦东南路仍有旧过渡，地面扶梯、电梯、双向实体站台、真实车型和完整不剪辑录像未完成。 |
| G5 车辆 | 运行时审计实测 7 个驾驶类别只绑定 4 个独立导入车身，出租车和警车共用轿车，摩托用程序模型。无 V10 车型通过。OpenX 的 REUSE 对 xom3d 标 MPL-2.0，项目自述低中模；还需逐车查源文件许可和可见内饰。CADillac 代码 Apache-2.0，模型沿用原 3D Warehouse 资源说明，未得到重发授权。CARLA 型录只作候选，代码许可不能传递给模型。 |
| G6 摄影测量 / 3DGS | 用固定提交 GDGS 在 Godot Compatibility 渲染真实采集的非上海样件，113,648 个高斯，含遮挡截图。Funes 数据集标 CC BY-NC 4.0，尚未核实命中上海核心区；UrbanScene3D 的研究条款未授权公开离线重发；Shanghai-3D 为挤出地理模型。上海可合法打包的实景覆盖为 0 km²。无 COLMAP、GPU 及合规多视角原始数据，未运行上海摄影测量或训练。 |
| G7 分卷、整城、发行 | 原签名分区与回滚流程继续保留。当前 7.9 GiB 持久盘只剩约 2 MiB，临时盘约 0.3 GiB。无法容纳本轮完整 Android 重签的双份临时 APK，200 GB 内容及移动端压力测试未交付。V10 无 APK 发布。整城 UI、光照与 Android 16/17 实测仍待进行。 |

- [金茂独立图纸包](../assets/source_dossiers/A001-jinmao/README.md) · [8 方向模型渲染](v10/jinmao-eight-views.jpg) · [Godot 实际画面](v10/jinmao-runtime.jpg) · [运行网格追踪](v10/jinmao-runtime-assets.json)
- [陆家嘴 3 号口档案](../assets/source_dossiers/S001-lujiazui-line2/README.md) · [地面、通道、站厅与站台画面](v10/lujiazui-runtime.jpg) · [实际运行日志](v10/runtime-checks.txt)
- [KPF 环球金融中心](https://www.kpf.com/project/shanghai-world-financial-center) · [森大厦概要 PDF](https://swfc-shanghai.com/up_pdf/1318565420_99363.pdf) · [Gensler 幕墙报告](https://www.gensler.com/uploads/document/242/file/Shanghai_Tower_Facade_Design_Process_11_10_2011.pdf)
- [外滩建筑档案报道](https://m.thepaper.cn/newsDetail_forward_25586176) · [Virtual Shanghai](https://www.virtualshanghai.net/) · [GitHub 上海数据来源](https://github.com/BubbleBrainBB/shanghai-3d/blob/main/docs/DATA_SOURCES.md)
- [OpenX 许可标注](https://github.com/vevalabs/openx-assets/blob/main/REUSE.toml) · [CADillac 模型许可说明](https://github.com/kukuruza/CADillac#license) · [CARLA 车辆资料](https://carla.readthedocs.io/en/latest/catalogue_vehicles/)
- [Funes](https://github.com/Funes-World/open-3d-architecture-dataset) · [GDGS](https://github.com/ReconWorldLab/godot-gaussian-splatting) · [UrbanScene3D](https://vcc.tech/UrbanScene3D)

下一次续做先补金茂裙楼与幕墙证据，按 A002、A003 次序继续独立建模。地铁接续南京东路地面步行，之后为 14 号线出入口与正式换乘。车辆按实物尺寸与可用许可逐辆替换，当前四个导入车身不计验收。Android 需要连接 ARM64 真机，运行 `tools/test_v92_android_install.sh` 捕捉原签名覆盖装和启动。大规模实景训练需先取得许可明确、地理可定位的重叠摄影及可用 GPU；200 GB 实装需要具备充足容量的资源生产与测试环境。

补充回归通过了从 3 号口步行到 2 号线站厅、站内连续换乘至 14 号线、乘车至豫园及 NPC 乘降。为消除首次从地面步行增加的到达时间和旧排程冲突，两条线路的开场班次均采用较长初始等待，之后恢复原停站时长。这是游戏时序，非实测运行图。豫园仍使用旧地面过渡。

已取得 IONIQ 5 候选的实际 LFS 二进制和单车许可证。Blender 4.3.2 读不了该 Blender 5 文件，尚未核实内饰和轮轴，也未导入 Godot。[C001 车型档案](../assets/source_dossiers/C001-ioniq5/README.md)
