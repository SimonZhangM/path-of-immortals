# player-1-1.webp引用与实际用途

## 清理完成（2026-11-30，覆盖下方核查时状态）

用户确认后，两份未挂载的河湾旧独立事件已删除，`assets/player-1-1.webp`及其`.import`已删除。剩余13份现行JSON的24处头像路径已统一改为`player-male1-1.webp`，旧裁切同步改为完整`[0,0,502,502]`。默认头像仍满足当前加载器的必填约定；正常显示继续由真实境界选择六张头像，不固定为凡人。

旧测试不再读取已删事件：通用事件状态检查使用独立合成测试数据，头像预览及商铺测试复用该数据；旧头像断言同步按实际境界取图。运行目录及测试中无旧文件路径引用。

验证：事件状态92项、12份剧情配置预加载／默认头像／六境界显示及实际河湾启动123项均通过。六境界地图／战斗静态预览断言及画面通过，但预览runner因顶栏字体度量`fd is null`报错未全通过，单列保留；未改字体系统、未跑全量回归或操作真实存档。证据位于`artifacts/portrait-cleanup-20261130`。

## 删除前引用快照（历史，不代表现状）

核查日期：2026-11-30。data目录15个JSON共26处显式路径引用；另外2个旧测试各1处。引用次数不等于界面数量。

## 26处数据引用

| 文件 | 位置／数量 | 具体用途 |
| --- | --- | --- |
| [prologue_story.json](../data/quests/prologue_story.json) | presentation.portrait、speakers.base.map_player.chen_yu.portrait；2处 | 主线一《药香如常》对白的默认头像和主角说话人头像 |
| [river_story.json](../data/quests/river_story.json) | 同上；2处 | 主线二《河湾逢险》对白，含河湾及旧祠等场景 |
| [homecoming_story.json](../data/quests/homecoming_story.json) | 同上；2处 | 主线三《潮声归处》对白 |
| [qinglan_departure.json](../data/quests/qinglan_departure.json) | 同上；2处 | 主线四《青岚初阶》对白 |
| [clinic_herbs.json](../data/quests/clinic_herbs.json) | 同上；2处 | 《医馆备药》对白 |
| [merchant_road.json](../data/quests/merchant_road.json) | 同上；2处 | 《商路惊魂》对白 |
| [old_bench.json](../data/quests/old_bench.json) | 同上；2处 | 《树下旧凳》对白 |
| [river_bounty.json](../data/quests/river_bounty.json) | 同上；2处 | 《河湾除患》对白 |
| [deer_rest.json](../data/quests/deer_rest.json) | 同上；2处 | 《鹿眠处》对白 |
| [fishing_net.json](../data/quests/fishing_net.json) | 同上；2处 | 《旧网待潮》对白 |
| [mountain_side_stories.json](../data/quests/mountain_side_stories.json) | 同上；2处 | 《山门外的包袱》《借来的仙名》《潮痕旧记》共用对白配置 |
| [character_outings.json](../data/quests/character_outings.json) | speakers.base.map_player.chen_yu.portrait；1处 | 《半日清闲》《古树寄愿》共用主角说话人配置，加载时合入MountainSideQuests.speakers |
| [status_header.json](../data/maps/status_header.json) | portrait；1处 | 主角基础状态中的旧默认头像，写入MapPlayerStatus.character_definition；顶栏显示另按境界取图 |
| qingshihewan_bridge_dialogue.json（已删除） | presentation.portrait；1处 | 河湾N37桥边自言自语的旧独立事件；删除前已未挂载 |
| qingshihewan_wounded_disciple.json（已删除） | speakers.base.map_player.chen_yu.portrait；1处 | 河湾N20受伤弟子旧独立事件中的主角头像；删除前已未挂载 |

四主线8处、六支线12处、其他支线共享2处、人物邀约共享1处、基础状态1处、两份旧事件2处，合计26处。任务显示名称依据data/ui/task_list.json；同一任务配置的两处字段通常共同服务一套对白。

## 为什么屏幕上常看不到旧图，仍有依赖

1. `presentation.portrait`是对话事件的默认头像，`speakers.base.map_player.chen_yu.portrait`是轮到主角讲话时的头像。
2. [MapDialogue.prepare](../scripts/map/map_dialogue.gd)会先加载默认头像及说话人头像并校验裁切区域；[MapEventRegistry](../scripts/map/map_event_registry.gd)还会检查相关图片资源是否存在。
3. [MapDialogue.present](../scripts/map/map_dialogue.gd)显示时，如果绑定了主角状态且当前说话人为主角，再调用[PlayerPortraitFrames.portrait_for](../scripts/presentation/player_portrait_frames.gd)，覆盖为真实境界头像。映射为[player_portraits.json](../data/ui/player_portraits.json)中的player-male1-1～6.webp。
4. [地图顶栏](../scripts/map/map_status_header.gd)及带主角境界框的[战斗头像卡](../scripts/ui/party_member_card.gd)也通过该境界映射显示；status_header中的旧portrait不代表顶栏仍在直接显示该图。

因此这张文件主要是历史默认资源依赖。两份旧河湾事件当前未挂载，但其他现行剧情配置的预加载依赖仍存在；若要删除，须先迁移旧路径并处理对应旧裁切区域，不能只删图片。

## 其他引用

- [battle_map_ui_tests.gd](../tests/battle_map_ui_tests.gd)：旧战斗头像路径与裁切区域断言，1处。
- [map_illustrated_dialogue_smoke.gd](../tests/map_illustrated_dialogue_smoke.gd)：旧主角／弟子轮流说话的预期路径，1处。
- README及设计历史中的文字提及属于说明记录，不计入26处数据引用。

本轮只读核对文件、字段、当前地图挂载及实际加载／显示代码。未修改运行配置、素材、游戏逻辑或真实存档，未运行Godot测试。
