# 长青峰外院场景接入

**初访版已接入（2026-11-22最新）：**用户已确认[七峰第二稿](qinglanzong-first-visit-copy-review.md)，长青峰6处均可点击查看见闻。恢复台暂改inspect，不恢复资源、不消耗日期；[原100%恢复配置与配图引用](sources/qinglanzong-changqingfeng-recovery-deferred-20261122.json)留档。女弟子／男师叔弹窗标题横排。329项定向验证通过，[结果](../artifacts/sect-first-visit-integrated-20261122/validation.json)。下方“待审”和恢复功能实现记录为历史，当前按本段；第一章后按用户反馈另调。

**人物校正（2026-11-22）：**男弟子标签已改为“男师叔”，沿用male稳定ID／图标；用户明确其在辅助教习，绿光女子正练习高阶法术，恢复台无人。[初访文案第二稿](qinglanzong-first-visit-copy-review.md)已据此修正，正文及恢复功能仍待采用指令。

**初访文案待审（2026-11-22）：**[七峰36处重写稿](qinglanzong-first-visit-copy-review.md)已覆盖本页点位，拟改为主角初入宗门的所见所闻；恢复台拟暂作见闻点。尚未替换运行文案或恢复机制，下方已实现记录仍为当前游戏状态。

**标签排版更新（2026-11-21）：**与其他六峰统一，地点名称按牌面上下边居中；女弟子／男弟子文字在logo圆圈下沿至竖牌底边之间居中。原恢复台功能与点击热区保留。[七峰最新规则与验证](qinglanzong-peak-icons-plan.md)。


2026-11-20小图v02覆盖：恢复弹窗中部采用简化木榻／坐垫／热茶图，替换原亭台缩景；大图和标题图不变。[v02档案](../output/imagegen/弹窗插图/青岚宗/休息/N22-长青峰恢复台/制作稿/20261120_v02/README.md)。原生1254方图保留、70%副本878方图更新Downloads，游戏同名小图已换；隔离1080p静态渲染及目视通过，本次不重复交互检查。[当前画面](../artifacts/changqingfeng-small-v02-20261120/recovery-small-v02-1920.png)。下方116项为此前机制接入验证，本次未重跑。


## 恢复台三图与100%恢复（2026-11-20最新）

本节覆盖下方“插图留空／30%”历史规格。红框内峰说明字号18→20，保留原描述、字体与牌面位置；1080p实际15号、2K实际20号，无自动缩回。

打开恢复台时峰口场景保持可见，恢复弹窗位于其上（父z42、子z43）；全屏模态层屏蔽下方输入。取消／Esc／恢复完成回到峰口，仍暂停地图行走，峰口返回才回宗门总图。此恢复点的recovery_percent=100，实际气血／体力／灵力恢复至各自上限；耗时1天和可选进食沿用已有规则，不修改其他休息点。

三张新图采用tanchuang-huifu-qinglanzong-changqingfeng-huifutai主名：无后缀为左现场、-icon为透明金色茶具标题图、-small为透明彩色亭台缩景。参照河湾对应槽位画风并依据古树下蓝瓦金饰亭台环境。三张1254×1254原生稿及提示词保留，[制作档案](../output/imagegen/弹窗插图/青岚宗/休息/N22-长青峰恢复台/制作稿/20261120_v01/README.md)；70%尺寸878×878 PNG与无损WebP副本已交付Downloads并校验。assets使用对应无损WebP＋mipmap，已接入，视觉待用户审阅。

公用MapRestDialog新增可选presentation.title_icon／rest_icon字段及资源校验，通过背景空纹理遮盖原有烘焙篝火和营地小图，再叠加透明新图；未修改公用源图片。未配置新字段的休息点恢复原有图案，防止跨地点残留。

已做：隔离116项0失败，包含子弹窗显示层级、三图绑定、缺图拒绝、20号字体、100%文字、实际三项资源回满、耗时1天、取消／Esc分层返回、双分辨率真实点击及普通休息图重置；[结果](../artifacts/changqingfeng-recovery-art-20261120/validation.json)。1080p／2K四幅实际渲染，1080p场景及弹窗已目视：[场景](../artifacts/changqingfeng-recovery-art-20261120/changqingfeng-1920.png)、[弹窗](../artifacts/changqingfeng-recovery-art-20261120/recovery-1920.png)。定向差异空白检查通过；导入仅已有归档UID警告，运行仅既有根证书回退。未跑无关全量回归、未改真实存档、无提交推送。其余五入口功能仍按后续任务处理。

## 新版底图与恢复台（2026-11-20最新，覆盖下文首次实现）

用户提供新版1963×1233附件；核验时assets仍为1789×1079旧版，因此先将旧图备份至output/imagegen/区域场景/青岚宗/长青峰外院_20261120/map-qinglanzong-changqingfeng-fengkou-before.webp，再把附件原字节复制到assets同名WebP。来源、尺寸及哈希见[记录](../artifacts/changqingfeng-recovery-20261120/source.json)，新版归档同目录v02。无损导入和mipmap保持。

按新版空牌重设标题、描述、六处标识和返回热区；6处地点／人物标签改用项目自带HarmonyOS_Sans_SC_Regular.ttf，主标题与描述保持楷体。标签字号、文字／图标坐标维护在原事件JSON；未拉伸或加工用户底图。

恢复台新增透明按钮热区(292,543,218,65)，点击进入既有MapRestDialog。恢复事件内嵌于该标识的rest配置，ID为base.map_event.qinglanzong.changqingfeng_recovery；复用现有室外休息30%／1天及可选进食规则。左侧illustration留空；右侧小图通过仅本事件启用的hide_rest_icon，用底图空白纹理区域覆盖预绘小图，保留容器边框及状态文案；未修改公用休息底图，也未占用其他地点插图。

MapEventState保存父location_view快照后进入rest；取消、Esc、右键或实际恢复完成均返回长青峰场景，地图行走继续暂停。再点击“返回宗门总图”才关闭场景并恢复行走。取消无消耗；开始恢复沿用MapTimeActions原子存档／资源／日期规则，存档失败仍留在恢复弹窗，恢复点可重复使用。其他五块标签保持展示用途。原地图N22、路线、转场和剧情不变。

本轮隔离检查98项0失败：新增子恢复配置校验、6标签字体、双分辨率文字宽高、恢复台按钮真实点击、空图状态、取消回父页且不耗时、Esc只关闭子弹窗、开始恢复实际前进1天后回父页、恢复可重复。输出[新版场景](../artifacts/changqingfeng-recovery-20261120/changqingfeng-1920.png)与[恢复弹窗](../artifacts/changqingfeng-recovery-20261120/recovery-1920.png)，另有2K对应图；1080p两图已目视。[98项结果](../artifacts/changqingfeng-recovery-20261120/validation.json)。源附件与assets哈希一致，定向diff空白检查通过，运行仅既有根证书回退；未跑无关全量回归、未改真实存档、无提交推送。

以下首次实现规格和“内部功能未接”作为历史记录，仅恢复台及新版排版以本节覆盖。

2026-11-20。用户要求长青峰节点打开map-qinglanzong-changqingfeng-fengkou，并按参考图补文案和六个配套图标。

## 当前实现

青岚宗N22（用户路线编号2，长青峰）绑定可重复location_view事件base.map_event.qinglanzong.changqingfeng_view。沿既有地图行走规则，点击远处节点先行至该处，到达打开；站定再次点击可重开。不会远程跳过路线。右上底图内“返回宗门总图”按钮、Esc、右键均关闭并恢复原地图N22；不触发转场、不重新加载地图。场景打开时暂停行走，屏蔽背景点击和地图快捷键，关闭不写事件完成，不发奖励，不消耗日期或资源。

原图1789×1079按统一参考2560×1440窗口等比居中，完整显示外框；1080p缩放0.75、2K为1.0。外围沿已有弹窗蒙版；不拉伸、裁掉底图或修改用户图片。六图标均使用用户assets的UI-map-qinglanzong-changqingfeng-*，按透明主体等比居中放入预留圆形区域，未烘焙新图。

| 位置 | 文案 | 图标后缀 |
| --- | --- | --- |
| 左上第一行 | 青岚宗·长青峰（外院） | 底图已有宗徽 |
| 左上第二行 | 宗门木系核心传承之峰，崇木养元，生生不息。 | 无 |
| 左侧亭台 | 恢复台 | xiuxi |
| 中上殿前 | 传功亭 | chuangongting |
| 右上长廊 | 传承外廊 | chuanchengwailang |
| 中下广场 | 木系修炼场 | xiwuchang |
| 左竖牌 | 女／弟／子 | female |
| 右竖牌 | 男／弟／子 | male |

六处牌面当前是场景标识，未擅自实现恢复、修炼、传承或弟子对话，也未使用附图中的范清和／许怀朴名字代替用户要求的女弟子／男弟子。

## 文件与后续修改

- [事件与文案／图标坐标](../data/map_events/qinglanzong_changqingfeng_view.json)：稳定节点绑定、标题、字号、底图坐标和六牌内容。
- [地图配置](../data/maps/qinglanzong.json)：event_files登记。
- [通用场景面板](../scripts/map/map_location_view.gd)：只负责绘制数据和返回信号。
- [事件注册](../scripts/map/map_event_registry.gd)校验文字、资源、底图尺寸、矩形范围、字号与标识ID；[事件状态](../scripts/map/map_event_state.gd)维护可重复打开／关闭；[地图接入](../scripts/map/map_screen.gd)负责展示及输入恢复。沿Data→Registry→State→UI边界，不为每座峰新增玩法脚本。
- 7张源WebP开启无损导入和mipmap，原字节哈希不变。原有27节点、28路线、17地点路牌、4-7途中重逢不改。

## 验证

隔离APPDATA／LOCALAPPDATA及存档，运行tests/changqingfeng_view_tests.gd -Render，最终59项0失败：有效／无效配置、N22点击打开、移动中不打开、标题和六图标绑定、mipmap、背景输入屏蔽、重复进入、返回按钮真实GUI点击在1080p／2K均命中、Esc及右键关闭、返回N22且不完成事件。输出[1080p](../artifacts/changqingfeng-view-20261120/changqingfeng-1920.png)、[2K](../artifacts/changqingfeng-view-20261120/changqingfeng-2560.png)及[核验记录](../artifacts/changqingfeng-view-20261120/validation.json)；1080p已目视。7张源图哈希及定向diff空白检查通过。

首轮修正GDScript显式布尔／字典类型与纹理测量脚本引用后通过；最终仅既有Windows根证书回退提示，导入另有既有历史归档UID重复警告。未运行无关地图／战斗回归，未改真实存档或提交推送。旧qinglanzong_tests的“无事件”断言同步为“仅已确认的长青峰场景”，未重复跑其完整转场存档流程。

重新进入青岚宗或重启游戏加载。下一步由用户指定场景内各入口的具体交互与内容。
