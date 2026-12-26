# Google Sans Flex for Android 17 (KernelSU Module)

一个专为 **Android 17**（同时兼容 Android 15 / 16）设计的 **KernelSU** 系统无感（Systemless）字体替换模块，将系统默认西文与 UI 字体替换为 Google 官方开源的 **Google Sans Flex**。

## 特性

1. **官方最新字体栈**：
   - 主字体 `Font.ttf`：Google 官方 **Google Sans Flex v6.000**（Android 版完整 6 轴可变字体：`opsz`, `wdth`, `wght`, `ROND`, `slnt`, `SPAC`），完整支持 100–900 字重、Condensed 窄体以及斜体倾斜轴。
   - 西里尔 / 希腊文回退 `DroidSans.ttf`：Google 官方 **Google Sans v14.000**（保留 1,328 个字符，覆盖拉丁扩展、希腊文、西里尔文与货币符号），避免缺字回退为方框（Tofu）或 Roboto。
   - 兜底回退 `RobotoStatic-Regular.ttf`：Google 官方 **Roboto v3.016**（内部重命名为 `RobotoFB`，保留 2,821 个字符含组合变音符号），确保任何生僻拉丁/音标/符号均不缺字。
2. **修复 Firefox / Gecko 浏览器渲染 Bug**：
   - 主字体内部名称重命名为 `Roboto`，兜底 Roboto 重命名为 `RobotoFB`，解决 Gecko/Firefox 将 `sans-serif` 错误回退为小号大写字母的问题。
3. **KernelSU 深度适配（支持 `meta-overlayfs`）**：
   - 所有字体软链接（`Roboto-*.ttf`、`RobotoCondensed-*.ttf`、`GoogleSans*.ttf` 等）及 XML 补丁均在安装阶段（`customize.sh`）生成，确保 `meta-overlayfs` 的 ext4 镜像正确打包，同时兼容 `Hybrid Mount`、`Mountify`、`KernelSU Next`、`SukiSU`、`APatch` 和 `Magisk`。
   - 为 `font_fallback.xml` 保留原始 SELinux 上下文（`u:object_r:system_font_fallback_file:s0`）。
   - 使用系统原版文件名（`DroidSans.ttf`、`RobotoStatic-Regular.ttf`）挂载回退字体，防止被 KernelSU Umount / DenyList 隐藏挂载的进程在反序列化 `Typeface` 时发生 `minikin::Font::prepareFont` 崩溃。
4. **动态修补本机配置，适配 Android 17 与各厂商 ROM**：
   - 不使用死板的静态 XML 覆盖，而是在安装时读取本机实际的 `/system/etc/font_fallback.xml`、`/system/etc/fonts.xml` 以及 Pixel/LineageOS/ColorOS/OxygenOS/HyperOS 等相关配置，保留 Android 17 QPR 区域回退规则、中文/CJK 字体、Emoji 与锁屏时钟字体（`GoogleSansClock`、`AndroidClock`）。

## 安装方法

1. 从本仓库 **Releases** 页面下载最新的 `GoogleSans-Flex-Android17-KSU.zip`。
2. **无需提前配置元模块即可使用**：若设备未安装 `meta-overlayfs` 等挂载元模块，模块内置的 [post-mount.sh](module/post-mount.sh) 会自动通过 KernelSU OverlayFS + `tmpfs` Magic Mount 完成挂载；若已安装 `meta-overlayfs` / `Hybrid Mount` 等元模块，则自动交由元模块统一管理（推荐，可配合 KernelSU Umount 隐藏挂载）。
3. 打开 **KernelSU 管理器** -> **模块** -> **安装**，选择 `GoogleSans-Flex-Android17-KSU.zip`。
4. 重启手机生效；可在模块详情页点击 **操作（Action）** 检查字体挂载与 XML 修补状态。

## 本地构建

```bash
pip install fonttools
./build.sh
```

脚本会自动从 Google 官方 GitHub Releases 拉取最新版 Google Sans Flex、Google Sans 与 Roboto 字体，执行修补并打包 `GoogleSans-Flex-Android17-KSU.zip`。

## 开源许可

- 字体文件（Google Sans Flex、Google Sans、Roboto）：SIL Open Font License 1.1
- 模块脚本与构建工具：Apache-2.0 / GPL-3.0-or-later
