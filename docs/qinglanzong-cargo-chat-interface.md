# 青岚宗货栈｜梁守诚插图、logo与纯聊天界面

## 最新采用：用户WebP（2026-11-23）

用户放入assets的同名左图与logo已正式采用，替换此前生成使用版；尺寸分别为1024×1536与376×376。保留用户源文件字节，刷新无损／mipmap导入；[现用记录](../output/imagegen/弹窗插图/青岚宗/堂务/N17-货栈/现用/adoption.json)已同步，旧使用版另存采用记录，生成原稿不变。N17配置路径无需调整。

本次6项静态渲染检查0失败、runner退出0，[1080p最终画面](../artifacts/qinglanzong-cargo-adopted-20261123/cargo-adopted-1080.png)已目视通过，仅既有Windows根证书回退提示。未重复鼠标／对白／全量回归，真实存档保持。下文18项为首次界面接入验证；对白仍待审未接运行。

2026-11-23。货栈管事暂名梁守诚，采用assets中`ui-portrait-liangshoucheng.webp`及人物左图、logo、三堂同款纯聊天弹窗。[第二稿对白已接入](liangshoucheng-dialogue-design.md#运行接入2026-11-23)，初识＋三话题九段；支线仍按[货栈方案](qinglanzong-cargo-story-proposal.md)单独设计，不将聊天接入当作已实现任务。

## 图片

- 左图`tanchuang-qinglanzong-huozhan-boss`：2:3、1024×1536、不透明。以内置image_gen直接输入现用梁守诚头像保留身份／衣着、青石镇宗门商铺图匹配人物场景画风、N17地图局部校准环境。梁守诚站在室内核货案后，周围为货箱、包裹与货册，窗外少量蓝瓦木构、石栏和山间瀑布；不添加其他人物或剧情动物。
- 标题logo`tanchuang-qinglanzong-huozhan-icon`：1254²透明原稿，输入用户统一五图参考，暖浅金浮雕货箱＋包裹＋货单，少量云纹，无文字或底框。下载和运行版均376²（原稿30%）。
- [原稿、提示词与交付记录](../output/imagegen/弹窗插图/青岚宗/堂务/N17-货栈/制作稿/20261123_v01/README.md)。先复制Downloads再按比例调整，左图保持原尺寸，原稿字节不变；无下载包。运行版为无损WebP，三张相关资源均启用mipmap；用户头像原字节保持。

## 接入

`base.map_event.qinglanzong.chat_liangshoucheng`绑定N17，配置[data/map_events/qinglanzong_chat_n17.json](../data/map_events/qinglanzong_chat_n17.json)。点击开启，路过不自动弹。保留N17现有路牌与全部路线。

复用`MapClinicDialog`的三堂模式：`tanchuang-qinglanzong-3tangtongyong`底图、`tanchuang-tongyong-2jibiankuang`独立内框、左图三边贴合／最右10%渐隐、标题与logo、地点介绍及底部三话题。标题“货栈”，身份“梁守诚 · 货栈管事”，介绍“宗门来货在此清点、暂存，再分送各处，箱笼与货册摆放有序。”右上“离开货栈”。名字仍为用户暂名，事件稳定ID不因今后显示名调整而随意更换。

现已添加`dialogue: res://data/dialogues/liangshoucheng.json`，三个入口“货栈事务／山下来客／闲聊”正式启用，独立NPC阅读记录。地点介绍改为“宗门对外采买与售出的货物在此交接，来货清点入库，再分送各处。”不新增个人仓库、买卖、贡献、收货循环或支线状态。第二条引路人暗线仍暂缓。下方18项为原界面制作验证，本次对白专项144项通过见文稿运行章节。

## 验证

隔离APPDATA／LOCALAPPDATA、存档与索引，`tests/qinglanzong_cargo_ui_tests.gd -Render` **18项0失败，runner退出0**。核对实际N17点击／离开、路过不弹、三堂底图内框、两图规格／mipmap、头像资源、灰显话题不修改状态；[1080p实际画面](../artifacts/qinglanzong-cargo-art-20261123/cargo-1080.png)已目视，人物比例、边缘渐隐与logo可读性正常。仅既有系统根证书回退提示。

原稿／下载／assets尺寸、透明和哈希、JSON资源路径、文档链接及差异空白已核对。未运行完整聊天、交易、战斗或支线回归，未修改真实存档、未提交推送。重启或重新进入青岚宗后可查看。
