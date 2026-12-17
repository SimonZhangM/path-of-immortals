# 过时历史测试归档（`tests/legacy/`）

本目录配有 `.gdignore`，Godot 不再扫描解析。保留脚本和配套 UID 供查阅，不作为运行入口。

## 2026-12-14 专项合并与旧规则退役

| 旧脚本 | 现行检查与取舍 |
| --- | --- |
| `qingshizhen_street_revision_tests.gd`、`qingshizhen_north_links_tests.gd`、`baishacun_dock_junction_tests.gd`、`river_map_revision_tests.gd` | [区域路网](../regional_routes_tests.gd)检查曲线端点、连通性、关键岔路和商人旧档，实际行走归[移动](../map_travel_tests.gd)。移除历史修图尺寸、逐次改道截图和附带的整条商人任务。 |
| `equipment_expansion_visual_tests.gd`、`low_grade_additions_visual_tests.gd`、`talisman_visual_tests.gd` | 当时并入商铺图文专项，曾共用真实货单和弹窗核对六件装备、两地符箓分页、说明、图标与购买门槛。该图文专项现已清理。 |
| `map_locator_glow_tests.gd` | [角色定位](../map_player_locator_tests.gd)共用一次进图，保留画外提示、角色部分可见及回中检查。 |
| `combat_value_halving_tests.gd` | 一次性数值减半验收，旧护甲初值、恢复周期和暂缓强化预期已失效。现行规则由[护甲](../armor_pool_tests.gd)、[资源费用](../equipment_resource_cost_tests.gd)、[强化与重载](../enhancement_execution_tests.gd)等专项维护。 |

## 2026-12-14 合并的重复入口

这七份旧脚本仅有继承声明和注释，没有独立测试。现行脚本位于上级目录。

| 旧入口 | 现行入口 |
| --- | --- |
| `armor_start_tests.gd` | [下品护甲](../lower_grade_armor_tests.gd) |
| `enhancement_panel_tests.gd` | [强化流程](../enhancement_flow_tests.gd) |
| `female_map_animation_tests.gd`、`male_map_animation_tests.gd`、`map_player_animation.gd` | [角色地图动画](../player_level_animation_tests.gd) |
| `homecoming_notice_tests.gd` | [修炼场所解锁](../river_training_unlock_tests.gd) |
| `shop_sale_preview_tests.gd` | [交易流程](../shop_transactions_tests.gd) |

## 先前已归档的其他脚本

补录清单，以下各项在本次清理前已归档。

- 早期综合检查与战斗界面包括 `run_tests.gd`、`ui_smoke.gd`、`battle_pause_inventory_tests.gd`、`board_bag_visual_tests.gd`。
- 储物袋、物品与装备包括 `item_cultivation_access.gd`、`item_tooltip_presentation.gd`、`map_inventory_categories.gd`、`map_inventory_smoke.gd`、`map_inventory_transfer_performance.gd`、`map_inventory_variants_smoke.gd`、`retired_equipment_tests.gd`、`warehouse_filter_refinement_tests.gd`。

## 2026-12-12 起归档的历史测试

依据[深度代码审查方法论](../../docs/code-review-methodology.md#4-多线程并行安全与隔离验证硬规范)第 4 节第 3 条，以下脚本经 6-00 实跑与全仓依赖检查确认：**无任何代码/场景/存活测试/UID 引用、无未提交并行改动，且断言写死于早期历史改版节点数、路线数、旧资源名或单次像素/文案微调**，故迁入本目录归档留存，不再耗费维护成本。

| 序号 | 原测试脚本 | 原归属单元 | 归档原因 |
| :---: | :--- | :---: | :--- |
| 1 | `qingshihewan_route_refinement_tests.gd` | 6-01 | 写死旧版河湾 40 节点 / 44 路线 |
| 2 | `qingshihewan_riverbank_chest_tests.gd` | 6-02 | 写死旧版河湾 40 节点 / 44 路线及宝箱移河岸 |
| 3 | `qingshizhen_alley_routes_tests.gd` | 6-01 | 早期青石镇单次巷路微调 [13, 34] |
| 4 | `town_clinic_routes_tests.gd` | 6-01 | 早期青石镇拆公告牌留医馆路线单次改版 |
| 5 | `town_layout_refresh_tests.gd` | 6-01 | 写死旧版青石镇 34 节点 45 路线 |
| 6 | `qinglanshandao_tests.gd` | 6-01 | 写死旧版青岚山道 33 节点 33 路线 |
| 7 | `wumingjiuci_tests.gd` | 6-01 | 写死旧版旧祠 32 节点 34 路线及旧底图 map-wumingjiuci.webp |
| 8 | `herb_node_placement_tests.gd` | 6-02 | 写死旧版叠翠峰／山道节点与路线数 |
| 9 | `world_map_tests.gd` | 6-01 | 写死早期 5 张图与 4 处旧锚点 |
| 10 | `map_sign_motion_tests.gd` | 6-01 | 写死旧版 30 块路牌与旧 N37 绑定 |
| 11 | `map_sign_restore_tests.gd` | 6-01 | 写死旧版 11 遇敌 5 宝箱 |
| 12 | `qinglanzong_lingqi_link_tests.gd` | 6-05 | 早期灵气峰单条捷径改版验收 |
| 13 | `qinglanzong_residence_node_tests.gd` | 6-05 | 早期宗门住所单节点改版验收 |
| 14 | `sect_route_label_revision_tests.gd` | 6-05 | 写死旧版青岚宗 27 节点 29 曲线 |
| 15 | `qinglanzong_tests.gd` | 6-01 | 早期青岚宗基线测试（已报解析错且已被新版分项测试替代） |
| 16 | `qingshihewan_content_tests.gd` | 6-01 | 写死旧版灰脊山狼／青壳河鼋旧气血数值 |
| 17 | `map_presentation_tests.gd` | 6-01 | 写死旧版野猪 96/98 气血与轻甲 0/6 旧值 |
| 18 | `map_encounter_tests.gd` | 6-02 | 写死最初误绑在 N30 的野猪与 N12 野狼 |
| 19 | `encounter_redesign_tests.gd` | 6-02 | 早期遭遇字典结构 enemy_id 一次性改版 |
| 20 | `qingshihewan_battle_ready_tests.gd` | 6-02 | 早期河湾固定节点怪物排布验收 |
| 21 | `qingshihewan_encounter_roster_tests.gd` | 6-02 | 写死早期河湾 11 遇敌旧清单 |
| 22 | `qinglanzong_service_art_tests.gd` | 6-05 | 早期宗门商铺首版配图字段 texture 一次性验收 |
| 23 | `prologue_dialogue_revision_tests.gd` | 6-03 | 早期序章文案单次微调（早于第 7 类终稿） |
| 24 | `map_dialogue_text_tests.gd` | 6-07 | 早期对白单次措辞微调（早于第 7 类终稿） |
| 25 | `npc_relations_tests.gd` | 6-07 | 早期单句安抚文案验收（早于第 7 类终稿） |
| 26 | `tudimiao_prayer_polish_tests.gd` | 6-07 | 写死单次 3 像素微调的历史验收 |
| 27 | `waimen_chat_interface_tests.gd` | 6-07 | 早期室内人物配图一次性验收 |
| 28 | `general_shop_conversation_tests.gd` | 6-07 | 写死早期青石商铺固定“雷弓”初始货架 |
| 29 | `map_node_content_swap_tests.gd` | 6-01 | 写死早期青石河湾 38 节点 / 41 路线一次性改点验收 |
| 30 | `qingheyuan_popup_art_tests.gd` | 6-01 | 写死青禾原 N17 旧绑定素材 `zhixuecao`（现已改为 `ningluhua`） |
| 31 | `qingheyuan_routes_tests.gd` | 6-01 | 同上，写死青禾原旧路线素材绑定 |
| 32 | `map_smoke.gd` | 6-01 | 写死早期青石河湾 40 节点与旧原图尺寸（已从 `tests/run.ps1` 移除，由现代地图测试覆盖） |
| 33 | `qingshizhen_map_smoke.gd` | 6-01 | 写死早期青石镇旧 5 商铺拓扑（已从 `tests/run.ps1` 移除，由现代地图测试覆盖） |
| 34 | `map_gathering_dialog_tests.gd` | 6-02 | 绑定独立预览场景 `gathering_preview.tscn`，断言已废弃的“第4行显示天数”“框内右键关闭”“无动画直出结果”（已被 `gathering_selection_style_tests` / `gathering_tools_tests` / `map_gathering_rewards_tests` 覆盖） |
| 35 | `quest_item_inventory_tests.gd` | 6-03 | 2026-11-06 一次性手工旧档迁移校验，强依赖外部 `--old-save=` 参数路径且无默认夹具 |
| 36 | `map_dialogue_smoke.gd` | 6-03 | 早期青石河湾一次性对话截屏冒烟脚本，无头阻塞于 `frame_post_draw`，逻辑已被 `quest_story_tests` / `river_quest_tests` 覆盖（已同步自 `tests/run.ps1` 移除） |
| 37 | `map_illustrated_dialogue_smoke.gd` | 6-03 | 早期青石河湾一次性插画对话截屏冒烟脚本，无头阻塞于 `frame_post_draw`，逻辑已被 `story_illustration_tests` 覆盖（已同步自 `tests/run.ps1` 移除） |
| 38 | `map_story_reward.gd` | 6-03 | 早期青石河湾一次性剧情奖励截屏脚本，写死 `artifacts/story-reward-test.json` 且无头阻塞于 `frame_post_draw`（已同步自 `tests/run.ps1` 移除） |
| 39 | `qingshihewan_story_retirement_tests.gd` | 6-04 | 2026-10-31 历史里程碑脚本，写死旧青石河湾 40 节点 / 44 路线 / 24 事件 / 1 出口，已被后续河湾与无名旧祠改版完全替代，全仓 0 引用 |
| 40 | `sect_peak_views_tests.gd` | 6-07 | 2026-11-21 历史里程碑脚本，写死旧青岚宗 7 事件 / 29 节点 / 31 路线与 N26 未绑定，全仓 0 引用；七峰点击／观察／Esc／右键逐层关闭与零时间消耗回归已并入 `tests/dialogue_achievements_607_tests.gd` |
