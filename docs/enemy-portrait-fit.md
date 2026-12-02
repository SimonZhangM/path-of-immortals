# 怪物头像本体与独立边框

2026-12-02 起，敌方头像使用 `ui-portrait-enemy-{名称拼音}.webp`。试炼木傀剧情版追加 `-juqing`。[命名规范及旧图映射](portrait-art-style-guide.md#npc与敌方头像命名2026-12-02)

2026-10-31旧祠四怪追加：用户指定截图中的岩腹毒蛛、灰翼蝠、穴居灰蛛、黑尾祠鼠四个无框形象，采用assets/portrait-enemy-{yanfuduzhu,huiyifu,xuejuhuizhu,heiweicishu}.webp，源图不改。enemy_art这四档已设portrait_includes_frame=false并绑定UI-monster-fanren-portraitframe.webp，与河湾四怪共用独立框及几何。四档静态套框与圆心检查通过，[预览](../output/imagegen/wuming-battle-redesign-20261031/portrait-frame-preview.png)。目前八个美术档案均为独立框，但旧祠四怪尚未注册为运行敌人；下文“另四档保持原状”仅为10月22日历史状态。本次渲染无脚本错误，环境有日志写入／根证书提示，未做玩法或鼠标测试。


2026-10-22补充：战斗主角现已按敌人可见圆径等大显示，两侧圆心及名字牌统一水平基准；敌人本体与框原尺寸／位置保持。[主角战斗调整](player-portrait-fit.md#战斗双方头像对齐2026-10-22)覆盖本次初始接入时“主角框流程保持”的旧展示尺寸。

2026-10-22。青石河湾当前四怪（赤鬃獠猪、灰脊山狼、青壳河鼋、青翎岩雉）在遭遇弹窗和战斗状态栏均使用无框头像＋独立凡人框。用户已将统一尺寸后的WebP放入assets；本轮不重绘、裁切或修改源图像素，也不改变怪物境界、战斗与存档。

## 配置与显示

`data/ui/enemy_art.json`四个已有美术档案改为`portrait_includes_frame: false`，增加`portrait_frame: res://assets/UI-monster-fanren-portraitframe.webp`。Registry校验独立框存在且不能同时声明头像自带框，并将该可选字段合入运行时敌人定义。其余四个尚未注册为可战怪物的美术档案保持原状，不自动扩展敌人名单。

`scripts/presentation/enemy_portrait_frames.gd`供MapEncounterDialog、PartyMemberCard共用；边框是头像TextureRect的独立子层，不参加Container最小尺寸计算，忽略鼠标，随头像的父级缩放与变暗。原主角头像框流程保持。

头像仍使用完整627×627纹理；战斗头像原有272×272设计尺寸、(-18,-18＋原垂直偏移)位置保持，遭遇弹窗原183×183设计尺寸及原响应式布局保持。同一界面内四怪头像和框各自等大，切换不跳位；两个界面原本不同的展示比例不改。

## 共同几何

`data/ui/enemy_portrait_geometry.json`记录统一源图参数：

- 头像画布627，圆心为画布中心，可见半径268.857167。
- 半尺寸凡人框画布627，内孔半径242.468472，主圆环外半径282.572917。
- 头像向框内沿压入1个框源图像素。框画布相对头像画布比例为`(头像半径/头像画布) / ((框内孔半径+压边)/框画布)`，约1.1043。

只扩大边框绘制区域，不反推修改头像尺寸。两个矩形中心精确对齐，头像可见圆半径大于框内孔、小于框外圆，避免露缝与外溢；透明边距不用于逐图自动裁切。四张头像与凡人框都使用mipmap过滤，新增凡人框开启mipmap，源WebP保持原字节。

## 验证

`tests/enemy_portrait_layers_preview.gd`为直接静态验证入口，使用隔离APPDATA、空存档路径和禁用处理的战斗场景，不执行鼠标输入或推进战斗。1920×1080及2560×1440分别加载四怪真实战斗，并展示共用遭遇组件；检查头像尺寸／位置、统一框尺寸、圆心、覆盖关系、主角框保持、刷新不替换独立框和旧头像清理覆盖层。输出`artifacts/enemy-portrait-layers-gallery.png`及两分辨率战斗／遭遇截图。

本轮256项检查无失败，已目视四怪两处汇总及完整场景。引擎仍报告环境根证书读取错误，runner因此返回失败，不称整套零错误；未出现脚本错误。未运行交互／玩法／完整回归。用户5份相关WebP哈希复核不变。
