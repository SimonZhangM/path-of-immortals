# 男女主背景图正式接入与统一命名

2026-12-02。用户交付女主三张WebP并授权接入，同时要求男主三张图参照女主命名。六张原图字节、尺寸及画面保持；男主仅重命名，女主按现有布局显示，全部使用无损导入与mipmap。

## 当前文件

以下文件均位于`assets/`，完整来源SHA256见[六图接入清单](sources/player-background-art-adoption-20261202.json)。

| 用途 | 男主现名 | 男主旧名 | 女主现名 |
| --- | --- | --- | --- |
| 凡人人物面板 | ui-mianban-character-male1-fanren.webp | ui-mianban-character-fanren.webp | ui-mianban-character-female1-fanren.webp |
| 炼气人物面板 | ui-mianban-character-male1-lianqi.webp | ui-mianban-character.webp | ui-mianban-character-female1-lianqi.webp |
| 凡人突破至炼气场景 | ui-mianban-character-male1-fanren-tupo.webp | UI-player-pojing1.webp | ui-mianban-character-female1-fanren-tupo.webp |

男主旧文件及对应`.import`已移至新名称；导入UID保留，源路径和缓存映射更新。运行配置与原有专项中的资源路径同步改名，不保留重复旧素材。制作归档和历史进度中的旧称仅表示当时文件名。

## 选择规则

人物面板读取`MapPlayerStatus.gender`（由角色存档身份同步），再按当前境界选图。女性使用`character_panel_layout.json.artwork_by_gender.female`，男性及未记录性别的旧档沿默认配置。凡人选fanren，其余境界暂沿用同一性别的lianqi，保持此前高境界回退规则。以后补新境界可在对应`artwork_by_rank`中扩展。

首次突破插图在实际显示前读取当前`loadout.narrative.identity.gender`；女性选`breakthrough_results.json.first_qi_illustration_by_gender.female`，男性／缺省旧档选默认图。没有全局性别缓存，换角色后按当前身份重新选择；图片仍只在已有凡人→炼气成功演出中出现。

人物面板原1.025缩放、顶栏、侧栏文字、装饰和渐隐蒙版保持。突破场景仍沿1秒淡入／1秒淡出及原结果衔接，未改突破结算、地图、对白、头像或人物动画。

## 验证与生效

隔离`APPDATA`／`LOCALAPPDATA`至`artifacts/player-backgrounds-20261202/`后，运行导入和静态显示专项：

```powershell
$env:APPDATA = Join-Path (Get-Location) 'artifacts/player-backgrounds-20261202/appdata'
$env:LOCALAPPDATA = Join-Path (Get-Location) 'artifacts/player-backgrounds-20261202/localappdata'
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Import
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_t01.ps1 -Script res://tests/player_background_art_preview.gd -Render
```

**85项检查、0失败，导入和渲染runner均通过。**覆盖实际地图人物面板的男女／缺省身份、凡人／炼气／高境界回退，突破实际显示方法取图，六图mipmap、两分辨率铺满与状态不变。1080p／2K共12张静态画面已生成，女主三图及男主代表画面已目视核对。预览夹具的等级、年龄、资源等不是玩家真实存档。

六图SHA256保持、旧运行引用清理、JSON／Python语法与相关差异空白检查通过。日志与画面在`artifacts/player-backgrounds-20261202/`；仅有本机既有证书回退提示，以及导入时既有归档素材重复UID警告。

本次未跑鼠标、点击链路、战斗／突破结算或全量回归，未改真实存档、未提交推送。重启游戏后读取新配置，已有女性角色也会直接采用，无需新建角色；本轮无待定项。
