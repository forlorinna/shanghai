# C003 2015 Range Rover Sport L494 HSE

本资产为黑色早期 L494 HSE 左舵版。造型以 2015 北美车型册第 24–25 印刷页的 HSE 轮毂、配置与第 60 页的外观四视图为建模参考。官方给出车长 191 英寸，轴距 115.1 英寸，折叠后视镜宽 81.6 英寸，带行李架高 70.1 英寸。建模采用相应车长 4.8514 米和轴距 2.92354 米。外观、座舱曲面及部分配置细节由公开照片推拟。留存的参考文件仅用于内部校准，游戏不含原厂宣传照或下载车辆网格。[原厂新闻稿](https://media.jlr.com/range-rover/en-gb/news/2014/07/enhanced-performance-and-increased-personalisation-options-2015-model-year-range-rover) · [原厂车型册镜像](https://cdn.dealereprocess.org/cdn/brochures/landrover/2015-range-rover-sport.pdf) · [来源表](sources.csv)

游戏内指定标识为“沪B0F016”。车前车后分别嵌入独立蓝底白边的 440×140 毫米网格，字号基于工程 Noto 字体做实体字形，材质无自发光。GLB 同时记有 RRS_L494_2015_BLACK 和指定号牌原文。模型未采用真实号牌照片、车主信息或防伪纹理。[GA 36-2018 状态](https://std.samr.gov.cn/hb/search/stdHBDetailedCNF?id=8B1827F150C5BB19E05397BE0A0AB44A) · [尺寸及颜色公开依据](https://czj.yancheng.gov.cn/art/2025/10/22/art_20185_33853.html)

通过本地 Blender MCP 查看原场景、执行建模和导出。第一次纵向曲面面序和右轮锚点有误，修正后重新导出。近景包含独立四轮、刹车部件、铰链车门网格、仪表饰圈、早期小屏和座椅。交通网格单独简化。照片级比对和 Android 真机仍待验收。[Blender 母版](../../models/source_blend/vehicles/rrs_l494_2015.blend) · [建模脚本](../../../tools/build_v10_l494.py) · [MCP 调用](../../../tools/run_v10_l494_mcp.py) · [GLB 校验](export-verification.json)

Godot 4.7.2 Compatibility 独立检查场景加载近景及交通模型。全尺寸 1920×1080 截图分别保留前、后、双牌及第一人称左舵视角。实测锚点轴距 2.92354 米，前后牌字均可读。内饰座椅和中控保留原型手工形态，后续需要按参考照片继续精修。展厅验证只覆盖资产和可见字形，城市驾驶、输入、存档与真机另计。[原始 Godot 截图](../../../docs/v10/l494-views) · [预览图](../../../docs/v10/l494-engine-showroom.jpg) · [日志](../../../docs/v10/l494-engine-showroom.txt)
