# 物品与阵盘图片统一命名（2026-12-02）

## 当前规则

六类物品图片使用 `item-类别-品级-完整拼音.webp`，以实际物品分类和品级为准。

| 分类 | 文件名前缀 | 已核对 | 本次改名 |
| --- | --- | ---: | ---: |
| 武器 | item-weapon | 49 | 2 |
| 防具 | item-armor | 54 | 2 |
| 法器 | item-faqi | 50 | 20 |
| 丹药 | item-danyao | 19 | 13 |
| 符箓 | item-talisman | 29 | 0 |
| 暗器 | item-anqi | 14 | 5 |

当前物品使用的品级缩写为下品 `xp`、凡品 `fp`、良品 `lp`。例如凡品抱关盾为 `item-armor-fp-baoguandun.webp`。符箓现有29张已满足格式，沿用 `talisman`。未来新增品级时再维护对应缩写。拼音使用全拼，ü 使用 v。

阵盘不加品级，7张角色阵盘统一为 `item-zhenpan-character-*`，16张敌方阵盘为 `item-zhenpan-enemy-*`，原有后缀保持。普通行囊用 `character-chushibag`；旧 `zhenpan-bag` 实际为通用敌方盘，归为 `enemy-bag`。名称中的4x4等规格后缀保留。

导引石按实际分类改为法器下品 `item-faqi-xp-daoyinshi.webp`；聚灵珠按实际凡品改为 `item-faqi-fp-julingzhu.webp`。荆鞭、吮血荆刃、札甲、束甲带、灵盾珠及导引石的文件拼音已校正。游戏内名称、稳定ID、品级数值、属性、阵盘尺寸与布局不变。

## 实施与验证

238张范围内图片已核对，其中65张改名；同名.import迁移并同步源路径及新缓存路径，原图SHA-256、UID和全部导入参数保持。配置、突破阵盘、共用丹方图、测试夹具及工具同步；炼丹生成器和配图准备工具按品级生成名称。53份现用图集副本及对应索引同步，历史制作原稿、审计快照与原始证据保留。

已做：改名完整性与数据仅路径变化核查、运行目录旧完整文件名零引用、JSON／Python解析、22张丹方图与成品一致性、炼丹生成器隔离输出核查；Godot重新导入、内容注册、地图物品状态创建和238张贴图加载均通过。抽样显示六类物品卡、角色及敌方阵盘，1080p画面已目视。仅有既有归档重复UID和Windows证书fallback提示。

未做鼠标交互、完整战斗或全量回归，未修改真实存档，未提交／推送。停止旧运行后重新运行即可读取新路径，无需重开档。

[完整目录、逐图SHA、UID与引用清单](sources/item-asset-renames-20261202.json)。旧名仅用于下表及历史追溯，不作为运行别名。

## 本次65张改名映射

| 物品／用途 | 旧文件 | 当前文件 |
| --- | --- | --- |
| 荆鞭 | `item-weapon-fp-jinbian.webp` | `item-weapon-fp-jingbian.webp` |
| 札甲 | `item-armor-fp-zajia.webp` | `item-armor-fp-zhajia.webp` |
| 束甲带 | `item-armor-fp-sujiadai.webp` | `item-armor-fp-shujiadai.webp` |
| 聚灵珠 | `item-faqi-xp-julingzhu.webp` | `item-faqi-fp-julingzhu.webp` |
| 回春佩 | `item-faqi-huichunpei.webp` | `item-faqi-fp-huichunpei.webp` |
| 行气珠 | `item-faqi-xingqizhu.webp` | `item-faqi-fp-xingqizhu.webp` |
| 聚元环 | `item-faqi-juyuanhuan.webp` | `item-faqi-fp-juyuanhuan.webp` |
| 调息玉 | `item-faqi-tiaoxiyu.webp` | `item-faqi-fp-tiaoxiyu.webp` |
| 金光镜 | `item-faqi-jinguangjing.webp` | `item-faqi-fp-jinguangjing.webp` |
| 青木铃 | `item-faqi-qingmuling.webp` | `item-faqi-fp-qingmuling.webp` |
| 寒水珠 | `item-faqi-hanshuizhu.webp` | `item-faqi-fp-hanshuizhu.webp` |
| 火灵珠 | `item-faqi-huolingzhu.webp` | `item-faqi-fp-huolingzhu.webp` |
| 坤土珠 | `item-faqi-kuntuzhu.webp` | `item-faqi-fp-kuntuzhu.webp` |
| 逐风旗 | `item-faqi-zhufengqi.webp` | `item-faqi-fp-zhufengqi.webp` |
| 引雷珠 | `item-faqi-yinleizhu.webp` | `item-faqi-fp-yinleizhu.webp` |
| 护心镜 | `item-faqi-huxinjing.webp` | `item-faqi-fp-huxinjing.webp` |
| 复甲环 | `item-faqi-fujiahuan.webp` | `item-faqi-fp-fujiahuan.webp` |
| 灵盾珠 | `item-faqi-lingzhangzhu.webp` | `item-faqi-fp-lingdunzhu.webp` |
| 枯脉瓶 | `item-faqi-kumaiping.webp` | `item-faqi-fp-kumaiping.webp` |
| 清风拂 | `item-faqi-qingfengfu.webp` | `item-faqi-fp-qingfengfu.webp` |
| 锁雷环 | `item-faqi-suoleihuan.webp` | `item-faqi-fp-suoleihuan.webp` |
| 蕴雷铃 | `item-faqi-yunleiling.webp` | `item-faqi-fp-yunleiling.webp` |
| 回春丹 | `item-danyao-huichundan.webp` | `item-danyao-fp-huichundan.webp` |
| 益气丹 | `item-danyao-yiqidan.webp` | `item-danyao-fp-yiqidan.webp` |
| 聚灵丹 | `item-danyao-julingdan.webp` | `item-danyao-fp-julingdan.webp` |
| 培元丹 | `item-danyao-peiyuandan.webp` | `item-danyao-fp-peiyuandan.webp` |
| 铁骨丸 | `item-danyao-tieguwan.webp` | `item-danyao-fp-tieguwan.webp` |
| 避火丹 | `item-danyao-bihuodan.webp` | `item-danyao-fp-bihuodan.webp` |
| 辟寒丹 | `item-danyao-bihandan.webp` | `item-danyao-fp-bihandan.webp` |
| 辟金丹 | `item-danyao-bijindan.webp` | `item-danyao-fp-bijindan.webp` |
| 御木丹 | `item-danyao-yumudan.webp` | `item-danyao-fp-yumudan.webp` |
| 镇土丹 | `item-danyao-zhentudan.webp` | `item-danyao-fp-zhentudan.webp` |
| 飞针 | `item-anqi-feizhen.webp` | `item-anqi-fp-feizhen.webp` |
| 柳叶镖 | `item-anqi-liuyebiao.webp` | `item-anqi-fp-liuyebiao.webp` |
| 铁丸 | `item-anqi-tiewan.webp` | `item-anqi-fp-tiewan.webp` |
| 毒针 | `item-anqi-duzhen.webp` | `item-anqi-fp-duzhen.webp` |
| 火砂 | `item-anqi-huosha.webp` | `item-anqi-fp-huosha.webp` |
| 导引石 | `item-weapon-xp-yindaoshi.webp` | `item-faqi-xp-daoyinshi.webp` |
| 吮血荆刃 | `item-weapon-fp-xunxuejingren.webp` | `item-weapon-fp-shunxuejingren.webp` |
| 金髓丹 | `item-danyao-jinsuidan.webp` | `item-danyao-lp-jinsuidan.webp` |
| 凝息丹 | `item-danyao-ningxidan.webp` | `item-danyao-fp-ningxidan.webp` |
| 清伤丹 | `item-danyao-qingshangdan.webp` | `item-danyao-fp-qingshangdan.webp` |
| 敌方阵盘 | `zhenpan-bag.webp` | `item-zhenpan-enemy-bag.webp` |
| 角色阵盘 | `zhenpan-chushibag.webp` | `item-zhenpan-character-chushibag.webp` |
| 敌方阵盘 | `zhenpan-enemy-biyetengling.webp` | `item-zhenpan-enemy-biyetengling.webp` |
| 敌方阵盘 | `zhenpan-enemy-chisongliaozhu.webp` | `item-zhenpan-enemy-chisongliaozhu.webp` |
| 敌方阵盘 | `zhenpan-enemy-heiweicishu.webp` | `item-zhenpan-enemy-heiweicishu.webp` |
| 敌方阵盘 | `zhenpan-enemy-huiyifu.webp` | `item-zhenpan-enemy-huiyifu.webp` |
| 敌方阵盘 | `zhenpan-enemy-lanlinglingsun.webp` | `item-zhenpan-enemy-lanlinglingsun.webp` |
| 敌方阵盘 | `zhenpan-enemy-qingfenglingtang.webp` | `item-zhenpan-enemy-qingfenglingtang.webp` |
| 敌方阵盘 | `zhenpan-enemy-qingkeheyuan.webp` | `item-zhenpan-enemy-qingkeheyuan.webp` |
| 敌方阵盘 | `zhenpan-enemy-qinglingyanzhi.webp` | `item-zhenpan-enemy-qinglingyanzhi.webp` |
| 敌方阵盘 | `zhenpan-enemy-shanjihuilang.webp` | `item-zhenpan-enemy-shanjihuilang.webp` |
| 敌方阵盘 | `zhenpan-enemy-shilianmukui-4x4.webp` | `item-zhenpan-enemy-shilianmukui-4x4.webp` |
| 敌方阵盘 | `zhenpan-enemy-taibeishiling.webp` | `item-zhenpan-enemy-taibeishiling.webp` |
| 敌方阵盘 | `zhenpan-enemy-xiwenlingyuan.webp` | `item-zhenpan-enemy-xiwenlingyuan.webp` |
| 敌方阵盘 | `zhenpan-enemy-xuejuhuizhu.webp` | `item-zhenpan-enemy-xuejuhuizhu.webp` |
| 敌方阵盘 | `zhenpan-enemy-yanbilingyuan-4x4.webp` | `item-zhenpan-enemy-yanbilingyuan-4x4.webp` |
| 敌方阵盘 | `zhenpan-enemy-yanfuduzhu.webp` | `item-zhenpan-enemy-yanfuduzhu.webp` |
| 角色阵盘 | `zhenpan-qlz-1.webp` | `item-zhenpan-character-qlz-1.webp` |
| 角色阵盘 | `zhenpan-qlz-2.webp` | `item-zhenpan-character-qlz-2.webp` |
| 角色阵盘 | `zhenpan-qlz-3.webp` | `item-zhenpan-character-qlz-3.webp` |
| 角色阵盘 | `zhenpan-qlz-4.webp` | `item-zhenpan-character-qlz-4.webp` |
| 角色阵盘 | `zhenpan-qlz-5.webp` | `item-zhenpan-character-qlz-5.webp` |
| 角色阵盘 | `zhenpan-qlz-6.webp` | `item-zhenpan-character-qlz-6.webp` |
