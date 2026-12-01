# V10 L494 ARM64 预览 26

## Android 解析复查

用户报告预览 25 在手机上解析失败。预览 25 文件的公开下载哈希与本地签名包一致，SDK 的清单读取也正常。未取得报错设备的安装日志，故无法确定澎湃 OS 报错的具体原因。

预览 26 采用用户此前能安装的 V7 Android 清单。对两份已签名 APK 的二进制清单逐字节比较，只改变 versionCode（14 到 26）和 versionName（7.0.0 到 9.2.4）。V7 原安装位置策略和可选 Vulkan 声明全部保留。仍使用 com.shanghai.openworld、原发布证书、ARM64 和目标 SDK 36。

验证包括官方 SDK 的清单解析、v1/v2/v3 签名、16 KiB 对齐、ZIP 完整性，以及 APK 三档车辆场景与本地 Godot 导入产物逐字节一致。当前 ADB 无设备，澎湃 OS 真机安装和启动仍未验证。[GitHub 发布页](https://github.com/forlorinna/shanghai/releases/tag/v10-l494-preview-build26) · [清单差异](manifest-diff.txt) · [验证记录](verification.txt) · [包内三档资源](apk-scenes.json)

## 2015 款 HSE 前部复核

按美规图册印刷第 24 页（PDF 第 26 页）的 HSE 版本核对 Atlas 格栅及亮黑外框、雾灯及下护板。格栅由贴在车漆表面的亮边改为凹入式黑色底腔，双排 Atlas 格栅采用更扁的六边形。雾灯抬入两侧保险杠灯槽，下方恢复单独的小饰件。收暗灯腔反射杯、增加近景反射片几何，重新将前字标沿前围曲面排列。原车牌和驾驶功能保留。

Godot 使用相同机位复拍，正前封闭轮廓筛查仍为 90.00%，继续低于 98% 目标。黑色高光、灯罩体积和保险杠曲面还存在视觉差异，当前仍为参考资料重建预览。[车头前后对比](godot-nose-before-after.jpg) · [原厂图册第 26 页](https://s3.amazonaws.com/cdn.autoipacket.com/brochures/land%20rover/2015/2015-range-rover-sport.pdf#page=26) · [格栅设计](https://patents.google.com/patent/USD711293S1/en) · [保险杠设计](https://patents.google.com/patent/USD726083S1/en)
