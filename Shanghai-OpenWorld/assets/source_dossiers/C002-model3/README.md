# C002 Tesla Model 3（2017）

已下载并按 pinned Git LFS 指针校验 OpenX 母版。Blender 5.0.1 实际打开并导出供检查的 GLB。原始母版中含 45 个网格、66,548 三角面，有独立车门、轮组、闸钳、方向盘、玻璃、灯组和静态内饰。原模型包围盒 4.6919 × 2.0963 × 1.4545 米（含镜），前后轴在源文件间距约 2.9541 米。现已将前、后轴和局部轮拱对称校准至 2.875 米，保留独立校准母版。

- [合法来源和许可](https://github.com/vevalabs/openx-assets/blob/1a63f13b5cfee3e01207a84b13b40fc172d92a95/src/vehicles/tesla_model3_2017/tesla_model3_2017.xoma)
- [原始 Blender 母版](../../models/source_blend/vehicles/model3_2017_openx.blend) · [导出记录](import-audit.json)

Tesla 原厂 2017–2023 手册给出的长、含镜宽、高与轴距分别为 4.695、2.088、1.445、2.875 米。长度、高度与含镜宽的现有误差约为 −0.07%、+0.66% 和 +0.40%。原始模型轴距约多 79 毫米（+2.75%），已移动独立轴组和邻近轮拱，车身两端维持原位置。[原厂尺寸表与轴距示意](https://www.tesla.com/ownersmanual/2017_2023_model3/en_us/GUID-56562137-FC31-4110-A13C-9A9FC6657BF0.html)

常规开局可在街道找到 Model 3。实际车库购入、调用、车流筛选和载入保留新索引 8。全细节 GLB 有独立车身、门铰链、内饰、轮和灯。交通 GLB 实际去除车内与制动细件，留有 21,422 个三角面。车内数值和挡位显示沿用现有仪表数据，外观按原厂中央屏位置适配。游戏加速和转向使用独立参数，需要进一步道路实测与视觉验收。

- [原厂座舱图](https://www.tesla.com/ownersmanual/2017_2023_model3/en_us/GUID-A5F2B9D0-E7C8-40F5-9642-58F3657B123E.html)
- [Godot 行驶、灯具、存档、车流测试](../../../docs/v10/model3-city-test.txt) · [新座舱与街道实际运行](../../../docs/v10/model3-city-runtime.jpg)
