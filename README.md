# NotAKeyboard (Pure Native Fork)

**基于 [@Vam-lzy/NotAKeyboard](https://github.com/Vam-lzy/NotAKeyboard) V0.1 彻底重构为纯原生单进程 AppKit 架构 · Build 12 · macOS arm64**

> 本分支在一加平板 2 Pro（[onepluspad-2pro-macos](https://github.com/yzddmr6/onepluspad-2pro-macos)）上彻底移除了 `WKWebView` 与 `lex.js`，重构为纯原生 AppKit + `NSVisualEffectView` 硬件毛玻璃 + 原生 `librime` 单进程应用。

## 本分支核心特性

- **纯原生单进程 120Hz 架构（零 WebKit）**：`NativeKeyboardView` + `NSVisualEffectView` 硬件毛玻璃 + SF Symbols 原生绘制，单进程私有内存仅 **~30 MB**，待机 `0.0% CPU / 0 定时唤醒`，按键零跨进程 IPC 延迟，冷启动瞬开。
- **原生 Rime + 雾凇拼音九键引擎（含 `melt_eng` 中英混输）**：内嵌 ARM64 `librime 1.19.0` 与 `iDvel/rime-ice`（`t9` + `melt_eng`），支持整句智能联想、九键直接混输常用英文词（如 `622` → `Mac`）、词频自动学习（`rime_ice.userdb`）、长按候选词删除误学词频（`delete_candidate`）、自定义短语（`~/Library/Application Support/NotAKeyboard/rime/custom_phrase_t9.txt`），以及懒加载与 58 MB 词库软链接复用。
- **主流九宫格全套手势**：
  - 左侧可上下滑动栏（空闲滑出 15 个高频中文标点，拼写态直接滑选全部音节）；
  - 九键 **上滑秒输数字**、**长按划选数字与大小写字母**（如长按 `3` 选 `3 d e f D E F`）、`⌫` **左滑清空拼音**、空闲态盘活 `重输` 键为高频标点；
  - **空格键左右滑挪光标**、快打边缘防吞键容错、成对符号（`（）“”《》【】`）自动居中光标。
- **专业触摸板、编辑面板与颜文字**：原生 120Hz 触摸板与真实左右键拖拽/多连击/5 档灵敏度；图标化工具栏、专业触控编辑面板（方向十字键 + 选字模式 + 行首/行尾/前删）、分类颜文字与 Emoji 面板；深浅色主题跟随 macOS 自动切换；顶栏模式/触摸板下拉菜单 + 设置入口 + 56×56 吸附悬浮球；点击非输入框自动退到窗口下一层、点输入框自动跳回最上层。

---

为在一加平板 2 Pro 上运行 macOS 的用户设计的触控键盘。横屏时可以双手分离打字，在中间移动鼠标。竖屏时可以把九键缩成小窗，或只留下触摸板。

![白色标准键盘，包含功能行、数字行与 Mac 修饰键](docs/standard.png)

## 安装与更新

适配目标为 [onepluspad-2pro-macos](https://github.com/yzddmr6/onepluspad-2pro-macos) 的触屏环境。最低编译目标为 macOS 14，实际触控依赖设备驱动。Intel Mac 和其他触屏设备未经验证。

1. 退出正在运行的 NotAKeyboard。升级前请自行备份旧版。若曾用 Install.command 安装，请将 `~/Applications` 中的旧版移到备份目录，避免同时保留两个启动入口。
2. 双击打开 DMG，把 **NotAKeyboard.app** 拖到窗口中的 **Applications（应用程序）**，复制完成后推出磁盘映像。
3. 从「应用程序」打开 NotAKeyboard，在「系统设置 → 隐私与安全性 → 辅助功能」中允许访问，再退出并重新打开应用。若旧授权失效，请移除旧条目并添加 `/Applications/NotAKeyboard.app`。
4. 断开实体键盘，打开「文本编辑」，点正文试打。建议确认可以输入后再开启「关闭其他软键盘」。

本版采用临时签名，未经 Apple 公证。请先核对发布页提供的 SHA-256。若系统阻止打开，建议审阅源码后本地构建。无需关闭系统安全防护。

## 使用方式

| 操作 | 方法 |
| --- | --- |
| 显示或收起 | 点按输入框自动弹出。单击程序坞或菜单栏的键盘图标也可切换 |
| 打开菜单 | 右击或长按菜单栏键盘图标 |
| 锁定 | 点锁形按钮，离开输入框后仍保留键盘。解锁后恢复自动收起 |
| 调整标准键盘 | 默认占可用区域的下半屏。拖动靠近屏幕中央一侧的横条，在 30% 至 70% 之间调高或调低。横竖屏分别记忆 |
| 自动避让 | 在标准或分离布局下，输入位置靠下时键盘可吸附到上方 |
| 中文九键 | 用数字对应的拼音字母组输入，例如按 64426 后选择「你好」 |
| 九键转英文 | 点「中/英」，分离或悬浮布局会保留，字母区切到 26 键。看到「英文 · 26 键」提示后可直接输入英文字母。点「EN · 中」返回九键 |
| 输入源 | 点地球键或中/英切换语言。请先在系统中添加中文和英文输入源 |
| 快捷键 | 先点 ⌘、⌥、⌃ 或 ⇧ 再点目标键。双击修饰键可保持，再点解除 |
| 睡眠 | 保存工作后长按月亮键一秒，应用调用 pmset 请求系统睡眠 |

切换九键语言前请先选词，切换会清除未提交的拼音。接入磁吸、蓝牙或 USB 键盘后自动弹出会暂停，仍可手动打开。若误判，可在菜单临时忽略实体键盘。

## 触摸板

![分离键盘与中央触摸板](docs/split.png)

分离模式的中央区域是触摸板。悬浮模式可以点「触摸板」展开，点「仅触摸板」隐藏键区，再点「显示键盘」恢复。拖动工具栏移动窗口，拖动右下角调整大小。

![悬浮九键与附加触摸板](docs/floating.png)

- 单指移动指针，双指滚动。轻点、双指辅助点按和三指拖移会参考系统偏好，菜单可查看检测到的手指数。
- 双指轻点可打开右键菜单。原菜单消失时，Build 11 会尝试临时重绘菜单，再通过辅助功能选择原菜单项。字体、图标和子菜单可能显示异常，部分选择会失败。遇到此问题可改用实体触摸板。
- 当前模拟鼠标和滚动事件，尚未覆盖全部原生触控板手势。自绘菜单、多级菜单、部分网页和编辑器的焦点识别仍需实机验证。

## 权限、隐私与恢复

辅助功能权限用于识别输入区域、发送按键和鼠标事件、操作菜单项。九键词库随包提供，可离线使用。应用在本机保存布局、偏好和诊断状态。关于窗口中的作者链接会在浏览器中打开。

「关闭其他软键盘」仅针对 ErhaiTouchKeyboard 的面板输入源，不卸载原应用，不关闭系统辅助功能键盘。关闭选项或正常退出时尝试恢复原先状态。

回退时先退出应用，将新版移出应用目录，再恢复之前备份的应用。卸载前请关闭登录启动、关闭「关闭其他软键盘」，退出应用并撤销辅助功能权限。

## 从源码构建

在安装 Xcode Command Line Tools 的 Apple Silicon Mac 上，从仓库根目录运行：

```bash
bash Source/fetch_deps.sh   # 首次构建自动下载 librime 1.19.0 与 rime-ice 词库到 ThirdParty/
bash Source/build.sh        # 编译 Rime 九键词库、签名并打包 NotAKeyboard.app
python3 Source/verify.py    # 校验签名与资源完整性
```

`ThirdParty/` 已列入 `.gitignore`，不会提交大体积二进制到仓库。如需生成本机安装的 Apple Installer 包，运行 `bash package.sh`。

## 作者、致谢与开源许可

- 上游原作者：[@Vam-lzy](https://github.com/Vam-lzy) · [Vam-lzy/NotAKeyboard](https://github.com/Vam-lzy/NotAKeyboard)
- 硬件适配项目：[yzddmr6/onepluspad-2pro-macos](https://github.com/yzddmr6/onepluspad-2pro-macos)
- 九键输入引擎：[rime/librime](https://github.com/rime/librime)（BSD-3-Clause）
- 九键现代汉语词库：[iDvel/rime-ice](https://github.com/iDvel/rime-ice)（GPL-3.0）
