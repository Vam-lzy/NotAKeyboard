## NotAKeyboard V0.1 · Build 11

适用于一加平板 2 Pro 上的 Erhai macOS，arm64。支持全键盘、离线九键拼音、分离与悬浮布局、独立触摸板、输入框避让和睡眠键。

[下载 NotAKeyboard V0.1 · ARM64 版（DMG）](https://github.com/Vam-lzy/NotAKeyboard/releases/download/v0.1/NotAKeyboard-V0.1-arm64.dmg)

本次更新安装方式，应用仍为 Build 11，无需编译或运行安装脚本。已安装同一版本的用户无需重装。

1. 退出正在运行的 NotAKeyboard。升级前请自行备份旧版。若曾用 Install.command 安装，请将 `~/Applications` 中的旧版移到备份目录，避免同时保留两个启动入口。
2. 双击打开 DMG，把 **NotAKeyboard.app** 拖到窗口中的 **Applications（应用程序）**，复制完成后推出磁盘映像。
3. 从「应用程序」打开 NotAKeyboard，在「系统设置 → 隐私与安全性 → 辅助功能」中允许访问，再退出并重新打开应用。若旧授权失效，请移除旧条目并添加 `/Applications/NotAKeyboard.app`。

应用采用临时签名，未经 Apple 公证。请用 SHA256SUMS 核对下载文件。

**已知问题**  
右键菜单可能消失或出现字体异常，部分菜单项无法选择。部分应用的输入框可能无法自动唤起键盘，可点击程序坞图标手动打开。本版使用鼠标事件模拟，未包含虚拟 HID 驱动或锁屏输入。
