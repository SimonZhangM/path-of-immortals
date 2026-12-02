# assets 引用盘点（2026-12-02）

**测试图片目录已清空**：`assets/images` 剩余五张 SVG 和五份导入已删除。两名测试随从、测试野狗和三种丹药改用既有 WebP，六个定义均已通过 Godot 加载检查。

**快照后追加清理**：已迁移境界配置和随从卡引用，并删除 `pt00.webp`、`pt000.webp`、`skill01.webp` 至 `skill04.webp` 及对应六份导入，共 243057 字节。[现行头像框和随从显示规则](player-portrait-fit.md#境界框与战斗随从2026-12-02)

本页以本次扫描快照为准。用户随后授权的旧素材清理已完成，清理记录见下节；此前2026-10-08／10-21报告及本次清理前清单仅作历史。

**后续追加清理：**六张`zhen-*`旧阵型图及六份.import已获授权删除，共631760字节；[清单与SHA](sources/formation-legacy-icons-cleanup-20261202.json)。它们此前因配置路径被计为运行引用，但实际路径仅承担存档类型标识，现用显示均映射新图；旧卡片分支及旧纹理测试预期已同步。33项定向检查与新建界面目视通过。以下数量保留原扫描快照，不将本批变动混算入历史批次。

扫描时间：2026-12-02 11:02:58。共用工作区另有并行素材变化，各批清理范围以各自显式清单为准，不能将目录总减少量全部归因于本任务；表中完整路径保留作快照，不保证其他任务后续未删除。

## 结果

- 源资源 **2092个，453.23 MiB**；导入描述 **2092份**。已删除的16份旧Atlas不再计入现存源资源。
- **2052个**发现运行源码／配置或已核对动态引用。
- **8个未发现当前运行引用的待复核候选，3.49 MiB**。其中0个仅测试引用、0个仅工具引用；6个仅文档／制作资料提及，2个在本轮范围中未发现提及。按用户要求，已确认预留不再列入清理分组或候选CSV；完整原始库存仍覆盖所有现存源文件。
- 长青峰延期恢复台3张有明确延期记录；未绑定人物图也不直接视为废图。
- 当前孤立.import **0份**。按用户要求已删除本轮实际存在的6份无源导入描述，两处旧确认／奖励框初始化引用也已移除；详情见末节。

## 判断范围

扫描scripts、scenes、data、project.godot、assets中的原生文本资源、tests、tools及当前文档；另核对4529份本地制作文本／工作簿，其中32份工作簿读取内部XML。排除.git、.godot、artifacts、tmp、builds、旧引用审计报告及导入配置的自引用。源码注释不作引用，.import仅用于UID→源文件映射和孤立配置检查。含空格文件名另作完整匹配。

运行配置存在引用只代表潜在加载依赖，不等于当前主场景都能到达或屏幕一定展示。文档／制作清单、哈希保护基线、工具脚本和旧测试提及不等于游戏正在使用。未检查外部存档、MOD或未落档计划。扫描本身只读；各批删除及各自验证见下节。其余候选须另行确认，不能据本表自动删除。

**旧图默认／兜底补查：**采药和采矿已分别改用新版通用图；确认／奖励框已移除旧初始化加载。在用阵型创建无标题底图已恢复，铁匠铺灰槽已解除旧图依赖。见[专项核查](old-art-defaults-audit-2026-12-02.md)。

**动态前缀更正：**丹方选择页6张图由ART常量加后缀拼接，早期静态扫描曾漏算；现已纳入动态运行引用，均不属于清理候选，也未包含在本轮19张删除内。

动态路径按实际枚举／调用复核：七品级、0～7小底图、战报1～24图标及7筛选、强化1～2、4个配角技能、6骰子面、6对话气泡、3资源图标、七系选框、功法三栏、仓库4按钮、阵型4按钮、任务详情4框、世界图提示与仓库文字实参。泛化的`assets/%s.webp`只认调用中的实际素材名，未把所有WebP算作使用。已纠正初扫时骰子模板、middle栏、带空格信件文件名产生的漏判，最终无未解析的运行模板。

## 排查分类（已确认预留不列入）

| 分类 | 数量 | MiB |
| --- | ---: | ---: |
| 运行源码／配置直接引用 | 1953 | 444.11 |
| 动态实参／枚举引用 | 99 | 3.93 |
| 仅测试引用 | 0 | 0.00 |
| 仅工具引用 | 0 | 0.00 |
| 仅文档／制作资料提及 | 6 | 3.27 |
| 扫描范围未发现提及 | 2 | 0.22 |

## 未发现运行引用的分组

| 分组 | 数量 | MiB |
| --- | ---: | ---: |
| 其他旧图与用途待复核 | 5 | 1.50 |
| 长青峰延期恢复台 | 3 | 1.99 |

## 已按用户指令清理（2026-12-02）

共删除19张源素材及19份对应.import，合计60.61 MiB。原盘点127项不是当前剩余数量。此次清理仅按用户点名的分组及同字节关系执行，去重后如下：

| 分组 | 删除源文件数 |
| --- | ---: |
| 旧采药／采矿人物精灵表 | 2 |
| 旧通用男女主动画 | 6 |
| 更早期角色动画 | 3 |
| 突破排版参考图 | 4 |
| 同字节旧任务图（main命名） | 2 |
| 两张均闲置旧图框 | 2 |

四张旧走跑动画也出现在同字节表中，已计入旧通用动画6张，不重复计数。同字节组以运行引用为准保留level1动画及zhi任务图；没有按表格第一行机械删除。突破参考图后续按用户要求再更新，当前排版数据及正式底图保持。

当前动画生成器已改从现行走路资源取得导入模板；旧通用走跑源文件不存在时使用已通过原始SHA核对的现用同字节图，避免复制自身，也不再新建旧通用名。PNG源图继续从已有制作归档取用。工具内显式命名的build_legacy_archive函数属于旧批次重放，依赖当时历史输入，不作为现行默认构建路径。

本轮删除计划生成前，另3组UI源图及.import已在工作区缺失：UI-chuwudai-left-3buttons、UI-chuwudai-left-zhenxing、UI-game-choicebutton；执行期间亦观察到其他任务删除旧图。这些变化不计入本次19张，也未恢复或追加操作。其中zhenxing图仍有运行代码引用，作为额外缺图依赖单列待处理。

验证：隔离工具／清理检查通过，精确核对38条授权删除路径，共同保留文件SHA256与删除前一致，6个运行重复文件均保留；其他任务新增删除另列，不据此扩大本轮范围。未运行Godot、渲染、鼠标或完整回归，未改真实存档。正式记录、检查数及逐文件SHA见[sources/assets-cleanup-20261202.json](sources/assets-cleanup-20261202.json)。

## 第二批：测试／工具旧素材已删除（2026-12-02）

按用户明确授权删除11张源素材和11份.import，共1,012,950字节（0.97 MiB）。包括3张旧装备SVG和8张旧商铺／自家室内底图；逐文件路径与SHA见[第二批记录](sources/test-assets-cleanup-20261202.json)。第一批19张的记录与数量保持独立。

7份历史装备夹具仅替换icon为现用图片，ID、数值与效果保持；6份测试／预览只迁移图片路径与相应mipmap检查；青岚各堂聊天生成器改用现行通用宗门聊天底图，避免再次生成旧图依赖。未运行生成器改写正式剧情。

验证：22条删除路径均不存在，生产／测试／工具中旧完整文件名和UID均无引用，共同保留素材SHA保持；Godot专项加载历史夹具、现用替代纹理并解析相关脚本通过。具体本轮结果与范围见第二批记录；未跑鼠标、渲染或完整历史套件，未改真实存档、未提交推送。

## 旧标题与残留导入补充清理（2026-12-02）

已删除`title.webp`、`title-zhenxing.webp`及两份对应.import，另删除6份无源.import，共10个文件、138,271字节；[逐文件SHA与本轮验证](sources/legacy-tail-cleanup-20261202.json)。无源配置按当前源文件不存在逐项确认，不按旧快照的7份数量机械操作；当前重新扫描为0份。

`title.webp`原本被扫描器误计为动态引用：任务详情实际只拼接frames里的image字段，字典键title不参与取图；现已修正，4张正式任务内框仍正确计入。当前战斗标题用`UI-battle-logo.webp`。`title-zhenxing.webp`仅残留在不再调用的旧阵型卡片分支，正式侧栏已改用`UI-chuwudai-left-5buttons.webp`；旧图标分支和相应历史断言已移除，未改当前侧栏操作。

删除残留导入后，构造实际储物袋时复现旧确认框加载报错。现已移除确认／奖励框对size0／size1的冗余加载，确认默认直接沿用medium方法，阵盘确认仍用tiny，奖励仍用small，不复活旧素材。最终Godot专项28项0失败、runner退出0，当前UI、三种框、旧祠布局与16处插图实际加载通过；未跑鼠标、渲染或完整回归。

## 旧祠Atlas清理与新增保留排除（2026-12-02）

按用户明确指令删除16份旧地图AtlasTexture（共3,646字节），没有对应.import；[逐文件SHA与本轮静态核查](sources/shrine-atlas-cleanup-20261202.json)。当前旧祠整图、布局和地点图片原字节保持。

本轮指定的2张阿狸头像、3张地图图标和9张突破进度图均保留原图及导入配置，并退出清理候选；以后生成本报告／CSV统一读取[保留排除规则](sources/assets-cleanup-exclusions-20261202.json)，不伪造运行引用。先前确认预留继续保持。

## 在用阵型弹窗恢复、旧弹窗删除（2026-12-02）

用户确认被误删的是在用无标题底图。回收站未找到匹配项，已从当前Git HEAD恢复`UI-chuwudai-left-zhenxing.webp`及原始.import；恢复前已目视确认1386×1135无标题版本，SHA与来源一致。已按用户更正删除带烘焙标题的`UI-chuwudai-left-zhenxing-tanchuang.webp`及.import，[恢复来源与逐文件SHA](sources/formation-background-recovery-20261202.json)。

正式代码原本就引用恢复的底图，无需改路径或布局。隔离存档实际新建／配置弹窗8项0失败、渲染runner退出0，1080p单一标题、五类选择与按钮已目视；未跑鼠标或完整回归，未改真实档。此前记录中的阵型底图缺失状态由本节覆盖。

## 其他旧图与用途待复核（5个）

| 文件 | KiB | 引用状态 | 处理意见／证据 |
| --- | ---: | --- | --- |
| `assets/UI-tupo-female.webp` | 200.7 | 扫描范围未发现提及 | 未发现当前运行引用；可能是旧稿、备选或尚未接入的素材，逐项确认后再归档。 无匹配；已复核动态路径及UID |
| `assets/UI-tupo-home.webp` | 27.5 | 扫描范围未发现提及 | 未发现当前运行引用；可能是旧稿、备选或尚未接入的素材，逐项确认后再归档。 无匹配；已复核动态路径及UID |
| `assets/tanchuang-qingshizhen-xiulian-puxiajingtai-1.webp` | 667.6 | 仅文档／制作资料提及 | 未发现当前运行引用；可能是旧稿、备选或尚未接入的素材，逐项确认后再归档。 `output/imagegen/_generation/fire-earth-effects-2026-10-17/protected-baseline.json:1188`；`output/imagegen/_generation/wood-arts-2026-10-17/protected-baseline.json:1247` |
| `assets/tanchuang-qingshizhen-xiulian-puxiajingtai-2.webp` | 541.5 | 仅文档／制作资料提及 | 未发现当前运行引用；可能是旧稿、备选或尚未接入的素材，逐项确认后再归档。 `output/imagegen/_generation/fire-earth-effects-2026-10-17/protected-baseline.json:1190`；`output/imagegen/_generation/wood-arts-2026-10-17/protected-baseline.json:1249` |
| `assets/tanchuang-tongyong-huifu.webp` | 94.6 | 仅文档／制作资料提及 | 未发现当前运行引用；可能是旧稿、备选或尚未接入的素材，逐项确认后再归档。 `docs/qinglanzong-rest-shop-services.md:55`；`output/imagegen/弹窗插图/青岚宗/休息/N32-考核休息处/采用记录/20261123_inner_frame/sources.json:3` |

## 长青峰延期恢复台（3个）

| 文件 | KiB | 引用状态 | 处理意见／证据 |
| --- | ---: | --- | --- |
| `assets/tanchuang-huifu-qinglanzong-changqingfeng-huifutai-icon.webp` | 237.0 | 仅文档／制作资料提及 | 保留：2026-11-22用户明确延期恢复功能，配图与配置归档，不自动重启功能。 `docs/qinglanzong-rest-shop-services.md:118`；`docs/sources/qinglanzong-changqingfeng-recovery-deferred-20261122.json:15` |
| `assets/tanchuang-huifu-qinglanzong-changqingfeng-huifutai-small.webp` | 509.9 | 仅文档／制作资料提及 | 保留：2026-11-22用户明确延期恢复功能，配图与配置归档，不自动重启功能。 `docs/qinglanzong-rest-shop-services.md:118`；`docs/sources/qinglanzong-changqingfeng-recovery-deferred-20261122.json:16` |
| `assets/tanchuang-huifu-qinglanzong-changqingfeng-huifutai.webp` | 1294.8 | 仅文档／制作资料提及 | 保留：2026-11-22用户明确延期恢复功能，配图与配置归档，不自动重启功能。 `docs/sources/qinglanzong-changqingfeng-recovery-deferred-20261122.json:12`；`output/imagegen/弹窗插图/preview.html:1` |

## 当前同字节候选

清理前的7组已按用户要求处理：6组保留运行引用，另一组的2张闲置图框均删除。当前剩余候选与其他资源间未发现新的同字节重复组。

| 同字节文件 | 当前运行引用 |
| --- | --- |

## 孤立导入配置与缺失依赖

当前无孤立.import。原6份残留已按用户要求清理；既有源文件缺失与旧代码引用须另行区分，不能以删导入配置等同全部依赖修复。


仍有源码引用的既有缺图（不属于残留.import）：

- 强化第二辅材槽已改为在当前底图上叠暗层。阵型创建底图已恢复。

**无名旧祠当前用图：**`data/maps/wumingjiuci.json`和`scenes/maps/wumingjiuci_layout.tscn`直接引用整张`map-quyu-wumingjiuci.webp`；11处遭遇弹窗使用`battle-wumingjiuci-01-N03.webp`至`battle-wumingjiuci-11-N30.webp`独立地点图，宝箱／休息／采药分别使用各自专用图。16份旧Atlas只是失效的旧地图裁切坐标，现已按用户指令删除，当前地图与地点图不依赖它们。旧测试故意缺图与历史工具路径保留在JSON明细，不混入运行缺失统计。

## 明细与复查

- 本地完整2092项：`artifacts/assets-reference-audit-20261202/audit.json`、`inventory.csv`。
- 当前8项中文清单：`artifacts/assets-reference-audit-20261202/unused.csv`。
- 清理前审计、127项CSV及报告快照：`artifacts/assets-cleanup-20261202/audit-before.json`、`unused-before.csv`、`report-before.md`。
- 只读扫描／报告脚本：`artifacts/audit_assets_20261202.py`、`artifacts/report_assets_20261202.py`。
- 19张／11张旧图、2张标题与6份无源导入、16份旧Atlas各批分别记账；未提交推送。
