# 苍澜界

发行准备见[打包与 Steam 上架安排](docs/steam-release-plan.md)。

地图上按 Esc 或点齿轮，选择「操作说明」即可查阅九页图解。点击左侧目录或按左右方向键切页，按 Esc 或点右上角 × 返回系统菜单。[操作说明与默认页](docs/game-entry-points.md#九页操作说明)

地图自由探索时，按 **F2** 将当前进度存入 01 快速档，按 **F3** 直接读取 01。可在「系统设置 → 操作」改键。游玩时长只累计游戏窗口在前台的时间。[存读档与计时规则](docs/game-entry-points.md#地图快捷存读档与游玩时长)

**物品与阵盘图片命名（2026-12-02）：**[现行规范与改名表](docs/item-asset-naming-20261202.md)。六类物品统一类别／品级／拼音，阵盘按character／enemy；文件与配置、生成工具同步，重启读取新路径。

**序章报酬／巡护与宝箱灵石（2026-12-02）：**[采用规则](docs/prologue-economy-plan-20261202.md)。商路50、药铺短委托取消；主线一后街口N37可接每月三处巡护12。宝箱按内部品级附灵石，收取后small同时列物品与灵石，仅确认。停止旧运行后重启生效，已领取不追补。开发检查先隔离APPDATA／LOCALAPPDATA，再执行 `tests/run_t01.ps1 -Script res://tests/prologue_economy_tests.gd -Render` 与 `tests/run_t01.ps1 -Script res://tests/chest_currency_tests.gd -Render`；本次58＋128项、两runner通过。

**韩铁山／钱万顺头像已更新（2026-12-02）：**两张近景WebP已刷新导入，剧情及商铺聊天沿原路径显示新图。[采用记录与新旧对照](output/imagegen/人物与剧情图片/人物头像/韩铁山钱万顺近景重绘_20261202_v01/README.md#用户webp正式采用2026-12-02)。40项静态显示检查通过、1080p／2K已核对，重启生效，无需重开存档。

**男女主背景图已接（2026-12-02）：**人物面板按性别显示凡人／炼气背景，首次突破也使用对应角色图；男主三图已统一为`ui-mianban-character-male1-…`。[六图文件名及复现命令](docs/player-background-art-integration-20261202.md)。重启生效，无需重开角色。先隔离APPDATA／LOCALAPPDATA，再运行`tests/run_t01.ps1 -Script res://tests/player_background_art_preview.gd -Render`；本轮85项0失败，双分辨率已核对，真实档未改。

**符箓强化与暗器接入（2026-12-02）：**[28符两次强化、9新暗器和14件原价](docs/consumable-integration-20261202.md)已接，重启生效；9张正式暗器图片已绑定，制作另行处理，未改真实档。先隔离`APPDATA`／`LOCALAPPDATA`至`artifacts/consumables-20261202`，再运行`tests/run_t01.ps1 -Script res://tests/consumable_integration_20261202_tests.gd`；两处宗门UI专项为`tests/talisman_enhancement_ui_tests.gd`加`-Render`，数量标签静态预览为`tools/preview_talisman_enhancement.gd`加`-Render`。新增392项、交互62项及静态6项0失败；UI退出释放告警仍使runner非零。

**全部既有对白润色已接（2026-12-02）：**[青岚宗22组](docs/qinglanzong-dialogue-integration-20261202.md)与[其余34组、男女语气及旁白](docs/remaining-dialogue-integration-20261202.md)均已接。重启生效，无需重开角色，真实档未改。先按实施记录将`APPDATA`／`LOCALAPPDATA`隔离到项目`artifacts`，再运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/remaining_dialogue_polish_tests.gd`；本轮585项0失败。青岚宗上一轮1673项为独立历史验证。

**正式炼丹已接（2026-12-01）：**青石镇炼丹房购买丹方后放在储物袋，进入炼丹→选择丹方→设定炉数→炼制；22方材料、成功率、基准产量、炉资、耗时及资格见[正式总表](docs/alchemy-integration-20261201.md)。新增3丹药／2药材、分类和一句话说明均已接；5张用户提供的627²透明WebP已正式绑定，三张对应丹方同步取图，无损mipmap导入和静态渲染通过。未赠物或改真实档，重启读取新内容。

炼丹专项先将`APPDATA`和`LOCALAPPDATA`分别隔离到项目内`artifacts/alchemy-integration-20261201/appdata`、`localappdata`，再运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/alchemy_production_tests.gd`；战斗用`alchemy_pill_tests.gd`，实际流程／储物袋用`alchemy_live_tests.gd`／`alchemy_bag_preview.gd`并加`-Render`。本轮145／24／118／27共314项断言0失败，后两项仍有既有UI退出资源告警导致runner非零，详见总表验证边界。

**男女主对白与女主语气（2026-12-01）：**重启后按角色存档性别选择“小子／这丫头”“师弟／师妹”及女主7组9处专用台词，男性保留原句；当前／历史及任务读档续播一致，[实施范围](docs/player-gender-dialogue-integration-20261201.md)。隔离APPDATA／LOCALAPPDATA至artifacts后运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/female_player_tone_tests.gd`，最新395项通过，真实档未改、无需重开档。

**女性走路当前35FPS（2026-12-01）：**凡人／炼气同步，46帧一轮约1.314秒；男性走路45、男女跑步35、站立30FPS。[当前动画规则](docs/map-player-design.md#女性走路调整为35fps2026-12-01最新)。实际循环及画面已核验，重启生效；下方女性走45FPS为历史记录。

**青岚宗分阶段开放（2026-12-01）：**考核通过后仅木傀至执事堂通路；登记完成增加住所及路线；安顿结束进入七峰探索时开放其余。[阶段、旧档与独立药园规则](docs/qinglan-registration-integration.md#主线分阶段开放节点与路线2026-12-01)。重启按现有进度生效；专项先隔离APPDATA／LOCALAPPDATA至artifacts目录，再运行 `tests/run_t01.ps1 -Script res://tests/qinglan_stage_access_tests.gd -Render`。本次360项通过、三阶段截图已核对，真实档未改。

**炼气期站立（2026-12-01最新）：**男90帧／3秒、女67帧／约2.233秒，均30FPS，重启后按境界自动选择；凡人及走跑保持。[原始帧、透明GIF与精灵图](output/animations/player-level2-idle-adoption-20261201/README.md)。257张原始PNG全部保留，尾部100张黑帧不参与播放。验证先隔离APPDATA／LOCALAPPDATA至artifacts/player-level2-idle-20261201，再运行 `tests/run_t01.ps1 -Script res://tests/player_level2_idle_tests.gd -Render`；248项与双分辨率通过。下方level1记录仍适用于凡人阶段。

**最新人物动画（2026-12-01）：**新男女站立视频已接，男75帧／2.5秒、女105帧／3.5秒，均30FPS；走45、跑35FPS保持。六套采用player-{male/female}-level1-{动作}-{帧数}，后续境界按配置选图并回退已有素材。[PNG帧、GIF、精灵图与规则](output/animations/player-level1-adoption-20261201/README.md)。重启生效；验证先隔离APPDATA／LOCALAPPDATA至artifacts/player-level1-20261201，再运行 tests/run_t01.ps1 -Script res://tests/player_level_animation_tests.gd -Render，487项及双分辨率通过。下方旧站立帧数和专项入口为历史。

**宗门商铺强化（2026-11-30）：**青石镇／青岚宗新增第四页“强化”，共用铁匠铺布局、选材及成功特效，只接法器／符箓；现50法器两阶段可执行，符箓按确认仅可选择、未定配方禁用。新底图、左图与二级内框已接。[现行规则](docs/equipment-star-enhancement-design.md#宗门商铺强化服务2026-11-30已接入)。隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/sect_enhancement_tests.gd -Render`；宗门587项0失败，渲染退出有资源释放告警；铁匠范围专项`tests/blacksmith_enhancement_scope_tests.gd`42项且runner通过。真实档未改，停止旧游戏重启生效。

**男女地图动画更新（2026-11-30）：**男性新站立／走路／跑步已接，女性站立改30FPS、5秒；六动作统一为原男性站立大小，白沙村此前放大10%保持。[规则与源帧](docs/map-player-design.md#男性新三动作与统一站立基准2026-11-30)。男女绿底站立MP4已放Downloads。先隔离APPDATA／LOCALAPPDATA至artifacts/male-map-animation-20261130，再运行 powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/male_map_animation_tests.gd -Render；350项及双分辨率对照通过。未改真实档，停止旧游戏后重启。

**女性地图动效与白沙村大小（2026-11-30）：**重启后，女性存档自动采用新站立／走路／跑步精灵图；按男性对应动作可见高度校准，白沙村男女三动作均在此前大小上放大10%。[规则与源图](docs/map-player-design.md#女性三动作与男女大小统一2026-11-30)。隔离APPDATA／LOCALAPPDATA至artifacts/female-map-animation-20261130目录后，运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/female_map_animation_tests.gd -Render`；324项与1080p／2K画面通过，真实存档未改。

**藤皮周期回甲（2026-11-30最新）：**用户已确认每4秒提供2护甲，上限9、开场0，首次等4秒；1×2、零消耗，仍为轻甲。159项专项通过，重启生效。覆盖下方“藤皮仅容量无恢复”的旧说明。

**敌方开场护甲修正（2026-11-30）：**停止游戏重启，新战斗中藤灵为0/9，轻甲／灵甲不再由旧初始化补满；重甲按部件提前提供一次，保留周期回甲。敌方148项、玩家重甲427项通过，真实存档未改。藤皮当前只提供容量，没有恢复效果。

**战斗护甲／灵盾飘字（2026-11-30）：**双方受击新增白色扣甲、灰蓝扣灵盾，与原气血红字分行显示，数值沿实际结算。[展示规则](docs/battle-hit-feedback.md)。先隔离APPDATA／LOCALAPPDATA，专项运行`tests/run_t01.ps1 -Script res://tests/battle_defense_hit_feedback_tests.gd -Render`；重启游戏生效。

**中型弹窗右键与商品快捷购买（2026-11-30）：**中型弹窗仅框外右键关闭；购买页右键物品先核对灵石，再tiny确认购买1件。[交互规则](docs/map-interaction-design.md#中型弹窗右键边界与交易快捷购买2026-11-30最新)。重启生效；先隔离APPDATA／LOCALAPPDATA，再运行`tests/run_t01.ps1 -Script res://tests/shop_quick_purchase_tests.gd -Render`，本次67项通过。

**采药／挖矿工具动效（2026-11-30）：**重启游戏后，两类采集在屏幕中央播放新的药铲／矿镐透明动画，替换原人物精灵动效。各档等待、耗时和收获保持；[现行规则](docs/map-interaction-design.md#采药与挖矿工具动效接入2026-11-30)。隔离APPDATA／LOCALAPPDATA后运行 `tests/run_t01.ps1 -Script res://tests/mining_animation_tests.gd` 和 `res://tests/herbalism_animation_tests.gd`；加 `-Render` 仅作静态画面检查。下方旧版节点人物动作说明已由此覆盖。


**母亲赠袋与初始容量（2026-11-30）：**初始40种，主线四母亲教会储物袋用法后升至100，tiny提示确认后继续告别；旧已告别档重启读取同步升级。[规则](docs/map-inventory-design.md#初始行囊40与母亲赠袋1002026-11-30最新)。隔离APPDATA／LOCALAPPDATA后顺序运行`tests/run_t01.ps1 -Script res://tests/mother_storage_bag_tests.gd -Render`、`storage_defaults_sidebar_tests.gd`及`qinglan_mother_gift_tests.gd`（后两者同样用-Script完整res路径），本次129项通过。可选MOTHER_BAG_SAVE05_COPY仅指向项目内副本，不读写真实档。

**区域转场耗时（2026-11-30）：**成功跨区域转场经过1个游戏日，往返各计；取消／失败不计，读档不重复计时。[规则](docs/map-interaction-design.md#区域地图转场经过一天2026-11-30)。隔离APPDATA／LOCALAPPDATA后运行 `tests/run_t01.ps1 -Script res://tests/map_transfer_day_tests.gd -Render`，本次68项通过；真实转场等待渲染帧，需保留-Render。

**凡品调价与工具买卖检查（2026-11-30）：**先隔离APPDATA／LOCALAPPDATA，再执行 `./tests/run_t01.ps1 -Script res://tests/price_rebalance_20261130_tests.gd`，验证实际目录、163种原价／报价、工具买卖存档及关键保护；不读写真实存档。[当前规则](docs/map-interaction-design.md#凡品装备丹药工具及兽材价格调整2026-11-30)。

**突破保存优化（2026-11-29）：**突破按战斗式关键节点保存，取消普通0.5模拟秒批次的磁盘写入；暂停／关闭／阵盘调整／正常退出及结果按边界保存，保存失败可重试。[规则与恢复范围](docs/breakthrough-panel-design.md#突破按关键节点保存2026-11-29最新)。重启游戏生效；先隔离APPDATA／LOCALAPPDATA，再顺序运行 `tests/run_t01.ps1 -Script res://tests/breakthrough_save_boundaries_tests.gd` 与 `tests/run_t01.ps1 -Script res://tests/breakthrough_half_second_tests.gd`，本次66＋35项通过。

**敌方重甲增强（2026-11-29）：**岩腹螯牙7点穿刺，岩腹甲片每4秒提供3护甲、上限5，开场3/5；5种敌方重甲回甲部件已同步开场提供。重启生效，`tests/enemy_heavy_armor_tests.gd`58项通过。敌方已发布功能说明可用`python tools/build_functional_descriptions.py --enemy-only`更新，配合`--check`核对；保持其他装备文案。

**采药／采矿30游戏日恢复（2026-11-29）：**草药、矿材及灵石矿成功领取后等待30游戏日，期限写入存档，到期恢复路牌和入口；待领数量保持。旧已采节点从新版首次加载时的游戏日开始计时。[通用规则](docs/map-interaction-design.md#采药与采矿30游戏日恢复2026-11-29)。先隔离APPDATA／LOCALAPPDATA，再执行 `tests/run_t01.ps1 -Script res://tests/gathering_respawn_tests.gd`，100项专项及实际地图启动通过。

**多件身甲与主角甲型（2026-11-29）：**同名／异名身甲可同时上阵，主角按所有防具的品级等五项加权合计依次判型，完全并列按逐行扫描。[最终公式](docs/01_核心定案_七系功法与战斗规则.md#主角多件身甲与主甲型加权比较2026-11-29最新确认)。停止游戏后重新运行生效；专项先隔离APPDATA／LOCALAPPDATA，再分别执行 `tests/run_t01.ps1 -Script res://tests/armor_type_selection_tests.gd` 和 `tests/run_t01.ps1 -Script res://tests/armor_equipment_limits.gd`。

**区域转场优化（2026-11-29）：**确定后立即离场，后台读取地图，黑场分阶段初始化并提示“加载中…”，失败恢复原地图；保持采集状态和原动画时长。停止后重新运行生效。[流程与验证](docs/game-entry-points.md#区域转场分阶段加载2026-11-29)。专项先隔离APPDATA／LOCALAPPDATA，再执行 `tests/run_t01.ps1 -Script res://tests/map_transfer_loading_tests.gd -Render`；62项通过。

**清禾／云舒人物任务（2026-11-29）：**重启后，主线四医馆交谈后可接《半日清闲》，主线二收尾后在青石镇N01可接《古树寄愿》；两者均列「人物任务」。13张图、暂缓、迟接、代班与连续换图已接。[规则与验证](docs/character-outings-integration.md)。开发验证先隔离APPDATA／LOCALAPPDATA，再运行 `tests/run_t01.ps1 -Script res://tests/character_outings_tests.gd -Render`，不使用真实存档。

**青石镇报酬与街区更新（2026-11-29）：**医馆备药交止血草3株得6灵石；商路20、仙名2（点心仍扣1）；河湾除患恢复，商路完成后从新街口N37接取，奖励10。酒馆移位，新增街口／鸡笼共2点，[街区布局](docs/map-route-design.md#青石镇客栈街口与鸡笼支路2026-11-29)。重启生效；隔离APPDATA／LOCALAPPDATA后可运行`tests/run_t01.ps1 -Script res://tests/qingshizhen_street_revision_tests.gd -Render`。

**存档位置截图（2026-11-29）：**重启后新生成的手动／快速／自动存档，右侧预览显示当时角色附近的地图截图，尽量居中；旧档暂用原地区插图。任务指引图位于角色下层，返回主菜单采用渐隐→黑场→渐显。[规则、截图旁文件及验证限制](docs/game-entry-points.md#存档位置截图与返回菜单黑场2026-11-29)。

**运行诊断日志（2026-11-28）：**重启后默认记录关键操作、错误、地图／界面现场、战斗种子和疑似主线程停更。卡住后保留用户目录`logs`：原生日志`godot.log`与`diagnostics`子目录一起查看。[位置、保留规则及排查方法](docs/runtime-diagnostics-options.md)。后台写盘，正常暂停仍保留心跳；未正常退出不等于已确认崩溃。详细诊断／转储尚未开启。

**读档统一加载画面（2026-11-28）：**开始菜单／游戏内存档页“读取”和“继续修行”已使用同一套加载背景、状态、真实进度条和随机小贴士。重启生效；[界面与验证](docs/loading-screen-preview.md#读档统一加载与固定点号2026-11-28最新)。隔离APPDATA／LOCALAPPDATA后可运行`tests/run_t01.ps1 -Script res://tests/illustrated_resume_tests.gd -Render`，本轮48项通过。

**九种药材物品图已接（2026-11-28）：**采用用户提供的627²透明WebP，重启游戏查看。仅更新物品图片与无损mipmap导入，采药地点弹窗保持；[采用记录](docs/sources/herb-art-adoption-20261128.json)。

**药材地图节点更新（2026-11-28）：**8种普通药材的实际采集地点已配置，[8处节点与弹窗交接表](docs/herb-node-popup-handoff-20261128.md)供另一线程处理场景插图／描述。隔离APPDATA／LOCALAPPDATA后执行`tests/run_t01.ps1 -Script res://tests/herb_node_placement_tests.gd`；246项通过，3张布局及4处局部已渲染核对。弹窗素材本轮未修改。

**九种药材已接入（2026-11-28）：**前8种可在青石镇药材铺购买；金髓果每轮战胜叠翠峰N30护果灵猿后，点击树下领取1枚，沿20天刷新。9张配图已交付Downloads根目录627²透明PNG，待用户WebP后绑定。[数据与边界](docs/herb-expansion-review-20261128.md)。专项先隔离APPDATA／LOCALAPPDATA，再运行`tests/run_t01.ps1 -Script res://tests/herb_expansion_tests.gd -Render`；本轮99项通过。

**Godot运行加载画面（2026-11-28）：**项目管理器点击“运行”或编辑器F5，使用UI-loadingbg-*共10张加载图，每次等概率随机选一张、当次固定，允许连续重复；山门远望最终可用版已接。显示真实进度、弧形光效、粒子和随机提示，完成后回到原存档地图。开始页UI-startbg-*已于2026-12-03扩充为10张，每次进入按顺序取下一张。重启生效。[随机规则与验证](docs/loading-screen-preview.md#山门远望定稿与随机加载2026-11-28最新) · [入口说明](docs/game-entry-points.md)。专项先隔离APPDATA／LOCALAPPDATA，再运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/loading_background_random_tests.gd -Render`。

**正式创角已接通（2026-11-30更新）：**从开始菜单“开启新程”或[踏入仙途入口](测试踏入仙途.cmd)完成四页，第4页点击“踏入仙途”会创建新角色，经真实加载进度自动进入青石镇家中，播放晨起对白并展开主线一。普通行囊、青石短剑、粗布甲各1件且已装备；选择女性后使用女性六境头像与站立／行走／跑步动效，均按存档性别选择。初始快照使用新的空手动槽；继续修行与Godot直接运行仍沿原续玩入口。原10秒动画预览仅在开发时显式设置`loading_preview_only=true`启用。[初始规则、存档边界与159项专项验证](docs/new-game-integration.md) · [加载图层与短提示](docs/loading-screen-preview.md)。

**女性六境头像验证（2026-11-30）：**[映射、边框与接入范围](docs/player-portrait-fit.md#女性六境头像正式接入2026-11-30最新)。先将APPDATA／LOCALAPPDATA设为全新的隔离目录，再调用Godot `--path E:/games/path-of-immortals --verbose --rendering-method gl_compatibility --windowed --resolution 1920x1080 --script res://tests/new_game_start_tests.gd -- --new-game-test-isolated`。使用隐藏Start-Process及60秒超时，保留stdout／stderr并用`tests/godot_log_status.ps1`判定；不得指向真实用户目录。本轮159项通过，重新启动游戏生效，原图和真实存档未改。

**测试档也可体验成就（2026-11-27最新）：**保留is_test_save标记，成就统计、领取与加成正常生效。当前炼气档重启后进入古树，可点击“引气入道”的可达成；未记录的过去次数不补造。“历程成就”替换传奇分类名称，进度与状态标签改为卡片右侧中部。最新模型89项＋UI52项通过，证据`artifacts/gushu-status-test-save-20261127/`；运行方法沿下方专项命令，先隔离用户目录。

**古树当前档交互（2026-11-27最新）：**每系列只显示当前档。点“可达成”领奖后保留“已达成”，再点后者才换下一档；累计数值保留，重开／读档保持切档状态。末档保留完成，进入炼气即可满足引气入道。古树左插图已接，顶部计数缩小避开分割线。隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/gushu_current_tier_tests.gd -Render`，本轮46项通过、双分辨率截图位于`artifacts/gushu-current-tier-20261127/`；重启验收。

**成就扩至16系列（2026-11-27最新）：**14项已开放、功行圆满／强敌克胜2项长期预览；完成率只统计36个发布档，未来26档不计。从容应试要求45模拟秒内通过木傀挑战，古树领取后武器暴击率＋0.5个百分点。完成4-9考核结果对白后，可回青岚宗N31点击“再次挑战”，无需重置主线。[本轮范围与304项验证](docs/achievement-expansion-20261127.md)。隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/achievement_expansion_tests.gd -Render`，覆盖重试、保存、领取与预览。

**古树成就卡与16系列图标（2026-11-27最新）：**左图标已按系列接入，各档复用；保留原框比例与三行结构。重启后到青石镇N11查看。纯视觉预览先隔离APPDATA／LOCALAPPDATA，再运行`tests/run_t01.ps1 -Script res://tools/preview_gushu_card_layout.gd -Render`；按当前单档规则输出五分类分页的1080p／2K预览至`artifacts/gushu-current-tier-20261127/layout/`，核对16种纹理，不执行点击／领取或读取真实存档。

**古树回顾限一次（2026-11-27修正）：**重启后，N11旧凳修好回顾读完一次就会保存已读，之后点击直接进入成就弹窗。旧档此前未记录是否读过，更新后最多再显示一次；正常支线流程保持。隔离用户目录后，直接相关检查为`tests/run_t01.ps1 -Script res://tests/old_bench_quest_tests.gd`，本轮66项通过。

**成就与古树弹窗（2026-11-27最新）：**重启后到青石镇N11古树，停稳点击打开；旧凳剧情仍优先。六分类可切换，左成就／右加成分别滚轮查看；达标后点击“可达成”才获得加成，成功后渐隐进度并渐显“已达成”，离开／Esc／右键关闭。当前36档发布、未来26档不入分母，旧已领取收益保留，右侧图标暂空、左侧大场景待补。[规则、布局与历史UI验证](docs/achievement-system-integration.md)。测试先将APPDATA／LOCALAPPDATA指向artifacts下隔离目录，再运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/gushu_achievement_ui_tests.gd -Render`；此专项含测试鼠标事件注入和双分辨率渲染。模型／实际结算检查将Script换为`res://tests/achievement_tests.gd`／`res://tests/achievement_integration_tests.gd`并去掉`-Render`，均不读取真实存档。

**序章对白修订（2026-11-27）：**18组审阅稿已接，重启游戏后继续原档即可；旧测灵中途存档自动续接新句位。[实施范围与验证](docs/prologue-dialogue-integration-20261127.md)。开发验证先隔离APPDATA／LOCALAPPDATA，再运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/prologue_dialogue_revision_tests.gd`；静态文案预览将脚本换为`res://tools/preview_prologue_dialogue_revision.gd`并加`-Render`。

**香已接入（2026-11-27）：**青石镇普通商铺“杂货”购买，每支买2／卖1灵石；储物袋归杂物，每单位1支，不可上阵。祈愿实际扣香与祝福结算仍待开发。图片／两店专项：`tests/item_art_shop_adoption_tests.gd -Render`（使用既有runner并隔离APPDATA／LOCALAPPDATA）。

**符箓29种（2026-11-27最新）：**重启后在青石镇或青岚宗宗门商铺“符箓”购买，4页共29种；炼气起用，战斗中双击己方阵盘上的即用／持续符箓，被动自动触发。即用共享2秒、持续默认1个、所有符无上阵CD。29张用户正式WebP及9持续符效图标已接（2026-11-27）；[29张配图已交付审阅](output/imagegen/物品汇总/符箓/制作稿/三类符箓_横卷与薄纸_20261126/README.md)，用户已授权采用。[正式规则与验证](docs/talisman-integration-20261126.md)。隔离APPDATA／LOCALAPPDATA后运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/talisman_v2_tests.gd`；商铺／战斗静态预览将Script改为`res://tests/talisman_visual_tests.gd`／`res://tests/talisman_battle_visual_tests.gd`并加`-Render`，均只写测试存档。

**成长纪事UI与年龄（2026-11-26）：**重启后到青石镇N27土地庙，选择“成长纪事”；按现有剧情事实显示八条中已完成的经历，每屏五条，滚轮翻阅、点击查看。阶段条紧跟完成时年龄，之后不会随当前年龄改变；旧档缺日期显示“年龄未记”。32张配图已接：每条左栏图、右栏大图及两项收获图按ID对应；左图72²、右图180²，收获图文分别居中、中间圆点固定；见[UI记录](docs/tudimiao-ui-integration.md#成长纪事ui接入2026-11-26最新)。不新增奖励。隔离APPDATA／LOCALAPPDATA后，年龄专项运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/growth_chronicle_completion_tests.gd`；纯视觉预览将Script改为 `res://tools/preview_tudimiao_chronicle_art.gd` 并加 `-Render`，不跑鼠标套件。

**启动优化（2026-11-25）：**Godot直接运行与“继续修行”已统一分阶段加载；首屏不再预建储物袋／功法／事件弹窗，不全量加载物品贴图。停止当前游戏后重新运行生效。[测量口径、限制与检查命令](docs/game-entry-points.md#统一启动优化2026-11-25已接入)。美术更新后隔离APPDATA／LOCALAPPDATA，执行`tests/run_t01.ps1 -Script res://tools/validate_inventory_art.gd`检查实际图片和mipmap；不把全量图片检查放回每次启动。

**关键物品与信件（2026-11-25）：**关键物品不占储物袋容量，不可存仓／出售，默认不可上阵；温玉佩和导引石为可上阵特例。温玉佩归还后恢复普通法器，可由宗门商铺交易；导引石进入炼气后解除关键标记。右键“叶松年的信”阅读两页正文，Esc关闭。规则及定向检查见[储物袋设计](docs/map-inventory-design.md)，123项隔离验证通过，真实档未改。

**角色面板（2026-11-25）：**地图点击左下角色图标或按C打开，C或Esc关闭；可与储物袋等全屏面板快捷切换，顶部信息栏保持。当前为测试底图首版，[位置参考及后续计划](docs/character-panel-design.md)。定向验证先隔离APPDATA／LOCALAPPDATA，再运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/character_panel_tests.gd -Render`。

**任务堂方知礼对话（2026-11-24）：**重启游戏后点击青岚宗N18任务堂，初识后可选“委托咨询／宗门贡献／闲聊”，共十段，可回看并读档续聊，无日期等待。原版方知礼头像及独立记录已接，现用界面保持；委托领取和贡献兑换后续开发。[正文与验证](docs/fangzhili-mission-dialogue-design.md#运行接入2026-11-24)。专项 `tests/fangzhili_mission_dialogue_tests.gd -Render`，先隔离APPDATA／LOCALAPPDATA，161项通过。


**头像与框更新（2026-11-24）：**重启游戏加载用户新版头像、六境头像框和4-10a；方知礼现名沈知州，头像资源为`ui-portrait-shenzhizhou.webp`，旧人物ID兼容存档。两类对话按完整图片中心对齐，方形头像裁为圆形并由框覆盖。[规则](docs/player-portrait-fit.md)与[最终采用记录](output/imagegen/人物与剧情图片/人物头像/用户采用_20261124/README.md)。本轮隔离六境静态预览及对话渲染通过，未操作真实存档。


**书信及结束弹窗（2026-11-24）：**重启后两封信使用UI-tanchuang-letter-bg，楷体标题、华为正文，收信按钮为旧尺寸80%；序章完成提示使用七峰同款small，按钮“结束”。[small排版规范](docs/small-interaction-layout.md)与[书信设置](docs/qinglan-registration-integration.md#书信与结束提示外观2026-11-24)已归档。纯视觉专项`tests/small_interaction_preview.gd -Render`需隔离用户目录／存档，53项通过。

**药园与各峰首访（2026-11-24最新）：**重启后，N26热心师兄仅带去百草园N27并送回一次，返回道谢后通路R28消失且不能再走，百草园节点保留。七峰第一次抵达自动打开二级场景，以后路过不弹，站在节点可手动点击查看。之前已记录的场景访问继续计入七峰目标；旧已往返档补百草峰记录，旧档在远岸可先安全返回。[规则与定向验证](docs/qinglan-assessment-integration.md#药园仅一次往返与主峰首访弹出2026-11-24最新)。药园43＋七峰119项通过，真实档未改。

**4-10后探索七峰／4-11已开放（2026-11-23最新）：**重启后完成安顿，分别进入云岚、长青、碧澜、流云、百草、云篆、灵栖七峰的二级场景各一次；任务显示X/7，地图标未游览的主峰。齐全后提示返回N33“我的住所”，实际到达即触发“灯下两封信”，无需先点休息，剧情间不自动行走。探索与书信逐页进度可读档续接。[流程与存档边界](docs/qinglan-registration-integration.md)。定向`./tests/run_t01.ps1 -Script res://tests/qinglan_exploration_tests.gd -Render`须隔离APPDATA／LOCALAPPDATA与存档，117项通过。真实档未改，可继续用手动08验收。

**货栈可交谈（2026-11-23最新）：**重启或重新进入青岚宗，点击N17货栈，可与梁守诚初识并阅读“货栈事务／山下来客／闲聊”九段内容，包括天河商域采购与丹符外销。聊天逐句保存、可回看，无日期等待；原插图／logo保持。[文稿与运行规则](docs/liangshoucheng-dialogue-design.md#运行接入2026-11-23)。专项`tests/liangshoucheng_dialogue_tests.gd -Render`先隔离APPDATA／LOCALAPPDATA，144项通过。

**青岚宗住所服务（2026-11-23）：**N33“我的住所”已采用青石镇同款圆形路牌和弹窗，点击可休息1天恢复100%，或进入独立住所仓库。重新进入地图／重启加载。[详情与截图](docs/qinglanzong-map-integration.md#我的住所沿用青石镇路牌与弹窗2026-11-23最新)。专项`tests/qinglanzong_home_service_tests.gd -Render`先隔离APPDATA／LOCALAPPDATA；28项功能断言通过，但退出资源释放告警导致runner非零。覆盖下方“尚无住所弹窗”状态。

**青岚宗住所节点（2026-11-23）：**重新进入地图或重启后，从N03弟子居所沿新增支路前往N33“我的住所”，支持往返及位置存读档。[位置与画面](docs/qinglanzong-map-integration.md#主角住所新增节点与支路2026-11-23最新)。专项`tests/run_t01.ps1 -Script res://tests/qinglanzong_residence_node_tests.gd -Render`须隔离APPDATA／LOCALAPPDATA，21项通过；尚未新增住所弹窗或服务。

**外门总院可交谈（2026-11-23）：**重启游戏后到青岚宗N02外门总院找程素宁，可阅读初识及“青岚宗概况／宗里各峰／闲聊”。闲聊前三段读完后，下次到访触发“来看看你”，无日期等待；进度自动保存。[文稿与运行规则](docs/chengsuning-dialogue-design.md#运行接入2026-11-23)。定向检查tests/chengsuning_dialogue_tests.gd -Render共178项通过，运行需隔离用户目录及存档。

**外门总院界面（2026-11-23）：**重启后点击青岚宗N02，打开程素宁人物插图、新院门logo和三堂同款纯对话界面；底部三个话题暂灰显，尚未接入对白。[配置、画面与后续接法](docs/qinglanzong-waimen-chat-interface.md)。专项`tests/waimen_chat_interface_tests.gd -Render`需先隔离APPDATA／LOCALAPPDATA，29项通过；话题名更新后7项静态渲染通过。

**头像命名规则（2026-12-02）**。NPC 使用 `ui-portrait-npc-{姓名拼音}`，敌人使用 `ui-portrait-enemy-{名称拼音}`。游戏图片、导入文件、引用及生成工具已同步，重启后读取新路径。[制作规范](docs/portrait-art-style-guide.md#npc与敌方头像命名2026-12-02)

**三堂配图更新（2026-11-23）：**重启后执事／戒律／外事堂使用新无人室内图、独立logo、三堂通用底图及内框，对话头像为方知礼／裴照衡／温见溪。仅聊天，执事堂登记仍优先。[实际画面与配置](docs/qinglanzong-three-halls-chat.md)。本次仅美术定向验证38项通过，不重复鼠标／完整聊天套件。

**青岚宗三堂聊天（2026-11-23）：**重启后到N07执事堂、N19戒律堂、N20外事堂点击交谈，分别为方知礼、裴照衡、温见溪；每人三个短话题，执事堂4-10登记优先。[人设、对白与交付](docs/qinglanzong-three-halls-chat.md)。定向检查`./tests/run_t01.ps1 -Script res://tests/qinglan_hall_chats_tests.gd -Render`为77项通过，须隔离用户目录与存档。

**主线4-10已开放（2026-11-23）：**重启后，木傀考核通过并读完评语，去执事堂N07找方知礼登记，登记后停留原地，由玩家自行前往红框“我的住所”N33安顿（经过N03不触发）。4-9／4-10a／4-10b三张剧情图已接。他会叮嘱每日修炼、打牢根基及遇疑请教。[流程与边界](docs/qinglan-registration-integration.md)。旧4-9通过档可续接；身份牌暂为剧情持有记录。登记专项：`./tests/run_t01.ps1 -Script res://tests/qinglan_registration_tests.gd -Render`，隔离APPDATA／LOCALAPPDATA与存档，此前111项通过（含三图及旧安顿档续读）；安顿后七峰与4-11以上方最新说明为准。

**唐映禾交谈已开放（2026-11-23）：**重启游戏，青岚宗宗门商铺N05可进入交谈／购买／出售。三组初始话题各两段，画册话题读完后每90游戏日开放两段闲聊；须满足对应已聊前置，未读不积攒。[文稿与规则](docs/tangyinghe-dialogue-design.md#运行接入2026-11-23)。定向验证`tests/tangyinghe_dialogue_tests.gd -Render`共186项通过，运行时隔离用户目录与存档。

**青岚宗休息／商铺（2026-11-23）：**重启后N32按用户确认恢复100%、耗时1天、可选进食；完成后解除当次考核休息目标。新通用底图、三张休息配图、商铺唐映禾插图均已接，中图含黄色纹理；左图最右10%渐隐。N05暂沿用青石镇货品规则、库存独立。[当前规则、画面和内框坐标](docs/qinglanzong-rest-shop-services.md)。本次美术定向检查为`qinglanzong_service_art_tests.gd -Render`，运行前隔离APPDATA／LOCALAPPDATA；27项断言无失败，但退出资源释放报错导致脚本失败，详见文档。完整服务检查仍为`qinglanzong_services_tests.gd`，纯视觉调整不重复鼠标套件。

**休息节点／新头像（2026-11-23追加）：**蓝圈N32、木傀通路R34已接；超时目标转N32，完成一次休息后回N31。正式休息服务由另一线程配置，见[交接](docs/qinglan-trial-rest-handoff.md)。热心师兄新头像已用于药园三段对白，重启加载。

**考核与药园最新（2026-11-23）：**木傀500生命、60秒内击破，45秒内获执事赞赏；超时提示休息和调整阵盘，可重试。首次到流云峰旁N26触发热心师兄带路至百草峰N27，首次返回再次道谢。住处后的“自行逛逛”仅补文稿，完整4-10尚未接入。[规则／验证入口](docs/qinglan-assessment-integration.md#限时考核与药园插段2026-11-23最新)。覆盖下方旧1000生命说明。

**木傀考核已开放（2026-11-22）：**重启后完成4-8测灵与4-9说明，点击青岚宗N31试炼木傀→“开始考核”→战斗准备。1000生命，不攻击；退出可重试，击破后记录通过。当前接到4-9结束。[流程／截图](docs/qinglan-assessment-integration.md#木傀真实考核2026-11-22最新)。专项：隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/shilianmukui_tests.gd -Render`。

**青岚宗测灵与考核准备（2026-11-22）：**重启游戏加载两新增节点；4-7途中重逢→左侧测灵石4-8→右侧木傀4-9准备说明。[运行范围、图片及验证](docs/qinglan-assessment-integration.md)。专项 `tests/qinglan_assessment_tests.gd`、`tests/qinglan_reunion_tests.gd`，运行前隔离APPDATA／LOCALAPPDATA。

**路牌名称提示（2026-11-22）：**重新进入地图或重启游戏后，鼠标在任一区域地图路牌上停留1.5秒可查看地点名称，移出或操作地图时隐藏。[当前交互规则](docs/map-interaction-design.md#所有区域地图路牌的名称悬浮提示2026-11-22)。定向检查先隔离APPDATA／LOCALAPPDATA，再运行`tests/run_t01.ps1 -Script res://tests/map_sign_tooltip_tests.gd -Render`；包含必要鼠标检查，勿作为纯美术任务的默认回归。

**七峰初访见闻已接入（2026-11-22）：**重新进入青岚宗或重启游戏，七个峰口共36处二级点均显示确认后的初访见闻。长青峰恢复台暂只查看见闻，原100%恢复配置已留档；关闭二级弹窗继续留在峰口。[当前正文与接入规则](docs/qinglanzong-first-visit-copy-review.md)。隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/changqingfeng_view_tests.gd -Render`，覆盖长青峰6处变更交互及七峰文案适配；第一章开启后按后续反馈调整。

青岚宗标签最新（2026-11-21）：重启后显示16张新图标，七峰36块标签均齐备；地点名称垂直居中，人物名称在logo圆圈下沿与竖牌底边之间居中。点击说明框使用UI-jiaohu-size-small，UI-start-button1按钮仅显示“返回”。[规则、统计与画面](docs/qinglanzong-peak-icons-plan.md)。

六峰场景检查（2026-11-21）：重新运行游戏，到对应峰节点可打开场景，每峰5处标牌可查看介绍；长青峰保留6处。[点位与截图](docs/qinglanzong-peak-views.md)、[七峰标签牌统计及16种已接图标](docs/qinglanzong-peak-icons-plan.md)。定向验证先隔离APPDATA／LOCALAPPDATA，分别设置`$env:PEAK_VIEWS_GROUP='1'`或`'2'`，运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/sect_peak_views_tests.gd -Render`；两组各3峰，避免单次渲染超时。

长青峰场景检查（2026-11-20）：`powershell -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/changqingfeng_view_tests.gd -Render`，运行前隔离APPDATA／LOCALAPPDATA；范围与画面见[长青峰地点场景](docs/changqingfeng-location-view.md)。

**青岚宗标注路线与途中重逢（2026-11-22更新）：**重新进入地图或重启后使用27点29线，新增[灵栖峰↔临瀑桥头双向路线](docs/qinglanzong-map-integration.md#灵栖峰至临瀑桥头新增路线2026-11-22)。左下出口保持对接青岚山道；18宗门商铺仅普通地点，6号暂不定。完成山门通报后，从入口走向14弟子居所，会在用户蓝点途中触发4-7沈砚舟对白，支持读档续播与结束继续前行。[编号地点与原途中剧情验证](docs/qinglanzong-map-integration.md#用户标注路线与4-7途中重逢2026-11-20最新)。新增路线定向检查：隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/qinglanzong_lingqi_link_tests.gd -Render`。

**主线4-5沿途对白已接（2026-11-20）：**重启游戏读取当前存档，完成主线四镇村辞别／问路后，在叠翠峰N03、青岚山道N02／N20到达播放，每处两句，已完成不重播。已通报旧档不补播；N22照常接4-6。[节点与验证](docs/序章任务/05_实施衔接与待办.md#主线4-5山路渐高三处对白2026-11-20)。

地图四季图片集中查看：[地图四季版汇总](output/imagegen/地图四季版汇总/index.html)，含8张地图四季整图、高清分块与历史版本。每完成一地四季整图或高清分块即更新汇总；项目目录为最新，下载目录同名文件夹为此前副本，未自动同步。

**青岚宗地图与配图已接（2026-11-19）：**重启后从青岚山道N22山门进入，宗内16点主路可行走。预览、完整吊牌、金色名称已采用用户WebP；世界点按红点(2737,1510)，右栏文案同步，存档使用专用预览。建筑服务／NPC另行安排。[接入与验证](docs/qinglanzong-map-integration.md)。

**青禾原弹窗已补齐（2026-11-19）：**重启后3套宝箱、止血草、粗铁矿使用专属图片；三处宝箱按主角境界给品级：凡人下品、炼气及以上凡品，高阶暂用现有凡品奖池。未领旧选项会校正，已领记录和40日冷却保持。[说明及135项验证](docs/qingheyuan-map-integration.md)。

**青禾原路线更新（2026-11-25）：**重启后显示30点／30段路线，晒场新增4点和一条东西通路；3处宝箱、1处止血草、1处粗铁矿可用；左侧／右上未来出口暂不转场。镇村双向连接保持，无遭遇战。[节点、插图待办与163项检查](docs/qingheyuan-map-integration.md)。本条覆盖此前10点基础主路。

**青禾原已开放（2026-11-19）：**重启后从青石镇原白沙村出口进入青禾原，再沿主路前往白沙村；原主线通行条件保留。地图、预览、吊牌、黄色名称图和世界地图右栏已接入，世界位置按红圈。当前10普通点／9条主路，无新增事件。[说明与69项隔离验证](docs/qingheyuan-map-integration.md)。

**三支线奖励（2026-11-19）：**重启后包袱结尾获灵石×2（旧完成可回码头补领）；借名谢礼＋1；点心有钱扣1、没钱由云舒请客（2026-11-25），付款无“稍后再来”；潮痕增加码头快捷移动资格，乘船弹窗／实际转场后补。[说明及35项检查](docs/mountain-side-quests-integration.md#三任务奖励补齐2026-11-19最新)。

**山道关键物品图（2026-11-19）：**[四图已接入](output/imagegen/物品汇总/关键物品/现用图/山道三支线_20261119/README.md)，重启后包袱行囊图及主线信牌／潮痕图记／留痕册任务插图按进度显示；无重复奖励。

**三支线正式接入（2026-11-19）：**用户提供22张可用WebP后，支线六至八的对白、图片、任务页、跨图目标与存档已接；谢礼＋1、桂花酥实际−1。首卷完成开启长期《山海留痕》，85项功能及85项实机渲染检查通过。[入口、结算与验证](docs/mountain-side-quests-integration.md)。覆盖下方本批仍待审／未接入的历史状态。

**青岚山道海岸路线更新（2026-11-19）：**重新运行游戏加载：码头N25移到下海石阶上端，新增N25→N32潮岸石隙旁、N30→N33海岸石矿旁两条分支，现33点33线；既有矿点／宝箱保留。[节点及44项隔离验证](docs/qinglanshandao-map-integration.md#海岸剧情观察点与码头移位2026-11-19最新)。[三支线11张剧情图](output/imagegen/人物与剧情图片/剧情图片/三支线_20261119/preview.html)已绘待审，剧情运行未接。

**人物头像绘制标准（2026-11-24）：**后续出人物头像先读[当前基线与执行规范](docs/portrait-art-style-guide.md)，采用沈砚舟、佟婉棠、苏清禾本轮固定版本及最新模板，统一画风、光影与头肩取景，保留各自五官和自然姿态；旧版提示词用于历史追溯。原稿保留、40%下载副本与持续HTML对照沿既定流程。

**位置文字简化（2026-11-18）：**9件27版本改为“上方相邻／相邻／阵盘边缘”等表达，游戏说明与审阅同步，实际范围不变；重启加载。下品／凡品新增内容仅形成[审查建议](docs/low-grade-item-audit-20261118.md)，尚未接入。

**护甲联动更新（2026-11-18）：**三件须同系列、同品级，跨品级不生效，强化次数可不同；游戏与[审阅页](output/review/equipment-descriptions-20261118/index.html)已同步，重启加载。隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/armor_link_quality_tests.gd`可核对135项判定、启动及实际奖励检查。

**消耗分档已接入（2026-11-18最新）：**146件装备三阶段费用已逐项核对，66件有变化；游戏说明、强化预览与实际扣费同步。护甲[审阅页](output/review/equipment-descriptions-20261118/index.html)新增逐件系列联动物品及效果；[完整费用](docs/equipment-resource-costs-confirmed.md)。重启游戏加载，真实存档未改。本条覆盖下方费用保持的历史记录。

费用维护以`data/equipment/resource_costs.json`为覆盖源；运行`python tools/build_resource_costs.py`应用至目录及配方，再运行`python tools/build_enhancement_recipes.py`。扩充／原凡品配方生成器也会应用该覆盖源。随后按下节重建功能说明并导出审阅。定向支付检查为`tests/equipment_resource_cost_tests.gd`，运行前隔离APPDATA／LOCALAPPDATA；强化执行用`tests/enhancement_execution_tests.gd`。

**功能说明已同步（2026-11-18）：**213种物品／505版本已接入游戏共用说明，旧通用爪子移出正式内容；冷却末行、每次触发消耗等与审阅一致。重启游戏查看，现有费用和真实存档保持。27项启动、2187项说明／1080p静态检查通过。

## 功能说明生成与核对

修改法术基础灵耗或气血增伤文案后，运行 `python tools/check_technique_progress_copy.py`。它按正式目录核对两份《七系功法简明介绍》、法术详情和进度树已有的施法费用，并比对气血增伤分支的中栏标签、详情要点与实物提示。木系两棵进度树采用短标签，施法费用展示在右栏。

功法和法术的注册参数可用 `python tools/build_cultivation_library.py --check` 逐项核对。该命令比较生成结果与正式目录中的费用、冷却、分支等字段，保留当前文件。

已发布的七系功法强化详情由[357 项强化文案](output/imagegen/七系功法_357项强化文案.md)、[56 项法术文案](output/imagegen/七系功法_56项法术文案.md)及功法注册数据生成。变更其中的数值时，先核对[核心定案 01](docs/01_核心定案_七系功法与战斗规则.md)和实际结算，再改对应源条目。运行 `python tools/sync_technique_enhancement_details.py --check` 比对完整详情。若确认源稿已更新而运行 JSON 仍旧，去掉 `--check` 重新生成，审阅差异后再用同一命令核验。这个检查比对文案和生成结果；有战斗逻辑变更时还要运行该机制的专项。

2026-11-25强化冷却：153件统一强化1相对基础减0.5秒、强化2累计减1秒，规则源为`data/equipment/enhancement_rules.json`，由`tools/build_enhancement_recipes.py`合并历史批次后覆盖。只更新既有装备说明时用`python tools/build_functional_descriptions.py --equipment-only`（可加`--check`），保留本次范围外敌方说明；导出运行快照后以`python tools/build_equipment_description_review.py --published-only`重建已有审阅范围。近期新增试炼木傀8组件尚未纳入原220种说明／材质审阅，本次不扩展其内容。

2026-11-18最新：七件新增物品的确认WebP已由用户放入assets并正式采用，[接入记录](output/imagegen/物品汇总/低品级增补_20261118/游戏接入_20261118/README.md)。已给最新主角随身储物袋各5件，共35件；备份与235项安装后检查完成，启动“继续修行”加载。后续助手出图只复制和调比例，WebP转换与放入assets由用户操作，详见[交付分工](docs/item-art-style-guide.md)。覆盖下文首稿修订／六图待审状态。

物品绘图最新规则（2026-11-18）：用户已认可原模板重绘青藤甲，后续必须复用[固定提示词](docs/sources/item-art-approved-template.txt)，执行要求见[画风规范](docs/item-art-style-guide.md)。[其余六件续绘](output/imagegen/物品汇总/低品级增补_20261118/原模板统一续绘_20261118/preview.html)已交付50%下载副本，待审阅，游戏素材未替换；覆盖下文首稿仍在修订的美术状态。

2026-11-18新增7件、4套凡品联动与旧物品审查修订已确认并接入，当前153件我方器物／220个总ID／526版本。[完整方案](docs/low-grade-additions-confirmation-20261118.md)。配图首稿已导出50%下载副本，用户指出画风不符，正在按各类别现用图修订，美术尚未定稿。新增内容源为`docs/sources/low-grade-additions-20261118.json`，编译器为`tools/build_low_grade_additions.py`；两次强化纳入共用编译器。旧物品审查覆盖由`tools/equipment_review_revisions.py`维护，避免重建回退聚灵珠品级／强化费及满值停用。专项检查`tests/low_grade_additions_tests.gd`；强化设置`ADDITIONS_ONLY=1`后运行`tests/enhancement_execution_tests.gd`。全部检查须隔离APPDATA与LOCALAPPDATA。

物品数值或强化配方修改后，运行 `python tools/build_functional_descriptions.py` 生成共用文案；`--check`只读检查发布数据是否过期。生成数据为`data/equipment/functional_descriptions.json`，表达规则共用`tools/build_equipment_description_review.py`，不要另改一套文案。

需要更新审阅页时，先隔离APPDATA／LOCALAPPDATA，再运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tools/export_equipment_description_review.gd`，随后运行 `python tools/build_equipment_description_review.py`；生成器会逐版本校验实际游戏输出与定稿一致。直接相关检查为`tests/functional_description_tests.gd`，加`-Render`只做静态画面；旧原型／通用爪子清理用`tests/retired_equipment_tests.gd`。全部验证均使用隔离环境，不操作真实存档。

**世界地图资料与青岚山道吊牌（2026-11-17）：**叠翠峰／青岚山道名称大字、短句和地点描述已补齐；山道专用预览同步世界地图与存档，完整吊牌已启用。重启加载，[四图采用记录](output/imagegen/区域场景/世界地图地点资料/山地两区_20261117/游戏接入_20261117/README.md)。

**青岚山道功能配图（2026-11-17）：**三处宝箱、休息、采药、采矿共12张已确认WebP已接，重新运行加载；资源与1080p静态弹窗62项检查通过。[采用记录](output/imagegen/弹窗插图/青岚山道/README.md)。

**青岚山道已开放（2026-11-17）** 重启后从叠翠峰东侧N32进入，西侧入口可返回。31节点，9遭遇、3凡品宝箱、1休息、苦艾叶及坚石采集已接；世界地图沿原坐标、到访才显示。9处遭遇插图已绑定用户确认WebP（717×1075），隔离静态渲染37项0失败；其他功能图／吊牌按各自记录继续。[节点及验证](docs/qinglanshandao-map-integration.md)。隔离APPDATA／LOCALAPPDATA运行 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/qinglanshandao_tests.gd -Render`，本轮87项及1080p画面通过。

**快捷阵型操作（2026-11-16）** 侧栏横条单选后，调用只预览已存布局、还原显示实际阵盘，删除移除记录，配置读取名称／类型并沿原ID保存；新建／配置采用新底图及对应楷体标题。检查前隔离APPDATA／LOCALAPPDATA，运行`tests/run_t01.ps1 -Script res://tests/formation_sidebar_actions_tests.gd -Render`，46项及双分辨率画面通过。[规则与边界](docs/map-inventory-design.md#快捷阵型选择只读调用及配置2026-11-16最新)。

**51张装备新图已接入（2026-11-16）** 用户WebP已绑定武器、防具、法器及其强化阶段，无损mipmap导入和416项静态检查通过，三类商铺画面已核对。重新运行游戏加载。[现用图与采用清单](output/imagegen/物品汇总/装备扩充_20261116/README.md)。

**51件装备接入（2026-11-16）：**新增数值、条件／事件、修炼辅助、两次强化与三铺月库存已接；50件可进入货架，落烬盏待符箓内容。旧当月货架下月换新池。配图在制作稿审阅后再接，未改真实存档。[实施与验证边界](docs/equipment-expansion-integration.md)。隔离APPDATA／LOCALAPPDATA后用`tests/run_t01.ps1 -Script res://tests/equipment_expansion_tests.gd`；强化定向设置`EXPANSION_ONLY=1`跑`tests/enhancement_execution_tests.gd`，静态画面用`tests/equipment_expansion_visual_tests.gd -Render`。

**采集弹窗与随身工具（2026-11-15最新）** 采药／挖矿已换用户新底图，右上第四行“实用工具”显示识别到的工具名称或“无工具”，预估同步工具倍率。已给当前炼气主角配青柄药铲／乌铁矿镐各1把，当前会话及快速档均已更新并备份，启动后继续修行可用。[规则和验证](docs/map-interaction-design.md#采集弹窗工具行与主角配发2026-11-15)。

**采集弹窗与随身工具（2026-11-15最新）** 采药／挖矿已换用户新底图，右上第四行“实用工具”显示识别到的工具名称或“无工具”，预估同步工具倍率。已给当前炼气主角配青柄药铲／乌铁矿镐各1把，当前会话及快速档均已更新并备份，启动后继续修行可用。[规则和验证](docs/map-interaction-design.md#采集弹窗工具行与主角配发2026-11-15)。

**四工具正式图片已接入（2026-11-15最新）** 重启后青石商铺杂货与储物袋显示青柄药铲、护根灵铲、乌铁矿镐、裂岩灵镐各自的独立图。采用用户627方形透明WebP、无损mipmap，8项隔离静态渲染及画面核对通过。[现用图与来源记录](output/imagegen/物品汇总/关键物品/现用图/采集工具_20261115/README.md)。覆盖下方图片待接入状态。

**四工具图片下载完成（2026-11-15最新）** 四图已认可，Downloads中的item-qita-gj-qingbingyaochan／hugenlingchan／wutiekuanggao／lieyanlinggao.png均为627×627透明PNG，两矿镐使用直杆修订。1254原稿与提示词保存在[制作目录](output/imagegen/物品汇总/关键物品/制作稿/采集工具_20261115/README.md)。未接游戏，后续按用户指令；结丹购买门槛已接。

**结丹工具购买限制与图片待审（2026-11-15）** 护根灵铲／裂岩灵镐须达到结丹才在杂货显示并允许购买，重启加载。四张独立图片及两镐直杆修订仅存[制作稿](output/imagegen/物品汇总/关键物品/制作稿/采集工具_20261115/README.md)，等用户认可后另行指令，运行仍用工具包占位图。隔离环境设置`TOOL_SHOP_GATE_ONLY=1`运行下述gathering_tools_tests可复核46项购买门槛检查。

**采集工具与关键分类（2026-11-15）** 重启后青石商铺→购买→杂货可购买青柄药铲／乌铁矿镐（炼气起用，各60灵石）及护根灵铲／裂岩灵镐（结丹起用，各600灵石）。原产量分别×2／×6，自动选用随身最高可用档，关键物品免袋容量；原物品“任务”分类显示改为“关键”。独立图暂用工具包占位。[完整规则](docs/map-interaction-design.md#两档采集工具2026-11-15)。隔离APPDATA／LOCALAPPDATA后运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/gathering_tools_tests.gd`，加`-Render`只出静态画面，证据artifacts/gathering-tools-20261115。未改真实玩家档。

**强化预览与结果（2026-12-01更新）** 铁匠及宗门选定主装备即显示属性变化，无需先选辅材。成功时仍播放1.55秒效果，揭示真实成品并清空三个输入槽，结果保留；再次强化须重新选择。定向验证先隔离APPDATA／LOCALAPPDATA，再运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/enhancement_effect_tests.gd`；设置`ENHANCEMENT_RESULT_ONLY=1`及`ENHANCEMENT_TEST_SERVICE=blacksmith`或`sect`，加`-Render`检查两铺预览与清槽及1080p／2K。138项0失败，退出资源释放告警仍导致runner非零。[现行规则](docs/equipment-star-enhancement-design.md#主装备即时预览与成功清槽2026-12-01最新)。

**储物袋鼠标手势（2026-11-15）** 物品悬浮及单击释放用交互箭头，按住左键即显示握手，拖拽全程保持握手。重新运行游戏生效。隔离APPDATA／LOCALAPPDATA并设置`$env:CURSOR_INVENTORY_ONLY='1'`，运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/cursor_integration_tests.gd`可复核本次44项定向检查。[完整规则](docs/five-state-cursor-integration.md#储物袋悬浮按住与全程拖拽2026-11-15)。

**测试库存与材料补货（2026-11-15）** 当前测试会话与快速档已补足装备5件、材料10份，缺少的基础料已补齐。该档保存超容量可跑步开关，仅测试身份生效。各铺每种材料每月50份，购买扣减、每月1日补满。定向检查使用隔离APPDATA／LOCALAPPDATA运行`tests/run_t01.ps1 -Script res://tests/test_inventory_material_stock_tests.gd`，静态画面另设`MATERIAL_STOCK_VISUAL_ONLY=1`并加`-Render`。测试档修改前已有独立备份。

**强化功能已开放（2026-11-14）：**重启后进入青石镇韩铁山→强化，把主装放回袋内后选择；自动／手动选辅材，点击材料区域替换一种耗材，点“开始强化”。22件下品支持两阶段，凡品只预览已定材料／费用／CD，主属性未定而暂不可执行。旧档物品默认未强化，同名不同阶段独立显示与保存。专项：`tests/enhancement_execution_tests.gd`；真实UI流程：`tests/enhancement_flow_tests.gd -Render`（均通过`tests/run_t01.ps1 -Script res://tests/…`运行，并隔离APPDATA／LOCALAPPDATA）。[当前实现与边界](docs/equipment-star-enhancement-design.md)。

**熟皮已上架（2026-11-14）：**重启游戏后在青石商铺→购买→杂货可购买熟皮，买价3／卖价1灵石；用户透明WebP原样接入、无损mipmap。4种鞭及5件皮质防具的强化文档清单已关联，实际强化执行仍未开放。隔离环境设`ENHANCEMENT_MATERIALS_ITEM=shupi`后运行`tests/run_t01.ps1 -Script res://tests/enhancement_materials_tests.gd -Render`，18项及1080p画面通过。

**战斗基础数值减半（2026-11-14）：**已更新下品／凡品武器主伤害、防具护甲与回甲、法器恢复、怪物／灵物三维，以及双方道具／器官／法术的耗体耗灵；非整数四舍五入。重启加载，现有存档物品按目录新值读取，不直接改写真实档。[凡品／下品前后对照](docs/combat-values-halving.md) · [强化与材料最新草案](docs/enhancement-batch-preprocess.md)。凡品强化继续留空、强化执行未开放。隔离APPDATA／LOCALAPPDATA运行`tests/run_t01.ps1 -Script res://tests/combat_value_halving_tests.gd`，595项通过；灵物209项、强化静态51项通过。

**强化六材料已接入（2026-11-14）：**铁匠材料页新增精铁矿／硬木／坚石，普通商铺杂货页新增粗麻布，宗门材料页新增粗灵玉／灵玉。使用用户无版本后缀的透明WebP，无损mipmap；非开局赠物，材料不受装备月度单件限购。重启加载后可购买，实际强化执行仍未开放。[规则、价格与剩余工作](docs/equipment-star-enhancement-design.md#12-六种材料正式接入与强化剩余工作2026-11-14)。隔离存档运行tests/enhancement_materials_tests.gd，-Render可核对三家货架。

**铁匠铺购买页（2026-11-14）：**已改武器／防具／材料／器方，防具货架只卖重甲，矿石并入材料、暗器移除。武器／防具每月1日换货，每种当期限1件，售罄随存档保存；缺少品阶商品时留缺额。33项专项及1080p渲染通过。[规则与边界](docs/equipment-star-enhancement-design.md#10-铁匠铺购买分类与月度库存接入2026-11-14)。必要检查：隔离APPDATA／LOCALAPPDATA后运行`tests/run_t01.ps1 -Script res://tests/blacksmith_monthly_stock_tests.gd -Render`；其他商铺尚未同步月度货架。

**铁匠铺强化页（2026-11-14）：**用户tiejiangpu3已接入；刷新圈选物品、确定后放入、自动选辅材、动态属性表、需求X／持有数及足量绿／不足红、开始按钮悬浮均完成。已确认3件穿刺武器的两阶段伤害用于预览；材料与手工费等仍待确认，当前不会扣除或实际强化。[规则与限制](docs/equipment-star-enhancement-design.md#9-用户新底图强化页接入2026-11-14)。隔离APPDATA／LOCALAPPDATA后运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/enhancement_panel_tests.gd -Render`；设置`ENHANCEMENT_VISUAL_ONLY=1`只做静态核对。43项专项、最新15项静态及1080p／2K通过，重启查看。

**法器用途标签（2026-11-14）：**23件法器已新增攻击／恢复／防护／功能标签，储物袋卡片与共用说明同步，原恢复筛选及玩法保持。[接入规则](docs/map-inventory-design.md#法器四类用途标签2026-11-14)。隔离静态93项和1080p／2K渲染通过，未跑鼠标或战斗回归，重启查看。另见[两次强化与月度货架讨论稿](docs/equipment-star-enhancement-design.md)，已明确各类配额及比例、凡人补同阶、铁匠铺去暗器、宗门加入灵甲并取消阵盘售卖分类；强化／限量换货及上述商店配置尚未实施。

**战斗图标与头像状态（2026-11-13）：**14—24已接入用户WebP、无损mipmap。20免疫（当前为毒蚀免疫）、21麻痹、22冻结、23定身、24雷盾同步显示在双方头像状态区，按实际持续状态出现／消失，雷盾显示层数与盾量；17气血消耗仅储备。[现行规则](docs/battle-replay-design.md#新增五种头像状态图标2026-11-13)。隔离APPDATA／LOCALAPPDATA后运行`./tests/run_t01.ps1 -Script res://tests/battle_special_status_tests.gd -Render`，95项及1080p／2K通过，不操作鼠标。复盘静态103项、状态排序单独12项通过，旧综合排序脚本后半段遭遇弹窗接口过期限制见PROJECT_PROGRESS。重启游戏加载。

**突破入口（2026-11-13）：**新增突破图标位于储物袋之上；普通档仅满足资格时显示并允许T键打开，当前测试档可查看。新状态／创角输出默认非测试，创角最后一步正式建档仍待接入。[完整边界](docs/map-interaction-design.md#突破入口追加2026-11-13)。隔离APPDATA／LOCALAPPDATA后运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/breakthrough_shortcut_tests.gd`；设置`BREAKTHROUGH_SHORTCUT_VISUAL_ONLY=1`并加`-Render`仅做静态出图。35项专项、6项静态及双分辨率画面通过。

**地图左下四入口（2026-11-13）：**已接储物袋／功法／任务／地图圆形图标，可收起展开，悬停3秒显示金边简短说明；新物品／功法／任务／世界地点亮红点，打开对应界面清除。按开局储物袋、首个任务、首次离镇、首本功法分进度开放，旧档自动识别，重启查看。[规则与扩展配置](docs/map-interaction-design.md#地图左下入口栏2026-11-13)。隔离APPDATA／LOCALAPPDATA后运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/map_shortcuts_tests.gd`；测试脚本附加`-- --visual-only`只做状态／布局和渲染，不重跑鼠标链路。最新定向58项及原生1080p／2K画面通过。

**五态鼠标已接入（2026-11-13）：**区域地图空白及弹窗普通区域使用normal，路径节点、世界地点、选择及按钮使用interact。可平移地图空白处按住左键显示握手，松开恢复normal。系统设置→其他可切换系统指针或较大尺寸，点击应用生效，仅当前进程保存。重新运行游戏加载。状态及验证见[接入说明](docs/five-state-cursor-integration.md)。隔离APPDATA／LOCALAPPDATA后运行`./tests/run_t01.ps1 -Script res://tests/cursor_integration_tests.gd`，原生API及静态两档预览运行`cursor_visual_preview.gd -Render`。

**六区域吊牌v2已接入（2026-11-13）：**运行assets六图均完成RGB各加10，透明度保留，重新运行游戏查看。旧运行素材已清理，v2制作原稿保存在归档。[清单与亮度记录](output/imagegen/区域场景/区域地图吊牌/README.md)。本轮其余五图1080p静态渲染通过。复核使用隔离APPDATA／LOCALAPPDATA运行tests/qingshizhen_title_preview.gd加-Render。

**任务物品免储物袋容量（2026-11-12）** 数量显示、满袋领取、超额判定和仓库取回预览已同步。隔离APPDATA／LOCALAPPDATA，设置`$env:QUEST_CAPACITY_ONLY='1'`后运行`./tests/run_t01.ps1 -Script res://tests/storage_capacity_limits_tests.gd`可做直接检查。[现行规则](docs/map-inventory-design.md#任务物品免储物袋容量2026-11-12)。

**战斗随机种子（2026-11-12）：**正式战斗每次新开局生成新种子，失败或撤退后的再次挑战也重抽；暂停、倍速、调整阵盘不重置本场序列。重启游戏后新战斗生效。隔离APPDATA／LOCALAPPDATA后运行`./tests/run_t01.ps1 -Script res://tests/battle_seed_tests.gd`，保留指定种子的测试复现能力。[规则](docs/01_核心定案_七系功法与战斗规则.md#正式战斗每场新随机种子2026-11-12已确认并实现)。

**突破动态光效（2026-11-12）：**重启游戏进入突破面板，点击开始后播放完整光环／蓝带／瀑布／星芒／莲花效果；暂停、隐藏、退出确认或结束停止流动。突破0.5／1／2／4倍对应视觉0.75／1／1.5／2倍，蓝带基础速度为原预览一半。[规则与样张](docs/breakthrough-panel-design.md#动态光效原生接入2026-11-12)。必要专项：隔离APPDATA／LOCALAPPDATA后运行`./tests/run_t01.ps1 -Script res://tests/breakthrough_vfx_tests.gd`，加`-Render`核对GL兼容画面；默认D3D12可用Godot直接执行同一测试脚本，不指定rendering-method。测试仅操作隔离存档，不操作系统鼠标。

**战后阵盘复盘（2026-11-13）：**新开战斗结束后，在胜利获得框或失败／撤退结果框点「战斗复盘」，可查看双方物品的总览／伤害／恢复／防护／触发简条。悬停物品打开UI-battle-item-info方形卡，按2K原生610×610显示、与上下图片中线对齐；抬头在新容器内独立排版并去掉第三行描述，双标题加任务小菱形、金色左对齐，表格贴合内细线，图标大小与中心线统一；下方分类表可滚动、右侧主圆环以同阵营完整同类总量计算占比，双恢复物品增加第二资源圆环，上下卡等宽等高、中隔10px，底卡贴内线，去掉阵营底部文字。恢复图02／03／04不再兼作消耗，14—24共11张统计／效果图已接入（含未来气血消耗储备及雷盾）；额外状态缺图见素材清单。[卡片布局与数据边界](docs/battle-replay-tooltip-design.md)。五项筛选沿用独立底图与选中图，退出恢复原物品说明。盘面统一灰色蒙版（保留外框）、16号纯白加粗无描边数字及25.3px图标，全部数值无正负号，统计行距缩小3设计px，敌盘按中心放大5%；中央复盘标题图按原图57%显示，中心与两侧头像圆心共线。[整体实现与归因](docs/battle-replay-design.md)。隔离APPDATA／LOCALAPPDATA后运行`./tests/run_t01.ps1 -Script res://tests/battle_replay_tests.gd`或`battle_replay_ui_tests.gd`。纯视觉出图设`$env:REPLAY_VISUAL_ONLY='1'`及`$env:REPLAY_INFO_VISUAL='1'`后运行UI脚本加`-Render`，跳过鼠标检查，卡片双分辨率及六用途夹具截图输出至`artifacts/replay-dual-share-20261113/`。最新容器净上移8原生px，战斗Logo缩小10%、累计左移27设计px，抬头分割线位于图标框底与表格顶正中，最新双占比130项统计、103项静态及双分辨率渲染通过，未重跑鼠标交互；重启后新开战斗采集完整新增数据。未新增历史战绩或突破复盘。

**鹿眠处支线（2026-11-11）：**N18到达看鹿→N09到达调查与剧情二选一→独立藤灵战→清理入口并领取古树灵叶任务物品；隔日一次尾声，旁白用淡墨远山头像。2026-11-12任务双图和四张剧情图已接，均启用mipmap。[运行说明](docs/序章任务/05_实施衔接与待办.md#鹿眠处接入2026-11-11)。直接检查：`./tests/run_t01.ps1 -Script res://tests/deer_rest_quest_tests.gd`，加`-Render`核对画面；运行前隔离APPDATA／LOCALAPPDATA，不使用真实存档。

2026-11-11战斗记录更新：暂停时点击“战斗记录”，战后可在胜利复盘阶段或失败结果框打开。五列紧凑表格，内容左对齐、垂直居中；七类筛选及滚动查看，使用自身物品／法术图片，不显示消耗和底部统计。关闭／Esc／右键返回原状态。重启后新战斗生效。[规则与专项检查](docs/battle-record-design.md)。

**2026-11-10叠翠峰配图：**左上地图吊牌与存档专用风景预览已接入。关闭旧游戏并重启加载即可查看；[接入与验证](docs/diecuifeng-map-integration.md)。

2026-11-10叠翠峰背景乐采用 `bgm-diecuifeng-qinglanshandao.mp3`。所有背景音乐自然结束前1秒渐隐，按各自原有方式轮播或循环，重启游戏加载生效。[声音规则](docs/game-settings-proposal-2026-10-27.md#声音后台与显示)。

地图转场测试已于2026-11-10更新。`tests/run_t01.ps1 -Script res://tests/map_presentation_tests.gd` 使用独立存档、现行任务前置、极低非零音量和有时限的等待，覆盖往返、轮播与战斗返回。运行时隔离APPDATA／LOCALAPPDATA，结果存入 `artifacts/map-presentation-20261110/`，本轮60项通过。

2026-11-10主线四更新：清禾辞别对白已修订；青石镇前往叠翠峰须先推进到「沿山路抵达青岚宗」，完成与母亲商量、镇中辞别和驻点问路。重启游戏读取存档生效，已达阶段的旧档无须重播。门槛专项：`tests/run_t01.ps1 -Script res://tests/qinglan_departure_exit_tests.gd`（隔离APPDATA／LOCALAPPDATA）。[规则与验证](docs/diecuifeng-map-integration.md#接续与验证)。

**灵物战斗正式接入（2026-11-10）：**[实施与验证](docs/spirit-creatures-v2-integration.md)已完成。七套敌人、33种物品图及21种掉落材料接入；叠翠峰12处可迎战并按20日刷新。六组assets旧名及Downloads内12份PNG／WebP已同步改名。青岚山道三套数据备齐，节点待用户安排；覆盖下方历史“未接游戏／参数待定”状态。

[33种物品及阵盘预览](output/imagegen/战斗用图/制作批次/灵物物品与灵猿4x4修订_20261110/preview.html) · [12张定稿遭遇图](output/imagegen/战斗用图/遭遇战弹窗/叠翠峰/preview.html)。从青石镇北侧进入叠翠峰，重启加载后可执行遭遇战。直接检查：`tests/run_t01.ps1 -Script res://tests/spirit_creatures_tests.gd`及`tests/run_t01.ps1 -Script res://tests/spirit_encounter_tests.gd`，须隔离APPDATA／LOCALAPPDATA，需要渲染时加`-Render`。

2026-11-09凡人灵力及上限改为0，旧凡人存档加载时归零；导引石每3秒只耗3体力。重启游戏加载生效，首次突破后基础灵力100。[现行规则](docs/cultivation-runtime-2026-10-19.md#凡人零灵力与导引石费用已实施2026-11-09)，直接检查：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/mortal_spirit_tests.gd`。

区域地图统一画风依据见[分析与调整指南](output/imagegen/区域场景/区域地图/统一画风分析与调整依据.md)及[整图／局部对照册](output/imagegen/区域场景/区域地图/画风分析_20261108/对照册.html)：青石河湾为野外、青石镇为聚落主参考，按环境与村／镇／城市分别组织具体内容。

**2026-11-07最新：**支线二《商路惊魂》完成后，古树N11开放支线四，公告板N18开放委托一《河湾除患》，均为黄牌。公告板直接对白，接取后找古树下周秉和；交付山狼尖牙2份、赤鬃獠牙1份，获8灵石。旧条件撤销，重启按原存档生效。定向检查 `tests/run_t01.ps1 -Script res://tests/river_bounty_tests.gd`（隔离存档，必要时加-Render）。[现行规则](docs/序章任务/05_实施衔接与待办.md#支线四与委托一开放条件及公告板2026-11-07)。

**2026-11-07更新：**主线四前四段已接。主线三结束后，在母亲家红牌原地点击或离开后返回接取；随后到药铺、医馆及宗门铺辞别问路。重启游戏读取现有存档即可。信牌只记进度，后半任务未接。隔离定向检查：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/qinglan_departure_tests.gd`，加 `-Render` 核对画面。[实施范围](docs/序章任务/05_实施衔接与待办.md#青岚初阶前四段接入2026-11-07)。

区域场景素材从[分类入口](output/imagegen/区域场景/README.md)查阅。[区域地图专目录](output/imagegen/区域场景/区域地图/README.md)及[地图图片总览](output/imagegen/区域场景/区域地图/preview.html)收录全部5张现用底图与6批制作资料，按现用／制作稿分层。[左上角区域地图吊牌](output/imagegen/区域场景/区域地图吊牌/preview.html)及[逐地图清单](output/imagegen/区域场景/区域地图吊牌/README.md)包含6张现用完整牌身v2吊牌；原生制作稿、来源和规格同时保留。

2026-11-07《树下旧凳》完整接入。重启后，支线二完成后古树N11开放黄牌对白，随后去N23铁匠铺取件与工具包、回树下修凳、归还工具结算2灵石。旧到访门槛已撤销；未接任务按新条件开放，已接进度保留。四段剧情图及任务双图已接。必要专项：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/old_bench_quest_tests.gd -Render`，须隔离APPDATA／LOCALAPPDATA。[现行规则](docs/序章任务/05_实施衔接与待办.md#树下旧凳完整接入2026-11-07)。

**遭遇战弹窗图归入战斗用图（2026-11-07）：**[22张统一预览](output/imagegen/战斗用图/遭遇战弹窗/preview.html)；河湾11张参考图与旧祠11处制作稿、提示词和历史版本整体迁入。河湾新节点对应关系待复核，游戏资源及绑定未改。

2026-11-07《商路惊魂》第2—4段已接入。河湾N17先看翻车对白，再进行本次专属赤鬃獠猪战；获胜交谈后护送回镇，入镇首节点的三句对白无图，到N16商铺道谢并结算10灵石。任务双图使用新WebP，剧情图使用map-event-z2-1至3。必要专项：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/merchant_road_quest_tests.gd`，加`-Render`确认五幅1080p画面；隔离APPDATA／LOCALAPPDATA。[现行规则](docs/序章任务/05_实施衔接与待办.md#商路惊魂救援护送与配图2026-11-07)。

2026-11-06药铺双任务开场：主线二完成后到药铺N14，红牌先播商人消息、接支线二，再无缝托信；全部聊完才开启主线三。旧已接主线三的存档可回药铺补接支线，不重复托信。支线二本次仅接首段与任务面板，后续救援待接。规则见[实施衔接](docs/序章任务/05_实施衔接与待办.md#药铺双任务连续开场2026-11-06)。

2026-11-06首次破境图。凡人→炼气点击“突破完成”先看UI-player-pojing1，1秒淡入、等待左键／空格、1秒淡出后进入成功结果页。确认后成功页淡出与地图淡入在同一个1秒完成，音乐保持到转场结束，再衔接母亲报喜。必要专项为tests/breakthrough_illustration_tests.gd，可加-Render核对2K／1080p。[当前流程](docs/breakthrough-panel-design.md#凡人入炼气的成功插图2026-11-06最新)。

2026-11-06修炼入口调整：主线二收下晓岚阵盘并确认提示后，青石河湾N32瀑下静台开放；青石镇N05修炼所暂时关闭路牌与弹窗。旧领取档重启后补提示一次。母亲对白与主线三目标已同步。直接专项 `tests/river_training_unlock_tests.gd`，规则见[任务衔接](docs/序章任务/05_实施衔接与待办.md#主线二阵盘赠礼与修炼场所解锁2026-11-06)。

2026-11-06《旧网待潮》支线及三段剧情图已接。母亲重逢后去白沙村长栈桥尽头N14，到达黄牌处开始，首段结束显露东北近岸取网路线，取回渔网后返回交付。map-event-z3-1至3分别贯穿三个阶段并与对白一起退出，重启游戏即可查看。必要专项使用 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/fishing_net_quest_tests.gd -Render`，配置隔离APPDATA／LOCALAPPDATA。[规则](docs/序章任务/05_实施衔接与待办.md#旧网待潮的制作衔接)。

2026-11-06主线三报喜：实际突破至炼气后，关闭成功界面自动与母亲对话，读完第七段完成《潮声归处》。新增22句对白，支持旧档补接与中途续读。必要专项：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/homecoming_rejoice_tests.gd -Render`。[规则](docs/序章任务/05_实施衔接与待办.md#主线三突破后自动报喜与完成2026-11-06)。

2026-11-06突破结果页。实际成功或失败后，点击原面板中心“突破完成”查看对应结果、合计成功率及真实属性提升；复盘详情返回结束面板，确认返回地图。失败清零，下次从0开始。直接检查为tests/breakthrough_result_tests.gd，先运行无窗口专项，再加-Render检查两分辨率画面。[规则与预览](docs/breakthrough-panel-design.md#完成按钮与结果页2026-11-06最新)。

2026-11-06白沙村加载修复：突破存档版本校验兼容JSON数字，恢复音乐、母亲交谈、快捷栏与跨图；F5失败时返回具体错误，真实存档保留。停止当前游戏后重启生效。版本往返专项：`tests/run_t01.ps1 -Script res://tests/breakthrough_save_reload_tests.gd`；实际副本及场景验证记录见[启动规则](docs/game-entry-points.md#突破存档版本兼容与初始化失败处理2026-11-06)。

2026-11-05突破更新：首次引气要求200点，每10阵盘模拟秒计1日，期限30天，效率窗口10秒；普通修炼仍60秒／日。人物底座显示实际七系增益，图标及层数角标复用战斗模式。旧进行中档保留天数和点数继续；重启载入即可。[规则](docs/breakthrough-panel-design.md#突破十秒一天二百点与元素增益栏2026-11-05最新)。必要专项：`tests/run_t01.ps1 -Script res://tests/breakthrough_day_buffs_tests.gd -Render`。

2026-11-05序章修炼赠物：主线二医馆赠书后获得晓岚，主线三第五段母亲赠导引石。首次打开修炼不再自动赠石；导引石凡人阶段带任务标记且可装备，实际进入炼气后转为普通修炼物品。突破辅助第三栏同步。[对白与旧档衔接](docs/序章任务/05_实施衔接与待办.md)。直接专项用`tests/run_t01.ps1 -Script res://tests/prologue_training_gifts_tests.gd -Render`，满袋直接到账与旧包裹兼容用`tests/prologue_gift_compatibility_tests.gd`；旧剧情完成档不强制重播，真实存档本轮未改。

2026-11-05音乐静音更新。后台静音、Master／Music静音或总／音乐音量为0时，背景音乐暂停，解除后从原位置继续。覆盖开始菜单、地图、战斗、胜利与突破。直接专项tests/music_mute_pause_tests.gd，正常菜单生命周期tests/entry_music_lifecycle_tests.gd -Render。[声音规则](docs/game-settings-proposal-2026-10-27.md)。

2026-11-05突破表现更新：暂停点击“变更”进入储物袋及返回时音乐连续。实际修为收益从物品飞向右侧突破条，实际气血／体力／灵力恢复飞向顶部对应条；零恢复及保存失败不播。直接检查`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/breakthrough_feedback_tests.gd -Render`。[规则与画面](docs/breakthrough-panel-design.md)。

主角物品绘图先读[统一画风与占格规范](docs/item-art-style-guide.md)，分类归档见[物品汇总](output/imagegen/物品汇总/README.md)及[图片图集](output/imagegen/物品汇总/preview.html)，现用图、制作稿、来源与版本状态集中查阅。

2026-11-18物品更新：6件旧原型已移出正式内容；当前214种审阅器物含内部`material_tags`，游戏不展示，先定主材再定甲型，武器保留独立攻击类别。[材质目录](data/equipment/material_catalog.json)与[逐件依据](docs/sources/item-material-tags-2026-11-18.json)供设计／绘图使用。原73件凡品强化已补齐，铁剑9→11→13；现146件我方装备均开放两次强化，[已接数值](docs/fanpin-enhancement-completion.md)。[审阅页](output/review/equipment-descriptions-20261118/index.html)共506版本，功能说明分行格式仍待接入。重启游戏加载新配方。

2026-11-05突破播放控制：开始后循环bgm-tupo-1，暂停不停止音乐。主按钮下方依次为暂停／继续、0.5倍、1倍播放、2倍、4倍；4倍图案为四个三角形。倍速实际作用于CD、资源及突破计时，音乐速度保持。关闭面板恢复区域音乐，红色退出重置本轮。直接专项`tests/breakthrough_playback_tests.gd -Render`；[规则及画面](docs/breakthrough-panel-design.md)。

2026-11-05最新补充：突破已接实际武器／法术／恢复音效及导引触发声，画面仍只有CD，暂停或关闭停止声音。定向`tests/breakthrough_audio_tests.gd`24项通过。注意“继续修行”读取最新的快速／自动快照，不读内部会话；调整阵盘或暂停突破后，退出前手动存储（可覆盖01快速），下次才能载入已保存状态。[续玩规则](docs/game-entry-points.md) · [音效规则](docs/breakthrough-panel-design.md)。

2026-11-05最新：重启后可继续已有突破尝试，无须清档或重置日额度。突破不受普通修炼日上限限制，器具显示战斗同款CD，暂停冻结，不播放攻击／伤害动效。任务R中《潮声归处》保留历史目标，并在达到炼气一层前单列家中尝试突破。直接检查`tests/first_qi_breakthrough_tests.gd -Render`与`tests/homecoming_objectives_tests.gd`；[规则与验证画面](docs/breakthrough-panel-design.md)。

2026-11-05：突破至少装备晓岚阵盘，基础行囊不能开始或继续。当前角色已按授权改为凡人并同步快速档，选择“继续修行”后在母亲家按T开始。游戏内存档页选择01快速可手动创建／覆盖，02自动仍保护。直接检查`tests/manual_quick_save_tests.gd`及`tests/first_qi_breakthrough_tests.gd -Render`，详细执行命令沿下方说明。

首次突破读数（2026-11-05）：左右金色竖匾已显示“普通凡人／引气入体”；成功率100%采用浅绿发光字。剩余时间以30天起步，每满一个有效突破日减1；效率显示最近60秒有效突破时间的实际增长“XX/天”，暂停保持。[规则与画面](docs/breakthrough-panel-design.md#首次竖匾与右栏读数2026-11-05最新)。直接检查：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/breakthrough_readouts_tests.gd -Render`，只含数据与静态画面，不模拟鼠标。

突破进度图（2026-11-05）：空条随实际修炼值从左向右揭示指定金图；3设计px白条贴合内腔，star位于白条上层，位置与不透明度都随完成度变化，100%完整显示金条。[规则与预览](docs/breakthrough-panel-design.md#金色进度图与移动标记2026-11-05最新)。本轮仅视觉更新，现有开始／暂停／退出和实际结算沿用。

首次引气实际结算（2026-11-05）：凡人完成母亲第五段指导后，在白沙村母亲家N05按T打开突破，点击开始或按空格。实际阵盘积累100修炼值即晋入炼气一层，最长30游戏日；到期不足清零，下次从0重试，已花时间和资源不退、不额外扣属性。暂停可调整阵盘，T／Esc关闭及读档保留暂停，红色退出清零。右栏显示真实进度／剩余天数，沿用60模拟秒／日、默认1倍。第六段目标已接，第七段报喜对白及后四次突破执行待后续；高境界测试档不会降级。[现行规则](docs/breakthrough-panel-design.md#首次引气期限2026-11-05)。隔离专项：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/first_qi_breakthrough_tests.gd -Render`。覆盖下方旧首次执行待接描述。

突破面板（2026-11-04）：T开关、任务R；空格开始／暂停／继续。两张主图保留8%放大并同中心左移3px，开始后显示闭关运转与120°/秒旋转圆环；暂停停转，继续续转。红色退出重置本次会话，重开显示开始图；T／Esc临时关闭保留暂停。运行时变更灰显，暂停可入袋调整，实际阵盘及物品同步；辅助卡六处文字间距统一，晓岚至凌霄五盘各有位置档案。右栏progress1空槽已接，真实进度数值、引气结算与第六段入口待后续。[规则及预览](docs/breakthrough-panel-design.md)。直接专项：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/breakthrough_circle_tests.gd -Render`；纯视觉布局只需静态预览。

林晚晴与家门剧情（2026-11-03最新）已接指定头像、家中左图及第二段map-event-3-1，第二段图文一起淡出。第3、4段在弹窗内聊完后，家门显示红色主线感叹号，走到节点或原地点击播放独立第5段，结束恢复自由行动。第五段已接map-event-3-2，图文同步退场；家门感叹号采用青石镇共用位置。[当前状态](docs/序章任务/05_实施衔接与待办.md#林晚晴素材与第五段独立触发2026-11-03)

主线三药铺入口（2026-11-03）已接入。完成「河湾逢险」后，到药铺N14的主线感叹号处开启叶伯托信对白，接取「潮声归处」。白沙村出口现于主线二完成后开放，任务面板使用指定chaoshengguichu双图。N05母亲重逢及三主题聊天已接，家中修炼与任务完成结算待后续接入。[当前范围与存档规则](docs/序章任务/05_实施衔接与待办.md#主线三药铺接取与任务面板2026-11-03)。直接专项为`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/homecoming_entry_tests.gd`，加`-Render`核对画面，使用隔离存档。

弹窗插图按地图查阅（2026-11-03）从[统一目录](output/imagegen/弹窗插图/README.md)进入青石河湾、青石镇、无名旧祠、西源药坡及白沙村，各地图内按类别和节点维护现用配图与制作稿。[可筛选图集](output/imagegen/弹窗插图/preview.html)包含商铺、采集、宝箱、休息、修炼及客房场景。剧情插图统一由[人物与剧情图片](output/imagegen/人物与剧情图片/README.md)维护。

剧情图动效（2026-11-03）：全部剧情图片与边框整组0.25秒淡入、0.18秒淡出；古镜等同框连续换图仅内部图片0.12秒交叉淡化，边框和对白固定。已配置的延后出图时点保持，沿用同一图不反复淡入。[共用规则与专项](docs/map-interaction-design.md#全部剧情图片共用切入切出动效2026-11-03)

主线二指引与药材统计（2026-11-03）：取药后先指旧祠下方返回河湾的N01，门口独白全部结束后改指佛像前N05；拾镜后再回N01离祠。任务草药显示“备齐止血草（X/1）”“寻找青藤根（X/1）”，X为储物袋实际数量，不封顶。旧拾镜进度及正在播放的门口独白兼容保留。[现行规则](docs/序章任务/06_河湾旧祠接入记录.md#取药后门口观察再指向佛像与实际草药数量2026-11-03)

休息节点（2026-11-03）：每个休息点仅首次走到时自动弹窗，之后可以直接路过；停稳点击仍可打开。是否到访随存档保留，取消首次弹窗也会记住，旧档已到访的休息点不重新自动弹。[现行规则](docs/map-interaction-design.md#休息节点仅首次到达自动弹窗2026-11-03)

温玉佩归还修正（2026-11-03）

重启后，主线二离开旧祠、回河湾送药时归还温玉佩1枚，再回镇请清禾。医馆安置后直接赠《引气诀》。已经进入后半段的旧档保留剧情进度与已有归还记录，旧医馆待归还提示会衔接赠书。[流程与旧档说明](docs/序章任务/06_河湾旧祠接入记录.md#温玉佩统一在河湾首次送药后归还2026-11-03)

同节点触发顺序（2026-11-02）默认先遭遇战，胜利后播放剧情，可按指定节点配置剧情先行。到达遭遇节点就显露相邻普通后续节点，取消／战败回退后探索记录保留。非主线剧情路牌使用金色map-juqingo，包括旧祠阿璃、石门、锁门及旧阵。重启游戏生效。[规则与配置](docs/map-interaction-design.md#同节点剧情与遭遇顺序非主线剧情路牌2026-11-02)

旧祠探索修订（2026-11-02）重启后，初入阶段暂隐返回前院的location标记。石门N23显示怪物遭遇牌，战胜岩腹毒蛛后播放独白。发现N31青藤根后打开常规采药弹窗，实际领取才完成取药目标。所有普通遭遇取消、撤退或战败时退回前一个路径节点，旧档无来路记录时使用相邻可通行节点。[当前规则与兼容方式](docs/map-interaction-design.md#旧祠指引石门战斗与采根修订2026-11-02)

河湾主线更新（2026-11-02）

重启后，主角先按阴湿环境寻找青藤根，在瀑布旁N03岔路避兽时发现旧祠，读完独白才新增「前往无名旧祠」。止血草和青藤根仍各需1份。温玉佩、青藤根和《引气诀》的领取框会叠在当前对白上，收下后继续下一句。[流程与检查](docs/序章任务/06_河湾旧祠接入记录.md#n03避兽发现旧祠与对话中领取2026-11-02)

首主线药草数量（2026-11-02）已改为苦艾叶、溪露苔各3株，采集满额后回药铺交付，确认报酬时各扣3株。重启后使用新需求，旧档已完成任务继续保留完成，进行中按原采集计数补足。直接专项为tests/prologue_three_herbs_tests.gd，使用隔离存档。[当前任务正文](docs/序章任务/01_序章任务正文.md#主线一-药香如常)

白沙村地图（2026-11-02）已按标注接入20节点、23条路线与2处宝箱。白沙村左上N01连接青石镇南侧N30，分别采用向左／向下转场图标。镇侧出口按2026-11-03最新规则要求主线二河湾逢险完成旗标。世界地图海港节点首次到访后显示。可在Godot打开scenes/maps/baishacun.tscn按F6预览，专项运行命令为 powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/baishacun_tests.gd -Render。测试使用隔离存档。[编辑与节点表](docs/map-editing-guide.md#白沙村节点编辑2026-11-02) · [门槛及素材待办](docs/map-interaction-design.md#白沙村地图与主线三转场门槛2026-11-02)

医馆备药支线（2026-11-02）

重启后，完成《药香如常》会听到叶伯转告清禾找人。到医馆听完托采对白，开启《医馆备药》并开放往河湾的出口。备齐止血草1株后，在医馆点击「医馆备药」，听完交付对白并收下3灵石即可完成。主线二仍在河湾原定血迹点触发。任务列表与详情使用新放入的两张yiguanbeiyao素材。[当前说明](docs/序章任务/05_实施衔接与待办.md#医馆备药接入与河湾出口2026-11-02)

直接验证使用 `powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/clinic_herb_quest_tests.gd`，加 `-Render` 核对1080p／2K及实际交付按钮。测试使用隔离会话与存档。

采集结果重访修复（2026-11-02）：重启后，采药／采矿的获得框点击“收下”或右键／Esc关闭都会收取并记录本批结果，离开重返不再重复弹出。采集前仍可取消；保存失败或尚未确认就退出游戏的结果保留待领，重新采集才产生新的一批。[规则与验证](docs/map-interaction-design.md#草药采集与领取2026-10-08)，直接专项`tests/gathering_dismissal_tests.gd`。

任务追踪（2026-11-02最新）：默认主线、暂只追踪1项；选择其他任务会替换，取消非主线回到最新主线，当前主线不能取消。F仍可隐藏面板，指引保持。处于追踪态即用UI-task-right-map-location标出下一步：同场景标当前可用目标，跨场景标下一出口；怪物、宝箱、草药和矿石节点非激活时隐藏定位标记，重新激活后恢复（2026-11-29），另保留用户指定的关闭例外。交药阶段标药铺N14，采药阶段标尚未完成的草药位置；任务路牌底框换为map-dot4。[规则与专项](docs/task-panel-design.md#区域地图任务追踪器2026-10-30)，直接检查`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/task_location_marker_tests.gd -Render`，隔离存档验证并输出1080p／2K画面，不运行鼠标输入。

世界地图地点发现（2026-11-01）：新开局只显示青石镇；其他地点在首次进入对应场景后显示，并随存档保留。未到访地点没有悬浮／点击资料或任务定位图标。历史到访记录继续有效，重启后生效。[规则与验证](docs/map-interaction-design.md#世界地点首次进入后显示2026-11-01)；直接专项为tests/world_map_discovery_tests.gd，用户参数`-- --visual-only`仅做两分辨率静态渲染。

2026-11-12世界地图已加入叠翠峰定位及青岚山道预留定位。进入叠翠峰后按M即可查看当前位置，历史到访可沿用。青岚山道运行场景等待后续注册。隔离APPDATA／LOCALAPPDATA后运行`./tests/run_t01.ps1 -Script res://tests/world_map_mountain_locations_tests.gd -Render`核对两处静态定位。[坐标与验证](docs/map-interaction-design.md#叠翠峰与青岚山道世界定位2026-11-12)。

河湾逢险医馆收尾（2026-11-01）：重启后，已离祠角色可在河湾N20带止血草／青藤根各1继续，送药后在河湾归还温玉佩，再按任务提示往返医馆N32请医／接人／安置。河湾归还玉佩框标题“交出”，仅“确认”，点击扣行囊1个；玉佩若在阵盘或仓库须先取回。医馆安置后直接收下功法书《引气诀》（2026-11-03已接UI-otherbook-yinqijue物品图），最后对白结束才完成任务。两件属任务物品，纳入“关键”筛选、禁止出售；任务完成前玉佩无法由宝箱和商铺获取。满袋也可直接收书、收盘，旧暂存赠礼沿原收据自动领取。[实现与验证](docs/序章任务/06_河湾旧祠接入记录.md)，隔离专项`tests/run_t01.ps1 -Script res://tests/river_clinic_tests.gd -Render`。本次修复清禾头像裁切缺失，不需清档。

河湾逢险前半段（2026-11-01）：重启后，完成《药香如常》的角色在河湾桥西途中触发血迹两句，抵达小庙续伤者对白。交谈后开放桥东上下路线；旧祠首次取根后开放中央节点，拾镜并确认兽群远去后可从原门离开。救狐可选，木门／石门／旧阵观察已接；离祠后任务停留在待送药阶段。三段镜中文字照常，新图与医馆后半段留后续。[范围及点位](docs/序章任务/06_河湾旧祠接入记录.md)，专项`tests/run_t01.ps1 -Script res://tests/river_quest_tests.gd -Render`使用隔离存档。

**战后返回（2026-11-01）：**原地图在战斗期间保留、隐藏并暂停，结算后同步状态直接返回，保持镜头和已创建界面，避免确认后重新构建整张地图。重启后新开启战斗生效。[生命周期说明](docs/map-interaction-design.md#战斗期间保留原地图2026-11-01)；直接专项`tests/battle_return_latency_tests.gd`，默认胜利，可用环境变量`BATTLE_RETURN_CASE=defeat／retreat／abandon`分别核对战败、撤退及清理，使用隔离APPDATA／LOCALAPPDATA。

**Godot检查环境（2026-11-01）：**`tests/run_t01.ps1`会保留详细日志；Windows系统根证书读取失败时，只有确认Godot已加载内置CA、正常退出且无其他错误才作为警告通过。脚本错误、TLS握手失败、断言失败仍拦截；未关闭证书校验。[原因与修复边界](docs/godot-windows-certificates.md)。日志判定专项：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/godot_log_status_tests.ps1`。

**怪物战斗用图（2026-11-09更新）：**[统一制作入口](output/imagegen/战斗用图/README.md)／[分类美术规范](output/imagegen/战斗用图/制作规范/README.md)／[56张现用对照](output/imagegen/战斗用图/制作规范/现用图对照.html)／[新怪物数据与接入](output/imagegen/战斗用图/制作规范/新怪物接入.md)。青石河湾、无名旧祠8怪按地域／物种归档；遭遇图按节点维护。制作稿、采用稿、运行绑定和验证分别记录，assets和data仍为运行来源；新怪物从同一目录完成制图与正式接入。

**无名旧祠遭遇战（2026-10-31最新）：**重启游戏后，11处遭遇已可迎战：红圈岩腹毒蛛2处、黄圈穴居灰蛛3处、蓝圈黑尾祠鼠3处、白圈灰翼蝠3处。对象资料、掉落、阵盘、四张v03战场及战后回图已接；击败后20游戏日重生。[规则与地点总表](output/imagegen/战斗用图/地图怪物遭遇战总表.md)。专项：`tests/wumingjiuci_combat_tests.gd`、`tests/wumingjiuci_encounter_tests.gd`（加`-Render`保存2K截图）；按README既有runner运行，并隔离APPDATA／LOCALAPPDATA。


**地图遭遇资料：**[地图怪物遭遇战总表](output/imagegen/战斗用图/地图怪物遭遇战总表.md)统一收录各地图遭遇地点名称／说明、怪物特征文案及素材状态；旧祠11处现场文案、四怪资料与正式战斗均已接入。


**无名旧祠（2026-11-03更新）：**重启后走到青石河湾西侧山门N02（遗迹方牌）自动弹出“前往 无名旧祠”，确认后进入；最下方入口可原路返回。新图／吊牌与32节点34路线已接，右上采青藤根；两处休息、两处宝箱可用，11处遭遇可迎战或绕行，战胜后20游戏天刷新。也可打开`scenes/maps/wumingjiuci.tscn`按F6预览。[配置、暂用内容与隔离专项](docs/map-interaction-design.md#无名旧祠地图接入2026-10-31)，布局编辑`scenes/maps/wumingjiuci_layout.tscn`。


青石河湾旧剧情撤下（2026-10-31）：重启后，桥头痕迹、受伤弟子对白及温玉佩领取不再触发，四处旧剧情感叹号已移除；路径、采集、战斗、宝箱、休息、修炼及出口保留。下文旧河湾剧情操作为历史记录，后续按最新主线重新搭建。[当前范围与验证](docs/map-interaction-design.md#青石河湾旧剧情撤下2026-10-31)。专项：`tests/qingshihewan_story_retirement_tests.gd`，正常渲染模式传`-- --capture`可保存预览。

任务完成标记（2026-10-31）：重启后，已完成任务在列表卡片右上显示“已完成”小印记，详情插画右上显示“任务已完成”方印记；待交付时不显示。[现行说明与预览](docs/task-panel-design.md#完成任务双印记2026-10-31)。

移动与任务微调（2026-10-31）：已修复路过节点时重复重绘整张地图路线造成的卡顿；重启后查看。两种草药恢复分别勾选，仍先到药坡才展开；追踪卡名称／标签换位、定位图移至名称首字下方、折叠箭头改为绘制。任务页关闭再打开、跨地图或重启后恢复最后选择。[当前说明](docs/task-panel-design.md#追踪排版与任务选择记忆2026-10-31)。相关专项：`tests/map_node_refresh_tests.gd`、`tests/task_view_memory_tests.gd`，渲染模式核对路线绘制与UI；任务采集流程沿`tests/task_quest_tests.gd`。

任务体验更新（2026-10-31）：重启后，灵石右侧三横杠可连续开关追踪器。首主线先前往溪源药坡，入图后才同时显示两个独立采药目标，各自计数及勾选、顺序自由；完成一种后追踪器隐去该项。地图剧情对白改为白字，明确地名与商铺全名保留金色并加粗；已修复头像旁装饰裁切并调整对叶伯的措辞，浅色商铺气泡保持。[详情](docs/task-panel-design.md#首主线目标与地图对白修订2026-10-31)。专项：task_tracker_tests传`-- --toggle-only`、task_quest_tests、map_dialogue_text_tests（后两者可渲染）；均使用隔离数据。

首主线开场（2026-10-30）：重启“直接进入游戏”或开始页“继续修行”，当前角色从家N03开始；完整站立一轮后播放两句“家中晨起”。药铺任务对白到达触发、感叹号随阶段恢复，药坡入图／草药点／采药后／瀑布N19独白已接，归来最后点击“收下”得5灵石。每句游标进入即时档及开启的快速档；旧手动档不被强制重置。正式“踏入仙途”建档仍待后续。[实现与验证](docs/task-panel-design.md#首主线剧情演出接入2026-10-30)。直接专项`res://tests/quest_story_tests.gd`；加载与开场验证`res://tests/quest_story_startup_tests.gd`（渲染模式，默认隔离角色，可传`--opening-source=res://artifacts/.../prepared.json`）。

任务追踪（2026-10-30）：重启后按R选任务，再点“追踪任务”。右上角显示当前目标；F开关、灵石右侧三横杠连续点击开关，有大界面／弹窗时保持原状态。点击追踪卡：同区域移动镜头至目标，跨区域打开世界地图标记目标区；区域节点标记会上下浮动。最多3项，已追踪可取消，完成自动移除。底部“打开任务列表”返回任务页；F可在操作设置改绑。[规则与目标数据](docs/task-panel-design.md#区域地图任务追踪器2026-10-30)，直接专项res://tests/task_tracker_tests.gd。

大界面互切（2026-10-30）：重启后，物品I／功法G／任务R／突破T／世界地图M可直接按目标快捷键切换，改键后跟随新绑定。任务地点分隔点两侧不留空格；右栏底部追踪任务／查看地图已加默认黑底、悬浮金底，实际功能后续接入。[布局及输入边界](docs/task-panel-design.md#大界面快捷键互切与底部按钮2026-10-30)；直接专项res://tests/task_navigation_footer_tests.gd。

任务右栏与首条主线（2026-10-30）：重启按R，点选《药香如常》。四框为目标／地点、人物／奖励；叶松年头像描边居中。新旧档缺少任务记录时激活第一个交谈目标；到达药材铺自动触发“药铺晨事”，再到药坡采两种草药（可任意顺序），回药材铺自动触发“药篓归来”，全文结束后点领取框“收下”，交各3株得5灵石。已完成只勾圈、不划线；后续一条灰锁。旧档兼容保留物品和落点；本次已按用户指定单独将当前角色移回家中准备开场。[范围及槽位](docs/task-panel-design.md#四框实际几何与复用槽位)。专项res://tests/task_quest_tests.gd；纯视觉传`-- --visual-only`，无需完整回归。

任务右栏上部（2026-10-29）：重启按R，点选《药香如常》查看大图、当前类别图标、名称、标签与引子。大图贴顶贴左右，右／上下均按图高5%渐隐；75%宽处向左均匀淡至中线10%，再向左缘均匀淡至全透明。初始引子在“叶伯”“去药材”前换行。三段引子已按阶段数据接入，实际任务推进系统仍待实施。[布局与数据接口](docs/task-panel-design.md#右栏上部任务详情2026-10-29)；专项为res://tests/task_detail_header_tests.gd，仅做隔离状态更新与静态渲染，无鼠标检查。

任务页视觉补充（2026-10-29）：两态任务框上边裁切已修复；小图在框上方，贴左并等比铺满条目高度，75%不透明度，左5%／上下5%渐隐，右侧从中心开始先快后慢淡至全透明。两行文字从图右缘＋10px开始，提要改华为；右栏底图亮度100%。中右底图仍按圆角边框裁切，排序框宽174设计px。重启按T查看。[最新效果](docs/task-panel-design.md)。纯视觉检查直接运行task_list_tests.gd并传用户参数`-- --visual-only`，不运行鼠标检查。

任务中栏（2026-10-29最新）：重启按T查看第一张《药香如常》任务卡；点击加亮，“全部／主线”可见，其他类别目前为空。标题右侧可切换接收时间／接收地点／更新时间排序，目前只有一项，顺序不会变化。[布局及八类标签色卡](docs/task-panel-design.md)。本轮是列表展示，任务接取／进度／奖励与右栏尚未接入，覆盖下方旧中栏空白说明。直接专项：`./tests/run_t01.ps1 -Script res://tests/task_list_tests.gd -Render`。

**序章任务资料：**先读[总览与接续指南](docs/序章任务/00_总览与接续指南.md)，完整任务与对白见[九项任务正文](docs/序章任务/01_序章任务正文.md)。日常探索、候选、编写规范与实施待办均在同目录；设计文稿与游戏实装分别记录。

配图原稿集中于[序章任务配图](output/imagegen/人物与剧情图片/任务配图/README.md)，[统一预览](output/imagegen/人物与剧情图片/任务配图/preview.html)只展示18张已采用图，旧版与制作记录分开保存。

任务页（2026-10-28）：重启游戏，在游历地图按T或点右上任务按钮查看；再次按T、Esc或任务按钮返回。左栏已加入新title及全部／主线／支线／人物／传承／委托／宗门／奇遇／其他九个入口，每行使用对应图标，点击切换UI-task-left-selected高亮。最新title基于中心缩至80%，分类文字恢复常规字重，行分隔线贴合高亮框，三栏共用#061725底色；左栏叠加UI-task-left-bg，等比适宽、贴底后下移30设计px，图片顶部20%向上渐隐并按圆角边框裁切，中右栏保持纯色。中右任务内容尚未接入。T可在系统设置→操作改绑。[布局与验证范围](docs/task-panel-design.md)；完整分类专项 `./tests/run_t01.ps1 -Script res://tests/task_sidebar_tests.gd -Render`，纯视觉改动直接运行该Godot脚本并传用户参数 `-- --visual-only`。

采集与界面补充（2026-10-28）：采药／采矿收下物品或灵石后自动生成快速档（需开启快速存档），修复仅保存内部状态而01不更新的问题。画面三下拉框从左向右收窄三分之一；两入口存读档背景下移20源px，去掉时长悬浮说明。关闭旧游戏重启生效；直接功能专项 `./tests/run_t01.ps1 -Script res://tests/gathering_checkpoint_tests.gd`，实际结果及环境日志区分见PROJECT_PROGRESS。

菜单与存档页最新（2026-10-28）：系统菜单／存读档／设置打开时保留游戏抬头及地图吊牌，统一置于蒙版下。游戏存档页去掉左上返回区，底部改“取消／存储／读取”，默认button3；取消回到系统菜单。01快速档尚未生成时显示占位，产生有效快照后可读。设置背景单独下移20源px，内容位置不变。关闭旧游戏重启查看；[当前布局与直接专项](docs/game-entry-points.md#读取存档界面2026-10-27)。

系统设置（2026-10-28最新）：关闭旧游戏并重启后，从开始菜单“游戏设置”，或地图Esc／左上齿轮→“系统设置”进入游戏／操作／画面／声音／其他五页。全部列入设置已接到实际效果，包括对话速度与自动播放、战斗默认倍速、自动／快速档开关及定时间隔、单键改键、滚轮反向、显示／帧率、音量与后台策略。设置页与存读档同中心，各页首行同起点；开关为大胶囊内嵌短轨道，圆钮关闭左／开启右并滑动。修改后点“应用并关闭”；取消放弃修改，恢复默认仅重置当前页草稿。设置在本次运行中保持，重启恢复默认，不写偏好文件。完整默认值、边界与实际验证见[系统设置实现](docs/game-entry-points.md#系统设置2026-10-28)，覆盖下方历史“设置暂未开放”说明。

存档最新规则（2026-10-28）：01快速、02自动、03起手动，所有角色共用。交易成功／修炼结束／切图完成及战斗前更新快速档；每10分钟自动保存，到点在剧情、对话、战斗、交易或其他弹窗中则等回到自由移动后保存，系统／存档菜单暂停计时。两系统档可读、不可手动存储，原手动档内容保持。重启应用生效，首次触发快速保存才出现01；继续修行取两系统档最新快照。打造／炼丹已预留结算后接口，制作流程尚未开发。[现行实现及退出边界](docs/game-entry-points.md#快速与定时存档2026-10-28)覆盖下方历史编号／即时自动写入说明。隔离专项：`./tests/run_t01.ps1 -Script res://tests/checkpoint_policy_tests.gd -Render`、`./tests/run_t01.ps1 -Script res://tests/checkpoint_completion_tests.gd`；自动档实际读取用`auto_save_selection_tests.gd -Render`。旧单自动档套件的历史槽位假设不作为现行验收。

游戏内系统菜单（2026-11-30 更新）：地图按Esc或点左上齿轮打开，剧情对白／等待剧情选项时也可使用；储物袋、仓储、功法、任务、突破及世界地图打开时可点击齿轮进入。关闭菜单后返回原对白或面板，设置和存读档子页均可正常返回；期间暂停底层输入、对白逐字／自动播放／剧情图渐变、地图移动和突破进度。剧情选项前按Esc只打开菜单，不会误选拒绝。2K按UI-game-systemmenu原图70%居中。返回游戏／系统设置／存读档／返回主菜单／退出游戏已接；操作说明仍未开放，返回主菜单／退出先保存内部会话进度。详见[入口、比例与专项验证](docs/game-entry-points.md#游戏内系统菜单2026-10-28)，覆盖下方旧齿轮直达存读档／占位说明。剧情专项先隔离APPDATA／LOCALAPPDATA，再运行`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/story_system_menu_tests.gd -Render`。

存储／读取／删除（2026-10-27最新）：游戏地图左上齿轮打开“存储／读取”，01自动档可选择读取，选中时存储灰色禁用，手动档可覆盖，空白手动档位可新建。开始菜单存档页为“删除／读取”。两种页面均通过左上返回；确认弹窗后续接入，当前点击即执行。专项`./tests/run_t01.ps1 -Script res://tests/save_actions_tests.gd -Render`只操作隔离副本。此更新覆盖下方旧“尚无手动新建／覆盖／删除入口”说明。

开场音乐（2026-11-03最新）：初始菜单按game-start1→game-start2交替循环，菜单／读档浏览／创角期间连续，进入加载游戏阶段停止，加载失败返回后恢复。关闭原游戏窗口后重启“测试开始界面”生效。冷启动检查用Godot直接运行`res://tests/entry_music_cold_start.tscn`（正常音频驱动、不静音）；生命周期检查`./tests/run_t01.ps1 -Script res://tests/entry_music_lifecycle_tests.gd -Render`。此规则覆盖旧单曲循环及下方旧的加载期间持续播放描述。

自动／手动存档（2026-10-27最新）：01固定自动档，当前状态已复制为02手动档。读取02后，继续游玩的自动保存进入01，02保持原快照。标题旁显示对应标识；右下详情改华为Regular，游戏时长只显示时分秒。当前尚无手动新建／覆盖按钮。[说明](docs/game-entry-points.md#读取存档界面2026-10-27)，专项`./tests/run_t01.ps1 -Script res://tests/manual_save_slot_tests.gd -Render`使用隔离副本。

读取存档（2026-10-27）：从“测试开始界面”点击读取存档，可选择真实档并进入游戏；当前测试档为01，列表最多同时展示6行，超出滚动。返回／读取期间开场音乐连续，进入角色后才开始累计在线时长；旧档此前时长未记录。已有自动保存会记录交易、消耗与地图落点，未按手动存档也能续玩。[布局与存档边界](docs/game-entry-points.md#读取存档界面2026-10-27)，专项`./tests/run_t01.ps1 -Script res://tests/save_browser_tests.gd -Render`，实际档只读画面`./tests/run_t01.ps1 -Script res://tests/save_browser_preview.gd -Render`。新建／覆盖／删除留待后续。

青石镇逐步探索（2026-10-27）：重启游戏后，镇内按实际到访逐步展开节点、路径和路牌，与河湾／药坡保持同一模式。旧档从本次落脚点开始；已记录进度保留，新到访继续累计并保存。地图底图保持可见。[规则与兼容](docs/map-interaction-design.md#青石镇逐点到访记录2026-10-26)，存档专项`./tests/run_t01.ps1 -Script res://tests/map_location_resume_tests.gd`，双入口静态`./tests/run_t01.ps1 -Script res://tests/town_exploration_preview.gd -Render`。

世界地图（2026-10-26最新）：游历中按M查看，M／Esc返回。左栏点击四地点切换右侧图文与区域信息，按住拖拽／滚轮缩放；星标可拖动，加／减号直达最大／最小。每次打开默认实际当前地点并刷新到访进度，查看其他地点不移动玩家。区域当前有效节点合计90、旧祠不计入。2026-10-27已按新版底图重排中栏，四地点均已接金色图片标题，场景左右各10%渐隐。地点短语华为Regular22，描述华为Regular22且行距＋3，区域信息宋体加粗，标签与内容统一华为Regular22；进度不显示节点计数小字。右下栏已接八项独立图例，图例开关尚未接入。缩放仍为最大减两档起、53.04%到150%共20滚。详见[当前布局](docs/map-interaction-design.md#世界地图右栏与地点选择2026-10-26最新)，专项`./tests/run_t01.ps1 -Script res://tests/world_map_tests.gd`，`-Render`只输出1080p／2K四地点静态画面。

西源药坡（2026-10-25）：从青石镇最右上N04出入口前往，新地图左下N01可返回。已接19节点／18路线、四处采药、三处采矿和两处宝箱；灵石矿三档产量直接入余额。7处采集左图、两宝箱两页左图及第一页右侧独立宝箱图均已接。[节点与规则](docs/map-interaction-design.md#西源药坡地图接入2026-10-25)、[采集配图](docs/map-interaction-design.md#溪源药坡采集场景图2026-10-25)、[宝箱配图](docs/map-interaction-design.md#溪源药坡宝箱配图2026-10-25)，直接运行场景为`scenes/maps/xiyuanyaopo.tscn`，正常继续修行仍恢复实际存档原落点。

继续修行加载页（2026-10-25）：等待时保留当前完整开始封面，居中提示“正在进入苍澜界…”，地图就绪后淡入。开场音乐在菜单、创角往返及加载期间持续播放，正式进入地图时才淡出并接上地图音乐。重启“测试开始界面”查看。[实现与验证](docs/game-entry-points.md#开始页面2026-10-24)。

开始页（2026-10-24）：重启[测试开始界面](测试开始界面.cmd)。“继续修行”在无存档时隐藏，有档时载入最后使用那份的最新内容并进入游戏；已有旧测试存档也会被识别。“开启新程”进入四页创角，“退出游戏”可用；读档列表／设置／制作名单暂留接口。两主按钮已缩小10%，六菜单下移15px。[配置与验证](docs/game-entry-points.md#开始页面2026-10-24)。

准备页翻页（2026-10-24）：重启[测试踏入仙途](测试踏入仙途.cmd)，四页继续与圆点回看已加入0.4秒背景淡化、15px前景轻移；动画期间防连点，往返保留创角草稿。[参数与专项验证](docs/game-entry-points.md#四页翻页过渡2026-10-24)。

第4页灵根组合图（2026-10-24）：重启“测试踏入仙途”，选择灵根后右栏阵纹上显示对应圆圈。单圆居中／双圆左右／三圆上1下2／四圆四角／五圆上2下3，四、五灵根使用通用圆圈。布局配置见[data/ui/root_selection_panel.json](data/ui/root_selection_panel.json)，运行与验证见[启动说明](docs/game-entry-points.md)。

采药动作（2026-10-23）：F8停止后F5重启，在河湾N04／N31／N36选定采药方式并再次点击执行。1／2／3天分别播放前60／110／180帧，30 FPS（2／约3.67／6秒），人物在实际事件节点原地播放，播完显示获得物品框。采药与采矿动作均无额外全屏黑色蒙版。素材已放assets，详情见[采药动作](docs/map-interaction-design.md#采药动作与采集无蒙版播放2026-10-23)；专项`./tests/run_t01.ps1 -Script res://tests/herbalism_animation_tests.gd`，加`-Render`只做静态预览。

功法美术查看：[功法美术预览](output/imagegen/功法美术预览.html)是七系效果图、法术边框及书籍的统一入口。具体预览页在`output/imagegen/功法效果预览/`，素材清单与整理记录在`output/imagegen/素材索引与记录/`；四份功法文案仍在imagegen根目录。

采矿动作（2026-10-22）：F8停止旧运行后F5重启，到河湾N19溪湾砂矿／N22西崖矿隙，先选方式再点采矿按钮。耗时保持1／2／3日，分别播放到第108／142／180帧，30 FPS（3.6／约4.73／6秒），播完显示收获。采矿人物脚底锚定触发事件的路径节点，随地图视图定位，可视大小匹配当前地图缩放下的行走人物；已有待领结果直接显示收获。操作与实现见[采矿动作](docs/map-interaction-design.md#采矿动作播放2026-10-22)，专项`tests/mining_animation_tests.gd`，加`-Render`仅静态预览。

开发启动入口（2026-10-23）：项目根目录双击[直接进入游戏](直接进入游戏.cmd)、[测试开始界面](测试开始界面.cmd)或[测试踏入仙途](测试踏入仙途.cmd)。前者沿用当前角色续档；开始页“开始游戏”进入“初入苍澜”第1页，准备入口可直接预览该页。“继续”依次进入第2页“仙凡之间”和第3页“青石年少”；第3页可自行填写1～3字的姓名，默认首字为姓，也可点击骰子不重复取名；已选性别从对应的75名中抽取，未选则从全部150名抽取，“选择灵根”进入第4页灵根选择。四圆点标示当前页，已访问页可点击回看并保留姓名／性别。第4页已接右栏、73条文案等概率随机和1秒灵核旋转，结果保留在创角草稿；“踏入仙途”仅预留草稿确认信号，正式创角和转场待接。Esc返回开始页，尚不创建新角色或修改正式存档。项目管理器“运行”／F5仍直接进游戏，两个新场景可F6单独运行，原存档目录固定保留。详见[启动入口与存档说明](docs/game-entry-points.md)。

战斗展示更新（2026-10-22）：F8后F5重启，主角圆形头像与敌人等大、圆心齐平，主角名字后不再显示境界。战利品弹窗沿温玉佩领取框的简洁底图和高度，保留复盘／确定，单件奖励卡大小一致；新sfx-magic已重新导入并核对缓存。静态预览入口`tests/battle_portrait_reward_preview.gd`；头像几何见[主角头像说明](docs/player-portrait-fit.md)。

怪物头像分层（2026-10-22）：F8后F5重启，青石河湾四怪的遭遇弹窗和战斗头像均为新无框头像＋独立凡人框。头像大小与位置保持，四怪使用统一框尺寸和中心，内沿压边且本体不超外圈。[配置与几何](docs/enemy-portrait-fit.md)；静态检查入口`tests/enemy_portrait_layers_preview.gd`，本轮截图`artifacts/enemy-portrait-layers-gallery.png`。

战斗武器反馈（2026-10-22）：重启游戏后，穿刺／暗器／钝击／法术命中分别使用sfx-chuanci／sfx-anqi／sfx-dunji／sfx-magic，斩击沿原音效。武器成功发动出现0.8秒由1倍到2倍、Alpha0.5到0的虚影；失去本轮发动时左右抖动＋半透明红色占格边缘光晕，未命中不当作发动失败。专项`res://tests/weapon_feedback_tests.gd`验证实际事件与静态效果，不操作鼠标或存档；[规则与边界](docs/map-inventory-design.md#战斗武器发动反馈与命中音效2026-10-22)。

八重功法右栏与主角头像（2026-10-21最新）：F8后F5重启，按G选任意系的两本战斗功法，第1／3／5／7重现均有完整法术详情，第2／4／6／8重沿强化二选一，共56术＋56页强化。图标、分类、配词、描述、要点、真实进度与各术学习条件已接齐；长正文可滚动，进度和条件固定。风系八重底图已更新。六阶段头像共用同一裁切和显示几何，化神黑边已修复，切境界位置一致。见[法术说明](docs/technique-spell-detail-layout.md)与[头像基准](docs/player-portrait-fit.md)；学习／强化按钮仍为预览。

七系强化右栏（2026-10-21最新）：F8停止后F5重启，按G→选择任意系／功法→点击对应重数。35本全部357项、161页已齐套：技艺／总纲每重二选一，状态每重三选一，战斗篇偶数重二选一并显示本书前置法术简栏；包含图标、分类、配词、描述、全部要点。五重书按各自真实进度显示勾叉和禁用按钮，强化卡按元素主题选中、完整内容可滚动；选择仍仅预览。定位与验证见[右栏说明](docs/technique-enhancement-detail-layout.md)。原水系8术完整详情保持；其他六系奇数重完整法术详情留后续指定。覆盖下方“强化仅接水系”的旧状态。

五重强化条件（2026-10-21）：G→水→灵墨玄符录／玄水真解／寒脉流转经，按钮下方显示当前所看重数的修炼进度条件；未达标为红叉、“无法强化”且无悬浮反馈，达标为绿勾、“确认强化”。读取已有每书学习账本，不写预览为正式学习。直接检查`res://tests/technique_enhancement_conditions_preview.gd`；[记录与定位](docs/technique-enhancement-detail-layout.md#五重书学习条件与记录)。

状态首次生效（2026-10-21最新）：六种持续状态和驱散基础首次1秒，重伤1秒生效／第2秒减层；六项提前强化首次立即生效已接入。规则与21种状态生命周期见[核心01第1.77节](docs/01_核心定案_七系功法与战斗规则.md#status-onset-and-decay)。直接专项：`./tests/run_t01.ps1 -Script res://tests/status_onset_tests.gd`；本轮验证及旧测试／环境限制见PROJECT_PROGRESS顶部。

功法右栏（2026-10-21最新）：重启后G→水，五本全部强化已接入[二选一／三选一右栏](docs/technique-enhancement-detail-layout.md)，共23页／51项，含最新描述与核心要点。灵墨玄符录／玄水真解每重二选一，寒脉流转经每重三选一，均不显示前置法术；寒月凝冰诀／沧澜燃灵诀第2／4／6／8重保留前置法术简栏。完整强化卡可滚动，点卡或圆圈互斥勾选、按书／重数记忆预览；顶部进度和底部按钮固定，暂不提交强化或扣费。两本战斗功法奇数重仍显示原8术详情。水系强化直接检查为`res://tests/technique_water_enhancements_preview.gd`，纯视觉复查设`TECHNIQUE_ENHANCEMENT_VISUAL_ONLY=1`跳过输入；原法术静态专项`./tests/run_t01.ps1 -Script res://tests/technique_water_spell_details_preview.gd -Render`。覆盖下方旧接入范围。

右栏当前进度（2026-10-20最新）：寒月凝冰诀8个栏位顶部统一读取本书学习进度，不随查看重数改变；第3重额外显示玄冰枪详情。用户暂定的2重完成／第3重0/3600仅在该书未开始时作为预览，已有真实进度优先、不会改存档。该口径覆盖下方旧“按所看阶段”说明。纯布局验证设置`TECHNIQUE_DETAIL_VISUAL_ONLY=1`运行technique_spell_detail_preview，跳过鼠标检查。

玄冰枪右栏更新（2026-10-20）：G→水→寒月凝冰诀→第3重；按所看阶段显示2/8、第3重及修炼度3600，实际条件以绿勾／红叉显示。按钮默认黑底白字、悬浮金底黑字、按下缩小3%，当前仅反馈，不执行扣费学习。标签和诗句沿物品悬浮样式，覆盖下条旧黄色按钮说明。

玄冰枪右栏（2026-10-20最新）：F8停止后F5重启，G→水→寒月凝冰诀→点击第3重，查看新法术右栏。修炼度与重数读取实际状态；法术文案含26点水伤、6秒冷却、8灵力及筑基／200灵石／第3重完成条件。其他书、其他重数仍为空栏，黄色按钮暂为展示。定位记录见[右栏说明](docs/technique-spell-detail-layout.md)；直接预览`./tests/run_t01.ps1 -Script res://tests/technique_spell_detail_preview.gd -Render`。本条覆盖下方旧“G右栏全部清空”描述。

功法重数选中效果（2026-10-19）：F8停止后F5重启，按G打开功法页，点击中栏任意重数圆环或下方栏框，选中项会按所属元素主题发光，标题两端装饰完整高亮、连接线粗细保持。支持五重及八重布局、键盘焦点激活；查看未领悟重数不会学习技能或确认强化。右栏现已按用户要求清空，旧确认强化入口撤下。直接专项：`./tests/run_t01.ps1 -Script res://tests/technique_rank_selection_tests.gd -Render`，设置`TECHNIQUE_RANK_VISUAL_ONLY=1`仅检查静态渲染。

修炼成长（2026-10-19最新）：F8停止后F5重启，到青石镇修炼所或河湾瀑下静台，选模式与5／10／15天。进入进度页均等待点击“开始修炼”；功法／兼修须先选书，选书和调整阵盘不自动开始。首次进入赠导引石，请通过“阵盘调整”自行上阵。默认1倍、60模拟秒完成一日，暂停／结束保留不足一天的进度。倍速／灵石辅助／突破控制行和底部资源提示已移除；灵石辅助加成、扣费停用，旧辅助日不会继续扣费。修炼累计增量保留两位、显示一位，当前修为仅显示当前值；G右栏已清空待新设计，奇数重法术仍自动入袋。详见[运行接入](docs/cultivation-runtime-2026-10-19.md)。专项：`./tests/run_t01.ps1 -Script res://tests/cultivation_runtime_tests.gd`，`-Render`生成预览。

七系法术正式接入（2026-10-19最新）：**F8停止后F5重启，按I→功法→法术**查看56术并放入阵盘测试；书籍和法术同属功法，第二排可按类型或七系筛选。当前存档已补全部56术各1，功法仍0重、分支及修炼度保持。**法术不占储物袋容量，当前仍96/999**；分类数量正常显示，阵盘仍按1／2格占位。源WebP与透明框分层绘制，第7重14术使用新矩形图，法术卡背景与边框按1／3／5／7重对应凡／良／上／灵（2026-10-23修订）；选择本术强化后悬浮效果立即刷新。专项：`./tests/run_t01.ps1 -Script res://tests/spell_inventory_integration_tests.gd -Render`。

同日展示修订：法术移除重复重数、上阵与操作提示，首句为《书名》第X重；入阵图框铺满对应绿色占格区域，四角3px圆角。书籍标签顺序功法／书籍／X系／定位，法术为功法／法术／X系／占格。必要静态预览：`./tests/run_t01.ps1 -Script res://tests/spell_presentation_preview.gd -Render`，不运行鼠标或战斗模拟。

图框定位由[data/ui/spell_presentations.json](data/ui/spell_presentations.json)维护，同步工具[tools/sync_spell_presentations.py](tools/sync_spell_presentations.py)读取已认可的美术清单和简明介绍，不改图片像素。独立框及历史套图预览见[56术预览](output/imagegen/功法效果预览/seven-elements-spell-frames-handpaint-2026-10-19.html)。测试补发工具[tools/grant_test_combat_spells.gd](tools/grant_test_combat_spells.gd)默认只读，`--apply`才备份并写入，当前实档已有凭证，无需再次执行。

两格法术固定方向（2026-10-19）：data/cultivation_library.json中的14个第四术显式记录size，6个1×2、8个2×1；另外42术仍1×1。方向不可旋转、分支不改占格，表见核心01第1.73。直接检查：`./tests/run_t01.ps1 -Script res://tests/spell_board_footprint_tests.gd`，配合cultivation_combat_tests.gd；构建器tools/build_cultivation_library.py同步该表。新增14张手绘矩形底图见[统一预览](output/imagegen/功法效果预览/spell-board-rectangles-2026-10-19.html)，原正方形技能图保留；装饰框及阵盘纹理已绑定，见上条。

功法修习状态（2026-10-19最新）：所有原书不可进入阵盘，已学总纲／被动强化直接按各自条件生效；法术仍独立上阵。I中0重书无背景，重数背景按`data/ui/technique_mastery_backgrounds.json`切换；G左栏显示真实未领悟／重数。指定场所候选书及修炼度读写接口已接，正式收益／升级阈值和八重书玄品切换仍待定。全部页第二排草木／兽材／矿材／异材合为灵材。专项：`./tests/run_t01.ps1 -Script res://tests/book_mastery_rules_tests.gd`，加`-Render`可生成各重背景对照；规则以核心01第1.72为准。

功法物品与储物袋（2026-10-19）：F8后F5重启，按I→“器物”后的“功法”→“书籍”，展示35本；功法分类也可按金木水火土风雷筛选。悬浮袋内物品查看简洁封面、书名、功法／书籍／元素／定位标签、实际修习进度、诗句与简介；G页左侧书卡悬浮已按补充要求取消。当前真实存档已补各1本，袋内96/999，999为data/maps/storage_capacity.json中的临时上限。文案核对：`python tools/sync_technique_item_copy.py --check`；专项：`./tests/run_t01.ps1 -Script res://tests/inventory_cultivation_books_tests.gd`（加`-Render`静态预览）、tests/technique_item_tooltip_tests.gd。维护工具tools/grant_test_cultivation_books.gd默认只读，勿重复手工发放；已补凭证防重，不会在启动时自动补书。

七系下部展示（2026-10-19最新）：金水火土风雷30本已按技艺52a／总纲52b／状态53／战斗8接入各系底图、名称、重数及354张技能强化图，沿木系位置、金边圆角；七系共413张图齐全。31张旧技能名游戏素材已改名并同步引用，六系状态小图和小背景框也已按木系方式补齐。F8后F5重启，G选择对应系／书目查看。静态预览：`$env:TECHNIQUE_PROGRESS_ELEMENT = 'metal'`后运行`./tests/run_t01.ps1 -Script res://tests/technique_six_elements_progress_preview.gd -Render`，元素可换water／fire／earth／wind／thunder；结束可`Remove-Item Env:TECHNIQUE_PROGRESS_ELEMENT`。本轮仍为展示，不代表学习流程已接。

七系融合手绘素材齐套（2026-10-18最新）：最后雷系五本59张技能及强化源图完成，见[雷系统一预览／80px查看](output/imagegen/功法效果预览/thunder-arts-handpaint-2026-10-18.html)及[素材索引](output/imagegen/素材索引与记录/README.md)。沿木系认可风格，六系计划354／354完成，含木系共413张。雷系待审阅，本轮未接游戏；覆盖下方旧批次接续进度。

八重功法底图更新（2026-10-18最新）：青萝化生诀与万木生杀诀共用新版UI-wood-middown-8，现与52／53同尺寸、同中心；12个图标、圆环数字及名称／说明已按新图同步。F8后F5重启，G→木选择这两本查看。必要静态预览仍为`./tests/run_t01.ps1 -Script res://tests/technique_progress_heading_preview.gd -Render`。

风系融合手绘素材（2026-10-18最新）：五本59张技能及强化源图完成，见[统一预览／80px查看](output/imagegen/功法效果预览/wind-arts-handpaint-2026-10-18.html)及[素材索引](output/imagegen/素材索引与记录/README.md)。沿木系认可风格，本轮未接游戏。六系计划金水火土风295／354完成，余雷系59张，覆盖下方旧接续进度。

土系融合手绘素材（2026-10-18最新）：五本59张技能及强化源图完成，见[统一预览／80px查看](output/imagegen/功法效果预览/earth-arts-handpaint-2026-10-18.html)及[素材索引](output/imagegen/素材索引与记录/README.md)。沿木系认可风格，旧战斗源图保留，本轮未接游戏。六系计划金水火土236／354完成，余风雷118张，下一批风系，覆盖下方旧接续进度。

七系功法中栏上部（2026-10-18最新）：新增水火土风雷25本，上部35本现已齐套。F8后F5重启，按G选择对应系／书目，即显示各自标题、标签、诗句、完整来历、中央书图和右侧书法；排版沿木系。下部仍只有木系已接。必要静态预览：先设`$env:TECHNIQUE_PREVIEW_ELEMENT = 'water'`（可换fire／earth／wind／thunder），再运行`./tests/run_t01.ps1 -Script res://tests/technique_five_elements_overview_preview.gd -Render`；每批五本，结束可用`Remove-Item Env:TECHNIQUE_PREVIEW_ELEMENT`清除选择。

金系功法中栏上部（2026-10-18）：F8后F5重启，G→金，可查看五本各自标题、标签、诗句、完整来历、中央书图与右侧书法。使用UI-metal-*素材及《35本四栏文案》，布局沿木系；金系下部技能树尚未接入。必要静态预览：`./tests/run_t01.ps1 -Script res://tests/technique_metal_overview_preview.gd -Render`。

火系融合手绘素材（2026-10-18最新）：五本59张技能及强化源图完成，见[统一预览／80px查看](output/imagegen/功法效果预览/fire-arts-handpaint-2026-10-18.html)及[素材索引](output/imagegen/素材索引与记录/README.md)。沿木系认可风格，旧战斗源图保留，未接入游戏。六系计划金水火177／354已完成，下一批土系，覆盖下方旧接续进度。


水系融合手绘素材（2026-10-18最新）：五本59张技能及强化源图完成，见[统一预览／80px查看](output/imagegen/功法效果预览/water-arts-handpaint-2026-10-18.html)及[素材索引](output/imagegen/素材索引与记录/README.md)。沿木系认可风格，名称采用最新定稿；仅新增源素材，未接入游戏。六系计划已完成金水118／354张，下一批火系，覆盖下方旧接续进度。


功法分支名称（2026-10-18）：95项最新定稿与木系17项已写入[简明介绍](docs/七系功法简明介绍.md)及运行显示映射，旧逻辑键和存档保持。六系技能面板仍待接入；金系源素材清单／总览已用新名，图片路径不变。


金系融合手绘素材（2026-10-18）：沿木系新风格完成五本59张技能及强化源图，见[统一预览／80px查看](output/imagegen/功法效果预览/metal-arts-handpaint-2026-10-18.html)及[素材索引](output/imagegen/素材索引与记录/README.md)。只新增美术源图，未接入游戏；六系分批制作下一批为水系。


功法浏览记忆（2026-10-18）：重启后主动选择一本功法，即会记住最后查看的书；G重新打开、从储物袋切回以及重启读档都会恢复它并显示所属系。仅切换分类不会覆盖记忆，记录独立于人物学习状态。木系五张book已按可见图案在上边框与修行进度线之间垂直居中，书体大小／水平位置不变。

火土功法效果图源素材（2026-10-17）：赤阳真火诀／离火燎原诀／撼岳裂地诀／不动玄岳诀各12张，见[48张逐组预览](output/imagegen/功法效果预览/fire-earth-effects-2026-10-17.html)及[素材索引与提示词](output/imagegen/素材索引与记录/README.md)。均1254×1254无框满幅；本轮仅出图归档，未绑定游戏。

功法中栏上部（2026-10-18）：F8后F5重启，按G→木，五本功法均可查看各自标题／标签／完整诗句与来历、最新中央book及右侧书法。正文使用原生像素楷体、亮米白色和渐隐衬底；百兽／青木／枯荣下部已接五重框架，见下一条。当前只展示，学习／强化操作仍未接。必要静态预览：`./tests/run_t01.ps1 -Script res://tests/technique_wood_overview_preview.gd -Render`。

功法五重框架（2026-10-18）：枯荣使用middown-53（5×3），百兽使用middown-52a、青木使用middown-52b（5×2），旧52已移除。三张最新源图均1605×567，使用相同裁切与倍率，显示宽高一致、中心统一对齐下部四边容器；52／53首栏坐标均已更新，首栏图标坐标／尺寸与后续槽位已存入[定位说明](docs/technique-progress-art-layout.md)及technique_progress_art_52a／52b／53.json。百兽／青木各10张、枯荣15张独立图标已按资料顺序覆盖全部槽位，名称沿青萝第一重样式；青木前四重名称已扩为四字，枯荣第三至第五重缩为二至三字并单行显示，名称定稿见核心01第1.66节。 百兽／青木图标与名称已整体下移5px；枯荣名称下移，上方显示对应状态小图，联动技能并排显示两种状态。 三本的五个圆环已按青萝样式从左到右标注1～5。 枯荣全部状态底框上移2px；第1、2、4、5栏保持70×69，第3栏每对状态图缩小10%、间距减4px，共用居中拓宽至100×69的底框。必要静态预览：`./tests/run_t01.ps1 -Script res://tests/technique_choice_frames_preview.gd -Render`。

功法中栏下部（2026-10-18）：万木／青萝各12张最新效果图已刷新，显示自身图标及圆环数字、法术名、强化名与四字说明；用户允许两本共用更新后的空框。图标为1设计px金边、3设计px圆角，下部深黑蓝蒙版从分割线向下先慢后快淡出、左右羽化；名称用华为Regular，括号说明楷体。其余33本不显示这两本专用图文，切分类仍保留全局当前选书。当前只展示，未接学习／解锁／二选一操作。定位与文案绑定见[源坐标基准](docs/technique-progress-art-layout.md)。必要预览：`./tests/run_t01.ps1 -Script res://tests/technique_progress_heading_preview.gd -Render`，覆盖两书三分辨率，万木截图文件名带wanmu。

**功法选择（2026-10-17）：**七系共用一个当前选中书目。点击系标签只切左侧列表，原书保持选中与展示目标；只有主动点击另一本才换书，关闭再打开保持。后续取得第1本功法才开放整页，本轮暂保留G测试入口。直接验证`./tests/run_t01.ps1 -Script res://tests/technique_category_tests.gd`。

**功法简洁封面（2026-10-17）：**重新运行后按G，七系各5本均显示对应booksimple封面；书名下方只留青绿细框“已领悟”标签。稳定ID路径表为data/ui/technique_book_art.json，原分类／选择操作保持；正式学习账本仍待接。静态检查`./tests/run_t01.ps1 -Script res://tests/technique_category_tests.gd -Render`，各系预览artifacts/technique-covers-0～6.png。覆盖下方空图片槽与第一重的历史说明。

**七系美术素材（2026-10-17）：**[素材索引](output/imagegen/素材索引与记录/README.md)列出35本书的book／title／booksimple／label对应，按元素目录与UI英文命名整理，未选书籍图在独立backup目录。后续书法意象图遵循用户选定的[借春生模板](docs/calligraphy-art-template.md)。仅素材归档，游戏绑定状态见对应清单。

**储物袋容量与走跑（2026-10-16）：**储物袋改100种，仓库／袋内均显示实际计数。同种堆叠占1位；普通取出、购买、领取及阵盘退袋不能增加超额种类，已有超额保留并可存入仓库整理。战斗掉落允许超额入袋，但超过容量时所有地图只能走；整理至100种以内恢复正常，相邻一节点走、超过一段路线跑。F8后F5重启应用，当前测试存档已单次备份、重置7位NPC对话及相关对话线索、灵石64→164，未改物品、地图落点或日历。必要检查：`./tests/run_t01.ps1 -Script res://tests/storage_capacity_limits_tests.gd`及`./tests/run_t01.ps1 -Script res://tests/map_travel_tests.gd`，覆盖下方历史25／99及允许任意超额的说明。

**功法界面（2026-10-16）：**F8后F5重启，在游历地图按 **G** 打开，再按G／Esc或左上“返回游历”关闭。**I／G可直接互切阵盘储物袋／功法**；仓储也可按对应键切换，输入框内打字不会误切。左栏新增“功法典籍”图片标题，在原库存“属性加成”图片显示尺寸基础上等比放大三分之一，并在返回按钮与分类之间按指定区域居中；返回按钮与原库存同尺寸／位置。三栏高910，标准设计宽253.3333／1203.5／379.1667（最新再缩左栏20px、中栏向左补足，右栏12∶5），金色描边、整页底图、右上日期及顶部状态栏保持。切页暂停移动，最终关闭续行；从修炼阵盘调整进入时关闭回修炼页。标题下新增金木水火土风雷七个31px方形单选分类，19 号 HarmonyOS Sans SC Regular，「金」字用 #F7DC7D，选中框沿用系别主题色，无“全部”。分类专项`./tests/run_t01.ps1 -Script res://tests/technique_category_tests.gd`（加`-Render`只做静态预览）。七系各5本共35本目录已展示，点击可选中并保留各系选择；选中图片／未选中圆角框同尺寸，书名与领悟文字为白字左对齐、无属性标签及标签框底，左侧预留书籍图片接口。已领悟第一重仍为展示文案，正式学习状态与成长操作待接。实现见[界面说明](docs/map-inventory-design.md)，专项`./tests/run_t01.ps1 -Script res://tests/technique_screen_tests.gd`，`-Render`仅静态检查并输出2K预览。

**瀑下静台阶段2（2026-10-15）：**F8后F5重启无需清档，到达河湾N32→选择专注修为／专注功法／兼修并进及5／10／15天→进入修炼状态。左侧加号打开功法选择（当前为空）；阵盘调整打开现有储物袋，关闭返回修炼；暂停／继续、结束及右键／Esc可操作，嵌套弹窗优先关闭。天数读取游戏日期，不设现实倒计时；本轮没有自动推进游戏日或发放修炼收益，静置页面不会涨进度，修为和功法数据等待正式系统接入。专项`./tests/run_t01.ps1 -Script res://tests/cultivation_stage_two_tests.gd`，加`-Render`仅静态预览；阶段1专项仍保留，范围见[地图交互](docs/map-interaction-design.md)。

**食品与篝火（2026-10-15）：**清石客栈→吃食可购买九种食品，分酒水／主食／菜品／热汤，自动归储物袋“食物”。青石河湾林间篝火→点击“+”→选择菜品并确定→稍作歇脚；选择时不扣，休息成功才消耗1份，追加恢复且封顶。清茶／炒青菜的命中／闪避辅助从休息结束持续1游戏日，随存档保存；无需清档，未自动赠送食品。新UI与规则见[地图交互](docs/map-interaction-design.md)，必要专项`./tests/run_t01.ps1 -Script res://tests/food_rest_tests.gd`，`-Render`仅静态画面。

**佟晚棠交谈（2026-10-14）：**N13清石客栈已接两稿合并对话。欢迎最后一句后点击“点击开启话题”，再选择客栈近况／往来消息／闲聊；初始各两段可连续读，普通闲聊90日开放2段，已读查看历史。剧情段须满足实际事件与她的知情条件；保留当前两房型住宿及修为加成，吃食仍为空页。F8后F5重启即可，无需清档；[内容与接口](docs/tongwantang-dialogue-design.md)。专项`./tests/run_t01.ps1 -Script res://tests/tongwantang_dialogue_tests.gd`，加`-Render`检查四张静态2K画面，[验证结果](PROJECT_PROGRESS.md)。覆盖下方客栈交谈待接历史。

**客栈住宿（2026-10-14）：**N13清石客栈→住宿→选择普通／高级客房→办理住宿。每晚15／30灵石，耗1天、恢复三资源，并获修为收益+10%10天／+20%15天，战胜奖励也受益；新住宿替换旧加成，随存档保存，左栏同步且到期归零。缺钱不能住、满状态可住；交谈／吃食仍未接。必要专项`./tests/run_t01.ps1 -Script res://tests/inn_lodging_tests.gd`（可加`-Render`）、`inn_battle_bonus_tests.gd`；结果见[进度](PROJECT_PROGRESS.md)。覆盖下方住宿空页历史。

**青石镇客栈（2026-10-14）：**N13原酒馆现为客栈，站在节点点击打开；默认交谈，可切吃食／住宿，离开按钮／右键／Esc返回地图。三张底图与左侧场景已接、聊天头像预绑定，具体对话／吃食／住宿内容待后续，暂不收费、恢复或耗时。专项`./tests/run_t01.ps1 -Script res://tests/inn_tabs_tests.gd`，加`-Render`查看三页静态画面；实际验证见[进度](PROJECT_PROGRESS.md)。

**苏清禾定位更新（2026-10-14）：**已按中段入宗、后段长期同行整理[人物与剧情](docs/suqinghe-dialogue-design.md)。出发前伏笔进入原条件对话的新读分支，旧档已读／中断原文保留，不需清档；正式出发主线仍未接，普通游玩不会凭日期或测试修为自动看到此段。宗门重逢、正式入队与轮诊等尚待章节实施。直接专项`./tests/run_t01.ps1 -Script res://tests/suqinghe_positioning_tests.gd`，加`-Render`仅检查两张静态预览；本轮结果见[进度](PROJECT_PROGRESS.md)。

**六人关系补充（2026-10-14最新）：**五段新对话已进入清禾「医馆近况」后续及清禾／云舒「闲聊」。六人普通闲聊统一每90日开放2段，剧情按事件；清禾医馆初始四段结束后独立90日开放合作两段，可连续读。旧档原文、阅读进度和已开放段保留；旧档已聊完医馆初始内容的，从更新后首次访问日志开始计新批次。F8后F5重启，无需清档，新内容按后续周期出现。专项`./tests/run_t01.ps1 -Script res://tests/npc_relations_tests.gd`，加`-Render`检查四张新增对话预览；[规则](docs/01_核心定案_七系功法与战斗规则.md)、[验证](PROJECT_PROGRESS.md)。覆盖下方叶伯／清禾每日普通回访的历史描述。

**谢云舒交谈（2026-10-14）：**N01宗门铺三话题已接，第二稿覆盖第一稿；欢迎后点击开启商铺见闻／宗门修行／闲聊。初始各两段、八普通回访按90日2段开放，剧情按实际知情与证据，入宗后初见有独立介绍。“师弟”称呼跟随玩家姓氏。现有三页／三法器保持，F8后F5重启、无需清档；[内容与接口](docs/xieyunshu-dialogue-design.md)。专项`./tests/run_t01.ps1 -Script res://tests/xieyunshu_dialogue_tests.gd`，加`-Render`验证启动与4张2K画面，结果见最新进度。

**韩师傅交谈（2026-10-14）：**N23铁匠铺已接合并稿，欢迎末句后点击开启铁匠铺近况／器具心得／闲聊。初始各两段可连续读，普通闲聊每90日开放两段，材料后续独立90日；军旅与长墙须正式剧情条件，家事仍远期预留。原四页和买卖保留。F8后F5重启，无需清档；[合并内容与接口](docs/hantieshan-dialogue-design.md)。专项`./tests/run_t01.ps1 -Script res://tests/hantieshan_dialogue_tests.gd`，加`-Render`检查启动与4张静态2K画面，实际结果见最新进度。

**陆丹师交谈（2026-10-14）：**N12炼丹房已接陆怀真两份合并稿，欢迎后点击开启丹道与灵材／修行见闻／闲聊，各人物独立保存。初始各两段可连续读，普通闲聊每90日2段，珍材见闻独立90日开放，药材线索按实际取得的信息接话；正式修炼／救助／宗门调查内容按剧情事实开放。原丹药买卖保留、炼丹仍为空页。F8后F5重启、无需清档；[内容与接口](docs/luhuaizhen-dialogue-design.md)。专项`./tests/run_t01.ps1 -Script res://tests/luhuaizhen_dialogue_tests.gd`，加`-Render`输出4张静态2K画面；实际结果见最新进度。

**钱掌柜交谈（2026-10-14）：**N16青石商铺的交谈页已接钱万顺三个话题。欢迎最后一句后点击开启话题；已开放段落可连续读，普通回访每3个月开放2段，已读可回看。救援与首章内容按正式剧情标记开放，当前保留接口，不由日期／测试修为触发。F8后F5重启即可，无需清档。规则和接口见[钱万顺设计](docs/qianwanshun-dialogue-design.md)；专项`./tests/run_t01.ps1 -Script res://tests/qianwanshun_dialogue_tests.gd`，加`-Render`生成4张2K并检查必要页面交互。

**费用闲聊（2026-10-14）：**在药材铺悬停“学徒待遇”直到说明弹出，解锁叶伯「关于学徒买药」；在医馆成功诊治一次，解锁清禾「关于诊治收费」。返回交谈，完成欢迎并点击开启话题后，从原闲聊入口选择新内容，读完可回看、不占每日普通闲聊。旧档更新后触发即可，无需清档；F8后F5重启生效。直接专项`./tests/run_t01.ps1 -Script res://tests/npc_fee_chat_tests.gd`，加`-Render`包含本次悬浮／按钮行为与三张2K预览。

**药材铺学徒待遇（2026-10-14）：**当前四种药材购买享8折，单件价与整单价分别向上取整：原价6，买1件5、10件48。详情展示划线原价及绿色折后价，“学徒待遇”可悬浮查看说明；常用丹药待指定，其他商铺及出售无此折扣。五店余额数值前增加灵石图并下移对齐页签底边。专项`./tests/run_t01.ps1 -Script res://tests/shop_apprentice_discount_tests.gd`，`-Render`仅静态预览。

**人物欢迎操作更新（2026-10-13）：**叶松年与苏清禾讲完欢迎最后一句后，先显示“点击开启话题”；再点击一次才出现三个话题框与话题，也可按一次空格。切换买卖／诊治页保留开启状态。叶伯截图那句已改为“来，考你个简单的。”。F8后F5重启生效，无需清档；直接专项`./tests/run_t01.ps1 -Script res://tests/npc_topic_gate_tests.gd`，加`-Render`仅静态画面。

**苏清禾小修（2026-10-13最新）：**本轮欢迎及指定话题新稿已接齐，入宗后不会再用日常05；低气血首次回镇只替换欢迎，不自动诊治，重逢闲聊仍可继续。医馆话题完成恢复原名，再点查看历史。F8停止旧实例后F5重启即可使用，无需清档；已读内容仍为历史，中断进度自动迁移，想看修改可回看对应话题。入宗内容仍等待正式主线标记，不由测试境界解锁。专项`./tests/run_t01.ps1 -Script res://tests/suqinghe_revision_tests.gd`，加`-Render`仅静态2K；[当前设计](docs/suqinghe-dialogue-design.md)与最新进度记录实际验证范围。

**药材铺交谈（2026-10-13最新）：**站在N14点击药材铺，默认进入“交谈”，随后为购买／出售。叶松年使用新对话底图和头像，听完招呼后选择药铺近况／请教药理／闲聊；点击气泡区、继续或按空格逐句阅读，切话题／切买卖保留进度，读完可回看。两阶段稿已合并，含6回访闲聊和条件剧情；救助后的内容先留接口，当前赠玉不会解锁，入宗仍待正式标记。桥头水势观察须完整读完、清禾线索须听过说明后由辰宇转述。F8停止旧实例再F5即可体验，无需清档。专项`./tests/run_t01.ps1 -Script res://tests/yesongnian_dialogue_tests.gd`，加`-Render`只看静态2K；[内容与接口说明](docs/yesongnian-dialogue-design.md)。

**苏清禾回访问候（2026-10-13最新）：**已读完首次欢迎后，每次离开再进医馆会出现简短问候；普通页签切换不重复。气血／体力低于50%时优先关心伤势／疲倦；成功诊治后首次切回交谈另说一次。10条日常欢迎轮换，较亲近的06／08／10每4次安排1次；获得药材异常线索、读完入宗首次回镇长对话后启用相应阶段欢迎，并与日常交替。原话题／闲聊解锁／历史进度保留，不必清档；11处Emoji更新已接。专项`./tests/run_t01.ps1 -Script res://tests/npc_greeting_tests.gd`，加`-Render`确认静态画面。入宗主线仍须真实剧情标记，测试境界不自动解锁。

**医馆诊治（2026-10-14最新）：**进入医馆切换“诊治”，查看当前／诊后气血、预计恢复及底部分项费用。问诊费按缺失气血每20点1灵石向上取整，苏清禾“熟识照顾”免收问诊费、仅收5灵石药材耗材费；悬停标签查看说明。确认后回满气血、不耗时；满气血或灵石不足不可确认。其他医馆可独立配置收费。必要专项`./tests/run_t01.ps1 -Script res://tests/clinic_fee_layout_tests.gd`，加`-Render`只生成静态诊治页。原诊治事务检查clinic_treatment_tests保留，覆盖下方诊治空页说明。

**苏清禾交谈（2026-10-13最新）：**医馆交谈页点击“继续”逐句阅读，听完招呼后选择医馆近况／叶伯近况／闲聊；中途可换话题，进度随存档保留。完成话题再次点击查看记录，滚轮上下翻阅；新内容标“新”。首次闲聊3段，之后至少隔1游戏天或重要剧情变化的回访开放一段，8段普通闲聊读完后等剧情更新。未接主线的2段剧情仍锁定；诊治页仍空。姓名模板已留创建角色接口。专项`./tests/run_t01.ps1 -Script res://tests/npc_dialogue_tests.gd`，加`-Render`查看静态效果；覆盖下方交谈待接的旧状态。

**青石医馆（2026-10-13最新）：**站在N19医馆点击路牌打开，默认“交谈”，可切“诊治”；离开医馆／右键／Esc退出。专属场景、标题和介绍已接，话题正文及诊治规则待后续，当前不耗时、不扣费、不恢复资源。覆盖下方“医馆功能未接”的历史描述。专项`./tests/run_t01.ps1 -Script res://tests/clinic_dialog_tests.gd`，加`-Render`查看两页静态画面。

**草药／矿石现货（2026-10-13最新）：**药材铺药材页可购买止血草、青藤根、苦艾叶、溪露苔；铁匠铺矿石页可购买粗铁矿、赤铜矿。仍按经营范围收购实际随身材料，价格不变。五店名称与原位logo垂直居中，原图不改。覆盖下方药材购买空／铁匠无矿石现货描述；专项tests/shop_material_stock_preview.gd，加Render为五店静态画面。

**炼丹房位置更正（2026-10-13最新）：**红框原仓库N12现为炼丹房，蓝框N19恢复医馆；新增药材铺—医馆、铁匠铺—医馆两条双向路线。炼丹房到达后点击打开，交易／炼丹空页不变；医馆暂为地点，功能待后续。覆盖下方旧N19炼丹房位置。专项`./tests/run_t01.ps1 -Script res://tests/town_clinic_routes_tests.gd`，加`-Render`查看局部路线图。

**炼丹房／药材铺拆分（2026-10-13最新）：**红框N14药材铺只经营药材／诱饵；蓝框N19原医馆现为炼丹房，经营丹药／丹方，原3种丹药现货迁入，实际买卖沿用原价目。炼丹房使用liandanfang底图／boss场景，上方“购买／出售／炼丹”，第三页暂空，未做炼丹机制。到达后点击打开，离开／右键／Esc关闭；五处交易现已接入，覆盖下方旧四店分类。专项`./tests/run_t01.ps1 -Script res://tests/alchemy_shop_tests.gd`，加`-Render`为静态预览。

**药材铺／宗门商铺（2026-10-13最新）：**N14药材铺、蓝框N01宗门商铺均已接专属交易弹窗，站在节点点击打开，支持购买／出售、离开／右键／Esc退出。药材铺分类药材／丹药／丹方／诱饵，宗门商铺分类法器／符箓／阵盘／功法；当前分别保留3丹药／3法器现货，其余未配商品类别为空，出售按随身可售库存。红框N05现为修炼所，修炼内容待接；节点位置和路线不变。四店地图入口现全部接入，覆盖下方待接状态。专项`./tests/run_t01.ps1 -Script res://tests/herbalist_sect_shop_tests.gd`，加`-Render`生成静态2K预览。

**城镇交互／商品数量（2026-10-13最新）：**青石镇商铺、铁匠铺、自家等普通地点路过或到达不弹窗，站在地点点击打开；特定剧情仍可单独自动触发。商品卡单件隐藏×1，多件乘号缩小2号、数字左移3设计px。此条覆盖下方旧城镇自动触发说明。专项：shop_quantity_town_tests；Render仅静态数量预览。

**铁匠铺交易（2026-10-13）：**青石镇N23到达后点击打开专属铁匠铺弹窗，原地点击可重开；上方购买／出售／打造，经营分类为矿石／材料／暗器／器方。购买沿用飞针、柳叶镖两件现有目录；出售接实际矿石、兽材和暗器库存，价格／保护／保存规则与普通商铺一致。打造页可切换、内容暂空，离开／右键／Esc退出。使用新tiejiangpu底图与-boss左图。普通商铺仍为两模式；药材铺／宗门商铺入口待接，覆盖下方旧“其他三店”状态。专项`./tests/run_t01.ps1 -Script res://tests/blacksmith_shop_tests.gd`，加`-Render`只生成三模式2K预览。

**青石镇实际买卖（2026-10-12）：**N16普通商铺到达后点击打开弹窗，原地点击可重开，离开／Esc／右键退出；购买／出售均为武器／防具／食物／杂货四标签，每页8格。武器、防具货架各6下品＋2凡品，食物／杂货暂空。142项批准基准价已接data/shops/item_base_prices.json，买入150%向上、卖出50%向下取整；MapTradePricing.set_factors保留未来因数入口。出售按实际随身可售数量成交，收藏／上阵／仓库／关键任务物品受保护；物品与灵石一次保存，失败不部分生效，售空不自动选下一物。初始灵石仍0，另三店共用分类／价目与目录、地图入口待接。原价格工作簿保留历史首稿。详情见[地图交互](docs/map-interaction-design.md)与核心01第1.51；专项`./tests/run_t01.ps1 -Script res://tests/shop_transactions_tests.gd`，加`-Render`仅静态2K，输出artifacts/shop-sale-enabled.png与shop-priced-stock.png。

**刷新周期最新（2026-10-12）：**全部11处遭遇击败后20游戏天重生、5宝箱领取后40天重开，按游戏日历跨图／重启保留；旧仍等待的记录按原起点迁移一次，保留已耗天数，已开放地点保持开放。覆盖下方旧15／30天与测试重启重生说明。配置data/world/respawn_rules.json及各map_events，专项`./tests/run_t01.ps1 -Script res://tests/economy_respawn_tests.gd`；所有测试均用隔离存档。自动／手动用药机制未改。

**仓储操作侧栏（2026-10-12）：**选中一张物品卡，左侧显示名称／大类／品级与来源侧当前拥有数量；加减或输入转移数量（默认1），再按上方存入／取出。右键／拖拽仍整叠，全部按钮不受筛选影响。固定仓库／储物袋图标及方向／空间提示按真实数据更新，测试期容量不足也可转移。最近两条成功记录可分别撤销；物品已消耗、再次转走、上阵或正在使用时对应撤销暂不可用。退出仓储清空操作记录，但库存转移照常保存。本次专项：`./tests/run_t01.ps1 -Script res://tests/warehouse_sidebar_tests.gd`；加`-Render`只做静态预览`artifacts/warehouse-sidebar.png`。覆盖下方旧“上方单类按钮整叠”说明。

**本地特效预览室（2026-12-03）**　在项目根目录用 PowerShell 运行 `.\tools\spine-preview\start.ps1`。左侧可切换原始 Spine 库、141 套高级库和《口袋修仙 Demo》。口袋修仙按法术播放表整理，支持九宫格、翻页、分阶段播放和放大。服务启动后可[直接打开口袋修仙法术库](http://127.0.0.1:8765/?library=pocket)。配置与操作见[工具说明](tools/spine-preview/README.md)。

**自家仓库正式存取（2026-10-11最新）：**进入仓储后中栏为独立仓库、右栏为随身储物袋，两栏同布局、仓库独立底图。右键物品或拖到另一侧整叠转移；也可单击选中后按上方取出／存入，全部按钮忽略筛选处理该侧所有可转移物品，一次保存。当前使用的阵盘和已上阵物品不会被全部存入。仓库初始空，测试99种且允许超额，容量按实际种类统计，家中物品不随身。此条覆盖下方“中间留空／存取留后续”。配置data/maps/warehouses.json；基础检查`./tests/run_t01.ps1 -Script res://tests/warehouse_inventory_tests.gd`，本次按钮专项`./tests/run_t01.ps1 -Script res://tests/warehouse_actions_tests.gd`（隔离状态），`-Render`仅静态预览artifacts/warehouse-actions.png。

**青石镇自己家（2026-10-11）：**右上N03到达打开自家弹窗，休息把气血／体力／灵力补满并耗时1天，满状态也可休息。左“进入仓储”打开三栏界面：左侧与中间先留空、保留底图边框及返回操作，右侧为同一储物袋，可筛选、选中和看说明；仓库实际存取留后续。返回游历／Esc／I回地图；出入仓储不耗时、不改库存。配置data/map_events/qingshizhen_home_rest.json。`./tests/run_t01.ps1 -Script res://tests/home_rest_warehouse_tests.gd`检查实际交互与恢复（隔离存档）；加`-Render`仅生成artifacts/home-rest.png、home-warehouse.png静态2K预览。详情见[地图交互](docs/map-interaction-design.md)。

**统一日历（2026-10-11）：**仅休息及采药／采矿等明确耗时行为推进，闲置、移动、查看界面和战斗不扣天。默认“苍澜界·青鹿年·正月初一”，地图日期UI按后续要求隐藏，内部计时继续；一年360天、十二灵兽年一轮，纪年名称和起始值暂定可调。角色创建生日接口WorldCalendar.initial([月,日])已留。日期与六处既定15天怪物、五处30天宝箱刷新一起保存，跨图／重启保留；其他周期未定的点继续原测试恢复规则。配置data/world/calendar.json，规则见核心01第1.46和[地图交互](docs/map-interaction-design.md)。`./tests/run_t01.ps1 -Script res://tests/world_calendar_tests.gd`验证日期／事务／刷新，隔离存档；加`-Render`只输出2K静态预览artifacts/calendar-map.png。此条覆盖下方旧日历延期说明。

**青石河湾休息（2026-10-11）：**N05林间篝火／N13山道歇舍到达弹窗，室外／室内分别增加气血、体力、灵力上限的30%／50%，不超过上限。稍后再说／右键／Esc取消；休息点可复用，三项全满也允许休息，恢复量0。每次确认并保存成功后恢复、日期推进1天；取消或保存失败不扣天。资源本身目前仍仅随本次运行跨地图／战斗保留。配置data/map_events/qingshihewan_rest_n05／n13.json，规则见[地图交互](docs/map-interaction-design.md)和核心01第1.45／1.46。`./tests/run_t01.ps1 -Script res://tests/map_rest_tests.gd`检查恢复与相关交互（隔离存档）；加`-Render`只输出室内／外2K预览artifacts/rest-n13.png、rest-n05.png，不执行输入或恢复。

**宝箱两阶段弹窗（2026-10-10）：**五处到达先观察，点击“打开宝匣”进入新版开箱图／寻宝结果及两栏单选。圆圈勾和亮边标记选择，图框／浮影／标签跟随品级，显示各物品的简短叙述（115种已补齐，每条含标点不超过30字）；下方“收取 XX”随选择变名，沿用加粗仿宋与悬浮亮图黑字。三池40%武器＋防具、40%丹药／暗器、20%法器；本地图全部仅下品，两栏不同。稍后再说／右键／Esc退出并保留新版选项，重启不重抽；旧未领取选项首次打开时升级新规则。领取1件入袋后路牌消失，30天等待随存档保留，日历计时／再次开放留后续。文案与图片在data/map_events/qingshihewan_chest_nXX.json，池定义data/maps/chest_pools.json，规则见[地图交互](docs/map-interaction-design.md)。`./tests/run_t01.ps1 -Script res://tests/map_chest_tests.gd`检查交互与存档；加`-Render`只输出五处两阶段2K图，不执行鼠标／领取，截图artifacts/chest-observation-nXX.png、chest-choice-nXX.png。

**遭遇战界面**　左侧显示地点图，右侧列出敌人资料、战斗特色及可能掉落的材料。选中卡片后点击「绕行」或「迎战」执行。威压暂未开放，悬浮可查看对当前敌人的合格胜场。只有在战斗奖励发放前已高于敌方境界或小阶段的胜利才计数，同种敌人跨地点累计。[威压规则及示例](docs/map-interaction-design.md#遭遇威压胜场2026-12-02)

**采药美术更新（2026-10-09）：**河湾三处采药改用tanchuang-caiyao，左侧原尺寸内嵌框搭配止血草／苦艾叶／溪露苔各自场景图；字体／偏移参照采矿最新设置，收获短句两行。四张新图开启mipmap，采集按钮／数量／耗时与存档机制不变。配置仍在data/ui/gathering_options.json，静态预览用gathering_copy_audio_tests的`-Render`分支；青藤根未新增场景图或地图节点。

**采矿左侧图片补齐（2026-10-09）：**两处矿点已加入各自场景图及tanchuang-neiqianbiankuang原尺寸内嵌框，按指定左右边界及上下内边居中，三图均开启mipmap；覆盖下方首版左图暂空说明。只需重开弹窗即可查看。

**青石河湾采矿（2026-10-09）：**N19溪湾砂矿采粗铁矿，N22西崖矿隙采赤铜矿；到达弹新采矿框，先选择方式、再点对应采矿按钮，收下后入储物袋。两矿下品、单位块；三档1／2／3天对应1～2／2～3／3～4块，日历尚未接。取消／重启保留待领结果；已领取矿点测试期重启恢复。左侧场景图和边框暂空，六张正式按钮图已接，地点描述24号、收获短句固定两行。配置：`data/maps/minerals.json`、`data/ui/mining_options.json`，规则见核心01第1.43。必要检查：`./tests/run_t01.ps1 -Script res://tests/map_mining_tests.gd`，加`-Render`仅静态预览，不操作鼠标。

**按钮音效／采集文案（2026-10-09）：**所有原生UI按钮及子类由UiButtonAudio统一播放click.ogg；新增按钮无需逐个接音效，不要再额外调用click以免重叠。采药标题右侧展示25号楷体地点描述（标题半字号再减1），预计合计行已去掉，18号简短说明随方式变化并在下方留白垂直居中；四处文案在data/ui/gathering_options.json，祠后石隙尚未开放节点。必要检查`./tests/run_t01.ps1 -Script res://tests/gathering_copy_audio_tests.gd`，加`-Render`只作静态预览，不执行鼠标测试。

**草药采集（2026-10-08）：**地图N04林间草坡、N31山坡荒地、N36潮湿溪石到达自动弹采集框；选择方式，再点击亮按钮显示实际药材与数量，点击收下入袋。右键／Esc／稍后再说退出，待领结果会保存。领取后本次运行路牌消失，重启恢复；游戏日历尚未接。配置见`data/maps/herbs.json`、`data/ui/gathering_options.json`与三个gathering事件JSON，规则见核心01第1.40。直接检查：`./tests/run_t01.ps1 -Script res://tests/map_gathering_rewards_tests.gd`（隔离存档）及`map_gathering_dialog_tests.gd`。`scenes/maps/gathering_preview.tscn`按F6仍可独立看效果，不写正式库存；只静态出图可运行dialog测试并传用户参数`--render-only`。

**青石河湾逐步探索（2026-10-08）：**从真实抵达节点展开一层，未走邻点灰白、外围短路线灰白，走到后恢复原色并继续展开；路牌保留原色且随节点显隐。探索随库存存档保存，切图／重启保留；旧档从首次落点开始。青石镇暂不启用。专项：`./tests/run_t01.ps1 -Script res://tests/map_exploration_tests.gd`，可加`-Render`查看初始／展开画面，使用隔离存档；详见地图交互文档。

**四怪战场正式接入（2026-10-08）：**四张新图已按统一文件名对应，赤猪旧zhu图与.import已删除。青石河湾11处遭遇现全部开放，四怪可到达弹窗→开战→战斗开始；预览共用各自背景，岩雉预览顶端取景以保留头部。已做11节点检查、四怪真实转场／初次攻击及2K渲染，详情见最新进度。实际15游戏日计时仍待后续，旧祠未启用。

**旧祠四怪记录／猪心恢复（2026-10-08）：**猪心恢复首胜必掉、之后独立10%，沿用持久首胜凭证；普通四件25%不变。无名旧祠四怪18器官／12遭遇文案／九格布局／掉落资格及图片对应已存为[结构化记录](docs/sources/wuming-jiuci-enemies-2026-10-08.json)，尚未注册战斗内容或开放地图。灰蝠翼爪／蝠翼膜已纠正为huifuyizhua／fuyimo图，灰蛛丝／岩腹蛛丝也已补图，现18件图片全部对应；岩腹心囊改首胜必掉1件、之后独立10%，首胜与猪心分别记录。腐毒囊每次施加1层毒蚀，复用系统默认机制；其他未给数值明确留空。确认边界见核心01第1.38节，验证见最新进度。

**八怪头像／阵盘更新（2026-10-08）：**16张新图已接入data/ui/enemy_art.json，四个已存在敌人通过art_profile读取，另四怪仅注册美术／独立3×3盘。灰脊山狼对应文件shanjihuilang，名称与稳定ID不改。赤猪旧图及.import已删除；头像保持原显示尺寸，八盘独立标定并开启mipmap。战斗敌盘以原中心统一缩小10%（548→493.2设计px），玩家盘／头像状态栏不变。四怪专属战斗背景现已到齐并启用，11处遭遇均可到达触发。静态几何及2K渲染验证见最新进度。

**青石河湾四怪与11地点（2026-10-09最新）：**11处均为固定单种敌人，南湾沙洲改为灰脊山狼，其他保留原首次敌人，四怪基础值／器官／三条随机遭遇文案／奖励完整注册。三新怪物9张器官图、头像／阵盘／专属战场已齐；四怪及11处遭遇现全部启用，到达自动弹窗。原六处15游戏日重生配置保留，重生不换种；其他五处时长未定，实际日历未接，测试重启重生保持。河鼋开战护甲0；普通可掉材料独立25%各1件；兽心已恢复首胜必掉、之后独立10%（同种敌人共享首胜凭证）；小怪每胜修为3／历练1，赤猪5／2。详见[地图交互](docs/map-interaction-design.md)与最新进度。

**怪物资料与背景（2026-10-08）：**等级标签／类别／介绍／摘要／战斗底图统一到敌人主档presentation，动态摘要从实际状态读取，事件只配节点与现场信息。四怪分别使用battle-qingshihewan-shanjihuilang／qingkeheyuan／qinglingyanzhi／chisongliaozhu.webp；赤猪旧zhu图及.import已删除（test1也已在前次删除）；预览与战斗按敌人取图，其他敌人不会继承赤猪背景，未配图的旧测试敌人使用中性底色。同类怪物按事件ID独立击败／重生，未增加定时重生。详情见[地图交互](docs/map-interaction-design.md)，验证见最新进度。

**青石河湾宝箱：**当前两阶段界面、三类池及30天等待配置以文首2026-10-10说明为准，已替代10月7日的战斗奖励同款框与双按钮；节点和存档接口见[地图交互](docs/map-interaction-design.md)。

**战场抬头（2026-12-10）**　计时器底图在 2560×1440 下按源像素的 80% 居中显示，其他分辨率随战斗界面等比缩放。计时数字和「秒」字按字形可见范围对齐蓝色内框的垂直中心。暂停、半速、正常、倍速、设置五个方形按钮在计时器下方居中排列，边长与间距较初版各缩小 10%。半速按钮上方显示「0.5」，下方显示正常播放三角形一半宽高的小三角。战前显示左上 Logo 和中央对阵徽章，开战后两者同步在 0.5 秒内淡出。复盘显示复盘徽章。双方资源栏的数字和斜杠带深色细描边。定向预览用 `./tests/run_t01.ps1 -Script res://tests/battle_header_static_preview.gd -Render`。

**胜利流程（2026-11-12）：**按主角境界显示对应胜利图与50%黑色蒙版，0.5秒渐显后停留1.5秒，也可点击提前结束。随后获得物品框每行最多2张卡，可滚动，左侧“复盘”进入双方阵盘，右侧“离开”直接返回原地图。复盘界面的“离开战场”也直接退出。胜利音乐播放一遍后续播当前区域背景乐，返回地图时连续播放。直接检查 `./tests/run_t01.ps1 -Script res://tests/battle_victory_flow_tests.gd`与`victory_music_tests.gd`，前者可加`-Render`，使用隔离测试存档。

**战斗布局最新调整（2026-10-06）：**双方头像信息组上移5px（原生2K），状态图标每行最多8个。七套玩家阵盘按实际可见中心统一放大上提，替代旧固定方形适配；地图尺寸不变。道具CD圆圈靠占格角落，拖拽预览同步。必要检查／七盘渲染：`./tests/run_t01.ps1 -Script res://tests/battle_board_layout_preview.gd -Render`。

**普通行囊恢复（2026-10-06）：**下次启动在阵盘分类补回1个原3×3“普通行囊”，可按现有确认流程切换，原加成保留。卡片不再显示“使用中”；阵盘悬浮说明区留空待后续内容。化神阵盘中心放大10%，格位／物品同步。针对检查：`./tests/run_t01.ps1 -Script res://tests/board_bag_visual_tests.gd -Render`。

**阵盘操作最新调整（2026-10-06）：**地图储物袋中，把阵盘卡拖到当前阵盘，或右键阵盘卡，弹窗确认后更换；取消、右键、Esc或I可关闭弹窗，不改原阵盘。卡片显示“青岚 · 意境名”，标签为入门至化神等级及青岚宗。战斗中仍不可换盘。此条覆盖早期右键直接启用说明；直接检查`./tests/run_t01.ps1 -Script res://tests/board_change_dialog_tests.gd`，加`-Render`查看弹窗／卡片。

**境界最新调整（2026-10-06）：**主角现为化神，重启后地图／战斗同步，六张青岚宗阵盘均可使用，覆盖下方历史元婴描述。换盘只在地图进行，战斗场景（含准备／暂停）不能更换阵盘，普通物品置换保持。针对检查：`./tests/run_t01.ps1 -Script res://tests/player_rank_board_lock_tests.gd`。

**青岚宗阵盘（2026-10-06）：**下次启动自动一次性入库六张，在地图按I打开储物袋→阵盘分类→右键卡片启用。1～6需凡人至化神境界，当前元婴可用前五张；换盘保留原格位，放不下的退袋，选择自动随库存保存。战斗读取此选择，不在战斗内换盘。储物袋已改5列、卡宽／间距保持，左阵盘扩大，阵型UI及左栏七Buff行移除，四种方合为蓝图。此条覆盖下方旧六列／固定3×3／阵型入口描述。检查：`./tests/run_t01.ps1 -Script res://tests/qinglan_board_tests.gd -Render`；仅使用隔离存档，详见[接入说明](docs/qinglan-boards-2026-10-06.md)。

**新线程从这里开始（2026-09-24）：**[00｜当前进度与下一步](00_新线程必读_当前进度与下一步.md)。七系首版与全局1～121已归档，接下来按专题推进；设计尚未整体接入游戏。

| 核心文档 | 用途 |
| --- | --- |
| [01｜七系功法与战斗规则](docs/01_核心定案_七系功法与战斗规则.md) | 当前规则、答复及更正的唯一正文 |
| [02｜后续设计任务](docs/02_专题路线图_后续设计任务.md) | 八个专题的状态、第一步与交付物 |
| [03｜按任务查阅](docs/03_文档导航_按任务查阅.md) | 原方案、地图、界面和代码阅读入口 |

**想先看懂七系功法：**读[七系功法简明介绍](docs/七系功法简明介绍.md)，比较七系与35本功法的用途，并按重数查看境界门槛、56个法术和357个候选分支的简要效果。

**功法修订（2026-10-15）：**疾羽改为仅冷却－25%（3秒／4灵力），风锋取得主动风攻命中＋10点，灵行保留闪避／追击各＋10点，雷罡保留。连携未实现分支仅可预览、允许待选继续升重，当前无重选；书术收益标识和状态释义已更新。青石商铺新上架木纹冠／水纹衣／雷纹弓，原清风印保留，现武器9件／防具10件、每页8格，价格沿用原表。规则与实现见[书术清单文首](docs/t01_书术与控制实施清单_2026-09-29.md)，正式修为成长和功法选择页面仍待后续接入。

协作要求见[AGENTS](AGENTS.md)，逐次验证与历史见[PROJECT_PROGRESS](PROJECT_PROGRESS.md)。原英文路径仍保留跳转；下方历次说明中的“当前／最新／下一题”有日期范围，七系规则以01、当前任务以00和最新进度为准。运行方式继续查本README对应章节。

**T01当前实现（2026-09-29，图片状态更新至10-09）：**115件已接入真实玩家库存及当前物品效果，旧10件ID／图片保留；115件普通道具图片已全部接齐（下品27、凡品武器27／护具28／法器18／丹药10／暗器5）。v2一次性补发和消耗持久化已接。现有实际库存115种、116件，原额外温玉佩保留。首批共享状态、费用、命中／共鸣、甲盾、控制和基础联动已验，详细结果见[实施清单](docs/t01_实施清单_2026-09-29.md)与[验证记录](docs/sources/t01_实施验证_2026-09-29.json)。

F5地图按I查看／上阵，关闭I保存；停止地图运行后打开`scenes/main/main.tscn`按F6，开始战斗，查看状态区和“战斗记录”。丹药／暗器单叠10，同具体物品限一叠／一格，可自选数量。基础气血／体力／灵力50／50／50，既有阵盘与随从加成另计；灵力50仅作测试配置。

**书术与控制第二批：**35书／56术已注册，学习账本、已定非连携本体／总纲／专精、剑幕返剑／来源灵盾、手自动／预备式、禁用沉默扰乱与CD干预已接。实际范围及未做部分见[第二批清单](docs/t01_书术与控制实施清单_2026-09-29.md)与[验证记录](docs/sources/t01_书术与控制验证_2026-09-29.json)，稳定ID见[映射](docs/t01_书术映射_2026-09-29.md)。七技艺书仅注册与学习；连携整模块、成长进度、生产投放、完整学习／模式界面和跨战流程仍后续。

[T01交接](docs/t01_词典到游戏实施交接说明_2026-09-29.md)和[实施交接04](docs/04_战斗机制实施交接_规则衔接与验收.md)保留实施前快照；共鸣按04修订的结丹开放，最新答复按核心01第1.21～1.22节。八份工作簿本轮未改，27下品r1／88凡品参数仍待平衡。

### 独立观察书术

打开`scenes/main/cultivation_preview.tscn`，选择GameManager节点，在检查器修改`preview_spell_id`与可选`preview_branch`，按F6运行。默认庚锋剑；例如`base.spell.metal_03`＋`返剑`观察剑幕，`base.spell.metal_07`＋`返锋`观察兵甲化元转伤。也可从终端启动：

```powershell
& 'E:\games\Godot_v4.7.2-stable_win64.exe' --path . res://scenes/main/cultivation_preview.tscn -- --preview-spell=base.spell.water_02 --preview-branch=裂冰
```

场景临时习得所选法术所需重数，主角阵盘放入法术和青石短剑。点击开始后可查看状态与战斗记录，悬浮法术可查看当前分支。预览使用独立的 3×3 阵盘和基础 50／50／50 资源。观察守岳式时，木桩在法术待发后以短剑打出一次可抵挡的暴击。

正式学习账本随工作档写入 `learning`。旧档缺少该字段时可从同路径的 `.cultivation.json` 迁移。地图功法页的「设为主修功法」会保存选择；强化页的选项和「确认强化」用于预览，正式选支仍由学习命令处理。[强化页交互与学习记录](docs/technique-enhancement-detail-layout.md)

以下历次设计说明保留当时范围，不能据历史“游戏未改”撤销上述实现。

**T01词典06／07联合复核（2026-09-27）：**四处边界与字段澄清已写回原文件，06补102章节跳转；两组交叉场景留实际资产确认。06现58案例，07现41案例，见[联合修订记录](docs/t01-06与07_联合复核修订记录_2026-09-27.md)。01～05及游戏未改，未重新验收其设计或实现；未自动启动08。

**T01获取与投放词典（2026-09-27）：**[t01-07](output/spreadsheet/t01-07-物品获取与投放规则词典-260928.xlsx)已编为24表框架审校稿，17项审查直接合入，120章节可追溯；奖励、唯一、交付、升品与完整获取链已分清。建议和具体掉率、价格、刷新等保留待配置，详见[编制记录](docs/t01-07-物品获取与投放规则词典_编制与审校记录_2026-09-27.md)；前六词典与游戏未改。

**T01套装与联动词典（2026-09-27）：**[t01-06](output/spreadsheet/t01-06-套装与联动器具词典-260928.xlsx)已按两批正文和第3份审查编为21表框架审校稿；风雷翅按单件仙品候选补空间规格与01～05局部同步。建议默认及CD、费用、控制等专项仍待定，详见[编制记录](docs/t01-06-套装与联动器具词典_编制与审校记录_2026-09-27.md)；没有修改游戏。

**T01三词典复核（2026-09-27）：**03～05已按朋友反馈完成六项修订，原名文件保持；[逐项修订与成品结果示例](docs/t01-03至05_朋友反馈逐项修订_2026-09-27.md)说明当前迁移状态、公式保护及新确认的混合升品规则。05现73字段／45文本案例；文档修订不等于游戏实现。

**T01材料与锻造词典（2026-09-27）：**[t01-05-材料与锻造词典](output/spreadsheet/t01-05-材料与锻造词典-260928.xlsx)已按新版三批和第4批覆盖审查编为23表。六类可按合法条目升品，归胚／改铸整体取消；Q01保留升品原方向、Q02复合部件退出首版已确认。04同步补入头具形态。来源、实际验证与未决边界见[编制记录](docs/t01-05-材料与锻造词典_编制与审校记录_2026-09-27.md)；未实现游戏生产。

**T01器具规格词典（2026-09-26）：**[t01-04-器具类别与规格词典](output/spreadsheet/t01-04-器具类别与规格词典-260928.xlsx)共16表，按两批新版与第三份审查编制。四攻击类型及SPELL效率110%／100%／100%／90%、九器型、防具聚合与护甲换装见核心01第1.10节；[编制记录](docs/t01-04-器具类别与规格词典_编制与审校记录_2026-09-26.md)列未决与迁移状态。法术型攻击相关已回填前三Excel、七系正文及战斗／装备总纲，见[同步记录](docs/t01-04-法术型攻击跨资料同步记录_2026-09-26.md)；第三份审查的其余明确文档修正也已补齐，见[18项闭环核对](docs/t01-04-第三份审查逐项闭环核对_2026-09-26.md)；游戏未改。

**T01品级权限词典（2026-09-26）：**[t01-03-品级机制权限矩阵](output/spreadsheet/t01-03-品级机制权限矩阵-260928.xlsx)已按三批讨论和第四份复查编制，共14表、103能力。给另一武器临时赋固定元素从上品常规开放；灵品实质联动、仙品六项标准与逐条修正见[编制记录](docs/t01-03-品级机制权限矩阵_编制与审校记录_2026-09-26.md)。本轮仅设计资料，未改前两份词典或游戏。

**T01词典审校修订（2026-09-25）：**[t01-02状态与器具控制词典](output/spreadsheet/t01-02-状态与器具控制词典-260928.xlsx)现16表；[t01-01器具机制词典](output/spreadsheet/t01-01-器具机制词典-260928.xlsx)现14表，相关条目同步。Debuff按施加者上限；蓄势全局撤销；扰乱使敌方全阵盘道具入阵／轮转CD及法术CD倒数速度降低25%、持续8秒，重施刷新8秒且幅度不叠加；冻结／禁用期间受控道具与沉默期间受控法术均不记录／补记自身计数事件；禁用只管敌全盘道具3秒、沉默只管敌全盘法术3秒，同种重施刷新3秒，合法提前解除或最终自然到期当刻各自重开一次完整CD。详见[审校记录](docs/t01-02-状态与器具控制词典_审校记录_2026-09-25.md)及核心01第1.8节。设计尚未实现游戏。

**T01机制词典审校记录（2026-09-25）：**[打开独立Excel](output/spreadsheet/t01-01-器具机制词典-260928.xlsx)。版本为“v1.0审校稿”，二次审校已直接合入M01～M10及总则，现14表；按规则状态与条目有效性分别区分。原文历史与[审校记录](docs/T01_机制词典_二次审校记录_2026-09-25.md)可追溯。整个T01及T08实际验证仍有后续，未接入游戏。

**七系讨论最新入口（2026-09-24）：**七系56术未强化初学值和既有分支首版参数已逐题确认；全局待确认事项与新一轮逐题顺序见[七系功法复盘与待确认清单](docs/seven-elements-review-2026-09-23.md)第5节。后续规则先集中更新主清单，待用户最终确认后再补回原七系方案；下方旧摘要保留历史，不覆盖主清单最新答复。本轮未改原属性正文或游戏程序。

**最新逐项讨论（2026-09-23）：**用户对七系清单第3节的15项已作新回复，已结合全部15项复核主清单第3节，按已定／未定／需解释／以后设计分别记录。最新决定与处理进度见[机制边界逐项处理](docs/seven-elements-boundary-followup-2026-09-23.md)，冲突时优先于下方上一轮摘要；本轮先确定护盾总吸收及生成先后扣除，特殊盾仅保留一种类型：雷盾同类可叠层，剑幕与全部雷盾相互替换，雷盾被替换仍触发麻痹，剑幕替换不据此触发返剑；次数与其他监听见主清单第3节。

**七系复盘确认与待填数据（2026-09-23）：**见[现行清单](docs/seven-elements-review-2026-09-23.md)：第1节为用户已确认规则，第3节为剩余机制边界，第4／5节为分系和全局待填数值。土风增量强化、总纲上阵／专精常驻、法术唯一／丹药整本重置、全部手自动与待发支付、追击基数、雷击最高值及水雷控制衔接均已写回。雷盾按层记录，每层等效10内鸣；整次共用60%额度、逐层扣除，每破一层麻痹，全部耗尽后下一击才启用30%灵盾。剑幕30值／40%吸收，护主50，返剑15金伤。本次只更改设计文档，尚未接入游戏。

当前原型测试主角为**元婴**，最高可使用**玄品**物品；仙品显示“？”及单层无法参透说明，暂不可装备使用。六境界对应上限为凡品／良品／上品／灵品／玄品／仙品；新增道具须显式填写quality，现有115件地图道具为27下品／88凡品。详见[境界与物品品级限制](docs/map-inventory-design.md)。以上是现有原型行为；2026-09-26的t01-03设计中，仙品改按每个成长阶段的使用条件，本轮未调整原型统一化神门槛。

Godot 4.7.2 / GDScript / Mobile Renderer。F5恢复存档中的最后地图与已到达节点，无位置记录时进入 **青石河湾**；移动到最右侧EastExit自动弹窗，确认即可前往青石镇西南桥头N25；移动到N25自动询问返回河湾EastExit。右键、Escape或取消按钮留在原地；初始出生／读档／切图落脚不自动询问返程，停留时仍可点击出口重开。青石镇仍可独立F6预览，另保留V0.10单阵盘战斗。

接手先读 [项目开发进度](PROJECT_PROGRESS.md) 和 [工程规则](AGENTS.md)。新玩法有歧义先与用户确认，再修改。

新线程开始处理本项目任务时，按AGENTS置顶规则自动读取进度、[启动文档索引](docs/project-startup.md)与本轮相关设计，再核对实际代码和Git状态；不需要用户每次重复提醒。

**后续装备／功法开发核心参考（2026-09-21）：**[武器、防具、法器与功法／法术机制总纲](docs/equipment-cultivation-framework-2026-09-21.md)及[31节原文归档](docs/sources/equipment-cultivation-framework-input-2026-09-21.txt)。按八大机制组织装备，采用数值／机制／阵盘规则三向成长，明确灵根→功法→法术／武技→连携、独立CD、主动施法及高阶器具连携。具体装备数值以后设计；原文“稀品”与现“灵品”差异已标注。这是目标架构记录，本次没有实现新玩法。

**金系功法正式第一版（2026-09-22）：**[金系整体设计方案](docs/metal-cultivation-design-2026-09-22.md)单独记录金系定位、反锋／锋痕／流血、装备语言、五本功法、8个独立战斗法术、大庚剑阵和主要Build。它是后续六系的第一份完整度样板；六系不机械复制金系，但应达到功法职责清晰、法术不重复并与状态和装备连成生态的标准。当前仅为设计基线，尚未接入游戏。

**木系功法正式第一版（2026-09-22）：**[木系整体设计方案](docs/wood-cultivation-design-2026-09-22.md)单独记录“生／蚀／缚”定位、五本功法、8个战斗法术、御兽、装备语言和主要Build；已合并主契及三本功法各重／分支的最终名称修订。五本功法书名与8个法术名全部保留。当前仅为内容设计基线，尚未接入游戏。现行设计统一使用“连携”术语，历史原文归档保持原貌。

**水系功法正式第一版（2026-09-22）：**[水系整体设计方案](docs/water-cultivation-design-2026-09-22.md)单独记录“流／寒／耗／封”定位、五本功法、8个战斗法术、制符边界、装备语言和主要Build。寒霜基础每层冻结0.5秒，必须由成功命中的主动水攻触发，并采用先施加后触发；一般攻击事件最多触发1层，高级法术可明确多层例外。归墟按现有资源缺失比例追加、总伤最高2倍，回澜按实际追加伤害和自身资源剩余比例分配恢复，超过上限的恢复作废。当前仅为设计基线，尚未接入游戏。

**火系功法正式第一版（2026-09-22）：**[火系整体设计方案](docs/fire-cultivation-design-2026-09-22.md)单独记录“蓄／灼／熔／爆”定位、五本功法、8个战斗法术、炼丹、爆燃／熔爆和主要Build。正式资源名为灵盾，基础吸收30%，实际吸收受当前灵盾值限制，法器可提高吸收率上限及实际吸收率；破甲不能绕过灵盾／雷盾，只处理防护规则后进入护甲阶段的剩余火伤；灼骨只强化进入生命层的灼烧。当前仅为设计基线，尚未接入游戏。

**土系功法正式第一版（2026-09-22）：**[土系整体设计方案](docs/earth-cultivation-design-2026-09-22.md)单独记录“稳／重／震／压”定位、五本功法、8个战斗法术、勘脉采矿、预备式、疲惫正常暴击路线、破岳必暴路线、镇脉截断与玄岳反震。破岳式不读取或消耗疲惫，但仍属于真实暴击事件；重伤生效后追加层数不重启2秒等待；镇脉诀可使资源不足的本次发动失败并重开CD。当前仅为内容设计基线，尚未接入游戏。

**风系功法正式第一版（2026-09-22）：**[风系整体设计方案](docs/wind-cultivation-design-2026-09-22.md)单独记录“灵／准／追／扰”定位、五本功法、8个战斗法术、探索追踪、穿刺攻伐、闪避／追击统一事件、驱散和CD干预。轻灵／听风步及失衡／追风式各自判定独立但共享最终事件；驱散可随机拆除包括轻灵在内的七属性Buff；自动CD干预按阵盘逐行扫描首个合法目标。当前仅为内容设计基线，尚未接入游戏。

**雷系功法正式第一版（2026-09-22）：**[雷系整体设计方案](docs/thunder-cultivation-design-2026-09-22.md)单独记录“蓄／引／连／镇”定位、五本功法、8个战斗法术、阵法技艺、雷盾防反、雷印／连环输出及麻痹控制。灵盾基础吸收率按2026-09-23修订为30%，雷盾基础吸收60%；破盾麻痹必中，普通麻痹重复施加刷新到至少1秒。雷印须由成功命中并实际造成雷伤的主动攻击引爆，单纯加雷印不引雷，双霆引印可明确突破为一次2次雷击。当前仅为内容设计基线，尚未接入游戏。

**最新状态设计（2026-09-22）：**[七属性状态扩展与修订](docs/combat-status-design-2026-09-22.md)及[统计说明表](docs/buff-debuff-reference-2026-09-22.md)确定7种Buff＋14种Debuff，共21种；新增7种与旧7种Debuff并存。四种成功后半数消耗至少1层，润脉／枯脉统一单次50%单向转移、余量作废且不反向递归；1秒麻痹跳过发动、寒霜暂停全阵盘CD、抵消时间顺序、共鸣合计及独立上限均已记录。本轮仅更新设计文档，生产关键词仍登记原14种，不能视为21状态全部实现。

**战斗状态与结算基础设计（2026-09-18）：**见[总设计](docs/combat-system-design-2026-09-18.md)及[用户总纲原文](docs/sources/combat-design-input-2026-09-18.md)。独立生命周期、攻击前快照、纯武器追击和派生伤害防递归继续保留；旧单一雷盾池已被9月23日逐层雷盾替换；原14种、四种成功后清空和2秒暂停麻痹等冲突内容已由9月22日状态设计覆盖。法术连携窗口暂定2秒，数值与结算边界单列。实际接入范围查文首后续修订和PROJECT_PROGRESS；历史版本、原文及序章试算保留。

## 运行

素材清理补充（2026-12-02）：当前战斗标题使用`UI-battle-logo.webp`，阵型创建入口位于侧栏五按钮区、使用`UI-chuwudai-left-5buttons.webp`；下方早期说明中的title／title-zhenxing已退役删除。无源.import残留已清零，确认／奖励框直接初始化现行medium／small图，阵盘确认仍用tiny；[本轮记录与验证范围](docs/sources/legacy-tail-cleanup-20261202.json)。

阵型底图更正（2026-12-02）：在用`UI-chuwudai-left-zhenxing.webp`与.import已从Git恢复，旧带题字`-tanchuang`版本已删除；[8项专项与1080p实际弹窗验证](docs/sources/formation-background-recovery-20261202.json)。16份旧祠Atlas已清理，当前地图仍用map-quyu整图及独立地点插图；用户指定预留素材从清理候选排除。

**储物袋卡片／物品说明（2026-10-11）：**图片区为正方形、名称条接在下方。单击选中，按住移动后拖拽；右键装备／换盘与左上上阵数量不变。选中卡悬停说明驻留，框外左／右键关闭；核心正文悬停某关键词才展开该词的单条释义。地图与战斗共用；规则和实现见[储物袋设计](docs/map-inventory-design.md)文首。直接交互检查：`./tests/run_t01.ps1 -Script res://tests/item_selection_tooltip_tests.gd`（headless隔离鼠标、内存库存）；静态画面：`./tests/run_t01.ps1 -Script res://tests/square_inventory_card_preview.gd -Render`。此条覆盖下方旧全词义常驻展示。

**青岚宗阵盘加成（2026-10-07）：**六盘均有实际三资源上限与指定状态容量加成，数值见[核心定案01第1.34](docs/01_核心定案_七系功法与战斗规则.md)。木／风／土Buff分别对应生机／轻灵／坚韧；风Debuff的失衡、驱散各自增加施加上限。状态悬浮显示最终容量和阵盘来源。换低加成盘，自身超量Buff立即截断，敌方已有Debuff保留；后续新增按施加者新上限计算，换盘不会补满资源。

**战斗阵盘更换（2026-11-10更新）：**战前准备或战斗暂停后打开“置换”，右键储物袋阵盘卡，或拖到己方阵盘范围，确认后更换。留下的道具保留格位与冷却，放不下整件退袋；未用完且不能取回的丹药若会溢出则提示拒绝。换盘不补资源，境界门槛继续生效，运行中须先暂停。战斗置换成功后，所选阵盘及道具格位保存为最新配置，返回地图及下次战斗沿用；不自动覆盖单独命名的阵型记录。覆盖旧战斗禁止换盘说明。

**默认显示（2026-09-30，原生2K基准）：**启动采用全屏，跟随显示器原生分辨率；根逻辑画布、窗口尺寸预设均为2560×1440，当前2K屏实测输出同为2560×1440。`canvas_items`按实际输出像素绘制，`keep`保持16∶9；非16∶9屏幕留黑边，HiDPI开启。Head、储物袋及战斗等现有界面保留1920设计坐标按比例排布，文字随显示尺寸重新栅格化；物品悬浮说明改用2K整数像素尺寸，在2K下以1∶1纹理合成，修复原弹出层二次采样发虚。地图、储物袋、弹窗和战斗界面保持原有相对尺寸。Godot内F8停止旧运行后重新F5生效；旧导出包需重新导出。玩家自选分辨率及窗口／全屏选项留待设置菜单实现，当前齿轮仍是占位入口。

**状态设计后续确认（2026-09-22）：**[最新规则](docs/combat-status-design-2026-09-22.md)已补齐流血共同刷新5秒、缠绕／连环触发减层、重伤延迟2秒生效后逐秒减层、雷印每次雷攻消耗10层且最多引雷一次、驱散余层5秒与新增触发、独立追击率和派生伤害默认限制。灵盾基础吸收30%，实际吸收min（当前灵盾值，伤害×吸收率），法器可提高吸收率；破甲先经护盾类规则再计算进入护甲阶段的剩余火伤。资源统一支持1位小数，状态层数为整数；这是设计记录，未改战斗程序。后续在21状态基础上进入装备、法器、功法和法术设计。

**剧情与领取（2026-09-21）：**只有显式配置 `trigger=arrival` 的剧情推进节点会在到达时自动触发，包括路线途中经过；剧情结束继续原路线。其他非剧情事件默认 `trigger=click`，到达或经过均不触发，玩家停在该点后再次点击同一路径节点才会启动。N20青岚宗弟子说“那这个先借你”后，推进会出现“获得物品”温玉佩卡片，点击白色黑体“收下”按钮才加入储物袋并播放拿取音效，随后继续对话。当前测试阶段每次重启都会再次显示温玉佩领取框；点击“收下”时，储物袋内已有2件及以上则不增发，0／1件则新增1件（阵盘不计入），继续剧情。原物品与领取记录保留，事件reward的`test_replay_on_restart`关闭后恢复一次性奖励规则。储物袋单件不显示数量，多件显示×N。详见[当前剧情规则](docs/map-interaction-design.md)，覆盖下文旧操作说明。

**地图主角动画（2026-09-20）：**已换为新站立16帧、行走26帧、跑步16帧精灵表，逐行连续循环；行走最后4个空白格不播放。保留原移动速度与走跑规则，详见[当前玩家动画配置](docs/map-player-design.md)。F8停止旧预览后F5查看。

**属性加成栏：**灵力下依次显示护甲／护盾、分隔线和反锋／生机／润脉／附炎／坚韧／轻灵／雷蕴，悬浮图标查看说明。数值汇总已配置的境界、阵盘与盘内道具常驻加成，护甲统计防具上限加成，未配置为+0；全部分类页同时展开全部17个二级按钮。

**储物袋分类：**全部／收藏／器物／消耗／灵材／蓝图／关键／杂物。器物、消耗、灵材、蓝图各有对应二级；消耗类使用“掷具”，蓝图类不设“阵图”。关键／杂物无二级；切换一级清除原二级选择，再点已选二级可取消细分。当前115件包含武器、防具、法器、丹药和暗器，详见[最新分类表](docs/map-inventory-design.md)。

**物理倍率与毒蚀已接入：**斩击对无甲120%、穿刺对轻甲120%、钝击对重甲120%；斩击／穿刺对重甲80%，其余上述物理组合100%。伤害、气血和护甲保留小数。毒蚀首次第2秒跳伤，此后每秒按层数直接扣血并减1层，追加层数不重置计时，消毒散可清除和免疫；怪物施毒配置留待后续。详见[当前规则与简洁关键词](docs/combat-damage-toxin-2026-09-19.md)。

**物品悬浮说明（2026-09-30，原生2K尺寸）：**地图与战斗共用720px说明框，现有45个关键词已按用户审阅色卡接入，包含全部21状态及12个新增防护／控制／战斗词。关键词统一加粗宋体，四伤害类型为白色；三资源词使用顶部状态栏数值文字色，词前加入同字号原图标，图标左右各留一个40%字号的窄空格并保持与资源词同行。冷却与发动效果块置于首段，缠绕等状态解释移入下方“关键词含义”；下方释义内部也高亮，但不递归增加条目。四伤害类型／命中／冷却／消耗／三资源不附独立词义，毒蚀免疫及XX上限仍只识别基础词。普通正文及词义解释使用与储物袋物品名称相同的微软雅黑常规体；当前原生字号为普通正文29px、上层关键词31px、释义24px、宋体标题40px、分类标签21px，硬回车间距11px。分类标签统一普通字体与#A7B8C5，原悬浮操作保持。完整词表、色值和配置入口见[说明排版与关键词](docs/map-inventory-design.md)。

**115件道具：**旧10件保留身份与图片，数值更新为08当前分类正文；27件下品、27件凡品武器及28件凡品护具已补齐图片，其余33件空图可查看与使用。27下品／88凡品均已逐件验证激活或被动来源；丹药首瓶检查条件后开局可用，实际服用消耗一瓶、再进入CD。持续恢复按2／4／6秒结算，耗尽腾格后既有药效仍继续。详细数量和当前参数可悬浮查看。

**青石镇独立预览：**打开`scenes/maps/qingshizhen.tscn`后按F6。 使用`assets/map-quyu-qingshizhen.webp`原底图，参考`map-qingshizhen-route.webp`绘制30个map-dot节点、39段与河湾相同的金色发光虚线路线；参考图红线、红勾和蓝框不在游戏中显示。主角默认站在西南桥头、行商旁的N25节点（187,1469）。修炼所N01、仙门商铺N05、仓库N12、酒馆N13、草药铺N14、商铺N16、公告栏N18、医馆N19、悬赏栏N21、铁匠铺N23、驿站N24使用地点方框路牌；许愿树N11、植物N22、土地祠N27使用map-dot2，家N03使用map-dot3。水井N10保留路径点、不显示路牌；其余路标及剧情、遇敌尚未配置，等素材和规则后补。微调可打开`scenes/maps/qingshizhen_layout.tscn`，移动Points或编辑Routes曲线；打开青石镇场景按F6查看。地图仍按图宽适配、初始125%、可拖动／缩放，点击节点按最短路线移动；地图与战斗储物袋沿用现有共享入口。

**青石镇路牌动效（2026-09-30）：**20块路牌与河湾共用配置：16块地点牌仅底框缓慢明暗呼吸，许愿树／植物／土地祠整牌轻浮，家园圆牌仅内部图标呼吸。路径圆点与坐标保持静止，已采用同款mipmap过滤。具体参数见[地图交互](docs/map-interaction-design.md)。

**青石镇出口路牌：**北侧N02、东北N04使用`map-likai-you`，西侧桥头N15、西南N25、南侧出生点N30使用`map-likai-zuo`，均为`map-dot5`方框；N25已配置返回青石河湾EastExit的确认弹窗，其余出口目前仅展示。

**F5按存档恢复地图位置（2026-10-09）。** 主入口为`scenes/maps/session_start.tscn`，受控地图目录为`data/maps/session_maps.json`。每次到达节点自动保存；移动中退出恢复最后到达节点，不恢复半路坐标。没有位置的旧档从青石河湾EastExit（3113,823）开始，之后自动续存；失效地图／节点也回退默认起点。读档不会自动重开节点弹窗。青石河湾场景仍为`scenes/maps/qingshihewan.tscn`，38个节点、41段路线，原布局见`scenes/maps/qingshihewan_layout.tscn`及[地图编辑指南](docs/map-editing-guide.md)。位置专项：`./tests/run_t01.ps1 -Script res://tests/map_location_resume_tests.gd`，仅用隔离存档。

**地图遭遇战（2026-10-05）：**截图位置已纠正为东北林道N12（2575,319），此前误绑N30已撤除。敌人默认存在，到达／途经自动打开“夹壁山径”，显示赤鬃獠猪／凡人级·首领。新battle-tanchuang-full底图中间增加左3右2的敌人道具区域：六个空槽、渐隐金色竖线及四行带图标说明。猪实际气血／体力已同步为96／98，天生轻甲、开场护甲0／上限6，无阵盘加成；对应弹窗行读取实际数据，但甲型行只显示“轻甲”、不展示护甲数值。四项说明使用20px楷体：气血96、攻击“穿刺主，钝击辅”、甲型轻甲、特点；其下另起一行“高气血·蓄势爆发”，“高”与“特”左对齐。四个标题行垂直居中，额外描述不参与居中；左竖线#aeada8；不展示体力；标题下移4px，两按钮及间距均缩小20%。穿刺／钝击、蓄势仍为展示目标，尚未新增对应器官，攻击暂沿用原爪子。“开战”保存库存后，地图画面与音乐同步1.5秒渐隐，全黑时进入战斗，战斗画面与音乐同步1.5秒渐显；遭遇框“撤退”或Esc留在该节点，可再次挑战。胜利后点击“返回地图”回到N12，路牌消失、重走不再触发，同次运行重进地图保持；战中撤退／失败／平局不消灭敌人。当前测试阶段关闭游戏后重启自动重生，未来刷新机制尚无定时规则，已留重生接口。弹框缩小20%，预览与战斗共用battle-qingshihewan-zhu，预览等比裁切、四角内凹。奖励尚未新增，详见[地图交互](docs/map-interaction-design.md)。

**地图音乐与转场（2026-10-05）：**河湾循环bgm-qingshihewan-1；青石镇依次循环bgm-qingshizhen-1／2。普通进入／跨图离开音乐3秒渐入／渐出；进出战斗改为画面与音乐同步1.5秒渐隐＋1.5秒渐显，全屏均匀变黑／展开，回图音乐从暂停位置续播。地图间确认切换后，旧图3秒方向渐黑、全黑换图、新图2秒展开，合计5秒；河湾到镇两段均左→右，返回均右→左，未来方向按各出口／入口位置确定。转场期间锁定输入；战斗进出使用独立3秒全屏淡入淡出，淡入完成后才推进战斗计时。直接检查：`./tests/run_t01.ps1 -Script res://tests/map_presentation_tests.gd`，加`-Render`渲染核对。

**独立进入战斗：**打开 `scenes/main/main.tscn`，按F6运行当前场景，此独立入口默认灰脊山狼。主角阵盘与剩余储物袋读取地图I键界面最后保存的配置；初次没有存档时阵盘为空、115种物品在储物袋；旧存档保留已有单位、奖励和阵型并一次性补齐。战斗消耗持久化，重载不补回；战斗换装保存为最新配置，下次战斗沿用。队友按地图玩家快照中的 companion_ids 出战，空名单为单人。青璃、玄川、野狗与三种旧丹药由回归测试显式加载。以下为保留的战斗界面和操作说明。

**地图储物袋界面：**在地图中按 **I** 打开；再按I、Esc或“返回游历”关闭。保持原Head，打开时暂停地图移动并隔离鼠标操作，关闭后继续原行程；对话／事件进行中不能打开。左侧保留空宗门位，标题为带title-zpsxjc图标的“属性加成”，题字为“天地灵物，纳于一盘”；中间带title-zhenpan图标的“阵盘”使用zhenpan-bag（3×3）；右侧“储物袋”标题使用title-chuwudai图标。三个标题图标均与26px标题文字等大。界面内部整体等比缩放，不同宽高比保留余量，按钮与贴底插画的相对位置保持。下方阵型卡片区移除独立标题并在容器内上下等距居中；92×138卡片无边框和内部底色，78×78图标距左／右／上均7px，且不随一／二行名称移动。阵型记录入口上方显示title-zhenxing，下方依次显示加粗“＋”和“阵型记录”。点击入口选择图标、用17px输入提示填写名称并保存当前道具格位；保存选项取消勾选后仍保留小方框，只移除勾。重启游戏后记录仍保留，名称最多显示两行，超长时第二行以“…”结尾。点击已保存卡片恢复布局；鼠标进入卡片即开始3秒计时，随后出现三横线修改按钮，可改名称／图标，勾选更新布局才覆盖原道具记录。多个阵型可用滚轮横向浏览，新增／修改／恢复均立即保存，不提供额外战斗加成。右侧“储物袋”有搜索、收藏／常用／灵材、类别、品质筛选及强化等级／获得时间双向排序，顶部采用紧凑无描边按钮。六件武器／防具当前强化等级均为0；点击等级或获得时间选择主排序，再点切换升降序。已加入青石短剑、猎弓、短柄铁锤各1，品质下品，使用item-level-level1内部底图与灰色圆角边框，卡片为3:4；下边框中央跨放约两个名称汉字宽的item-level-levelbq1“下”标签，左上不显示品质字样；卡片分别显示“武器／剑／斩击”“武器／弓／穿刺”“武器／锤／钝击”，右上角为1列×2行竖向占格。悬浮查看伤害／CD／耗体，武器图片使用weapon-qsdj／lg／dbtc。另加入粗布甲、旧铁盔、木圆盾各1（见下方防具规则）。六件物品图均有1px深灰黑平滑轮廓。Head以下以inv-background作50%透明底层背景，保持图片比例，前景面板不透明度不变。品质选项随物品生成。搜索框内输入字母I不会关闭界面，可用Esc退出；弹窗打开时Esc或I先关闭弹窗。可拖入行囊、盘内换格或拖回储物袋，右键随机放入／取回；地图整理无CD，冲突不转移物品。I／Esc／返回游历关闭时自动保存，重启保留位置和剩余库存。正式F6战斗读取这份配置；战斗置换后的阵盘及道具布局立即保存并供下次战斗沿用。保存文件为user://inventory_loadout.json。见[界面设计与物品接入](docs/map-inventory-design.md)。

储物袋筛选补充：第一排为收藏／常用／灵材／配方／储物袋，末尾储物袋代表完整库存；第二排补入法器／问答／材料／招式并保留武器、防具等项目类别。第一排选中项显示金色描边与柔光，第二排选中项显示蓝色描边与柔光，未选类别保留细框。

**地图顶部状态栏：**地图从顶部栏的横向金线下方开始（1080p约91px），金线下方无额外背景填色；head3图片自身延伸的装饰保留。固定显示张辰宇头像、姓名、实际境界元婴、年龄15岁、寿元80年；当前含阵盘加成为气血55/55、体力55/55、灵力50/50，资源从实际角色与阵盘配置初始化。元婴测试修为初始0/100，灵石及历练初始0；胜利后的修为/历练奖励及升级体系后续开发。Head左侧齿轮按钮为未来设置入口，右侧三横线圆角矩形按钮为未来任务列表入口；当前仅有手形光标和悬浮说明，点击不执行功能。左上青石河湾竖牌悬挂在head下沿，固定显示且保持原图比例。map-head3姓名框和map-head2右饰由金色水平线连接，内部为中间#0b1320、两侧渐增蓝色的渐变；地图平移、缩放、打开事件图或对话都不会关闭顶部栏。地图与独立F6战斗共享库存消耗；地图开战传入最新资源，战后回写实际结束值，气血归零战败时地图气血恢复1点、体力与灵力保留战败瞬间值，战斗内仍显示0气血及战败画面；返回／跨地图保留小数且不补满；当前只接同运行期，未扩展重启资源存档。设计见[地图顶部状态栏](docs/map-status-header-design.md)。

**地图对话：**从东侧起点前往大桥西端N37（过桥后的第一个节点），主线剧情会在到达时自动开始；沿较长路线经过主线节点也会停下触发，完成后继续原路线。map-dialogue对话框中心在屏幕高度75%处（新版圆框底板按既有屏宽比例显示，头像填满圆框，1080p使用31px楷体），左侧为player-1-1头像。对话或插画剧情显示时，可点击鼠标左键或按空格逐段推进；按住空格不会连续跳段。之后到达中央小屋旁N20会自动显示事件框和插画，头像按说话者切换；第15句后仍须在奖励框点击“收下”领取温玉佩，空格不能代替领取。插画在放大三分之一的基础上再等比放大25%，以原底边中心为锚点向上扩展，保持与对话框的间距且不重叠。事件期间地图移动、拖动及缩放锁定；完成只隐藏对应路标与内部图案，路径点保留，本次运行不重复。未来其他非剧情事件默认不会在到达时自动打开，需停在对应路径点后再次点击该节点触发。设计与数据入口见[地图节点互动](docs/map-interaction-design.md)。

储物袋现在完整遮住敌方信息，阵盘不再显示黄色矩形选框。从储物袋按下物品即显示阵盘实际大小的拖拽预览，包含CD圆圈和数量样式；进入阵盘后按物品中心提示最近占格，可放为绿色、冲突为红色，放置位置与提示一致。库存仅在成功放入时扣除。拖拽保持阵盘屏幕尺寸，冷却预览去掉矩形黑底。拖入的新占格只覆盖一件物品时可替换并整件退回库存；覆盖两件则拒绝，已有取回／装备限额及入阵CD不变。

底部主按钮战前显示“开始战斗”，大图标与文字整组居中。三处按钮点击采用轻缩后平滑恢复，已去掉亮度闪动和松开后二次缩放；音效保留。

状态条使用高度108px的半透明深灰横向底板，上下边缘明确，仅右端渐隐消失。随从技能仅保留各自圆框周围10px宽的阴影，内侧稍深、外缘淡出，没有成片底层。

2026-09-09界面细调：分隔线整行上移10px，设置齿轮改为清晰几何图形并采用播放按钮同色；野狗图片放大约15%，姓名牌与辰宇水平对齐。随从头像与技能圆框间距约14px。仅调整显示，不修改源图片或战斗规则。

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

实际物品参数来自08分类正文及`data/maps/inventory_items.json`。武器轮转消耗体／灵；1／2／3／4／5把武器所有原有耗体分别100%／125%／150%／175%／200%，以后每把增加25个百分点，零耗体不额外生费，灵力费不乘此倍率。两件攻击法器命中95%、五暗器90%，均无武器普通暴击。

丹药实际使用后消耗一瓶并重开完整CD，首瓶开战检查条件后可用；同款持续恢复未完不自动续服。每个具体丹药／暗器最多一叠10件，数量多于1时可自选上阵份数。不同物品分别占格，共用逻辑而不共用CD。新放入的物品仍需战中3秒入场CD；追加同叠保留原CD，新单位各自等待入场。暂停冻结玩法时间，倍速只改变模拟时间。

所有攻击指向对方主角，气血归零停止后续事件。普通自动武器CD结束时资源不足则本轮空转、不扣费并重开完整CD，资源恢复不补发；预备式、手动待发及其他器具的既有等待规则保留（核心01第1.26节）。无可继续战斗的事件时判平局。当前野狗爪子3秒／5伤／耗体5也走共享命中与受击规则。地图连续遭遇沿用上场结束后的三资源；独立F6重启仍初始化，完整跨进程资源存档未接。

## 护甲、详情与阵盘

护甲上限由装备聚合，普通开战当前护甲为0，防具CD完成后才恢复；仅明确配置的上阵功能可授予初始值。战中加上限不免费补甲，卸装截断至新上限。甲型最高权重并列包含身甲类型时按身甲；不含身甲类型的例外可通过选择命令决定，未选时明确阻止结算，完整选择UI后续。防御元素独立计算并列扫描，包含NONE。五个基础防具联动版本、同谱系混品最低奖励已接。旧固定减伤夹具仅用于历史回归。

同轮先结算灵盾／雷盾／剑幕的实际损失及盾反，再落甲血余伤；盾反击败攻击者则中止未落余伤。普通灵盾先扣兵甲化元之外来源，最后扣本术份额；返锋只消费本术剩余的一半。状态区显示护甲、灵盾、逐层雷盾、剑幕、21状态及控制／临时药效；“战斗记录”显示费用、伤害、恢复、状态和盾事件。


储物袋每行5件，图片严格居于卡片中央，数量跟随图片右下角；竖排名称、靠右占格小图和圆角标签。悬停储物袋或阵盘物品可查看真实数值与轮转/进场/即刻效果。

物品实际轮转生效时同步淡白闪光和轻微放大/回缩，持续0.24展示秒，最后一瓶消耗也有反馈。气血/体力/灵力状态条改为圆润两端及斜向明暗层，颜色与居中数值保持。居中计时增加棕色框，60秒前显示12.34，之后显示01:12.34，两位小数，状态仍在下方。

张辰宇和野狗阵盘均使用zhenpan-bag.webp（3×3）；原4×4皮肤配置继续保留供历史内容使用，不再绘制旧格子底色/边框。data/boards/记录各背景的原图尺寸与格线坐标，图像、鼠标和占格共用映射，支持不同尺寸与边距。见[阵盘配置说明](docs/board-layout-authoring.md)。物品说明只保留自定义详情框，默认外层半透明底板已移除。

## 架构

JSON → ContentRegistry → SharedStorage / InventoryState / PartyMemberState / CompanionState → BattleSimulation / GameState → UI。

纯模拟以微秒事件堆处理攻击、插入冷却和持续回复。装备调整用版本号拒绝旧激活事件；每瓶以稳定ID与剩余次数保留状态。UI只读状态并发命令，速度不修改Engine.time_scale。GameState.teams每方只能有一个主角，companions每方最多两名。旧FormationRules脚本仅保留为历史辅助文件，不再被战斗代码调用。TeamPanel负责单阵盘和配角布局。

分类/品质/uses_per_unit及效果来自JSON；普通物品共用脚本。category预留weapon、armor、pill、item、talisman。现有JSON的cooldown字段对应轮转CD，不改名。

图片接入（2026-09-29已实现）：已有物品保留原图；新105件空图片可查看／上阵／使用，空引用跳过纹理加载与mipmap检查。非空图片仍验证资源有效、mipmap及线性过滤。


地图玩家最新参数：行走200、跑步360原图像素/秒，显示尺寸为最初的2倍。新版idle为4帧/3fps；run为7个源姿势，按4→5→6→7→6→5→4→3→2→1→2→3组成12步循环，16fps（每轮0.75秒）；walk为5个源姿势组成8步循环，8fps。walk/run均按独立区域切分不等距图片；鼠标平时为箭头，悬停节点为链接手形，仅拖图时为移动光标。支持各动作不同的素材分辨率，切换时保持脚底对齐。

## 验证

战斗／存档框架边界（2026-11-10）：`./tests/run_t01.ps1 -Script res://tests/framework_boundary_tests.gd`；书术资源门槛专项：`./tests/run_t01.ps1 -Script res://tests/combat_resource_boundary_tests.gd`。运行前将APPDATA及LOCALAPPDATA指向独立测试目录；测试主动制造写入失败并核对恢复，不能使用真实玩家存档目录。修复范围、六组687项通过及历史综合套件35项文案断言限制见[实施与验证](docs/framework-repair-2026-11-10.md#实施与验证结果)。

菜单叠层及存档三按钮：`./tests/run_t01.ps1 -Script res://tests/menu_overlay_tests.gd`；设置`MENU_OVERLAY_RENDER=1`并加`-Render`可检查2K／1080p实际蒙版像素、输出三页面截图。只写隔离目录，包含取消返回／手动保存、空01到可读01及开始菜单布局边界；最新结果见PROJECT_PROGRESS。

系统设置直接专项：

```powershell
./tests/run_t01.ps1 -Script res://tests/system_settings_tests.gd
./tests/run_t01.ps1 -Script res://tests/settings_runtime_tests.gd
./tests/run_t01.ps1 -Script res://tests/settings_gameplay_tests.gd
./tests/run_t01.ps1 -Script res://tests/settings_battle_input_tests.gd
```

五页2K／1080p渲染：设置`$env:SYSTEM_SETTINGS_RENDER='1'`后运行`system_settings_tests.gd -Render`，结束移除该环境变量；截图在`artifacts/system-settings/render/`。实际窗口／无边框切换：设置`$env:SETTINGS_DISPLAY_TEST='1'`后运行`settings_runtime_tests.gd -Render`，结束移除该环境变量。均使用隔离存档；最新开关微调的纯渲染另在`artifacts/system-settings/toggle-refinement/`。包装脚本会将环境证书库／GLES缓存ERROR也判为失败，需区分日志中的脚本错误、断言失败和本机环境告警；本轮实际结果与限制查PROJECT_PROGRESS，不复用旧计数。

入战等待与数值对齐：`./tests/run_t01.ps1 -Script res://tests/battle_entry_values_tests.gd`，可加`-Render`查看artifacts/battle-entry-values.png；验证禁用处理时的阵盘初始化、地图实际转场不自动开始、开始／暂停文案、分隔轴及灵材说明。使用隔离空存档路径，不操作系统鼠标。当前入战须点击“战斗开始”，覆盖早期自动开战说明。

阵盘格线与兽心居中：`./tests/run_t01.ps1 -Script res://tests/board_alignment_preview.gd -Render`，仅检查各独立阵盘的图片尺寸／格位映射、兽心格内及悬浮说明／卡片居中，生成artifacts/board-alignment-heart.png。预览青色格线仅供标定，不加入游戏显示；不跑鼠标／拖拽或战斗模拟，不读取正式玩家存档。

盘内互换／分类去重／铁甲说明：`./tests/run_t01.ps1 -Script res://tests/board_swap_note_tests.gd -Render`，只检查本次格位互换、双方CD保留、现有铁甲联动、标签及说明渲染；不移动系统鼠标，不默认串行执行其他历史套件。

失败结算与统一物品显示：`./tests/run_t01.ps1 -Script res://tests/battle_outcome_art_tests.gd`，加`-Render`生成battle-shared-artwork.png及battle-artwork-comparison.png。检查真实撤退／敌人攻击致死、无奖励、返回节点仍有敌人与路标，以及地图／战斗共用图片表现、凡人怪物灵材默认下品灰底及显式例外；不操作鼠标。撤退现统一显示战斗失败，覆盖下方旧成功撤退独立结果说明。

暂停整理与计时微调：`./tests/run_t01.ps1 -Script res://tests/battle_pause_inventory_tests.gd`；加`-Render`确认画面，截图为artifacts/battle-pause-inventory.png。仅headless验证I和容器外右键关闭，不操作系统鼠标。同一次暂停内移出再放回保留原冷却，正常道具不新增入阵CD；恢复战斗结束保留窗口，真正新加入仍走3秒。此条覆盖上文未注明该例外的操作说明。

2026-10-05最新微调：进出战斗及地图间切换均为1秒渐隐＋1秒渐显，音乐同步，首次进地图的音乐仍3秒渐入。青石镇N25—N24间新增N31；灵盾／护甲条要求阵盘有相关道具；单人状态组对齐阵盘，敌方头像姓名牌下移，两阵盘在2K下各离屏幕中心696px，阵盘计时字体增大1号。出口交互检查使用map_exit_dialog_tests；转场使用map_presentation_tests；地图几何／渲染使用qingshizhen_map_smoke；战斗静态使用battle_status_polish_tests。以下旧时长／左半屏居中说明以本条覆盖。

战斗状态条与按钮微调：`./tests/run_t01.ps1 -Script res://tests/battle_status_polish_tests.gd -Render`，检查物品视觉校准、继续／暂停文字固定、图标mipmap、灵盾／护甲条及战斗记录按钮回调，生成artifacts/battle-status-polish.png；不操作鼠标。

赤鬃獠猪五器官及掉落现已接入，替换旧爪子／六空槽展示；特点同一行。厚鬃皮供护甲容量与恢复，獠牙／蹄分别穿刺／钝击，赤鬃单次强化，兽心低体力启动回复。2026-10-08最新：前四件独立25%，兽心恢复首胜必掉、之后独立10%；掉落只作兽材，旧兽心与凭证兼容保留。详细规则与数据入口见[五件器官接入](docs/chisong-liaozhu-items-2026-10-05.md)，覆盖前文早期遭遇描述中的未接入状态。检查：`./tests/run_t01.ps1 -Script res://tests/cslz_items_tests.gd`，加`-Render`查看阵盘与遭遇框静态渲染。

武器空转与战斗布局：`./tests/run_t01.ps1 -Script res://tests/battle_cycle_layout_tests.gd`；加`-Render`作静态渲染确认，无鼠标操作。检查独立居中的计时数字、固定资源栏、缩小三分之一的CD圆圈、赤鬃獠猪独立阵盘和更新体力图标。

本次战斗衔接与共享置换：`./tests/run_t01.ps1 -Script res://tests/battle_map_ui_tests.gd`；加`-Render`核对画面与3秒转场。原生虚拟拖拽只在headless验证，隐藏Windows渲染不操作系统鼠标。

角色本境累计修为投影：`./tests/run_t01.ps1 -Script res://tests/cultivation_realm_progress_tests.gd`，检查非等距层级门槛、升层连续、十层满格及凡人无刻度；布局和显示口径见[角色面板](docs/character-panel-design.md)。

本次T01直接相关检查（Godot默认路径同本机）：

炼丹房独立页面（2026-12-01）：先将APPDATA／LOCALAPPDATA指向隔离目录，再运行`./tests/run_t01.ps1 -Script res://tests/alchemy_page_tests.gd`；加`-Render`仅核对1080p／2K布局并出图。正式丹方与炼制事务仍待接，测试样例不写运行数据；[规则与接口](docs/map-interaction-design.md#炼丹房独立炼丹页面2026-12-01)。退出资源释放告警与断言结果分开记录。

```powershell
./tests/run_t01.ps1 -Import
./tests/run_t01.ps1
./tests/run_t01.ps1 -Script res://tests/t01_entry_tests.gd
./tests/run_t01.ps1 -Script res://tests/t01_entry_tests.gd -Render
./tests/run_t01.ps1 -Script res://tests/armor_equipment_limits.gd
./tests/run_t01.ps1 -Script res://tests/map_sign_motion_tests.gd
./tests/run_t01.ps1 -Script res://tests/map_sign_motion_tests.gd -Render
```

第二批直接相关检查：

```powershell
./tests/run_t01.ps1 -Script res://tests/cultivation_combat_tests.gd
./tests/run_t01.ps1 -Script res://tests/cultivation_revision_entry_tests.gd
./tests/run_t01.ps1 -Script res://tests/cultivation_revision_entry_tests.gd -Render
./tests/run_t01.ps1 -Script res://tests/cultivation_entry_tests.gd
./tests/run_t01.ps1 -Script res://tests/cultivation_entry_tests.gd -Render
```

2026-11-27书术套件维护：`cultivation_combat_tests.gd`现为2698项、0失败；原51项旧预期／测试条件已按现行规则修正，见[修复对照](docs/cultivation-suite-repair-20261127.md)。执行前将APPDATA／LOCALAPPDATA指向artifacts下的隔离目录，不使用真实存档。

早期两批结果：书术行为2410项、新入口199项（headless与OpenGL）、原集成972项／入口22项及相关回归通过，详见两批验证记录。计数包含逐项配置断言，不代表穷尽七系组合或平衡通过。未运行下方整套历史runner；旧地图测试仍有10件／全有图假设需迁移。导入器`python -X utf8 tools/import_t01_assets.py`只读08并重新导出定义／映射，运行后必须重新验收；书术映射工具为`tools/map_t01_spells.py`，运行参数构建器为`tools/build_cultivation_library.py`。构建工具均不发库存或授予学习。

地图玩家配置见 `data/maps/player.json`，规则与设计见[地图玩家移动与帧动画](docs/map-player-design.md)。新增36项纯移动、52项无窗口玩家UI及55项渲染玩家UI检查，验证最短路、2/3节点动作阈值、下个节点改道、点击/拖动隔离及三种动画真实换帧。

```powershell
powershell -ExecutionPolicy Bypass -File .\tests\run.ps1
powershell -ExecutionPolicy Bypass -File .\tests\run.ps1 -Render
# 引擎不在默认路径时添加 -GodotPath 'D:\Godot\Godot.exe'
```

2026-09-09：1066项逻辑、222项无窗口UI、316项真实渲染检查通过，导入/启动和撤退实际退出检查通过。强制短时启动退出仍有已知的两个MP3播放对象残留warning；正常退出干净。最新界面调整详见 [项目进度](PROJECT_PROGRESS.md)，机制验证见 [V0.10验证](docs/v0.10-validation.md)。原生虚拟鼠标在headless测试，渲染隐藏窗口不移动系统鼠标；音频自动测试静音运行，未人工试听。截图和日志在忽略的artifacts/。

2026-09-15：1066项逻辑、258项无窗口战斗UI、359项真实渲染战斗UI、334项无窗口地图、343项真实渲染地图检查通过；地图与战斗分别启动、撤退退出及真实地图编辑器启动检查通过。地图背景采用VRAM Uncompressed导入以避开编辑器WebP缓存解码报错，源图不变，并验证texture.get_image()。地图检查覆盖连接完整性、端点跟随、四种窗口比例，以及原生输入的拖动释放、缩放锚点/方向/上下限、边界限制和失焦取消。

大地图已有节点移动、动画、库存／探索／位置本地保存，以及已接入的遇敌、战后返回、宝箱和采集流程；尚非完整玩家存档或战斗中途续战系统。2026-10-09起重启恢复最后地图与已到达节点，事件及玩家资源仍按各自现行规则初始化。进一步范围和交接信息见PROJECT_PROGRESS.md。

仓库：[SimonZhangM/path-of-immortals](https://github.com/SimonZhangM/path-of-immortals)。

战斗状态图标（2026-11-10）：正式战斗默认关闭全部图标测试预览，双方仅展示当前实际存在的Buff／Debuff及层数，状态清空后对应图标消失，无状态时整组隐藏；每行8个，按状态实际出现顺序排列。MainUI.preview_all_status_icons只供显式开启的素材预览使用。顺序为灵盾→护甲→气血→体力→灵力→状态图标；不更改状态结算。青木铃冷却同步改为4模拟秒。

战斗状态悬浮说明（2026-10-06）：所有21种图标可悬停查看基础效果、实际层数、施加角色和容量来源；测试预览图标无状态时明确注明未生效。直接检查：./tests/run_t01.ps1 -Script res://tests/battle_status_tooltip_tests.gd；加-Render确认说明框画面。

护具冷却及上阵护甲检查（2026-11-30最新）：先隔离APPDATA／LOCALAPPDATA，再分别运行 `./tests/run_t01.ps1 -Script res://tests/armor_rebalance_tests.gd`（凡品／良品各强化阶段、事件间隔、藏锋普通命中、抱关盾及轻甲取整）、`./tests/run_t01.ps1 -Script res://tests/lower_grade_armor_tests.gd`（下品8件×3阶段、实物去重／联动）、`./tests/run_t01.ps1 -Script res://tests/enemy_heavy_armor_tests.gd`（正式敌人及实际启动）、`./tests/run_t01.ps1 -Script res://tests/lower_grade_armor_entry_tests.gd`（真实GameManager重甲／轻甲装卸）。本轮共2355项通过；后续只按改动范围选直接相关专项。旧armor_start_tests入口转接下品专项；规则见[双方现行表](docs/armor-effects-current-20261130.md)与核心01顶部。

地图／战斗资源衔接直接检查：./tests/run_t01.ps1 -Script res://tests/map_battle_resource_tests.gd；覆盖双向资源、各种战果、真实致命攻击后的战败画面与地图1点气血、跨地图、小数及地图栏读数，不操作鼠标、不使用正式存档。

四怪战场接入直接检查：`./tests/run_t01.ps1 -Script res://tests/qingshihewan_battle_ready_tests.gd`；加`-Render`可查看各怪预览／战场截图（artifacts/river-ready-<enemy>-encounter或battle.png）。使用独立临时库存，验证实际弹窗指令／转场／战斗开始和首轮器官效果；不操作系统鼠标。原生2K渲染采用项目默认渲染器。


土地庙互济（2026-11-26）：[当前规则](docs/tudimiao-mutual-aid-design.md#正式接入2026-11-26当前规则)。N27停稳点击打开，第一条默认、三项每月各一次。专项：`./tests/run_t01.ps1 -Script res://tests/tudimiao_mutual_aid_tests.gd -Render`；仅排版预览：`./tests/run_t01.ps1 -Script res://tests/tudimiao_aid_layout_preview.gd -Render`。均先隔离APPDATA／LOCALAPPDATA，不读取真实档。

敬香祈愿UI（2026-11-26）：[四愿预览与布局](docs/tudimiao-ui-integration.md#敬香祈愿页接入2026-11-26)，[八张正式图标及误名修复](docs/tudimiao-ui-integration.md#四愿八图标正式接入2026-11-26)已接。纯视觉预览：`powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tools/preview_tudimiao_prayer_icons.gd -Render`；完整交互专项仍为`res://tests/tudimiao_prayer_ui_tests.gd`，纯视觉任务不跑鼠标套件。均先隔离APPDATA／LOCALAPPDATA；实际祝福／扣香未接。
