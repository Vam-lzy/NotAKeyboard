# NotAKeyboard

**V0.2 增强版 · macOS ARM64**

为一加平板 2 Pro 的 Erhai macOS 环境设计的触控键盘（基于 [Vam-lzy/NotAKeyboard](https://github.com/Vam-lzy/NotAKeyboard) 持续增强）。支持标准、分离和悬浮布局，26 键与九键拼音（内置 Rime + 雾凇词库），触摸板、桌面快捷键、剪贴板历史与常用语置顶、语音听写、中文候选及外观设置。其他平板暂未测试。

[源码仓库](https://github.com/kuashan/NotAKeyboard) · [已知问题](KNOWN-ISSUES.md) · [上游项目](https://github.com/Vam-lzy/NotAKeyboard)

## 让 AI 助手一键编译安装（推荐）

无需等待预编译 DMG，直接把下面这句话发给你的 AI 编程助手（如 Antigravity、Claude Code、Cursor 等），让它在本机拉取源码并完成编译安装：

```text
请帮我从 https://github.com/kuashan/NotAKeyboard 克隆最新代码到 ~/Documents/NotAKeyboard，运行 bash Source/build.sh 编译生成 NotAKeyboardNative.app，干净退出旧版进程后替换安装到 /Applications/NotAKeyboard.app 并启动；最后提醒我在系统设置中完成辅助功能授权。
```

## 本版新增与优化

- **工具栏与九键布局去重**：移除顶栏与九键快捷栏中的重复按钮，精简九键底排并加宽空格键，减少误触。
- **语音听写增强**：
  - 顶栏新增显式 `🎤` 听写按钮（9 键与 26 键通用，长按空格 0.65 秒听写继续保留）；
  - 听写中显示红色高亮波形图标（`waveform`），支持手动再次点击结束，带防连点抖动；
  - 若检测到系统听写未开启，点击时自动打开「系统设置 → 键盘」。
- **竖排三键悬浮胶囊（可自主开关）**：
  - 默认收起为悬浮胶囊，并可在「设置 / 菜单栏」自由开关 **「悬浮胶囊显示听写键」** 与 **「悬浮胶囊显示触摸板键」**；
  - 两个都开时为 `48×138` 竖排三键胶囊（上 `⌨️` 展开键盘、中 `🎤` 一键启停听写、下 `🖱️` 一键直达仅触摸板），只开一个为 `48×92` 双键胶囊，都关闭切回 `56×56` 单圆球，支持任意拖动贴边。
- **低功耗剪贴板历史 + 常用语置顶**：
  - 九键快捷栏与编辑层内置「剪贴板」面板，记录最近 20 条文本并支持一键置顶常用语；
  - 复用现有后台定时器检查剪贴板变化（零新增定时器和线程），自动跳过密码管理器及系统密码/钥匙串敏感内容。
- **桌面高频快捷键与扩充符号**：
  - 编辑层补充 macOS 高频一键快捷键：**查找（`⌘F`）、新标签（`⌘T`）、关标签（`⌘W`）、切应用（`⌘⇥`）**；
  - 扩充中文、英文及数学/标记符号表，常用成对标点（`（）`、`《》`、`“”`、`「」`、`""`、`()`、`[]` 等）点击后自动成对上屏并光标回中。
- **稳定性与细节优化**：
  - 26 键默认显示小写字母并随 `Shift` / `Caps` 动态切换大小写；
  - 适配 **Erhai 1.3 静默共存**：检测到系统键盘支持 `IconOnly` 时优先写入官方静默标记而非禁用系统输入源，锁屏密码界面始终保留 Erhai 1.3 托底（老版本 Erhai 自动回退兼容）；并在菜单栏与设置中新增 **「点击输入框自动弹出」** 开关（可一键切纯手动）；
  - 精准自动弹出与外设识别升级：接入内置触控屏 HID 真实单指坐标与 `ErhaiPen` 手写笔点击事件（`NSEventSubtypeTabletPoint`），补齐 Apple HIG `44pt` 小输入框容错、`AXScrollArea` 可视区裁切、输入框内按钮遮挡过滤及 Electron 自绘编辑器 `IBeam` 光标兜底；并通过 HID 报告描述符解析精确区分实体字母键盘与手写笔/鼠标快捷键，杜绝外设误隐藏键盘；
  - 优化九宫格拼音防误上屏、防撞码、防空白与按键比例：移除导致九键撞码与长句重切分的 26 键拼写容错及单字母超级简拼规则；新增 `words.db` 两段式前缀兜底与尾码常显，彻底消除快速连按/多按键或部分选词后的候选栏空白；中间九宫格按键按对称比例（`14.8% | 23.5%×3 | 14.8%`）放大并收窄两侧功能栏；支持多指滚键防串序、拼音条防误清空与插 `0`/标点自动上屏；
  - 支持可选万象语言模型（内置 `librime-octagram` 插件）：将 [wanxiang-lts-zh-hans.gram](https://github.com/amzxyz/rime-wanxiang-data/releases/download/LTS/wanxiang-lts-zh-hans.gram) 放入 `~/Library/Application Support/NotAKeyboardNative/rime/` 并重启或重载词库即可自动启用九宫格长句语境纠错（未放置时自动保持轻量基线，零额外开销）；
  - 虚拟触摸板默认启用单指轻点确认、双指轻点右键与三指拖移，**仅触摸板模式底栏升级为全宽无留白的 `左键 (28%) | 空格 (44%) | 右键 (28%)`**（单次点按空格，适合视频播放暂停/访达预览），优化 120Hz 顺滑双指滚动、突破死区零跳变起步、网页/Electron 右键菜单兼容与点击其他窗口不误收起。

## 实机截图

![标准 26 键与设置](docs/standard-screenshot.png)

![分离布局与触摸板](docs/split-screenshot.png)

![悬浮九键与触摸板](docs/floating-t9-screenshot.png)

![九键及触摸板](docs/t9-trackpad-screenshot.png)

![仅触摸板模式](docs/trackpad-screenshot.png)

![毛玻璃外观设置](docs/glass-screenshot.png)

## 手动源码编译安装

源码构建需要 macOS、Xcode 命令行工具和网络：

```sh
git clone https://github.com/kuashan/NotAKeyboard.git ~/Documents/NotAKeyboard
cd ~/Documents/NotAKeyboard
bash Source/build.sh
pkill -TERM -x NotAKeyboard 2>/dev/null || true
rm -rf /Applications/NotAKeyboard.app
ditto NotAKeyboardNative.app /Applications/NotAKeyboard.app
open /Applications/NotAKeyboard.app
```

**安装或重新编译升级后需要更新辅助功能授权。** 先退出 NotAKeyboard，打开「系统设置 → 隐私与安全性 → 辅助功能」，选中旧的 NotAKeyboard 条目点 `-` 移除，再添加 `/Applications/NotAKeyboard.app` 并开启权限，退出后重新打开应用。先在文本编辑中测试输入，保留系统辅助功能键盘作为备用。

本版采用本地临时签名，未经 Apple 公证，无需关闭系统安全防护。依赖下载与校验见 `Source/fetch_deps.sh`。

## 致谢

本项目基于 [@Vam-lzy](https://github.com/Vam-lzy) 创建的 [NotAKeyboard](https://github.com/Vam-lzy/NotAKeyboard) 开发，感谢原作者的架构设计与持续维护；另感谢 Rime、雾凇拼音及其依赖项目，许可见源码及第三方说明。
