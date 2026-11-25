# 外门总院｜纯对话弹窗界面

**对白已接（2026-11-23最新）：**用户授权后绑定[程素宁对白与运行规则](chengsuning-dialogue-design.md#运行接入2026-11-23)，占位配置移除，三个按钮现可交谈；初见、宗门概况、七峰、弟弟与日常闲聊均可阅读保存。178项定向检查及1080p画面通过，插图／logo／框体保持。以下“无对白／灰显”为界面完成时的历史状态。

更新：2026-11-23。用户要求外门主院参照三堂做纯对话弹窗，并补标题logo。沿用地图现名“外门总院”和N02稳定ID；本轮完成界面与美术接入。对白工作此前已取消，因此不把另一线程的[程素宁第二稿](chengsuning-dialogue-design.md)当作已批准的运行对白。

## 当前运行

- 地图N02点击打开`base.map_event.qinglanzong.chat_chengsuning`，配置为[独立conversation事件](../data/map_events/qinglanzong_chat_n02.json)。不开放交易、恢复或其他服务。
- 主管为程素宁，左侧采用用户assets中的2:3人物室内插图，预留对话头像`ui-portrait-chengsuning.webp`。
- 共用[三堂底图、独立内框及排版](qinglanzong-three-halls-chat.md)。左图贴合第二层框，最右10%逐渐透明；内框与底图中心／尺寸重合，z轴高于左图，忽略鼠标。
- 右侧标题和新院门logo，下方“程素宁 · 外门总院主管”与地点介绍：“外门弟子的日常指引与院务在此协调，窗明案净，来往有序。”右上按钮为“离开总院”。
- 下方三个话题位按最新文稿名称显示“青岚宗概况／宗里各峰／闲聊”。当前事件没有`dialogue`字段，按钮灰显，中央提示“暂无可交谈的话题”，不写阅读记录或改变玩法状态。话题名同步不代表具体台词或新增宗史建议获批。
- 共用大弹窗当前采用1.1倍显示，上限1.1；2K有效框体约1621×924，保持居中。

`MapClinicDialog`只在未配置对白库且显式提供`presentation.topic_placeholders`时显示空状态；再次呈现既有三堂时恢复正常话题及滚动内容。Registry验证占位名称最多三个、各不超过六字，且仅允许conversation；头像必须为有效Texture2D。正式接入对白时配置`dialogue`即可显示真实话题，占位配置可一并移除。

## 图片与归档

| 文件 | 规格与来源 |
| --- | --- |
| `tanchuang-qinglanzong-waimenzongyuan-boss.webp` | 用户assets使用版，1024×1536，源字节保持 |
| `tanchuang-qinglanzong-waimenzongyuan-icon.webp` | 新绘透明暖金院门logo，376×376，无损WebP |
| `ui-portrait-chengsuning.webp` | 用户现用头像，502×502，源字节保持 |

[室内原稿](../output/imagegen/弹窗插图/青岚宗/堂务/N02-外门总院/制作稿/20261123_v01/README.md)与[logo原稿、实际提示词](../output/imagegen/弹窗插图/青岚宗/堂务/N02-外门总院/制作稿/20261123_logo_v01/README.md)保留。logo按统一暖金浮雕风格绘制，1254×1254原稿先复制至Downloads，再按30%缩为376×376透明PNG。无下载包。运行配图收录于[现用目录](../output/imagegen/弹窗插图/青岚宗/堂务/N02-外门总院/现用)。

## 验证

`tests/waimen_chat_interface_tests.gd -Render`：隔离APPDATA／LOCALAPPDATA和存档索引，29项0失败。包含真实节点点击打开、三灰显按钮不写记录、离开／重开、切换回执事堂恢复真实对白，以及资源／日历不变。首次检查因JSON往返后数字类型差异误判日历，测试快照统一为JSON规范化后通过，未修改玩法逻辑。

随后仅更新三话题名称，单独静态渲染7项0失败，没有重复鼠标测试。已核对[1080p](../artifacts/qinglanzong-waimen-ui-20261123/waimen-1080.png)及[2K](../artifacts/qinglanzong-waimen-ui-20261123/waimen-2560.png)实际画面。两次最终runner均退出0，仅既有Windows根证书回退提示。未运行完整聊天／战斗／交易回归，未修改真实存档，未提交或推送。后续由用户确认对白文稿与接入安排。
