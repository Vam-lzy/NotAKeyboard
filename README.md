# NotAKeyboard

**V0.1 · Build 11 · macOS arm64**

[下载 NotAKeyboard V0.1 · ARM64 版（DMG）](https://github.com/Vam-lzy/NotAKeyboard/releases/download/v0.1/NotAKeyboard-V0.1-arm64.dmg)

> 本版面向 Erhai V0.17 用户。以下图片为布局示意，实际界面以 Build 11 为准。锁屏输入和原生虚拟 HID 触摸板尚未提供。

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
bash Source/build.sh
codesign --verify --deep --strict --verbose=2 NotAKeyboard.app
```

如需生成本机安装的 Apple Installer 包，运行 `bash package.sh`。该脚本调用 macOS 的 pkgbuild，目标目录为 `/Applications`。请避免与用户目录版重复安装。生成的包没有开发者证书签名或公证。

原生窗口、触控和输入逻辑位于 `Source/main.m`，键盘界面与离线词库位于 `Source/Resources`。发布前请在目标平板复核权限、横竖屏高度、右键菜单、语言切换和实体键盘热插拔。

## 作者与致谢

[@Vam-lzy](https://github.com/Vam-lzy) · NotAKeyboard V0.1

感谢 [yzddmr6/onepluspad-2pro-macos](https://github.com/yzddmr6/onepluspad-2pro-macos) 项目。离线词库使用 [jieba](https://github.com/fxsjy/jieba) 与 [pypinyin](https://github.com/mozillazg/python-pinyin)，第三方许可见 [ThirdParty.txt](Source/Resources/ThirdParty.txt)。
