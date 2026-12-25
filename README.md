# 苍澜界

本文件只讲**运行、验证、生成工具与架构**。当前进度与下一步见[核心入口00](00_新线程必读_当前进度与下一步.md)；历史功能动态（2026-09 至 2026-12-10）已原样归档到[README 功能动态归档](docs/archive/README-feature-notes-until-20261210.md)。

Windows 试玩包构建与验证见[打包与 Steam 上架安排](docs/steam-release-plan.md)。用 `python -B tests/test_windows_packaging.py` 检查数据、日志和发布失败处理，无需启动引擎。

地图上按 Esc 或点齿轮，选择「操作说明」即可查阅[五页图解](docs/game-entry-points.md#五页操作说明)。点击目录、页码或按左右方向键切页，按 Esc 或点右上角 × 返回系统菜单。

地图自由探索时，按 **F2** 将当前进度存入 01 快速档，按 **F3** 直接读取 01。可在「系统设置 → 操作」改键。游玩时长只累计游戏窗口在前台的时间。[存读档与计时规则](docs/game-entry-points.md#地图快捷存读档与游玩时长)

费用维护以 `data/equipment/resource_costs.json` 为已确认源。先检查费用与强化配方，复核后依次运行 `python tools/build_resource_costs.py --write` 和 `python tools/build_enhancement_recipes.py --write`，再按下节核对共用说明。费用命令同时核对[费用定稿](docs/equipment-resource-costs-confirmed.md)，不反写扩充源。隔离 APPDATA／LOCALAPPDATA 后运行 `tests/equipment_resource_cost_tests.gd` 和 `tests/enhancement_execution_tests.gd`。

## 功能说明生成与核对

本节的内容生成命令默认只读检查，也可加 `--check`。按 Markdown 复核来源和差异，只有 `--write` 会发布。使用普通 Python，切勿用优化模式。命令拒绝缺失的必需源、未知选项和不兼容的对白句位。用 `python -B tests/test_content_build.py` 复测失败恢复和输入校验。

物品按下列百科复核，早期 T01 Excel 导入已停用。历史装备扩充、低品级追加与书术映射工具仅预演。需要对照时用 `--candidate-dir` 指向工程外尚不存在的新目录，不接受 `--write`。三堂对白工具只核对或发布对白，不再分发头像或写入初版地图。人物出游不更新历史素材清单。

[法术展示短文](tools/sources/spell-presentation-copy.md)由 `python tools/sync_spell_presentations.py` 与图框清单、法术 ID、分支及现有导入设置核对。运行时正文仍由游戏根据实际参数生成。

武器以[武器百科](docs/武器百科.md)为参照基准。修改前运行 `python tools/build_weapon_encyclopedia.py --check` 对照本页与正式配置，有差异先核实定案，避免覆盖人工修订。修改后同步源稿、配置及百科的实战要点，功能正文改动先按下文生成。核准差异后运行 `python tools/build_weapon_encyclopedia.py --write` 更新标记内的索引、暗器清单、图片和三阶段条目，再运行 `python tools/build_functional_descriptions.py --equipment-only --check`，本地有百科时会一并比对。百科手写部分保留在标记外。

[防具百科](docs/防具百科.md)按同样流程维护，使用 `python tools/build_armor_encyclopedia.py --check` 核对，确认后用 `--write` 更新索引、联动及三阶段条目。

[法器百科](docs/法器百科.md)使用 `python tools/build_artifact_encyclopedia.py --check` 核对，确认后用 `--write` 更新用途、属性、修炼与突破索引和三阶段条目。

[暗器与符箓百科](docs/暗器与符箓百科.md)用 `python tools/build_consumable_encyclopedia.py --check` 核对，确认后以 `--write` 更新速查表、图片和各阶段说明。工具自动隔离用户目录，通过 Godot 读取实际悬浮说明，不读取存档。手写搭配说明保留在 `consumable-catalog:start` 之前。

[阵盘百科](docs/阵盘百科.md)用 `python tools/build_board_encyclopedia.py --check` 核对，确认后以 `--write` 更新速查表、逐盘差值、图片和悬浮说明。工具在隔离目录中通过 Godot 读取主角阵盘及实际布局。获取和换盘说明在 `board-catalog:start` 之前手工维护。

只改百科时仅检查对应百科。装备说明检查会同时核对本地已有的武器、防具和法器百科。

每次新增 `docs/*百科.md` 后运行 `python tools/sync_encyclopedia_links.py --write`，将所有百科的互链放在一级标题下方。用 `--check` 只读核对。页内导航紧随跨文档导航。

百科关键词配色取自 `data/ui/` 两份关键词表、`item_tooltip.gd` 和 `effect_system.gd`。七系属性字沿用 `data/ui/technique_categories.json` 的 `text_color`，缺省时取 `color`。配色变更也按上述流程核对和更新。`weapon-keywords:start` 至 `weapon-catalog:start` 及对应的 `armor`、`artifact` 手写段仅刷新关键词样式。预览器需支持内嵌 HTML 及行内样式才能显示颜色。

暗器专项在隔离环境设置 `$env:POI_THROWABLES_ONLY='1'`，用 `tests/run_t01.ps1 -Script res://tests/consumable_integration_20261202_tests.gd -Special` 运行，完成后 `Remove-Item Env:POI_THROWABLES_ONLY`。

修改法术基础灵耗或气血增伤文案后，运行 `python tools/check_technique_progress_copy.py`。它按正式目录核对两份《七系功法简明介绍》、法术详情和进度树已有的施法费用，并比对气血增伤分支的中栏标签、详情要点与实物提示。木系两棵进度树采用短标签，施法费用展示在右栏。

功法和法术的注册参数可用 `python tools/build_cultivation_library.py --check` 逐项核对。该命令比较生成结果与正式目录中的费用、冷却、分支等字段，保留当前文件。

已发布的七系功法强化详情由[357 项强化文案](output/imagegen/七系功法_357项强化文案.md)、[56 项法术文案](output/imagegen/七系功法_56项法术文案.md)及功法注册数据生成。变更其中的数值时，先核对[核心定案 01](docs/01_核心定案_七系功法与战斗规则.md)和实际结算，再改对应源条目。运行 `python tools/sync_technique_enhancement_details.py --check` 比对完整详情。若确认源稿已更新而运行 JSON 仍旧，将 `--check` 换成 `--write` 重新生成，审阅差异后再用同一命令核验。这个检查比对文案和生成结果；有战斗逻辑变更时还要运行该机制的专项。

强化冷却由 `tools/build_enhancement_recipes.py` 合并各批配方，默认读取 `data/equipment/enhancement_rules.json` 的累计减秒值。标有 `custom_cooldown` 的配方保留各阶段指定值。用 `python tools/build_enhancement_recipes.py --check` 比对，储能抵消与空盾补充专项为 `tests/artifact_reserve_tests.gd`。只更新既有装备说明时用 `python tools/build_functional_descriptions.py --equipment-only --write`。

按[敌方部件说明清单](tools/sources/enemy-description-scope.md)逐件核对共用、手写和动态三种来源。用 `python tools/build_functional_descriptions.py --enemy=jinsuilinghuang --check` 核对指定敌人，可重复指定 `--enemy=主档文件名去掉后缀`。换成 `--write` 时只更新选中敌人的共用文案。手写和动态部件必须保留各自的显示逻辑。

物品数值或强化配方修改后，运行 `python tools/build_functional_descriptions.py --write` 生成共用文案；`--check`只读检查发布数据是否过期。生成数据为`data/equipment/functional_descriptions.json`，表达规则共用`tools/build_equipment_description_review.py`，不要另改一套文案。

需要更新审阅页时，先隔离APPDATA／LOCALAPPDATA，再运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tools/export_equipment_description_review.gd`，随后运行 `python tools/build_equipment_description_review.py --write`；生成器会逐版本校验实际游戏输出与定稿一致。直接相关检查为`tests/functional_description_tests.gd`，加`-Render`只做静态画面。全部验证均使用隔离环境，不操作真实存档。

### 独立观察书术

打开`scenes/main/cultivation_preview.tscn`，选择GameManager节点，在检查器修改`preview_spell_id`与可选`preview_branch`，按F6运行。默认庚锋剑；例如`base.spell.metal_03`＋`返剑`观察剑幕，`base.spell.metal_07`＋`返锋`观察兵甲化元转伤。也可从终端启动：

```powershell
& 'E:\games\Godot_v4.7.2-stable_win64.exe' --path . res://scenes/main/cultivation_preview.tscn -- --preview-spell=base.spell.water_02 --preview-branch=裂冰
```

场景临时习得所选法术所需重数，主角阵盘放入法术和青石短剑。点击开始后可查看状态与战斗记录，悬浮法术可查看当前分支。预览使用独立的 3×3 阵盘和基础 50／50／50 资源。观察守岳式时，木桩在法术待发后以短剑打出一次可抵挡的暴击。

正式学习账本随工作档写入 `learning`。旧档缺少该字段时可从同路径的 `.cultivation.json` 迁移。地图功法页可设置主修，预选强化分支不扣费。满足条件后点击「学习法术」或「确认强化」才提交选择与相应费用。战备页只供查看。[强化页交互与学习记录](docs/technique-enhancement-detail-layout.md)

## 运行

区域地图吊牌用 [bake.gd](tools/map_plaques/bake.gd) 离线生成无损 WebP。新增地区按[吊牌制作规范](output/imagegen/区域场景/区域地图吊牌/完整牌身通用标准.md)登记取色与文字范围，按单图命令生成到新目录后复核。

素材清理补充（2026-12-02）：当前战斗标题使用`UI-battle-logo.webp`，阵型创建入口位于侧栏五按钮区、使用`UI-chuwudai-left-5buttons.webp`；下方早期说明中的title／title-zhenxing已退役删除。无源.import残留已清零，确认／奖励框直接初始化现行medium／small图，阵盘确认仍用tiny；[本轮记录与验证范围](docs/sources/legacy-tail-cleanup-20261202.json)。

阵型底图更正（2026-12-02）：在用`UI-chuwudai-left-zhenxing.webp`与.import已从Git恢复，旧带题字`-tanchuang`版本已删除；[8项专项与1080p实际弹窗验证](docs/sources/formation-background-recovery-20261202.json)。16份旧祠Atlas已清理，当前地图仍用map-quyu整图及独立地点插图；用户指定预留素材从清理候选排除。

**储物袋卡片／物品说明（2026-10-11）：**图片区为正方形、名称条接在下方。单击选中，按住移动后拖拽；右键装备／换盘与左上上阵数量不变。选中卡悬停说明驻留，框外左／右键关闭；核心正文悬停某关键词才展开该词的单条释义。地图与战斗共用；规则和实现见[储物袋设计](docs/map-inventory-design.md)文首。直接交互检查：`./tests/run_t01.ps1 -Script res://tests/item_selection_tooltip_tests.gd`（headless隔离鼠标、内存库存）。此条覆盖下方旧全词义常驻展示。

阵盘加成与换盘时机见[核心定案第 1.34 节](docs/01_核心定案_七系功法与战斗规则.md#134-青岚宗阵盘境界门槛与换盘2026-10-06)。用 `tests/qinglan_bonus_tests.gd` 验证状态容量及来源，用 `tests/battle_loadout_persistence_tests.gd` 验证[战斗置换保存](docs/map-inventory-design.md#战斗置换保存为当前布局2026-11-10)。

**默认显示（2026-09-30，原生2K基准）：**启动采用全屏，跟随显示器原生分辨率；根逻辑画布、窗口尺寸预设均为2560×1440，当前2K屏实测输出同为2560×1440。`canvas_items`按实际输出像素绘制，`keep`保持16∶9；非16∶9屏幕留黑边，HiDPI开启。Head、储物袋及战斗等现有界面保留1920设计坐标按比例排布，文字随显示尺寸重新栅格化；物品悬浮说明改用2K整数像素尺寸，在2K下以1∶1纹理合成，修复原弹出层二次采样发虚。地图、储物袋、弹窗和战斗界面保持原有相对尺寸。Godot内F8停止旧运行后重新F5生效；旧导出包需重新导出。玩家自选分辨率及窗口／全屏选项留待设置菜单实现，当前齿轮仍是占位入口。

**状态设计后续确认（2026-09-22）：**[最新规则](docs/archive/legacy-baselines/combat-status-design-2026-09-22.md)已补齐流血共同刷新5秒、缠绕／连环触发减层、重伤延迟2秒生效后逐秒减层、雷印每次雷攻消耗10层且最多引雷一次、驱散余层5秒与新增触发、独立追击率和派生伤害默认限制。灵盾基础吸收30%，实际吸收min（当前灵盾值，伤害×吸收率），法器可提高吸收率；破甲先经护盾类规则再计算进入护甲阶段的剩余火伤。资源统一支持1位小数，状态层数为整数；这是设计记录，未改战斗程序。后续在21状态基础上进入装备、法器、功法和法术设计。

**剧情与领取（2026-09-21）：**只有显式配置 `trigger=arrival` 的剧情推进节点会在到达时自动触发，包括路线途中经过；剧情结束继续原路线。其他非剧情事件默认 `trigger=click`，到达或经过均不触发，玩家停在该点后再次点击同一路径节点才会启动。N20青岚宗弟子说“那这个先借你”后，推进会出现“获得物品”温玉佩卡片，点击白色黑体“收下”按钮才加入储物袋并播放拿取音效，随后继续对话。当前测试阶段每次重启都会再次显示温玉佩领取框；点击“收下”时，储物袋内已有2件及以上则不增发，0／1件则新增1件（阵盘不计入），继续剧情。原物品与领取记录保留，事件reward的`test_replay_on_restart`关闭后恢复一次性奖励规则。储物袋单件不显示数量，多件显示×N。详见[当前剧情规则](docs/map-interaction-design.md)，覆盖下文旧操作说明。

**地图主角动画（2026-09-20）：**已换为新站立16帧、行走26帧、跑步16帧精灵表，逐行连续循环；行走最后4个空白格不播放。保留原移动速度与走跑规则，详见[当前玩家动画配置](docs/map-player-design.md)。F8停止旧预览后F5查看。

**属性加成栏：**灵力下依次显示护甲／护盾、分隔线和反锋／生机／润脉／附炎／坚韧／轻灵／雷蕴，悬浮图标查看说明。数值汇总已配置的境界、阵盘与盘内道具常驻加成，护甲统计防具上限加成，未配置为+0；全部分类页同时展开全部17个二级按钮。

**储物袋分类：**全部／收藏／器物／消耗／灵材／蓝图／关键／杂物。器物、消耗、灵材、蓝图各有对应二级；消耗类使用“掷具”，蓝图类不设“阵图”。关键／杂物无二级；切换一级清除原二级选择，再点已选二级可取消细分。物品包含武器、防具、法器、丹药和暗器，详见[最新分类表](docs/map-inventory-design.md)。

**物理倍率与毒蚀已接入：**斩击对无甲120%、穿刺对轻甲120%、钝击对重甲120%；斩击／穿刺对重甲80%，其余上述物理组合100%。伤害、气血和护甲保留小数。毒蚀首次第2秒跳伤，此后每秒按层数直接扣血并减1层，追加层数不重置计时，消毒散可清除和免疫；怪物施毒配置留待后续。详见[当前规则与简洁关键词](docs/archive/legacy-baselines/combat-damage-toxin-2026-09-19.md)。

**物品悬浮说明（2026-09-30，原生2K尺寸）：**地图与战斗共用720px说明框，现有45个关键词已按用户审阅色卡接入，包含全部21状态及12个新增防护／控制／战斗词。关键词统一加粗宋体，四伤害类型为白色；三资源词使用顶部状态栏数值文字色，词前加入同字号原图标，图标左右各留一个40%字号的窄空格并保持与资源词同行。冷却与发动效果块置于首段，缠绕等状态解释移入下方“关键词含义”；下方释义内部也高亮，但不递归增加条目。四伤害类型／命中／冷却／消耗／三资源不附独立词义，毒蚀免疫及XX上限仍只识别基础词。普通正文及词义解释使用与储物袋物品名称相同的微软雅黑常规体；当前原生字号为普通正文29px、上层关键词31px、释义24px、宋体标题40px、分类标签21px，硬回车间距11px。分类标签统一普通字体与#A7B8C5，原悬浮操作保持。完整词表、色值和配置入口见[说明排版与关键词](docs/map-inventory-design.md)。

**早期 115 件道具的验收范围**　旧10件保留身份与图片，数值更新为08当前分类正文；27件下品、27件凡品武器及28件凡品护具已补齐图片，其余33件空图可查看与使用。27下品／88凡品均已逐件验证激活或被动来源；丹药首瓶检查条件后开局可用，实际服用消耗一瓶、再进入CD。持续恢复按2／4／6秒结算，耗尽腾格后既有药效仍继续。详细数量和当前参数可悬浮查看。

**青石镇独立预览：**打开`scenes/maps/qingshizhen.tscn`后按F6。 使用`assets/map-quyu-qingshizhen.webp`原底图，参考`map-qingshizhen-route.webp`绘制30个map-dot节点、39段与河湾相同的金色发光虚线路线；参考图红线、红勾和蓝框不在游戏中显示。主角默认站在西南桥头、行商旁的N25节点（187,1469）。修炼所N01、仙门商铺N05、仓库N12、酒馆N13、草药铺N14、商铺N16、公告栏N18、医馆N19、悬赏栏N21、铁匠铺N23、驿站N24使用地点方框路牌；许愿树N11、植物N22、土地祠N27使用map-dot2，家N03使用map-dot3。水井N10保留路径点、不显示路牌；其余路标及剧情、遇敌尚未配置，等素材和规则后补。微调可打开`scenes/maps/qingshizhen_layout.tscn`，移动Points或编辑Routes曲线；打开青石镇场景按F6查看。地图仍按图宽适配、初始125%、可拖动／缩放，点击节点按最短路线移动；地图与战斗储物袋沿用现有共享入口。

**青石镇路牌动效（2026-09-30）：**20块路牌与河湾共用配置：16块地点牌仅底框缓慢明暗呼吸，许愿树／植物／土地祠整牌轻浮，家园圆牌仅内部图标呼吸。路径圆点与坐标保持静止，已采用同款mipmap过滤。具体参数见[地图交互](docs/map-interaction-design.md)。

**青石镇出口路牌：**北侧N02、东北N04使用`map-likai-you`，西侧桥头N15、西南N25、南侧出生点N30使用`map-likai-zuo`，均为`map-dot5`方框；N25已配置返回青石河湾EastExit的确认弹窗，其余出口目前仅展示。

**F5按存档恢复地图位置（2026-10-09）。** 主入口为`scenes/maps/session_start.tscn`，受控地图目录为`data/maps/session_maps.json`。每次到达节点自动保存；移动中退出恢复最后到达节点，不恢复半路坐标。没有位置的旧档从青石河湾EastExit（3113,823）开始，之后自动续存；失效地图／节点也回退默认起点。读档不会自动重开节点弹窗。青石河湾场景仍为`scenes/maps/qingshihewan.tscn`，38个节点、41段路线，原布局见`scenes/maps/qingshihewan_layout.tscn`及[地图编辑指南](docs/map-editing-guide.md)。位置专项：`./tests/run_t01.ps1 -Script res://tests/map_location_resume_tests.gd`，仅用隔离存档。

**地图遭遇战（2026-10-05）：**截图位置已纠正为东北林道N12（2575,319），此前误绑N30已撤除。敌人默认存在，到达／途经自动打开“夹壁山径”，显示赤鬃獠猪／凡人级·首领。新battle-tanchuang-full底图中间增加左3右2的敌人道具区域：六个空槽、渐隐金色竖线及四行带图标说明。猪实际气血／体力已同步为96／98，天生轻甲、开场护甲0／上限6，无阵盘加成；对应弹窗行读取实际数据，但甲型行只显示“轻甲”、不展示护甲数值。四项说明使用20px楷体：气血96、攻击“穿刺主，钝击辅”、甲型轻甲、特点；其下另起一行“高气血·蓄势爆发”，“高”与“特”左对齐。四个标题行垂直居中，额外描述不参与居中；左竖线#aeada8；不展示体力；标题下移4px，两按钮及间距均缩小20%。穿刺／钝击、蓄势仍为展示目标，尚未新增对应器官，攻击暂沿用原爪子。“开战”保存库存后，地图画面与音乐同步1.5秒渐隐，全黑时进入战斗，战斗画面与音乐同步1.5秒渐显；遭遇框“撤退”或Esc留在该节点，可再次挑战。胜利后点击“返回地图”回到N12，路牌消失、重走不再触发，同次运行重进地图保持；战中撤退／失败／平局不消灭敌人。当前测试阶段关闭游戏后重启自动重生，未来刷新机制尚无定时规则，已留重生接口。弹框缩小20%，预览与战斗共用battle-qingshihewan-zhu，预览等比裁切、四角内凹。奖励尚未新增，详见[地图交互](docs/map-interaction-design.md)。

**地图音乐与转场（2026-10-05）：**河湾循环bgm-qingshihewan-1；青石镇依次循环bgm-qingshizhen-1／2。普通进入／跨图离开音乐3秒渐入／渐出；进出战斗改为画面与音乐同步1.5秒渐隐＋1.5秒渐显，全屏均匀变黑／展开，回图音乐从暂停位置续播。地图间确认切换后，旧图3秒方向渐黑、全黑换图、新图2秒展开，合计5秒；河湾到镇两段均左→右，返回均右→左，未来方向按各出口／入口位置确定。转场期间锁定输入；战斗进出使用独立3秒全屏淡入淡出，淡入完成后才推进战斗计时。

**独立进入战斗：**打开 `scenes/main/main.tscn`，按F6运行当前场景，此独立入口默认灰脊山狼。主角阵盘与剩余储物袋读取地图I键界面最后保存的配置；初次没有存档时阵盘为空，储物袋按物品配置中的开局发放标记和数量初始化；旧存档保留已有单位、奖励和阵型并一次性补齐。战斗消耗持久化，重载不补回；战斗换装保存为最新配置，下次战斗沿用。队友按地图玩家快照中的 companion_ids 出战，空名单为单人。青璃、玄川与三种旧丹药由回归测试显式加载。以下为保留的战斗界面和操作说明。

**地图储物袋界面：**在地图中按 **I** 打开；再按I、Esc或“返回游历”关闭。保持原Head，打开时暂停地图移动并隔离鼠标操作，关闭后继续原行程；对话／事件进行中不能打开。左侧保留空宗门位，标题为带title-zpsxjc图标的“属性加成”，题字为“天地灵物，纳于一盘”；中间带title-zhenpan图标的“阵盘”使用zhenpan-bag（3×3）；右侧“储物袋”标题使用title-chuwudai图标。三个标题图标均与26px标题文字等大。界面内部整体等比缩放，不同宽高比保留余量，按钮与贴底插画的相对位置保持。下方阵型卡片区移除独立标题并在容器内上下等距居中；92×138卡片无边框和内部底色，78×78图标距左／右／上均7px，且不随一／二行名称移动。阵型记录入口上方显示title-zhenxing，下方依次显示加粗“＋”和“阵型记录”。点击入口选择图标、用17px输入提示填写名称并保存当前道具格位；保存选项取消勾选后仍保留小方框，只移除勾。重启游戏后记录仍保留，名称最多显示两行，超长时第二行以“…”结尾。点击已保存卡片恢复布局；鼠标进入卡片即开始3秒计时，随后出现三横线修改按钮，可改名称／图标，勾选更新布局才覆盖原道具记录。多个阵型可用滚轮横向浏览，新增／修改／恢复均立即保存，不提供额外战斗加成。右侧“储物袋”有搜索、收藏／常用／灵材、类别、品质筛选及强化等级／获得时间双向排序，顶部采用紧凑无描边按钮。六件武器／防具当前强化等级均为0；点击等级或获得时间选择主排序，再点切换升降序。已加入青石短剑、猎弓、短柄铁锤各1，品质下品，使用item-level-level1内部底图与灰色圆角边框，卡片为3:4；下边框中央跨放约两个名称汉字宽的item-level-levelbq1“下”标签，左上不显示品质字样；卡片分别显示“武器／剑／斩击”“武器／弓／穿刺”“武器／锤／钝击”，右上角为1列×2行竖向占格。悬浮查看伤害／CD／耗体，武器图片使用weapon-qsdj／lg／dbtc。另加入粗布甲、旧铁盔、木圆盾各1（见下方防具规则）。六件物品图均有1px深灰黑平滑轮廓。Head以下以inv-background作50%透明底层背景，保持图片比例，前景面板不透明度不变。品质选项随物品生成。搜索框内输入字母I不会关闭界面，可用Esc退出；弹窗打开时Esc或I先关闭弹窗。可拖入行囊、盘内换格或拖回储物袋，右键随机放入／取回；地图整理无CD，冲突不转移物品。I／Esc／返回游历关闭时自动保存，重启保留位置和剩余库存。正式F6战斗读取这份配置；战斗置换后的阵盘及道具布局立即保存并供下次战斗沿用。保存文件为user://inventory_loadout.json。见[界面设计与物品接入](docs/map-inventory-design.md)。

储物袋筛选补充：第一排为收藏／常用／灵材／配方／储物袋，末尾储物袋代表完整库存；第二排补入法器／问答／材料／招式并保留武器、防具等项目类别。第一排选中项显示金色描边与柔光，第二排选中项显示蓝色描边与柔光，未选类别保留细框。

**地图顶部状态栏：**地图从顶部栏的横向金线下方开始（1080p约91px），金线下方无额外背景填色；head3图片自身延伸的装饰保留。固定显示张辰宇头像、姓名、实际境界元婴、年龄15岁、寿元80年；当前含阵盘加成为气血55/55、体力55/55、灵力50/50，资源从实际角色与阵盘配置初始化。元婴测试修为初始0/100，灵石及历练初始0；胜利后的修为/历练奖励及升级体系后续开发。Head左侧齿轮按钮为未来设置入口，右侧三横线圆角矩形按钮为未来任务列表入口；当前仅有手形光标和悬浮说明，点击不执行功能。左上青石河湾竖牌悬挂在head下沿，固定显示且保持原图比例。map-head3姓名框和map-head2右饰由金色水平线连接，内部为中间#0b1320、两侧渐增蓝色的渐变；地图平移、缩放、打开事件图或对话都不会关闭顶部栏。地图与独立F6战斗共享库存消耗；地图开战传入最新资源，战后回写实际结束值，气血归零战败时地图气血恢复1点、体力与灵力保留战败瞬间值，战斗内仍显示0气血及战败画面；返回／跨地图保留小数且不补满；当前只接同运行期，未扩展重启资源存档。设计见[地图顶部状态栏](docs/map-status-header-design.md)。

**地图对话：**从东侧起点前往大桥西端N37（过桥后的第一个节点），主线剧情会在到达时自动开始；沿较长路线经过主线节点也会停下触发，完成后继续原路线。map-dialogue对话框中心在屏幕高度75%处（新版圆框底板按既有屏宽比例显示，头像填满圆框，1080p使用31px楷体），左侧为player-1-1头像。对话或插画剧情显示时，可点击鼠标左键或按空格逐段推进；按住空格不会连续跳段。之后到达中央小屋旁N20会自动显示事件框和插画，头像按说话者切换；第15句后仍须在奖励框点击“收下”领取温玉佩，空格不能代替领取。插画在放大三分之一的基础上再等比放大25%，以原底边中心为锚点向上扩展，保持与对话框的间距且不重叠。事件期间地图移动、拖动及缩放锁定；完成只隐藏对应路标与内部图案，路径点保留，本次运行不重复。未来其他非剧情事件默认不会在到达时自动打开，需停在对应路径点后再次点击该节点触发。设计与数据入口见[地图节点互动](docs/map-interaction-design.md)。

储物袋现在完整遮住敌方信息，阵盘不再显示黄色矩形选框。从储物袋按下物品即显示阵盘实际大小的拖拽预览，包含CD圆圈和数量样式；进入阵盘后按物品中心提示最近占格，可放为绿色、冲突为红色，放置位置与提示一致。库存仅在成功放入时扣除。拖拽保持阵盘屏幕尺寸，冷却预览去掉矩形黑底。拖入的新占格只覆盖一件物品时可替换并整件退回库存；覆盖两件则拒绝，已有取回／装备限额及入阵CD不变。

底部主按钮战前显示“开始战斗”，大图标与文字整组居中。三处按钮点击采用轻缩后平滑恢复，已去掉亮度闪动和松开后二次缩放；音效保留。

状态条使用高度108px的半透明深灰横向底板，上下边缘明确，仅右端渐隐消失。随从技能仅保留各自圆框周围10px宽的阴影，内侧稍深、外缘淡出，没有成片底层。

2026-09-09界面细调：分隔线整行上移10px，设置齿轮改为清晰几何图形并采用播放按钮同色；随从头像与技能圆框间距约14px。仅调整显示，不修改源图片或战斗规则。

Godot打开project.godot，打开战斗场景后F6运行。默认按显示器原生分辨率全屏，根逻辑画布及2K屏输出均为2560×1440；战斗保留1920×1080设计布局等比适配，文字随显示尺寸重新绘制，窗口最小1280×720。双方各一个主角和一个居中3×3布袋阵盘（zhenpan-bag.webp）。正式入口主角与队友读取当前玩家快照；目前companion_ids为空，不生成测试队友，头像＋状态条在屏幕左半边居中。旧两名配角只保留在回归测试模式；不再有前后排。

正式主角的姓名、境界、头像和当前气血／体力／灵力读取玩家快照。地图与战斗共用 `data/ui/player_portrait_frames.json`，从凡人到化神分别对应 `UI-player-level-1.webp` 至 `UI-player-level-6.webp`。队友按实际名单生成，保留各自的头像并按自身境界取框。怪物头像框由敌方美术配置指定。

2026-10-06最新：对阵战前216×216，中心固定为屏幕中心上移20px；开战后3秒内逐渐放大至1.6倍并完全淡出，独立于模拟倍速，暂停／继续不重播。玩家阵盘显示边长569.92（+4%），敌方548；背景采用中心淡、四周及角落较深的宽范围渐变蒙版，保留阵盘局部阴影和侧边轻降饱和，覆盖旧整体统一压暗10%方案。两侧题字和中间战斗状态移到连续金色分割线上方。战斗记录同比缩小至与置换图形等高，上方增加渐隐金线与小菱形。旧240×240及开战后缩至85%／保留40%Alpha的方案已由此覆盖。

境界名称和顺序由 `data/cultivation/` 配置。头像框的文件映射和裁切参数由表现层维护。

储物袋和阵盘操作已接入拿起、成功放置、无效放置三种音效。普通武器命中时，在实际目标头像同步播放剑击声、斩击光痕和向下淡出的红色-X；数字等于实际扣除的气血，颜色与气血条一致，同刻命中数字错开。音效和动画不影响战斗模拟时间。

战斗循环播放assets/battle.mp3；从地图进入时随画面1.5秒渐入、返回地图时1.5秒渐出，独立F6入口直接播放。战前整理、打开储物袋、战斗暂停和倍速不影响音乐。

1. 战前可直接整理我方阵盘。战前或战斗暂停时，点中列底部左侧“置换”，开关右侧共享储物袋；正式入口直接复用地图版910×910储物袋与六列物品卡、筛选／搜索／数量控件，Esc关闭。运行中按钮禁用，不自动暂停。战斗暂停时仍需打开此面板才能整理，关闭面板不恢复战斗。
2. 所有物品放入辰宇的唯一阵盘；右键储物袋物品随机放入合法位置，或拖动到具体格位。同种丹药自动叠放。
3. 阵盘内拖动换位置保留全部进度；右键收回1件/1瓶，拖回收回全部未开瓶，已开瓶无法收回。拖拽图像居中跟随鼠标。配角没有阵盘。
4. 空格开始/暂停/恢复。开战或恢复自动关闭储物袋并锁定编辑；战斗进行时调整按钮置灰。
5. 右上依次为暂停、0.5x、正常播放、2倍图标；正常播放可开始/恢复并设为1倍，半速/2倍只设速度。F1/F2/F3仍对应0.5/1/2倍速。状态在居中计时下方；底部主按钮显示“战斗开始／战斗暂停／战斗继续”，暂停操作配battle-icon-wait，开始/继续配battle-icon-battle，继续时保留当前倍速。下排“置换／撤退”使用新图片，三处按钮均有按压回弹及合成点击声。日志数据保留，旧可见入口已替换。
6. 前后排阵型机制已取消，配角不能被攻击或作为物品放置目标。战斗结束后重新运行项目可开始新测试。
7. 战前准备时点击「撤退」直接返回地图，普通遭遇退回进入遭遇前的节点，敌人留在原处。开战后撤退需要 3 个战斗秒，倒计时随倍速变化，暂停时冻结。倒计时内照常交战，若提前或同刻分出胜负或平局，以该结果结算。战中撤退完成后可选择「战斗复盘」或「返回地图」。

头像旁不再常驻显示姓名/等级，境界边框保留。主角资源组与头像垂直居中；配角在主角左侧上下排列，显示自身境界框头像及右侧两个特质槽，不显示资源。计时器约386.67×77.33、39号数字，右侧空一格加20号“秒”，使用battle-time.webp底板；中央对阵标记使用battle-start.webp。右上图标按钮48×48、底色2d261f，末尾新增禁用的齿轮系统设置占位。左上title.webp向右移，后层使用放大后的520×154.67 title-bg.webp墨色背景。左侧题字与标题图片居中对齐，其左侧也有短分隔线。分隔线在“逆天而行 · 道在心中”、居中战斗状态和“山河万物 · 皆为道场”处断开。对阵图标放大至180px并稍下移。资源名称改为气血/体力/灵力三种图标，状态条有金属细边、暗槽和柔和高光。

## 配角特质

每方最多两名配角，每名最多两个特质槽，主动/被动任意组合。配角无气血、体力、灵力，不受击、不耗资源，没有独立阵盘；本轮未开发招募或特质编辑界面。

| 配角 | 特质一 | 特质二 |
| --- | --- | --- |
| 角色2（炼气） | 主动回春诀：每6秒为主角恢复5气血，满值也轮转 | 主动护元：每5秒恢复2护甲，不超过上限、不增加上限 |
| 角色3（筑基） | 主动离火诀：每4秒造成5普通法术伤害，不引发反击 | 被动培元：主角气血上限及初始气血+20 |

随从头像高为主角的 2/3。两个特质槽按随从配置的顺序显示特质名称和元素色。主动特质下方显示黑底冷却时间，被动特质只显示名称，空槽显示短横线。

特质由data/traits定义，角色JSON的traits数组引用稳定ID；相同特质在不同槽位独立计时。被动按来源重建，不重复叠加；等级本身不提供属性加成。五行属性在data/elements中配置，金黄、木绿、水蓝、火红橙、土黄，无属性白；本轮无克制。物品JSON可指定element，未指定默认为无属性。玄火剑/赤霄剑标火，青锋剑标金，其余现有物品无属性。

## 物品与CD

实际物品参数来自08分类正文及`data/maps/inventory_items.json`。武器轮转消耗体／灵；1／2／3／4／5把武器所有原有耗体分别100%／125%／150%／175%／200%，以后每把增加25个百分点，零耗体不额外生费，灵力费不乘此倍率。直接攻击的法器基础命中95%，14种暗器基础命中90%，均无武器普通暴击。详见[法器百科](docs/法器百科.md)与[暗器与符箓百科](docs/暗器与符箓百科.md)。

丹药实际使用后消耗一瓶并重开完整CD，首瓶开战检查条件后可用；同款持续恢复未完不自动续服。每个具体丹药／暗器最多一叠10件，数量多于1时可自选上阵份数。不同物品分别占格，共用逻辑而不共用CD。新放入的物品仍需战中3秒入场CD；追加同叠保留原CD，新单位各自等待入场。暂停冻结玩法时间，倍速只改变模拟时间。

所有攻击指向对方主角，气血归零停止后续事件。普通自动武器CD结束时资源不足则本轮空转、不扣费并重开完整CD，资源恢复不补发；预备式、手动待发及其他器具的既有等待规则保留（核心01第1.26节）。无可继续战斗的事件时判平局。地图连续遭遇沿用上场结束后的三资源；独立F6重启仍初始化，完整跨进程资源存档未接。

## 护甲、详情与阵盘

护甲上限由装备聚合，开场按[防具百科](docs/防具百科.md)中的上阵规则授予初始值。战中加上限不免费补甲，卸装截断至新上限。主角甲型由 [ArmorTypeSelection](scripts/simulation/armor_type_selection.gd) 逐项加权比较，全部并列时按盘面顺序自动决定。地图与战斗共用[套装联动判定](scripts/simulation/t01_combat_rules.gd)，规则见[核心定案](docs/01_核心定案_七系功法与战斗规则.md)。防御元素独立计算。旧固定减伤夹具仅用于历史回归。

同轮先结算灵盾／雷盾／剑幕的实际损失及盾反，再落甲血余伤；盾反击败攻击者则中止未落余伤。普通灵盾先扣兵甲化元之外来源，最后扣本术份额；返锋只消费本术剩余的一半。状态区显示护甲、灵盾、逐层雷盾、剑幕、21状态及控制／临时药效；“战斗记录”显示费用、伤害、恢复、状态和盾事件。


储物袋每行5件，图片严格居于卡片中央，数量跟随图片右下角；竖排名称、靠右占格小图和圆角标签。悬停储物袋或阵盘物品可查看真实数值与轮转/进场/即刻效果。

物品实际轮转生效时同步淡白闪光和轻微放大/回缩，持续0.24展示秒，最后一瓶消耗也有反馈。气血/体力/灵力状态条改为圆润两端及斜向明暗层，颜色与居中数值保持。居中计时增加棕色框，60秒前显示12.34，之后显示01:12.34，两位小数，状态仍在下方。

初始布袋与敌方 3×3 阵盘分别按各自配置读取图像和格线。原4×4皮肤配置继续保留供历史内容使用，不再绘制旧格子底色/边框。data/boards/记录各背景的原图尺寸与格线坐标，图像、鼠标和占格共用映射，支持不同尺寸与边距。见[阵盘配置说明](docs/board-layout-authoring.md)。物品说明只保留自定义详情框，默认外层半透明底板已移除。

## 架构

JSON → ContentRegistry → SharedStorage / InventoryState / PartyMemberState / CompanionState → BattleSimulation / GameState → UI。

纯模拟以微秒事件堆处理攻击、插入冷却和持续回复。装备调整用版本号拒绝旧激活事件；每瓶以稳定ID与剩余次数保留状态。UI只读状态并发命令，速度不修改Engine.time_scale。GameState.teams每方只能有一个主角，companions每方最多两名。旧FormationRules脚本仅保留为历史辅助文件，不再被战斗代码调用。TeamPanel负责单阵盘和配角布局。

分类/品质/uses_per_unit及效果来自JSON；普通物品共用脚本。category预留weapon、armor、pill、item、talisman。现有JSON的cooldown字段对应轮转CD，不改名。

图片接入（2026-09-29已实现）：已有物品保留原图；新105件空图片可查看／上阵／使用，空引用跳过纹理加载与mipmap检查。非空图片仍验证资源有效、mipmap及线性过滤。


地图玩家最新参数：行走200、跑步360原图像素/秒，显示尺寸为最初的2倍。新版idle为4帧/3fps；run为7个源姿势，按4→5→6→7→6→5→4→3→2→1→2→3组成12步循环，16fps（每轮0.75秒）；walk为5个源姿势组成8步循环，8fps。walk/run均按独立区域切分不等距图片；鼠标平时为箭头，悬停节点为链接手形，仅拖图时为移动光标。支持各动作不同的素材分辨率，切换时保持脚底对齐。

### 世界地图散雾资源生成

按[分区维护](docs/map-editing-guide.md#世界地图散雾分区维护)调整世界地点后，用 Node.js 22 或更新版本运行 `node tools/build_world_map_fog.cjs --write`，用 `node tools/build_world_map_fog.cjs --check` 只读核对。脚本生成 `data/world/world_map_fog_atlas.json`、`scripts/map/world_map_fog_layout.gdshaderinc` 及 `assets/world_map_fog/` 下的 `areas.png`、`decor.png`。Godot 重新导入变更纹理后生效，游戏运行不依赖 Node.js。

### 开始菜单海岸远眺资源生成

换图时核对 [2787×1568 人物轮廓](tools/start_menu_coast/bake.gd)与 [1920×1080 环境范围](tools/start_menu_coast/fields.gd)。首景代号 `coast`，生成三张纹理和人物网格。

各景先导入原图，隔离 `APPDATA`、`LOCALAPPDATA` 后运行 Godot `--headless --path . --script res://tools/start_menu_<代号>/bake.gd`，首景去掉 `--headless`。产物在 `assets/start_menu_<代号>/`，共用 `assets/start_menu_coast/noise.png`。保留 `.import` 以保护透明区通道。

### 开始菜单灵树飞瀑资源生成

`tree` 核对[垂枝轮廓](tools/start_menu_tree/willows.gd)和[云水范围](tools/start_menu_tree/fields.gd)，生成 `willows.png` 和 `fields.png`。

### 开始菜单雪域城池资源生成

`snow` 核对[河道、瀑布、云雾和冰面范围](tools/start_menu_snow/fields.gd)，生成 `fields.png`。

### 开始菜单熔岩危境资源生成

`lava` 核对[云层范围和熔岩流向](tools/start_menu_lava/fields.gd)，生成 `fields.png`。

### 开始菜单云海遗迹资源生成

`ruins` 核对[云水范围](tools/start_menu_ruins/fields.gd)与[悬旗轮廓](tools/start_menu_ruins/bake.gd)，生成 `fields.png`、`flags.png` 和 `flags.res`。

### 开始菜单云海仙宫资源生成

`palace` 按 2787×1568 原画核对[云雾范围与瀑布两岸](tools/start_menu_palace/fields.gd)，[生成](tools/start_menu_palace/bake.gd) `fields.png` 和 `falls.res`。

### 开始菜单河川王畿资源生成

`valley` 核对[风场与麦田](tools/start_menu_valley/)和[双旗位置](scripts/entry/start_menu_valley.gdshader)，五张纹理中仅 `fields`、`harvest`、`behind` 启用 mipmap。

### 开始菜单天河商域资源生成

`market` 核对[灯火与云水](tools/start_menu_market/fields.gd)和[枝叶支点](tools/start_menu_market/branches.gd)，生成 `fields.png`、`flex.png` 和 `behind.png`。

### 开始菜单白沙村月夜资源生成

`moon` 核对[枝叶、海岸和灯位](tools/start_menu_moon/)及[烟口坐标](scripts/entry/start_menu_moon.gdshader)，生成四张纹理，仅 `fields` 和 `behind` 启用 mipmap。

### 开始菜单叠翠峰云雾资源生成

`peak` 核对[枝叶、云水和瀑布](tools/start_menu_peak/)，生成四张纹理及 `stream.res`。

## 验证

单项运行 `./tests/run_t01.ps1 -Script res://tests/map_travel_tests.gd`。无参跑历史 T01，`-Import` 单独导入，`-Render` 使用图形窗口。用环境变量选专项须同时指定 `-Script` 和 `-Special`。各入口默认清除子进程内的测试开关，隔离 `APPDATA`、`LOCALAPPDATA`，在 `artifacts/test-session-<标识>/` 保留日志和隔离目录。直接运行 Godot 仍须先隔离这两个变量。

`./tests/run.ps1` 检查地图移动与护甲，`-Full` 加跑历史专项和启动检查，`-Import` 在测试前导入，`-Render` 另跑画面检查。`./tests/run_regression.ps1` 核对[回归清单与分组选跑](tests/REGRESSION.md)，无参只检查登记。普通断言失败可继续汇总，混合引擎错误、超时或锁冲突即停。退役及合并入口见[归档索引](tests/legacy/README.md)。

动画对照取自 `tests/fixtures/player_metrics.json`。七峰、药草扩充、凡品追加、宗门对白润色、符箓这五项专项另需本机 `docs/sources/` 中对应的审定 JSON。缺件时按报错路径补齐原稿，不从待测配置反填。`python tools/check_docs_budget.py --links` 同时检查本页单项命令目标。

**存档维护与候选核验**　以下六个 Godot 脚本共用同一入口。先关闭游戏，在上述双目录隔离环境中指定已有副本的绝对路径。旧学习附档与备份请一同保留在副本旁。直接指定主档备份 `.bak` 时，学习附档仍按主档名查找。

- `migrate_t01_inventory.gd`、`migrate_cultivation_growth.gd` 使用与游戏读档相同的兼容规则，`prepare_prologue_start.gd` 另将任务与落点调至序章开场。
- `grant_test_combat_spells.gd`、`grant_test_cultivation_books.gd`、`prepare_test_enhancement_inventory.gd` 仅给测试角色补发。旧档缺标记时沿用专用测试凭证识别，正式创角或显式非测试身份均拒绝。

```powershell
# 在项目根目录执行，先预演。核对后另加 --export 才生成文件。
$tool = 'res://tools/migrate_t01_inventory.gd'
$source = 'E:\临时测试\库存副本.json'
& 'E:\games\Godot_v4.7.2-stable_win64.exe' --headless --path . --script $tool -- "--source=$source" | Out-Host
```

`--dry-run` 与默认预演相同。显式 `--export` 仅在 `artifacts/save-maintenance/<本次目录>/` 发布 `candidate.json` 和 `report.json`，不安装候选，不轮换原档或更新槽位索引。报告记录源档、有效学习附档及候选哈希。`added_units` 是库存净增，旧版无持有账本时为 `null`。`granted_units` 仅统计工具直接补发的件数。六个脚本拒绝旧 `--apply`、`--loadout-save` 与 `--output` 参数。回归运行 `./tests/run_t01.ps1 -Script res://tests/save_maintenance_1002_tests.gd`。下方河湾重置工具仍使用独立流程。

**河湾测试档重置**　关闭游戏，仅对已有 `is_test_save: true` 的测试副本操作。准备命令在 `artifacts/qingshihewan-golden-reset/plan-*/` 生成原件副本、候选及计划。Godot 只对候选做读入核验。最后一步会在测试副本旁另存备份并替换指定副本，核验失败或原件有变时停止。回归用 `python -B tests/test_save_reset.py` 和 `python -B -O tests/test_save_reset.py`。

```powershell
$source = 'E:\临时测试\河湾测试副本.json'
$plan = python tools/reset_qingshihewan_test_save.py --source $source | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) { throw 'Prepare failed' }
$env:POI_RESET_PLAN = Split-Path -Leaf $plan.work
try {
    ./tests/run_t01.ps1 -Script res://tools/verify_qingshihewan_test_save.gd
} finally {
    Remove-Item Env:POI_RESET_PLAN
}
# 确认要应用到此测试副本后单独执行
python tools/reset_qingshihewan_test_save.py --source $source --apply --work $plan.work
```

运行 `./tests/run_t01.ps1 -Script res://tests/board_quality_limits_tests.gd` 核对品级上限、占格、特殊配置、换盘及旧档恢复。修改战内置换时使用 `tests/battle_board_change_tests.gd`。规则见[储物袋设计](docs/map-inventory-design.md#阵盘品级与越级占格2026-12-19)。

区域地图增删节点或改线时，在隔离环境中运行 `./tests/run_t01.ps1 -Script res://tests/regional_routes_tests.gd`，统一核对路网连通性、探索点集合及重要岔路。涉及任务封路、实际行走或读档恢复时，再选对应专项。

核对装备说明、功法卡面、装备扩充或强化配方全表时，在隔离环境中设置 `$env:POI_CATALOG_FULL = '1'`，再用 `run_t01.ps1 -Special -Script` 运行对应的 `functional_description_tests.gd`、`book_mastery_rules_tests.gd`、`equipment_expansion_tests.gd` 或 `enhancement_execution_tests.gd`。用完执行 `Remove-Item Env:POI_CATALOG_FULL`。默认按规则选取代表样本，详见[清理记录](artifacts/tests-cleanup-20261214/report.md)。

从 Git 克隆后，如需运行读取 `docs/sources/` 的专项测试、重新生成内容或校验文档体积，请先从已有工作目录或备份复制对应的本地资料。`docs/`、`art-source-backups/` 与参考工作簿由本地保管。

采集与宝箱专项运行前先隔离 `APPDATA` 和 `LOCALAPPDATA`。按改动选用 `./tests/run_t01.ps1 -Script res://tests/spirit_mining_yield_tests.gd`（灵石矿产量）、`gathering_dismissal_tests.gd`（采药和挖矿收下）或 `chest_currency_tests.gd`（宝箱收取和回执）。默认执行日常检查。仅当需要核对存档兼容、写入失败、刷新或全地图宝箱文案时，在当前 PowerShell 会话设置 `$env:POI_REWARD_TESTS = 'full'` 再加 `-Special` 运行对应脚本。扩展检查已包含日常检查，结束后用 `Remove-Item Env:POI_REWARD_TESTS` 恢复默认。

战斗／存档框架边界（2026-11-10）：`./tests/run_t01.ps1 -Script res://tests/framework_boundary_tests.gd`；书术资源门槛专项：`./tests/run_t01.ps1 -Script res://tests/combat_resource_boundary_tests.gd`。运行前将APPDATA及LOCALAPPDATA指向独立测试目录；测试主动制造写入失败并核对恢复，不能使用真实玩家存档目录。修复范围、六组687项通过及历史综合套件35项文案断言限制见[实施与验证](docs/archive/reports/framework-repair-2026-11-10.md#实施与验证结果)。

菜单叠层及存档三按钮：`./tests/run_t01.ps1 -Script res://tests/menu_overlay_tests.gd`；设置`MENU_OVERLAY_RENDER=1`并加`-Render -Special`可检查2K／1080p实际蒙版像素、输出三页面截图。只写隔离目录，包含取消返回／手动保存、空01到可读01及开始菜单布局边界；最新结果见PROJECT_PROGRESS。

系统设置直接专项：

```powershell
./tests/run_t01.ps1 -Script res://tests/system_settings_tests.gd
./tests/run_t01.ps1 -Script res://tests/settings_runtime_tests.gd
./tests/run_t01.ps1 -Script res://tests/settings_gameplay_tests.gd
./tests/run_t01.ps1 -Script res://tests/settings_battle_input_tests.gd
```

五页2K／1080p渲染：设置`$env:SYSTEM_SETTINGS_RENDER='1'`后运行`system_settings_tests.gd -Render -Special`，结束移除该环境变量；截图在本次日志目录的 `test-slots-*/` 中。实际窗口／无边框切换：设置`$env:SETTINGS_DISPLAY_TEST='1'`后运行`settings_runtime_tests.gd -Render -Special`，结束移除该环境变量。均使用隔离存档；最新开关微调的纯渲染另在`artifacts/system-settings/toggle-refinement/`。仅在日志确认内置证书已加载时，入口才单独标注匹配的 Windows 根证书库回退提示。其他引擎错误和脚本错误仍判失败。

用 `./tests/run_t01.ps1 -Script res://tests/battle_entry_values_tests.gd` 核对入战等待和数值显示。独立场景检查灵盾与护甲的装备来源、零值、小数、行位及战前记录禁用。另验阵盘初始化、地图转场后等待点击「战斗开始」、暂停文字、分隔轴及灵材说明。加 `-Render` 可查看 `artifacts/battle-entry-values.png` 和 `tmp/battle-status-polish.png`。测试使用隔离存档，不操作系统鼠标。

失败结算与统一物品显示：`./tests/run_t01.ps1 -Script res://tests/battle_outcome_art_tests.gd`，加`-Render`生成battle-shared-artwork.png及battle-artwork-comparison.png。检查真实撤退／敌人攻击致死、无奖励、返回节点仍有敌人与路标，以及地图／战斗共用图片表现、凡人怪物灵材默认下品灰底及显式例外；不操作鼠标。撤退现统一显示战斗失败，覆盖下方旧成功撤退独立结果说明。

暂停整理与计时微调。同一次暂停内移出再放回保留原冷却，正常道具不新增入阵CD；恢复战斗结束保留窗口，真正新加入仍走3秒。此条覆盖上文未注明该例外的操作说明。

2026-10-05最新微调：进出战斗及地图间切换均为1秒渐隐＋1秒渐显，音乐同步，首次进地图的音乐仍3秒渐入。青石镇N25—N24间新增N31；灵盾／护甲条要求阵盘有相关道具；单人状态组对齐阵盘，敌方头像姓名牌下移，两阵盘在2K下各离屏幕中心696px，阵盘计时字体增大1号。出口交互检查使用map_exit_dialog_tests；战斗状态条检查见上方入战测试。以下旧时长／左半屏居中说明以本条覆盖。

赤鬃獠猪五器官及掉落现已接入，替换旧爪子／六空槽展示；特点同一行。厚鬃皮供护甲容量与恢复，獠牙／蹄分别穿刺／钝击，赤鬃单次强化，兽心低体力启动回复。2026-10-08最新：前四件独立25%，兽心恢复首胜必掉、之后独立10%；掉落只作兽材，旧兽心与凭证兼容保留。详细规则与数据入口见[五件器官接入](docs/chisong-liaozhu-items-2026-10-05.md)，覆盖前文早期遭遇描述中的未接入状态。检查：`./tests/run_t01.ps1 -Script res://tests/cslz_items_tests.gd`，加`-Render`查看阵盘与遭遇框静态渲染。

武器空转与战斗布局：`./tests/run_t01.ps1 -Script res://tests/battle_cycle_layout_tests.gd`；加`-Render`作静态渲染确认，无鼠标操作。检查独立居中的计时数字、固定资源栏、缩小三分之一的CD圆圈、赤鬃獠猪独立阵盘和更新体力图标。

本次战斗衔接与共享置换：`./tests/run_t01.ps1 -Script res://tests/battle_map_ui_tests.gd`；加`-Render`核对画面与3秒转场。原生虚拟拖拽只在headless验证，隐藏Windows渲染不操作系统鼠标。

角色本境累计修为投影：`./tests/run_t01.ps1 -Script res://tests/cultivation_realm_progress_tests.gd`，检查非等距层级门槛、升层连续、十层满格及凡人无刻度；布局和显示口径见[角色面板](docs/character-panel-design.md)。

本次T01直接相关检查（Godot默认路径同本机）：

炼丹逻辑分别运行 `./tests/run_t01.ps1 -Script res://tests/alchemy_core_502_tests.gd` 与 `./tests/run_t01.ps1 -Script res://tests/alchemy_production_tests.gd`。静态查看丹方列表和消耗时，用同一入口指定 `res://tools/preview_alchemy_picker_layout.gd` 或 `res://tools/preview_alchemy_recipe_costs.gd` 并加 `-Render`。这些检查未覆盖已退役的 `alchemy_page_tests.gd` 的整页交互。详见[规则与接口](docs/map-interaction-design.md#炼丹房独立炼丹页面2026-12-01)。

```powershell
./tests/run_t01.ps1 -Import
./tests/run_t01.ps1
./tests/run_t01.ps1 -Script res://tests/t01_entry_tests.gd
./tests/run_t01.ps1 -Script res://tests/t01_entry_tests.gd -Render
./tests/run_t01.ps1 -Script res://tests/armor_equipment_limits.gd
./tests/run_t01.ps1 -Script res://tests/quest_sign_motion_tests.gd
```

第二批直接相关检查：

```powershell
./tests/run_t01.ps1 -Script res://tests/cultivation_combat_tests.gd
./tests/run_t01.ps1 -Script res://tests/cultivation_revision_entry_tests.gd
./tests/run_t01.ps1 -Script res://tests/cultivation_revision_entry_tests.gd -Render
./tests/run_t01.ps1 -Script res://tests/cultivation_entry_tests.gd
./tests/run_t01.ps1 -Script res://tests/cultivation_entry_tests.gd -Render
```

2026-11-27书术套件维护：`cultivation_combat_tests.gd`现为2698项、0失败；原51项旧预期／测试条件已按现行规则修正，见[修复对照](docs/archive/reports/cultivation-suite-repair-20261127.md)。执行前将APPDATA／LOCALAPPDATA指向artifacts下的隔离目录，不使用真实存档。

早期两批结果：书术行为2410项、新入口199项（headless与OpenGL）、原集成972项／入口22项及相关回归通过，详见两批验证记录。计数包含逐项配置断言，不代表穷尽七系组合或平衡通过。未运行下方整套历史runner；旧地图测试仍有10件／全有图假设需迁移。现行复核流程见[功能说明生成与核对](#功能说明生成与核对)。

地图玩家配置见 `data/maps/player.json`，规则与设计见[地图玩家移动与帧动画](docs/map-player-design.md)。新增36项纯移动、52项无窗口玩家UI及55项渲染玩家UI检查，验证最短路、2/3节点动作阈值、下个节点改道、点击/拖动隔离及三种动画真实换帧。

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run.ps1
powershell -ExecutionPolicy Bypass -File .\tests\run.ps1 -Render
# 引擎不在默认路径时添加 -GodotPath 'D:\Godot\Godot.exe'
```

2026-09-09：1066项逻辑、222项无窗口UI、316项真实渲染检查通过，导入/启动和撤退实际退出检查通过。强制短时启动退出仍有已知的两个MP3播放对象残留warning；正常退出干净。最新界面调整详见 [项目进度](PROJECT_PROGRESS.md)，机制验证见 [V0.10验证](docs/archive/reports/v0.10-validation.md)。原生虚拟鼠标在headless测试，渲染隐藏窗口不移动系统鼠标；音频自动测试静音运行，未人工试听。截图和日志在忽略的artifacts/。

2026-09-15：1066项逻辑、258项无窗口战斗UI、359项真实渲染战斗UI、334项无窗口地图、343项真实渲染地图检查通过；地图与战斗分别启动、撤退退出及真实地图编辑器启动检查通过。地图背景采用VRAM Uncompressed导入以避开编辑器WebP缓存解码报错，源图不变，并验证texture.get_image()。地图检查覆盖连接完整性、端点跟随、四种窗口比例，以及原生输入的拖动释放、缩放锚点/方向/上下限、边界限制和失焦取消。

大地图已有节点移动、动画、库存／探索／位置本地保存，以及已接入的遇敌、战后返回、宝箱和采集流程；尚非完整玩家存档或战斗中途续战系统。2026-10-09起重启恢复最后地图与已到达节点，事件及玩家资源仍按各自现行规则初始化。进一步范围和交接信息见PROJECT_PROGRESS.md。

仓库：[SimonZhangM/path-of-immortals](https://github.com/SimonZhangM/path-of-immortals)。

战斗状态图标（2026-11-10）：正式战斗默认关闭全部图标测试预览，双方仅展示当前实际存在的Buff／Debuff及层数，状态清空后对应图标消失，无状态时整组隐藏；每行8个，按状态实际出现顺序排列。MainUI.preview_all_status_icons只供显式开启的素材预览使用。顺序为灵盾→护甲→气血→体力→灵力→状态图标；不更改状态结算。青木铃冷却同步改为4模拟秒。

战斗状态悬浮说明（2026-10-06）：所有21种图标可悬停查看基础效果、实际层数、施加角色和容量来源；测试预览图标无状态时明确注明未生效。直接检查：./tests/run_t01.ps1 -Script res://tests/battle_status_tooltip_tests.gd；加-Render确认说明框画面。

护具冷却及上阵护甲检查（2026-11-30最新）：先隔离APPDATA／LOCALAPPDATA，再分别运行 `./tests/run_t01.ps1 -Script res://tests/armor_rebalance_tests.gd`（凡品／良品各强化阶段、事件间隔、藏锋普通命中、抱关盾及轻甲取整）、`./tests/run_t01.ps1 -Script res://tests/lower_grade_armor_tests.gd`（下品8件×3阶段、实物去重／联动）、`./tests/run_t01.ps1 -Script res://tests/enemy_heavy_armor_tests.gd`（正式敌人及实际启动）、`./tests/run_t01.ps1 -Script res://tests/lower_grade_armor_entry_tests.gd`（真实GameManager重甲／轻甲装卸）。本轮共2355项通过；后续只按改动范围选直接相关专项。规则见[双方现行表](docs/armor-effects-current-20261130.md)与核心01顶部。

地图／战斗资源衔接直接检查：./tests/run_t01.ps1 -Script res://tests/map_battle_resource_tests.gd；覆盖双向资源、各种战果、真实致命攻击后的战败画面与地图1点气血、跨地图、小数及地图栏读数，不操作鼠标、不使用正式存档。



土地庙互济（2026-11-26）：[当前规则](docs/tudimiao-mutual-aid-design.md#正式接入2026-11-26当前规则)。N27停稳点击打开，第一条默认、三项每月各一次。专项：`./tests/run_t01.ps1 -Script res://tests/tudimiao_mutual_aid_tests.gd -Render`；仅排版预览：`./tests/run_t01.ps1 -Script res://tests/tudimiao_mutual_aid_tests.gd -Render -LayoutOnly`。均先隔离APPDATA／LOCALAPPDATA，不读取真实档。

敬香祈愿UI（2026-11-26）：[四愿预览与布局](docs/tudimiao-ui-integration.md#敬香祈愿页接入2026-11-26)，[八张正式图标及误名修复](docs/tudimiao-ui-integration.md#四愿八图标正式接入2026-11-26)已接。纯视觉预览：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tools/preview_tudimiao_prayer_icons.gd -Render`；完整交互专项仍为`res://tests/tudimiao_prayer_ui_tests.gd`，纯视觉任务不跑鼠标套件。均先隔离APPDATA／LOCALAPPDATA；实际祝福／扣香未接。
