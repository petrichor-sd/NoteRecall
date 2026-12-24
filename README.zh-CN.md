# NoteRecall · 随机笔记桌面卡片

[English](README.md) · macOS 14 及以上 · Swift 与 AppKit · [MIT 许可证](LICENSE)

让写过的笔记重新出现在眼前。NoteRecall 每隔 30 分钟在 Mac 桌面展示一篇 Markdown 笔记的摘录。工作窗口会自然盖住卡片。想接着读时，点「打开原文 ↗」就能回到 Obsidian。

[**下载 Mac 通用安装包（DMG）**](https://github.com/petrichor-sd/NoteRecall/releases/download/v0.1.0/NoteRecall-0.1.0-macOS-universal.dmg) · [SHA-256 校验值](https://github.com/petrichor-sd/NoteRecall/releases/download/v0.1.0/SHA256SUMS.txt) · [查看截图](docs/NoteRecall.png)

![NoteRecall 在两篇示例笔记间切换并调整卡片大小](docs/NoteRecall-demo.gif)

## 安装到 Mac

1. 点击上方链接下载通用安装包，适用于运行 macOS 14 及以上版本的 Apple 芯片和 Intel Mac，无需编译。
2. 打开磁盘映像，将 **NoteRecall** 拖到 **Applications（应用程序）** 文件夹，再推出磁盘映像。
3. 从「应用程序」启动 NoteRecall，选择允许展示在桌面上的 Markdown 笔记目录。右键卡片可以更换目录或退出。

**首次打开时**，macOS 可能会拦截应用。此版本仅做了本地签名，没有 Apple 开发者发行签名，也未经过 Apple 公证。确认来源可信后，请参阅 [Apple 官方说明](https://support.apple.com/zh-cn/102445)，也可以按下方步骤自行编译。

## 从源码编译并试用两篇示例

需要安装 Xcode 命令行工具。如果执行 `xcrun --find swiftc` 失败，请先运行 `xcode-select --install`，完成安装后在终端运行以下命令。

```sh
git clone https://github.com/petrichor-sd/NoteRecall.git
cd NoteRecall
make run
```

1. 首次启动时选择项目内的 [Examples](Examples) 文件夹。点「取消」会直接退出。
2. 回到桌面，点卡片右上角的圆形箭头，看看窗边薄荷和步行回家这两篇笔记。
3. 右键卡片，点「选择文件夹…」，用自己的笔记目录替换示例目录。按住 Command 可一次选中多个文件夹。

仅看摘录可以独立使用。要打开原文，请安装 Obsidian，选择已在其中打开过的笔记库或其子目录。示例文件夹默认没有注册为笔记库。

## 日常操作

| 想做什么 | 如何操作 |
| --- | --- |
| 移动卡片 | 拖动卡片正文 |
| 调整大小 | 拖动右下角，或右键选择小号、中号、大号 |
| 换一篇 | 点右上角的圆形箭头 |
| 更换来源或退出 | 右键卡片 |

这是一个独立的桌面应用，运行时没有程序坞图标。如果你是从源码编译的，先退出卡片，再把 `.build/NoteRecall.app` 复制到「应用程序」文件夹，从那里启动。应用不会自行设置开机启动。

## 抽取规则与隐私

- 每次抽取都会扫描所选文件夹和子目录中的 `.md` 文件，跳过隐藏项和符号链接。每轮尽量把可读笔记看完再重复。重启或更换来源会重新洗牌。
- 每篇最多读取开头 128 KiB，按 UTF-8 解析。优先使用笔记开头的标题和摘要字段，其次使用一级标题或文件名，并从正文抽取片段。支持常用 Markdown 和简单的文档属性，复杂格式可能显示不完整。
- 打开原文时按完整路径定位同名笔记。文件移动后请换一篇。如果无法读取任何笔记，应用会在一分钟后重试，请检查下载状态和文件权限。
- **共享屏幕时，别人也可能看到桌面上的摘录。** 请只选择适合展示的文件夹。应用只读笔记，使用本机偏好设置保存文件夹路径、卡片位置和尺寸。程序没有统计上报或联网功能。云盘可能自行下载文件，点击打开原文会把文件路径交给系统中处理 Obsidian 链接的应用。

## 开发与反馈

`make test` 在临时目录中测试，`make build` 为当前 Mac 编译并完成本地签名。无需第三方依赖。

[Inbox.swift](Sources/Inbox.swift) 负责读取、抽取和摘要，[main.swift](Sources/main.swift) 负责卡片、文件夹选择和定时轮换。反馈问题时请附 macOS 版本和能够复现问题的虚构示例，避免公开真实笔记和个人路径。
