# NotAKeyboard

**V0.2 · macOS ARM64 · Build 22**

为一加平板 2 Pro 的 Erhai macOS 环境设计的触控键盘。支持标准、分离和悬浮布局，26 键与九键拼音，触摸板、快捷键、中文候选及外观设置。其他平板暂未测试。

[下载 V0.2 DMG](https://github.com/Vam-lzy/NotAKeyboard/releases/download/v0.2/NotAKeyboard-V0.2-arm64.dmg) · [已知问题](KNOWN-ISSUES.md) · [提交问题](https://github.com/Vam-lzy/NotAKeyboard/issues)

## 实机截图

![标准 26 键与设置](docs/standard-screenshot.png)

![分离布局与触摸板](docs/split-screenshot.png)

![悬浮九键与触摸板](docs/floating-t9-screenshot.png)

![九键及触摸板](docs/t9-trackpad-screenshot.png)

![仅触摸板模式](docs/trackpad-screenshot.png)

![毛玻璃外观设置](docs/glass-screenshot.png)

## 安装

下载并打开 DMG，将 NotAKeyboard.app 拖入 Applications。退出旧版后再打开新版，避免同时运行。建议先备份旧版。

**升级后需要删除旧的辅助功能授权并重新授权。** 先退出 NotAKeyboard，打开「系统设置 → 隐私与安全性 → 辅助功能」，选中旧的 NotAKeyboard 条目并移除。打开新安装的 NotAKeyboard，再在辅助功能列表中添加并开启权限，退出后重新打开应用。先在文本编辑中测试输入。保留系统辅助功能键盘作为备用。

本版采用临时签名，未经 Apple 公证。校验值见发布页 SHA256SUMS。无需关闭系统安全防护。

Build 22 调整了登录后启动和关闭其他软键盘的实现。关闭操作仅针对 Erhai 输入源，系统辅助功能键盘仍保留。临时签名更新后可能需要重新授权。

## 功能

- 标准、分离和悬浮键盘，支持横竖屏布局
- 26 键、九键拼音、候选词及中英文切换
- Command、Option、Control、功能键和符号
- 触摸板与键盘显示切换、锁定、睡眠和语音听写入口
- 跟随系统、浅色、深色和毛玻璃外观
- 锁屏登录布局实验面板，需通过系统辅助功能键盘使用，兼容性仍在验证

## 参与开发

欢迎 Fork 本仓库，在自己的分支修改并向 main 提交 Pull Request。请说明改动、测试环境及测试结果。涉及输入事件的改动请同时检查普通输入、右键菜单和实体键盘连接状态。

源码构建需要 macOS、Xcode 命令行工具和网络。运行 `bash Source/build.sh`。依赖下载与校验见 `Source/fetch_deps.sh`。

## 致谢

感谢 [@kuashan](https://github.com/kuashan) 对 AppKit 界面、Rime 九键输入、工具栏与长按交互的贡献。相关提交历史已保留，V0.2 在这些工作基础上继续适配和测试。另感谢 Rime、雾凇拼音及其依赖项目，许可见源码及第三方说明。
