# 项目开发进度 · 苍澜界

> 本文件只保留最近几天的记录，**新条目写在顶部**，每条不超过 6 行：改了什么、怎么验证、未决与下一步；细节放进 `artifacts/` 或对应设计文档再链接。更早的记录已原样按半月归档，见[归档索引](docs/progress-archive/INDEX.md)。

## 项目 Git 同步（2026-12-17）

整理 12 月 11 日以来的地图与演出资源、游戏逻辑和数据、项目工具及测试归档。按约定排除 `output/`，其中三份已追踪文案的本地更新另行保留。
核对远端基线、提交范围、文件体积及文档预算。本次未运行全量游戏回归。

## 世界地图切换 PNG 底图（2026-12-16）

世界地图改用 `assets/map-worldmap.png`，原 WebP 留存，沿用缩放和地点坐标。无损导入含 11 级 mipmap，原尺寸像素与 PNG 一致。
隔离加载青石镇，核对[默认视角](artifacts/worldmap-png-20261216/town.png)和[全图视角](artifacts/worldmap-png-20261216/full.png)的地图边界、地点标记及侧栏。未做鼠标交互测试或打包，无待办。

## 青岚宗静止天空与山雾修正预览（2026-12-16）

独立预览 `ridge.gd` 修复[中下部雾层接缝](artifacts/qinglanzong-water-preview-20261216/ridge-seam1200.png)（左旧右新），扩展[上部山雾](artifacts/qinglanzong-water-preview-20261216/ridge-top.mp4)，保留半速流水。紫色天空范围与动效遮罩无重叠。
隔离核对[全景](artifacts/qinglanzong-water-preview-20261216/ridge-map.mp4)24 秒循环首尾一致，天空和主殿抽样静止，山间雾气变化。未接入游戏或打包，待用户确认。

## 青岚宗云雾亮线修正预览（2026-12-16）

调整全图明亮云层的遮罩过渡，排除飘移采样中的树梢与山石轮廓。保留半速水流，隔离核对[四处同帧对比](artifacts/qinglanzong-water-preview-20261216/banks-compare.mp4)（左旧右新）与[全景](artifacts/qinglanzong-water-preview-20261216/mist-final.mp4)，全景 24 秒循环首尾一致。
正式布局哈希未变，未接入游戏或打包，待用户确认。后续预览入口为 `banks.gd`。

## 世界地图青石镇西侧道路南移（2026-12-16）

[新整图和局部预览](output/imagegen/worldmap-qingshizhen-south-road-20261216/README.md)已另存，移除横穿田地的旧路及小桥，改从大桥东端绕树向南接田间路，经汇流口新桥进镇。
已核对道路衔接、改动范围、尺寸、透明度及下载副本哈希。未替换游戏资源或运行游戏，待审图。

## 全局兽材掉落规则核对（2026-12-16）

对照[兽材索引](docs/怪物百科.md#兽材索引)、20 套敌人配置与[结算逻辑](scripts/map/battle_loot.gd)，核对普通概率、首胜记录、山灵果消耗条件和同场防重。仅答疑，未修改玩法或执行模拟，无待办。

## 青石镇新底图两河汇流预览（2026-12-16）

以新版 PNG 独立渲染[河口近景](artifacts/qingshizhen-confluence-preview-20261216/confluence.mp4)和[全镇](artifacts/qingshizhen-confluence-preview-20261216/town.mp4)。左河从远处经过北桥、水车，汇入镇内来水后向左下流出。
已核对 12 秒循环、12 处水纹方向和 6 处静物，镇内原河段流向数据未变。未接入游戏或打包，等用户确认后同步底图及流向图。

## 青岚宗水流半速与云雾试作（2026-12-16）

独立预览中水流统一减速 50%，保留[近景](artifacts/qinglanzong-water-preview-20261216/falls-half.mp4)及[静云全景](artifacts/qinglanzong-water-preview-20261216/map-half.mp4)，另试作[云雾聚散版](artifacts/qinglanzong-water-preview-20261216/mist.mp4)和[左静右动对照](artifacts/qinglanzong-water-preview-20261216/mist-compare.mp4)。
隔离核对 24 秒 60 帧循环及桥面、楼阁、人物抽样，正式布局哈希未变。未接入游戏、未打包，等用户确认。

## 世界地图青石镇西侧支流与双桥修图（2026-12-16）

[世界地图审阅稿与局部预览](output/imagegen/worldmap-qingshizhen-tributary-20261216/README.md)已交付下载目录。核对两处道路跨河、汇流点、原图尺寸、局部改动范围、透明度及下载哈希。未替换游戏资源或渲染游戏，待审图。

## 青岚宗水流独立预览（2026-12-16）

仅在预览目录制作[四处近景](artifacts/qinglanzong-water-preview-20261216/falls.mp4)和[全景](artifacts/qinglanzong-water-preview-20261216/map.mp4)。原 PNG 缺失，使用 [Godot 已导入纹理的副本](artifacts/qinglanzong-water-preview-20261216/original.png)。隔离核对 12 秒循环、桥面与人物抽样，正式布局哈希不变。
未接入游戏、未跑交互或打包。待用户确认后核对底图来源和版本，再接入。

## 溪源药坡恢复旧版瀑布（2026-12-16）

按用户选择移除落点附加动效，恢复[原水流](docs/map-route-design.md#溪源药坡水流2026-12-16)。着色器与旧版备份 SHA-256 一致，隔离加载[正式场景](artifacts/xiyuanyaopo-impact-20261216/restored.png)，同帧对照旧版像素差为零。未跑交互或打包，无待办。

## 青石镇西南桥两河汇流修图（2026-12-16）

[桥左汇流、左下出图的整图与预览](output/imagegen/qingshizhen-confluence-20261216/README.md)已交付。核对局部变化范围、原图尺寸、透明度及下载副本哈希。未改游戏或运行渲染，待审图后同步水车支流方向和新河口遮罩。

## 溪源药坡瀑布落点修正（2026-12-16）

已修复[主瀑布落水区](docs/map-route-design.md#溪源药坡水流2026-12-16)白沫静纹，保留原画。隔离加载正式场景，核对[落水近景](artifacts/xiyuanyaopo-impact-20261216/impact.mp4)与[完整瀑布](artifacts/xiyuanyaopo-impact-20261216/compare.mp4)（左旧右新）。
六次抽样确认两侧岩石、藤蔓、上游及下方潭面与旧版一致，12 秒循环首尾最大通道差 1/255。未跑交互、全量回归或重新打包，待看实录反馈。

## 青石镇北桥外河面渐弱（2026-12-16）

调整[北桥外远景](docs/map-route-design.md#青石镇河流水面2026-12-16)。隔离渲染[同帧对比](artifacts/qingshizhen-distance-20261216/compare.mp4)（左旧右新）和[游戏全景](artifacts/qingshizhen-distance-20261216/map.mp4)，六次抽样确认桥洞内、水车旁和左下河段像素不变，桥外渐弱，河面近景 12 秒循环首尾一致。
已核对青石河湾共用着色器加载，未跑交互、全量回归或重新打包，无待办。

## 青石河湾三处修图与水流接入（2026-12-16）

底图与审定稿一致，已同步[三处水流及白沫](docs/map-route-design.md#青石河湾水流与瀑布2026-12-16)。隔离加载正式场景，核对[12 秒局部实录](artifacts/qingshihewan-spring-20261216/springs.mp4)中石阶、石台及土径静止，岩缝出水向左下流入瀑布。三处之外的流向数据逐字节不变。
循环首尾最大通道差 1/255，未跑鼠标交互、全量回归或重新打包，无待办。

## 青岚山道溪流与海面接入（2026-12-16）

已接入[西溪与东岸水面](docs/qinglanshandao-map-integration.md)。隔离渲染核对[全景](artifacts/qinglanshandao-water-20261216/map.mp4)、[西溪](artifacts/qinglanshandao-water-20261216/brook.mp4)和[海岸](artifacts/qinglanshandao-water-20261216/coast.mp4)，水流向右下，远海变化弱于近岸，12 秒循环首尾抽样一致。
桥面、船身、栈桥与礁石抽样静止。未跑交互、全量回归或重新导出试玩包，无待办。

## 青石河湾崖边土径与泉口（2026-12-16）

[三处修图合并稿](output/imagegen/river-stairs-20261216/cliff-spring/README.md)已另存下载目录。左边亭子和石阶改为草坡土径，右边岩缝出水。核对框外与前两处像素不变、下载副本一致。未改游戏或运行渲染，确认后再接入并更新水流。

## 青石河湾北岸石阶修图（2026-12-16）

[两处修复合并稿](output/imagegen/river-stairs-20261216/north-bank/README.md)已另存下载目录。核对新增改动限于北岸红框内，楼阁石阶修复保留，下载副本哈希一致。未接入游戏或改动水流，待确认后同步调整两处遮罩。

## 白沙村海面接入（2026-12-16）

已接入[白沙村海面](docs/map-route-design.md#白沙村海面2026-12-16)，并确认河畔稻田、青石镇、青石河湾、叠翠峰、溪源药坡正式布局的水面材质及流向图均可加载。
隔离渲染核对[游戏全景](artifacts/baishacun-sea-20261216/map.mp4)、[海岸近景](artifacts/baishacun-sea-20261216/coast.mp4)与[2K 放大](artifacts/baishacun-sea-20261216/zoom.png)，12 秒循环衔接正常，船身、栈桥与礁石抽样静止。未跑交互、全量回归或重新打包，无待办。

## 青石河湾楼阁石阶修图（2026-12-16）

[移除石阶小瀑布的整图及局部预览](output/imagegen/river-stairs-20261216/README.md)已交付。逐像素核对框外不变，下载副本哈希一致。未替换游戏底图或运行游戏，审图通过后接入时需同步移除该处水流遮罩。

## 十区游戏缩略图统一命名（2026-12-16）

十张游戏源图统一为 `map-worldmap-suolue-区域拼音`，同步世界地点、存档备用配置、叠翠峰支线和测试引用，下载目录未动。
核对哈希、资源 UID、mipmap 和旧路径残留，隔离渲染[世界地图](artifacts/region-art-20261216/renamed-world.png)与[存档列表](artifacts/region-art-20261216/renamed-slots.png)均通过。未跑交互、全量回归或重新打包，无待办。

## 溪源药坡水流接入（2026-12-16）

已接入[主瀑布、清潭和溪道](docs/map-route-design.md#溪源药坡水流2026-12-16)。隔离渲染核对[游戏全景](artifacts/xiyuanyaopo-water-20261216/map.mp4)、[溪流近景](artifacts/xiyuanyaopo-water-20261216/stream.mp4)与[瀑布放大图](artifacts/xiyuanyaopo-water-20261216/fall.png)。水从右上流向左下，近景 12 秒循环首尾一致，桥面与崖壁抽样静止。
未跑鼠标交互、全量回归或重新导出试玩包，无待办。

## 九区缩略图正式替换（2026-12-16）

[九区定稿](output/imagegen/region-thumbnails-20261216/README.md)去掉文件名尾缀，按原路径无损替换 WebP 并重新导入。逐区核对纹理像素、mipmap、[世界地图侧栏](artifacts/region-art-20261216/nine-world.png)及[隔离存档列表](artifacts/region-art-20261216/nine-slots.png)均通过。
未改动真实存档，未跑交互、全量回归或重新打包，无待办。

## 十区域含节点地图导出（2026-12-16）

已将下载目录更新为「各区域地图_含节点」，交付 10 张原尺寸 PNG 和新版[区域总览](output/region-maps-with-nodes-20261216/00_区域地图总览.jpg)。新增河畔稻田，按现名输出溪源药坡。已核对[324 个节点和 364 段路线](output/region-maps-with-nodes-20261216/export-manifest.json)、图像尺寸与全部下载副本哈希。仅导出当前游戏场景，无待办。

## 叠翠峰溪流与双潭接入（2026-12-16）

已接入[溪流与双潭](docs/diecuifeng-map-integration.md#溪流与双潭2026-12-16)。隔离渲染核对[全景](artifacts/diecuifeng-water-20261216/map.mp4)、[近景](artifacts/diecuifeng-water-20261216/pools.mp4)及 [N24 放大图](artifacts/diecuifeng-water-20261216/n24.png)，西溪向右下、南潭向下，近景 12 秒循环首尾一致，桥面与浮叶抽样静止。
未跑交互、全量回归或重新导出试玩包，无待办。

## 青石河湾水流与瀑布接入（2026-12-16）

已接入[主河、分汊和多级瀑布](docs/map-route-design.md#青石河湾水流与瀑布2026-12-16)。隔离渲染核对[游戏全景](artifacts/qingshihewan-water-20261216/map.mp4)、[瀑布及分汊近景](artifacts/qingshihewan-water-20261216/falls.mp4)和[东桥放大图](artifacts/qingshihewan-water-20261216/zoom.png)，流向符合要求，12 秒循环首尾抽样一致。
修复无画面渲染的内置采样器报错，三张水面材质加载通过，镇与稻田修改前后同帧抽样一致。未跑交互、全量回归或重新打包，无待办。

## 青石河湾东桥共线路段（2026-12-16）

调整[桥头至田边岔口](docs/map-route-design.md#青石河湾东南田边出口2026-12-16)曲线，去除重叠虚线和光晕，保留原节点与通行条件。隔离渲染逐像素比对单路与双路显示一致。无画面检查报告着色器采样错误，实际渲染器路网 89 项通过。未测鼠标交互，无待办。

## 青石镇河流转弯动效接入（2026-12-16）

已接入[青石镇水流](docs/map-route-design.md#青石镇河流水面2026-12-16)，沿河向左下，过西南小桥后折向上。隔离渲染核对[全图实录](artifacts/qingshizhen-river-20261216/map.mp4)、[过桥近景](artifacts/qingshizhen-river-20261216/bend.mp4)的方向与循环，以及 [2K 放大](artifacts/qingshizhen-river-20261216/zoom.png)的岸线。
河畔稻田共用代码调整前后同帧抽样像素一致。未跑交互、全量回归或重新打包，无待办。

## 河畔稻田三图接入及九区缩略图候选（2026-12-16）

已核对[区域吊牌](artifacts/region-art-20261216/plaque.png)、[世界地图题字与预览](artifacts/region-art-20261216/world.png)和[隔离存档](artifacts/region-art-20261216/slot.png)的实际渲染，世界定位不变。
[九区候选图](output/imagegen/region-thumbnails-20261216/README.md)已交付下载目录，核对尺寸、哈希及[190 × 105 新旧对照](artifacts/region-art-20261216/comparison.png)。待用户审图并放入 assets 后再接入，未跑交互或全量回归。

## 青石河湾东南出口移位（2026-12-16）

已接入新版底图与[田边双向路线](docs/map-route-design.md#青石河湾东南田边出口2026-12-16)，核对[局部渲染](artifacts/river-east-20261216/east-600.png)。隔离路网 89 项、渲染模式往返 78 项、河湾剧情 286 项通过。旧祠测试补等插图淡出，未改对白或全量回归，无待办。

## 河畔稻田动态河水正式接入（2026-12-16）

按通过的样片接入[区域水流](docs/map-route-design.md#河畔稻田2026-12-16)，原图与路线未改。隔离启动正式场景，核对 35 点和 44 段路线、[1080p 实录](artifacts/paddy-river-live-20261216/map-live.mp4)的流向与循环衔接，以及 [2K 放大 175%](artifacts/paddy-river-live-20261216/zoom.png)的岸线和礁石。
未跑鼠标交互、全量回归或重新导出试玩包，无待办。

## 怪物百科与兽材索引（2026-12-16）

新增[怪物百科](docs/怪物百科.md)，按区域收录野外敌人与试炼木傀，附阵盘物品、地点插图和兽材来源。已在导航 03 与战斗用图目录添加入口。
按主档和事件核对 20 套敌人、53 处遭遇、105 件上阵物品与 60 种兽材。已解析表格、检查 218 处缩略图及全部链接。仅更新文档，未运行游戏或模拟，无待办。

## 青石河湾桥东草地局部改绘（2026-12-16）

已交付[桥东草地局部](output/imagegen/river-bridge-grass-20261216/bridge-grass.png)至下载目录，附[提示词](output/imagegen/river-bridge-grass-20261216/prompt.txt)。目检路口、草地、田栏与光影，核对 1158 × 1359 尺寸和副本哈希。待审图，未替换游戏底图、修改路线或实机验证。

## 区域缩略图辨识度审阅（2026-12-16）

当前未引入四季，缩略图保留区域实景时令。整理[样图色彩与十区构图建议](artifacts/map-thumb-review-20261216/index.html)，河畔稻田[河弯试稿](output/imagegen/hepandaotian-art-20261216/riverbend/README.md)已另存下载目录，待审。
已核对交付哈希、图片链接和[存档列表尺寸对照](artifacts/map-thumb-review-20261216/review.png)。未接入游戏，未运行存读档或交互回归。

## 河畔稻田河水向左流动样片（2026-12-16）

在隔离场景给底图临时挂载水面着色器，按岸线、分汊和礁石计算自右向左的水纹，录制 [河道近景](artifacts/paddy-river-20261216/river.mp4)与 [1080p 地图](artifacts/paddy-river-20261216/map.mp4)。两段均为 12 秒、60 fps，已核对解码、抽帧和主流方向。
原图和正式场景未改，未测交互，待审阅水流速度和亮度。

## 河畔稻田世界地图定位与三张组件（2026-12-16）

世界地图坐标按红点移至 (2196, 1832)，已隔离渲染核对[位置与选中圈](artifacts/hepandaotian-check/world-position.png)。未调整区域路线，未测鼠标操作。
[吊牌、缩略图与金色地名](output/imagegen/hepandaotian-art-20261216/README.md)已交付下载根目录，核对尺寸、透明边界和副本哈希。三图待审，未接入游戏。

## 七系功法书标签配色（2026-12-16）

已接入[七系中栏标签](docs/technique-progress-art-layout.md#七系中栏标签2026-12-16)。按书名核对全部文案，隔离渲染核对 [2K 全部 35 本](artifacts/technique-seven-bars-20261216/all.png)与 [1080p 每系一本](artifacts/technique-seven-bars-20261216/bars-1080.png)，确认 mipmap 和两处分隔点颜色。未测鼠标交互，无待办。

## 遭遇弹窗敌人名称居中（2026-12-16）

[名称布局](docs/map-interaction-design.md#遭遇弹窗敌人名称2026-12-16)已调整，标签、头像与简介位置不变。隔离渲染 20 套敌人，核对 [1080p](artifacts/encounter-name-20261216/1080-detail.png) 和 [2K](artifacts/encounter-name-20261216/1440-detail.png)，可见字形中心偏差均不超过 1 像素。
仅调整布局，未执行鼠标交互或战斗测试，无待办。

## 河畔稻田十处遭遇插图正式接入（2026-12-16）

N26～N35 左栏已改用[地点专图](output/imagegen/战斗用图/遭遇战弹窗/河畔稻田/preview.html)。十张 PNG 与交付副本哈希一致，已启用 mipmap，战场与战斗数据不变。
隔离导入、弹窗渲染 41 项通过，目检[衔铃灵貂](artifacts/paddy-popup-20261216/N26.png)、[守禾翁](artifacts/paddy-popup-20261216/N28.png)、[金穗灵蝗](artifacts/paddy-popup-20261216/N30.png)、[砾背灵蟹](artifacts/paddy-popup-20261216/N35.png)。未跑交互或战斗回归，无待办。

## 河畔稻田遭遇战弹窗插图（2026-12-16）

[十处审阅稿](output/imagegen/战斗用图/遭遇战弹窗/河畔稻田/preview.html)已归档，按物种同步地域副本并交付下载目录。已逐张核对事件节点、灵物、PNG 尺寸、哈希和预览链接。
未修改游戏资源或事件，未运行战斗与交互测试。待审图并收到 assets 就绪通知后替换临时图。

## 金系功法中栏标签（2026-12-16）

已按[金系总纲样式](docs/technique-progress-art-layout.md#金系五本中栏标签2026-12-16)接入五本书。隔离渲染核对 [1080p](artifacts/technique-metal-bar-20261216/bars-1080.png)、[2K](artifacts/technique-metal-bar-20261216/bars-1440.png) 与[庚金真解中栏](artifacts/technique-metal-bar-20261216/overview-1440.png)，确认 mipmap、换书文案与切回木系原标签。未测鼠标交互，待审阅。

## 河畔稻田四种灵物与十处遭遇（2026-12-16）

[接入核对](output/imagegen/战斗用图/地图怪物遭遇战总表.md#稻田接入核对)及[实机图鉴](output/imagegen/战斗用图/制作批次/河畔稻田灵物物品_20261216/preview.html)已更新。守禾翁重绘横盘，新增 23 件阵盘物品和 9 种掉落，制图规范已记录默认脚本校正及 PNG 直用。
隔离环境导入、稻田含战场渲染 177 项、遭遇标签 303 项、功能说明日常 272 项及四敌说明源稿核对通过。未操作真实存档、未做胜率模拟或全回归。
十处地点竖图待画，当前暂用对应横版战场。第三梆用现有钝击音变调，验证了计次与音效事件，未试听。

## 开始菜单 Logo 半速动效接入（2026-12-16）

已按[确认版](docs/game-entry-points.md#开始菜单-logo-水光与金屑2026-12-16)接入实时粒子和反光，调低浪尖与右侧叠加高光。隔离渲染验证入场、隐藏暂停与恢复，核对 [1080p](artifacts/menu-logo-live-20261216/live-menu.png)、[2K](artifacts/menu-logo-live-20261216/live-2k.png) 和 [24 秒实机录制](artifacts/menu-logo-live-20261216/live.mp4)，一轮前后画面像素一致。
未跑交互或全量回归，未重新导出试玩包，无待办。

## 开始菜单 Logo 粒子半速预览（2026-12-16）

蓝色水流和金色粒子降至原速 50%，文字反光与星芒节奏保持。[近景](artifacts/menu-logo-flow-20261216/detail-half.mp4)与[全景](artifacts/menu-logo-flow-20261216/menu-half.mp4)均为 24 秒、60 fps，已核对循环接缝、抽帧与完整解码。仅更新样片，未接入游戏或测试交互，待审阅。

## 开始菜单 Logo 蓝浪与金屑动效提案（2026-12-16）

基于实机截图完成 12 秒 60 fps [菜单全景](artifacts/menu-logo-flow-20261216/menu.mp4)与 [Logo 近景](artifacts/menu-logo-flow-20261216/detail.mp4)，蓝色水光沿浪纹回旋，金屑跟随笔锋。已核对循环接缝、视频解码和抽帧画面。仅供审阅，未接入游戏或测试交互，待确认动效强度。

## 开始菜单左上角大 Logo（2026-12-16）

开始菜单已改用 `UI-game-canglanjie.png`，沿用原位置、尺寸和入场动画。已核对无损导入、mipmap 和实际纹理路径，隔离渲染并目检 [1080p 画面](artifacts/menu-logo-20261216/preview.png)，字形完整，未遮挡题句。未运行交互回归，无待办。

## 七系无字框下载副本缩放（2026-12-16）

下载目录七张 PNG 原位缩至 40%（869 × 290），项目原图保留。已核对尺寸、透明度和写入哈希，抽看金框。未运行游戏，无待办。

## 七系无字容器配色（2026-12-16）

基于金框用[脚本](output/imagegen/ui-gold-bar-20261216/recolor.py)从六张参照图取色，完成[七系无字框](output/imagegen/ui-gold-bar-20261216/preview.png)并复制至下载目录。已目检、逐像素核对内板与透明通道并验证副本哈希。未接入或运行游戏，无待办。

## 手动档 05 开启全功法预览（2026-12-16）

已备份原档，保留预览图，只改测试身份和[全功法预览](docs/technique-progress-art-layout.md#测试档全功法预览2026-12-16)两个标记，实档回读一致。
隔离副本在青岚宗验证七系 35 本、56 个法术页、161 个强化页与普通档限制。河畔稻田 9 张兽材图缺失，验证时仅在进程内临时补位，正常启动仍受影响。按用户要求停止测试，未实测战斗详情。

## 金边长条容器提取（2026-12-16）

已去除文字和两个分隔圆点，保留深蓝底和金边端饰。目检[透明 PNG](output/imagegen/ui-gold-bar-20261216/gold-bar.png)并抽查透明度，留存[提示词](output/imagegen/ui-gold-bar-20261216/prompt.txt)。仅交付素材，未接入或运行游戏，无待办。

## 河畔稻田四灵十二格方案（2026-12-16）

已更新[四盘设计与美术清单](output/imagegen/战斗用图/地图怪物遭遇战总表.md#四种灵物详细设计2026-12-16-待审)，静态核对 23 件物品的坐标、尺寸、资源上限、开场甲与 9 种掉落映射。待审联动和回甲，守禾翁横盘待制。未改已有图片、运行数据或模拟战斗。

## 河畔稻田宝箱境界与灵石核验（2026-12-16）

N01、N02、N04 均已使用[通用境界分档](docs/map-interaction-design.md#青禾原宝箱随境界选品2026-11-19)。隔离验证凡人至筑基共九次领取，覆盖未领升档、物品品级和灵石到账，77 项通过。未改游戏配置、未复测界面，良品丹药仍待补齐。

## 河畔稻田三处宝箱插图接入（2026-12-16）

N01、N02、N04 采用用户放入的开箱图，配套接入闭箱场景及透明箱体共九图。已核对无损导入、mipmap、纹理路径和内框层级，隔离渲染并目检[两阶段对照](artifacts/hepandaotian-check/chest-preview.png)。
预览使用固定示例物品。仅更新美术，未修改奖励或运行交互回归，无待办。

## 河畔稻田四灵物品审阅（2026-12-16）

已记录本批美术确认，按[详细设计](output/imagegen/战斗用图/地图怪物遭遇战总表.md#四种灵物详细设计2026-12-16-待审)核对 20 件阵盘物品和 9 种同名掉落材料。功能及掉落仍待审，未生成物品图、修改运行数据或模拟。

## 河畔稻田四灵确认稿交付（2026-12-16）

已将[标准头像](output/imagegen/战斗用图/制作批次/河畔稻田头像_20261216/preview.html)、[校正阵盘与横版战场](output/imagegen/战斗用图/制作批次/河畔稻田阵盘与战场_20261216/preview.html)各 4 张 PNG 原尺寸复制至下载根目录，12 张 SHA-256 均与源文件一致。仅交付副本，未改游戏资源或运行游戏。

## 楷体字宽可行性（2026-12-16）

核对顶栏与对话字体配置，用本机楷体制作并目检[四档等高字宽对比](artifacts/kaiti-width-20261216/width.png)。仅供选样，未改游戏或运行实机验证，比例和使用范围待定。

## 河畔稻田宝箱审图与全局宝箱类别调整（2026-12-16）

三处宝箱的[九张原稿与提示词](output/imagegen/river-paddies-20261215/chests-20261216/README.md)已整理，缩放副本已放下载根目录。已核对尺寸和透明边界，待审图后接入，未替换游戏图片或做界面回归。
[全局宝箱规则](docs/map-interaction-design.md#青禾原宝箱随境界选品2026-11-19)已更新。隔离 chest_location_pool_tests 404 项通过，含概率、旧档、境界与地图启动。良品丹药待补齐，抽中但不足二选一时保留未领取状态。

## 河畔稻田四灵阵盘与横版战场（2026-12-16）

[审阅页与原画包](output/imagegen/战斗用图/制作批次/河畔稻田阵盘与战场_20261216/preview.html)已整理，保留阵盘原生稿，守禾翁使用用户选定的战场第一稿。
已核对 52 格方格映射、透明外缘、战场尺寸、选稿哈希、压缩包与链接。遮挡仅按截图估算，未接入游戏或模拟。待审阅后按[美术清单](output/imagegen/战斗用图/地图怪物遭遇战总表.md#稻田美术清单)继续。

## 河畔稻田四处弹窗插图接入（2026-12-16）

已接入[林下白穗](artifacts/hepandaotian-check/popup-n03.png)、[东坡岚草](artifacts/hepandaotian-check/popup-n06.png)、[砾岸玉脉](artifacts/hepandaotian-check/popup-n05.png)、[古树荫下](artifacts/hepandaotian-check/popup-n25.png)四张确认稿，休息右栏沿用清潭草岸中图。
已核对下载副本哈希、无损导入、mipmap 和实际纹理路径，隔离渲染并目视四张截图。仅替换美术，未跑交互回归，无待办。

## 河畔稻田西北出口与四张弹窗插图（2026-12-16）

N07 改用朝上箭头，N09 保持朝左。已隔离渲染核对[路线全景](artifacts/hepandaotian-check/routes.png)，未改转场逻辑或复跑交互测试。
完成[白穗花、回岚叶、粗灵玉和古树休息点原图与提示词](output/imagegen/river-paddies-20261215/popups-20261216/README.md)，已目视检查并核对下载副本尺寸。待用户审图后放入 assets 再接入，未替换现有插图。

## 河畔稻田头像与战斗点分布（2026-12-16）

完成[四张头像](output/imagegen/战斗用图/制作批次/河畔稻田头像_20261216/preview.html)，衔铃灵貂改为颈挂铜铃。按用户标注核对[十处战斗点与场景参考](output/imagegen/战斗用图/地图怪物遭遇战总表.md#十处战斗点与场景参考)，同步 T02 与路线说明。
已目检头像，核对原稿哈希、正圆、透明通道、压缩包与节点。头像待审，未改游戏资源、运行配置或模拟战斗。

## 河畔稻田区域接入（2026-12-16）

[路线与接口](docs/map-route-design.md#河畔稻田2026-12-16)已接入，河湾与青石镇改经稻田双向转场，更新世界地图、任务导航、采集统计与相关测试预期。
隔离验证 [地图和事件](artifacts/paddy_smoke.stdout.log) 154 项、[转场往返](artifacts/map_exit_dialog_tests.stdout.log) 78 项通过，已目视[路线全景](artifacts/hepandaotian-check/routes.png)与[游戏画面](artifacts/hepandaotian-check/in-game.png)。未跑全量回归或真实存档。
十处遭遇仅留接口，待绑定灵物。标题暂用文字，配乐和非战斗弹窗插图复用已有资源。

## 河畔稻田四种灵物详案待审（2026-12-16）

在[遭遇战总表](output/imagegen/战斗用图/地图怪物遭遇战总表.md#四种灵物详细设计2026-12-16-待审)细化器官、摆盘、招式、资源循环、掉落与美术清单，补充[第三梆承伤核算](output/imagegen/战斗用图/地图怪物遭遇战总表.md#守禾翁第三梆与炼气一层)，同步 T02。
已静态核对区域配置、四盘占格和上限、材料复用、甲型算式及链接。待审满甲来源、技能与掉落，落点编号待地图定稿。未改运行数据、出图、启动游戏或模拟战斗。

## XplorMD 插图预览尺寸（2026-12-16）

已更新[阅读器](tools/md-reader/README.md)及 Windows 版，正文和表格保留插图宽高，单图查看恢复原始尺寸。
已用隔离 Electron 核对[采集表截图](artifacts/xplormd-preview-20261216/table.png)和[尺寸记录](artifacts/xplormd-preview-20261216/sizes.json)，未重启用户窗口或运行游戏。下次启动生效。

## 采集统计缩略图缩小（2026-12-16）

[采集节点统计](docs/gathering-material-node-census.md)中图片显示面积缩至约原来的三分之一。已核对 22 张图的显示尺寸和路径。纯文档改动，未运行游戏，无待办。

## 采集节点统计补充物品缩略图（2026-12-16）

在[采集节点统计](docs/gathering-material-node-census.md)中嵌入现用药材、矿材及灵石图标。已核对 22 张图片来源、表格列数与 27 个节点链接。纯文档改动，未运行游戏，无待办。

## 药材与矿材采集节点统计（2026-12-16）

新增[采集节点统计](docs/gathering-material-node-census.md)，汇总逐种节点数、地点与事件链接。已交叉核对物品目录、正式地图登记、实际点位及表内合计。纯文档统计，未运行游戏，无待办。

## 河畔稻田四种灵物过渡难度确认（2026-12-16）

已在[原设计稿](output/imagegen/战斗用图/地图怪物遭遇战总表.md#河畔稻田四种灵物提案2026-12-16)更新资源、护甲、胜利奖励及暂拟招式伤害，同步 T02。已对照配置静态核算基础输出，未模拟或改动游戏数据。下一线程细化器官、阵盘、资源循环与掉落。

## 河畔稻田灵物数值定位核对（2026-12-16）

按物种等权对比青石河湾、[稻田草案](output/imagegen/战斗用图/地图怪物遭遇战总表.md#河畔稻田四种灵物提案2026-12-16)与叠翠峰。普通怪气血、基础输出和胜利奖励更接近叠翠峰，守禾翁气血高于护果灵猿。仅静态核算，未模拟战斗，未改草案或游戏。

## 核对现有矿石与法器强化玉料（2026-12-16）

对照[矿石目录](data/maps/minerals.json)、[强化材料](data/maps/enhancement_materials.json)、地图事件、商铺货架及[强化配方](data/equipment/enhancement_recipes.json)，确认现行目录共三种矿石、一种石料和两种玉料。两处灵矿产出直接计入灵石余额。仅核对配置，未运行游戏，无待办。

## 河畔稻田第四稿标准拆分（2026-12-16）

完成[四张高清 PNG 与试拼说明](output/imagegen/river-paddies-20261215/v4-hd-4plus7.5/README.md)，同步[标准拆分约定](docs/image-hd-workflow.md#标准拆分2026-12-16-用户确认)。已核对裁片、色差、重叠位置、预览链接和下载副本哈希。
建议按 2896 × 1629 试拼，树冠和稻田交界仍需蒙版收边。未合并定稿、接入或运行游戏。

## 河畔稻田炼气灵物设计（2026-12-16）

完成[三种普通灵物与一名首领的设计稿](output/imagegen/战斗用图/地图怪物遭遇战总表.md#河畔稻田四种灵物提案2026-12-16)，同步 T02 入口。核对第四稿地貌、现行敌人配置、可复用战斗效果、文档结构与链接。
待审阅外形和机制，数值未经实战验证。未出图、未接入游戏、未运行模拟。

## 任务对白二选一统一为并排小按钮（2026-12-15）

《树下旧凳》《河湾除患》《镇外巡护》接取改用[共用选择行](scripts/map/map_quest_offer_controller.gd)，保留原话、剧情图和暂缓逻辑，保存失败可就地重试。同步[后续任务规范](docs/map-interaction-design.md#任务二选一按钮2026-11-12)。
隔离 Godot 七组专项 593 项通过，核对[古树有图](artifacts/old-bench-20261107/run-2897147/choice.png)和[街口无图](artifacts/river-bounty-20261107/run-4025276/01-street-choice.png)两种布局。修正悬赏测试起点以避开月度巡护提前触发，未改游戏条件。
未跑全量回归，未动真实存档，无待办。

## 河畔稻田底图减路与农田画风规范（2026-12-15）

项目协作规则已引用[区域地图画风规范](docs/regional-map-art-style.md)。沿用[第三稿](output/imagegen/river-paddies-20261215/map-quyu-hepandaotian-v3.png)获认可的配色，[第四稿](output/imagegen/river-paddies-20261215/map-quyu-hepandaotian-v4.png)减少外围支路，保留两处出口与中央通路。
已核对画面、16∶9 原像素视口和下载副本哈希。第四稿待审阅，未接入游戏或测试寻路。

## 河畔稻田底图第二稿（2026-12-15）

[第二稿](output/imagegen/river-paddies-20261215/map-quyu-hepandaotian-v2.png)参照青禾原拉高视角，增加林间、田边和沿河支路。保留第一稿和[绘图记录](output/imagegen/river-paddies-20261215/prompts.txt)。
已核对两处出口、Godot 1664 × 936 视口与下载副本哈希。待审阅，未接入游戏或测试寻路。

## 青石河湾与青石镇之间的稻田区域底图审阅稿（2026-12-15）

完成[河畔稻田暂名稿](output/imagegen/river-paddies-20261215/map-quyu-hepandaotian-v1.png)，保留[生成提示词及取景记录](output/imagegen/river-paddies-20261215/prompts.txt)。核对两处出口、废屋与河岸，Godot 16∶9 视口原像素抽检通过，下载副本哈希一致。
待美术确认。未写入 assets，未新增地图、节点或转场，未做通行测试。

## 青石河湾世界地图定位（2026-12-15）

按红圈调整青石河湾在世界地图上的位置，区域路网和落脚点保持不变。隔离渲染核对了 1080p、2K 各 21 档缩放下的地点、选中圈和当前位置指针，见[2K 局部](artifacts/world-river-20261215/river.png)。未测鼠标交互，无待办。

## 第 5 类外审 5-05 结案（医馆／客栈／食物 ＋ 跨类接缝 ＋ 测试收口）（2026-12-15）

完成[5-05 结案报告](artifacts/review-class5-05-fix/report.md)与[范围化补丁](artifacts/review-class5-05-fix/changes.diff)：修复 A1–A5（9 份脚本，含医馆／客栈视图 `_exit_tree()` 解绑信号、诊治／住宿／食物空态与扣食不变量防护、菜品弹窗离树防崩、客栈吃食判空与长按 ESC 防穿透及贴图守卫），新增[核心回归](tests/clinic_inn_food_505_tests.gd)，并清理 19 份第 5 类非核心测试及 `.gd.uid`（共 38 文件，0 悬空引用）。
隔离沙盒全绿通过 32/32 留存核心套件（8,819 断言，0 失败）、2 项 Python 文案／费用核对与 3 场景无头启动（0 脚本错误），白名单清理临时测试档；未跑其他大类回归。
**第 5 类正式结案**；待用户选定下一复审大类（第 1、4 或 7 类）。

## 青禾原支线《花钱买谷》接入（2026-12-15）

[支线九](docs/序章任务/01_序章任务正文.md#支线九-花钱买谷)已接入初遇、田畔观察、两种试买、两朵凝露花谢礼及再次入图后的主动重访。同步[六张 PNG 和绘图记录](output/imagegen/人物与剧情图片/花钱买谷_20261215/README.md)，下载副本与游戏文件一致。
隔离 Godot [支线专项](tests/grain_for_flowers_tests.gd) 107 项、目标可用性 106 项、任务框架 72 项通过。实景见[院前](artifacts/grain-for-flowers-20261215/run-2345585/yard.png)、[任务页](artifacts/grain-for-flowers-20261215/run-2345585/task.png)、[试买](artifacts/grain-for-flowers-20261215/run-2345585/trial.png)、[领奖](artifacts/grain-for-flowers-20261215/run-2345585/receipt.png)。
已核对文稿、奖励、链接和资源导入。未跑全量回归，未改玩家存档，无待办。

## 第 5 类外审 5-04（符箓／消耗品规则、配方说明与基线非绿治理）修复与验证（2026-12-15）

完成[5-04 留档](artifacts/review-class5-04-fix/report.md)与[范围化补丁](artifacts/review-class5-04-fix/changes.diff)：修复 A1–A3（`TalismanRules` 空态与数据驱动上限、`ConsumableDescription` 安全取值、`build_resource_costs.py` 兼容符箓并增 `--check`）；按 B1/B2 同步 `equipment_revision_tests.gd` 现行钝击无甲倍率、登记过时迁移测 `fanpin_enhancement_completion_tests.gd` 待 `5-05` 清理，并为 4 件扩展护具补齐强化面板「触发间隔（秒）」预览，新增[核心回归](tests/talisman_consumable_504_tests.gd)。
隔离验证 2 项 Python 核对（220 项说明与 153 项费用）及 9/9 Godot 套件（3,976 断言，含 `talisman_enhancement_ui` 51.1s 110/110）全绿通过；未跑无关大类回归。
待用户指令推进 `5-05`（医馆／客栈付费消费 ＋ Layer 2 跨类接缝 ＋ 第 5 类测试收口）Step 1。

## 第 5 类外审 5-03（装备与符箓强化核心、事务与 UI）修复与验证（2026-12-15）

完成[5-03 留档](artifacts/review-class5-03-fix/report.md)与[范围化补丁](artifacts/review-class5-03-fix/changes.diff)：修复 A1–A6 与 B1（8 份脚本，含配置／越界／空态／负阶防护、事务扣料不变量拦截、满阶普通装备统一显示「无需材料」、离树动画防崩、Tween 清理、长按 ESC 防穿透及异步回调判活），新增[核心回归](tests/enhancement_core_503_tests.gd)。
隔离沙盒通过新建 47 断言（0 错）、6 个既有强化套件（1,886 断言）及青石镇／青岚宗无头启动；`sect_enhancement_tests.gd` 616/617 通过（唯一失败 `qingshizhen actual map loads` 系并发线程 `grain_for_flowers.json` 缺 `ui-portrait-npc-luoqiuniang.png`，未越界修改）。
4 件扩展护具 `equipment_rules.icd` 与说明出入、3 项基线非绿留待 `5-04` 处理；待用户指令推进 `5-04` Step 1。

## 第 5 类外审 5-02（炼丹系统）修复与验证（2026-12-15）

完成[5-02 留档](artifacts/review-class5-02-fix/report.md)与[范围化补丁](artifacts/review-class5-02-fix/changes.diff)：修复 A1–A4（4 份脚本，含选方弹窗 `_exit_tree()` 解绑信号与空态防护、面板 `show_result` 防半写及正则缓存、炼丹事务扣料不变量拦截与边界守卫、标签空字体及小尺寸切角防护），新增[核心回归](tests/alchemy_core_502_tests.gd)。
独立沙盒跑通 10/10 炼丹套件（含新增 53 断言，0 失败）与青石镇无头启动（0 脚本错误），白名单清理临时测试档；未跑无关大类回归，既有炼丹测试精简留待 `5-05` 统一评估。
待用户指令推进 `5-03`（装备与符箓强化）Step 1 审查。

## 青禾原《花钱买谷》原稿修订（2026-12-15）

已在[原稿第七节](docs/序章任务/03_储备与候选任务.md#七-青禾原候选-花钱买谷)补齐红绒与放花线索、两种试买和重访闲聊，同步观察追踪、领奖与配图说明。通读并核对九项结构、分支顺序、总览入口和 8 个链接，待复阅。未接入游戏、未出图、未运行 Godot。

## 青禾原《花钱买谷》候选稿审阅（2026-12-15）

核对[候选稿](docs/序章任务/03_储备与候选任务.md#七-青禾原候选-花钱买谷)、小院至田畔实景、药材与领奖规则。建议补足红绒线索及灰喜鹊放花动作，区分 N17 观察与采药追踪，去掉满袋需回院续领的假设。待确认，未改原稿或游戏，未运行 Godot。

## 青禾原支线《花钱买谷》设计稿（2026-12-15）

补充[九要素候选稿](docs/序章任务/03_储备与候选任务.md#七-青禾原候选-花钱买谷)和序章总览入口。已核对节点、原采药事件、奖励物品及文档链接。
待审阅，未接入游戏、未出图，未运行 Godot。

## 《潮声归处》突破目标按修为进度显示（2026-12-15）

按[任务面板规则](docs/task-panel-design.md)调整任务详情与追踪栏，修为满后才显示回家突破。隔离验证目标与准备剧情共 73 项通过，已核对[修为未满](artifacts/homecoming-preparation-20261106/run-2308847/cultivation-before-breakthrough.png)和[修为圆满](artifacts/homecoming-preparation-20261106/run-2308847/breakthrough-ready.png)的任务面板。未改玩家存档，未跑全量回归。

## 青禾原花篱小院与田畔草丛直连（2026-12-15）

新增[双向路线 R31](docs/qingheyuan-map-integration.md#花篱小院至田畔草丛2026-12-15)，同步路线源数据、生成器及双向寻路测试。
Godot 区域路线 82 项、专项 10 项均通过，已核对实景与双向直达。未跑全量回归，无待办。

## 任务追踪栏定位图标核对（2026-12-15）

静态核对[追踪卡片](scripts/map/map_task_tracker.gd)与 10 月 31 日排版记录，确认每张追踪卡共用一枚定位图标。未改游戏、未运行 Godot，无待办。

## 专属宝箱炼气后转入通用奖池（2026-12-15）

已按[三处宝箱规则](docs/map-interaction-design.md#青禾原宝箱随境界选品2026-11-19)调整境界、选池、开箱说明及旧选项重验。隔离 Godot 奖池专项 327 项、各类抽取与灵石专项 134 项通过，含两地启动、升境前后重开、领取、重载与 40 日刷新。
未跑鼠标或全量回归，未动真实存档。结丹及以上独立奖励仍待定。

## 指定类别宝箱节点核对（2026-12-15）

按实际地图绑定和 point_id 更正[宝箱说明](docs/map-interaction-design.md#青禾原宝箱随境界选品2026-11-19)中的河湾节点编号。仅核对配置，未改游戏或运行测试。

## 第 5 类外审 5-01（商铺／定价／月库／交易交互）修复与验证（2026-12-15）

完成[5-01 留档](artifacts/review-class5-01-fix/report.md)与[范围化补丁](artifacts/review-class5-01-fix/changes.diff)：修复 A1–A5（5 份脚本，含月库功法幂等与缺键保护、`MapShopDialog` 离树解绑／`busy` 锁交谈页签／买卖切页复位丹药筛选与陈旧 `storage_id` 防护、`MapScreen` 商铺判空及 `_round_ratio` 零分母守卫），新增[核心回归](tests/shop_trade_stock_501_tests.gd)。
独立沙盒跑通 15/15 商铺与定价套件（含新增 32 断言，0 失败）与 3 场景无头启动（0 脚本错误）；过时微测 `shop_quantity_town_tests.gd` 登记至 `5-05` 清理，未跑无关大类回归。
待用户指令推进 `5-02`（炼丹系统）Step 1 审查。

## 两地宝箱境界分档与全图奖池（2026-12-15）

已接入[白沙村和青禾原五箱随境界选品、通用奖池调整](docs/map-interaction-design.md#青禾原宝箱随境界选品2026-11-19)。隔离 Godot 奖池专项 234 项及两地启动、升境换档、重载、领取和冷却 55 项通过。未跑鼠标或全量回归。
本轮开放至筑基。结丹及以上的独立奖励档和仙品另定。

## 青禾原和白沙村宝箱核对（2026-12-15）

静态核对两地地图事件、[共用奖池](data/maps/chest_pools.json)、物品目录及开箱和领取逻辑，确认五处箱子的境界分档、选项、灵石及刷新规则。未修改游戏或存档，未运行游戏，无待确认项。

## 四地战胜历练和炼气晋升奖励（2026-12-15）

更新[野外胜利历练](docs/01_核心定案_七系功法与战斗规则.md#野外胜利历练)，两个突破入口与通用升层结算接入[晋升历练](docs/cultivation-runtime-2026-10-19.md#晋升历练)。未改修为与掉落，不追补旧档。
静态核对 15 种敌人、43 处遭遇及试炼木傀。隔离 Godot 升层、战斗加成与突破保存专项共 113 项通过，含连升、超时、写盘重试和重载。未跑全量回归，无待确认项。

## 青岚宗区域整图 V2（2026-12-15）

沿用 V1 布局，参考青石镇和青石河湾重绘 [V2 整图与对照页](output/imagegen/qinglanzong-river-style-20261215/compare-v2.html)。交付 1448 × 1086 PNG，按 V1 尺寸比较平均 HSV 饱和度从 32.4% 提至 40.6%，略高于试定范围。
已目检整图并核对下载副本哈希、对照页脚本和资源路径。待审稿，未拆分、接入或运行游戏。

## 敌人战胜历练核对（2026-12-15）

对照四地遭遇点、15套野外敌人和试炼木傀配置，静态核对胜利历练、重复击败及成就加成余数结算。未改游戏数据，未运行游戏，无待确认项。

## 青岚宗整稿配色复核（2026-12-15）

同宽对照青岚宗 V1 整稿、现用合图、青石镇、长青峰与青石河湾，目检并抽样比较广场、人物和植被。建议参考青石镇加强人物与背景的区分，保留远山云雾层次，尚未定稿。仅评估，未改图或运行游戏。

## 青岚宗其余六峰换图接入（2026-12-15）

完成[六峰底图和 30 块铭牌定位](docs/qinglanzong-peak-views.md)，标题、介绍、返回区与新版长青峰对齐。[1080p 实景](artifacts/qinglan-six-peaks-20261215/index.html)已目视检查，隔离 Godot 235 项检查通过，含 1080p 和 2K 原图显示、720p 边框范围及游览计数。
未改见闻或节点绑定，未跑鼠标与全量回归。七峰 PNG 已齐。

## 云篆峰局部图修复（2026-12-15）

仅处理所附局部图，移除紫幡下、右侧平台两人及红框，另存下载目录 yunzhuanfeng-detail-repair.png。已目检两处并校验 PNG 和副本哈希，未替换整峰底图，未运行游戏。

## 青岚宗其余六峰底图重绘（2026-12-15）

按青石河湾与新版长青峰画风完成六张 1672 × 941 PNG，碧澜峰采用近景附件重绘的 V2，其余为 V1。已复制到下载目录，可在[七峰对照页](output/imagegen/qinglanzong-peaks-river-style-20261215/compare.html)查看。
已目检成图，核对原图、生成稿和对应副本哈希，检查对照页资源路径与脚本语法。待审图，未拆分、调整铭牌、替换游戏资源或运行游戏。

## 长青峰新图与铭牌定位（2026-12-15）

N22 [新版峰口](docs/qinglanzong-peak-views.md#长青峰新版2026-12-15)已按可见区居中，重排六块铭牌及标题、介绍和返回区。隔离 Godot 运行 54 项检查通过，1080p、2K 实测 1:1，720p 完整显示金框，切换至碧澜峰时恢复原布局。
未改见闻正文与玩法，未跑鼠标或全量回归。其余六峰待各自换图。

## 第 3 类外审 3-05 与「存档、读档与地图切换」整类结案（2026-12-15）

完成[3-05 结案留档](artifacts/review-class3-05-fix/report.md)与[范围化补丁](artifacts/review-class3-05-fix/changes.diff)：修复 A1–A8（含 NPC 对白改键漏网、`SettingsPanel` 重入／录键复位、诊断错误递归熔断、`CursorManager` `reparent` 重复绑定、Layer 2 `settings_changed` 离树解绑等）与 3 份设置／系统菜单测试夹具，新增[核心回归](tests/settings_diagnostics_305_tests.gd)，并按依赖扫描清理 37 份非核心测试＋`.gd.uid`（0 断链、0 孤立 `.uid`）。
干净沙盒终验第 3 类全部 24 份保留核心套（2,269 断言 0 失败）＋ 外部子测试 `help_manual_tests.gd`（24 断言 0 失败）＋ 5 场景无头启动（0 脚本错误）全绿；未跑无关大类回归与图形 `-Render` 检查。
第 3 类全类结案，下一步待用户从余下 4 类（第 1 战斗／第 4 功法修炼／第 5 交易炼丹强化／第 7 剧情文案）择定下一复审大类。

## 七峰换图前铭牌定位（2026-12-15）

已保存[七峰相对坐标、各峰实景与换图说明](docs/qinglanzong-peak-views.md)。隔离 Godot 1080p 渲染七峰并目视复核，36 块牌面中心与配置、点击区相符，坐标快照、底图哈希及链接核对通过。
未改资源或游戏逻辑，未测试鼠标。后续按每张新图的尺寸和实际构图单独对齐。

## 新线程进度核对（2026-12-15）

核对启动入口、路线图总表、3-04 报告与工作区，未改游戏或设计，未启动 Godot。文档体积检查通过，下一步待指定任务。
入口 00 与路线图 02 的部分外审清单已过时，第 5 类以本页 12 月 12 日结案记录为准。顶栏头像的验收截图缺失，原因见 [3-04 清理记录](artifacts/review-class3-04-fix/report.md)。

## 长青峰无界面底图 V1（2026-12-15）

按用户提供的 2787 × 1568 原稿布局，参考青石河湾画风重绘 1672 × 941 PNG，附[原图与新稿对照](output/imagegen/changqingfeng-river-style-20261215/compare.html)。已目视核对场景和人物、校验下载副本哈希及对照页链接与脚本语法。
仅交付干净底图，未拆分、替换游戏资源或测试交互，待审阅。

## 第 3 类外审 3-04（开始菜单／创角／开场／加载页）修复与验证（2026-12-15）

完成[3-04 留档](artifacts/review-class3-04-fix/report.md)与[范围化补丁](artifacts/review-class3-04-fix/changes.diff)：按已批方案修复 A1–A7（12 份 `scripts/entry/` 脚本，含无头跨场截帧、`EntryMusic` 淡出恢复竞态、`CharacterPreparation` 创角重入与 `GameLoadingOverlay` 淡出复用等）、B1（`unified_startup_tests.gd` 真实领悟功法书）并新增[核心回归](tests/entry_flow_creation_304_tests.gd)。
干净沙盒跑通 12/12 无头套件（567 断言 0 失败，基线 3 项非绿全部转绿）与 5 场景无头启动（0 脚本错误），未跑 `-Render`/过时 `entry_music_lifecycle_tests.gd` 与无关大类回归。
待用户指令后推进 `3-05`（系统设置／运行诊断＋Layer 2 跨类接缝总核＋第 3 类全量测试极简收口）。

## 地图顶栏主角头像上移（2026-12-15）

调整[左上角头像与框](docs/map-status-header-design.md#左上角主角头像2026-12-15)。1080p 和 2K 隔离渲染核对[六境头像框](artifacts/header-lift-20261215/ranks-1440.png)，均同心且顶部装饰完整。未测鼠标交互，无待办。

## 青岚宗区域底图接入（2026-12-15）

区域场景与主线四地点图已使用[新 PNG](docs/qinglanzong-map-integration.md)，保留原坐标及 WebP。隔离运行 Godot，通过地图启动、纹理与 mipmap、31 点 33 线、镜头边界检查，已核对[实景](artifacts/qinglanzong-png-20261215/qinglanzong-game.png)与[全图](artifacts/qinglanzong-png-20261215/qinglanzong-layout.png)。
少数原路线穿过新图屋檐与树冠，未改线，未测行走与剧情。生成脚本的背景输出已与场景一致，脚本原缺 N31 木傀路牌，本次保留现有场景中的路牌，后续整图重建前需补齐。

## 青岚宗 V1 四块＋7.5% 高清重绘（2026-12-15）

完成[四块高清 PNG 与拼放说明](output/imagegen/qinglanzong-river-style-20261215/v1-hd-4plus7.5/README.md)，按旧版高清底图恢复人物动作，附[八处局部对照与试拼](output/imagegen/qinglanzong-river-style-20261215/v1-hd-4plus7.5/preview.html)。已核对参考裁片、采用稿与下载副本哈希、重叠位置和色差。
左下稍亮，交界人物和旗纹需手工选边。未合并定稿、替换游戏资源或运行游戏场景。

## 女主凡人站立循环上跳修复（2026-12-15）

重排[站立精灵图和末段帧序](docs/map-player-design.md#女主凡人站立循环2026-12-15)。用 Godot 按青石河湾默认镜头的 1080p、2K 比例及放大比例逐帧渲染，原版 1080p 循环处约上跳 0.5 像素，新版三组首尾像素完全一致，已复查相邻帧。[放大对照，左旧右新](artifacts/female-idle-loop-20261215/comparison.webp)。未跑全量回归，无待办。

## 地图对白继续箭头呼吸（2026-12-15）

通用对白右侧箭头增加原位明暗呼吸。隔离渲染「铺里要补的药……」对应对白，检查完整周期、换句、整框透明度、暂停与重开，见[五帧采样](artifacts/dialogue-arrow-20261215/pulse.png)。未跑鼠标交互与全量回归，无待办。

## 医馆赠盘时的瀑布线索（2026-12-15）

沈砚舟改以自己听水静心的经历暗示石台位置，保留首次引气的叮嘱。已同步序章正文，静态核对对白、说话人、赠盘时机与解锁提示，未运行游戏。

## 跨图自动存档与路牌动效互换（2026-12-15）

[02 自动档](docs/game-entry-points.md#快速与跨图自动存档2026-12-15)只在跨图到达时更新，保留 01 快速档和独立开关，更新悬浮说明、空档及设置，移除定时间隔。[路牌](docs/map-interaction-design.md#青石河湾路标动效2026-09-30第二版)改为六边形图标明暗呼吸、圆形整牌浮动。
隔离运行到达提交及失败回滚 105 项、青石镇至河湾实际转场及动效抽查 31 项，均通过。未跑全量回归或画面渲染，未改玩家存档。

## 战斗初始行囊缩小（2026-12-15）

调整[初始行囊战斗布局](docs/board-layout-authoring.md#战斗初始行囊2026-12-15)。临时测试档按参考图放置五件物品，核对[1080p](artifacts/bag-resize-20261215/bag-1080.png)和[2K](artifacts/bag-resize-20261215/bag-1440.png)的可见中心、九格位置、物品及扫光。未测鼠标交互或完整回归，无待办。

## 青岚宗河湾画风整图审阅稿（2026-12-15）

按现用青岚宗布局和青石河湾画风重绘 [V1 整图及对照页](output/imagegen/qinglanzong-river-style-20261215/compare.html)，1446 × 1087 PNG 已复制至下载目录并核对哈希。
隔离渲染[原布局 31 点 33 线](artifacts/qinglanzong-river-style-20261215/route-v1.png)，主殿、考核台、桥头基本对齐，部分路线与树冠、屋檐重叠。未测试行走，未拆分或替换游戏资源，待审阅。

## 青石河湾岭北连路（2026-12-15）

按附图新增[两个普通节点及双向连路](docs/map-route-design.md#青石河湾岭北连路2026-12-15)，保留原有两侧曲线形状。
隔离验证地图启动、六组寻路与到达，已核对[局部实景](artifacts/river-ridge-20261215/ridge.png)。区域路线专项 80 项通过，未跑完整回归，无待决。

## 战斗计时器数字基线固定（2026-12-15）

计时数字以 `00.00` 固定基线，消除「1」出现或消失时整串数字的 0.5 设计像素跳动。保留百分秒和跨分钟排版。
[旧版与新版对照](artifacts/timer-steady-20261215/prefix-comparison.png)复现 2K 下 `02.20 → 02.21 → 02.22` 的「02.」下移 1px 又回弹。修复后两档分辨率各 100 个百分秒及 2K 正常播放 60 帧的「02.」像素一致。临时对照脚本退出有 2 个 ObjectDB 实例清理警告。
隔离木傀场景核对 [1080p](artifacts/timer-steady-20261215/samples-1080.png) 与 [2K](artifacts/timer-steady-20261215/samples-1440.png)，每种分辨率 400 组布局和换数字时不变区域的像素比对通过，含跨分钟及归零。未测鼠标交互和完整回归，无待办。

## 遭遇战同步淡出与半速数字（2026-12-15）

按[战斗转场规则](docs/map-interaction-design.md#战斗期间保留原地图2026-11-01)同步关闭弹窗。半速数字 8 号改为 9 号并上移 2px，已核对[1080p](artifacts/encounter-fade-20261215/speed-1080.png)及[2K](artifacts/encounter-fade-20261215/speed-1440.png)。
无名旧祠隔离渲染模拟前台焦点，入战与返图 11 项通过，淡出 30 帧均同步，四层同帧隐藏。未跑鼠标交互或完整回归，无待办。

## 第 3 类代码复查 3-03 跨图转场、世界地图与快捷栏修复（2026-12-15）

完成 `3-03` 修复（[3-03 留档](artifacts/review-class3-03-fix/report.md)）：`MapPresentation` 补淡出取消唤醒信号、空歌单终态与树外守卫，`MapScreen`/`MapTransfer` 补离图纯视图弹窗拦截与重入/回滚判空，`MapSessionStart` 补配置容错与默认图免重载，世界地图/侧栏/目录补信号解绑、防除零与静态缓存，`MapShortcutState`/`Bar`/`Button` 杜绝未解锁幽灵红点并补空键防护，`WorldCalendar`/`MapTravelState`/`MapRoutePoint` 补负数与零值边界。
新增核心回归 `tests/map_navigation_world_303_tests.gd`（34/34）；隔离沙盒复验全部 15 套 `3-03` 套件（含基线 `illustrated_resume` 57/57、`map_location_resume` 109/109 全部转绿，总计 1,657 项断言）与 4 场景无头启动均 0 失败，沙盒与临时产物已清理。
`-Render` 帧观测测试 `shortcut_exit_sync_tests.gd` 登记待 `3-05` 统一收口；未跑非本单元套件。待指令推进 `3-04`（统一入口、开始菜单、正式创角、开场剧情与加载画面）。

## 叠翠峰和青岚山道 PNG 底图接入（2026-12-15）

按[地图编辑指南](docs/map-editing-guide.md)替换两地底图，同步青岚山门任务地点图。保留原路网、世界地图预览及旧 WebP。
隔离导入、1080p 场景加载、mipmap 与镜头边界检查通过。核对[叠翠峰 35 点 37 线](artifacts/mountain-png-20261215/diecuifeng-layout.png)和[青岚山道 36 点 37 线](artifacts/mountain-png-20261215/qinglanshandao-layout.png)，少数路段仍穿过树冠。未测行走交互。

## 青岚山道 V1 四块＋10% 高清重绘（2026-12-15）

基于确认的整图完成[四张高清 PNG 和拼放说明](output/imagegen/qinglanshandao-river-style-20261215/v1-hd-4plus10/README.md)，逐像素核对裁片并试拼，已核验色差及下载副本哈希。整体稍鲜艳，上下排约差 5–6 px，待手工拼合。未替换游戏底图或运行游戏。

## 功法页开始与取消修行（2026-12-15）

- [左栏修行按钮](docs/map-inventory-design.md#功法典籍主修入口与书卡标记2026-12-02设计)支持再次点击取消，单本功法也可清空主修并保存。
- 隔离渲染 `primary_book_practice_tests` 79 项通过，覆盖单本切换、存档失败回滚、主修更换、战斗只读与胜场修炼度。[开始](artifacts/primary-book-start.png)和[取消后](artifacts/primary-book-cancelled.png)截图哈希一致，[修行中](artifacts/primary-book-active.png)为金底黑字。未跑完整回归，无待决。

## 青岚山道河湾画风整图审阅稿（2026-12-15）

- 以现用青岚山道布局和青石河湾画风重绘一张 1672 × 941 PNG，已复制至下载目录并校验哈希。[原图与新图对照](output/imagegen/qinglanshandao-river-style-20261215/compare.html)
- Godot 隔离渲染[36 点 37 线路网](artifacts/qinglanshandao-river-style-20261215/route-v1.png)，山门、石桥、码头和洞口基本对齐，中央岔路和洞西支路局部叠到树冠。未测行走交互，未拆分或替换游戏资源，待审阅。

## 功法书悬浮说明与领悟确认（2026-12-15）

- 按[储物袋领悟交互](docs/map-inventory-design.md#储物袋领悟功法2026-12-15)区分未领悟和已入门状态，更新共用确认弹窗。
- 隔离实测 `sect_book_stock_tests` 214 项与 `technique_item_tooltip_tests` 520 项通过。已核对[常态](artifacts/sect-books-20261215/book-locked.png)、[悬浮](artifacts/sect-books-20261215/book-hover.png)、[确认](artifacts/sect-books-20261215/admission.png)和[领悟后](artifacts/sect-books-20261215/book-admitted.png)。未跑完整回归，无待决。

## 叠翠峰 v1 四块＋10% 高清重绘（2026-12-15）

已按确认后的新版整图完成[四张高清 PNG 和拼放说明](output/imagegen/diecuifeng-river-style-20261215/v1-hd-4plus10/README.md)。核对了裁片像素、试拼接缝、色彩和下载副本哈希。上下两排局部需对齐，待手工合并。未更换游戏底图或运行游戏。

## 青石镇功法货架与首次领悟（2026-12-15）

- 接入[七系月度货架与玉料迁移](docs/map-interaction-design.md#青石镇宗门商铺功法货架2026-12-15)和[储物袋领悟](docs/map-inventory-design.md#储物袋领悟功法2026-12-15)，快捷入口、详情和书目统一读取领悟记录。
- 隔离存档下 10 组相关检查共 1871 项通过，含购书、跨月、右键领悟、取消、扣费、回滚、读档、G 键和战斗详情。已核对 [1920×1080 实机截图](artifacts/sect-books-20261215/admission.png)。
- 未运行完整回归，未改动玩家存档。木系和土系沿用现有正式书名，后续若更名需同步书目和美术。

## 叠翠峰按青石河湾画风重绘整图（2026-12-15）

[新旧图对照](output/imagegen/diecuifeng-river-style-20261215/compare.html)及 1672 × 941 PNG 已完成，已核对下载副本哈希。用实际场景的 35 个节点、37 段路线隔离渲染[叠图](artifacts/diecuifeng-river-style-20261215/route-v1.png)，核对出口、双鹿草地和石板桥。古树及南部林间有路线经过树冠。未测行走，未拆分或替换底图，待用户审图。

## 第 3 类代码复查 3-02 快存策略与存档浏览器修复（2026-12-15）

完成 `3-02` 修复（[3-02 留档](artifacts/review-class3-02-fix/report.md)）：`SaveCheckpoints` 快存／定时档／`pending_quick` 接入游玩时长成就对账与规范路径补写，`MenuBlackTransition`/`EntryPreview._load_game` 补无头帧等待守卫，`MapScreen.can_save_timed_checkpoint` 拦截纯视图弹窗，`MapSaveBrowserController`/`SaveBrowser` 补并发重入、确认框、信号解绑与路径规范化，并修复 `MapSystemMenuController._leave()` 退主菜单失败回滚时提前清掉 `pending_quick` 的缺陷。
新增核心回归 `tests/save_checkpoints_browser_302_tests.gd`（28/28）；隔离沙盒复验 10 套 `3-02` 相关套件（含基线 4 套失败／超时集成测试全部转绿，共 384+ 项断言）与 4 场景无头启动全部 0 失败，临时产物已清理。
架构前旧测试 `save_browser_tests.gd` 按确认登记待 `3-05` 统一收口；未跑非本单元套件。待指令推进 `3-03`（跨图提交、转场加载、地图移动／世界地图、日历与快捷栏）。

## 青禾原、白沙村 PNG 底图接入（2026-12-15）

两处区域地图换用用户提供的 PNG，按[地图编辑指南](docs/map-editing-guide.md)保留原路网坐标，白沙村任务地点图同步更新。未改世界地图预览或删除原 WebP。
隔离导入与 1080p 实景、边界和路网核对通过，见[青禾原](artifacts/regional-png-20261215/qingheyuan-layout.png)和[白沙村](artifacts/regional-png-20261215/baishacun-layout.png)。未跑行走及任务流程，无待决。

## 溪源药坡与青石河湾画风评估（2026-12-15）

核对现用底图与场景引用，对照[全图及树冠、岩壁、瀑布局部](artifacts/xiyuanyaopo-style-20261215/compare.html)。差异主要集中于亮叶和岩面，用户确认保留药坡现稿。仅作视觉评估，未生成、拆分或替换图片，未运行游戏。

## 白沙村 v1 四块＋10% 高清重绘（2026-12-15）

以确认后的河湾画风整图完成[四块 PNG、拼放说明及提示词](output/imagegen/baishacun-river-style-20261215/v1-hd-4plus10/README.md)。已核对原裁片、试拼色彩与重叠区、下载副本哈希。上下两排局部需对齐，待手工拼合。未替换游戏资源或运行游戏。

## 仓储、功法、任务左栏对齐储物袋（2026-12-15）

四页共用底框分隔线与框外返回按钮，功法主修按钮上移至框内。1080p／2K 隔离渲染核对四页底框、菱形和按钮坐标，含两条仓储记录，见[2K 并排图](artifacts/shared-footer-20261215/footer-2560.png)。未测鼠标交互，无待办。

## 储物袋返回游历按钮微调（2026-12-15）

按钮上移 1 个设计像素。已在 1080p 和 2K 隔离渲染中核对金框下沿和分隔线坐标，未测交互，无待办。

## 储物袋左栏收边与两行提示（2026-12-15）

按[储物袋左栏布局](docs/map-inventory-design.md#储物袋左栏底部与快捷阵型提示2026-12-15)调整底框、返回按钮和空阵型提示。隔离渲染核对[1080p](artifacts/bag-footer-20261215/footer-1920.png)及[2K](artifacts/bag-footer-20261215/footer-2560.png)的底边坐标和文字显示。仅作视觉验证，未测交互，无待办。

## 白沙村按青石河湾画风重绘整图（2026-12-15）

[原图与重绘稿对照](output/imagegen/baishacun-river-style-20261215/compare.html)已完成，1672 × 941 PNG 已复制至下载目录并核对哈希。隔离渲染[现有 22 节点与 26 段路线](artifacts/baishacun-river-style-20261215/route-v1.png)，核对村口、院落和码头。未测行走，未替换游戏资源。待用户审图并指示后再拆分。

## 第 3 类代码复查 3-00 基线与 3-01 底层存读修复（2026-12-15）

完成第 3 类 57 脚本静态体检与 56 套隔离基线（[test_baseline.json](artifacts/review-class3-00-preflight/test_baseline.json)），并完成 `3-01` 原子写盘、槽位规范化、会话时长／成就对账、坏 `save_info` 容错与预览落盘修复（[3-01 留档](artifacts/review-class3-01-fix/report.md)）。
同时将共享基类 `tests/save_actions_tests.gd` 改为完全隔离固件并同步现行 `live_session.json` 架构，补 `map_save_browser_controller.gd` 无头帧等待守卫，新增核心回归 `tests/save_storage_atomic_301_tests.gd`。
隔离沙盒复验 9 套 `3-01` 相关测试（419 项断言）与 4 场景无头启动全部 0 失败；未跑 `-Render` 专属预览测试及无关套件，沙盒与临时产物已清理。
待用户指令后推进 `3-02`（自动快存策略、F2/F3 快捷存读与存档浏览器）；`auto_save_selection_tests.gd` 等去留统一留待 `3-05` 收口。

## 青石河湾 N03 避兽期间临时封路（2026-12-15）

按[河湾旧祠接入记录](docs/序章任务/06_河湾旧祠接入记录.md)接入三向通行限制，沿用剧情游标与探索记录，处理过路、读档、任务标记和旧祠返回。与青岚宗共用旧档回程路径计算。
隔离存档下青岚宗阶段通行专项通过。河湾首次带画面测试超时，延长时限并聚焦[岔路截图](artifacts/river-detour-20261215/full/run-2495418/detour-after.png)后，河湾主线专项 280 项通过。未改玩家存档，未跑无关回归。

## 青禾原 v2 四块＋10% 高清重绘（2026-12-15）

已完成[四张 PNG、拼放说明和提示词](output/imagegen/qingheyuan-river-style-20261215/v2-hd-4plus10/README.md)，逐块对照原裁片并核验下载根目录副本哈希。试拼检查了颜色和交叠区域，中央农院建议保留右上块全貌。待手工拼合，未替换游戏底图或运行游戏。

## 青石河湾山道歇舍路牌正式接入（2026-12-15）

N13 直接使用用户提供的 map-icon-shandaoxieshe.png，按轮廓居中，原圆框和其他节点不变。Godot 无损导入、mipmap 和隔离 [1080p 实景局部](artifacts/shandaoxieshe-sign-20261215/sign.png)核对通过。未测交互，无待决。

## 高清拆分加入青石河湾画风参考（2026-12-15）

已在[高清拆分流程](docs/image-hd-workflow.md#场景分块的青石河湾参考)补充双图提示词与重叠区检查，后续场景分块按此执行。已核对文档互链和底图路径。本次未重绘或运行游戏，实际效果待下次拆分时对照原图复核。

## 青石河湾山道歇舍路牌重绘（2026-12-15）

N13 新绘[屋檐与卧榻图标](output/imagegen/shandaoxieshe-20261215/map-icon-shandaoxieshe.png)，1254×1254 透明 PNG 已复制到下载目录。已核对透明通道和原路牌引用，未替换游戏资源或运行游戏，待用户确认并提供可用版。

## 青石河湾区域地图画风复核（2026-12-15）

将[画风参考与作图提示词](docs/regional-map-art-style.md)接入入口 00 与导航 03。农田沿用东岸作物质感，合并细碎田块，保留主田埂与通行小径。
核对地图配置、场景与现用原图，7 处局部逐像素相符，11 个取色样本复算一致。未重绘或修改游戏，未做玩法测试。后续绘图按文档对照原图审稿。

## 高清拆分沿用原图画风（2026-12-15）

补充[分块重绘与整组色彩核对](docs/image-hd-workflow.md)，纳入任务路由。将四张开始背景原稿、整合稿及对应裁片与重绘块统一采样至 640×360 对照，16 块平均 HSV 饱和度均有上升，四张整合稿较原稿增加约 3.2～8.0 个百分点。
本次为只读图像核对与规范更新，未重绘旧图或运行游戏。后续高清拆分按新规范逐块和整组复核。

## 河湾初遇「青岚宗」字样核验（2026-12-15）

《河湾逢险》沈砚舟自报姓名前的问句已命中现有地名样式，实测仅「青岚宗」三字显示为青绿色宋体。隔离渲染 [1080p](artifacts/dialogue-place-20261215/river_qinglan_1080.png) 与 [2K](artifacts/dialogue-place-20261215/river_qinglan_1440.png)，字体、颜色及文字完整性等 10 项通过。未改运行文件，未做异机验证，无待决。

## 任务对话中开合追踪栏（2026-12-15）

已开放[任务对话中的追踪栏](docs/task-panel-design.md#任务对话中的追踪栏2026-12-15)开合，保留任务页、定位和定时存档限制。
隔离进入青石河湾小庙伤者对白，鼠标和 F 键抽查 17 项通过，确认操作不推进对白，随后可正常续读。未跑全量或渲染，未改玩家存档。

## 青禾原按青石河湾画风重绘（2026-12-15）

两张 1659×948 PNG [审阅稿](output/imagegen/qingheyuan-river-style-20261215/)已复制到下载目录。用现有 30 点、30 段路线隔离渲染[第一稿](artifacts/qingheyuan-river-style-20261215/route-v1.png)和[第二稿](artifacts/qingheyuan-river-style-20261215/route-v2.png)，核对主路、院落与晒场。未测行走，待用户审图并提供正式素材后接入。

## 青石商铺支线前首次问答（2026-12-15）

[钱万顺初见](docs/npcs/qianwanshun-dialogue-design.md#称呼与姓名确认2026-12-15)改为主角先问、掌柜再报全名和称呼。沿用四句进度，已读完的存档按回访处理。
隔离新档在接取《商路惊魂》前进入 N16，核对初见、话题开放与姓名记录，钱万顺专项 141 项通过。未跑全量回归或渲染，无待决。

## 青石河湾与青禾原地图对照（2026-12-15）

核对两图原画、路网、路牌与纹理设置，隔离渲染 1080p、125% 居中视图及[全图对照素材](artifacts/river-field-comparison-20261215/)。仅做视觉与配置比较，未改地图及玩家存档，未跑行走或交互测试。后续按用户反馈确定调整范围。

## 镇外巡护与药香如常报酬调整（2026-12-15）

《镇外巡护》每单 20 灵石，《药香如常》交药得 12 灵石。同步对白、手记与[序章经济测算](docs/prologue-economy-plan-20261202.md)，已领不追补。
隔离抽查 40 项通过，含奖励显示数据、实际到账、重复确认与读档。未跑全量回归或画面渲染，未改玩家存档。

## 青石镇初识称呼与客栈问答（2026-12-15）

调整[钱掌柜与韩铁山的称呼顺序](docs/npcs/qianwanshun-dialogue-design.md#称呼与姓名确认2026-12-15)、救援归铺认人及旧档补认。佟晚棠「客栈近况」改由主角先问客人睡得好不好。
隔离运行钱万顺、韩铁山、佟晚棠和商路惊魂四项专项，570 项通过。另核对辞行前后分支、旧档问候及客栈起句。未跑全量回归或渲染，无待决。

## 镇外巡护首次开放调整（2026-12-15）

[镇外巡护](docs/prologue-economy-plan-20261202.md#4-第二阶段镇外巡护每月一单)从炼气一层起显示黄叹号并允许接取。独立保留河湾除患和旧档当月已接进度。
青石镇隔离抽查 22 项通过，覆盖凡人满修为、炼气亮牌、接取、旧档及跨月。未跑全量回归或渲染，未改玩家存档。

## 地图对白地名试用青绿色宋体（2026-12-15）

[对白样式与词表](docs/task-panel-design.md#首主线目标与地图对白修订2026-10-31)已更新，补齐世界地图区域名。系统宋体缺失时回退，浅色气泡保持。
隔离渲染[医馆](artifacts/dialogue-place-20261215/clinic_song1440.png)与[巡护](artifacts/dialogue-place-20261215/patrol_song1440.png)原句，1080p／2K 共 30 项通过，含逐字显示、字体与文字高度。未做异机验证，待看样。

## 储物袋阵盘独立分类（2026-12-15）

[阵盘独立分类与储物袋默认页](docs/map-inventory-design.md#阵盘独立分类与储物袋默认页2026-12-15)已接入，功法后显示阵盘，器物移除阵盘，每次打开默认器物。
隔离筛选检查 41 项、战斗开关面板 4 项、1080p／2K [分类预览](artifacts/inventory-tabs-20261215/board1440.png) 18 项通过。未跑全量回归。

## 第 2 类本地复查 `2-05` 跨类接缝修复、测试精简与全类结案（2026-12-15）

完成第 2 类最终单元 `2-05` 与 Layer 2 总核（[报告](artifacts/review-class2-05-fix/report.md)）：修复木傀练功撤退领悟新法术被 `persist_consumption()` 误删、战中换盘未同步 `_durable_loadout`、战中储物袋未拦非上阵／禁上阵关键物与锁盘，以及悬浮框／美术／缩略图 6 处空值与生命周期缺陷，占格标签统一白名单。
将「测完只留核心可复用测试，其余清理」固化至 [方法论](docs/code-review-methodology.md) 与 `AGENTS.md`；内联解耦 `qinglan_board_tests` 后安全删除 26 套非核心第 2 类测试及 `.gd.uid`，顺修 `technique_item_tooltip_tests` L13，新增 `item_tooltip_seams_205_tests.gd`（38/38）。
隔离验证：19 套第 2 类核心保留测试 ＋ `technique_item_tooltip_tests`（520/520）共 20/20 全绿 0 失败，4 处核心场景启动 0 错；未跑其他大类全仓回归与真机手测。第 2 类全结案，待用户指定下一复查大类（1/3/4/5/7）。

## 测试清理与区域路网合并（2026-12-15）

精简 87 份，删除 7 份旧专项及 UID，9 张地图共用路网检查。静态调用点与同期其他改动分别计入[清理记录](artifacts/tests-cleanup-20261215/report.md)。
87 份解析通过，隔离抽跑路网 76 项、商铺交易 1,190 项均通过。已清理失效入口，未跑全量或渲染，未改游戏逻辑及玩家存档。后续按改动选专项。

## 采药与挖矿时保留地图小人（2026-12-15）

[工具动画](docs/map-interaction-design.md#采药与挖矿工具动效接入2026-11-30)期间角色保持待机并留在触发节点，工具仍居中，结束后显示收获。
隔离流程 574 项通过（挖矿首次超时后直接重跑通过），1080p／2K 渲染 48 项通过，目视核对 1080p [采药](artifacts/herbalism-node-n36-1920.png)与[挖矿](artifacts/mining-node-n22-1920.png)。
采药测试切换临时档时有游戏时长未保存警告，未改玩家存档。未跑全量回归与鼠标测试。

## 药材与普通矿材增产，灵石矿恢复原产量（2026-12-15）

按最新确认统一[采集产量](docs/map-interaction-design.md#采药与采矿产量2026-12-15)，覆盖下条临时调整。保持工具加成、天数、刷新与旧档奖励。
隔离验证灵石矿 100 项、采集工具 291 项，另核对全部 26 个采集点三档各两种结果共 156 项，均通过。未跑全量回归或鼠标测试，未改玩家存档。

## 溪源药坡灵石矿产量减半（2026-12-15，已被上条覆盖）

西崖、东崖灵矿新开采产量减半，旧存档已生成的奖励金额和恢复日期保留。普通矿材、草药不变。
隔离运行 `spirit_mining_yield_tests.gd` 扩展专项，100 项通过，覆盖三档预估、实际产量、到账及旧档兼容。未跑全量回归，未改玩家存档。

## 第 2 类本地复查 `2-04` 储物袋主界面、筛选、阵型与拖拽修复（2026-12-15）

完成 `2-04` 审查与修复（[报告](artifacts/review-class2-04-fix/report.md)）：补齐战斗合叠强化等级隔离与拖拽强化角标；丹方占格改正向白名单、拦非上阵物无效拖放与锁盘拖拽；符箓补「上阵 N」并避让强化角标、仓库模式自动隐藏；旧 `zhen-liandan` 阵型配置回退匹配、品质按品阶序、同款多强化稳序、阵型预览负坐标与 `StorageItemCard` 防护。
隔离验证：新增 `inventory_ui_formations_204_tests.gd` 60/60、修复后 `recovery_inventory_filter_tests.gd` 35/35 等 13 套直接回归 0 失败；4 处核心场景启动 0 错误；1080p D3D12 截图已目视核查并清理临时图。
未做全仓回归与真机手测；`map_buff_sidebar.gd`（已删旧侧栏节点）等 3 套既有非本轮失败未越界改动。下一步待指令进入 `2-05`（物品美术／文档／悬浮框＋跨类接缝总核）只读审查。

## 采药与采矿方式卡数字间距（2026-12-15）

三张卡恢复全角 `～`，获得、耗时两行按字宽差同步收紧数字两侧空格。[布局记录](docs/map-interaction-design.md#采药挖矿及医馆通用底图2026-11-29)
隔离渲染[采矿](artifacts/gathering-20261215/spacing_mining_n17_1440.png)与[采药](artifacts/gathering-20261215/spacing_gathering_n12_1440.png)，1080p 每侧减 4px，2K 每侧减 5px。与半角版相比，产量行总宽相差 0～1px。未测鼠标或运行完整回归。

## 采药与采矿弹窗文字对齐（2026-12-15）

校准上半区文字与标签，三张方式卡的产量区间改用半角 `~`，同步更新两处专项断言。[布局记录](docs/map-interaction-design.md#采药挖矿及医馆通用底图2026-11-29)
隔离渲染苦艾叶与灵石的 1080p、2K 画面，核对四张[预览图](artifacts/gathering-20261215/)及各卡符号。未运行鼠标、实际采集或完整回归。

## 宝箱「获得物品」确认音效（2026-12-15）

宝箱回执的「确认」恢复通用按钮点击音。[地图交互说明](docs/map-interaction-design.md#采集与宝箱收取音效2026-12-15)
隔离运行 `chest_currency_tests.gd`，16 项通过，核对收取和确认各响一次、物品与灵石只发一次。未做扬声器试听或全量回归。

## tests 第二轮清理（2026-12-14）

[清理记录与清单](artifacts/tests-cleanup-20261214/report.md)已更新。合并路网、商铺图文和角色定位，归档 9 份旧专项，拆分商铺公共夹具，修复过期接口，精简重复模拟和读写。装备及功法全表核对可按需开启。
13 个隔离专项通过，另核对 50 份脚本解析及路径、UID 和归档索引。未跑全量、全表和渲染，未改游戏逻辑与玩家存档。

## tests 系统清理（2026-12-14）

[清理记录与清单](artifacts/tests-cleanup-20261214/report.md)涵盖 523 份脚本。归档 7 个纯转发入口，移除批量脚本中 10 处失效引用，精简重复循环和恒真断言，校准旧预期及无界面运行方式。
路径和 UID 核对、8 个隔离专项及日志分类通过。创角测试退出时仍有 MP3 对象警告，未跑全量或渲染。未改游戏逻辑或玩家存档。

## 星闪 · 保留现版音效（2026-12-14）

两轮 A～D 试音均不采用。已静态核对法术型攻击与暗器的音效分配，未改游戏或重新录制。后续可用 ElevenLabs 单独试听。

## 星闪 · 第二轮法术型攻击音效（2026-12-14）

针对敲铁感重新合成[拂云与沉波](output/vfx/nonspell/magic-audio-v2/README.md)，去掉硬起音和固定泛音，待试听选择，未改游戏。
已试听单击与连续三击，回读 5 份 WAV、144 帧视频和音轨。未测游戏内混音。

## tests 目录静态盘点（2026-12-14）

递归统计 1,065 个文件，含 523 个 GDScript 脚本。排除注释、字符串与函数定义，直接调用 `check`、`_check`、`assert` 共 18,159 处，其中归档 1,931 处。未运行测试，未统计动态执行次数。

## 星闪 · 法术型攻击音效试听（2026-12-14）

[现版、玉响与灵震](output/vfx/nonspell/magic-audio-v1/README.md)提供单击、连续命中和金光镜画面对比，待选。正式游戏和共用法术音未改。
已试听合成结果并回读 5 份 WAV、144 帧视频及音轨。未跑游戏内混音或全量回归。

## 采集与宝箱测试精简（2026-12-14）

三份脚本默认只查直接行为，灵石矿用 12 次内存结算覆盖全部产量，采药和挖矿共用一次地图加载。存档异常、兼容、刷新和宝箱文案按需[扩展验证](README.md#验证)。
隔离档验证默认 99 项、扩展 245 项（含默认）均通过，未改游戏逻辑或真实存档，未跑其他套件。

## 采集与宝箱测试范围复核（2026-12-14）

静态核对三份脚本及上次日志。建议精简灵石矿随机循环，拆分音效检查与存档、刷新、文案验证。未改测试或游戏代码，未重跑 Godot。

## 非术法第二批 · 星闪 A 版正式接入（2026-12-14）

[星闪与附炎修正](output/vfx/nonspell/magic-impact-v2/README.md)已接入，保留火砂、暗器音和独立法术表现。装备元素归类暂缓，下一批按计划核对防护与实际损益。
258 项音画检查通过，核对 652 例与两条燃刃符联动。复录 84 帧与 A 版一致。未跑全量或鼠标检查。

## 溪源药坡灵石矿与采集、宝箱收取音效（2026-12-14）

[两处灵石矿](docs/map-interaction-design.md#溪源药坡两处灵石矿产量2026-12-14)新产量翻倍，旧待领结果保留原数。采药、挖矿与宝箱收取成功统一响一次，宝箱回执静音。
隔离档无界面检查通过，采集 77 项、宝箱 130 项、灵石矿 734 项，覆盖按钮音效触发、预估、到账和旧档兼容。未做扬声器实听或全量回归，未改玩家存档。

## 非术法第二批 · 法术型命中两套新试样（2026-12-14）

[星闪与流光](output/vfx/nonspell/magic-impact-v2/README.md)在试炼木傀、青锋灵螳上同帧对照，待选，未接入正式游戏。
核对两组伤害、发声和飘字轨迹，回读原速、慢放及 168 帧有声视频。未跑全量、混战或鼠标检查。

## 第 2 类本地复查 · 2-03 双仓转移与仓库侧栏修复（2026-12-14）

完成第 2 类 `2-03`（[留档报告](artifacts/review-class2-03-fix/report.md)）：修复 `MapLoadoutState.selection_record()` 优先查 `storage.get_entry()` 与 `MapWarehouseTransfer.perform()` 提前解析真实 `unit_id`、`item_id` 及 `enhancement_level`，解决稳定卡键残留/消歧键 `#2` 导致强化装备存取错选或撤销越界崩隐患；侧栏历史补齐强化星标与提示；`revert()` 与 `MapScreen._undo_warehouse()` 增加双仓隔离校验。
按方案 a 归档过时的 `tests/warehouse_filter_refinement_tests.gd` 至 `tests/legacy/`，新增 `tests/warehouse_transfer_203_tests.gd`（43 检，承接双窗空态 13 类一致、搜索防 `I` 键误关与强化/品质组合筛选回归）。
隔离验证：11 套仓库与核心测试（2067+ 断言）及 3 场景实机启动全通过 0 错（复用既有星标组件未另出截图）。下一步待发令进入 `2-04`（储物袋主界面、分类筛选、快捷阵型与拖拽交互）只读审查。

## 非术法第二批 · 法术型普通攻击试样（2026-12-14）

[回旋气纹与物理三式对照](output/vfx/nonspell/magic-impact-v1/README.md)已出，待审。仅在隔离场景替换斜闪，未改正式游戏。
核对金光镜、赤焰符、霜息珠附炎的命中、飘字和发声，回读四段 168 帧及三份动图。未跑全量、混战或鼠标检查。

## 第 2 类本地复查 · 2-02 随身行囊状态与持久化修复（2026-12-14）

先精简归档 2 套 `2-01` 边缘历史测试（`retired_equipment_tests`/`board_bag_visual_tests`）至 `tests/legacy/`，再完成 `2-02`（[留档报告](artifacts/review-class2-02-fix/report.md)）：修复 `MapLoadoutState.apply_formation()` 与 `_validate_layout()` 混合强化叠堆串味（方案 a 同阶上阵、异阶留袋）、锁盘绕过、旧阵型受限关键物品跳过、`matching_stack` 漏传强化等级，`MapLoadoutBoard` 锁盘左键拖拽与判空，以及 `MapLoadoutStore` 失败残留 `.tmp` 清理。
同步 2 套漂移测试（`map_set_and_placement_tests`、`inventory_cultivation_books_tests`）并新增 `tests/loadout_state_store_202_tests.gd`（82 检，含接手换盘防丢物与旧档补发行囊回归）。
隔离验证：16 套测试（3820+ 断言）与 3 场景实机启动全通过 0 错（无 UI 改版未做截图）。下一步待发令进入 `2-03`（双仓转移、撤销账本与仓库侧栏）只读审查。

## 非术法第二批 · 普通攻击来源核对（2026-12-14）

[分类表与试播](output/vfx/nonspell/ordinary-sources/README.md)覆盖 103 个主动来源和 6 个边界样本。附炎下三类音画问题已有隔离试样，待确认后接入，装备归类暂缓。
核对两版各 652 例及两条燃刃符联动，回读 576 帧和音轨。未改正式游戏，未跑全量回归或鼠标检查。

## 非术法第二批 · 高密度混战正式接入（2026-12-14）

[正式复录与验证](output/vfx/nonspell/crowded-v5/README.md)已完成。两侧弧线随机选位、垂直落字、重复粒子与尾迹收减、回复读数置前均已接入。结算未改。
四套定向检查共 10,486 项通过，核对两档 576 帧和 34 组飘字，未跑全量或鼠标检查。下一项核对普通攻击来源。

## 第 2 类本地复查 · 2-00 摸底与 2-01 核心容器修复（2026-12-14）

完成第 2 类「阵盘、物品与仓库」`2-00` 全仓静态体检与 57 套基线摸底（[test_baseline.json](artifacts/review-class2-00-preflight/test_baseline.json)），归档 9 套过时原型测试（含 `run_tests.gd`）至 `tests/legacy/`，并修复 `map_breakthrough_feedback.gd:47` 的跨线程编译阻断。
完成 `2-01`（[留档报告](artifacts/review-class2-01-fix/report.md)）：修复 `SharedStorage.put()` 同键覆写丢物与空条目、`InventoryState` 判空倒置/可上阵白名单/非消耗品守卫、`EquipmentEnhancement.record()` 无效阶段归零及 `ItemData` 顶层关键物品识别，同步 2 套漂移测试并新增 `tests/core_inventory_storage_201_tests.gd`（1379 检）。
隔离验证：19 套核心/接缝测试（4132+ 断言）与 5 场景启动验证全通过 0 错（`talisman_v2_tests.gd` 因缺既有基类 `talisman_tests.gd` 未越界改；本轮无 UI 改版未做截图）。下一步待发令推进 `2-02`（`MapLoadoutState`/`MapLoadoutStore` 等）只读审查。

## 非术法混战 · 更正起点弧向（2026-12-14）

[对称弧线图](output/vfx/nonspell/crowded-v5/README.md)按头像中心重绘，红线仅参考方向。已核镜像、静态渲染及两档共 300 组排位试算。待审，未复录战斗或改正式游戏。

## XplorMD 最近阅读中键打开（2026-12-14）

已同步源码和 Windows 版。中键点击最近阅读文档可打开或切回已有标签，右侧移除按钮不响应中键。
隔离 Electron 中键实测通过，含 125% 缩放下的阅读位置恢复，未重启用户窗口。

## XplorMD 多文档标签与文件菜单（2026-12-14）

[Windows 版与使用说明](tools/md-reader/README.md)已同步。顶部标签支持循环切换、独立阅读位置与外部更新提示，右键可复制完整路径、定位、重命名或关闭。
[23 项隔离检查](artifacts/xplormd-tabs-20261214/checks.json)通过，含真实临时副本改名、[2K 菜单](artifacts/xplormd-tabs-20261214/tabs.png)与窄窗口。文件选择框和剪贴板用替身，未重启用户窗口。

## 非术法混战 · 起跳弧线示意（2026-12-14）

按 v4 双位伤害数字的常规候选点绘制[头像叠线](output/vfx/nonspell/crowded-v4/guides.png)与[纯线图](output/vfx/nonspell/crowded-v4/lines.png)。已核对两侧各 37 点和静态渲染，未改排位、未复录战斗。弧线待审。

## 非术法第二批 · 两侧内凹与随机起点（2026-12-14）

[混战 v4](output/vfx/nonspell/crowded-v4/README.md)按用户示例更正弧向，沿两侧空位随机选起点，固定横坐标下落。待审，未接入正式游戏。
已核两档 34 组轨迹、−29 与 −22 的相对位置、避让和结算，回读视频与动图。未跑全量或鼠标检查。

## 七系功法简明介绍 · 同步四项机制（2026-12-14）

[日常查阅版](output/imagegen/七系功法简明介绍.md)与[文档版](docs/七系功法简明介绍.md)已同步四项定案，新增定身及回复算例，标明待接入范围。
已核对两版表格、链接、功法说明和文档预算。未改游戏或第三批方案，未运行战斗模拟。后续接入前三项时同步更新实施标记。

## 七系现有 56 术 · 四项机制确认（2026-12-14）

[补充定案](docs/01_核心定案_七系功法与战斗规则.md#七系法术审查补充定案)已记录四项选择。定身时长、水系回复加成和定身对象待接入，镇邪沿用现状。
已核对现行代码、审查实测记录、敌方配置、文档链接和预算。未改游戏、存档或第三批功法，未重跑战斗模拟。

## 非术法第二批 · 括号排布与垂直落字（2026-12-14）

[混战 v3](output/vfx/nonspell/crowded-v3/README.md)替代沿弧移动的 v2。飘字起落点排列成「（头像）」，每组固定横坐标。待审，未接入正式游戏。
两档倍速共 34 组横向位移为零，已核遮挡、时序、结算及媒体回读，未跑全量或鼠标验证。

## 非术法第二批 · 混战飘字浅弧试样（2026-12-14）

[左右浅弧与直排对照](output/vfx/nonspell/crowded-v2/README.md)已录，密集飘字中段略向头像中心收。待审，未接入正式游戏。
已核 1 倍与 2 倍共 576 帧的飘字避让、时序和结算，视频与动图均已回读。未跑全量或鼠标检查。

## 七系现有 56 术 · 第一轮修复（2026-12-14）

[五组修复与验证](artifacts/spell-audit-20261214-fix/report.md)已完成，百兵归元仅取武器自身伤害，返锋加到基础总伤害后再分配。源稿、说明和定案同步。
五套相关检查、独立复现与三项文案核对通过，未跑全仓回归，未动正式存档。B 类边界待定，第三批暂缓。

## 七系现有 56 术代码审查（2026-12-14）

[审查报告](artifacts/spell-audit-20261214/report.md)及[逐术对照](artifacts/spell-audit-20261214/coverage.md)记录 5 组偏差、4 项规则或目标边界。[百兵归元](docs/01_核心定案_七系功法与战斗规则.md#百兵归元选兵与合击2026-12-12)伤害范围按用户确认更新，待接入。
已跑 6 套相关检查、3 项目录与说明核对及隔离复现，未改游戏或存档，未跑全仓回归。下一步按确认范围修复，优先处理御兵术判平。

## 非术法第二批 · 高密度混战试播（2026-12-14）

[高密度混战](output/vfx/nonspell/crowded-v1/README.md)已录旧斜闪复现、当前版与减量试样，比较飘字排位、同系粒子、尾迹与回复遮挡。未改正式游戏。
已核 1 倍与 2 倍事件、实际损益、音效时点及媒体回读，未跑全量或鼠标测试。待审试样，下一项核对普通攻击来源。

## 七系新七本复核稿并入简明介绍（2026-12-14）

两份[七系功法简明介绍](output/imagegen/七系功法简明介绍.md)已同步七本待审八重表。[分津引](docs/01_核心定案_七系功法与战斗规则.md#分津引与两项强化2026-12-14待审书目)按最新邻格换耗规则更新，附四组算例。下一步逐本审阅。
核对28术、56项强化、费用与算例、文档链接及预算。正式功法文案检查通过，未改游戏或运行战斗模拟。

## 非术法第二批 · 两仪分刃 B 版与三叠枪复核（2026-12-14）

[两仪分刃 B 版](output/vfx/nonspell/liangyi-v1/README.md)已接入，正式复录 96 帧与试样一致。武器反馈 197 项通过。
[三叠枪与避锋符](output/vfx/nonspell/spear-guard-v1/README.md)已核两档倍速五轮反馈、回息符返还及视频动图，建议保留。未跑全量或鼠标测试，下一组看密集出手。

## 非术法第二批 · 多段接入与两仪水火试样（2026-12-14）

[双捶正式复录、两仪分刃 A／B 试播](output/vfx/nonspell/liangyi-v1/README.md)。多段攻击按实际间隔错开同批反馈，保留原结算。水火双粒子仅试播，待审。
武器 171、受击 280、多段 33 项通过，正式 1 倍／2 倍共 420 帧与试样一致，已回读视频及动图。未跑全量或鼠标检查。下一组为三叠枪与避锋符。

## 七系第三本战斗功法 · 阵盘取舍复核（2026-12-14）

新增[七书 28 术与 56 项强化复核建议](output/imagegen/七系第三本战斗功法_阵盘取舍与状态利用复核.md)，对照现有术、装备、状态收益及 16 套启用敌方配置。待逐本审定，原方案与正式游戏均未改动。
已核对表格、名称、链接与文档预算。仅静态比对和纸面算例，未做战斗模拟。建议先审分津引、引毒针、采烬指的状态用法。

## 非术法第二批 · 混合伤害与多段试播（2026-12-14）

[两仪分刃与连臂重捶对照](output/vfx/nonspell/multi-contact-v1/README.md)已出。斩击保持原样，双捶同帧问题已复现，分开播放仅在隔离试样中实现。
核对 1 倍／2 倍事件、战斗记录、音效信号与六段全幅录制，另测首捶击败及青锋镰肢。未改正式游戏，未跑全量回归。试样待审，下一组为三叠枪与避锋符。

## 非术法战斗动效首批验收通过（2026-12-14）

已记录首批验收，补充[第二批试播顺序](docs/battle-feedback-scope.md#首批之后的工作计划)。下一步建议先对照两仪分刃与连臂重捶。
核对现有攻击配置、表现分流及文档链接与预算。本次仅更新计划，未改游戏，未进行第二批混战试播。

## 回复按距离调速与伤害飘字对齐（2026-12-14）

[正式实录](output/vfx/nonspell/status-v1/README.md)已更新。回复飞行 0.30～1.50 展示秒，实际结算不变。头像扣减数字统一为 30 号，减号、减益图标和数字按可见中心对齐。
回复、持续扣减与受击专项共 498 项通过，回读 4 份 WebP。未跑全量回归或真人操作。

## 阴阳易候经速查入口（2026-12-14）

两份《七系功法简明介绍》末尾均补上杂家备选八重表链接。仅核对文档路径与章节，未改游戏。

## 七系第三本并入简明介绍（2026-12-14）

[逐重速查](docs/七系功法简明介绍.md)与[文案源稿](output/imagegen/七系功法简明介绍.md)已按系别插入待审八重表，杂家备选另链。核对原表、第三本法术与强化、链接及正式功法说明。
未改游戏配置或运行实战。七本仍待逐本审定。

## 持续扣减字号统一与回复时点评估（2026-12-14）

[持续伤害实录](output/vfx/nonspell/status-v1/README.md)已更新，带减益图标的数值和减号统一 31 号，图标再放大 10%。[回复时点评估](artifacts/status-live/restore-assessment.md)仅供讨论，保留原结算和固定 1.5 秒飞行。
持续伤害专项 129 项、原回复专项 48 项通过，回读 3 份 WebP。未跑完整回归，未改回复机制。

## 七系第三本设计稿查阅（2026-12-14）

已核对[八重表](docs/七系第三本战斗功法_第二案与强化.md)、配套文案及正式功法目录。仍待逐本审定，未改设计或游戏配置，未跑实战。

## 持续伤害飘字尺寸与对齐（2026-12-14）

[持续扣减实录](output/vfx/nonspell/status-v1/README.md)已更新。减益图标按原尺寸放大 10%，中心对齐减号，数值和减号字号减 2，普通受击不变。
持续伤害专项 129 项通过，复录受影响片段并回读 3 份 WebP。未跑完整回归。

## 清风涤尘 v1 正式接入（2026-12-14）

[正式实战与图集](output/vfx/canglan-spells/wind_08-v1/README.md)已同步预览室。42 帧纯特效与试播逐像素一致，核过命中、闪避、强化和驱散时序，专项 87＋173 项通过。
核对七系 56 术注册及图集路径，未做全量实战回归。后续按实战反馈调整。

## 非术法首批 · 无粒子状态图标和持续伤害飘字正式接入（2026-12-14）

[三段正式实录](output/vfx/nonspell/status-v1/README.md)含首次获得、驱散、净化及毒蚀、流血、灼烧、枯脉原图标飘字。叠层不重播，回复飞行保持 1.5 秒。
核对 312 帧与 3 份 WebP，持续伤害及受击专项共 357 项通过。未做完整混战回归。首批已接入，后续按计划做混战检验。

## 清风涤尘 v1 试播（2026-12-14）

[实战与透明预览](output/vfx/canglan-spells/wind_08-trial-v1/README.md)已出，实测最大宽度为头像 125%。核过第 13 帧伤害、驱散与音效事件、固定落点、4 份 WebP 及预览室 42 帧。
未改正式游戏，未测强化、闪避或反向施法。待用户确认。

## 非术法首批 · 状态图标试播（2026-12-14）

[原版与两版试作](output/vfx/nonspell/status-v1/README.md)含增益、减益首次出现和实际驱散、净化。叠层只更新数字。核过 1 倍与 2 倍速共 232 帧、补位、部分净化及 6 份 WebP。
未改正式游戏，未测双侧混战与特殊符效。待选定表现后接入。

## 回风引 v2 正式接入（2026-12-14）

[两侧实战复录与预览室](output/vfx/canglan-spells/wind_07-v2/README.md)已更新。选物专项 12 项和本体、顺风、逆风分支专项 55 项通过，核对双侧各 30 帧、落点、费用、音效事件及 8 份 WebP。
未用真实存档，未测真人操作或完整回归。[清风涤尘方案](docs/reference-combat-vfx-study.md#清风涤尘动效方案)待审。

## 回风引 v2 双方阵盘试播（2026-12-14）

[双方实战和试播入口](output/vfx/canglan-spells/wind_07-trial-v2/README.md)已更新。弧线平滑吸附，逆风使用银灰沙漏和同色粒子。核过双方冷却、落点、两套 30 帧、预览室切换和己方选物专项。
未测真人操作与逆风跨轮自动指定，未接入正式游戏，待审。

## 回风引 v1 选物与沙漏试播（2026-12-14）

[操作入口、全幅实战和图集](output/vfx/canglan-spells/wind_07-trial-v1/README.md)已完成。10 项选物专项通过，核对暂停、指定短剑减冷却、自动等待及重选、四份动图和预览室 30 帧。
待审。未接入正式游戏，未测强化、其他阵盘及真人操作。

## 避锋符抵挡正式接入（2026-12-14）

[银月牙正式复录](output/vfx/nonspell/bifeng-v1/README.md)的 267 帧头像区域与试播逐像素一致，受击反馈 252 项通过。未改结算、符效次数和音效。
未实战复录强化或同刻多击。非术法首批剩余状态图标。

## 避锋符银月牙试播（2026-12-14）

[实战对照](output/vfx/nonspell/bifeng-v1/README.md)已完成，原图月牙随 miss 下移淡出。隔离验证普通落空、两次抵挡与耗尽后受击，核对图标余次、气血、音效信号、文字无遮挡及四份 WebP。
未改正式游戏，未测强化及并发。待审后接入，首批随后试状态图标。

## 回风引指定物品与动效方案（2026-12-14）

[核心定案](docs/01_核心定案_七系功法与战斗规则.md#回风引指定物品2026-12-14已接入)已记录自动记忆物品和手动点击才暂停。[选物与沙漏分镜](docs/reference-combat-vfx-study.md#回风引动效方案)待确认。
已核对原图、手形光标、目标资格、操作入口及文档。未绘制、未改游戏，未跑实机。

## 追风式 v2 正式接入（2026-12-14）

[实战复录、短音与专项](output/vfx/canglan-spells/wind_06-v2/README.md)已更新。施法者头像使用收边风纹，原武器两击分别结算并触发对应短音。预览室已切换正式图集。
三类武器等 70 项检查、24 帧预览室和正式复录回读通过。未测实际声卡延迟，待用户实机试听。

## XplorMD 阅读与刷新复查（2026-12-14）

同文档前进、后退和自链接保留待确认的版本，查找支持跨行内格式及展开命中的折叠段落。偏好数据按字段校验，已同步 Windows 版。
[复现记录](artifacts/xplormd-20261214/before.json)及[修正后 16 项检查](artifacts/xplormd-20261214/after.json)已核对，脚本语法通过。未重启用户窗口，未测异机。

## 钝击音效接入与盾击预留（2026-12-14）

只替换普通钝击音，穿刺、斩击及暗器音不变。[盾击对照第一声](output/vfx/nonspell/hit-audio-v1/README.md)已预留，盾击尚未接入。
隔离导入与武器反馈 171 项通过，Godot 读取的 PCM 和试听版逐采样一致。未测实际扬声器混音及密集战斗。

## 追风式 v2 双击试播（2026-12-14）

[有声实战与图集](output/vfx/canglan-spells/wind_06-trial-v2/README.md)已更新，头像风纹收进框内，原武器两击各 110 毫秒。核过青石短剑两次扣血、飘字、声音触发和预览室 24 帧。
只试播未强化斩击双命中，未改正式游戏和存档。待确认后接入并核对其他类别。

## XplorMD 中文加粗与表格自然宽度（2026-12-14）

已同步阅读器源码与 Windows 版。修复中文标点紧邻加粗标记的解析，正文和展开视图的表格均按内容定宽，未改原文。
[2K 渲染](artifacts/xplormd-20261214/layout.png)及[专项检查](artifacts/xplormd-20261214/layout.json)通过，含代码、转义和超宽表滚动范围。未重启用户当前窗口。

## XplorMD 本地只读阅读器（2026-12-14）

[使用及构建](tools/md-reader/README.md) · [Windows 版](output/XplorMD/XplorMD.exe)。支持收藏、目录悬停与固定、跨文档定位、宽表展开及外部修改确认刷新。
[隔离实测](artifacts/xplormd-20261214/test.json)通过 2K 阅读、导航、直接保存与整份替换，成品首次启动和关闭正常。未测异机，未改游戏。

## 追风式 v1 试播（2026-12-14）

[实战与双风纹图集](output/vfx/canglan-spells/wind_06-trial-v1/README.md)已更新到预览室。已核对待发、原武器首击和追击、扣灵、24 帧定位及三份 WebP。
仅隔离试播本体命中，未测强化与未命中。未改正式游戏，待审。

## 追风式头像动效修订（2026-12-14）

[简化方案](docs/reference-combat-vfx-study.md#追风式动效方案)取消法术弹道与独立命中、击杀效果。已核对现有追击代码和法术说明，未改游戏或绘图，待确认。

## 非术法命中音效 v1 试听（2026-12-14）

[穿刺、斩击、钝击对照及独立盾击](output/vfx/nonspell/hit-audio-v1/README.md)已制作，未改正式游戏资源。已回读 WAV、核对响度与峰值，验证 Chrome 本机预览的解码、播放、切换和停止。
待选音效，未测游戏内混音或并发。避锋符抵挡仍待试作。

## 听风步 v1 正式接入（2026-12-14）

[正式复录与图集](output/vfx/canglan-spells/wind_05-v1/README.md)已更新。实际发动时同步显示青靴、播放默认音，本次闪避提示优先靠右。三组共 72 帧与试播一致。
专项 45 项、预览室 24 帧与三份 WebP 已通过。未录敌方反向施法。[追风式方案](docs/reference-combat-vfx-study.md#追风式动效方案)待确认，未改追击结算。

## 听风步 v1 试播（2026-12-14）

[青靴错步与金光掠过](output/vfx/canglan-spells/wind_05-trial-v1/README.md)已上预览室。隔离实战核对待发、山狼利爪触发闪避、扣灵与气血、24 帧定位和三份 WebP。
试播将 miss 飘字移至右侧。未接正式游戏及默认音，未测强化和反向施法，待审。

## 非术法首批 · 七系辅助粒子接入（2026-12-14）

[七系动效与物品绑定](docs/battle-hit-feedback.md#元素粒子冲击2026-12-14)已分开，保留赤焰枪、火砂两项绑定。装备归类暂缓，下一项避锋符抵挡。
隔离武器反馈 171 项通过，含正式头像控件的 21 种组合。绘制未改，本次未重复渲染或跑全装备混战。

## 手动档 05 补齐七系法术（2026-12-14）

保留原有火、水、木，补入金、土、风、雷各 8 项。已备份原档并保留预览图，未改阵盘、学习进度或其他档位。
[隔离读档检查](artifacts/save05-spells-20261214/verify.gd)确认 56 项各一份，地图与战斗均可用，储物袋仍为 56/100。实档回读与验证副本一致，未启动实际战斗。

## 非术法首批 · 火系接入与七系辅助粒子（2026-12-14）

[赤焰枪、火砂正式复录及 21 种搭配](output/vfx/nonspell/element-v1/README.md)已完成。两组各 42 帧与试播头像区域一致，武器反馈 100 项、受击飘字 227 项通过，六份七系对照已回读。
另六系待审，暂未给其他装备开启。未测全装备及倍速混战，装备归类另议。

## 青冥贯日 v3 接入与回春术预览整理（2026-12-14）

[正式实战](output/vfx/canglan-spells/wind_04-v3/README.md)已复录，日轮随弹道提前三帧显示。预览室移除回春术三个独立试播入口，保留正式合成效果与源文件。
到达专项 148 项通过，已核对实战、WebP 及预览室。未做全套回归或反向施法录制。[听风步方案](docs/reference-combat-vfx-study.md#听风步动效方案)待确认。

## 青冥贯日 v3 · 贯穿日轮试播（2026-12-14）

[实战、分帧及图集](output/vfx/canglan-spells/wind_04-trial-v3/README.md)已更新到预览室。长枪穿过圆心后在日轮背后继续飞行并淡出。
已核对隔离实战 42 帧、单次命中与音效、三份 WebP 和预览室四种模式。未测强化、闪避与反向施法，待审后接入。

## 非术法首批 · 元素粒子冲击试播（2026-12-14）

[赤焰枪与火砂对照](output/vfx/nonspell/element-v1/README.md)已出，更新[范围提案](docs/battle-feedback-scope.md#攻击方式与实际结果)。仅试火系，未接入，装备属性分类留待后续确定。
已核对两组事件、气血、原音信号、穿刺与飘字、灼烧跳伤及六份 WebP。未测多击并发和倍速，待审辅助层强度。

## 青冥贯日 v2 去雾与同步收尾（2026-12-14）

[实战及同帧对比](output/vfx/canglan-spells/wind_04-trial-v2/README.md)已更新。三张图集收紧透明边缘，长枪与太阳同步淡出。已核对 24 帧命中透明度、实战时序、三份 WebP 及预览室四种模式。
仅隔离试播本体，未测强化、闪避及反向施法。未正式接入，待审。

## 第 6 类免拆包审查 `6-08` 收官「山道三支线、人物出游、两大委托与跨线总核」（2026-12-14）

完成 A1～A4 与 B1 共 8 处修复：`MapRiverBountyController` 跨月巡护周期过滤、`dialogue_paused`＋Esc／右键吞没、`show_error` 暖珊瑚样式与报酬卡绑定；`MonthlyPatrolQuest.leave_board` 显式 `sync_month`；`MapTaskDetailBody`／`MapClinicDialog` 改 `CONNECT_ONE_SHOT` 消除离树 `await` 引擎报错；`MapMountainSideController` 补暂缓渲染、按点位判清禾留条、`continues_to` 衔接与地图名兜底；`MapQuestTrackingController` 补间忽略时间缩放；`MapBattleReturn` 遭遇冷却封顶 `MAX_DAY`。
新增 `tests/commissions_outings_608_tests.gd`；总核全 44 处多任务共享节点与 14 条任务线存档断点均无死锁。
隔离验证：`6-08` 全量 11 组（1080p 58/58 及 2 张截图目视复核、`character_outings_tests` 报错清零）＋第 6 类跨模块 6 组（494/494）＋3 地图启动全部 0 失败 0 错误；未跑无关战斗数值与交易炼丹套件。
第 6 类 `6-00`～`6-08` 全部结案，留档见 [6-08 报告](artifacts/review-class6-08-fix/report.md)；待用户指令启动 1～5、7 类免拆包本地联动复查。

## 非术法首批 · 重击 v2 接入（2026-12-14）

[正式复录](output/vfx/nonspell/blunt-v2/README.md)与试作 42 帧头像区域逐像素一致。武器反馈 88 项、受击飘字 227 项通过，音效及结算未改。
未做全装备或倍速混战验证。[首批后续范围](docs/battle-feedback-scope.md)待推进。

## 青冥贯日 v1 试播（2026-12-14）

[三张图集与实战](output/vfx/canglan-spells/wind_04-trial-v1/README.md)已完成，预览室支持在弹道后方提前显示日轮。核对本体 42 帧定位、命中时序、单次音效、三份 WebP 和预览室四种播放方式。
仅隔离试播，未测强化、闪避及反向施法。未接入正式游戏，待审。

## 重击 v2 下压试播（2026-12-14）

[两版对照与三类并排](output/vfx/nonspell/blunt-v2/README.md)已更新。去掉放射状爆点与碎片，改为向下急停、浅弧横向消散。核对 7 帧定位、伤害、原声信号、同帧对照和动图时长。
仅隔离试播，未接入正式游戏或测试混战，待审。

## 青冥贯日命中分镜修订（2026-12-14）

[分镜](docs/reference-combat-vfx-study.md#青冥贯日动效方案)改为完整日轮受击放光。已核对帧序及链接，仅更新方案，未绘制或接入，待确认。

## 首批劈砍接入与重击 v1 试播（2026-12-14）

[劈砍正式复录](output/vfx/nonspell/slash-v1/README.md)命中 7 帧与试作逐像素一致，武器反馈 72 项、受击飘字 227 项通过。未改音效与结算。
[重击对照及三类并排](output/vfx/nonspell/blunt-v1/README.md)已核对命中、音效信号、帧序和时长。仅隔离试播，未测倍速混战，重击待审。

## 首批穿刺接入与劈砍 v1 试播（2026-12-14）

[穿刺正式复录](output/vfx/nonspell/pierce-v1/README.md)命中 7 帧与试作逐像素一致，武器反馈 57 项、受击飘字 227 项通过。未更改音效或结算。
[劈砍对照](output/vfx/nonspell/slash-v1/README.md)仅隔离试播，已核对命中、单次原声信号、帧序与时长。未做全装备或倍速混战验证，劈砍待审。

## 第 6 类免拆包审查 `6-07`「对话机制、七峰观景、古树成就与土地庙服务」修复与验证收口（2026-12-14）

核实 B1 土地庙「焚香祈愿」按 T05 设计当前仅为 UI 预览、未接扣香与祝福结算（保持现状）；修复 A1～A4 共 10 处生产脚本（对话旧档称呼补齐与越界守卫、`DialogueGreetings` 统一 `welcome_finished` 防退役软锁、`day` 纪年条件全链路透传；成就控制器同步 `_saved_loadout_revision`、报错色 `#ffb9a8`、`busy` 关闭守卫与卡片忽略时间缩放动画；互济回执绑定 `tile.loadout` 与切页关闭；纪事收获项与医馆滚动离树守卫）。
按 B2／B3 解除 `achievement_tests` 失效继承（解锁 6 组套件），对齐 7 组漂移／无头超时测试并归档 `sect_peak_views_tests`（#40），新增 `tests/dialogue_achievements_607_tests.gd`。
隔离验证：`6-07` 全量 31 组现役测试（含 1080p 148/148 及 3 张截图目视复核）＋`map_recovery_save_cadence_tests`＋跨模块 3 组＋3 地图启动均 0 断言失败；未跑无关战斗／交易与 `6-08`。
留档见 [6-07 报告](artifacts/review-class6-07-fix/report.md)；待用户指令启动收官单元 `6-08` 第 1 步只读深审。

## 裂空罡风 v3 接入与青冥贯日提案（2026-12-14）

[正式复录](output/vfx/canglan-spells/wind_03-v3/README.md)与试播逐帧一致，预览室已读取正式图集。本体、两强化及闪避、致命命中等专项 125 项通过。未运行全量回归。
[青冥贯日分镜](docs/reference-combat-vfx-study.md#青冥贯日动效方案)待确认，未绘制或接入。

## 非术法首批 · 穿刺 v1 试播（2026-12-14）

[同速、慢放及全幅实战](output/vfx/nonspell/pierce-v1/README.md)已录制。核对两次长枪命中事件、气血、单次原音信号、图集定位及三份 WebP 帧序和时长。
只在隔离场景对试炼木傀试播，未改正式游戏或音效，未测反向、闪避及混战。待审。

## 裂空罡风 v3 尺寸调整（2026-12-14）

[实战及对比](output/vfx/canglan-spells/wind_03-trial-v3/README.md)已更新，弹道与命中均缩小 20%。核对本体 36 帧尺寸、交点、时序、WebP 和预览室四种播放方式。
仅隔离试播，未测强化和闪避，未正式接入，待审。

## 裂空罡风 v2 双月牙交叉试播（2026-12-14）

[实战、固定交点慢放与图集](output/vfx/canglan-spells/wind_03-trial-v2/README.md)已更新。重绘弹道和命中前 5 帧，确认后 16 帧与 v1 完全一致。
本体隔离录制、命中与状态时序、单次音效、四份 WebP 及预览室检查通过。未测强化或闪避，未接入正式游戏，待审。

## 裂空罡风 v1 逐帧试播（2026-12-14）

[图集和实战录制](output/vfx/canglan-spells/wind_03-trial-v1/README.md)已制作，预览室已同步。核对 36 帧定位与透明边距、第 16 帧扣血和 4 层失衡、单次音效、WebP 回读和预览室四种播放方式。
只在隔离战斗场景试播本体，未测强化及闪避。未接入正式游戏，待审。

## 裂空罡风动效提案（2026-12-14）

核对法术原图、正式配置、核心 01 第 4.132～4.135 节与同书前两术时间线，记录[双刃交剪分镜](docs/reference-combat-vfx-study.md#裂空罡风动效方案)。
仅静态核对，未绘制、录制或改游戏。待确认后试播。

## 第 6 类免拆包审查 `6-06`「归乡线与城镇／野外六条支线」修复与验证收口（2026-12-13）

修复 6 项确定缺陷（`MapOldBenchStoryController` 补 `reward_pending`/`recovery_dialog` 守卫、`show_error`、台词渲染回退、退出藏弹窗及 `repair` 缺工具包清 `saved.active`；`MapDeerRestController` `battle_error` 改纯内存恢复抉择与同步修订号/行号；`MerchantRoadQuest` 冷却封顶 `MAX_DAY` 与 `sign_motion` 判空；医馆 `_begin_herb_delivery` 补忙态守卫与诊治页报错可见；`clinic_continue_input_tests` 释放清理）及 2 项边界（锁定 `fishing_net`/`toolkit` 禁上阵/丢弃/售卖/入库并补三条交付线旧档缺物安全退回；对齐 `homecoming_entry_tests`、`homecoming_letter_tests`）。
同步对齐 `clinic_herb_tracking_sources_tests` 及 `6-03` 挂账 `story_marker_arrival_tests`、`prologue_training_gifts_tests`，新增 `tests/side_quests_606_tests.gd`。
隔离环境验证：`6-06` 23 组（含 1080p 82/82 及 2 张截图复核；`clinic_continue_input_tests` 32/32 通过 `rc=0` 仅留退出静态资源告警）、`6-03` 挂账 3 组、`6-03`～`6-05` 跨模块 3 组与 4 地图启动全通过；未跑战斗／交易及 `6-07`～`6-08` 套件。
留档见 [6-06 报告](artifacts/review-class6-06-fix/report.md)；待用户指令启动 `6-07` 第 1 步只读深审。

## 穿云枪 v4 正式接入（2026-12-13）

[实战复录与专项](output/vfx/canglan-spells/wind_02-v4/README.md)完成，预览室已切换正式图集。30 帧透明画面与试播一致，118 项检查通过，覆盖本体、贯云、破隙的命中及闪避和本体致命命中。
未改伤害公式、功法说明或存档，未跑全量回归。后续按指示推进第五重。

## 穿云枪 v4 提前驱散（2026-12-13）

[同速对比与实战](output/vfx/canglan-spells/wind_02-trial-v4/README.md)已同步预览室。沿用逐帧原画，云提前铺开并随枪头穿出开始消散。已核对弹道一致、云层位移与浓淡、命中与音效、WebP 时长及预览室帧序。
仅隔离试播本体，未测强化和闪避，未接入正式游戏。待审。

## 非术法战斗动效后续工作计划（2026-12-13）

[第二至第六批计划](docs/battle-feedback-scope.md#首批之后的工作计划)已列出混战检验、推广、复用和收尾标准。首批六套仍为提案，特殊动作根据实录另议。
仅核对文档结构、链接、分类与体积，未制作动效、运行战斗或改动游戏。

## 非术法战斗动效制作分工与同屏取舍（2026-12-13）

[首轮试作建议](docs/battle-feedback-scope.md#首轮试作建议)收窄为三套受击精灵图及元素粒子、头像边缘、图标变化三种共用效果。明确同屏重叠时优先保留关键结果和读数。
已核对现有受击、阵盘粒子、状态图标及提案分类和链接。仅更新提案，未制作、渲染或接入，范围待讨论。

## 穿云枪 v3 云雾消散试播（2026-12-13）

[实战和同速对比](output/vfx/canglan-spells/wind_02-trial-v3/README.md)已完成，预览室已更新。前 21 帧与 v2 一致，重绘后 12 帧的云雾消散。核对锚点、扣血与单次音效、WebP 时长及预览室帧序。
仅隔离试播本体，未测强化和闪避，未接入正式游戏。待审。

## 穿云枪 v2 单层卷云试播（2026-12-13）

[新旧对比与实战](output/vfx/canglan-spells/wind_02-trial-v2/README.md)已同步预览室。前 17 帧与 v1 一致，后 16 帧云层改为每侧一瓣。已核对锚点、命中和音效、三份 WebP 回读与预览室帧序。
仅试播本体，未测强化和闪避，未接入正式游戏。待审。

## 非术法战斗动效范围复核（2026-12-13）

修订[范围提案](docs/battle-feedback-scope.md)，补充首批三组对照、状态抵消、消耗品用尽及指向具体阵盘格的条件。首批范围待讨论。
静态核对 49 件武器、14 种暗器、29 种符箓的分类及 25 个文档链接。仅改提案和进度，未制作动效、修改游戏或运行战斗。

## 第 6 类免拆包审查 `6-05`「主线三：离镇赴青岚宗、入门考核与重逢」修复与验证收口（2026-12-13）

修复 6 项确定缺陷（`MapQinglanDepartureController` 覆写 `_event` 消除错误重试与 `occupy` 占位符裸露／优秀评价退化、拦截 `reward_pending` 对话点击重入、只读手动／快存快照读入旧版 `reunion` 途中档改内存迁移由 `_adopt_autosave` 落盘且同步工作档 `_saved_loadout_revision`、`introduce_training` 同步 `_saved_loadout_revision`、抽离 `clamp_route_resume` 兼容内存恢复旧版途中档、`MapExitDialog.show_error` 修复储物袋升级弹窗报错样式）及 3 项确认边界（木傀练功撤退同步计主修功法修炼度并在结算页展示、`qinglan_departure.json` Stage 1/2 持续保留 `N32` 休息点与 `R34` 不再隐藏、一并对齐归属 `6-05` 的 3 份跨模块／货栈漂移测试）。
对齐 7 份既有测试并新增 `tests/qinglan_departure_605_tests.gd`；隔离环境下 `6-05` 全部 25 组套件（含 1080p 有窗 65/65 与 2 张截图目视复核）、`6-03`/`6-04` 联动回归及 4 场景无头启动全通过，未跑无关战斗／交易及 `6-06`～`6-08` 支线套件。
留档见 [6-05 报告](artifacts/review-class6-05-fix/report.md)；待用户指令启动 `6-06` 第 1 步只读深审。

## 穿云枪 v1 逐帧试播（2026-12-13）

[原画、图集与全幅实战](output/vfx/canglan-spells/wind_02-trial-v1/README.md)已完成。核对 33 帧边缘和锚点、第 13 帧伤害与单次命中音、三份 WebP 回读和预览室四种播放方式。已修正验证脚本误写的目录请求地址。
仅在隔离战斗场景试播本体，未测强化和闪避。未改正式游戏或真实存档，待审。

## 风羽矢正式接入与穿云枪提案（2026-12-13）

[风羽矢 v1](output/vfx/canglan-spells/wind_01-v1/README.md)已接入并复录，预览室已同步。正式与试播的 27 张透明帧一致，专项 103 项通过，覆盖本体和强化的命中、闪避及本体致命命中。
未跑全量回归，未改功法说明或存档。[穿云枪方案](docs/reference-combat-vfx-study.md#穿云枪动效方案)待确认后绘制。

## 风羽矢 v1 逐帧试播（2026-12-13）

[两张图集、实战和半速近景](output/vfx/canglan-spells/wind_01-trial-v1/README.md)已制作，预览室已更新。核对 27 帧边缘与定位、第 13 帧扣血和单次音效、三份 WebP 回读及预览室四种播放方式。
仅在隔离战斗场景试播本体，未改正式游戏、文案或存档，未测强化和闪避。待审。

## 风羽矢动效方案（2026-12-13）

核对青冥破空诀四术原图、正式参数和核心 01 第 4.124～4.127 节，记录[风羽矢分镜](docs/reference-combat-vfx-study.md#风羽矢动效方案)。疾羽说明仍写 4 灵力，正式配置为 2，未改文案。
仅静态核对，未绘制、接入或运行战斗。待确认后试播。

## 择定灵根右栏灵球渐变（2026-12-13）

[右栏灵球](docs/game-entry-points.md#择定灵根的结果灵球2026-12-13)与左侧旋转同步渐隐，转停后渐显，各 1 秒。隔离 Godot [专项](artifacts/root-orb-fade-20261213/orb_fade.gd) 21/21，实测 1001／999 ms，含渐显中重抽及切页恢复。[1080p 预览](artifacts/root-orb-fade-20261213/roll.mp4)已抽帧核对。未改随机和按钮规则，未跑鼠标或全量回归，待体验。

## 第 6 类免拆包审查 `6-04`「主线二：青石河湾与无名旧祠」修复与验证收口（2026-12-13）

修复 6 项确定缺陷（`MapRiverStoryController` 前置 `startup_error` 守卫与失败早退、`reward_pending` 弹窗期间拦截对白框点击重入、报错回退改走 `DialogueJournal.render_event_line` 保女角文案、`_claim_parcels` 同步 `_saved_loadout_revision` 与 `try_exit`/`choose` 守卫、`MapEventPicture` 离树保护与 `MapDialogue` 换框尺寸安全、河湾 N02 补挂 `fox_release` 可选黄标）及 2 项确认 UX 边界（返程缺青藤根回退未完成态并细分三类缺药提示、交药完成后已完成目标隐藏 `0/1` 实时计数）。
归档 1 项过时历史里程碑脚本 `qingshihewan_story_retirement_tests.gd` 至 `tests/legacy/`（#39），对齐 5 项核心测试并新增 `tests/river_shrine_604_tests.gd`。
隔离环境下 `6-04` 全部 12 组无头套件、`illustrated_resume_tests` 有窗 57/57、4 处场景无头启动与 1080p 渲染（47/47 + 3 张截图目视复核）全通过；未跑无关战斗／交易／主线三套件。留档见 [6-04 报告](artifacts/review-class6-04-fix/report.md)；待用户指令启动 `6-05` 第 1 步只读深审。

## 「青石凡尘」V7 接入正式创角（2026-12-13）

[新档题页](docs/new-game-integration.md#流程与存档边界)替代新角色随机加载图，增加跳过、慢加载等待与音乐交接，分批预取开场资源。补齐河湾剧情脚本的返回值类型，并让失效读档测试等菜单转场结束。
[隔离实测与截图](artifacts/new-game-opening-v07/README.md)创角 70/70、慢加载与跳过 31/31、读档 57/57，男性初建跳过和女性完整播放通过。仍有约 0.2 秒短顿与退出残留警告。未跑全量或重新打包，待实机体验。

## 「青石凡尘」茶面与浮尘修订（2026-12-13）

[v07 主片、静帧及半速对照](output/animations/qingshi-chapter-design-v01/README.md)先修复茶面窗格断层，再重做微波，增强浮尘并分散至全画面。已核对静帧茶面外像素不变、两片各解码 240 帧并抽帧、主片音轨与 v06 一致。未接游戏，待审。

## 「青石凡尘」晨光细节试作（2026-12-13）

[v06 主片及局部对照](output/animations/qingshi-chapter-design-v01/README.md)新增纸上叶影、杯中窗格微波与斜光浮尘。两片各解码 240 帧并抽帧查看，主片音轨与 v05 哈希一致。未接游戏，待审变化幅度。

## 第 6 类免拆包审查 `6-03`「任务框架、追踪面板与序章主线一」修复与验证收口（2026-12-13）

修复 6 项确定缺陷（`MapQuestStoryController` 覆写 `startup_error` 与 `wake`/`advance` 防护、`MapQuestSigns` 多控制器同点主红压支黄共享叠层与 Alt 地名牌修复、`MapQuestTrackingController` 同步 `_saved_loadout_revision` 与淡出居中、`MapTaskDetailBody` 禁用按钮悬停/光标及空值与动态目标保护）及 4 项确认 UX 边界（未解锁任务栏时追踪栏列表按钮置灰提示、药香如常交付缺药实时行囊提示、采集全冷却时查看地图降级跨图或本图最近点、切非空分类自动预览首条任务）。
归档 4 个过时一次性脚本至 `tests/legacy/`（#35～#38 并清理 `tests/run.ps1`），对齐 11 项核心测试并新增 `tests/quest_framework_603_tests.gd`。
隔离环境下 `6-03` 全部 22/22 套件、7 项跨模块联动测试、4 处场景无头启动与 1080p 渲染（77/77 + 4 张截图目视复核）全通过；未跑无关战斗／交易套件及挂账的 6 项 `6-04`/`6-06` 专属测试。留档见 [6-03 报告](artifacts/review-class6-03-fix/report.md)；待用户指令启动 `6-04` 第 1 步只读深审。

## 序章题页前后衔接评估（2026-12-13）

对照 [v05 题页](output/animations/qingshi-chapter-design-v01/README.md)、创角末页、晨起截图及加载和音乐逻辑。建议新档题页替代随机加载图，收暗后直接揭幕，待定。仅静态评估，未改游戏或实跑完整流程。

## 「青石凡尘」8 秒渐隐版（2026-12-13）

[题页 v05](output/animations/qingshi-chapter-design-v01/README.md)延至 8 秒，音效前 2 秒渐入，音画末 2 秒同步渐隐。已核对时长、240 帧、首尾电平与中段原声，抽帧并回听。未接游戏，待审。

## 「青石凡尘」溪水与鸟鸣版（2026-12-13）

开场题页确认只用音效，取消配乐。[v04 预览及分轨](output/animations/qingshi-chapter-design-v01/README.md)在原鸟鸣上增加合成浅溪。已回听、核对分轨相加一致、解码 225 帧及画面流哈希。未接游戏，待听审。

## 「青石凡尘」纯鸟鸣版（2026-12-13）

[题页 v03](output/animations/qingshi-chapter-design-v01/README.md)移除风叶沙沙声，单独保留两组鸟鸣及余韵。已回听、核对间隔静音、解码 225 帧及画面流哈希。未混入配乐、未改游戏，待选曲。

## 「青石凡尘」自然环境版与配乐提示词（2026-12-13）

[题页 v02](output/animations/qingshi-chapter-design-v01/README.md)去掉重音及门声脚步，保留合成风叶和鸟鸣，附 Suno 开场配乐提示词。已回听、解码 225 帧、比对视频流哈希并核对链接。未生成 Suno 音乐或接游戏，待选曲。

## 玄岳反震 v5 正式接入（2026-12-13）

[正式实战与复核](output/vfx/canglan-spells/earth_08-v5/README.md)保留 v4 胸甲及震波，命中再缩小 10%。接入蓄震图标、累计损甲与双强化，更新文案、正式时间线和预览室。
专项 230 项、注册与说明核对、双向对位、正式实录及预览室 42 帧通过。无头启动有系统证书读取提示，未跑无关回归。余风系八术待指定。

## 「青石凡尘」题页合成音试作（2026-12-13）

设计方向获认可，新增[有声预览、独立音轨及分轨](output/animations/qingshi-chapter-design-v01/README.md)。已解码 225 帧、抽帧回听和核对分轨叠加与峰值。未接入或运行游戏，待听审。

## 序章题页「青石凡尘」转场提案（2026-12-13）

查看用户 test.mp4 画面及原声，完成[草药册题页方案、静帧与无声光影时间轴](output/animations/qingshi-chapter-design-v01/README.md)。核对章名、晨起衔接、文档链接与时间轴脚本。
未在浏览器实播、配音或改游戏。待审题页风格与读字节奏。

## 玄岳反震 v4 尺寸对比（2026-12-13）

[胸甲、震波、命中同步缩至 v3 的 80%](output/vfx/canglan-spells/earth_08-trial-v4/README.md)，录制上下同步试播并更新预览室。
核对两版时序、胸口对位、预览室 42 帧及四份 WebP 回读。未改正式游戏，待审。

## 玄岳反震 v3 侧身显甲（2026-12-13）

[沿用首版岩纹重绘起手](output/vfx/canglan-spells/earth_08-trial-v3/README.md)，甲身直立朝敌约 45°，预览室同步调整震波起点。
隔离实战第 7 帧胸口与发射参考点相差 0.76 像素。核对起手 12 格、预览室 42 帧和三份 WebP。仅试播左方向右反击，待审，未改正式游戏。

## 玄岳反震 v2 正面胸甲（2026-12-13）

[重绘起手 12 帧并校正光核位置](output/vfx/canglan-spells/earth_08-trial-v2/README.md)，更新预览室，沿用原震波、命中及蓄震图标。
核对同帧对照、隔离战斗第 19 帧命中、三份 WebP 回读和预览室 42 帧。仅试播，未改正式游戏，待审。

## 开场样片 v01 反馈（2026-12-13）

已记录[用户反馈和制作侧自查](output/animations/shuizhongtian-v01/README.md)，不沿用本版表现扩制正片。核对分镜和合成脚本，未重渲染或改游戏。下一版方向待定。

## 玄岳反震 v1 与蓄震图标试播（2026-12-13）

[三套图集、蓄震图标与实战](output/vfx/canglan-spells/earth_08-trial-v1/README.md)已制作，预览室新增玄甲蓄力选项。核对三次损甲、图标清空、第 19 帧命中与音效、四份 WebP 回读和预览室 42 帧。
仅在隔离场景试播基础版，未改正式游戏，未测强化、闪避或反向。待确认后接入。

## 玄岳反震采纳累计损甲方案（2026-12-13）

更新[核心01](docs/01_核心定案_七系功法与战斗规则.md#玄岳反震累计损甲2026-12-13已接入)和[动效提案](docs/reference-combat-vfx-study.md#玄岳反震动效提案)。核对详情图及 2×1 阵盘图，建议沿用原画，另用状态图标展示累计数值。
仅做设计记录与静态核对，未改图、游戏或正式说明，未跑战斗测试。待确认图标和动效。

## 《水中天》云海初见二维开场样片 v01（2026-12-13）

[男主试播与换角工程](output/animations/shuizhongtian-v01/README.md)含现有美术参考板、独立男女原画、共用镜头、临时配乐及环境分轨、Suno 提示词和后续分镜建议。
男主 1080p 300 帧、换角同屏 114 帧完整解码，已抽帧、试听混音并检查文档链接。未调用 Suno、改游戏或跑游戏测试。待审画风、节奏及后续分镜。

## 玄岳反震强度评估（2026-12-13）

核对现行损甲结算、回甲来源、雷返式和土系同阶法术。建议保留实际扣甲触发，增加固定基础土伤并限制损甲加成，分支分别倾向重击与状态压制。
仅作静态算例，未模拟或修改机制、文案和动效。数值待讨论，暂缓绘制。

## 玄岳反震动效提案（2026-12-13）

核对本体原图、横幅、核心 01 第 4.88～4.89 节和反击代码，记录[显甲、回震、岩浪炸开的分镜](docs/reference-combat-vfx-study.md#玄岳反震动效提案)及延时反击须携带实际损甲换算值的注意事项。
仅做方案与静态核对，未绘制、修改游戏或运行战斗。待确认后试播。

## 镇脉诀巨石断流正式接入（2026-12-13）

[正式图集、复录和预览室](output/vfx/canglan-spells/earth_07-v3/README.md)同步。自动行动可取消前奏，实际触发时撞击、红圈与音效同步，手动触发从撞击帧开始。
机制专项 233 项、手动触发、1 倍速实录、四份 WebP 与预览室核对通过。无头检查使用内置证书回退。未跑无关回归，下一项玄岳反震待出方案。

## 二维开场的软件与素材选择（2026-12-13）

用户有 Suno 账号可用于生成配乐，并提示沿用项目成套美术。建议首版纯二维，先比对创角、地图与剧情图，暂不引入 Blender。
已查 FFmpeg 精简版下载大小及磁盘余量，未安装软件、生成音画或改游戏。若需独立视频编码再配置，发行前核对音乐授权。

## 镇脉诀三项费用与触发反馈（2026-12-13）

按[核心01](docs/01_核心定案_七系功法与战斗规则.md#镇脉诀的待发与增耗2026-12-13)更新结算、状态图标、阵盘红圈及功法说明源稿。[实战试播与核对](output/vfx/canglan-spells/earth_07-trial-v3/README.md)。
专项 218 项、说明两项检查、36 帧实录、四份 WebP 回读与预览室通过。Godot 无头检查回退内置证书。未跑无关回归。头像巨石仍为试播，待确认正式时序。

## 《水中天》样片制作准备评估（2026-12-13）

核对本机 Godot、Adobe 程序文件、Python 音频库和菜单／青石镇四首曲目配置与采样率。建议先做独立短镜头和原创合成配乐小样，正式音色待听审。
仅查环境与素材信息，未启动软件试渲染、试听、安装依赖或制作样片。待确定制作范围。

## 镇脉诀 v2 河岸渐隐（2026-12-13）

[外沿对照与实战重录](output/vfx/canglan-spells/earth_07-trial-v2/README.md)仅调整河流与土地外圈。核对第 6、26 帧，36 帧配准、预览室与三份 WebP 通过。
未改正式游戏或结算，未做无关回归，待审。

## 新游戏二维开场建议（2026-12-13）

核对创角、加载与晨起流程及两端美术，提出《水中天》构想，借灵根圆环与家中铜盆水纹衔接《药香如常》。仅供讨论，未定案。
已做静态核对，未制作动画、改游戏或运行测试。下一步建议先试播圆环转水纹的短镜头。

## 镇脉诀 v1 试播（2026-12-13）

[巨石断流、实战与复录](output/vfx/canglan-spells/earth_07-trial-v1/README.md)完成。隔离木傀固定发动时刻，核对第 13 帧落石、中断、重伤与试播音效，三份 WebP 及预览室 36 帧通过。
未改正式战斗，未测付费成功、强化或倍速。待审后确定正式前奏与结算衔接。

## 镇脉诀分镜修订（2026-12-13）

据本体图更正[巨石砸断两条河流和土地的分镜](docs/reference-combat-vfx-study.md#镇脉诀动效提案)。已核对原图、帧段和文档引用。仅修订提案，未绘制、修改游戏或运行战斗，待审。

## 破岳式正式接入与镇脉诀提案（2026-12-13）

[破岳实战与机制专项](output/vfx/canglan-spells/earth_06-v1/README.md)已更新，破岳 128 项、守岳 84 项、说明两项检查、27 帧实录与预览室通过。无头导入使用 Godot 内置证书回退。
未跑全库回归或单测倍速。[镇脉诀分镜](docs/reference-combat-vfx-study.md#镇脉诀动效提案)待审，未绘制或改其机制。

## 第 6 类 6-02「宝箱、采集、休息与遭遇冷却重生」审修结案（2026-12-13）

改了什么：完成 `6-02` 修复 **A1～A8** 与 **B1～B5**（战后采摘失败安全退出防死锁、`_encounter_retreat_point` 判空、`food_choice` 右键层级、采集 echo 与按键吞噬、6 处忙碌／禁用态光标、采集 `MAX_DAY` 前置校验、候选克隆与独立休息状态同步、`gathering_offers` 读档整数字段归一、青岚宗住所开放进食、选菜反选、宝箱卡片计入阵盘已装备件、宝箱／休息／采摘补快存检查点、`chest_reward`/`gathering_reward` 确认快捷键统一）；归档过时 `map_gathering_dialog_tests.gd` 至 [tests/legacy/](tests/legacy/README.md)（#34），对齐 16 套核心测试并新增 `tests/map_activities_602_tests.gd`，详见 [6-02 留档](artifacts/review-class6-02-fix/report.md)。
已做验证：37 套活跃 `6-02` 套件隔离环境 `--headless` 全部 0 失败（含两套实播动画套件与新增 87/0 综合回归）、6 张关联与入口场景无头启动通过、B1／B3 两张 1080p 实图核验排版无误，`check_docs_budget.py` 通过。
未做与下一步：未跑无关全库回归，未触碰真实存档与 Git。下一步待用户发令启动 `6-03`「序章主线与医馆备药」第 1 步只读深审。

## 破岳式 v1 试播（2026-12-13）

[岩锤蓄势及独立图标](output/vfx/canglan-spells/earth_06-trial-v1/README.md)完成，已核对预览室、27 帧定位、三份 WebP、图标留存和一次默认音事件。
隔离场景借用守岳储备流程，仅观察生成与收势，未改正式游戏。待确认试播及未命中时的消耗规则。

## 破岳式储备循环与动效方案（2026-12-13）

核对本体、强化和旧触发逻辑，记录[储备循环](docs/01_核心定案_七系功法与战斗规则.md#破岳式单份储备2026-12-13)与[岩锤蓄势分镜和图标方案](docs/reference-combat-vfx-study.md#破岳式动效提案)。
仅核对文档和引用，未绘制、未改战斗或运行游戏。待确认方案后试播。

## 守岳式正式接入与战斗状态图标规范（2026-12-13）

[三岩 v1 和图标 v2 正式实战](output/vfx/canglan-spells/earth_05-v1/README.md)已重录，核对图集、图标、起效、默认音、收势、三份 WebP 和预览室 24 帧。新增[八张状态图标参考和绘制规范](docs/battle-status-icon-guide.md)。
未改结算，未重跑强化和全库测试。后续新增状态图标按规范选图，灵气按需添加。

## 守岳式独立图标 v2（2026-12-13）

[土系对照与实战状态栏](output/vfx/canglan-spells/earth_05-trial-v1/README.md#守岳图标-v2)改用赭褐三峰，去掉金属包边。已核对透明 PNG 与无损 WebP、守岳生效与收势后的图标。
保留已确认的三岩动效，未改正式配置或重跑机制检查。待确认图标后接入。

## 法术辅助粒子交接（2026-12-13）

在[试作交接](docs/战斗法术动效试作交接.md#给已有法术加粒子)补充回春术三版取舍、代码入口和后续可选做法。核对文档结构、链接与体积，仅更新文档，未改游戏或运行战斗。后续按用户指定法术开展。

## 守岳式 v1 动效与独立图标试播（2026-12-13）

[实战、图集和 315 像素图标](output/vfx/canglan-spells/earth_05-trial-v1/README.md)已完成。核对 24 帧配准、实际保护与图标起效、扣费、默认音、三份 WebP 和预览室帧序。
只录基础版 1 倍速生成护持，未测强化或重复补充。保留正式配置，专属动效和图标待审。

## 守岳式单份储备（2026-12-13）

已实现[储备与抵御](docs/01_核心定案_七系功法与战斗规则.md#守岳式储备与抵御2026-12-13)，同步状态栏、施法音和功法说明源稿。[专项](tests/mountain_guard_tests.gd)84 项通过，两项文案检查通过，[隔离实战](artifacts/spell-timing-check/shouyueshi-reserve/check_scene.gd)核对生成、消耗和再生成。
未跑无关回归。现用本体图标与通用格心动效，[三岩分镜](docs/reference-combat-vfx-study.md#守岳式动效提案)改为生成时聚合，待确认绘制。

## 第 6 类 6-01「地图事件底座、调度优先级与跨图门控」审修结案（2026-12-13）

改了什么：清理方案 A 的 4 个一次性探针／诊断脚本（9 文件，0 引用）；完成 `6-01` 修复 **A1～A9** 与 **B1～B4**（锁态／占位遭遇放行、出口剧情让行、切图弹窗忙碌态与 1080p 折行排版、`_try_open_exit` 门控、4 处 `_saved_loadout_revision` 同步、合成战隔离、`map_world_map` 按键与标记清理、无头 `frame_post_draw` 死锁修复）；归档 5 套过时脚本至 [tests/legacy/](tests/legacy/README.md) 并移除 `tests/run.ps1` 2 项旧冒烟，新增 `tests/map_dispatch_gates_tests.gd` 并对齐核心测试，详见 [6-01 留档](artifacts/review-class6-01-fix/report.md)。
已做验证：21 套 `6-01` 及关联测试在隔离环境全绿（19 套 `--headless` + 2 套 `-Render`），`main.tscn`／`qingshizhen.tscn` 无头启动通过，**B2** 3 态 1080p 截屏实看无重叠溢出，`check_docs_budget.py` 通过。
未做与下一步：未跑无关全库回归、未越界改 `menu_black_transition.gd` 与 `xiyuanyaopo_tests.gd`（后者留待 `6-02`），未触碰真实存档与 Git。下一步待用户发令启动 `6-02` 第 1 步只读深审。

## 守岳式动效方案（2026-12-13）

核对《不动玄岳诀》四术本体图和守岳式待发、抗暴与减伤逻辑，整理[三岩抵御分镜](docs/reference-combat-vfx-study.md#守岳式动效提案)。仅提案，未绘制、未修改游戏或运行战斗。待确认后制作试播。

## 回春术 · 灵露绕莲 v3 正式接入（2026-12-13）

[正式实战与复录](output/vfx/canglan-spells/wood_07-dew-v3/README.md)已更新。原图集逐帧驱动粒子，核对正式透明图集与确认版完全相同、三份 WebP 时长、预览室正式卡和图片。
隔离专项 44 项通过，涵盖基础、急生、长养及满血施法。无头检查使用 Godot 内置证书回退。未跑全库或单独测倍速，未动玩家存档。

## 山河崩 v2 正式接入（2026-12-12）

[实战与检查](output/vfx/canglan-spells/earth_04-v2/README.md)已从正式配置复录。到达专项 168 项通过，覆盖本体、崩体、两种强化和闪避，核对三张图集、三份 WebP 及预览室四种模式。
Godot 无头模式提示系统根证书读取失败，导入和专项均完成。未跑无关回归，下一术待指定。

## 第 6 类 6-00 体检完成暨预览脚本清理与过时历史测试归档（2026-12-12）

改了什么：完成第 6 类 `6-00` 只读全仓体检（9 图 124 事件 0 断链、226 套隔离基线摸底），将测试三档分层标准写入[方法论](docs/code-review-methodology.md#4-多线程并行安全与隔离验证硬规范)；清理 77 个零引用 `*_preview.gd`（含伴随 `.uid`，保留 4 个正式测试、2 个基类继承预览及 1 个并行脏文件），并将 28 个第 6 类过时历史里程碑测试归档至 [tests/legacy/](tests/legacy/README.md)（配 `.gdignore`，[完整清单](artifacts/review-class6-00-preflight/cleanup_manifest.md)）。
已做验证：全仓路径与 `uid://` 引用扫描 0 断链；隔离环境 `map_event_tests`、`map_travel_tests` 与无头启动（`--quit-after 5`）均通过；`character_identity_tests`／`starter_bag_art_tests` 均正常加载被保护预览基类无解析错；`check_docs_budget.py` 通过。
未做与下一步：未跑全库回归、未触碰真实存档与 Git；`tests/` 剩余 477 个活跃脚本。下一步待用户指令启动 `6-01` 第 1 步只读深审。

## 回春术 · 灵露绕莲 v3 独立试播（2026-12-12）

[全幅与 v2／v3 近景](output/vfx/canglan-spells/wood_07-dew-trial-v3/README.md)已录制，核对基础版 1 倍速 36 帧、头像锚点、首帧治疗、音效、四份 WebP 时长和预览室帧序。
未测强化或倍速。正式战斗未动，待审。

## 山河崩 v2 · 山河同步显现（2026-12-12）

[两版对照与实战试播](output/vfx/canglan-spells/earth_04-trial-v2/README.md)已更新。核对起手 18 帧无独立河层、命中图集未变、45 帧实战、三份 WebP 和预览室四种模式。
仅录制基础版正常命中，未测强化和重伤，未接入正式战斗，待审。

## 回春术 · 灵露绕莲 v2 独立试播（2026-12-12）

[全幅和 v1／v2 近景](output/vfx/canglan-spells/wood_07-dew-trial-v2/README.md)已录制。修复尾光转弯断裂后复录，核对基础版 1 倍速 36 帧、首帧治疗与音效、四份 WebP 时长和预览室帧序。
未测强化或倍速，未接入正式战斗，待审。

## 山河崩 v1 · 起手分层核查（2026-12-12）

逐像素核对前 9 帧，与试播图集一致。[分层对照](output/vfx/canglan-spells/earth_04-trial-v1/README.md#起手分层核查)确认河流早于远山 4 帧，且两层河道错位。未改动试播或正式战斗，待确认起手调整方式。

## 回春术 · 灵露绕莲独立试播（2026-12-12）

[Godot 原版与粒子版对照](output/vfx/canglan-spells/wood_07-dew-trial-v1/README.md)已录制，预览室保留独立试播卡。核对 36 帧、头像锚点、首帧回血、音效、六份 WebP 时长与预览室播放数据。
只试播基础版 1 倍速，未测强化与倍速。正式战斗和玩家存档未动，待审。

## 山河崩 v1 试播（2026-12-12）

[全幅实战、头像及透明动效](output/vfx/canglan-spells/earth_04-trial-v1/README.md)已录制。隔离核对 45 帧、第 19 帧扣血与默认音、三份 WebP 及预览室四模式。
Godot 有根证书库提示，录制完成。实战仅测无强化、无重伤命中。未跑全量回归，未接正式战斗，待审后核对崩体与强化。

## 回春术辅助粒子分镜（2026-12-12）

对照原版 36 帧图集、头像尺寸和播放进度，整理[灵露绕莲分镜](docs/reference-combat-vfx-study.md#回春术辅助粒子提案)。仅作设计，未改游戏或渲染样片。待确认后试播。

## 法术辅助粒子的工具比较（2026-12-12）

核对[法术播放进度](scripts/ui/spell_sequence_sprite.gd)和[突破粒子](scripts/presentation/breakthrough_vfx.gd)。回春术绕莲灵露建议优先用 Godot 按原动画进度绘制，保留逐帧主体，Three.js 离线合成作为备选。
仅作技术比较，尚未定案或修改游戏。未做性能对测，若试作需在 Godot 内查看完整效果。

## 回春术的 Three.js 辅助动效提案（2026-12-12）

随机抽取回春术，核对[正式图集](assets/battle-vfx-wood-huichunshu-cast.png)和[战斗时间线](data/spell_timelines.json)。建议保留莲花，离线合成绕叶露光，沿用原 36 帧与首帧治疗。
仅作方案讨论，未制作样片、改动游戏或运行实战验证。若试作，先按实战尺寸与原版对照。

## 地脉震 v1 正式接入与山河崩分镜（2026-12-12）

[正式实战与阵盘](output/vfx/canglan-spells/earth_03-v1/README.md)已复录。隔离武器定身专项 171 项通过，核对 39 帧透明轮廓、四份 WebP 和预览室五种模式。
Godot 有根证书库提示。未跑全量回归，未动真实存档。[山河崩方案](docs/reference-combat-vfx-study.md#山河崩动效提案)待确认，未绘制。

## Three.js 与二维特效制作可行性讨论（2026-12-12）

核对了突破面板的 Godot 着色器和法术透明图集流程。建议将 Three.js 作为可选的浏览器试作工具，适合预渲染有前后遮挡的环绕特效。本次仅作技术评估，未选定接入方案或运行原型。

## 地脉震 v1 双剑试播（2026-12-12）

[全幅、头像和敌方阵盘](output/vfx/canglan-spells/earth_03-trial-v1/README.md)已录制，预览室新增候选和石扣名称。隔离核对无强化命中、音效、双剑定身与冷却保留、四份 WebP 及五种播放模式。
Godot 有系统根证书提示，录制完成。未接入正式战斗，未跑全量回归。待审后处理沉岳延时与提前解控。

## 地脉震武器定身分镜（2026-12-12）

头像分镜保留，补充[命中后 1 秒的逐件武器定身](docs/reference-combat-vfx-study.md#地脉震动效提案)。静态核对定身配置、武器占格与解控逻辑。待确认武器分镜后试作，尚未绘制、改游戏或运行战斗测试。

## 第 7 类 10～14 正式接入（2026-12-12）

山道三支线、总院四堂、商铺货栈、街口双委托和土地庙已接入，联动 04「沈堂主」。旧档保留原故事与称呼记录。同步源稿、生成器、测试及下载索引。
[本次验证](artifacts/dialogue-integration-10-14-20261212/verification.md)覆盖 38 个数据区块、六个生成器、25 份定向测试共 4,424 项断言和无头启动。隔离存档，未跑全库、独立泄漏验收或导出。
01～14 已接入。15 留内部，16A 停止补审。第 6 类待用户发令。

## 坠岳印 v2 正式接入与地脉震分镜（2026-12-12）

[正式实战与图集](output/vfx/canglan-spells/earth_02-v2/README.md)已更新。隔离到达专项 174 项通过，核对 36 帧透明轮廓、三份 WebP 和预览室四模式。初测修正坐标系、伤害取整精度及数值类型断言。
Godot 提示系统根证书库读取失败，录制完成。未跑全量回归，未动真实存档。[地脉震分镜](docs/reference-combat-vfx-study.md#地脉震动效提案)待确认，尚未绘制。

## 第 7 类 16 · 收到首审，补齐 01～03 依据（2026-12-12）

收到 `CLJ-7-16`。对方通过 14 条改句和 3 处例句，第 02～04 条及缝袖子例句材料不足。母亲 `past` 的回答在第 10 句，含末尾 🙂。
项目侧静态核对 17 条及 4 处例句。下载目录新增 16A，回读五个完整节点、五处原包引句和十段工程摘录。仅更新索引，保留 38 份原件。未运行 Godot 或改游戏。
当前单发 16A，待收 `CLJ-7-16-FIX`。15 未送审。10～14 待接入，13、14 按 13A、14A 终稿核对。

## 坠岳印 v2 试播（2026-12-12）

[厚印座与落点对比](output/vfx/canglan-spells/earth_02-trial-v2/README.md)已更新。隔离实战复录无强化、无疲惫命中，核对 36 帧、第 19 帧扣血和音效、三份 WebP 及预览室四模式。
Godot 提示系统根证书库读取失败，录制完成。未改正式战斗，未跑全量回归，待用户审定。

## 坠岳印 v1 试播（2026-12-12）

[全幅实战、近景和图集](output/vfx/canglan-spells/earth_02-trial-v1/README.md)已交付。核对 36 帧落点、首次扣血与默认音、三份 WebP 和预览室四种播放模式。
隔离 Godot 有系统证书库提示。实战只录无强化、无疲惫的命中，未跑全量回归。待确认后接入正式游戏。

## 第 7 类 15、16 · 更正送审范围（2026-12-12）

用户确认两份说明均未送审。01～14 的外审回执只覆盖正文和对应补充件。下载目录仅更正发送索引，保留其他 38 份原件。
静态核对 15 的 98 个编号和 30 个详列项，5 项采用句已更新，另有分支说明过时。16 的 17 条及 4 处例句仍有正文依据。建议 15 供追溯，16 供跨件核对。
未改游戏，未运行 Godot。10～14 仍待接入。

## 第 7 类 14 · 三项静态复核通过（2026-12-12）

收到 `CLJ-7-14-FIX`。核对 14 与 14A 的五个数据区块、工程引文、前件剧情和三份候选差异。无新增改句，[接入清单](docs/tudimiao-ui-integration.md#第-7-类-14a-成长纪事修订2026-12-12)补记赠礼配置缺键回退与空列表检查。
已核对全部 14 件最终回执。下载目录仅更新发送索引，其他 38 份原样保留。未改游戏或重跑 Godot。
01～14 静态复核结束。下一批待接入 10～14，含 11 与 04 录籍称呼联动。第 6 类仍待第 7 类全部接入后按指令启动。

## 岩罡锤正式接入与坠岳印方案（2026-12-12）

[岩罡锤正式实战](output/vfx/canglan-spells/earth_01-v1/README.md)已复录。隔离到达专项 114 项通过，核对 30 帧透明轮廓、三份 WebP 和预览室五种模式。
Godot 有系统证书库提示。未跑全量回归，未改真实存档。[坠岳印头顶下落分镜](docs/reference-combat-vfx-study.md#坠岳印动效提案)待确认，尚未绘制。

## 第 7 类 14 · 土地庙纪事、留言与对白回看首审（2026-12-12）

收到 `CLJ-7-14`，采纳引荐知情越界与留言雷同两项反例，回看机制维持。补核[旧档赠礼与土地庙文案](docs/tudimiao-ui-integration.md#第-7-类-14a-成长纪事修订2026-12-12)，更新下载目录 14、16 与索引，新增 14A。五个数据区块、前件引文和三份候选差异已核对。
隔离 Godot 通过两种点心付款、六种谢礼、四种收据组合、旧包裹补领及 1080p 排版。原纪事测试 75 项中 2 项失败，补齐领取步骤后隔离测试 94 项通过。运行有系统根证书提示。
未改正式游戏、真实存档或安装包，未跑全量回归。当前单发 14A，待收 `CLJ-7-14-FIX`。

## 岩罡锤 v1 试播（2026-12-12）

[全幅实战与原画](output/vfx/canglan-spells/earth_01-trial-v1/README.md)已交付。隔离 Godot 核对 30 帧、第 19 帧一次扣血与命中音，检查深浅底、三份 WebP 和预览室五种模式。
Godot 有系统证书库提示。闪避仅核对预览室，未跑全量回归。待确认后接入正式战斗。

## 岩罡锤动效方案（2026-12-12）

核对同书四术原图、本体配置与单次命中规则，记录[岩罡锤分镜](docs/reference-combat-vfx-study.md#岩罡锤动效提案)。仅更新设计文档，未绘制、接入或运行战斗测试。待用户确认后试播。

## 第 7 类 13 · 三项静态复核通过（2026-12-12）

收到 `CLJ-7-13-FIX`，13 修订数据与 13A 三份候选脚本合用通过，无新增改句。[接入清单](docs/序章任务/05_实施衔接与待办.md#第-7-类-13-街口双委托首审后待接入2026-12-12)补记跨月、冷却与 N30 标记断言。10～13 待正式接入。
核对 13、13A 和 14 共 87 处引文及第 16 件第 17 条。下载目录更新索引，14 只校正一处资料归档路径，其他 36 份未变。未改游戏或重跑 Godot。
下一件单发 14《土地庙纪事、留言与对白回看》，待收 `CLJ-7-14`。

## 第 7 类 13 · 周镇长的街口双委托首审（2026-12-12）

收到 `CLJ-7-13`，采纳开场和两处提醒反例，核实新接取不会连播旧档补问。按[街口重访与两处指路定案](docs/序章任务/05_实施衔接与待办.md#第-7-类-13-街口双委托首审后待接入2026-12-12)修订 13，新增 13A。五个数据区块、74 处引文与三份脚本差异已核对。
隔离 Godot 街口 113、材料和结算 347、跨月转场后半段 16、河湾地图 17、桌面 36＋14 项通过。含保存失败重试、快存开关、当月未领与 1080p 手记。早期测试提前释放面板触发延迟回调，等待刷新后未再出现，部分运行有系统根证书提示。
未改正式游戏、安装包或真实存档，未跑完整转场、真实战斗和全量回归。单发 13A，待收 `CLJ-7-13-FIX`。

## 深度代码审查方法论升级与第 6 类推进方案定案（2026-12-12）

改了什么：升级[深度代码审查方法论](docs/code-review-methodology.md)为「本地全仓免拆包三层联审」模式（新增 Layer 0 全仓体检、10 维清单、A/B/C 分级报告、多线程防踩踏、Godot 隔离细则与精简留档），并更新[核心入口00](00_新线程必读_当前进度与下一步.md)对应排期行。
确认排期：第 6 类「地图事件与任务推进」定为 `6-00`～`6-08` 逐单元两步走，**待第 7 类全部审完并接入后再启动**；第 6 类结案后将第 1～5 类与第 7 类一并纳入本地全仓跨文件复查。
验证与未决：纯文档更新，已通过 `check_docs_budget.py` 体积预算核验，本次改动条目与链接均正常；未改代码、未启动 `6-00`、未触碰真实存档与 Git。下一步：等第 7 类全部接入完成后由用户发令启动 `6-00`。

## 第 7 类 12 · 三项静态复核通过（2026-12-12）

收到 `CLJ-7-12-FIX`，更新下载目录发送索引和[正式接入提醒](docs/npcs/tangyinghe-dialogue-design.md#第-7-类-12-首审后待接入2026-12-12)。10～12 待接入。
核对 12 与 12A 的 12 个数据区块一致，三件共 40 处引文与工程相符。13 已含 16 号第 16 条审定句。仅索引变化，其他 36 份原件未改。未改正式游戏，未重跑 Godot。
下一件单发 13《周镇长的街口双委托》，待收 `CLJ-7-13`。

## 百兵归元正式接入与资源不足时选兵（2026-12-12）

[四武器实战、正式图集与预览室](output/vfx/canglan-spells/metal_08-v1/README.md)已更新，战斗、回放及功法说明按[选兵规则](docs/01_核心定案_七系功法与战斗规则.md#百兵归元选兵与合击2026-12-12)同步。金系八术齐。
隔离战斗与回放 526 项、重伤 40 项、修炼支付 25 项通过。核对正式录制、四种预览帧序及功法两项文案检查。Godot 有系统证书库提示。
未做实机闪避录制或全量回归，未动真实存档。下一术待指定。

## 万木森罗 v6「万木齐发」正式替换（2026-12-12）

[正式实战及复录](output/vfx/canglan-spells/wood_04-v6/README.md)与试播 45 帧全幅逐像素一致。预览室已切正式图集，v5 已留档。
本体和两条强化分支到达专项 222 项通过，三份 WebP 已解码核对。无头检查使用内置证书库，未跑全量回归。本术接入完成。

## 第 7 类 12 · 唐映禾、梁守诚与宗门七峰首审（2026-12-12）

收到 `CLJ-7-12`，采纳两处反例并处理[旧问候与回访](docs/npcs/tangyinghe-dialogue-design.md#第-7-类-12-首审后待接入2026-12-12)。下载目录 12 与 12A 的 12 个数据区块一致，已更新索引，其余 34 份未变。
隔离 Godot 模型 4551 项、年份与录籍 159 项、地图无头 45 项和桌面 46 项通过。含 115 组旧档、保存失败重试、500 句次宽检与 1080p 目视核对。七峰只核配置与文案。
无头有系统证书库提示。未改正式游戏、安装包或真实存档，未跑全量回归。单发 12A，待收 `CLJ-7-12-FIX`。

## 万木森罗 v6「万木齐发」试播（2026-12-12）

[实战与分层原画](output/vfx/canglan-spells/wood_04-trial-v6/README.md)已导出。Godot 和预览室核对 45 帧，第 28 帧一次命中、一次音效，1.50 秒收尽。三份 WebP 已解码核对。
仅测无强化成功命中，未跑全量回归。候选待审，正式游戏保留 v5。

## 百兵归元 v1 三锋合击试播（2026-12-12）

[实战与刺入慢放](output/vfx/canglan-spells/metal_08-trial-v1/README.md)已导出。三武器同步收束，第 29 帧亮格显兵，第 37 帧合击。核对一次攻击、一次音效和预览室四种播放模式。
Godot 有系统证书库提示。闪避仅做预览室核对，未跑全量回归。未改正式游戏，待用户确认。

## 第 5 类代码审查 12（青石医馆诊治付费）补修留档完成・第 5 类 12 件全部结案（2026-12-12）

完成 `CLJ-5-12` 深度审查、经确认后的全部修复（A1–A5、B1/B2 方案 1）与专项归档：[5-12 补修留档](artifacts/review-class5-12-fix/12_青石医馆诊治付费_补充复核.txt)（同步下载目录 SHA-256 一致）；至此第 5 类「交易、炼丹与强化」12 件（`CLJ-5-01`～`12`）全部结案。
改了什么：修复 `_clinic_dialogue_command` 无变更早退误覆盖 `_saved_loadout_revision`；补齐医馆诊治忙碌锁、隐藏刷新早退、失败 `invalid` 音效、早退箭头光标、`208×37` 窄框红／绿配色与自适应缩字（成功当刻浅绿显示 `"诊治完成，气血已恢复。"`）及 `clinic_treatment` 01 快存（支持 `pending_quick` 重试）；修复 3 套失效历史医馆测试并新增 19 项回归。
已做验证：隔离环境 6 套专项全过共 310 项（`clinic_treatment_tests` 53/0、`clinic_fee_layout_tests` 81/0、`clinic_dialog_tests` 35/0、`npc_fee_chat_tests` 65/0、`inn_tabs_tests` 50/0、`checkpoint_completion_tests` 26/0）；4 张 1080p 渲染图目视通过。
未做验证与未决：未跑无关战斗／剧情全量回归；未触碰玩家真实存档、未提交 Git。
下一步：待用户指令启动第 6 类「地图事件与任务推进」备包与审查，或安排其他任务。

## 百兵归元合击分镜修订（2026-12-12）

[修订方案](docs/reference-combat-vfx-study.md#百兵归元动效提案)沿用御兵术弹道和旋转收束。各参与武器亮起粒子时，敌方头像三面同步显兵。已核对帧段与引用，待确认后绘制。未改游戏或运行战斗测试。

## 第 7 类 11 · 三项静态复核通过（2026-12-12）

收到 `CLJ-7-11-FIX`，保留 11、11A 原件，更新发送索引与[正式接入提醒](docs/npcs/fangzhili-mission-dialogue-design.md#第-7-类-11-首审后待接入2026-12-12)。10、11 待接入。
核对 11／11A 数据一致及三件共 36 处引文。12 仅校正报告归档路径和测试行号，12 个数据区块未变。未改正式游戏，未重跑 Godot。
下一件单发 12《唐映禾、梁守诚与宗门七峰》，待收 `CLJ-7-12`。

## 御兵术与兵甲化元正式接入（2026-12-12）

[御兵术 v3](output/vfx/canglan-spells/metal_06-v3/README.md)与[兵甲化元 v1](output/vfx/canglan-spells/metal_07-v1/README.md)已从正式场景复录，预览室已核对图集字节与逐帧顺序。
隔离 Godot 结算及复盘 162 项、灵盾联动 49 项、修炼支付 20 项通过。系统证书库有读取提示，未影响录制。未跑全量回归或敌方镜像实录。
[百兵归元分镜](docs/reference-combat-vfx-study.md#百兵归元动效提案)待确认，未绘制。

## 第 7 类 11 · 青岚宗总院与四堂人物首审（2026-12-12）

收到 `CLJ-7-11`。更新下载目录 11 与索引，新增 11A。修订初见、跨堂指路和[任务堂旧档分流](docs/npcs/fangzhili-mission-dialogue-design.md#第-7-类-11-首审后待接入2026-12-12)，04 录籍与沈知州两版初见待同批改称「沈堂主」。
隔离 Godot 末稿模型 3648 项、地图 151 项均通过。核对 22 组新旧进度、三处保存失败重试、五处 1080p 画面及 572 句次宽度。11／11A 数据相同，其余 33 份哈希未变。
无头运行有系统证书库提示。未改正式游戏、安装包或真实存档，未跑全量回归。下一步单发 11A，待 `CLJ-7-11-FIX` 复核。

## 兵甲化元灵盾上移 5 像素（2026-12-12）

[同帧对比与实战复录](output/vfx/canglan-spells/metal_07-trial-v1/README.md)已更新。核对 2560×1440 下盾心位移为 (0,−5)，尺寸、弹道和加盾音效时点不变。预览室定位与导出时长通过。
未改正式游戏，未做全量回归。Godot 提示系统证书库读取失败，未影响本地录制。

## 兵甲化元 v1 云纹灵盾试播（2026-12-12）

[实战、同屏近景与图集](output/vfx/canglan-spells/metal_07-trial-v1/README.md)已导出。隔离战斗核对第 17 帧同步收束、加盾与音效，武器无发动或冷却调整。预览室已验证两处动效帧序与单独播放。
系统证书库读取有提示。未测敌方、强化和多武器，未改正式游戏。待确认盾面位置与试播效果。

## 第 5 类代码审查 11（清石客栈住宿付费）补修与留档完成（2026-12-12）

完成 `CLJ-5-11` 深度审查、经确认后的全部修复（A1–A5、B1/B2 方案 1）与专项归档：[5-11 补修留档](artifacts/review-class5-11-fix/11_清石客栈住宿付费_补充复核.txt)（同步下载目录 SHA-256 一致）。
改了什么：修复精确／低余额住宿后成功提示被 `quote.error` 吞掉的反例；补齐禁用按钮箭头光标、珊瑚红／浅绿文案配色与 17→13 自适应缩字、失败 `invalid` 音效及 `inn_lodging` 01 快存（含 `pending_quick` 重试）；新增住宿页当前加成替换提示与储物袋「修为」悬停剩余天数；修正 `cultivation_bonus_days()` 起点判断、`stay()` 同步 `food_modifiers`、隐藏态刷新早退及 `inn_battle_bonus_tests` 6 处历史失败。
已做验证：隔离环境 5 套专项全过共 188 项（`inn_lodging_tests` 75/0、`inn_battle_bonus_tests` 17/0、`inn_tabs_tests` 50/0、`inn_room_style_preview` 20/0、`checkpoint_completion_tests` 26/0）；4 张 1080p 渲染图目视通过。
未做验证与未决：未跑无关战斗／剧情全量回归；未触碰玩家真实存档、未提交 Git。
下一步：待用户指令开始第 5 类末件 `CLJ-5-12`（`12_青石医馆气血诊治付费`）第一步只读深度审查。

## 兵甲化元双位置动效修订提案（2026-12-12）

已核对御兵术 v3 图集与最强武器取值，更新[弹道触兵、武器收束与头像成盾分镜](docs/reference-combat-vfx-study.md#兵甲化元动效提案)。加盾时点待确认。未绘制、改动游戏或运行战斗测试。

## 第 7 类 10 · 三项静态复核通过（2026-12-12）

收到 `CLJ-7-10-FIX`。保留 10、10A，更新下载索引，新增内部清单 22。[山道三支线](docs/mountain-side-quests-integration.md)待接入，未改正式游戏。
隔离 Godot 无头补测首次到达 N25 前缺包的旧档，67 项通过。系统根证书库读取失败，未复跑桌面或全量回归。
下一件单发 11。仅校正归档引文与相对链接，11 个数据区块、五处地点和录籍片段已核对，下载目录其他 32 件未变。

## 兵甲化元施法者护盾动效提案（2026-12-12）

已核对本体原图、法术详情和加盾结算，记录[枪影化为云纹灵盾的分镜](docs/reference-combat-vfx-study.md#兵甲化元动效提案)。待确认后绘制，未改游戏、未运行战斗测试。

## 第 7 类 10 · 山道三支线首审处理（2026-12-12）

下载目录修订 00、10，新增 10A。回读五个数据区块、241 处句序标注及补件 25 段引文，其余 31 件未变。[候选处理与接入范围](docs/mountain-side-quests-integration.md)。
Godot 隔离对照 588 项，最终候选无头与桌面 1080p 各 610 项，N25 恢复 60 项，另六组定向检查 337 项均通过。无头环境提示系统根证书库读取失败。未做全量回归。
未合入第 10 件，未动安装包或真实存档。单发 10A，收到 `CLJ-7-10-FIX` 并确认通过后再发 11。

## 非术法战斗动效范围提案（2026-12-12）

对照正式物品和状态目录、敌方器官及战斗反馈代码，整理[共用攻击分类、符箓分组和优先级](docs/battle-feedback-scope.md)。仅供讨论，未展开分镜、制作资产或修改游戏。
仅检查分类、文档链接和体积，未跑战斗测试。后续按用户意见确定制作范围。

## 御兵术 v3 十二帧旋转收束试播（2026-12-12）

[实战与透明动效](output/vfx/canglan-spells/metal_06-trial-v3/README.md)及预览室已更新。前 16 帧不变，收束 12 帧。隔离实录核对第 28 帧结束后青石短剑出手、扣血与斩击音各一次。
图集锚点、透明边缘及导出时长检查通过。Godot 提示系统证书库读取失败。未测其他武器，未改正式游戏，待确认。

## 第 5 类代码审查 10（土地庙月度以物换物）补修与留档完成（2026-12-12）

完成 `CLJ-5-10` 深度审查、经确认后的 6 项修复（A1–A4、B1/B2 方案 1）与专项归档：[5-10 补修留档](artifacts/review-class5-10-fix/10_土地庙月度以物换物_补充复核.txt)（同步下载目录 SHA-256 一致）。
改了什么：收紧 `gift_heading_rect` 并把 `aid_error` 重做为默认隐藏的深底珊瑚红居中报错胶囊（`[660,584,720,24]`，零交叠）；补齐结果窗开启时框内右键／Enter／Space 只关结果窗及关页清理、已完成谢礼卡切回箭头光标、`available_units()` 升序稳定扣除、`deliver()` 成功补 `tudimiao_mutual_aid` 快存点（支持 `pending_quick` 重试）与 26 项新增回归。
已做验证：隔离环境 4 项专项全过共 267 项（`tudimiao_mutual_aid_tests` 110/0、`tudimiao_ui_tests` 49/0、`tudimiao_aid_layout_preview` 82/0、`checkpoint_completion_tests` 26/0，全 0 资源告警）；3 张 1080p 渲染图目视通过。
未做验证与未决：`achievement_integration_tests.gd` 因另一并行线程改动 `t01_combat_rules.gd` 导致 `equipment_revision_tests.gd` 解析报错未能独立运行（范围外未动，`aid_months` 成就已在 `tudimiao_mutual_aid_tests` 直接验证）；未触碰玩家真实存档、未提交 Git。
下一步：待用户指令开始 `CLJ-5-11`（`11_清石客栈住宿付费`）第一步只读深度审查。

## 第 7 类 04～09 已接入游戏（2026-12-12）

六件审定正文、分支与旧档兼容已接入。安顿后才可游峰，医馆与驻点暂缓后可办事或续约，借工具后首次手点提醒并进铺。
[验收记录与桌面截图](artifacts/review-class7-integration-0409-20261212/README.md)含正式工程定向测试、专项和生成源核对。部分退出资源告警待单查，未跑全量、未改安装包。
下载目录只同步发送索引，下一件仍为 10《山门外的包袱、借来的仙名与潮痕旧记》。

## 青藤刃 v2 回旋月刃正式接入（2026-12-12）

按用户确认替换旋飞和翻刃图集，启用侧边飘字，撤下试作卡。命中和结算规则未变。[正式实战与核对](output/vfx/canglan-spells/wood_02-v2/README.md)
青藤刃本体、连刃、缚刃到达专项 244 项通过。正式注册表复录与试作 60 次采样时序及位置一致，预览室和动图读回通过。
Windows 根证书库读取失败，专项回退内置证书。未跑全量回归，后续按反馈逐术复核。

## 御兵术 v2 旋转收束试播（2026-12-12）

[阵盘近景、完整实战和透明动效](output/vfx/canglan-spells/metal_06-trial-v2/README.md)已更新，原图逐帧绕武器中心顺时针旋转。复录核对仅第 18～24 帧画面变化，锚点、出手与扣血时刻与 v1 相同，预览室已核对图集。
Godot 提示系统证书库读取失败。未跑无关回归，未改正式游戏，待确认。

## 御兵术 v1 金灵收束试播（2026-12-12）

[全幅、阵盘近景、透明动效与试播记录](output/vfx/canglan-spells/metal_06-trial-v1/README.md)已导出，预览室已核对两段帧序。隔离战斗中 0.80 秒收束后青石短剑出手一次，同步点亮武器格并扣血。
24 帧配准、边缘和导出时长通过。Godot 提示系统证书库读取失败。未测其他武器及强化，未改正式结算，待确认。

## 青藤刃 v2 回旋月刃试播（2026-12-12）

按用户选定方向重画旋飞、翻叶和退弧，飘字侧移。[实战、近景、原版对照与复录](output/vfx/canglan-spells/wood_02-trial-v2/README.md)
隔离木傀战斗核对 0.40 秒命中、血条、单次音效与 1 秒收势，图集配准、动图读回和预览室轨迹通过。
未测闪避、强化或全量回归。正式版未改，待用户确认试播。

## 回弦弓现行配置核对（2026-12-12）

对照物品目录、最终强化配方、铁匠铺货架和冷却结算，核实落空后仅缩短紧接的一轮冷却，以及与御兵术的交互。仅做静态核对，未运行游戏。

## 御兵术改为催发实兵（2026-12-12）

按[最新定案](docs/01_核心定案_七系功法与战斗规则.md#御兵术与疾御2026-12-12)更新冷却、实付、复盘及说明源稿，武器发动复用[金系占格粒子](artifacts/spell-timing-check/yubingshu-mechanism/slot.png)。回弦弓在冷却期间沿用外部调整免疫。
隔离战斗与复盘 143 项、修炼支付 20 项、占格渲染及三项功法核对通过。Godot 回退内置证书库，未跑全量回归。
当前施术即发动。[金灵飞行与收束方案](docs/reference-combat-vfx-study.md#御兵术动效提案)待确认试绘，后续正式接入时将武器出手对齐收束。

## 第 7 类 09 · 三项静态复核通过（2026-12-12）

收到 `CLJ-7-09-FIX`。更新下载索引，保留 09、09A，新增内部清单 21。只校正 10 的一处引文行号，5 个数据区块与 9 段引文已核对。下一件单发 10。
[两项奖励卡](docs/序章任务/05_实施衔接与待办.md#旧网待潮的制作衔接)在隔离副本复现灵石悬浮说明空值错误，修正后回调与指针测试 88 次检查通过，有 Windows 证书提示。未接入正式游戏，未测桌面、实战或交易强化，韩铁山专项退出告警待查。

## 雷罡护体 v2 去雾版正式接入（2026-12-12）

按用户确认替换图集与切帧配置，撤下试作卡。六球原位自转，首帧生效，战斗规则未变。[两次正式实战与核对记录](output/vfx/canglan-spells/thunder_05-v2/README.md)
隔离木傀战斗复录、40 帧对照、雷蕴转盾、导入边缘与预览室帧序均通过。无头导入提示 Windows 根证书库读取失败，未影响本地录制。
未测强化或全量回归。后续按反馈逐术复核。

## 附灵术与增益图标正式接入、御兵术提案（2026-12-12）

[正式复录](output/vfx/canglan-spells/metal_05-v1/README.md)核对 27 帧、首帧附灵、收势保留与后续武器消耗。状态图标专项 135 项通过，预览室已读取正式图集。
无头检查出现系统证书库回退提示。未逐一复录强化或全量回归。[御兵术分镜](docs/reference-combat-vfx-study.md#御兵术动效提案)待确认，未改其现有即时结算。

## 附灵术试播右移 5 像素、再上移 8 像素（2026-12-12）

[同帧对照与实战复录](output/vfx/canglan-spells/metal_05-trial-v1/README.md)已更新。核对 27 帧位移、预览室定位和增益图标，图标未移动。
未改正式游戏或运行无关回归，待确认试播。

## 第 7 类 09 · 旧网、旧凳与鹿眠处首审处理（2026-12-12）

下载目录更新 00、09，新增 09A。九个数据区块及八段源码回读一致，其他 29 件未变。[三条支线](docs/序章任务/05_实施衔接与待办.md#树下旧凳完整接入2026-11-07)和[韩铁山](docs/npcs/hantieshan-dialogue-design.md)待复核，未改正式游戏或安装包。
Godot 4.7.2 隔离无头对照复现 71 次检查，修订侧六组 974 次检查均通过，含 N23 视口点击、缺团聚记录、写盘重试及双主角旁白。战后状态由测试设置，未测实战、桌面画面或交易强化实扣。证书提示及韩铁山专项退出资源告警待查。
单发 09A，收到 `CLJ-7-09-FIX` 并确认通过后再发 10。

## 雷罡护体 v2 闪电链去雾（2026-12-12）

去掉六段紫电的雾状衬底，保留亮芯与分叉，逐帧补连球缘。[同帧对照与实战](output/vfx/canglan-spells/thunder_05-trial-v2/README.md)已更新。
隔离双施法复录、球位与盾心、亮芯和预览室核对通过。Windows 根证书库读取有提示。未测强化或全量回归，待审试播，正式 v1 未动。

## 附灵术试播上移 15 像素（2026-12-12）

[同帧对照与复录](output/vfx/canglan-spells/metal_05-trial-v1/README.md)已更新。核对原生 2K 视口上移 15 像素、图标位置不变、27 帧锚点及预览室参数。
隔离录制退出时提示资源未释放，导出和检查通过。未接入正式游戏，待确认。

## 附灵增益图标试播（2026-12-12）

[26 号图标与带图标实录](output/vfx/canglan-spells/metal_05-trial-v1/README.md#附灵增益图标)已完成，下载目录 WebP 副本已核对。隔离场景验证施法显示、收势保留、武器发动后消失。
未测强化，图标和附灵术动效都待确认后正式接入。无头导出出现系统证书库提示，未影响本地文件。

## 雷罡护体 v2 六球原地自转试播（2026-12-12）

按用户选定的第一张图重画，锁住六球位置，保留球间紫电，收窄球缘及盾沿散光。[两次实战、边光对照、原画及复录](output/vfx/canglan-spells/thunder_05-trial-v2/README.md)已更新。
隔离 Godot 双施法、配准与紫电亮芯、动图及预览室核对通过。Windows 根证书库读取有提示。未测强化或全量回归，正式版仍用 v1，待用户确认试播。

## 附灵术 v1 隔离试播（2026-12-12）

[全幅实战、近景及原画](output/vfx/canglan-spells/metal_05-trial-v1/README.md)已完成。核对施法首帧附灵、收势待用、27 帧配准、透明边缘与预览室资源。
无头打包有证书库提示。未测强化及后续武器消耗，未接正式游戏，待确认试播。

## 第 7 类 08《清石客栈与炼丹房》外审结项（2026-12-12）

收到 `CLJ-7-08-FIX`，三项静态复核通过。保留[陆怀真返镇应答](docs/npcs/luhuaizhen-dialogue-design.md)。下载目录仅改 00，核对 09 的 9 个数据区块、8 段脚本及包尾，下一件单发 09。
08A 原件仅药材问答直接验过文件哈希。另用隔离 Godot 分别补验佟晚棠返镇问候、陆怀真调查末句，阻断同路径临时写入时内存及原档哈希不变，重试读回均只记一次。
首轮合跑因测试复用注册表导致导引石 ID 重复，弃用该次结果。改用独立注册表后合跑及分进程复验均通过，有系统证书库提示。未接入正式游戏，桌面验收待接入时进行。

## 玄庚归一剑 v4 命中去白雾（2026-12-12）

单独清理命中段剑身和斩光的浅色底，已重新导入正式图集。[实战同帧对照](output/vfx/canglan-spells/metal_04-v4/README.md)与 45 帧录制、预览室字节核对通过。弹道与闪避不变。
无头运行提示系统证书库读取失败，未影响本地导出。未改结算或重跑机制套件。附灵术方案仍待确认。

## 第 7 类 08 客栈与炼丹房首审处理（2026-12-12）

下载目录修订 00、08，新增 08A。详见[佟晚棠](docs/npcs/tongwantang-dialogue-design.md)和[陆怀真](docs/npcs/luhuaizhen-dialogue-design.md)的候选说明。正式游戏未改。
隔离 Godot 对照复现，终稿探针、两人模型与河湾旧桥头检查通过，含男女主 1176 句次断行。原测试在副本校正读档前派生标记，证书读取及退出资源告警另留。
未做桌面渲染或全量回归。单发 08A，确认通过后再发 09。

## 玄庚归一剑 v3 正式接入与附灵术提案（2026-12-12）

[正式实战复录](output/vfx/canglan-spells/metal_04-v3/README.md)核对第 19 帧结算与一次默认音，增加反向镜像和闪避掠过。到达专项 140 项通过，预览室三段与正式图集一致。
无头运行提示证书库读取失败，未影响本地核对。镜像仅测界面事件，未跑全量回归。[附灵术](docs/reference-combat-vfx-study.md#附灵术动效提案)待确认后绘制。

## 雷罡护体重设计提案（2026-12-12）

对照本体原画、两次施法实录与状态记录，撤下描金微调建议，提出[双肩合甲分镜](docs/reference-combat-vfx-study.md#雷罡护体重设计2026-12-12)。
已核对入口和链接。待用户确认方向后试画，未换正式图集、未改结算或重跑引擎。

## 玄庚归一剑 v3 透明边缘（2026-12-12）

[实战复录与同帧对照](output/vfx/canglan-spells/metal_04-trial-v3/README.md)已更新。减去剑群、斩光周围的奶白底，逐帧核对剑尖坐标与 v2 一致，0.60 秒命中。三份动图与预览室两段图集核对通过。
无头打包提示系统证书库读取失败，未影响本地导出。尚未接入正式游戏，未测敌方镜像、闪避和强化，待确认。

## 玄庚归一剑 v2 中央偏左入场（2026-12-12）

[全幅、近景与透明试播](output/vfx/canglan-spells/metal_04-trial-v2/README.md)已更新。隔离实录核对主剑从画面宽 43.96% 处入场、向右下斜刺，0.60 秒命中，三份动图与预览室两段图集检查通过。
无头打包有证书库提示。未接入正式游戏，未测敌方镜像、闪避与强化，待确认。

## 存量法术动效首轮审阅（2026-12-12）

[28 术实战与同帧对照](output/vfx/canglan-spells/review-20261212/index.html)已整理。7 术微调接触过渡或飘字，21 术保留。正式配置与预览已同步，未改原画与结算。
隔离木傀录制、到达与飘字专项、预览室和审阅页检查通过。无头运行有证书库回退提示，未跑全量回归。[复录与可选分镜](output/vfx/canglan-spells/review-20261212/README.md)待审，雷罡护体未重画。

## 第 7 类 07《商路惊魂与钱万顺》外审结项（2026-12-12）

收到 `CLJ-7-07-FIX`，07 修订稿与两处隔离候选三项静态复核通过。[正式接入与验收待办](docs/npcs/qianwanshun-dialogue-design.md)已记录，未改游戏或重跑引擎。
核对送审原件、日志与包尾。下载目录更新 00 及 08 的历史来源路径，保留 07、07A。下一件单发 08。

## 玄庚归一剑 v1 天降试播（2026-12-12）

[两张图集与三份动图](output/vfx/canglan-spells/metal_04-trial-v1/README.md)已完成。隔离实录核对 45 帧、剑尖与头像中心、0.60 秒一次扣血和默认音，预览室排序、时长及图片字节一致。
无头打包有系统证书库告警，未改正式配置或真实档。待确认后处理反向镜像、闪避收尾及正式接入复录，未测强化。

## 避锋符基础 10 秒时限与两阶批量强化实装（2026-12-12）

按用户新定案实装 `base.map_item.talisman_bifengfu` 三阶段规则（原始 10 秒／2 次 → 强化 1：20 秒／2 次 → 强化 2：20 秒／3 次，到期或耗尽次数先到者结束；每批 1～20 张，一阶粗灵玉 1＋2 灵石，二阶灵玉 1＋2 灵石，全量 29 种符箓现均已开放两阶按批强化）：更新 `TalismanRules` 双条件生效／校验、`EquipmentEnhancement.validation_error` 字段白名单（放行 `duration`/`charges`）、`team_panel.gd` 次数与倒计时双读数、正式物品／强化配方／状态表 JSON、说明生成源及 4 份设计文档，并同步更新 4 份符箓／宗门强化测试套件。
隔离验证 9 项专项套件共 5,611 项检查 0 失败（Godot 均退出码 0；全地图套件含既有退出资源告警），3 张 1080p 实渲染图目视通过（见 `artifacts/bifengfu-enhancement-20261212/`）；未跑无关全量剧情／战斗回归，未触碰真实存档，未提交推送。下一步待用户指令审 `CLJ-5-10`。

## 第 7 类 07《商路惊魂与钱万顺》首审反馈（2026-12-12）

下载目录更新 00、07，新增 07A。第 1、3 项通过，第 2 项修订[家乡与旧交顺序](docs/npcs/qianwanshun-dialogue-design.md)、救人时点、运货和问名道谢，附关店交谈与入宗旧档候选。
Godot 4.7.2 无头隔离对照 27 项复现旧行为，候选专项及三组回归 1127 项通过。保留证书库及退出资源告警，未做桌面或全库验证，未合入正式游戏。下一件单发 07A。

## 玄庚归一剑改为天降斜刺（2026-12-12）

放大核对两版原画，按用户要求取消法术格起手，更新[群剑天降分镜](docs/reference-combat-vfx-study.md#玄庚归一剑动效提案2026-12-12)。伴剑数量、收束与节奏待确认。只核对文档，未绘制或接入。

## 玄庚归一剑动效提案（2026-12-12）

[第七重分镜](docs/reference-combat-vfx-study.md#玄庚归一剑动效提案2026-12-12)待确认。核对法术本体、实际占格、攻击定义、命中规则及前三术实录。仅做文档检查，未绘图、未改游戏或预览室。

## 回锋剑幕 v2 正式接入及高级灵盾显示（2026-12-12）

[正式实录与验收](output/vfx/canglan-spells/metal_03-v2/README.md)已同步预览室，接入新版法术图及剑幕图标。剑幕、雷盾按实际盾量显示，修正同伴特性伤害漏判剑幕，规则见核心 01 第 1.3 节。
隔离实录验证首帧、受击、破盾和换盾，状态图标 127 项、聚锋 317 项通过。无头环境有系统证书库告警，未跑全量回归，未动真实档。下一术待方案。

## 回锋剑幕 v2 与图标试稿（2026-12-12）

[实战试播和静态图](output/vfx/canglan-spells/metal_03-trial-v2/README.md)已更新。中剑完整显示，五剑位于水环上方，蓝金幕光贯穿五剑。现行剑幕只有文字，新状态图标和法术图已复制至下载目录并核对哈希。
隔离实录 36 帧，核对剑身、连幕、锚点、首帧护盾、三份 WebP 时长和预览室图集。未正式接入，未测中途破盾、换盾及强化，待确认。

## 第 7 类 06 谢云舒复核通过，下一件 07（2026-12-12）

收到 `CLJ-7-06-FIX`，修订稿和隔离候选三项静态复核通过。[驻点与医馆重访](docs/character-outings-integration.md)按原顺序保留。Godot 4.7.2 无头隔离补测同点与强化 51 项、断行 2183 项、双人出游 104 项均通过。
下载目录 20 留存测试差异和退出诊断，纹理回调与缓存仅在副本验证，资源告警未清。04～06 待正式接入，未做本轮桌面验收或全库回归。07 已对齐 03 五处引文并核对来源，未运行 07，下一件只发 07。

## 回锋剑幕 v1 实战试播（2026-12-12）

[五柄直剑图集、全幅与近景](output/vfx/canglan-spells/metal_03-trial-v1/README.md)已完成，核对首帧护盾、36 帧锚点、动图时长和预览室。无头打包有系统证书库告警，未动正式配置或存档。待审后接入并核验中途破盾和替换。

## 回锋剑幕剑形参考确认（2026-12-12）

[回锋剑幕分镜](docs/reference-combat-vfx-study.md#回锋剑幕动效提案2026-12-12)已注明五剑统一取中央剑形。核对原图和文档，尚未绘制，未改游戏。

## 第 5 类外审 `CLJ-5-09` 宗门符箓按批强化审查修复与留档（2026-12-12）

完成 `CLJ-5-09` 八维深审并按确认口径落地：`MapEnhancementPanel` 修复数量框输入未按回车直点提交按旧值结算并吞红条、弹窗释焦残留，补充键入实时同步按钮与主槽、对避锋符与 `+2` 满阶符禁编置灰、给「数量（随身N张）」加 `#10181d` 内衬遮盖底图 `↻` 箭头并区分材料区「无需材料／暂不强化」；`MapEnhancementTransaction` 修正错阶材料死代码报错并按配方读取批次上限；`tests/talisman_enhancement_ui_tests.gd` 补无头保护解除超时并增 27 项专项回归。
隔离验证 10 项符箓／强化／成就套件共 5,444 项检查 0 失败（Godot 均退出码 0；全地图套件含既有退出资源告警），4 张 1080p 实渲染图目视通过；未跑无关战斗／剧情回归，避锋符强化按现行定案延后，未改真实档，未提交推送。留档见 `artifacts/review-class5-09-fix/` 并同步下载目录校验 SHA-256；下一步待用户指令审 `CLJ-5-10`。

## 第 7 类 06《谢云舒的驻点与古树寄愿》首审反馈（2026-12-12）

下载目录更新 00、06，新增 06A。修订初识、入宗知情、同门称呼、验货与返柜，附[驻点重访](docs/character-outings-integration.md)、男女主许愿及两段代班的隔离候选与证据。
Godot 4.7.2 现行脚本对照 57 项复现缺口，候选无头 308 项、1080p 渲染 77 项均 0 失败。无头有证书库报错，三次退出有资源释放告警待查。未实扣强化材料，未跑全库或改动正式游戏。单发 06A 待复核。

## 分光剑雨接入与回锋剑幕方案（2026-12-12）

[分光剑雨](output/vfx/canglan-spells/metal_02-v1/README.md)已按实际格心逐剑定位，正式复录、预览室及 489 项换格、吸盾与到达检查通过。无头环境有证书库告警，未跑全量回归，未改真实档。
[回锋剑幕](docs/reference-combat-vfx-study.md#回锋剑幕动效提案2026-12-12)为待审分镜，确认后绘制。

## 分光剑雨 v1 五剑连发试播（2026-12-12）

[逐帧图集与木傀实录](output/vfx/canglan-spells/metal_02-trial-v1/README.md)已加入预览室。核对左上格五剑起落、首剑一次扣血及命中音、三份动图和预览室图集。无头打包有证书库告警，未改正式资源或真实档，未测强化、闪避或其他阵盘。待审后接入并适配不同格位。

## 分光剑雨分镜调整（2026-12-12）

[修订分镜](docs/reference-combat-vfx-study.md#分光剑雨动效提案2026-12-12)改为五剑从格心逐柄出发，保留弧线。错峰命中节奏待确认。仅核对文档和帧序，未绘制或改动游戏。

## 庚锋剑正式接入与分光剑雨方案（2026-12-12）

[庚锋剑正式复录](output/vfx/canglan-spells/metal_01-v1/README.md)与预览室已更新，隔离核对锚点、伤害、命中音、图集和动图时长，本体及强化命中与闪避专项 99 项通过。无头环境有系统证书库告警，未跑全量回归，未动真实档。
[分光剑雨分镜](docs/reference-combat-vfx-study.md#分光剑雨动效提案2026-12-12)待确认，尚未绘制。

## 第 5 类外审 `CLJ-5-08` 两处宗门商铺法器强化审查修复与留档（2026-12-12）

完成 `CLJ-5-08` 八维深审并按确认口径落地：`MapEnhancementModel.preview` 为属性行补充语义 `key`；`MapEnhancementPanel._add_attribute_row` 重配列宽 `[96, 46, 15, 52]` 与自适应双行换行（全量长属性零省略号截断）并区分消耗增项暖金、未变米白与正向亮绿；`MapShopDialog` 同步禁用交谈页签光标为箭头；`tests/sect_enhancement_tests.gd` 补无头渲染保护（解除 60 秒超时）、动态匹配 `key_item` 同桶辅材并新增 53 项回归（温玉佩三阶战斗实效、凡人境双关键法器保护、代班光标、青岚宗门控与快存重载）。
隔离验证 10 项强化／交易／成就套件共 5,454 项检查 0 失败（Godot 均退出码 0；全地图套件含既有退出资源告警），4 张 1080p 实渲染图目视通过；未跑无关战斗／剧情回归，批量符箓留待 `5-09`，未触碰真实档，未提交推送。留档见 `artifacts/review-class5-08-fix/` 并同步下载目录校验 SHA-256；下一步待用户指令审 `CLJ-5-09`。

## 第 7 类 05A 外审通过与医馆重访选单（2026-12-12）

收到 `CLJ-7-05-FIX` 三项通过。按后续确认在隔离工程验证[医馆重访](docs/character-outings-integration.md)，更新下载目录 00，新增内部清单 19。05、05A、06 原件哈希未变。
Godot 4.7.2 对照 121 项，修订后 1080p 渲染 141 项、无头回归 315 项均 0 失败，核对选单、安神茶和留条画面。未接入正式游戏或跑全库，04、05 待接入，下一件 06。

## 玄庚剑诀第一重庚锋剑 v1 试播（2026-12-12）

完成[两张图集、全幅实战与近景](output/vfx/canglan-spells/metal_01-trial-v1/README.md)并加入预览室。隔离核对 24 帧落点、命中扣血、默认音事件、动图时长和预览室图集。打包时有系统证书库告警，未测强化或闪避，未改正式游戏或真实档。待确认后接入。

## 玄庚剑诀第一重庚锋剑动效方案（2026-12-12）

核对四术原图、法术配置和命中规则，整理[单剑直取分镜](docs/reference-combat-vfx-study.md#庚锋剑动效提案2026-12-12)。仅核对资料和文档，未绘制或运行游戏，待确认后制作全幅实战预览。

## 第 7 类 05《苏清禾的医馆与半日清闲》首审反馈（2026-12-12）

更新下载目录 `苍澜界-第7类审查-剧情与人物文案-20261208` 的 00、05，新增 05A。正文修订重逢、离铺近况与返馆，复核件附出诊、暂缓续约及手记证据。
隔离 Godot 4.7.2 无头对照，现行脚本 235 项复现预期行为与缺口，候选 314 项通过。核对 04/05 辞行、句位和交付哈希。未接入游戏或做桌面验证。
待 `CLJ-7-05-FIX` 复核。正式接入时需跨六人核对首次返镇标记，并复查女主句、纸条淡出与结项摘要。

## 缚灵藤 v2 正式接入（2026-12-12）

[正式木傀实录与图集](output/vfx/canglan-spells/wood_05-v2/README.md)已更新，预览室仅保留正式卡。核对 30 帧锚点与时序、图集字节和动图时长，命中及闪避专项 14 项通过。无窗口环境有系统证书库告警，未跑全量回归，未改存档。下一术待指定。

## 缚灵藤 v2 逐帧试播（2026-12-12）

完成[单藤绕身抽紧、试播与原画留档](output/vfx/canglan-spells/wood_05-trial-v2/README.md)，本地预览室可与 v1 对照。隔离核对木傀命中、缠绕、默认音事件、锚点、动图时长及预览室图集。未跑全量回归，未改正式资源或存档，待审后接入。

## 第 5 类外审 `CLJ-5-07` 铁匠铺单件装备两次强化审查修复与留档（2026-12-12）

完成 `CLJ-5-07` 八维深审并按确认口径落地：`MapEnhancementPicker` 切页清理跨分类不可见选中项；`MapEnhancementModel.preview` 取消未定暗器的虚构冷却预览行；`MapEnhancementPanel` 修正「已满阶／待定」误染亮绿、未定配方禁用材料与辅材入口、长报错切暗底珊瑚红单行浮层条（不截断不压框）并在 `MapScreen` 补 `invalid` 音效、修复隐藏态 `show_result("")` 漏清槽与辅材复验卡死弹窗；`MapEnhancementTransaction` 补齐材料扣除 `sort()`；`enhancement_recipes.json` 同步 `抱关盾` 预览基值与 `引灵法衣` 恢复灵盾条目；同步温玉佩／熟皮 2 处历史测试断言并增 28 项专项回归。
隔离验证 9 项强化／成就测试共 4,359 项检查 0 失败（`blacksmith_enhancement_scope` / `achievement_integration` 干净 EXIT 0，全地图套件沿既有退出资源告警非零），3 张 1080p 实渲染图目视通过；未跑无关战斗／剧情回归及 8 件护甲说明重编，未改真实档，未提交推送。留档见 `artifacts/review-class5-07-fix/` 并同步下载目录校验 SHA-256；下一步待用户指令审 `CLJ-5-08`。

## 缚灵藤重设计提案（2026-12-12）

对照本体图与同书四术实录，提出[单藤绕身抽紧的分镜](docs/reference-combat-vfx-study.md#缚灵藤重设计提案2026-12-12)，保留原命中时点。仅核对现有素材、配置和文档，未绘制、运行游戏或改正式资源。待确认后制作实战预览。

## 连霆术与九霄雷落正式接入（2026-12-12）

[连霆术 v2](output/vfx/canglan-spells/thunder_03-v2/README.md)、[九霄雷落 v1](output/vfx/canglan-spells/thunder_04-v1/README.md)已接入。引雷、连环按目标依次播放并在各自命中时结算，适用于原有合格雷攻。预览室已核对正式资源和时长。
隔离复录五组木傀实战，核对锚点、扣层、飘字和音效事件。时序、武器、玄霆枪专项共 301 项通过，见[复录与日志](artifacts/spell-timing-check/thunder-03-04-adopted/)。无窗口环境有系统证书库告警，未跑全量回归，未动真实档。下一术待用户指定。

## 九霄雷落 v1 逐帧候选（2026-12-12）

完成[图集、实战与透明动图](output/vfx/canglan-spells/thunder_04-trial-v1/README.md)，预览室已按第七重列出。隔离核对本体命中、引雷消耗、锚点、飘字、命中音与 WebP 时长。
尚未正式接入，未跑全量回归或强化、闪避专项，待审后接入。

## 头像三资源飘字与九霄雷落分镜（2026-12-12）

更新[气血、体力与灵力飘字](docs/battle-hit-feedback.md)及扣减事件显示。隔离运行受击飘字渲染专项 223 项通过，目视核对三色近景。未跑全量回归，未改战斗结算。
第七重[九霄雷落分镜](docs/reference-combat-vfx-study.md#九霄雷落动效提案2026-12-12)待确认后绘制，连霆术及两种派生仍为候选。

## 第 5 类外审 `CLJ-5-06` 炼丹选方与结果页重炼审查修复与留档（2026-12-12）

完成 `CLJ-5-06` 八维深审并按确认口径落地：`MapAlchemyPanel` 补 `validate_recipe` 耗时 `days` 校验、去 `show_result` 越权清 `busy`、灵石不足时合计消耗变红且禁用「炼制」按钮压暗并切箭头光标；`MapShopDialog.set_busy` 同步锁 `conversation_tab`；`MapAlchemyRecipePicker` 删除无效 tooltip 并将药材计数统一为「需求X／持有Y」（与准备页一致）；合入仓库有方随身无方选方、3 炉全败、2026-12-09 超额袋净增、再次炼制重验与二次保存失败零扣费、结果页卖方返回 6 项回归。
隔离验证 9 项炼丹／商铺测试共 2,124 项检查 0 失败（`alchemy_production` 干净 EXIT 0，全地图套件沿既有退出资源告警非零），2 张 1080p 渲染图目视通过；未跑无关战斗／剧情回归，未改真实档，未提交推送。留档见 `artifacts/review-class5-06-fix/` 并同步下载目录校验 SHA-256；下一步待用户指令审 `CLJ-5-07`。

## 引雷与连环 v2 分段命中（2026-12-12）

两段各改为 0.5 秒，候选模拟按各自命中时刻扣层与结算。[木傀实战及记录](output/vfx/canglan-spells/thunder_03-trial-v2/README.md)已核对单术、引雷后连环、两次连环和雷光指复用，预览室及 WebP 时长已核对。
仅在隔离场景运行，未改正式注册、真实档或跑全量回归。待审后正式接入。

## 连霆术、通用引雷与连环 v1 实战待审（2026-12-12）

完成[独立图集和候选实录](output/vfx/canglan-spells/thunder_03-trial-v1/README.md)，预览室可分别查看。隔离验证本体单独、引雷接连环、两次连环和雷光指复用引雷，已回读动图时长。
同刻伤害及飘字保留，表现按目标排队。未改正式战斗或存档，未跑全量回归，待用户审阅后接入。

## 第 5 类外审 `CLJ-5-05` 借炉炼丹与逐炉结算审查修复与留档（2026-12-12）

按八维方法论完成 `CLJ-5-05` 审查并按确认口径落地：炼丹准备页新增暗底报错条（解决事务提交失败被隐藏于 `shop_dialog.message` 问题，不干扰玩法 0 成丹的 `liandan-no` 结算页）；清空「炼制」按钮与选方空槽残留 tooltip；`MapAlchemy` 增配方缓存、循环外提额外出丹率、按配置动态取境界名，并将成就收据改为每笔成功订单 1 条（兼容旧档）；修复 3 项历史／headless 测试并补齐丹火日熟、异方去重、仓库隔离、快存失败挂起、`MAX_DAY` 与 40→41→39 跑步资格翻转回归。
隔离验证 11 项炼丹／成就／商铺测试共 2,187 项检查 0 失败（`alchemy_production`/`achievement`/`alchemy_pill` 干净 EXIT 0，全地图套件沿既有退出资源告警非零），1080p 错误条实渲染目视通过；未跑无关战斗／剧情回归，未改真实档，未提交推送。留档见 `artifacts/review-class5-05-fix/` 并同步下载目录校验 SHA-256；下一步待用户指令审 `CLJ-5-06`。

## 连霆术本体与派生动效分工讨论（2026-12-12）

核对同刻派生结算和受击反馈，记录[单核一次爆发的建议](docs/reference-combat-vfx-study.md#连霆术动效提案2026-12-12)，待确认。仅讨论表现，未绘制或改动战斗，未运行游戏。

## 连霆术引雷与连环顺序核对（2026-12-12）

对照核心定案第 3.2 节、法术配置、结算代码及既有测试断言，说明连霆术一次命中后可依次消耗已有雷印与连环。仅做静态核对，未运行战斗测试。

## 九霄霆光诀第五重 · 连霆术分镜待审（2026-12-12）

对照四术本体图、前两术实战帧和雷系派生结算，补充[连霆术分镜](docs/reference-combat-vfx-study.md#连霆术动效提案2026-12-12)。
本轮仅设计，未绘制、接入或运行游戏。待确认后制作逐帧候选并给出正常速度全幅实战预览。

## Git 同步雷狱锁与文档整理（2026-12-11）

同步雷狱锁三张图集及运行配置、预览工具和文档归档路径调整。核对远端基线的 561 个清理路径均已移出当前文件树。
文档预算、工具语法及雷狱锁配置、贴图和界面脚本的隔离加载检查通过。通用法术到达套件达到 60 秒时限，未取得结果。

## docs 根目录第二批整理：NPC 归分册、七系原案与历史基线归档（2026-12-11）

继续将 `docs/` 根目录 37 份文档分类整理：11 份 NPC 对话分册移入 `docs/npcs/`，7 份九月七系原方案移入 `docs/archive/seven-elements-20260922/`，9 份九月早期总纲／状态／首批交接移入 `docs/archive/legacy-baselines/`，10 份已完成的一次性改名／审核／接入完成记录移入 `docs/archive/reports/`；`docs/` 顶层由 249 份累计精简至 108 份。同步更新 44 份文档相对链接及 `tools/` 下 6 个 Python 编译／映射脚本路径。：6 个脚本 `py_compile` 语法通过，`python tools/check_docs_budget.py` 预算全通过（`00`／`02`／`03`／`README`／`AGENTS` 均 0 新增断链）。未做验证：纯文档与脚本路径整理，未重跑对话框生成或 Godot 测试。

## docs 根目录首批历史文档归档与链接同步（2026-12-11）

按用户确认将 `docs/` 顶层 104 份过期提案、早期 V0.1～V0.10 审查验证、1 KB 迁移空壳、历史一次性报告及 9 月 T01 词典编审记录归入 `docs/archive/obsolete/`（55 份）、`reports/`（39 份）、`t01-september/`（10 份），根目录由 249 份减至 145 份；被 `tools/`／`tests/` 读写的文档全部原地锁定。同步重写 39 份现行文档及被移文件自身的相对链接。：`python tools/check_docs_budget.py --links` 检查 00、02、03、README、AGENTS 均 0 断链且全部体积预算通过。未做验证：纯文档整理，未运行 Godot 测试。

## Git 第一阶段清理范围复核（2026-12-11）

复核 526 个取消追踪的原文件均在本地，其中 1 份动效设计文档在 GC 后已更新。35 个原受跟踪的 Godot 导入副文件均有对应原件。
已核对提交后的运行资源路径及 Git 对象连通性。GC 回收的 3 个旧 reflog 提交仍可从备份读取。新克隆的专项测试仍需本地开发源稿，本次未进行新克隆启动验证。

## Git 常规提交与对象清理（2026-12-11）

提交 `b3c06a4c` 取消追踪 561 项并纳入当前项目改动。完整备份后清理 Git 对象，`.git` 从 3.95 GiB 降到 1.84 GiB。
已验证 526 个本地原文件的 SHA-256、17 个既有引用和 `git fsck --full --no-dangling`。未运行游戏回归。历史改写和 LFS 迁移待用户决定，备份与实测记录在 `artifacts/git-maintenance-20261211/`。

## 排除 docs 及非运行时参考大文件并阻断 Godot 扫描（2026-12-11）

按用户确认更新 `.gitignore`（新增 `/docs/`、`/art-source-backups/`、`/口袋修仙_1691件有效物品效果清单_0.1.4.xlsx`），并执行 `git rm -r --cached` 从暂存区取消追踪 561 项（本地文件原样保留，未提交未推送）；同步在 `docs/`、`output/`、`tmp/` 根目录创建 `.gdignore` 并清理三目录下 6,540 个遗留 `.import` 副文件。：核对本地文档与备份仍完整存在、`git check-ignore` 命中新规则、`git ls-files` 目标项为 0；隔离目录运行 `price_rebalance_20261130_tests.gd`（685 项、0 失败），确认 `.gdignore` 不影响读取 `res://docs/sources/`；`python tools/check_docs_budget.py` 通过。未做验证：未执行 `git gc`、历史清理或 LFS 迁移，留待 Codex 处理。

## 雷狱锁 v4 正式接入（2026-12-11）

接入起手、前景爆雷和闪避收势三张图集，同步预览室两个分支。《雷罡镇狱诀》四术已齐。木傀实战核对 0.60 秒命中、40 伤害、4 雷印、单次命中音、闪避及已有麻痹延时；未跑全量回归。[正式实战与精灵图](output/vfx/canglan-spells/thunder_08-v4/README.md)

## 雷狱锁 v4 粗紫电置顶（2026-12-11）

命中爆雷移到法术组最上层。已核对预览室命中图集、起手与闪避图集一致性，并从木傀战场复录成功命中。待用户审定。[v4 实战及精灵图](output/vfx/canglan-spells/thunder_08-trial-v4/README.md)

## 雷狱锁 v3 紫晶锁纹与分叉爆雷（2026-12-11）

重画双层金扣紫晶与命中雷枝，完成三张图集并更新预览室，已录制木傀全幅及近景。逐帧核对锚点、0.60 秒命中、40 伤害、4 雷印、一次命中音和图集边缘。闪避未实录，待用户审定。[v3 预览与图集](output/vfx/canglan-spells/thunder_08-trial-v3/README.md)

## 雷狱锁 v2 重绘锁环与同轴闭合（2026-12-11）

依照本体原图重画锁环并重制三张图集，预览室已切换至 v2。已从隔离木傀战场核对 45 帧锚点和第 19 帧命中、40 点伤害、4 雷印与一次命中音。闪避未实录，待审后接入。[全幅实战、近景及原画](output/vfx/canglan-spells/thunder_08-trial-v2/README.md)

## 雷狱锁双环交扣 v1 候选待审（2026-12-11）

绘制起手、合锁命中及闪避收势三张精灵图，更新预览室，并录制木傀全幅与近景。逐帧核对锚点和第 19 帧首次命中、40 点掉血、4 雷印与一次命中音；闪避未实录。待审后正式接入。[图集与实战](output/vfx/canglan-spells/thunder_08-trial-v1/README.md)

## 雷返式正式接入，雷狱锁分镜待审（2026-12-11）

接入 v2 三张精灵图，正式交付目录已附三份与游戏文件一致的 PNG。木傀实战核验破盾至到达 0.40 秒、命中与闪避、图集及锚点、默认命中音；预览室读取正式资源。本轮未跑全量回归。[正式实战及图集](output/vfx/canglan-spells/thunder_07-v2/README.md) · [雷狱锁分镜](docs/reference-combat-vfx-study.md#雷狱锁动效提案2026-12-11)

## 雷返式 v2 飞行弹道待审（2026-12-11）

按反馈改绘逐帧飞行雷击。已在隔离木傀实战核对 0.40 秒飞行及到达时扣血、单次命中音，更新预览室。待审后正式接入；闪避未实录。[全幅录像与四帧对照](output/vfx/canglan-spells/thunder_07-trial-v2/README.md)

## 雷返式 v1 候选动效待审（2026-12-11）

完成碎盾、跨头像雷击和命中雷爆三组逐帧图集，登记本地预览室。已录制隔离木傀实战并核对同帧反击、扣血及单次法术命中音。闪避分支未实录，待用户审定后正式接入。[候选预览与复录入口](output/vfx/canglan-spells/thunder_07-trial-v1/README.md)

## 雷返式破盾反击分镜修订（2026-12-11）

按用户反馈改写[雷返式分镜](docs/reference-combat-vfx-study.md#雷返式动效提案2026-12-11)，已核对原图与同刻结算时机。本次仅改方案，待确认后绘制。

## 雷返式动效方案待审（2026-12-11）

已对照本体原图、待发与破盾规则及反击结算代码，记录[第五重分镜](docs/reference-combat-vfx-study.md#雷返式动效提案2026-12-11)。本次仅设计，待确认后绘制并录制全幅战斗预览。

## 第 5 类审查 `CLJ-5-04` 随身实物出售与保护修复（2026-12-11）

完成 `CLJ-5-04` 八维审查与修复（6 源码 + 1 配置 + 6 测试 + [地图交互设计](docs/map-interaction-design.md#随身实物出售与铁匠暗器回购规则补充2026-12-11最新用户确认)）：[map_trade_pricing.gd](scripts/map/map_trade_pricing.gd) 正基准价卖价保底 1；[map_shortcut_state.gd](scripts/map/map_shortcut_state.gd)／[map_loadout_state.gd](scripts/map/map_loadout_state.gd) 归一化 `map_shortcuts` 的 JSON `float→int`；[map_shop.gd](scripts/map/map_shop.gd) 同款多阶稳定排序并扣队尾保留部分出售 `storage_id`；[map_shop_dialog.gd](scripts/map/map_shop_dialog.gd)／[map_screen.gd](scripts/map/map_screen.gd) 接强化件 `tiny` 二次确认框、清 `selected_storage_id`、加 `pricing.changed` 守卫与出错音效；[trade_rules.json](data/shops/trade_rules.json) 铁匠铺第四类改「暗器」回购 14 种暗器（不入买架，材料统收保持）。
已做验证：隔离跑通 13 项交易／工具／铁匠／快存回归合计 4451 项 0 失败，1080p 确认框截图目视通过；明细与专属留档见[04 补充复核](artifacts/review-class5-04-fix/04_随身实物出售与保护_补充复核.txt)（已同步下载目录）。
未做验证：未跑无关全量战斗／剧情回归、未改真实存档。下一步待指令按两步走审查 `CLJ-5-05`。

## 第 5 类审查 `CLJ-5-03` 月度装备货架与跨店存档修复（2026-12-11）

完成 `CLJ-5-03` 八维深度审查与修复（2 源码 + 4 商铺 JSON + 5 测试）：[map_shop.gd](scripts/map/map_shop.gd) `_current_stock` 补 `ordinary_acquisition_allowed` 排除未解锁 `warm_jade` 占额，`ensure_stock` 先校验再落盘，`configure` 拒非零凡人低阶配额与材料混入月度装备类；[map_shop_stock.gd](scripts/map/map_shop_stock.gd) 拒空后缀 `shop_id`、收紧 `MAX_MONTH` 并跳过 `quality_index < 0`。目录按确认调整：铁匠铺移出 `t01_0067` 雷纹护臂至两宗门商铺，普通商铺清 4 重甲＋3 灵甲并补 12 轻甲（19 纯轻甲），两宗门补 18 普通法器（49 法器＋12 纯灵甲）。
已做验证：隔离运行 `blacksmith_monthly_stock_tests`（118）、`map_shop_tests`（138）、`qinglanzong_services_tests`（44）、`cultivation_revision_entry_tests`（36，退出 0）、`shop_quick_purchase_tests -Render`（91，退出 0）、`test_inventory_material_stock_tests`（212）、`shop_apprentice_discount_tests`（459），7 项合计 1098 项、0 失败；同步更新 `equipment_expansion_tests` 3 处过时护具旧断言（抱关盾、回潮软甲）后全套 1557 项 0 失败（退出 0）。留档见[03 补充复核](artifacts/review-class5-03-fix/03_月度装备货架与跨店存档_补充复核.txt)（已同步下载目录）。
未做验证：未跑全量无关回归、未改真实存档。下一步待指令按两步走审查 `CLJ-5-04`。

## 区域地图四季美术范围评估（2026-12-11）

对照游戏日历、地图路线、遭遇战与采集插图配置，建议先以区域底图体现季节，再按露天场景的视觉冲突选补插图。范围待用户决定，本次仅设计评估，未接入图片或运行游戏。

## 第 5 类审查 `CLJ-5-01` 深度重审补修与方法论落盘（2026-12-11）

新建[深度审查方法论](docs/code-review-methodology.md)并挂入 `00`/`03`，在[地图交互设计](docs/map-interaction-design.md#药材铺学徒8折与共用余额栏2026-10-14)补注折扣与加价买卖口径。完成 `CLJ-5-01` 深度重审补修（覆盖初版留档）：[map_shop_dialog.gd](scripts/map/map_shop_dialog.gd) 右键买 1 件保持侧栏数量独立、确认前先判变价再判余额、对齐校验序与境界检查、炼丹功效筛选撤回确认框、货架统一取 `buy_quote`；[map_inn_dialog.gd](scripts/map/map_inn_dialog.gd) 与 [map_screen.gd](scripts/map/map_screen.gd) 复用启动期 `food_shop`、补客栈 `busy` 锁及无变化对话不覆写 `_saved_loadout_revision`；[game_save_session.gd](scripts/entry/game_save_session.gd) 核验 `store_string` 返回值。
已做验证：隔离目录运行 `shop_quick_purchase_tests -Render`（91，退出 0）、`inn_tabs_tests`（50）、`food_rest_tests`（141）、`checkpoint_completion_tests`（26，退出 0）、`storage_capacity_limits_tests`（101，退出 0），合计 409 项、0 失败；覆盖留档见[01 补充复核](artifacts/review-class5-01-fix/01_商铺购买与右键确认_补充复核.txt)（已同步下载目录）。未做验证：未跑全量回归、未改真实存档。
已确认：`flush_pending` 离场口径保持现状。下一步待指令按两步走审查 `CLJ-5-03`（月度装备货架与跨店存档）。

## 第 5 类审查 `CLJ-5-02` 药材铺折扣与材料限购深度复审修复（2026-12-10）

完成 `CLJ-5-02` 深度复审与六项修复（覆盖初版留档）：[map_shop_dialog.gd](scripts/map/map_shop_dialog.gd) 优先余额不足红并清 `unlock_error`；[trade_rules.json](data/shops/trade_rules.json) 药材铺 `herb` 补 `subcategories: ["药材"]`（拒收硬木／粗麻布）；[map_loadout_state.gd](scripts/map/map_loadout_state.gd) 重载将 `material_purchases` 归为 `int`；[map_screen.gd](scripts/map/map_screen.gd) 补首开／跨月 `ensure_stock` 受阻提示、同步 `_saved_loadout_revision` 及悬浮 `busy`／脏标记保护；[map_shop_stock.gd](scripts/map/map_shop_stock.gd) 去热路径读盘并放宽上界至 `MAX_QUANTITY`。
已做验证：隔离目录运行 `shop_apprentice_discount_tests`（436）、`test_inventory_material_stock_tests`（212）与 `npc_fee_chat_tests`（65，实跑悬浮解锁叶伯闲聊），合计 713 项、0 失败（退出阶段含既有资源释放告警使 runner 非零）；留档见[02 补充复核](artifacts/review-class5-02-fix/02_药材铺折扣与材料限购_补充复核.txt)（已同步下载目录）。未做验证：未跑全量回归、未改真实存档。
已确认：学徒优惠仅限青石镇；悬浮解锁与初始化不触发 01 快存。下一步待指令按新方法论重审 `CLJ-5-01`。

## 第 5 类审查 `CLJ-5-01` 商铺购买与右键确认修复（2026-12-10）

完成 `CLJ-5-01` 静态审查并实施四项修复：[map_inn_dialog.gd](scripts/map/map_inn_dialog.gd) 切至「吃食」页时清空旧提示并刷新结账区，修复住宿扣费后余额与警戒色陈旧；[map_shop_dialog.gd](scripts/map/map_shop_dialog.gd) 在模式/分类/翻页切换入口调用 `_cancel_quick_purchase()`，杜绝残留确认框与切回误购；[save_checkpoints.gd](scripts/entry/save_checkpoints.gd) 新增 `flush_pending`，由 [map_system_menu_controller.gd](scripts/map/map_system_menu_controller.gd) 离场及 [save_playtime.gd](scripts/entry/save_playtime.gd) 退出前补写待决 01 快存；[map_loadout_store.gd](scripts/map/map_loadout_store.gd) 同步核验 `file.store_string` 返回值。
已做验证：补充回归断言并在隔离 `APPDATA`／`LOCALAPPDATA` 运行 `shop_quick_purchase_tests -Render`（73 项）、`inn_tabs_tests`（50 项）、`checkpoint_completion_tests`（26 项，退出 0）、`storage_capacity_limits_tests`（101 项，退出 0），合计 250 项、0 失败；前两项运行期零脚本错误，退出阶段含既有 275 资源释放告警使 runner 非零。未做验证：未跑全量回归、未改动真实存档。留档与日志见[01 审查与修复留档](artifacts/review-class5-01-fix/01_商铺购买与右键确认_补充复核.txt)（已同步下载目录）。下一步审查 `CLJ-5-02`（药材铺折扣与材料限购）。

## 文档入口整合、路线图／导航校准与历史按月归档（2026-12-10）

将核心入口 `00`（484→11 KB）重写为含七类外审全景（含第 6 类待备包与第 7 类 12-09 索引／98 项评估）、法术动效三步 SOP 与全模块路由表的状态页；`README.md`（236→50 KB）、`docs/02`（185→32 KB）、`docs/03`（205→18 KB）剥离历史动态至 `docs/archive/`，`PROJECT_PROGRESS.md`（3669→93 KB）按半月拆出 7 份归档至 [docs/progress-archive/](docs/progress-archive/INDEX.md) 并生成 `headings.tsv`（3205 条）。同步将 `02` 的 T01～T08 专题总表与旧提醒校准至 2026-12-10 真实已上线基线，在 `03` 补齐 10～12 月全部专题／面板／九张地图／11 位 NPC／代码入口，更新 `AGENTS.md` 并新增 `tools/check_docs_budget.py`。
已做验证：拆分归档无损往返哈希核验通过；`00`、`02`、`03`、`README`、`AGENTS` 与归档索引全部链接／锚点校验 0 断链；`python tools/check_docs_budget.py` 退出 0。未做验证：纯文档与检查脚本改动，未运行 Godot 测试。无未决项。

## 功法界面左栏底部提示文字移除（2026-12-10）

功法页左栏底部「尚未入门，需前往青岚宗对应山峰领悟」等不可设为主修的原因文字不再显示，其他同类提示（缺少对应灵根、尚未达到下一重境界）一并去掉；按钮仍按原条件置灰，保存失败的错误提示保留。相关三处断言改为检查按钮置灰且无提示文字。隔离目录运行 `primary_book_practice_tests.gd -Render`，70 项通过。未跑全量回归，未截图目视。

## 第 5 类「交易、炼丹与强化」审查包按 2026-12-10 源码刷新（2026-12-10）

对照 12-08 原始源码包核对当前工作区，172 份原件中有 23 份已更新（含 12-09 随身袋超额仅限跑步、大额灵石安全编码与 `can_credit_stones` 上限，以及 `map_screen.gd`、`map_loadout_state.gd`、`docs/map-interaction-design.md` 的行号变更）。在新目录 [artifacts/review-class5-20261210](artifacts/review-class5-20261210/packets/00_发送索引.txt) 重建 12 份审查包、原始源码 ZIP 和发送索引（保留 12-08 归档不覆写）：修正全部偏移行号，补入 `save_file.encode_snapshot`、`read_stones`／`can_credit_stones`、超额跑步链路（`docs/map-inventory-design.md`、`_refresh_travel_capacity`、`map_travel_state.set_running_allowed`）以及 `storage_capacity_limits_tests.gd`／`prologue_economy_tests.gd` 对应片段，并同步更新 01、04、05、06、10 件的复核问题与说明。

已完成内置与抽检校验：12 件共 981 个行号／JSON 区块逐字／逐指针核验通过，原始源码 ZIP 共 175 份原件（新增 3 份）SHA-256 一致，正式目录计数不变（7 店、6 类经营、322 基准价、22 丹方／19 成品／3 异方、181 强化配方含 28 批量符箓）。全部 14 个文件已同步至下载目录 `苍澜界-第5类审查-交易炼丹与强化-20261208` 并逐件核对 SHA-256。本次仅更新审查材料与文档，未改动游戏玩法代码、未启动 Godot、未改真实存档。下一步可从 [01 商铺购买与右键确认](artifacts/review-class5-20261210/packets/01_商铺购买与右键确认.txt)（回执码 `CLJ-5-01`）按序外审。

## 阵型配置底部复选行（2026-12-10）

「用当前阵盘布局更新已保存的道具记录」整行以原中心缩至 80%，各勾选和悬停状态共用同一背景与内边距。2K 隔离渲染中点击勾选、再点击取消，三帧文字区域的横纵位移均为 0 像素。未跑全量回归，无待办。

## 储物袋两枚强化标记放大（2026-12-10）

金菱形和金星从卡片原锚点向右下放大 20%。两张贴图已生成 mipmap，卡片现显式使用线性 mipmap 采样。在隔离的 2K 五列储物袋核对两枚标记的尺寸、锚点、纹理层级及采样方式。本次仅作静态渲染，无待办。[回春玉与柴斧](artifacts/board-item-art-20261210/enlarged-storage-badges.png)

## 主角物品悬浮框移除右下角操作提示（2026-12-10）

储物袋和己方阵盘统一移除上阵、替换装备、换盘、卸下四种提示及其整行占位。已用导引石在两个入口做静态渲染，确认正文以冷却行收尾。此次只改悬浮框排版，验证限于显示与引用检查，无待办。[实际画面](artifacts/item-tooltip-footer-20261210/tooltips.png)

## 储物袋五列卡对齐柴斧预览（2026-12-10）

预览卡宽 240，正式五列卡宽约 131.8 设计像素。强化角标及其边距、占格图的边距、卡框线宽和圆角现随卡宽同比缩放，名称使用预览字体。已在隔离的 2K 地图储物袋核对一次强化的回春玉与二次强化的柴斧，卡宽均约 176 屏幕像素。核对两种标记、占格数和角标位置，未运行交互或全量回归，无待办。[实机对照](artifacts/board-item-art-20261210/live-storage-cards.png)

## 储物袋晓岚阵盘追加位移（2026-12-10）

晓岚阵盘比上一版再右移 0.5 设计像素，累计右移 1 设计像素。隔离 2K 静态渲染确认盘面与物品同步移动。未运行交互或全量回归，无待办。

## 储物袋标题、容量与分类校正（2026-12-10）

按 2560×1440 画面调整右栏，「储物袋」标题上移 3px，容量底图和数字一起上移 6px。《引气诀》归入「关键」。打开储物袋时，顶栏「任务追踪」和「定位角色」原位置灰并禁用，返回地图后恢复。物品说明中的数值改用米白色（#F5EEDB）。

只读载入快存，在隔离场景核对全部 79、功法 19、关键 4、容量 56/100。储物袋渲染专项 28 项通过，已核对 [2K 右栏局部](artifacts/bag-polish/heading-2k.png)。未跑全量回归，本项无待办。

## 储物袋晓岚阵盘微调（2026-12-10）

晓岚阵盘在中栏整体右移 0.5 设计像素，盘面、格位与物品同步。隔离 2K 静态渲染确认盘面和物品横向各移动约 0.667 屏幕像素，纵坐标及尺寸一致。已核对配置和渲染，未跑交互或全量回归，无待办。

## 储物袋属性、阵型、搜索与悬浮提示（2026-12-10）

全屏储物袋隐藏两个地图专用键。属性零值压暗，快捷阵型增加空白提示及依赖选择／预览的禁用态；搜索框使用原生清空键。容量与关键标签说明计数口径，物品效果数量和冷却用暖金色标注，操作提示按袋内、阵盘及可用操作显示。

只读核对快速存档，复现全部 79、器物 15、功法 20、消耗 9、灵材 32、关键 4、容量 56/100，《引气诀》兼属功法及关键。隔离储物袋专项首次用程序插入文本，未触发真实输入流程，改用键盘输入后 25 项通过；已核对实际点击清空、阵型按钮及 1080p 温玉佩说明。未改真实存档，未跑全量回归。[储物袋实机图](artifacts/bag-polish/bag.png)

## 复盘选格、状态协同与战斗记录（2026-12-10）

中央详情与阵盘占格共用同一物品实例，悬停和左键查看时绘制金边。状态明细精简为施加和触发次数，保留实际贡献数值。战斗记录合并同次发动达到物品上限的资源，未命中显示浅灰。隔离复盘界面 11 项通过，核对同名武器与跨阵盘选格、缠绕措辞及 1080p 画面。恢复与结果配色专项 111 项通过，覆盖温玉佩四种气血／体力组合。未跑全量回归，无待办。[选格实机图](artifacts/replay-detail-selection/selected.png)

## Git 累计更新同步（2026-12-10）

本次同步从 `c4f80222` 起累计的工程变更，包含存档与地图切换、功法和战斗结算、随身袋跑步规则、序章 01～03 白话修订，以及地图界面、战斗动效和读数。功法生成与文案核对所需的三份源稿随仓库管理。

提交前解析 449 份游戏数据 JSON，核对本批新增的直接资源引用、文件大小和文本凭据模式。功法注册、强化详情和法术文案三项只读检查通过。本轮为代码同步，游戏功能验证见各项实施记录。

## 战斗五项状态数值统一描边与阴影（2026-12-10）

护甲、灵盾的当前值、斜杠和上限改用 2px 纯黑描边。气血、体力、灵力的数值绘制复用战斗标签的黑色阴影，向右、向下各偏 1px。已在隔离的 2K 木傀战斗画面同屏核对五行读数，代码差异空白检查通过。仅调整文字绘制，未跑全量回归。

## 战斗护甲、灵盾与三条资源数值样式核查（2026-12-10）

已核对战斗主题和两处数值绘制代码。护甲与灵盾使用 16 号暖白字、1px 深灰描边，并继承右下黑影。气血、体力、灵力使用同字号同字色，自绘 2px 纯黑描边，斜杠两侧各留 5px。本次仅查代码，未修改界面或运行渲染。后续若统一样式，可复用三条资源的数值组件。

## 战斗入阵暗幕直接接续装备与法术扫光（2026-12-10）

入阵 3、2、1 秒期间覆盖扫光起点的暗幕，细环结束后，普通物品按自身周期向下扫，法术按元素色顺时针扇扫。盘面与拖动预览共用表现，复盘隐藏冷却。保留外段亮芯宽度，圆心附近约前 20% 半径的亮芯、辉光和光尾渐显。2K 隔离战斗核对置换铁锤 14 项，火法与雷法 22 项，并对照同进度下的圆心渐淡前后画面。未跑全量回归。[入阵衔接](artifacts/battle-sweep-handoff/handoff.png) · [火雷同帧对照](artifacts/battle-sweep-handoff/comparison.png)

## 战斗置换入阵细环与整数秒（2026-12-10）

战斗置换新物品的入阵等待接回右下角细圆环，环心纯白整数由原小圆环 10 号放大到 20 号，盘面与拖动预览一致。2K 隔离战斗执行匕首换锤，核对暂停时 3 秒及继续后的 1.75、0.50、0 秒，画面依次显示 3、2、1 和普通轮转环，6 项检查通过；未跑全量回归。[实机四帧](artifacts/battle-entry-ring/entry.png)

## 法术冷却衔接现有待发与施展效果（2026-12-10）

独立预览撤掉额外的就绪金边、法术触发闪边，直接用游戏的 SpellSlotParticles 渲染手动待发亮边及手动确认、自动施展时的元素粒子。核对了 300 帧合成动图及木法待发画面，未改游戏逻辑。待审。[衔接预览](artifacts/cooldown-sector-preview/cooldown-with-spell-slots.webp)

## 冷却扫光层次独立预览（2026-12-10）

核对《口袋修仙 Demo》客户端的招式扇扫渐变、区域明暗与就绪呼吸，以及周期道具的渐变填充、高光和边缘辉光。独立样片在法术元素色扇扫后加渐淡光尾，装备白色下扫增加银白反光带；上排第三格示范就绪等待。已解码核对 300 帧、12 秒循环，并查看中段帧。待审，正式游戏继续使用粗环。[新版动图](artifacts/cooldown-sector-preview/layered-cooldown.webp)

## 法术扇形与装备向下扫描的独立预览（2026-12-10）

核对本地《口袋修仙 Demo》0.1.32f2，ModSDK 公开冷却参数，客户端界面资源另有招式顺时针扇形和周期物品从下往上的进度色层。本项目按玩家指定方向做 4×3 独立预览：法术整格以元素色顺时针扇扫，武器、防具和玉佩以白线自上而下退暗，多格装备沿整件高度扫过。预览暂用 42% 黑幕、2px 亮线；已解码核对动图共 240 帧、12 秒循环。正式游戏继续使用现有粗环，待审。[最新动图](artifacts/cooldown-sector-preview/spell-sector-equipment-scan.webp)

## 阵盘冷却扇形扫边独立预览（2026-12-10）

截取游戏内九格法术阵盘，用同一组 4 秒和 6 秒周期生成现用粗环与扇形退暗对照。新效果顺时针露出原画，用元素色标出扫边；等待就绪的格子有 0.12 秒亮边，立即重启冷却的格子直接进入下一轮。已核对独立动图为 300 帧、12 秒循环，并查看解码后的画面。该方案待审，游戏继续使用粗环。[并排动态预览](artifacts/cooldown-sector-preview/cooldown-comparison.webp)

## 阵盘冷却环向内加粗（2026-12-10）

物品右下角移除冷却秒数与就绪字样。进度弧和底轨各加粗至原宽两倍，原外缘和锚点固定。战斗阵盘、拖动物品时的预览以及突破阵盘共用这套绘制。已在 2K 战斗中核对赤鬃燎猪阵盘上 5 件物品的冷却环；仅验证呈现，未跑交互或战斗回归。无待办。[实机局部](artifacts/battle-cooldown-ring/battle.png)

## 战斗血量取整、朱红飘字与纯黑数字描边（2026-12-10）

木傀战斗同帧对照确认原 1px 描边实际绘在数字和斜杠上，但较淡。已对照原色 1px、纯黑 1px、纯黑 2px，游戏采用纯黑 2px。双方当前气血和扣血飘字均向上取整，血条比例和结算保留小数，扣血飘字为亮朱红。已验证木傀 281.9 显示为 282 / 500、低于 1 点时显示 1、归零显示 0。防护飘字及流血专项共 238 项通过；旧伤害／毒蚀套件中 21 项伤害倍率、派生数值和日志预期与当前结算不符，该套件本次气血取整与精度断言通过。未跑全量回归。[2K 实机描边对照](artifacts/battle-hp-readout/outline-comparison.png) · [木傀受击飘字](artifacts/battle-hp-readout/hit.png)

## 战斗头像状态框正负配色与层数底衬（2026-12-10）

敌我双方的增益改用青玉色外框，减益改用朱红色外框。层数、次数和秒数的白字使用随数字宽度收放的小黑底，无读数时底衬隐藏。1080p、2K 木傀场景渲染通过，核对双方 35 项状态的框色、八列换行、生机 6 层、灼烧 12 层及麻痹无底衬，并检查灼烧从 12 降到 6 再清零时的底衬。仅做本项视觉验证，无待办。[2K 实机局部](artifacts/status-frame-design/polarity/frames-active-1440.png)

## 任务追踪栏金框同步、定位时长与地点名牌（2026-12-10）

金框着色器继承面板透明度，任务追踪栏再次展开时，边框与底色一起显现。角色定位回正用时改为 0.60 秒。Alt 地点名牌的文字向下偏移 1 个屏幕像素。渲染对比确认透明端点与完全隐藏时逐像素相同，半透明阶段可见边框和底色；1.0、1.6 两档缩放下的白色字形均实测下移 1px。角色定位专项 16 项通过。追踪栏专项首次窗口运行有 4 项时序相关断言失败，固定 60 帧的窗口和无窗口复测均为 37 项通过。未跑全量回归。

## 角色定位缓动、任务追踪栏过渡与战斗读数描边（2026-12-10）

定位镜头以 0.30 秒先快后慢回正，任务追踪栏以 0.15 秒淡入淡出并横移 8 个设计像素。双方三项战斗资源数字和斜杠的 1px 描边加深至 `#090B0D`。隔离青石镇验证镜头回正与拖动接管 16 项、追踪栏快速折返及弹窗拦截 37 项通过，已核对 2K 木傀战斗双方状态条。未跑全量回归，无待办。[主角状态条](artifacts/map-motion-review/player.png) · [敌方状态条](artifacts/map-motion-review/enemy.png)

## 战斗状态数值描边核对（2026-12-10）

核对双方气血、体力、灵力的状态条数值。当前值、斜杠与上限均绘制 1px 深灰描边（`#192025`），自绘流程没有绘制主题阴影。本次仅查阅源码，无游戏修改或运行验证。

## 任务追踪清单图标与右上角云纹（2026-12-10）

地图顶栏的任务追踪按钮改为三行圆点清单，定位按钮下方移除金色云纹，底部横线延伸至右侧。已核对任务追踪默认键为 F，角色定位仅由按钮触发。青石镇 1080p 与 2K 静态渲染通过，已查看右上角近景。本次仅验证视觉，无待办。[实机近景](artifacts/map-task-list-icon/buttons.png)

## 七系法术格亮边和散发粒子（2026-12-10）

已接入七系候选配色，按法术本身的元素选取亮芯、柔光、粒子和尾迹颜色。较大的光点分别采用星芒、叶芒、水滴、火星、岩屑、风弧和折电轮廓。沿用已认可的光带宽度、满亮时长和散发节奏。隔离木傀场景逐系运行渲染，庚锋剑、青木刺、寒月刃、赤焰刃、岩罡锤、风羽矢、雷光指的自动发动和手动等待／确认均通过。已查看实机同帧对照并核对 68 帧同步动图，待审阅配色。未运行完整回归。[同步动图](artifacts/spell-slot-particles/elements/seven-spell-slots.webp) · [同帧静态图](artifacts/spell-slot-particles/elements/seven-spell-slots.png)

## 角色移出视野时的定位按钮微光（2026-12-10）

区域地图在角色完全离开可视范围时，于定位按钮上方播放略微提亮的金色呼吸光环，采用 `ui_zhuangbeishengji_2` 原图和双层动画，播放速度为原速的 1.5 倍。青石镇隔离场景定向验证 10 项通过，核对了画内、部分可见、完全离屏、动画层级与速度、重新定位后收起，并查看了两种状态的渲染。未逐图游玩，无待办。[画内](artifacts/map-locator-glow/in-view.png) · [画外](artifacts/map-locator-glow/offscreen.png)

## 法术格金边和散发粒子提亮（2026-12-10）

按参考图将细边改为白金亮芯、琥珀内沿和柔光外缘组成的宽光带。发动时约 0.22 秒满亮，32 颗光点沿四边分批散开，0.72 秒消退。手动待发使用同款金边持续呼吸。已在隔离木傀战斗运行对应 Godot 渲染，核对青木刺的自动发动、手动等待与确认、缺灵力收起和消退。2K 同帧对照及两种动图已查看关键帧。未做全量回归。[同帧对照](artifacts/spell-slot-particles/spell-slot-gold-comparison.png) · [自动](artifacts/spell-slot-particles/automatic-gold.webp) · [手动](artifacts/spell-slot-particles/manual-gold.webp)

## 战斗法术格自动散发与手动待发粒子（2026-12-10）

自动法术实际发动时沿格边向外散发金色粒子。手动模式在满足施展条件后沿边等待，确认成功后散开。已用隔离木傀战斗的青木刺核对自动发动、手动持续等待、缺灵力收起、成功施展及消退。以 2K 场景录制自动 22 帧、手动 36 帧近景。手动通过已有命令验证，当前玩家入口仍为自动施法。未跑完整回归。[自动动图](artifacts/spell-slot-particles/automatic-spell-slot.webp) · [手动动图](artifacts/spell-slot-particles/manual-spell-slot.webp) · [战斗展示规则](docs/battle-replay-design.md#战斗法术格的待发与施展反馈2026-12-10)

## 地图顶栏气血数值与右上角按钮（2026-12-10）

气血数值改为珊瑚红 `#FF727D`。任务追踪和角色定位按钮分别以自身中心缩小 15%，在 1920 基准布局中各右移 4px、上移 4px。青石镇静态预览已核对 1080p 和 2K 的配色及按钮位置。本次仅验证视觉，无待办。[1080p 顶栏](artifacts/map-header-polish-20261210/header-1080.png) · [2K 顶栏](artifacts/map-header-polish-20261210/header-1440.png)

## 区域地图角色定位按钮（2026-12-10）

九张区域地图的共用顶栏已接入角色定位。点击右上圆形准星后，以当前缩放将镜头移向角色，在小人身上播放原始 `ui_jihuoguangquan` 光环两秒。青石镇隔离存档实机点击验证 13 项通过，覆盖角色居中、边缘限位、行走跟随、重复点击重新计时、到时收起和菜单拦截。已核对 1080p 渲染，未逐图游玩，无待办。[实机全图](artifacts/map-player-locator/locator.png) · [地图交互规则](docs/map-interaction-design.md#区域地图角色定位2026-12-10)

## Alt 地点名牌仅显示在正方形路牌节点（2026-12-10）

区域地图按当前路牌可见性筛选地点名牌，含临时任务路牌。青石镇实机确认客栈显示名称、客栈前街口保留圆点；按住 Alt 期间临时路牌出现及撤去也已验证。定向检查 16 项通过，未逐张地图游玩，无待办。[青石镇实机近景](artifacts/map-location-names/inn-signed-only.png)

## 区域地图按住 Alt 显示地点名称（2026-12-10）

共用区域地图已接入地点名牌，在可见有名节点的圆点位置显示白色华为字体，层级高于玩家。松键或窗口失焦即恢复圆点。已导入名牌贴图并开启 mipmap。在隔离的青石镇场景验证按键、跨帧保持、松开、失焦、探索可见性、空名节点和层级，最终定向渲染 13 项通过，已核对小人所在的客栈近景。未逐图手动游玩，无待办。[实机近景](artifacts/map-location-names/inn.png)

## 九种持续型符箓头像标记核对（2026-12-10）

已对照物品表、符箓结算和头像展示，核实九张符的基础效果。避锋符角标显示剩余抵挡次数，其余八张显示剩余战斗秒数。此次为现状答疑，未改游戏或运行测试。

## 战斗头像状态方框全量接入（2026-12-10）

双方头像栏的 21 个七系状态、5 个特殊状态和 9 个符箓效果均已使用独立渐变方框。按已确认的八枚试样延展配色，逐项指定底色、荧光和光区；修正密集排布时第五行被阵盘上沿遮住的问题。隔离存档运行 Godot，定向核对双方 35 个槽位及材质、八列换行、灼烧 12 层和无角标的麻痹，已查看 1080p 和 2K 渲染。此次只改战斗展示，未跑玩法回归或鼠标检查。[2K 全部图标](artifacts/status-frame-design/frames-all-1440.png) · [1080p 生效状态](artifacts/status-frame-design/frames-active-1080.png) · [展示规则](docs/battle-replay-design.md#战斗头像状态方框2026-12-10)

## 半宽空白委托按钮（2026-12-10）

以附件为编辑目标，通过内置 imagegen 移除莲花、文字及其阴影，保留双层金边、四角装饰和深青底面。将成品校准为1086×724 RGBA PNG，确认可见边框由2066×444缩为1033×444，按钮外透明。作为独立素材交付，已目视检查并核对透明通道，未运行游戏。[半宽空白按钮](output/imagegen/委托按钮-半宽空白.png)

## 战斗状态方框配色复核（2026-12-10，设计试样）

用同一组当前原画（含已更新的雷盾）对照上轮及建议底色：生机偏冷叶青、毒蚀偏黄橄榄，流血调整为暗绯，附炎、冻结、雷盾收敛同色底光，保留灼烧和轻灵配色。已查看木傀石阶、叠翠峰背景上的 2K／1080p 尺寸静态试排。候选色待审，游戏尚未接入。[配色复核对照图](artifacts/status-frame-design/battle-status-palette-review.png)

## 雷盾图标 24 刷新 Godot 缓存（2026-12-10）

用户更新 `assets/UI-battle-icon-24.webp` 后已重新导入。缓存源哈希与新 WebP 一致，雷盾配置加载新版 315×315 贴图，mipmap 正常。导入图的 Alpha 与源图全量一致，完全不透明像素也一致。RGB 差异仅出现在 Alpha 不超过 19/255 的边缘，符合既有透明边缘修补。本次仅核对导入及实际资源读取，未重跑战斗流程，无待办。

## 地图顶部状态栏全部文字与数值提亮（2026-12-10）

提亮姓名、境界、日期、四项资源的标签和数值、灵石及历练。各资源数值沿原色系向白色提亮 30%，日期由 `#FFF0CE` 调为 `#FFF5DD`。隔离青石河湾静态预览逐项核对 15 个控件亮度上升、四条进度条的着色与原版一致，2K 和 1080p 截图已确认。仅验证视觉，未运行交互或玩法流程，无待办。[2K 实机状态栏](artifacts/map-header-text-20261210/after-1440.png)

## 战斗状态方框按单项原画取色（2026-12-10，设计试样）

已按反馈修订方案。核对现有七系及特殊状态原画，用附炎、灼烧、生机、毒蚀、流血、冻结、轻灵、雷盾制作[八枚状态及独立渐变对照](artifacts/status-frame-design/battle-status-individual-gradients.png)。每项从原画选光色，按轮廓与状态含义安排亮区，右下为角标留暗部。已查看静态合成图；待审阅，尚未接入游戏。

## 战斗播控缩小 10% 并调整半速按钮图样（2026-12-10）

战斗抬头五枚方形按钮和间距以整排中心等比缩小 10%。半速按钮上方为「0.5」，下方复用正常播放三角轮廓的半尺寸版。静态木傀场景核对两种分辨率的方形、等距和居中，2K 实测边长约 40.73 像素、间距约 9.67 像素。已目视半速图样。此次仅验证静态显示，未运行鼠标或战斗流程，无待办。[2K 近景](artifacts/battle-time-art-20261210/playback-compact-1440.png) · [1080p 近景](artifacts/battle-time-art-20261210/playback-compact-1080.png)

## 战斗状态图标独立方框试样（2026-12-10）

使用现有附炎、灼烧、生机、流血、冻结和雷盾图标，在试炼木傀场景石阶上对照裸图与加框效果。候选样式为 34×34 设计像素、灰金细边、青灰／灰胭脂内侧渐变，保留右下角标。已查看静态合成图，待确认视觉方向后再接入战斗界面并验证实际排布。本次未改游戏代码。

## 九张区域地图角色倍率统一为 100%，基准身高 95（2026-12-10）

已更新三张有专用倍率的地图、男女主凡人和炼气期的 12 套动作显示高度及图集生成参数。逐帧读取 564 个播放帧并核对全部九图，站立、走路、跑步的可见高度中位数均为 95 地图像素。使用 Godot 在隔离目录渲染白沙村，男女主 1080p 默认视角身高均约 82.0 屏幕像素，9 项检查通过。其余地图采用静态核对。[角色尺寸规则](docs/map-player-design.md#区域地图角色可见身高2026-12-10)

## 战斗计时底图调至 80% 并垂直居中文字（2026-12-10）

计时器底图在 2560×1440 下按原像素的 80% 显示，数字和「秒」字按各自可见字形垂直对齐蓝色内框中心。隔离木傀场景静态渲染，核对 2K 和 1080p 的 `00.00`、`01:23.45` 两种宽度，字形中心偏差最大约 1.04 屏幕像素，底图可见边与播控之间分别约留 8.1 和 6.1 像素。未运行计时和交互流程，无待办。[2K 近景](artifacts/battle-time-art-20261210/timer-80-1440.png) · [1080p 近景](artifacts/battle-time-art-20261210/timer-80-1080.png)

## 区域地图圆点、路牌与路径缩放核对（2026-12-10）

静态检查九张区域布局。圆点、路牌及内图、路径和地图内任务定位标均随 MapContent 按图宽适配与视图缩放。圆点和路牌另用布局里的局部尺寸，河湾圆点为 0.192647，其余八图为 0.224。各图路径主线宽 4 地图像素。角色倍率在生成主角时应用。本次为规则核对，未变更运行配置或启动引擎。

## 战斗计时器底图按 70% 显示（2026-12-10）

按 2560×1440 实机预览口径，将计时器底图从原像素的约 55.4% 调至 70%，以计时器原中心等比显示。底图使用独立容器定位，计时数字与播控沿原布局。木傀场景静态验证 2K 实际绘制区为 429.8×130.2 像素，1080p 随战斗界面比例缩为 322.35×97.65 像素。两种分辨率均核对居中及播控间距，未运行计时或交互流程，无待办。[2K 近景](artifacts/battle-time-art-20261210/timer-70-1440.png) · [1080p 近景](artifacts/battle-time-art-20261210/timer-70-1080.png)

## 战斗计时器原像素预览（2026-12-10）

在同一个 2560×1440 木傀场景渲染现行底图和 1:1 原像素底图。651×217 素材的裁切区为 614×186，当前等比显示约为原像素的 55.4%。预览以同一中心单独将底图放至 1 个源像素对应 1 个屏幕像素，计时数字和播控按现行位置展示。已核对比例与截图，本轮仅作静态预览，布局采用待定。[现行尺寸](artifacts/battle-time-art-20261210/timer-current-size.png) · [原像素效果](artifacts/battle-time-art-20261210/timer-original-size.png)

## 九张区域地图男女主显示尺寸核对（2026-12-10）

按现用精灵图的逐帧可见范围（Alpha≥128）取宽高各自的中位数，对照九张区域图的底图宽度、角色倍率及默认 125% 地图缩放。凡人与炼气期男女主三种动作在通用基准下的可见高度均为 106.4 地图像素，各动作宽度随造型与姿势而异。白沙村、青禾原和青岚宗有独立倍率。已静态核对 12 套动作和全部九图，未运行游戏或修改显示配置，无待办。[角色缩放](scripts/map/map_screen.gd#L2608) · [动作配置](data/maps/player.json)

## 战斗计时器换用新版底图（2026-12-10）

将下载目录的 `battle-time.png` 按 651×217 原尺寸编码为无损 WebP，覆盖 `assets/battle-time.webp`。原 PNG 和 WebP 的解码 RGBA 逐像素一致，Godot 导入已完成，缓存源哈希匹配新版。2K 木傀场景已核对实际计时底图、自动裁切和数值显示。此次仅做静态素材验证，未运行计时流程，无待办。[计时器近景](artifacts/battle-time-art-20261210/timer.png)

## 储物袋物品卡角标再次微调（2026-12-10）

强化标记从左上角向右下再放大10%，边长由28.8增至31.68设计像素。占格示例再右移、上移各3像素。旧版战备卡竖排名称多留3像素以避让强化标记。Godot D3D12 静态渲染175项检查通过，已目视核对柴斧卡。未运行交互或战斗流程，无待办。[物品卡近景](artifacts/board-item-art-20261210/storage-card-corner-refinement.png)

## 储物袋强化标记放大与占格示例微调（2026-12-10）

强化标记以左上角为基准向右下放大20%，占格示例向右、向上各移5设计像素。旧版战备卡的竖排名称为放大的标记多留5像素。已在 Godot D3D12 静态渲染中核对两种卡宽、强化标记尺寸和占格位置，175项通过，并目视核对柴斧卡。未运行鼠标或战斗流程，无待办。[物品卡近景](artifacts/board-item-art-20261210/storage-card-corner-sizing.png)

## 储物袋强化标记右下微调（2026-12-10）

物品卡左上强化标记右移、下移各5设计像素，新偏移为右6、下8。隔离 Godot D3D12 静态渲染通过175项检查，已目视核对柴斧卡。未运行交互或战斗流程，无待办。[物品卡近景](artifacts/board-item-art-20261210/storage-badge-offset.png)

## 覆盖存档时的位置预览闪烁已修复（2026-12-10）

右侧预览按档位和存档内容识别正在渲染的截图，同槽覆盖直接从原预览切换至新图。已用 Godot 隔离渲染验证首次保存、连续覆盖、截图生成时切到另一档、旧档地区图及登记失败后重试，19 项断言通过。退出时引擎报告 3 个对象未释放。未操作真实存档，未跑全库回归。[存档位置截图](docs/game-entry-points.md#存档位置截图与返回菜单黑场2026-11-29)

## 阵盘与储物袋角标按格框、卡框定位（2026-12-10）

阵盘强化标记独立定位在占用区域左上角，采用右8、下5设计像素内距，覆盖战斗、储物袋阵盘和阵型预览。储物袋物品卡的强化标记沿用卡片左上角，右上占格示例从展示区坐标改为卡片右上角锚点。隔离 Godot D3D12 渲染核对1080p、2K、单格玉佩、双格柴斧及两种卡宽，175项通过。此次仅验证静态布局，未运行鼠标或战斗流程。无待办。[阵盘与卡片近景](artifacts/board-item-art-20261210/anchored-corners.png)

## 战斗三色资源图标按模板统一尺寸（2026-12-10）

核对三张 376×376 图的圆框主体边界一致。战斗双方共用 `306×306` 正方形裁切，左上坐标为 `(35, 32)`，将 Alpha 至多为 1/255 的外围残像素排除在显示范围外。三枚外框同中心且宽均约 31.8 设计像素。2K 木傀场景实机核对双方各三枚图标的裁切、32×32 显示槽及 mipmap，渲染退出码为 0。此次仅验证静态显示，未运行战斗流程或交互，无待办。[主角近景](artifacts/battle-resource-icon-alignment-20261210/player.png) · [敌方近景](artifacts/battle-resource-icon-alignment-20261210/enemy.png)

## 阵盘五角星定位核对（2026-12-10）

战斗阵盘把强化标记挂在物品图控件上，两颗星都用该控件左上角的同一局部偏移。回春玉与温玉佩的可见中心不同，图片在格内校正居中时，标记也跟随移动。已对照用户截图及正式布局代码，此次仅核对原因，未改动定位或重新运行游戏。

## 战斗气血与灵力图标换图并刷新缓存（2026-12-10）

将下载目录的 `UI-player-zhuangtai-qx.png` 和 `UI-player-zhuangtai-ll.png` 按 376×376 原尺寸转为 VP8L WebP，解码 RGBA 与 PNG 逐像素一致。用原路径替换两张战斗图标，旧版留在本次备份目录。Godot 导入成功，缓存源哈希匹配，隔离 2K 木傀场景中双方均实际显示新版并启用 mipmap。

两张新图的可见圆形主体在源图上已对齐体力图，外侧极淡像素仍把两张图的裁切宽度拉至 375 源像素。现行 32×32 等比取图后，气血与灵力主体均约 25.9 设计像素，体力约 31.8。本轮仅替换素材并静态验证。素材替换无待办，已有游戏窗口可重开加载新图。[采用清单及实机近景](artifacts/battle-resource-icons-20261210/)

## 阵盘强化标记右下微调与法器颜色核对（2026-12-10）

强化标记在上一版基础上右5／下5设计px，当前局部位置(-4,-7)，战斗、储物袋阵盘及阵型预览共用。核对用户截图实际为养息珠、回春玉、温玉佩，均下品；本次修正诊断样本，避免混用上轮藏灵佩／回春佩。16方向叠层原用于深色轮廓，并非提升原图细节，现阵盘已关闭。回春玉同尺寸原生渲染的默认显示与阵盘shader逐像素一致，和同背景源RGBA合成的RGB平均绝对差各通道不足0.01/255，未发现额外偏色，不改源素材或添加饱和度增强。

隔离APPDATA／LOCALAPPDATA，D3D12 Mobile渲染：颜色对照正常退出，阵盘专项122项0失败、退出0，1080p／2K及地图阵盘／阵型预览已检查。证据artifacts/board_item_color_probe.stdout.log、board_item_render_tests.stdout.log与board-item-art-20261210/color-probe.png、battle-after-2560.png。未跑鼠标、玩法或全量回归；真实存档未动。无待决，重启游戏查看最新标记。

## 播控移至计时器下方、资源数字描边与开场淡出（2026-12-10）

五枚播控及设置按钮整体移到计时器下方并水平居中。双方气血、体力、灵力以及护甲、灵盾数值和斜杠增加 1 设计像素深色描边。战前显示 Logo 和对阵徽章，开战后同步在 0.5 秒内淡出。已在隔离的 2560×1440 木傀场景核对布局、淡出中途和结束、立即暂停、重开及快速进入复盘时的徽章显示。仅验证本次显示调整，未跑鼠标和全量回归。无待处理项。

## 阵盘物品去除叠加切边、改善缩小细节与移动强化标记（2026-12-10）

调查确认代表素材627×627、无损导入、完整mipmap及size_limit=0，无导入降采样。原生六列对照显示：紧裁Atlas关闭filter_clip并无明显改善，16层半像素实色轮廓会将半透明装饰和边缘残点压黑，直接关闭mipmap反而锯齿明显。阵盘普通物品现保留源alpha、关闭附加轮廓，继续线性mipmap并以-0.35轻微采样偏移保留细部；不改变源图、位置、大小或法术专用显示。强化标记仅阵盘场景左10／上15设计px（1,3→-9,-12），共用add_to_board覆盖战斗、储物袋阵盘与阵型预览，物品卡／缩略图保持。规则维护于docs/map-inventory-design.md。

隔离APPDATA／LOCALAPPDATA，原生D3D12 Mobile启动并渲染实际木傀战场，board_item_render_tests最终122项0失败、进程退出0；六个实际物品、1080p／2K前后截图、地图阵盘与已存阵型预览、mipmap／shader／角标偏移及普通物品卡位置保持均核对，2K实机近景已目视。仅系统证书回退提示，未运行鼠标、战斗结算或全量回归，未动真实存档、未提交推送。证据artifacts/board-item-render.stdout.log、board-item-render.stderr.log、board-item-art-20261210/comparison.png及battle-before/after截图；采样对照sampling.png。关闭旧游戏再运行查看，无待决。

## 战斗三项资源图标尺寸核对（2026-12-10）

核对战斗头像栏引用及三张 WebP 的 Alpha 边界。气血、体力、灵力分别使用 `UI-player-zhuangtai-qx.webp`、`UI-player-zhuangtai-tl.webp`、`UI-player-zhuangtai-ll.webp`，源画布均为 376×376。控件使用含低透明边缘的非透明范围裁图，再等比放入 32×32 设计像素。按 Alpha 不低于 128 估算，三枚圆形主体宽度约 27.4、31.8、28.1 设计像素。此项为静态资源核对，未运行 Godot，无待办。[加载和裁切代码](scripts/ui/party_member_card.gd#L158)

## 战斗界面两版画面对照（2026-12-09）

对照实机截图、概念图及现有阵盘、状态图标、资源数值和对阵徽章实现，整理了短促发动粒子、状态独立方框、数字描边和按阶段展示徽章的建议。用户喜欢粒子与状态方框，明确排除覆盖物品的扇形冷却。具体样式待选，本次仅作设计评估，未改游戏或运行测试。

## 引雷印 v6 正式接入（2026-12-09）

《雷罡镇狱诀》第三重已采用用户确认的 v6 位置与 v3 原图。正式注册表和预览室使用同一对起手、命中图集。正式动效现为 28/56。[木傀实战全幅、近景与复录入口](output/vfx/canglan-spells/thunder_06-v6/README.md)

独立木傀观察场从正式注册表读取导入纹理，实测贴盘点相对敌方头像中心右 4、下 40.001 设计像素。基础本体在起手 12 帧期间未提前生效，第 13 帧（0.40 秒）木傀气血 500→482、雷印 0→6、默认命中音一次。第二次施放在到达时闪避，核对无伤害、加印或命中反馈。预览室正式图集字节、锚点已核对。导入退出码为 0，日志另有系统证书与旧头像备份 UID 提示。本次只验本体命中与闪避，未单跑强化或重导发布包。

## 引雷印 v6 整体左下移（2026-12-09）

在 v5 基础上左移 6、下移 15 个战斗设计像素，起手和命中共用新位置。木傀实战中测得贴盘点位于头像中心右侧 4、下方 40.001 个设计像素，预览室已核对两段位置。[全幅木傀实战与头像近景](output/vfx/canglan-spells/thunder_06-trial-v6/README.md)待审。

## 引雷印 v5 整体右下移（2026-12-09）

候选图集继续沿用 v3。已同步调整起手和命中的播放锚点，实战相对 v4 测得右移 10.0002、下移 15.0004 个战斗设计像素，累计落点在敌方头像中心右 10、下 25。预览室读回的两段位置一致。[全幅实战与头像近景](output/vfx/canglan-spells/thunder_06-trial-v5/README.md)待审。

## 第 7 类 03《潮声归处与母亲》正式接入（2026-12-09）

03 与 03A 三项静态复核通过后，已将审定正文的六个来源区块与本地游戏逐项对齐。四个 JSON 共 27 处差异已接入，涉及归家主线、母亲闲聊、《潮声归处》手记和宗门家书节点。另两块（叶伯信件正文、母亲家入口）原已一致。既有说话人顺序、奖励句位及旧指导前 17 句保持兼容。对白文稿同步见[序章接入记录](docs/序章任务/05_实施衔接与待办.md#潮声归处与母亲审定对白接入2026-12-09)。

Godot 4.7.2 使用隔离 APPDATA／LOCALAPPDATA。归家流程 134 项（含提前回村、交信、旧指导半读与已读）、准备段 85 项、药铺连播 42 项（含商路未完及已完两版托信）、日常对白连续性 75 项、宗门家书展开 22 项通过。另以男女两份创角存档在 1920×1080、2560×1440 的正式对白控件逐句核对重逢、指导、两版准备和报喜，646 项分别在 headless 及 Windows OpenGL 渲染窗口通过。六组去重共 1,004 项，0 失败。药铺旧测试同步为现行 N12、50 灵石；家庭旧测试按先谈河湾、重逢第四句母亲开口及实际插图退场信号校验。未做人工逐句通玩或全库回归。下一件可送 04《青岚初阶与灯下两封信》。

## 引雷印 v4 整体下移（2026-12-09）

沿用 v3 图集，在起手与命中两段同步调整播放锚点，方印、石盘和盘上雷纹整体下移 10 个战斗设计像素。隔离木傀实录核对全部 30 帧，与 v3 同帧对照；第 13 帧落印，实测纵向偏移 10.0002 设计像素。预览室已读到相同锚点。当前候选待审。[实战全幅与头像近景](output/vfx/canglan-spells/thunder_06-trial-v4/README.md)

## 随身储物袋超额只限制跑步，剧情赠物直接到账（2026-12-09）

已接入[随身袋容量规则](docs/map-inventory-design.md#随身袋超额与地图跑步2026-12-09)。购买、任务赠礼、采集、炼丹、以物换物、仓库取回／撤销，以及地图和战备的卸装、换盘等操作均可增加随身物品种类。超额时可步行，负重回到额度内时同一路线恢复跑步。住所仓库按自身额度检查存入。晓岚和导引石直接写入物品及领取收据；旧存档已暂存的河湾赠礼可在超额时按原收据领取一次，已结项且未获赠盘的特殊档仍沿原进度。下载目录 00、02、18 已同步。下方 03A 回执中的“满袋暂存”及“仅本次超一格”记录的是改动前的行为和早期方案。03 全章对白仍待接入。

验证使用 Godot 4.7.2 和隔离 APPDATA／LOCALAPPDATA。容量 101、仓储默认 45、仓库侧栏 111、地图装备 141、法术免容量 505、炼丹 167、土地庙互助 84、医馆 157、赠盘解锁 50、旧赠礼兼容 28 项 headless 通过。《河湾逢险》渲染专项 181 项通过，包含正常采药超额直接入袋；headless 转场及标准渲染运行器曾超时，使用更长外部时限在渲染模式完成。同一份专项只计最后结果。另以正式创角资料预置至送医前，直接实测收书／盘、重读、继续领物与恢复跑步资格 24 项。合计 1,594 项通过。未做全库回归、人工全程游玩或导出。

第 5 类 12 份外审包仍是 12 月 8 日的源码快照，包含旧的随身袋容量校验；用于审现行容量与炼丹产出前须更新快照。

## 引雷印 v3 调整石盘摆放（2026-12-09）

沿用 v2 石盘原画，绕头像中心的贴盘点逆时针回正约 12.7°。已用同一施法帧对照 v1 圆环、v2 斜盘和 v3 石盘，左右盘沿已摆平，前侧厚边仍可见。木傀候选实录核对 30 帧和第 13 帧落印；预览室已读取 v3 两张图集。待审阅。[全幅实战、头像近景和源稿](output/vfx/canglan-spells/thunder_06-trial-v3/README.md)

## 引雷印 v2 盘面与落点修订（2026-12-09）

按用户反馈将印底贴盘点移回敌方头像正中心，参照本体原图重画倾斜的暗紫石盘、厚前沿和分段金扣。落印后的电纹顺盘面展开，两段沿用相同的帧内锚点。预览室已核对 v2 两张图集与头像中心坐标。隔离木傀实战逐帧核对起手、接触与雷印层数；第 13 帧气血 500→482、雷印 0→6，命中音一次。当前候选待审。[全幅实战、同场头像近景与源稿](output/vfx/canglan-spells/thunder_06-trial-v2/README.md)

## 引雷印 v1 绘制与木傀试播（2026-12-09）

按已确认锚点将印盘中心放在敌方头像宽 50%、高 75% 处。完成两张逐帧图集，预览室已显示第三重候选。隔离木傀实战中前 12 帧起手，第 13 帧扣血 500→482、加 6 雷印、默认音一次。逐帧检查两段共用的锚点与播放时序。仅制作未强化本体候选，待用户审阅后接入。[全幅、近景与源稿](output/vfx/canglan-spells/thunder_06-trial-v1/README.md)

## 第 7 类剧情外审 03A 收口，04 可送审（2026-12-09）

已收 `CLJ-7-03-FIX`。早访母亲家的知情顺序、指导与准备的旧档续读、报信托信与宗门家书三项均通过外部静态复核。下载稿 03 的两段准备开头三句相同，赠导引石在指导第 19 句，交信在托信第 1 句。03 与 04 的 `letters` 节点一致。04 常规与出游版医馆辞别第 20～22 句均谈及医术与灵药，第 26 句均嘱咐安顿后写信。04 整件待外审，下载目录发送索引已更新。

项目侧以 Godot 4.7.2 headless、隔离 APPDATA／LOCALAPPDATA 和正式创角白名单构造四种状态，共 28 项检查，全部得到预期结果，含两处现行限制。正式 40 格满袋时，凡人能领取母亲的导引石；炼气已有同种石可叠放，无同种石则拒领，未新增领取收据，原游标和存档字节均保留，重读仍待领。该赠礼的关闭操作也走收取。另以河湾已结项、无晓岚收据、仅有基础行囊且仓库无盘的凡人档验证：医馆不会重播赠礼，也无解锁瀑下静台的提示；完成母亲指导并满修为后，仍在母亲家被阵盘条件拦下。商铺商品、宝箱类别和配方配置未查到晓岚的其他获取路径。赠盘接入早于正式创角上线，此处为构造的兼容档。

另用正式创角白名单构造凡人，将早期进度预置到送医前，通过现行剧情命令从医馆安置走到结项。直接领盘、40 格满袋暂存再领两条路径共 23 项检查，0 失败。暂存后重读档保留包裹，未实领时不能开始收尾；向仓库存入一种物品后领取、确认修炼解锁、领取路费并完成任务。两条路径重读时各有一块晓岚，凡人均能装备。本轮两次最终 headless 验证正常退出，日志另有系统根证书读取提示。

03 正文待正式接入。已确认母亲这笔赠石可在满袋时临时超一格，成功后续播，规则见[赠石接入说明](docs/序章任务/05_实施衔接与待办.md)。用户确认缺盘旧档保留原状，不增补领入口，见[河湾赠盘记录](docs/序章任务/06_河湾旧祠接入记录.md)。接入时仍需实测男女换句、旧指导半读、准备段中途满修为升格及托信连播断行。本轮未实机验新版 03 画面，未做全库回归。

## 《雷罡镇狱诀》第三重引雷印动效提案（2026-12-09）

已对照注册名称、本体原画和成功命中施加雷印的规则，拟定在受术者头像中心以悬印压盘、留下紫白雷纹表现这次攻击。全长拟为 1.00 秒，第 13 帧接触。当前仅供审阅，待确认后绘制并制作木傀全幅预览。[后续 v2 分镜与原画](docs/reference-combat-vfx-study.md#引雷印-v2-候选2026-12-09)

## 第 7 类剧情外审 03 首轮处理，01＋02 接入游戏（2026-12-09）

《药香如常》《河湾逢险》已接入游戏工程。逐块比对下载审定稿与正式数据，10 个 JSON 区块一致，河湾另增已探过旧祠时的岔路句。叶伯的河湾用药报信、旧辞行和新药包按实际进度出现。旧档异地采药计数，药坡待播提示按任务进度和地点清理；旧待交付缺药可返回补齐。伤者在见面、认衣、自报三个时点依次揭晓，医馆按提名与收据展示书、阵盘和路费，旧送医游标仍可续读。跨十亿入账与大额余额的存读规则见[序章经济](docs/prologue-economy-plan-20261202.md)。旧祠补剧情、N17 重访和恢复见[河湾接入记录](docs/序章任务/06_河湾旧祠接入记录.md)。

03 首轮反馈已处理到指定下载目录。早访 N05 确实能先于取信，普通聊天的两版开场均已修订。指导和准备顺读，导引石的说明兼容旧档，母亲聊镜子时也能兼容已引气角色；见钱掌柜前的消息不再从医馆绕回叶伯。下件单发 03A，回执码 `CLJ-7-03-FIX`；收到后再决定 03 正式接入。03 的游戏 JSON 本轮未动。

项目侧使用 Godot 4.7.2 与隔离 APPDATA／LOCALAPPDATA。按每份脚本取一次结果，10 份直接专项共 1,034 项功能断言，全部通过。

| 范围 | 测试与断言数 |
| --- | --- |
| 开场、采药、任务手记 | quest_story_tests（渲染 90）、prologue_three_herbs_tests（77）、task_quest_tests（渲染 117） |
| 叶伯聊天、回看和跨章兼容 | yesongnian_dialogue_tests（164）、prologue_dialogue_continuity_tests（75） |
| 河湾、旧祠、医馆、赠盘和旧赠礼 | river_quest_tests（渲染 182）、river_clinic_tests（渲染 157）、river_training_unlock_tests（51）、prologue_gift_compatibility_tests（25） |
| 跨十亿和精确存读 | prologue_economy_tests（96） |

另用渲染窗口跑叶伯 36 项；两段新版闲聊都经真实商铺页面核对姓名、气泡文字与历史滚动。渲染测试计算男女对白在 1080p 和 1440p 的文字高度。修复此次旧祠实际转场中显隐回调对状态栏排序引发的引擎错误，最终河湾渲染专项正常退出。宝箱货币 130、既有药材 52、医馆托采 100、母亲赠礼 59、山道奖励 35 等相关检查均通过。

另跑 `shop_transactions_tests` 共 594 项，255 项失败。246 项采用十月提案的基价及对应买卖价，另有 9 项涉及物品数量、货架、出售读回和测试状态等，留第 5 类核查。当前药铺跨十亿出售和底层整数溢出回滚已用独立的正式交易入口验证。叶伯专项退出仍有资源未释放日志；隔离 headless 环境有系统证书读取提示。未做全库回归、人工逐句通玩或 Windows 导出。

## 雷罡护体 v1 正式接入（2026-12-09）

《雷罡镇狱诀》第一重采用确认稿原图，登记为自身头像居中的即时施法。24 帧、30 FPS、0.80 秒。正式动效现为 27/56。[实战与复录入口](output/vfx/canglan-spells/thunder_05-v1/README.md)

隔离炼气角色在同一场木傀战斗连续施放两次。6.00 秒首帧获得 6 雷蕴，12.00 秒首帧得到一层盾量 20 的雷盾并余 2 雷蕴。两段均从正式图集取帧，木傀气血保持 500。48 帧全幅导出逐帧核对通过，自身头像锚点最大偏差小于 0.00005 像素。预览室同 ID 只显示一张正式卡，图集字节和 26 个播放采样通过。本次只核对基础本体，未另跑强化、破盾或整库回归；后续法术待指定。

## 雷罡护体首重：两次施法候选试作完成（2026-12-09）

用户指定转入《雷罡镇狱诀》第一重，并确认六核向自身内收、双道空心盾纹的 24 帧分镜。已保留[候选原画、配准／打包与复录脚本](output/vfx/canglan-spells/thunder_05-trial-v1/README.md)，仅在本地预览室草稿目录新增 `base.spell.thunder_05`；26/56 项正式动效不变。[第一次木傀实录](output/vfx/canglan-spells/thunder_05-trial-v1/leiganghuti-first-cast-full.webp) · [第二次木傀实录](output/vfx/canglan-spells/thunder_05-trial-v1/leiganghuti-second-cast-full.webp) · [原生头像／角标对照](output/vfx/canglan-spells/thunder_05-trial-v1/leiganghuti-two-casts-closeup.webp)。

验收：24 格反切与透明原画逐像素一致，实际可见笔形最大宽 413 原画像素，按 0.62 缩放为 256.06 设计像素。预览室单段「原地施法」图集与实录源 SHA 一致，26 个播放采样通过。隔离炼气角色同一场、未选强化：战斗 6.00 秒灵力 50→48、雷蕴 0→6、无盾；12.00 秒灵力 48→46、雷盾 1 层（盾量 20）、雷蕴余 2。效果在自身头像中心即时播放，两次敌方未受击，未响攻击命中音；2×24 帧全幅各 0.80 秒，解码与视口导出逐像素相同。未改游戏代码、正式配置或真实存档，未验证破盾／强化或制作 MP4。下一步等审阅效果，再决定是否接入。

## 火、水、木系 24 项已接入法术补齐制作目录说明（2026-12-09）

在各术最终采用的制作目录新增 README，记录正式图集、分段时序、对应原稿、已有预览及录制或检查入口。跨版本采用、叠光和图集重排均在对应法术下标明。[按功法书与重数查阅全部 26 项](output/vfx/canglan-spells/README.md)。

已核对 24 个法术 ID、45 项正式图集引用及新增文档的 358 处本地链接。此次仅补文档，未运行游戏或重新录制。后续复录可从各术 README 进入。

## 玄霆枪独立命中雷光 v2 正式接入（2026-12-09）

用户确认将 `base.spell.thunder_02` v2 接入游戏。确认稿两张 PNG 原字节导入 `assets/`，按已有格心弹道与到达事件登记正式时间线；第 13 帧（施法后 0.40 秒）触及头像中心，枪尖的蓝白电芒不产生第二次攻击。[正式全幅实录](output/vfx/canglan-spells/thunder_02-v2/xuantingqiang-full-battle-preview.webp) · [命中近景、原画与复录入口](output/vfx/canglan-spells/thunder_02-v2/README.md)。预览室已读取两张正式图，核对 HTTP 字节及 33 个播放采样。正式动效 26/56。

无旧印木傀正式实录第 13 帧实际血条 500→474、飘字 -26、雷印 0→2，默认音一次；无候选注入。全幅及同场裁切近景均为 30 帧／1 秒，分别逐帧解码比对通过。另在旧有 10 印触发派生雷击的专项中复现同一命中音连响两次；在 UI 按同刻同目标及派生父链判重，保留两个真实伤害包、雷印和飘字。[受击规则](docs/battle-hit-feedback.md#同一次法术命中的派生伤害2026-12-09)。基础、贯霆、引印、闪避、全甲及状态边界等最终[159 项，0 失败](artifacts/spell-timing-check/xuantingqiang-checks-20261209-123558636/spell_arrival_tests.stdout.log)，负例另核对不同目标、延后事件、独立攻击仍有各自反馈。导入正常退出，既有美术备份目录的重复 UID 告警与本术无关。未制 MP4、未修改真实存档、未重导试玩包或跑整库回归；保留 v1/v2 候选，本次未制作下一术。

## 玄霆枪候选 v2：增加独立命中效果（2026-12-09）

用户反馈 v1 缺少命中感。保留原飞行，另绘目标触点处的蓝白电芒与扩散断弧，合入 v2 命中图集；新层可单独观看。[正常速度全幅重录](output/vfx/canglan-spells/thunder_02-trial-v2/xuantingqiang-full-battle-preview.webp) · [旧新对照、透明独立层与源文件](output/vfx/canglan-spells/thunder_02-trial-v2/README.md)。

验证：飞行图集与 v1 字节一致，18 格合成图反切逐像素核对；木傀实战第 13 帧（6.40 秒）仍是单次命中，气血 500→474、飘字 -26、雷印 0→2，默认音一次。正式场景内仅作候选内存注入；全幅 1600×900 共 30 帧／1.00 秒，预览室 75 次播放器采样及图集字节核对通过。未改正式时间线、其他法术或真实档，未另出 MP4，未做无关回归；下一步等用户审阅 v2。

## 玄霆枪 trial-v2 独立命中层候选实战复录（2026-12-09）

[正常速度全幅实战](output/vfx/canglan-spells/thunder_02-trial-v2/xuantingqiang-full-battle-preview.webp)与[v1／v2 同帧原尺寸定格](artifacts/spell-timing-check/xuantingqiang-trial-v2/impact-v1-v2-same-frame.png)已出。Godot 隔离木傀仅录一次：F13（起手后 0.40 秒，战斗 6.40 秒）实际气血与血条 500→474、飘字 -26、雷印 0→2、一次 `magic`；7.00 秒主效果退出，无重复结算。全幅 WebP 1600×900、30 帧／1 秒，30/30 帧解码与本次视口导出像素相同。F1～12 飞行的全幅 PNG 与 v1 逐帧同哈希。[实测与复录入口](artifacts/spell-timing-check/xuantingqiang-trial-v2/README.md)。未改正式游戏或真实档，未制 MP4，未跑强化、闪避或其他回归。下一步为审阅新增命中层；未正式接入。

## 玄霆枪候选首版完成，待审阅（2026-12-09）

用户确认《九霄霆光诀》第三重分镜。已完成[逐帧源稿、30 张透明原画与接续回执](output/vfx/canglan-spells/thunder_02-trial-v1/README.md)，仅在草稿表新增 `base.spell.thunder_02`。格心凝枪 5 帧，0.40 秒（第 13 帧）首次刺中敌方头像中心；枪身微送，银电回卷，最后留下短叉雷纹。[正常速度全幅 Godot 实战](output/vfx/canglan-spells/thunder_02-trial-v1/xuantingqiang-full-battle-preview.webp)。

核验：图集反切 30 帧与原稿一致，格内锚点有明暗底与衔接核对；隔离木傀从 500→474、飘字 -26、雷印 0→2 与一次默认音同在 6.40 战斗秒，无提前或重复结算。全幅 1600×900、30 FPS、1 秒，与视口导出逐帧无损回读一致。预览室 HTTP 图集哈希与磁盘／实录一致，播放器 75 次采样通过。未改正式时间线、战斗逻辑或真实档，未制 MP4，未做正式接入后的回归。下一步等用户审阅；正式动效仍为 25/56。

## 第 7 类对白审阅稿修订及全量复读（2026-12-09）

已按下载目录的 00 总纲和 01～14 明细更新[第 7 类发送索引与 14 份正文](artifacts/review-class7-20261209/packets/00_发送索引.txt)，并写回指定下载目录。正文 98 项中，68 项按稿采用，28 项调整后采用，2 项涉及杜伯与山道交涉的既有镜头，保留主角所见的原署名。新增[15 取舍说明](artifacts/review-class7-20261209/packets/15_明细以外的自主调整与保留说明.txt)与[16 额外复读建议](artifacts/review-class7-20261209/packets/16_全量对白复读与额外完善建议.txt)。复读覆盖全部 14 包，提出 17 处额外建议，包括地图出口与任务对白对齐「溪源药坡」，以及杜明川家书一场保留换纸动作、压短解释。

原版及修订版均回读 191 个来源区块。修订版 35 个区块有更新，逐句署名共 4,379 处，含跨包节录。静态核对了旧辞行段、录籍插句、女主句位、邀约选项与桂花酥付款前的共同对白。下载目录 17 件逐份通过 SHA-256 对照。只改审查材料和项目进度，未修改游戏资源或运行 Godot。下一步为审阅正文与两份补充说明，确定是否另行接入游戏。

## 第 7 类对白优化总纲及 14 件明细完成可行性评估（2026-12-09）

已逐份阅读下载目录的 00～14.md，按正文核得 98 项，对照原审查包、正式对白、选段与旧档回看逻辑，形成[逐包取舍与实施边界](docs/class7-dialogue-proposals-assessment-20261209.md)。优先建议统一身世与称谓、修正陆怀真关于功法原书上阵的旧说法。临行日常、入宗回镇变体、山道女主句及旁白归属另列处理条件。原包 14 件、191 个来源区块校验通过。本次只评估，未修改游戏与下载稿，未运行 Godot；待用户审定采纳范围。

## 跨灵根修习列入后续调整（2026-12-08）

已将已确认的主效果比例、多灵根同盘全效与单系专精的取舍、异系可修基础法术但限制强化的建议列入[专题路线图](docs/02_专题路线图_后续设计任务.md#待调整事项跨灵根修习与法术强化)。已核对与核心定案的链接，本次仅作记录。后续在实施前明确多系全效、强化范围和复合法术的主效果。

## 第 7 类「剧情与人物文案」发送索引补入人物资料（2026-12-08）

[第 7 类发送索引](artifacts/review-class7-20261208/packets/00_发送索引.txt)已按地点补列 26 位对话人物的身份、性格、与主角相识的经过及对白包号，另列主角、往事中的父亲和土地庙集体署名。已核对 15 份日常聊天库及 20 个任务署名的对应关系，回读 14 件正文的 191 个来源区块。下载目录的第 7 类索引与项目副本一致，第 5 类索引已恢复为误加人物资料前的版本并核对原哈希。本轮为文档补充，未运行 Godot。第 7 类发送顺序仍从 `CLJ-7-01` 开始。

## 第 5 类「交易、炼丹与强化」审查材料已备齐（2026-12-08）

12 件按实际操作整理。01～04 涵盖购买、整单折扣、月度库存与按实物出售。05～06 涵盖借炉结算、选方与结果页再次炼制。07～09 涵盖铁匠铺单件强化、两处宗门的法器强化和符箓按批强化。10～12 分别追踪土地庙互济、清石客栈住宿与青石医馆诊治。每件将正式配置、玩家入口、命令、写盘与既有测试放在一起。[发送索引](artifacts/review-class5-20261208/packets/00_发送索引.txt)

本轮回读 12 件成品的 964 个行号／JSON 区块，并核对[原始源码与完整配置](artifacts/review-class5-20261208/packets/第5类_原始源码与完整配置.zip)内 172 份原始文件的 SHA-256。已核对 7 份商铺目录、322 项基准价、22 张丹方与 181 条强化配方的物品引用。部分早期交易测试仍断言旧货品数和旧页签，已在材料中标明。本轮未运行 Godot，未改玩法。12 件均待外审，下一件单发 [01 商铺购买与右键确认](artifacts/review-class5-20261208/packets/01_商铺购买与右键确认.txt)，回执码 `CLJ-5-01`。

## 雷光指确认版正式接入（2026-12-08）

用户明确要求接入《九霄霆光诀》第一重。已将两张确认版 PNG 原字节导入 `assets/`，只在 `data/spell_timelines.json` 增加 `base.spell.thunder_01`；复用已有直线弹道、到达结算、命中播放及默认音。正式动效 25/56。[正式全幅重录](output/vfx/canglan-spells/thunder_01-v1/leiguangzhi-full-battle-preview.webp) · [素材、捕获脚本与验收](output/vfx/canglan-spells/thunder_01-v1/README.md)。

隔离 Godot 4.7.2 正式场景逐帧读取 `res://assets/`，无候选注入。第 10 帧（起手后 0.30 秒）触及木傀头像中心，实际气血与血条 500→490、飘字 -10，成功命中与默认音各一次，0.80 秒完全退场。24 帧全幅 WebP 与视口导出逐帧无损回读一致；预览室已刷新，本术唯一一张卡读取 `canglan/assets/` 两图，HTTP 图像与确认原稿 SHA-256 分别一致。以 `LEIGUANGZHI_ONLY=1` 隔离执行本体／疾电／刻雷的[到达专项](tests/spell_arrival_tests.gd) 118 项和[致死雷印结算](tests/cultivation_combat_tests.gd) 15 项，合计 133 项、0 失败。覆盖施法后 299999 微秒无提前结算、命中一次、闪避无伤无印无成功音、刻雷命中给 3 层与致死派生不重复消耗。导入器另提示既有美术备份目录的项目／重复 UID，与本术两张图无关。未修改真实档、重打试玩包或生成有声 MP4，未做无关全库回归。原候选保留，本次止于雷光指。

## 战斗动效交付与正式接入 SOP 补充（2026-12-08）

用户反馈雷光指候选「效果不错」，后续不再额外制作有声 MP4。已更新[三步流程](docs/reference-combat-vfx-study.md#战斗法术动效三步流程)和[试作交接](docs/战斗法术动效试作交接.md#确认接入后怎样保持游戏与预览一致)：候选及正式重录交付正常速度全幅 WebP，保留预览室透明效果；游戏内命中音仍核对。已对照森罗灵矢正式条目、注册换算、模拟到达事件、UI 命中音与到达专项。仅文档及链接检查，未运行 Godot，未新增视频，未改正式时间线。雷光指仍为 trial-v1 候选，待明确接入指示。

## 第 4 类「功法、修炼与突破」01～07 及全部补充复核通过（2026-12-08）

已确认最终回执 `CLJ-4-07-CHECK`。对方按当前工作区原文静态复核，确认脚本分别匹配 `output/imagegen` 简表的括号短标签和 `docs` 简表直接接全角冒号的格式。连同此前已通过的四支气血增伤与裂冰扣甲，07 三项全部通过，第 4 类审查结束。[07 格式复核说明](artifacts/review-class4-07-fix/07_两份功法简表格式_复核说明.txt)

更正上一轮对差异来源的判断。对方提供了其所见旧附件的 `docs/七系功法简明介绍.md | L228–L242` 区块标题及两行原文，并说明四组强化均带括号短标签。本次复核项目留档与本机下载副本的 SHA-256，均为 `a5e2f46ea5e7f8f9beed8399b7a0af02a9153b3bfb9bf62cbd97834f20d4751a`；对方仅能取得文本，差异来源无法追溯，作为历史副本差异归档。本轮仅核对回执与留档，Python 执行与三组反向对照沿用上一轮记录，未重跑 Godot。第 4 类无待补件或待回执。

## 雷光指首项候选已出，待看实战（2026-12-08）

用户按既有分镜确认绘制。`base.spell.thunder_01` 的 [trial-v1 回执](output/vfx/canglan-spells/thunder_01-trial-v1/README.md)保留 24 张逐帧原画、笔稿、配准与 Godot 独立观察录制脚本。[1600×900 正常速度全幅实战](output/vfx/canglan-spells/thunder_01-trial-v1/leiguangzhi-full-battle-preview.webp)为 30 FPS／0.80 秒，透明图集已登记本地原创预览室的候选目录，正式仍 24/56。

验证：交付 PNG 反切与 24 张原画一致，F09／F10 来电尾段沿用同一形状；1 倍隔离木傀战斗的 F10（起手后 0.30 秒）首次接触头像中心，本体与实显血条 500→490、飘字 -10、一次默认法术音，4.80 战斗秒退场。全幅 WebP 24 帧回读共 800 ms，有声 MP4 按实测 300 ms 放音。预览室 API 已返回本术书名、重数和两张候选图，不是正式路径。未改本术正式时间线、真实存档或其他法术，未跑无关回归；下一步只等用户审阅、提出调整或明确授权接入。

## 第 4 类 07 气血增伤与裂冰已通过复核，两份简表的格式已核实（2026-12-08）

收到 `CLJ-4-07-FIX`。对方确认项一的运行数据和界面、项二四支气血增伤、项三裂冰额外扣甲。项一剩余意见认为两份同名简表均带「（气血增伤）」。回读原补件及下载副本，SHA-256 均为 `a5e2f46ea5e7f8f9beed8399b7a0af02a9153b3bfb9bf62cbd97834f20d4751a`。原包 docs 区块 L235／L241 在凝锋／断江后直接接冒号，output/imagegen 区块 L237／L243 带短标签，正好对应脚本的两种预期。

本轮在工作区执行只读检查，并在隔离副本使用原包脚本及寒月原文执行，均退出 0。分别给 docs 的凝锋、断江添加标签和从 output/imagegen 的凝锋移除标签，三次均在预期分支报错，恢复后通过。裂冰零值事件已记为非阻断备忘，静态核对战报仅列正值伤害分项。本轮未改游戏、简表或检查脚本，未重跑 Godot。下一件单发[两份简表的格式复核说明](artifacts/review-class4-07-fix/07_两份功法简表格式_复核说明.txt)，待对方回传 `CLJ-4-07-CHECK` 确认第 4 类最后一项。

## 第 4 类 07 灵耗文案、四支气血增伤与裂冰扣甲已修复，待补充复核（2026-12-08）

回执 `CLJ-4-07` 确认学习与提交的区别及原四项生成检查的边界，指出《寒月凝冰诀》进度树四术仍用旧灵耗。已按正式注册值更新两份七系简表各 56 条和十二本进度树的 48 个完整术描述。寒月四术为 2／4／6／10 灵力。中栏实际绘制强化短标签，右栏显示施法费用和独立的学习条件。已同步真实零重显示 0/8、未绑定账本的独立样例显示 2/8 的说明。

按本轮定案，凝锋／烈锋本体＋25%、打到气血的部分再＋10%，断江／贯日分别为＋40%和＋15%，含零甲及破甲直接分给气血的部分。已同步战斗结算、进度标签、强化源稿与生成详情、实物提示。额外查实裂冰提前扣甲会造成额外气血损失，现先分摊本体，再扣剩余护甲。20 点本体打 24 甲时扣 24 甲、0 气血。[气血增伤定案](docs/01_核心定案_七系功法与战斗规则.md#凝锋断江烈锋贯日的气血增伤2026-12-08)

五项 Python 只读检查全部通过。隔离用户目录下运行 Godot 4.7.2，功法战斗 3211 项（裂冰边界修前 6 项失败）、施法命中 2459 项、1920×1080 地图功法页 22 项，共 5692 项，均 0 失败、正常退出。两组 headless 记录 Windows 根证书库读取提示，渲染组 stderr 为空。未做桌面人工操作或全库回归。已回读 [07 补充复核件](artifacts/review-class4-07-fix/07_功法进度灵耗与气血增伤_补充复核.txt) 的 70 个来源区块，项目与下载副本 SHA-256 相同。待单发此件并收取 `CLJ-4-07-FIX`。

## 战斗法术动效试作交接已整理（2026-12-08）

为可交回原聊天的单术试作补充[交接文档](docs/战斗法术动效试作交接.md)。以雷光指说明分镜、草稿表和逐帧制作，以森罗灵矢和青萝天罗分别说明候选注入与正式重录，附本地预览室操作及交回模板。已对照当前时间线、图集加载、录制脚本和文档链接。本次仅交付文档，未绘制、接入或运行游戏；现有正式动效 24/56，雷光指待确认绘制。

## 第 4 类 06 补充复核通过，待发最后一件 07（2026-12-08）

已确认回执 `CLJ-4-06-FIX`，三项均通过。系统菜单两种离开方式都能保存 3.27 秒的突破进度或重试待提交的晋境结果，红色退出确认框可原框重试。仅 01 快存受阻时，超时收据在安全地图第 5 秒补写；成功后的报喜对白按最新已提交句位更新 01。白沙村 N05 报喜能续读且完结后不重播。回执中称「第 3 句」的实测断言是从零计数的 `line == 3`，即玩家看到的第 4 句。

对方完成静态复核。本次核对项目侧既有 8 个脚本、11 次运行的日志，合计 396 项断言、0 失败；渲染退出的 5 个 ObjectDB 实例未释放告警沿用原记录。本次未重跑 Godot。第 4 类 01～06 已通过，下一件单发 [07 学习条件与界面文案对照](artifacts/review-class4-20261207/packets/07_学习条件与界面文案对照.txt)，待回传 `CLJ-4-07`。07 的 47 个来源区块已与当前项目逐段核对，下载副本与项目留档的 SHA-256 一致。

## 第 4 类 06 系统菜单离开与母亲报喜已修复并实测，待外部补充复核（2026-12-08）

收到 `CLJ-4-06`。复现突破运行 3.27 秒时从系统菜单离开会漏存末尾 0.27 秒，以及晋境写盘失败后离开可能丢失待提交结果。「返回主菜单」和「退出游戏」现在都先保存含尾步或待重试结果的工作档，失败留在原菜单。红色「退出突破」确认框会显示清除失败原因并允许原框重试。实测另发现晋境后隐藏的快捷入口会拦截 T 关闭已开面板，已修复并核对 T、Esc 与结果页确认。

通过白沙村 N05 真实场景验证报喜自动开始、中途读档回到第 4 句、完结后不重播。仅阻断 01 时，超时确认后在安全地图第 5 秒补写冻结的失败收据；成功确认后，报喜开始与推进会产生更新的任务快照，最终 01 保留已提交的新句位。同步更正旧收据示例中灵力上限增量为 +100。

Godot 4.7.2 使用隔离用户目录运行 8 个脚本共 11 次，396 项断言全部通过。另从结束后的四份工作档读回两份 3.27 秒暂停记录和两份序号为 1 的晋境收据。系统菜单回滚渲染测试退出时有 5 个 ObjectDB 实例未释放告警，未做桌面人工操作或全库回归。下一件发送 [06 补充复核件](artifacts/review-class4-06-fix/06_系统菜单离开与母亲报喜_补充复核.txt)，等待 `CLJ-4-06-FIX`；通过后再发 07。

## 第 7 类「剧情与人物文案」材料就绪，待外审（2026-12-08）

已整理 14 份可独立发送的 UTF-8 正文及 [发送索引](artifacts/review-class7-20261208/packets/00_发送索引.txt)，下载目录有同名副本。索引可按任务、日常聊天人物和任务场景说话人查包。主线四章各保留整章，叶松年的任务定义、地图对白与人物库同件。两条人物邀约各与对应角色的完整聊天库同件。信件、委托共用开场、医馆留条与代班说明均随所属情节收录。

覆盖 15 份任务配置的 143 个具名场景、17 条任务手记，以及 15 个人物库的 45 个话题、222 个对白段和 100 条独立问候。逐份回读成品，将 191 个来源区块与项目 JSON 或原文行段核对，并校验说话人标注、15 处人物库入口、包尾和下载副本 SHA-256。此次为材料静态核对，未运行 Godot。第 7 类待首件 [01 药香如常与叶松年](artifacts/review-class7-20261208/packets/01_药香如常与叶松年.txt) 外审回传 `CLJ-7-01`。第 4 类仍待发 06，其后为 07。

## 第 4 类 05 复核通过，待发 06（2026-12-08）

已收到 `CLJ-4-05A-FIX` 和 `CLJ-4-05B-FIX`。05A 确认首次引气的入口与续跑资格、同图切档后图标刷新及空格和倍速操作。05B 确认恰在第 300 秒达标优先成功，超时和成功均能读回，符合特征的旧终态可校正 1 微秒。最后一笔达标动作完整扣费，同刻或稍后就绪的独立动作停止。原 05 两处结算反例均已复核通过。

对方完成静态复核。本次核对项目侧上轮 9 组 654 项、0 失败的日志，其中 05A 所引 3 组合计 179 项已包含在内。终态改速命令有运行断言，终态按钮的视口点击覆盖仍按回执边界记录。本次只核对回执、测试与待发材料，未重跑引擎。[专项日志](artifacts/review-class4-05-fix/release)

第 4 类共 7 个主包，目前 01～05 已通过。下一件单发 [06 突破暂停读回与结果确认](artifacts/review-class4-20261207/packets/06_突破暂停读回与结果确认.txt)，待回传 `CLJ-4-06`，之后还有 07。06 共 109,783 字节，已逐段校验 34 段源码与配置，下载副本与项目留档逐字节一致。

## 第 4 类 05 首次突破修复，待 05A、05B 外部复核（2026-12-08）

已收到 `CLJ-4-05`。按 11 月 30 日定案，已升境或已有首次引气完成旗标的角色隐藏突破入口，只有尚未完成的凡人测试档可预览。更新了突破专题的旧说明。在同一地图读入另一份快捷栏账本时，现按最终状态通知图标刷新。实测化神一层且无首次引气旗标的测试档从凡人档切入后图标隐藏，T 键拒绝重开，反向切档图标恢复。

项目侧复现了两个结算反例。跨日双重取整曾在超时或恰好达标时把 `300000001` 微秒写入工作档，新对象拒绝读回。突破现按整数模拟微秒拆分，日历和收据使用实际经过的时间，写盘前校验终态。读取仅超出 1 微秒、有完整结果的旧终态时，校正截止与末笔收益时间，验证整档后才提交。成功与超时的旧工作档、冻结快照、迁移写失败重试及其他坏档拒绝均经验证。同批动作达到 200 点时现执行完整达标动作，以其时刻结束；同刻后续动作也停止，联动施法的整笔费用保留。

Godot 4.7.2 headless 隔离验证共 9 组 654 项，全部通过。首破 112、快捷入口 44、已完成入口 23、结算边界 81、半秒步进 35、实付 66、关键节点保存 66、选书与联动支付 81、普通修炼 146。修前首破旧断言 88 项中 10 项失败，新增结算边界修前 61 项中 18 项失败。未跑全库或桌面人工操作。[本轮运行日志](artifacts/review-class4-05-fix/release)

下一步发送 [05A 首次突破入口与存档切换](artifacts/review-class4-05-fix/05A_首次突破入口与存档切换_补充复核.txt) 和 [05B 截止结算与旧工作档恢复](artifacts/review-class4-05-fix/05B_截止结算与旧工作档恢复_补充复核.txt)。两件共 71 段，逐段与源码、配置核对。05 原件保留。待发 06 已同步实现及旧档迁移，07 仅更新源码行号；四件下载副本的 SHA-256 均与留档一致。待 05A、05B 均通过后发 06。

## 青萝天罗正式接入，雷系九霄霆光诀开始分镜（2026-12-08）

青萝天罗的正式时间线在起手后 0.50 秒命中，主网与双层藤扣均使用确认版图集。试炼木傀临时装剑后的正式场景逐帧核对通过，包含 30 点木伤、8 层缠绕、一次默认命中音和实际解控。多武器、强化定身、提前解除、闪避与无武器专项 33 项通过。已核对预览室读取的三张正式图集并更新实战文件，仅做本术检查。火、水、木共 24/56 项。已对照雷系本体图和战斗定义，下一步确认第一重雷光指的 0.80 秒分镜，再绘制。[青萝天罗实装](docs/reference-combat-vfx-study.md#青萝天罗正式接入) · [九霄霆光诀四术分镜](docs/reference-combat-vfx-study.md#九霄霆光诀四术动效初案)

## 青萝天罗武器藤扣双层试播（2026-12-08）

在原藤扣下方叠入绕武器中心顺时针转 90° 的同帧副本，更新预览室、全幅实战、近景和有声视频，并单独导出敌方阵盘及透明双层藤扣。逐帧核对 8 帧图集的旋转方向与前后关系，在木傀实战中确认命中后两层同时出现，定身 1 秒后一起撤下。仅验证本术预览，待确认接入。[独立阵盘动图](output/vfx/canglan-spells/wood_08-v1/qingluotianluo-enemy-board-crossed.webp)

## 第 4 类 04 补充复核通过，待发 05（2026-12-08）

已收到 `CLJ-4-04A-FIX` 和 `CLJ-4-04B-FIX` 两份通过回执。04A 确认医馆赠盘提示经确认并保存后解锁 N32、关袋恢复原运行或暂停状态，以及达到上限的已选书可以移除、日中改选于次日生效。04B 确认普通修炼从实付的参战武器费用中按基础费用计算人物修为，法术优先使用当日剩余额度，突破按实付入账。结合原件已通过的保存与重开检查，04 全部复核通过。

对方做了静态复核。本次核对了专项测试源码和项目侧上轮 6 组共 3500 项、0 失败的运行记录，未重跑引擎。待发 [05 首次突破资格与实际结算](artifacts/review-class4-20261207/packets/05_首次突破资格与实际结算.txt) 共 109,352 字节，已按当前源码校验 43 段材料，并确认下载副本与项目留档逐字节一致。下一件单发 05，待回传 `CLJ-4-05`。

## 青萝天罗已绘制并提供实战预览（2026-12-08）

《青萝化生诀》第七重完成头像藤网与武器藤扣三张候选图集，已加入本地特效预览室。隔离实战用木傀临时装备的青石短剑展示定身。逐帧核对第 16 帧收网、30 点木伤、8 层缠绕、短剑定身和一次默认音效，并确认 1 秒后解控。已核对血条显示、全幅和近景动图时长及有声视频。仅验证本术试播，未做全量回归。待用户看过实战预览后再接入，正式动效仍为 23/56。[逐帧试播与实战文件](docs/reference-combat-vfx-study.md#青萝天罗逐帧试播)

## 第 4 类 04 两处反例已修复，待外部复核（2026-12-08）

收到 `CLJ-4-04`。修炼途中达到境界上限或满重的已选书现可取消。确认时重验随身书与修习资格，失败会保留弹窗，取消只丢弃本次草稿。普通修炼按御兵术或百兵归元实际扣费的武器逐笔计算基础费用，先计法术，再计参战武器。武器费用只供人物修为，突破按实际扣除的体灵结算。原件第三项保存、失败重试与重开边界已获对方静态复核通过。[运行规则](docs/cultivation-runtime-2026-10-19.md)

Godot 4.7.2 headless 在逐组隔离的用户目录下通过 6 组共 3500 项断言。选书与联动实付 70 项，修炼运行 146 项，医馆赠盘解锁 51 项，修炼点速度 61 项，突破实付 66 项，功法战斗 3106 项。原修炼运行测试修正前 142 项中 10 项失败。本次对齐导引石费用、右栏重数与分支，并比较 JSON 表示下的全部读回字段。关联测试补齐医馆收尾领取盘缠与万木森罗延迟命中的实际时点。最终六组测试命令均成功；未做桌面人工操作或全库回归。跨灵根修习另按核心定案跟进，本轮验证当前运行版。

按两条独立复核链分为 [04A 修炼选书与解锁](artifacts/review-class4-04-fix/04A_修炼选书与解锁_补充复核.txt)（102,558 字节、44 段）和 [04B 联动武器实付与日结](artifacts/review-class4-04-fix/04B_联动武器实付与日结_补充复核.txt)（105,116 字节、39 段）。两件均核对源码、配置、包尾与下载副本哈希。待发 05、07 已同步；06 逐段校验通过。先发 04A，再发 04B，待两份回执通过后发 05。

## 跨灵根功法主效果比例已确认（2026-12-08）

已将同系沿用现值、异系主效果减半记入[核心定案](docs/01_核心定案_七系功法与战斗规则.md#跨灵根修习与主效果2026-12-08设计确认)。已对照八重战斗功法的奇数重学术、偶数重选支结构。多灵根同时全效与异系强化资格仍在讨论，本次仅更新设计记录，未改运行逻辑或进行模拟。

## 回春术正式接入，青萝天罗分镜待确认（2026-12-08）

正式注册表支持原地自疗，回春术采用确认版 36 帧莲花，首帧随成功施法播放一次默认法术音，后续生机实际回复使用普通回复声。已比对游戏与预览室图集字节和播放参数，正式动效共 23/56 项。木傀本体、两支强化及满血施法专项 28 项通过。回复反馈专项的丹药跳疗测试已对准结算时刻，状态跳疗经实际调度入口带入来源，48 项通过。仅做相关验证。已对照第七重本体图与武器定身范围提出 45 帧分镜，确认后绘制并提供带武器的全幅实战预览。[回春术接入](docs/reference-combat-vfx-study.md#回春术正式接入) · [青萝天罗分镜](docs/reference-combat-vfx-study.md#青萝天罗分镜初案)

## 跨灵根学习功法的设计讨论（2026-12-08）

核对了现行灵根学习门槛、赤焰刃的伤害和回春术的即时恢复与生机。讨论方案为开放七系功法跨系修习，有对应灵根时保留现有主效果，异系主效果减半。多灵根能同时覆盖几系、状态与被动如何计入仍待决定。本次仅评估方案，未定案、未改游戏、未做战斗模拟。

## 第 4 类 03 补充复核通过，待发 04（2026-12-08）

收到 `CLJ-4-03-FIX`。战备详情读取出战角色账本、修炼余日选书与次日换书、主档内嵌学习优先与原书存取均已获静态复核通过。对方引用项目侧上轮 6 组 1752 项通过的实测。本次核对既有测试与隔离存档，确认成功用例的所有物为 35 种功法书，容量为 40，阵盘布局单独记录；回执多计一类不影响存取结论。战备详情由测试触发说明按钮的信号。此次未重跑引擎。

已验证待发 04 的 41 段源码、配置和定案，下载副本与项目留档逐字节一致，共 109,128 字节。下一件单发 [04 修炼点选书支付与日结](artifacts/review-class4-20261207/packets/04_修炼点选书支付与日结.txt)，待回传 `CLJ-4-04`。

## 回春术逐帧绘制与木傀实战预览（2026-12-08）

第五重回春术已加入本地试播目录。莲心固定在施法者头像中心，36 帧、1.20 秒，盛放宽约头像的三分之二。已核对预览室送出的图集字节、帧数与时长。隔离实战核对首帧气血由 20 回至 35 并取得 4 层生机、默认法术音一次，以及随后生机回复时不重播花开。已导出全幅、近景、透明动图和带音效视频，只验证本术；待用户确认后接入正式游戏。[实战预览](docs/reference-combat-vfx-study.md#回春术逐帧试播)

## 第 4 类 03 两处反例已修正，待补充复核（2026-12-08）

对方已读至 `CLJ-4-03`，胜场修炼度结算通过。战备功法详情现用出战角色的学习账本及正式目录显示入门、主修标记、五重／八重进度、修炼度与已选分支。地图和战备共用展示代码，地图入口持有主修写盘权限。新开修炼会话时，本次准备页选书从首笔有效支付起入账，保留上次日内计时和已用额度；当日开练后换书仍从次日生效。复用会话会清理旧选书、待切队列、计时与收益。[主修界面](docs/map-inventory-design.md#功法典籍主修入口与书卡标记2026-12-02设计) · [修炼准备](docs/cultivation-runtime-2026-10-19.md#主修功法与修炼准备2026-12-02)

旧功法掌握规则测试改用可正常存取的 35 本书夹具，实测主档内嵌 10 点进度优先于空学习侧档。另一次 56 术观察遇到随机种子下追风式在 13 秒窗口未触发，现仅为该测试固定种子。Godot 4.7.2 headless 分别隔离 APPDATA、LOCALAPPDATA，主修专项 70、掌握规则 1342、修炼点速度 61、功法入口 210、存档烟测 34、突破半秒结算 35 项，合计 1752 项，0 失败。主修专项覆盖正式战备书卡说明按钮、地图写失败重进与原路径重试、余日的 19 笔支付与次日切换。未做桌面人工操作或全库回归。

给对方单发 [03 补充复核件](artifacts/review-class4-03-fix/03_主修选择与胜场修炼度_补充复核.txt)，109,400 字节，包尾 `CLJ-4-03-FIX`。已核对 47 段原文与配置并比对下载副本 SHA-256。原 03 保留。待发 04 同步修炼会话与定案，05、06 更新行号，07 补齐进度读取源码；四份均已与源码和下载副本核对。下一步等 03 补件回执。

## 蚀脉荆正式接入，回春术分镜待确认（2026-12-08）

木系第三重蚀脉荆已采用用户确认的第二版逐帧图集，整套 1.00 秒。正式注册表的木傀命中与闪避专项 14 项通过，涵盖命中前一微秒无效果、触敌结算 18 点基础木伤与 4 层毒蚀、默认命中音仅响一次；已比对预览室和正式素材字节。验证仅限本术。共 22/56 术接入。第五重回春术已提出 1.20 秒莲花分镜，待确认后绘制并交付全幅实战预览。[接入记录](docs/reference-combat-vfx-study.md#蚀脉荆正式接入) · [回春术分镜](docs/reference-combat-vfx-study.md#回春术分镜初案)

## 蚀脉荆第二版木傀实战预览（2026-12-08）

加绘荆枝钩尖与悬垂紫露，加粗命中后的主裂并补绘多向分叉。预览室已切换至候选图集。已核对两张图集的本地服务响应，并在隔离实战逐帧确认第 10 帧首次结算 18 点木伤、4 层毒蚀和一次命中音。全幅、头像近景及透明动图均为 30 帧、1.00 秒。仅完成本术预览验证，待用户确认后接入正式游戏。[实战动图与原画](docs/reference-combat-vfx-study.md#蚀脉荆逐帧试播)

## 第 4 类 02 补充复核通过，待发 03（2026-12-08）

已收到 `CLJ-4-02-SUP-FIX` 回执。对方确认地图强化预览、主修写盘、战备详情只读及学习命令的调用方，原任务 2 的材料缺口已补齐。五重书重数不足和八重书偶数重的按钮状态仅经静态核对。对方引用项目侧上轮 210＋31＋34 项 headless 实测，均通过。本次核对回执及相关入口，未重跑引擎。

已核对 03 的 47 段与当前源文件一致，下载副本与项目留档 SHA-256 一致，共 93,249 字节。01、02 已通过，下一件单发 03，待对方回传 `CLJ-4-03`。[03 主修选择与胜场修炼度](artifacts/review-class4-20261207/packets/03_主修选择与胜场修炼度.txt)

## 青萝化生诀第三重蚀脉荆实战预览（2026-12-08）

已绘制 30 帧并加入本地预览室。荆枝从敌方头像右上探入，第 10 帧紫露触及头像中心，压入后沿刺口长出细紫脉。木傀战斗核对首次命中扣 18 血、施加 4 层毒蚀及一次默认命中音。已核对预览室两张候选图集、播放器逐帧选格，导出同场全幅及头像近景。仅作本术试播验证，正式接入待用户确认。[全幅、近景与透明动图](docs/reference-combat-vfx-study.md#蚀脉荆逐帧试播)

## 第 4 类 02 补齐玩家入口与学习测试，待复核任务 2（2026-12-08）

对方已读至 `CLJ-4-02`，任务 1 的入门、升重与发术及任务 3 的旧档恢复均通过。任务 2 的战备命令逻辑已获静态认可。补件附地图与战备功法页的创建与绑定、强化详情及父类按钮、卡片选择、主修写盘、战备按钮与调用点清单。按既有定案，「确认强化」只预览；「设为主修功法」经地图入口提交工作档。战备详情只获目录与已有重数。README 的独立预览与内嵌学习存档说明也已同步。

三份测试改用可在隔离用户目录运行的用例，核对学习内嵌写盘、阻断同一路径的临时文件后回滚并重试、精确实物 ID、疾羽三次共耗 6 灵和当月有货时的购买。读档烟测从自行构造的旧档进入真实地图，验证已选／暂缓分支换选与确认后账本和磁盘字节保持原值、设置主修成功落盘，以及河湾 N32 解锁后的修炼入口。独立观察场景原木桩的普通器官不能暴击，现仅在预览守岳式时给木桩短剑，验证待发至 12 秒后受击触发一次并耗 3 灵。

Godot 4.7.2 headless 隔离运行，功法入口 210 项、修订入口 31 项、存档烟测 34 项，合计 275 项，0 失败。修订入口修前有 10 项失败，包括过时的耗灵断言和商铺假设。未做桌面人工操作或全库回归。已逐段核对补件 41 段原文及下载副本 SHA-256。待发 04 已补青石镇 N05 停用与青石河湾 N32 解锁门槛；03、07 只更新了定案引用行号。下一步单发 02 补件（100,141 字节，包尾 `CLJ-4-02-SUP-FIX`），通过后发 03。[补充复核件](artifacts/review-class4-02-fix/02_入门升重选支与旧档_界面与测试补充复核.txt)

## 缚灵藤正式接入，蚀脉荆分镜待确认（2026-12-08）

已将用户审阅的缚灵藤两张图集接入正式战斗，预览室刷新后已逐张比对正式素材和帧序。用正式注册表运行木傀命中与闪避专项，14 项检查通过，核实 266667 模拟微秒的命中结算、缠绕与默认音效。未跑全量回归。已依据蚀脉荆本体原画、18 点基础木伤及 4 层毒蚀提出 30 帧分镜，确认后绘制并交付全幅实战预览。[缚灵藤接入](docs/reference-combat-vfx-study.md#缚灵藤正式接入) · [蚀脉荆分镜](docs/reference-combat-vfx-study.md#蚀脉荆分镜初案)

## 法术接入前交付实战预览，缚灵藤已补录（2026-12-08）

已把全幅实战预览加入每项战斗法术的第二步交付。缚灵藤使用候选图集录制一次隔离木傀战斗，导出同一场的全幅和头像近景，均为 27 帧、0.90 秒。核对第 9 帧首次命中、8 点气血伤害、3 层缠绕与一次默认音效事件。仅做本术的渲染与导出核对，正式接入待用户确认。[全幅与近景](docs/reference-combat-vfx-study.md#缚灵藤逐帧试播v1-留档) · [制作流程](docs/reference-combat-vfx-study.md#战斗法术动效三步流程)

## 青萝化生诀第一重缚灵藤可试播（2026-12-08）

已按确认分镜完成透明逐帧动效并登记本地特效预览室。前 8 帧从头像左下探藤，第 9 帧首次触达头像中心，随后扣结并从根部消退，全长 0.90 秒。已逐格核对预览播放器的 27 个画格、两张图集和首次触点。正式战斗接入待用户审阅；未运行战斗回归。[分镜、透明动图与图集](docs/reference-combat-vfx-study.md#缚灵藤逐帧试播v1-留档)

## 第 4 类 01 目录与注册通过，下一件单发 02（2026-12-08）

已核对回执 `CLJ-4-01`。三项静态审查通过。项目侧重跑目录生成器的只读 `--check`，核对 35 书、56 术的归属与解锁重数、112 个分支选项、7 本技艺书及 27 个暂缓分支，并检查全部书图标、法术图标与牌框及《引气诀》图标路径。回执中寒月刃·凝锋的“护盾余伤 10%”按定案 5.38 理解为盾后仍有护甲时，进入护甲层的伤害再增 10%，打穿后可扣气血。注册器对异常目录的跨记录校验、损坏 JSON 的报错方式留作加固备忘。此次未运行 Godot。

已按当前源码和配置复核 02 的 30 段材料，下载副本与项目留档 SHA-256 一致，共 107,096 字节，包尾为 `CLJ-4-02`。下一步单发此件，审入门、升重发术、选支及旧档恢复。[02 入门升重选支与旧档](artifacts/review-class4-20261207/packets/02_入门升重选支与旧档.txt)
