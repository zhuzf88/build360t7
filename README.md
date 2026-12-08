# 360T7 ImmortalWrt 25.12 (闭源驱动) 云编译工程

基于 `chasey-dev/immortalwrt-mt798x-rebase` (`25.12` 分支) 构建 360T7 (`qihoo_360t7`) 闭源 Wi-Fi 驱动固件。

## 使用方法

1. 将解压后的所有文件（包含隐藏文件夹 `.github`）上传到你的 GitHub 仓库根目录。
2. 打开仓库顶部的 **Actions** 页面。
3. 在左侧选择 **Build ImmortalWrt 360T7 (25.12 Closed-Source WiFi)**。
4. 点击 **Run workflow** -> **Run workflow** 开始自动编译（约 30-50 分钟）。
5. 编译完成后，在运行记录页面底部的 **Artifacts** 中下载固件压缩包。

## 默认参数
- **后台管理地址**：`192.168.6.1`
- **无线驱动**：MediaTek 闭源驱动 (`mt_wifi`) + HWNAT 硬件加速
