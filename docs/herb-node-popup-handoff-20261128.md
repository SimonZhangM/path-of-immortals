# 八种药材地图落点与弹窗交接｜2026-11-28

**八处采药插图已正式接入（2026-11-29）：**8张用户WebP已绑定对应采药节点，无损mipmap及青禾原同名缓存已更新；8处1080p静态弹窗验证通过，原图字节／文案／采集规则保持。重启查看，覆盖此前等待WebP状态。[采用清单](sources/herb-popup-adoption-20261129.json)。下文为历史制作／交接记录。

**弹窗接续已完成文案与出图（2026-11-28最新）：**8处description及notes已更新；地点南麓花径→石阶花径、东北药坡→松荫芝坡、瀑边白芝→瀑畔芝隙、镇东参地→篱畔参圃，同步显示来源。新场景[8图已交付](../output/imagegen/弹窗插图/制作记录/八处采药更新_20261128/README.md)，待用户WebP；旧插图引用仍保持。下表为原交接快照，不再代表最新文案／地点名。

**弹窗线程接续（2026-11-28）：**已核对8处实际地图环境、旧图及药材形象，完成[图片制作要求与文案草稿](herb-popup-production-plan-20261128.md)。当前为准备状态，尚未生成／替换图片或写入运行文案；下文节点交接状态保持。

状态：用户四张标注已落实，4个新节点、3处旧采药产物替换、青石镇N22原植物点新增采集事件。正式底图及物品图未修改。用户口述“溪源瑶坡”按现有地图“西源药坡”定位。

## 交接表

| 地图 | 节点 | 药材 | 当前地点名 | 修改与连接 | 事件文件 | 现用弹窗插图文件（assets下） |
| --- | --- | --- | --- | --- | --- | --- |
| 叠翠峰 | N34 | 白穗花 | 南麓花径 | 新增／N02—N34—N03 | [diecuifeng_gathering_n34](../data/map_events/diecuifeng_gathering_n34.json) | 无专用插图（待新增） |
| 叠翠峰 | N31 | 青髓芝 | 东北药坡 | 替换苦艾叶 | [diecuifeng_gathering_n31](../data/map_events/diecuifeng_gathering_n31.json) | tanchuang-caiyao-diecuifeng-dongbeiyaopo.webp |
| 青岚山道 | N34 | 石乳芝 | 瀑边白芝 | 新增／N07—N34 | [qinglanshandao_gathering_n34](../data/map_events/qinglanshandao_gathering_n34.json) | 无专用插图（待新增） |
| 青岚山道 | N24 | 回岚叶 | 望海岚坡 | 替换苦艾叶 | [qinglanshandao_gathering_n24](../data/map_events/qinglanshandao_gathering_n24.json) | tanchuang-caiyao-qinglanshandao-wanghaiaipo.webp |
| 青岚山道 | N35 | 岩节根 | 松根石隙 | 新增／N16—N35 | [qinglanshandao_gathering_n35](../data/map_events/qinglanshandao_gathering_n35.json) | 无专用插图（待新增） |
| 青禾原 | N17 | 凝露花 | 田畔草丛 | 替换止血草 | [qingheyuan_gathering_n17](../data/map_events/qingheyuan_gathering_n17.json) | tanchuang-caiyao-qingheyuan-tianpancaocong.webp |
| 西源药坡 | N20 | 伏瘴果 | 溪畔紫果丛 | 新增／N17—N20—N18 | [xiyuanyaopo_gathering_n20](../data/map_events/xiyuanyaopo_gathering_n20.json) | 无专用插图（待新增） |
| 青石镇 | N22 | 赤须参 | 镇东参地 | 原植物点新增采集事件 | [qingshizhen_gathering_n22](../data/map_events/qingshizhen_gathering_n22.json) | 无专用插图（待新增） |

所有物品ID为`base.material.<拼音>`，节点ID为`base.map.quyu.<地图拼音>.point.nXX`。准确ID、原生坐标、旧产物及当前presentation快照见[机器清单](sources/herb-nodes-20261128/placements.json)。新增编号采用各地图末尾追加，旧节点不重排。

## 给弹窗线程的范围

本线程已完成节点位置／植物路牌／路线、事件注册、真实采集产物，以及必要地点名称。请接续修改上表8个事件的`presentation.description`、三种采集方式`presentation.notes`及专用`presentation.illustration`。如地点名称需要进一步润色，务必同步事件`title`、布局节点`location_note`和药材`source_location`。

- 叠翠峰N31、青岚山道N24、青禾原N17保留旧插图和旧药材文案，尚未换为新药材描述；这三处须替换相应画面／文本。
- 新增4点及青石镇N22使用空`presentation`，尚无专用场景插图／地点描述／方法说明；共用采药界面可运行，需补齐展示内容。
- 青岚山道N24地点名已由“望海艾坡”改为“望海岚坡”，旧插图文件名仍含`wanghaiaipo`，勿据文件名误判产物。
- 共用底框仍为`data/ui/gathering_options.json`指定的`tanchuang-caiyao.webp`；本次没有改共用布局、按钮、时间、产量或工具倍率。三种采集方式沿现有快速／细心／深入规则，自动识别高级药铲。
- 九种物品图片已于2026-11-28另次接入用户正式WebP；此交接表仅要求另一线程处理地点弹窗，勿重复替换物品图。金髓果N30仍走专门的战后领取规则，不属于这8个普通采药弹窗。

## 节点与路线

- 图1：叠翠峰N34白穗花置于N02—N03原路，R02改N02—N34，新增R36为N34—N03。
- 图2：青岚山道N34石乳芝，新增R34从N07沿红线向西北延伸。
- 图3：青岚山道N35岩节根，新增R35从N16向东延伸。
- 图4：西源药坡N20伏瘴果置于N17—N18原路，R17改N17—N20，新增R19为N20—N18。

两处原路插点采用贝塞尔曲线分割，保留旧曲线形状。原节点坐标、其他路线、旧事件ID与奖励前缀保持。叠翠峰现34点36线，青岚山道35点35线，西源药坡20点19线；青禾原30点30线、青石镇34点45线保持。图1／图4节点取红点附近的原曲线上，避免路口偏离行走线。

[四张原始标注与清单](sources/herb-nodes-20261128/)；实际布局渲染在`artifacts/herb-nodes-20261128/`，含图1～图4局部预览。修改前相关文件备份留在其before子目录，重建源计划同步；一次性应用脚本已防止重跑覆盖。

## 验证与边界

专项`tests/herb_node_placement_tests.gd`在隔离APPDATA／LOCALAPPDATA下运行，检查5张实际地图启动、路线端点、探索后双向寻路、8点到达采集事件、真实采集入袋及两段原路的新连接。3张地图全尺寸渲染及4处局部已目视，节点／支路与标注相符。旧节点位置、未修改曲线及8个事件的presentation字段保留检查通过。

未改真实存档，未运行完整战斗／无关鼠标回归。另一个线程负责弹窗素材与文案；具体专项结果见PROJECT_PROGRESS本轮记录。
