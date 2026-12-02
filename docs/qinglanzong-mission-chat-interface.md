# 青岚宗任务堂｜商铺式交谈弹窗

2026-11-24。用户授权采用任务堂三张使用版，布局参考青岚宗宗门商铺，仅开放交谈；方知礼具体对白现已按用户授权接入，见[运行规则](fangzhili-mission-dialogue-design.md#运行接入2026-11-24)。沿用现有N18“任务堂”节点名与路牌。

## 现行界面

- 事件：`base.map_event.qinglanzong.chat_fangzhili_mission`，配置[data/map_events/qinglanzong_chat_n18.json](../data/map_events/qinglanzong_chat_n18.json)，已加入青岚宗event_files；点击N18打开，路过不自动弹出。
- 复用`MapClinicDialog`的宗门商铺交谈布局，不创建交易catalog。只有“交谈”页及“离开任务堂”。负责人方知礼使用旧中年形象，与执事堂沈知州独立。
- 底图`tanchuang-qinglanzong-zongmenweituo-chat.webp`：1536×901；显示采用共用FRAME裁取`Rect2(32,32,1474,840)`。
- 插图`tanchuang-qinglanzong-renwutang-boss.webp`：1024×1536；槽位`Rect2(78,84,536,744)`，KEEP_ASPECT_COVERED，三边贴合内框，最右10%渐隐。
- 二级内框`tanchuang-tongyong-2jibiankuang.webp`：与底图完整画布及裁取中心重合，z=1覆盖z=0人物插图；层序为底图→插图→内框。
- 独立标题logo`tanchuang-qinglanzong-renwutang-icon.webp`：376²透明；沿共用标题66×64槽位显示。标题中心145.5、介绍y197、离开按钮y121均参考宗门商铺。
- 下方“委托咨询／宗门贡献／闲聊”三话题已启用，初识完成后可选择。不开放接取／完成委托、贡献兑换或买卖。

## 对白线程接续

当前事件已绑定 `res://data/dialogues/fangzhili_mission.json`，`presentation.conversation_portrait` 使用 `res://assets/ui-portrait-npc-fangzhili.webp`；灰显占位已移除。具体正文与接入结果见[方知礼文稿](fangzhili-mission-dialogue-design.md#运行接入2026-11-24)。

采用独立 `base.npc.fangzhili_mission` 身份，执事堂沈知州继续使用旧 `base.npc.fangzhili` 及旧文件；两者不覆盖。原方知礼v02头像以40%制作502²使用版，原稿保留。

`tests/qinglanzong_mission_ui_tests.gd` 的空状态预期已改为真实对白；本轮运行 `tests/fangzhili_mission_dialogue_tests.gd` 定向检查初识、三话题、存读档与回看，沿用现成布局。

## 素材与验证

任务堂三张素材使用用户assets字节，无损／mipmap导入；宗门商铺同名新人物图同步刷新缓存。现用副本与SHA记录于[任务堂采用记录](../output/imagegen/弹窗插图/青岚宗/堂务/N18-任务堂/现用/adoption-20261124.json)，原生成稿保留。

隔离APPDATA／LOCALAPPDATA及存档，`tests/run_t01.ps1 -Script res://tests/qinglanzong_mission_ui_tests.gd -Render`完成30项0失败、runner退出0。覆盖真实N18点击打开、交谈空状态、关闭／重新打开、三层布局／新logo／右缘渐隐、四图mipmap和资源／任务／叙事数据不变；[1080p画面](../artifacts/qinglanzong-mission-ui-20261124/mission-1080.png)已目视。仅既有根证书回退提示，导入有旧归档UID重复警告。未跑无关交易、委托机制或全量回归，真实存档未改，无提交推送。
