# 旧图默认、兜底与局部取样核查（2026-12-02）

用户先要求将采药／采矿兜底换为新版通用图，再要求查看其他旧图依赖，并点名铁匠铺3号图。本轮将三类情况分别核对：默认／缺省、初始化残留加载、旧整图局部取样。旧文件名不等于未使用，源码引用也不等于当前整张显示。

## 已修改：采药／采矿兜底

`MapGatheringOptions`的初值改为新版通用采药图。读取配置时，以「采矿」activity或标准mining_options文件名选择采矿兜底，其余沿采药兜底；显式background始终优先，非法显式值仍拒绝，不隐瞒配置错误。

| 类型 | 当前兜底 | 正式配置 |
| --- | --- | --- |
| 采药 | `tanchuang-tongyong-caiyao.webp` | `data/ui/gathering_options.json` |
| 采矿 | `tanchuang-tongyong-wakuang.webp` | `data/ui/mining_options.json` |

运行目录已无`tanchuang-caiji1.webp`引用，旧图本体本轮未删除。资源图像沿现行配置，不改裁切、字号、采集方式、产量或耗时。

隔离APPDATA／LOCALAPPDATA后，Godot专项13项0失败、runner退出0：新实例初值、两份正式配置的背景字段及纹理实际加载、保留真实三种采集方式的显式／缺省背景读取、矿种activity与标准矿配置文件名、显式覆盖优先，以及非法背景不替换原状态。背景专项将地点插图清空，避免其他并行素材删除影响本次验证，不冒充全部地点插图或采集流程回归。未跑鼠标、额外渲染或全量回归。日志仅既有Windows证书回退提示。证据`artifacts/old-art-fallback-20261202/background-validation.json`及`runner.log`。

## 旧图依赖与当前处理状态

| 旧图 | 代码入口 | 当前实际用途 | 后续处理方向 |
| --- | --- | --- | --- |
| `UI-jiaohu-size0.webp` | `scripts/map/map_exit_dialog.gd`的_init | 已修复：移除旧加载，构造末尾调用现行medium初始化；阵盘确认后续仍切tiny。 | 对应无源.import已按用户要求删除，28项专项包含实际构造验证。 |
| `UI-jiaohu-size1.webp` | `scripts/map/map_reward_dialog.gd`的_init | 已修复：移除立即被覆盖的旧加载，沿用现行small初始化。 | 对应无源.import已删除，最终构造无旧图加载报错。 |
| `UI-chuwudai-left-zhenxing.webp` | `scripts/map/map_formation_create_dialog.gd:43` | 已恢复：在用的1386×1135无标题底图，用户确认此前被误删，已从Git还原原图及导入配置。 | 新建／配置8项及1080p渲染通过；旧带题字`-tanchuang`图和.import已按用户要求删除。 |
| `tanchuang-qingshizhen-tiejiangpu3.webp` | `scripts/map/map_enhancement_panel.gd` | 已修复。二次强化在第二辅材槽叠半透明暗层，「无需放入」文字位于暗层之上。 | 已复核首次和二次强化的槽位及地图启动日志。[实机对照](../artifacts/blacksmith-slot-20261202/comparison.png) |

确认／奖励框和强化灰槽均已移除旧初始化加载，阵型在用底图已恢复。

阵型恢复及旧版清理见[来源与SHA](sources/formation-background-recovery-20261202.json)；覆盖早先“阵型底图缺失、目标图未定”的调查状态。当前代码路径正确，不需要把带题字旧图改名接入。

## 残留导入与两张旧标题补充清理

已按用户要求删除本轮实际存在的6份无源.import（game-start、旧青岚PNG、旧采药、确认size0、奖励size1、测试人物面板），当前重新扫描为0份。另删除title／title-zhenxing及对应.import；[逐文件SHA、确认／奖励修复及28项验证](sources/legacy-tail-cleanup-20261202.json)。前者是任务详情动态扫描把字典键title误当图片值，现已限定读取frames里的image；后者只是无调用的旧阵型卡片分支。正式战斗标题为UI-battle-logo，阵型创建入口使用当前侧栏五按钮。未跑鼠标、渲染、全局导入或完整回归，真实档保持。

## 铁匠铺3号图的结论

该图是旧底图，现行强化页主背景已由`data/map_events/qingshizhen_blacksmith.json:12`指定`tanchuang-tongyong-tiejiangp-qianghua.webp`，商铺通过crafting_background读取。旧图源文件已在其他清理中删除，第二辅材槽灰色取样代码尚未更换，仍是缺失依赖。

同前缀的`-plus.webp`和`-shuaxin.webp`仍是当前空槽加号／换料刷新图标，分别在`map_enhancement_panel.gd:128`／101行使用，不能因前缀旧而整组清理。

## 已复核且保持的正常默认

- 宝箱、休息、修炼、商铺及聊天目前固定使用各自tongyong系列通用图，本轮未发现这些入口再回退到原商铺整图。
- 地图标题的`map-title-qshw-complete.webp`是青石河湾当前标题，也是未指定title_image时的现行默认，不属于过期底图。
- 存档缺少现场截图时，读取该档实际地区的picture；这是保留的旧档兼容规则，没有固定回退到某张旧场景图。
- 无图片物品显示名称、无战场图的历史测试敌人使用中性色，均无借用旧图片兜底。
- `map_gathering_preview.gd`使用河湾地区图作为独立开发预览背景，不是正式地图采集背景的兜底。

## 静态盘点更正

进一步核对发现丹方选择页使用常量ART加后缀拼接，6张现用图此前被静态审计漏算：丹方整图、dfrq、gongxiao1、chenggonglv、gongxiao、chanliang。已将实际调用与后缀纳入审计脚本，均属于运行动态引用，不是旧图兜底或清理候选。这6张未在本轮19张清理中删除。

本页是源码及当前配置的定向核查，未声称穷尽所有条件路径或所有视觉旧稿。原始候选和常量前缀扫描见`artifacts/old-art-fallback-20261202/`。未改真实存档，未提交推送。
