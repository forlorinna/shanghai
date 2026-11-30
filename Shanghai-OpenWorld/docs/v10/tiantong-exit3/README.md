# 天潼路 3 号口 R24 重建

新模型从正常自由探索入口加载，替换原临时外立面。对照图每行左侧是旧模型，右侧是新模型，按正面、斜侧、下行通道排列。两组均为 Godot 4.7.2 Compatibility 的 900×600 画面，使用相同机位。对应实拍用于核对卷闸、玻璃棚、维修牌、三阶踏步和左右石材。比例、周围建筑以及光照仍有可见差异，玩家视觉验收保持开放。

- [同机位新旧对照](runtime-comparison.jpg)
- [新游戏正面](front.jpg) · [新游戏下行](down.jpg)
- [2025 实拍，Kmchang28，等比缩放](reference-photo.jpg) · [原始照片](https://commons.wikimedia.org/wiki/File:Exit_3_of_Tiantong_Road_Station_in_Shanghai_2025.jpg) · [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)
- [运行日志与网格哈希](runtime.txt) · [资料档案](../../../assets/source_dossiers/S004-tiantong-exit3/README.md)

在普通游戏路径从已开放天潼路街道开始，使用移动输入跨过地图接缝到达入口，经连续坡面、转角、地下走廊进站，再步行回到地面。回归共 **7,998 帧，0 失败**，站外交互不会传送。地图枚举到现有的七个可步行入口。全站美术、整段真人路线录像和 Android 真机装包验收仍待完成。
