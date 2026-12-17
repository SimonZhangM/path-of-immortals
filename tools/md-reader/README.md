# XplorMD

适用于 Windows x64 的本地只读 Markdown 阅读器。[运行 XplorMD](../../output/XplorMD/XplorMD.exe) 时请保留同目录的运行库与 resources 文件夹。可直接拖入文件、使用 Ctrl+O，或将本地 Markdown 路径作为命令行参数传入。不需要运行 Godot 或开发服务器。

- 首次打开时优先显示项目内的《七系功法简明介绍》，独立移走且找不到示例时显示使用说明。之后恢复上次打开的文件。收藏、阅读进度和偏好保存在 Windows 用户目录的 XplorMD 应用数据中。
- Ctrl+O 可多选，也可同时拖入多篇 Markdown。阅读时用 Tab 向右循环切换，Shift+Tab 反向切换。标签太多时可用滚轮横移。相同路径只打开一份，切换保留位置和待确认的修改提示。重新启动仍只恢复上次阅读的文件。
- 右键点击顶部文件名，可以复制包含文件名的完整路径、在文件夹中显示、重命名或关闭。重命名会更改磁盘上的文件名，保留所在目录和扩展名，并同步阅读器的收藏、最近阅读和历史记录。引用原文件名的 Markdown 链接不会自动改写。关闭标签不会删除文件。
- 点击顶部星标加入左侧收藏。鼠标移到右边短线展开目录，图钉可固定。点击标题、页内链接或本地 Markdown 链接跳转，Alt + 左右方向键后退或前进。
- Ctrl+F 查找，Ctrl+B 收起侧栏，Ctrl+加减号改变字号。表格可单独展开，点击本地插图查看原图。网络图片默认不请求，网页链接交给系统浏览器。
- 正文和表格中的插图可用 `<img src="图标.webp" width="32">` 指定预览尺寸。支持 `width`、`height` 属性及行内样式中的像素值或百分比，单独指定宽度时等比缩放。展开表格保留缩略图尺寸，单独打开图片显示原图。
- 当前文档在外部保存后，内容发生变化才会显示提示。「确认刷新」读取磁盘上的最新版本，优先定位原段落，再尝试原章节和滚动位置。暂时读不到文件时保留旧内容，可重试。Ctrl+R 可主动重新读取。
- 使用 Marked 和 DOMPurify 渲染、过滤 Markdown，依赖许可见 app/vendor。支持 GFM 表格、任务列表、代码块、引用和本地插图。未集成数学公式或 Mermaid 绘图引擎。

## 重新生成本机版

在项目根目录运行以下命令，将参数改为本机 Electron 41 Windows x64 发行目录与 rcedit 可执行文件路径。请先关闭待更新的 XplorMD。

~~~powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\md-reader\build.ps1 -ElectronDist "D:\path\to\electron\dist" -RcEdit "D:\path\to\rcedit-x64.exe"
~~~

生成目录为 output/XplorMD。阅读器独立于游戏，构建过程只复制 Electron 发行文件及 app 内的阅读器资源。
