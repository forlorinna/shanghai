# Reality V4.0 Android 构建

签名预览文件为 Shanghai-Reality-V4.0-ARM64.apk。包名 com.shanghai.openworld，版本 4.0.0，versionCode 11。目标 Android 16 API 36，最低 API 24，ARM64，横屏，允许 Vulkan Mobile 及 Compatibility 回退。仅声明震动权限。原证书指纹通过 apksigner 对照，保留升级链。aapt、zipalign、ARM64 ELF 及 ETC2、地图场景、模型出包均检查通过。

覆盖安装时在原应用内升级，保留 user:// 存档。没有连接受支持的 Android 设备供安装和运行验证。工作区中保留两个版本；V4 通过工作区制品提供。

sha256sum -c SHA256SUMS 可检查下载文件。SHA256SUMS 位于 APK 同目录。在已配置原签名的构建机运行 tools/build_android.sh，使用 tools/verify_apk.py 检查。源码包仅含公开证书和校验指纹。
